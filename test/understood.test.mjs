// Before an app is released, the helper that's live is asked whether it understands everything the app can say to it (ios/ci_scripts/understood.mjs).
// Here the real script asks helpers on this computer: the real doors, older ones, one that's in trouble, and nobody.
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { cpSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import http from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { createDoor } from '../agent/door.mjs';
import { createLink } from '../agent/sealed.mjs';
import { isAsk } from '../agent/shapes.mjs';
import { newKey } from '../answers/server.mjs';
import front from '../edge/inside.mjs';
import { ROOT, read } from './apple.mjs';
import { kept } from './kept.mjs';
import { listen } from './project.mjs';
import { go } from './world.mjs';

const SCRIPT = 'ios/ci_scripts/understood.mjs', FIRST = /Put the new helper live before the app/;
/** What the helper has to have on a page, because every copy of the app leads there. */
const POLICY = '/privacy', ours = { [POLICY]: '<h1>Privacy policy</h1>' };
/** Lets the script find a public name on this computer. */
const called = (name, host) => `--import=data:text/javascript,${encodeURIComponent(`const f = globalThis.fetch; globalThis.fetch = (url, o) => f(url.replace('https://${name}/', 'http://${host}/'), o);`)}`;
/** The way a release runs it, or somebody who makes the app by hand. Whatever comes of it, it never says where the helper is or what the key is. */
const ask = ({ host = '', key = '', friends = '', first = [], how = 'by-hand' }, at) => new Promise((done, no) => {
  const p = spawn(process.execPath, [...first, join(at ?? ROOT, SCRIPT), ...(at ? [how] : [])], { env: { PATH: process.env.PATH }, stdio: ['pipe', 'pipe', 'pipe'] }); let said = ''; for (const out of [p.stdout, p.stderr]) out.on('data', d => { said += d; });
  p.on('close', code => { try { for (const secret of [host, key, friends]) if (secret) assert.ok(!said.includes(secret), `it says ${secret}`); done({ code, said }); } catch (e) { no(e); } }); p.stdin.on('error', () => {}).end(at ? '' : `${host}\n${key}\n${friends}\n`);
});
const fine = ({ code, said }, what) => { assert.equal(code, 0, said); assert.match(said, what); }, red = ({ code, said }, ...why) => { assert.equal(code, 1, said); assert.match(said, /^error: /); for (const w of why) assert.match(said, w); };
/** Whatever listens, for one test. */
const there = async (t, server) => { const port = await listen(server); t.after(() => { server.close(); server.closeAllConnections(); }); return `127.0.0.1:${port}`; };
const bytesOf = async req => { const all = []; for await (const c of req) all.push(c); return Buffer.concat(all); };
/** A helper that knows what `knows` says it does, or one from before anybody asked. `heard` is what it was asked about. */
async function helper(t, { knows = isAsk, asked = true, tired = 0, pages = {}, ready } = {}) {
  const key = newKey(), link = createLink(key), heard = [], open = [];
  const host = await there(t, http.createServer(async (req, res) => {
    const body = await bytesOf(req); open.push(req.url); if (tired-- > 0) return res.writeHead(503).end();
    if (req.method === 'GET') return Object.hasOwn(pages, req.url) ? res.writeHead(200).end(pages[req.url]) : res.writeHead(404).end();
    const got = link.open(body); if (got?.say.do === 'ready' && ready) return res.writeHead(200).end(link.answer(got.id, ready)); const can = got?.say.do === 'can' && asked; if (can) heard.push(got.say.ask); return can ? res.writeHead(200).end(link.answer(got.id, { can: knows(got.say.ask) })) : res.writeHead(404).end();
  })); return { host, key, heard, open };
}

test('the real helper understands every example, and nobody wakes, writes anything down or is asked for anything', () => kept(async ({ env, starts, tell, log, rows }) => {
  const t = { after: f => ends.push(f) }, ends = []; try {
    const host = await there(t, http.createServer(async (req, res) => { const body = await bytesOf(req), r = await front.fetch(new Request(`https://detour.example${req.url}`, { method: req.method, headers: { 'content-type': req.headers['content-type'] ?? 'text/html', 'cf-connecting-ip': '203.0.113.7' }, ...(body.length && { body }) }), env); res.writeHead(r.status, Object.fromEntries(r.headers)).end(Buffer.from(await r.arrayBuffer())); }));
    const its = { host, key: env.RUNNER_KEY }; fine(await ask(its), /^The helper understands all \d\d examples of what this app says\.\n$/); fine(await ask({ ...its, friends: host }), /, and has a place for letters from friends\.\n$/);
    assert.equal(starts(), 0); assert.deepEqual(log.filter(l => !l.intercepts), [], 'nobody even looked for the container'); assert.deepEqual((await tell({ v: 1, do: 'log', since: 0 })).lines, []); for (const table of ['yeses', 'spent']) assert.equal(rows('runner', `SELECT * FROM ${table}`).length, 0, table);
    env.APPLE_TEAM = undefined; red(await ask({ ...its, friends: host }), /doesn't say which app opens their links/, FIRST);
  } finally { for (const f of ends) f(); }
}, { vars: { APPLE_TEAM: 'ABCDE12345' } }));
test('so does the one on a computer at home, where the question goes no further than the door', async t => {
  const key = newKey(), never = what => () => { throw new Error(`${what} was asked`); }, log = [], asks = (...names) => Object.fromEntries(names.map(n => [n, never(n)]));
  const host = await there(t, createDoor({ key, runner: asks('ask'), desk: asks('handle', 'pay', 'turnsAway'), choose: never('choose'), wish: asks('ask'), shelf: asks('ask'), log: line => log.push(line) })); fine(await ask({ host, key }), /understands all/); assert.deepEqual(log, []);
});
test('one that knows less stops the release and is told by name what it lacks', async t => {
  const old = await helper(t, { knows: say => isAsk(say) && !['practice', 'trick', 'cards'].includes(say.do) }), paid = await helper(t, { knows: say => isAsk(say) && !('pays' in say) });
  red(await ask(old), /doesn't understand everything this app says: practice, trick, cards\./, FIRST); red(await ask(paid), /this app says: go, off\./, FIRST);
});
test('one from before anybody asked, or with another key, stops it after a single question', async t => {
  for (const [it, key] of [[await helper(t, { asked: false })], [await helper(t), newKey()]]) { red(await ask({ host: it.host, key: key ?? it.key }), /is older than this app, or it has another key/, FIRST); assert.equal(it.open.length, 1); }
});
test('where nobody answers nobody knows, and one that needs a moment gets it', async t => {
  const gone = http.createServer(), port = await listen(gone); await new Promise(ok => gone.close(ok)); const busy = await helper(t, { tired: 2 }), ill = await helper(t, { tired: 99 });
  const [none, late, never] = await Promise.all([ask({ host: `127.0.0.1:${port}`, key: newKey() }), ask(busy), ask(ill)]); red(none, /Nobody answers where the helper should be \(ECONNREFUSED\)/); fine(late, /understands all/); red(never, /\(503\)/); assert.equal(ill.open.length, 3);
});
test("with friends in it, there has to be a place for their letters, and Apple's file that says which app opens a link", async t => {
  const page = '/friend', file = '/.well-known/apple-app-site-association', names = JSON.stringify({ applinks: { details: [{ appIDs: ['ABCDE12345.app.sweetwalk.ios'] }] } });
  for (const [pages, right] of [[{}, false], [{ [page]: 'hello' }, false], [{ [file]: names }, false], [{ [page]: 'hello', [file]: '{}' }, false], [{ [page]: 'hello', [file]: '<html>' }, false], [{ [page]: 'hello', [file]: names }, true]]) {
    const it = await helper(t, { pages: { ...ours, ...pages } }), end = await ask({ ...it, friends: it.host }); if (right) fine(end, /a place for letters from friends/); else red(end, /can't take friends' letters yet/, FIRST); fine(await ask(it), /what this app says\.\n$/);
  }
});
test('the app leads to our privacy policy, so that has to be there first', async t => {
  const friends = { '/friend': 'hello', '/.well-known/apple-app-site-association': JSON.stringify({ applinks: { details: [{ appIDs: ['ABCDE12345.app.sweetwalk.ios'] }] } }) };
  for (const [pages, right] of [[{}, false], [{ [POLICY]: '' }, false], [{ [POLICY]: '<h1>Lucky Fold</h1>' }, false], [ours, true]]) {
    const it = await helper(t, { pages: { ...friends, ...pages } }), name = 'walk.nobody.madeup', out = { host: name, key: it.key, first: [called(name, it.host)] };
    // With friends it's where their letters go, and without them it's where the helper is. One on your own network has no pages, and that's fine.
    for (const end of [await ask({ ...it, friends: it.host }), await ask(out)]) if (right) fine(end, /understands all/); else red(end, /leads to a privacy policy that isn't there/, FIRST); fine(await ask(it), /understands all/);
  }
});
test('it goes through everything the app can say, as the app itself has it', async t => {
  const it = await helper(t), swift = read('ios/SweetWalkKit/Sources/SweetWalkCore/Runner.swift'), mine = [...swift.slice(swift.indexOf('switch try c.decode(String.self, forKey: .do)')).split('case let other')[0].matchAll(/case "(\w+)"/g)].map(m => m[1]); assert.ok(mine.length > 9, `${mine}`);
  fine(await ask(it), new RegExp(`all ${it.heard.length - 1} examples`)); assert.deepEqual([...new Set(it.heard.map(a => a.do))].sort(), mine.sort());
  const all = ['runner', 'note', 'cards', 'sellers'].map(f => JSON.parse(read(`shared/${f}.json`))), examples = all.flatMap(function own(at) { return !at || typeof at !== 'object' ? [] : Object.entries(at).flatMap(([k, v]) => k === 'asks' ? v : own(v)); }); for (const one of examples) assert.ok(it.heard.some(h => JSON.stringify(h) === JSON.stringify(one)), JSON.stringify(one).slice(0, 200));
});
test('for an app made by hand it reads the settings that go into it, and needs nothing but our own files', async t => {
  const dir = mkdtempSync(join(tmpdir(), 'detour-')); t.after(() => rmSync(dir, { recursive: true, force: true })); for (const f of [SCRIPT, 'agent/sealed.mjs', 'shared']) cpSync(join(ROOT, f), join(dir, f), { recursive: true });
  const it = await helper(t, { pages: ours }), write = (...lines) => writeFileSync(join(dir, 'ios/Local.xcconfig'), lines.join('\n')); red(await ask(it, dir), /There is no ios\/Local\.xcconfig/); write('SWEETWALK_HOME = x'); red(await ask(it, dir), /This app has no helper/);
  write(`SWEETWALK_RUNNER = ${it.host}`, `SWEETWALK_RUNNER_KEY = ${it.key} `, 'SWEETWALK_FRIENDS =', ''); fine(await ask(it, dir), /what this app says\.\n$/); write(`SWEETWALK_RUNNER = ${it.host}`, `SWEETWALK_RUNNER_KEY = ${it.key}`, `SWEETWALK_FRIENDS = ${it.host}`); red(await ask(it, dir), /can't take friends' letters yet/);
  write(`SWEETWALK_RUNNER = ${it.host}`, 'SWEETWALK_RUNNER_KEY = short'); red(await ask({ host: it.host }, dir), /The key to the helper isn't one\./);
});
test('one that goes to Apple needs a helper that says it is ready, and the same address to write to on its page and in the app', async t => {
  const dir = mkdtempSync(join(tmpdir(), 'detour-')); t.after(() => rmSync(dir, { recursive: true, force: true })); for (const f of [SCRIPT, 'agent/sealed.mjs', 'shared']) cpSync(join(ROOT, f), join(dir, f), { recursive: true });
  const mail = 'hello@sweetwalk.example', help = to => ({ '/support': `<a href="mailto:${to}">${to}</a>` }), all = { ...ours, ...help(mail), '/friend': 'hello', '/.well-known/apple-app-site-association': JSON.stringify({ applinks: { details: [{ appIDs: ['ABCDE12345.app.sweetwalk.ios'] }] } }) }, yes = { ready: true, lacks: [] };
  const goes = async (it, to = mail) => { writeFileSync(join(dir, 'ios/Local.xcconfig'), [`SWEETWALK_RUNNER = ${it.host}`, `SWEETWALK_RUNNER_KEY = ${it.key}`, `SWEETWALK_FRIENDS = ${it.host}`, `SWEETWALK_MAIL = ${to}`, ''].join('\n')); return ask({ ...it, how: 'for-review' }, dir); };
  fine(await goes(await helper(t, { pages: all, ready: yes })), /^The helper is ready for the App Store\.\nThe helper understands all/); red(await goes(await helper(t, { pages: all, ready: yes }), ''), /no address where people can write to us \(SWEETWALK_MAIL\)/);
  red(await goes(await helper(t, { pages: all, ready: { ready: false, lacks: ['contact', 'practice'] } })), /isn't ready for the App Store\. It lacks contact, practice\. `node edge\/cloud\.mjs`/); red(await goes(await helper(t, { pages: all })), /isn't ready for the App Store\. `node/);
  red(await goes(await helper(t, { pages: { ...all, ...help('else@sweetwalk.example') }, ready: yes })), /\/support, isn't there or has another address/); red(await goes(await helper(t, { pages: { ...all, '/support': undefined }, ready: yes })), /\/support, isn't there/);
  // Whatever is asked of any other app is asked of this one too, and a tester's app doesn't need all this.
  red(await goes(await helper(t, { pages: { ...all, [POLICY]: '' }, ready: yes })), /privacy policy that isn't there/); fine(await ask({ ...await helper(t, { pages: ours }), how: 'for-review' }), /understands all/); const old = await helper(t, { pages: all }); await goes(old); fine(await ask(old, dir), /understands all/);
});
test('nobody can ask about asking, and what is asked about has to be there', () => {
  const can = ask => isAsk({ v: 1, do: 'can', ask }); assert.ok(can(go()) && can({ v: 1, do: 'sing' }) && can(null), 'about anything else, however wrong it is, because then the answer is no');
  assert.ok(!can({ v: 1, do: 'can', ask: go() })); for (const wrong of [{ v: 1, do: 'can' }, { v: 2, do: 'can', ask: go() }, { v: 1, do: 'can', ask: go(), trip: go().trip }]) assert.ok(!isAsk(wrong), JSON.stringify(wrong).slice(0, 80));
});
