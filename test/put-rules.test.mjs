import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import http from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { FILE, LINK, NAME, NONE, READ, UNSURE, putRules, sameRules } from '../gate/rules.mjs';
import { BIN } from '../gate/swy.mjs';
import { listen } from './project.mjs';

const ID = '00000000-0000-4000-8000-000000000001', SIGNED = 'auth:          user session\nemail:         sam@example.com\nsession:       valid (expires in 9 minutes)\n';
/** A pretend Swytchcode: whoever is signed in, the workspaces that are there, and what it says about the rules. */
function account({ who = SIGNED, there = [], says = 'Policies: Saved (version 1).', back, valid = 0 } = {}) {
  const asked = [], at = new Set();
  return { asked, at, run: (args, cwd) => {
    asked.push(args.join(' ')); at.add(cwd);
    if (args[0] === 'whoami') return { code: 0, text: who };
    if (args[0] === 'policy') return { code: valid, text: '' };
    if (args[0] === 'workspace') return { code: 0, text: args[1] ? 'ok' : `Your workspaces:\n${there.map(n => `  ${n}      ${ID}`).join('\n')}\n` };
    if (back) writeFileSync(join(cwd, FILE), back);
    return { code: 1, text: `Syncing\n  ${says}\nError: failed to sync detour\n` };
  } };
}

test('the rules go into a workspace of their own, and the project stays as it was', () => {
  const before = readFileSync('.swytchcode/tooling.json', 'utf8'), a = account({ there: ['sweet-walk', 'backend'] }), r = putRules({ run: a.run });
  assert.deepEqual([r.ok, r.name, r.rules], [true, NAME, JSON.parse(readFileSync(FILE, 'utf8')).policies.length]);
  assert.deepEqual(a.asked, ['whoami', 'policy validate', 'workspace', `workspace use ${NAME} --create`, 'sync']);
  assert.equal(readFileSync('.swytchcode/tooling.json', 'utf8'), before);
  assert.equal([...a.at].filter(existsSync).length, 1, 'the copy is gone');
});

test("a workspace that's there already keeps its rules until somebody says --again, because a second server may go by them", () => {
  const a = account({ there: [NAME] }), r = putRules({ run: a.run });
  assert.equal(r.ok, false); assert.match(r.why, /--again/); assert.ok(!a.asked.includes('sync') && !a.asked.some(x => x.startsWith('workspace use')));
  const b = account({ there: [NAME], says: 'Policies: up to date (version 3).' }); assert.equal(putRules({ run: b.run, again: true }).ok, true);
  assert.ok(b.asked.includes(`workspace use ${NAME}`), 'and nothing is created twice');
  assert.equal(putRules({ run: account({ there: [`${NAME}-old`] }).run }).ok, true, 'a name that only begins the same is another one');
});

test('nobody hears that it worked unless Swytchcode said so', () => {
  const why = o => { const r = putRules({ run: account(o).run }); assert.equal(r.ok, false); return r.why; };
  assert.match(why({ who: 'auth:          not signed in\n' }), /swy login/);
  assert.match(why({ who: SIGNED.replace('valid', 'expired') }), /swy login/);
  assert.match(why({ who: 'SWYTCHCODE_TOKEN is set (service token; not validated against API)\n' }), /swy login/);
  assert.match(why({ valid: 1 }), /aren't valid/);
  assert.match(why({ says: 'Policies: Not saved: policies are read-only here' }), /didn't say that it has the rules, but: Policies: Not saved/);
  assert.match(why({ says: '' }), /didn't say/);
  assert.match(why({ back: '{"version":2,"policies":[]}' }), /other rules/);
  assert.match(putRules({ name: '../x', run: account().run }).why, /small letters/);
});

/** A pretend Swytchcode for somebody with nothing but a key: `use` is what it says to the workspace, `says` what it says about its rules, and `back` the rules it puts there. */
function reader({ use = 'This project now uses workspace.', says = 'Policies: up to date (version 3).', back, link = true } = {}) {
  const asked = [], at = new Set();
  return { asked, at, run: (args, cwd) => {
    asked.push(args.join(' ')); at.add(cwd);
    if (args[0] === 'workspace') { if (link) writeFileSync(join(cwd, LINK), '{}'); return { code: link ? 0 : 1, text: `${use}\n` }; }
    if (back) writeFileSync(join(cwd, FILE), back); return { code: says === null ? null : 1, text: `Syncing provider: detour\n${says}\nerror: sync failed for 1 of 1 provider(s): detour\n` };
  } };
}
const KEY = 'swy_key_madeup', ours = () => JSON.parse(readFileSync(FILE, 'utf8')), SET_BACK = 'Policies: policies are read-only here (API key), so policies.json was set back to the workspace\'s saved policies (version 4).';

test('whether a workspace goes by our rules is found out with nothing but its key, and nothing is sent there', () => {
  const before = readFileSync(FILE, 'utf8'), a = reader(), r = sameRules({ key: KEY, run: a.run }); assert.deepEqual([r.ok, r.name, r.rules], [true, NAME, ours().policies.length]); assert.deepEqual(a.asked, [`workspace use ${NAME}`, 'sync'], 'and it never makes a workspace');
  assert.ok([...a.at].every(at => !existsSync(at)), 'the copy is gone'); assert.equal(readFileSync(FILE, 'utf8'), before); assert.ok(!existsSync(LINK));
  const { policies, ...rest } = ours(), turned = JSON.stringify({ ...rest, policies: policies.map(p => Object.fromEntries(Object.entries(p).reverse())) }); assert.notEqual(turned, JSON.stringify(ours())); assert.equal(sameRules({ key: KEY, run: reader({ says: SET_BACK, back: turned }).run }).ok, true, 'the same rules, written down in another order');
  for (const key of [undefined, '', 'eyJ-somebody-signed-in']) { const b = reader(), r = sameRules({ key, run: b.run }); assert.deepEqual([r.ok, r.unsure, b.asked], [false, false, []], 'without a key the same command would send our rules'); assert.match(r.why, /swy_key_/); }
});

test('a workspace with other rules is told apart, whatever is different, and so is one with none', () => {
  const look = o => { const r = sameRules({ key: KEY, run: reader(o).run }); assert.equal(r.ok, false, JSON.stringify(o).slice(0, 200)); return [r.unsure, r.why]; }, changed = change => { const all = ours(); change(all); return JSON.stringify(all); }, other = change => look({ says: SET_BACK, back: changed(change) });
  const last = ours().policies.at(-1).id, first = ours().policies[0].id; for (const [change, names] of [[a => a.policies.pop(), last], [a => { a.policies[0].message = 'something else'; }, first], [a => a.policies.push({ ...a.policies[0], id: 'r99-somebody-elses' }), 'r99-somebody-elses']]) { const [unsure, why] = other(change); assert.equal(unsure, false); assert.match(why, new RegExp(`other rules than this version has: ${names}\\. .*--again`)); }
  assert.match(other(a => { a.defaults.on_no_match = 'allow'; })[1], /other rules than this version has\. /); assert.match(other(a => { a.policies = [a.policies[0]]; })[1], /and \d+ more\. /); assert.match(other(a => a.policies.reverse())[1], /other rules/, 'the first one that fits counts');
  for (const [o, why] of [[{ says: `⚠   could not sync the workspace's policies: ${NONE.rules[0]}` }, /has no rules yet/], [{ says: `Policies: ${NONE.rules[1]}.` }, /has no rules yet/], [{ link: false, use: `error: ${NONE.workspace} "${NAME}"` }, /knows no workspace/], [{ link: false, use: 'error: list workspaces: backend returned status 401: {}' }, /doesn't take the key\./], [{ says: "⚠   could not sync the workspace's policies: the server doesn't provide signed policies (HTTP 403)" }, /doesn't take the key for the workspace/], [{ says: 'Policies: Not saved: policies are read-only here' }, /don't know/], [{ says: '' }, /don't know/]]) { const [unsure, said] = look(o); assert.equal(unsure, false); assert.match(said, why); }
});

test("when Swytchcode doesn't answer, that's not taken for a no", () => {
  for (const o of [{ link: false, use: 'error: list workspaces: could not reach the registry after 3 attempts; check your connection and try again' }, { link: false, use: 'error: list workspaces: backend returned status 502' }, { says: "⚠   could not sync the workspace's policies: the server doesn't provide signed policies (HTTP 503)" }, { says: null }]) { const r = sameRules({ key: KEY, run: reader(o).run }); assert.deepEqual([r.ok, r.unsure], [false, true], JSON.stringify(o)); assert.match(r.why, /didn't say/); }
});

test("the words we wait for are the ones Swytchcode's program has, so a newer program can't turn a no into a yes unnoticed", () => {
  const program = readFileSync(BIN); for (const words of [...READ, NONE.workspace, NONE.rules[0].replace('404', '%d'), NONE.rules[1], "could not sync the workspace's policies"]) assert.ok(program.includes(words), words);
});

test('the real program, asked with a key that a pretend Swytchcode knows, ends the way whoever started it can tell', async t => {
  const ID = '00000000-0000-4000-8000-000000000001', heard = []; let there = [], rules = 404;
  const server = http.createServer((req, res) => { heard.push(`${req.method} ${req.url}`); const list = req.url === '/v3/cli/workspaces'; res.writeHead(list ? 200 : req.url.startsWith('/v3/cli/policies/') ? rules : 404, { 'content-type': 'application/json' }).end(list ? JSON.stringify({ workspaces: there }) : '{}'); }), port = await listen(server); t.after(() => server.close());
  const home = mkdtempSync(join(tmpdir(), 'detour-home-')); t.after(() => rmSync(home, { recursive: true, force: true }));
  const check = async (key = KEY) => { const one = spawn(process.execPath, ['gate/rules.mjs', '--check'], { env: { PATH: process.env.PATH, HOME: home, SWYTCHCODE_TOKEN: key, SWYTCHCODE_API_URL: `http://localhost:${port}` } }), said = []; one.stdout.on('data', d => said.push(d)); const [code] = await once(one, 'close'); return [code, Buffer.concat(said).toString()]; };
  let [code, said] = await check(); assert.equal(code, 1); assert.match(said, /knows no workspace "sweet-walk-render" for this key/);
  there = [{ workspace_uuid: ID, alias: NAME }]; [code, said] = await check(); assert.equal(code, 1); assert.match(said, /has no rules yet/); assert.ok(heard.includes(`GET /v3/cli/policies/${ID}`)); assert.ok(heard.every(line => line.startsWith('GET ')), 'it only ever reads');
  rules = 503; [code, said] = await check(); assert.equal(code, UNSURE); assert.match(said, /didn't say which rules/); heard.length = 0; [code] = await check('not-a-key'); assert.deepEqual([code, heard], [1, []]);
});
