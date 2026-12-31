// The way in from anywhere: what Cloudflare passes on, and what it never does. Every test runs twice, once with your computer behind the door and once with the container.
import assert from 'node:assert/strict';
import { EventEmitter } from 'node:events';
import { spawnSync } from 'node:child_process';
import { cpSync, chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { createDoor } from '../agent/door.mjs';
import { createAnswers, newKey } from '../answers/server.mjs';
import { SERVICES, config, front, dig } from '../edge/open.mjs';
import worker from '../edge/worker.mjs';
import { cloud } from './cloud.mjs';
import { listen } from './project.mjs';
import { createPhone } from './phone.mjs';
import { go } from './world.mjs';

const rules = { v: 1, do: 'rules' }, log = { v: 1, do: 'log', since: 0 }, answer = '{"v":1,"q":"worth","a":true}', sealedType = 'application/octet-stream';

/** The real Worker, with the real door and the real collector behind it. `sent` is everything it passed on. */
async function edge(body, { calm = true, at = 'home' } = {}) {
  const runnerKey = newKey(), key = newKey(), ownerKey = newKey(), heard = [], sent = [], callers = [], runner = { ask: async say => { heard.push(say); return { did: say.do }; } }, inside = [];
  const door = createDoor({ key: runnerKey, log: () => {}, runner }), answers = createAnswers({ key }), ports = [await listen(door), await listen(answers)];
  const through = port => ({ fetch: (url, init) => { sent.push({ url, ...init }); const to = new URL(url); return fetch(`http://127.0.0.1:${port}${to.pathname}`, init); } });
  const kept = cloud({ env: { RUNNER_KEY: runnerKey, ANSWERS_KEY: key, OWNER_KEY: ownerKey }, serve: async () => { const door = createDoor({ key: runnerKey, log: () => {}, runner, remembered: true }); inside.push(door); return { port: await listen(door), stop: () => { door.close(); door.closeAllConnections(); } }; } });
  const watched = space => ({ getByName: name => ({ fetch: (url, init) => { sent.push({ url, ...init }); return space.getByName(name).fetch(url, init); } }) }), there = Object.fromEntries(Object.entries(kept.space).map(([name, space]) => [name, watched(space)]));
  const env = { ...(at === 'cloud' ? { AT: at, ...there } : { RUNNER: through(ports[0]), ANSWERS: through(ports[1]) }), KNOCKS: { limit: async ({ key }) => { callers.push(key); return { success: calm }; } } };
  const knock = (path, { method = 'POST', type = sealedType, body, headers = {}, plain } = {}) => worker.fetch(new Request(`${plain ? 'http' : 'https'}://detour.example${path}`, { method, body, headers: { ...(type && { 'content-type': type }), 'cf-connecting-ip': '203.0.113.7', ...headers }, duplex: 'half' }), env);
  try { return await body({ knock, sent, heard, callers, key, phone: createPhone({ url: '', key: runnerKey }), owner: createPhone({ url: '', key: ownerKey }), stranger: createPhone({ url: '', key: newKey() }), answering: createPhone({ url: '', key }), env, ports, stop: () => { kept.at.failing = true; door.close(); door.closeAllConnections(); } }); } finally { await kept.close(); for (const s of [door, answers, ...inside]) { s.close(); s.closeAllConnections(); } }
}
const HOME = { home: 'your computer', cloud: 'the container' }, both = (name, body, options) => { for (const at of Object.keys(HOME)) test(`${name}, with ${HOME[at]} behind the door`, () => edge(body, { ...options, at })); };

both('a sealed ask gets through as it is, and so does its answer', async ({ knock, phone, heard, sent }) => {
  const { bytes, id } = phone.sealed(rules), r = await knock('/runner', { body: bytes });
  assert.equal(r.status, 200); assert.deepEqual(phone.opened(Buffer.from(await r.arrayBuffer()), id), { did: 'rules' }); assert.deepEqual(heard, [rules]);
  assert.deepEqual(Buffer.from(sent[0].body), Buffer.from(bytes), 'byte for byte'); assert.equal(r.headers.get('cache-control'), 'no-store');
});
both('a repeated or changed one does nothing', async ({ knock, phone, heard }) => {
  const { bytes } = phone.sealed(go()); assert.equal((await knock('/runner', { body: bytes })).status, 200); assert.equal((await knock('/runner', { body: bytes })).status, 404);
  const bad = Buffer.from(phone.sealed(go()).bytes); bad[20] ^= 1; assert.equal((await knock('/runner', { body: bad })).status, 404); assert.equal(heard.length, 1);
});
both('an answer gets through with its key, and not without', async ({ knock, key }) => {
  const type = 'application/json', body = answer;
  assert.equal((await knock('/answers', { type, body, headers: { authorization: `Bearer ${key}` } })).status, 204); assert.equal((await knock('/answers', { type, body })).status, 404);
});
for (const [who, say] of [['phone', rules], ['owner', log]]) both(`nothing else gets any further, and it all looks the same, whatever the ${who} says`, async ({ knock, [who]: from, sent, key }) => {
  const fresh = () => from.sealed(say).bytes, json = 'application/json', headers = { authorization: `Bearer ${key}` };
  const wrong = [['/'], ['/totals', { method: 'GET', type: json, headers }], ['/totals', { type: json, body: answer, headers }], ['/answers', { method: 'GET', type: json, headers }], ['/runner', { method: 'GET' }], ['/runner', { method: 'PUT', body: fresh() }],
    ['/runner/', { body: fresh() }], ['/runner?x=1', { body: fresh() }], ['//runner', { body: fresh() }], ['/orders', { body: fresh() }], ['/pay', { body: fresh() }], ['/till', { body: fresh() }], ['/square', { type: json, body: '{"type":"payment.updated","data":{"object":{"payment":{"status":"COMPLETED"}}}}' }], ['/facts/price', { type: json, body: '{}' }], ['/v1/chat/completions', { type: json, body: '{}' }], ['/constructor', { body: fresh() }],
    ['/runner', { type: json, body: '{}' }], ['/runner', { type: null, body: fresh() }], ['/runner', { body: '' }], ['/runner', { plain: true, body: fresh() }], ['/answers', { plain: true, type: json, body: answer, headers }], ['/runner', { body: Buffer.alloc(8193) }], ['/answers', { type: json, body: 'x'.repeat(257), headers }]];
  for (const [path, how] of wrong) { const r = await knock(path, how); assert.equal(r.status, 404, `${how?.method ?? 'POST'} ${path}`); assert.equal(await r.text(), ''); assert.deepEqual([...r.headers], [], path); }
  assert.equal(sent.length, 0);
});
both('a wish to read the log gets what nonsense gets, from everybody but the owner', async ({ knock, phone, owner, stranger, answering, heard }) => {
  const seen = async bytes => { const r = await knock('/runner', { body: bytes }); return [r.status, await r.text(), [...r.headers]]; }, nonsense = await seen(Buffer.alloc(1052)); assert.deepEqual(nonsense, [404, '', []]);
  for (const who of [stranger, answering]) for (const say of [log, rules]) assert.deepEqual(await seen(who.sealed(say).bytes), nonsense);
  assert.deepEqual(await seen(owner.sealed(log, { at: Date.now() - 61_000 }).bytes), nonsense, "an old one of the owner's"); for (const say of [rules, go(), { v: 1, do: 'choose' }, { do: 'wipe' }, null]) assert.deepEqual(await seen(owner.sealed(say).bytes), nonsense, 'the owner can read, and nothing else'); assert.deepEqual(heard, []);
});
both('a body that goes on and on is cut off', async ({ knock, sent }) => {
  let given = 0; const endless = new ReadableStream({ pull(c) { if (++given > 200) return c.close(); c.enqueue(new Uint8Array(1024)); } });
  assert.equal((await knock('/runner', { body: endless })).status, 404); assert.ok(given < 20, `${given} KB`); assert.equal(sent.length, 0);
});
both('where the phone is calling from stays at Cloudflare', async ({ knock, phone, sent, key }) => {
  const headers = { authorization: `Bearer ${key}`, 'x-forwarded-for': '203.0.113.7', cookie: 'a=b', 'user-agent': 'SweetWalk/1' };
  await knock('/runner', { body: phone.sealed(rules).bytes, headers }); await knock('/answers', { type: 'application/json', body: answer, headers });
  assert.deepEqual(sent.map(s => Object.keys(s.headers)), [['content-type'], ['content-type', 'authorization']]); assert.ok(!JSON.stringify(sent.map(s => [s.url, s.headers])).includes('203.0.113.7'));
});
both('too many knocks from one place stop at Cloudflare', async ({ knock, phone, sent, callers }) => { assert.equal((await knock('/runner', { body: phone.sealed(rules).bytes })).status, 404); assert.equal(sent.length, 0); assert.deepEqual(callers, ['203.0.113.7']); }, { calm: false });
both('a home with more addresses than anybody can count is one place', async ({ knock, phone, callers, heard }) => {
  const from = where => knock('/runner', { body: phone.sealed(rules).bytes, headers: { 'cf-connecting-ip': where } }); for (const where of ['2001:db8:1:2::1', '2001:db8:1:2:ffff:0:0:9', '2001:db8:1:3::1', '203.0.113.7']) assert.equal((await from(where)).status, 200, where);
  const [one, same, other, old] = callers; assert.equal(one, same); assert.notEqual(one, other); assert.equal(old, '203.0.113.7'); assert.equal(heard.length, 4);
  for (const where of ['somebody', '203.0.113.7, 198.51.100.1']) assert.equal((await from(where)).status, 404, "what isn't an address gets no further"); assert.equal(heard.length, 4);
});
both('when nobody is there it says the same as ever', async ({ knock, phone, stop }) => { stop(); const r = await knock('/runner', { body: phone.sealed(rules).bytes }); assert.equal(r.status, 404); assert.equal(await r.text(), ''); });
test('the totals are for this computer, and what comes through the tunnel is not', () => edge(async ({ key, ports }) => {
  const totals = headers => fetch(`http://127.0.0.1:${ports[1]}/totals`, { headers: { authorization: `Bearer ${key}`, ...headers } }).then(r => r.status);
  assert.equal(await totals(), 200); assert.equal(await totals({ 'cf-ray': 'x' }), 404); assert.equal(await totals({ 'CF-Worker': 'x' }), 404);
}));
test('Cloudflare is told of two doors on this computer, and keeps no log', () => {
  const c = config({ services: { RUNNER: 'a', ANSWERS: 'b' } });
  assert.deepEqual(c.vpc_services, [{ binding: 'RUNNER', service_id: 'a' }, { binding: 'ANSWERS', service_id: 'b' }]); assert.deepEqual(Object.values(SERVICES).map(s => s.port), [8790, 8789]);
  assert.equal(c.observability.enabled, false); assert.equal(c.preview_urls, false); assert.equal(c.ratelimits[0].name, 'KNOCKS');
});

/** The setup, with a pretend Cloudflare in place of the real one. It writes down what it was asked for. */
function setup(t, { taken = false } = {}) {
  const home = mkdtempSync(join(tmpdir(), 'detour-')), bin = join(home, 'bin'), log = join(home, 'asked'), ids = ['1', '2', '3'].map(n => `${n.repeat(8)}-aaaa-4aaa-8aaa-${n.repeat(12)}`); t.after(() => rmSync(home, { recursive: true, force: true }));
  mkdirSync(bin); cpSync(new URL('../edge', import.meta.url), join(home, 'edge'), { recursive: true }); writeFileSync(join(home, 'package.json'), '{"type":"module"}');
  writeFileSync(join(bin, 'npx'), `#!/bin/sh
shift 2; echo "$*" >> "${log}"
case "$*" in
  "deployments list"*) ${taken ? 'exit 0' : 'exit 1'} ;;
  "tunnel create"*) echo "ID: ${ids[0]}" ;;
  "vpc service create detour-runner"*) echo "Created VPC service: ${ids[1]}" ;;
  "vpc service create"*) echo "Created VPC service: ${ids[2]}" ;;
  deploy*) echo "https://detour.somebody.workers.dev" ;;
esac
`); chmodSync(join(bin, 'npx'), 0o755);
  const run = (...args) => { const r = spawnSync(process.execPath, [join(home, 'edge/open.mjs'), ...args], { env: { ...process.env, PATH: `${bin}:${process.env.PATH}` }, encoding: 'utf8' }); return { code: r.status, said: r.stdout + r.stderr }; };
  return { run, ids, home, asked: () => existsSync(log) ? readFileSync(log, 'utf8').trim().split('\n') : [] };
}
test('setting it up makes each thing once, says nothing about whose it is, and takes it all down again', t => {
  const { run, ids, home, asked } = setup(t), first = run(), notes = join(home, '.runtime/edge/made.json'); assert.equal(first.code, 0, first.said);
  assert.deepEqual(JSON.parse(readFileSync(notes, 'utf8')), { services: { RUNNER: ids[1], ANSWERS: ids[2] }, tunnel: ids[0], host: 'detour.somebody.workers.dev' });
  for (const file of ['made.json', 'wrangler.json']) assert.equal(statSync(join(home, '.runtime/edge', file)).mode & 0o777, 0o600, file);
  for (const secret of [...ids, 'somebody']) assert.ok(!first.said.includes(secret));
  assert.ok(asked().filter(a => a.startsWith('vpc')).every(a => a.includes('--ipv4 127.0.0.1 --http-port 87')));
  const before = asked().length; assert.equal(run().code, 0); assert.deepEqual(asked().slice(before).map(a => a.split(' ')[0]), ['deploy'], 'the second time only puts the Worker in place');
  const until = asked().length; assert.equal(run('--close').code, 0); assert.deepEqual(asked().slice(until).map(a => a.split(' ').slice(0, 3).join(' ')), ['delete --name detour', 'vpc service delete', 'vpc service delete', `tunnel delete ${ids[0]}`]); assert.ok(!existsSync(notes));
});
test('a domain of your own comes first, the addresses before it go on working, and none of them is printed', t => {
  const { run, home, asked } = setup(t), read = f => JSON.parse(readFileSync(join(home, '.runtime/edge', f), 'utf8')); assert.equal(run().code, 0); assert.equal(read('wrangler.json').routes, undefined); assert.equal(front(read('made.json')), 'detour.somebody.workers.dev');
  for (const [at, all] of [['walk.example.com', ['walk.example.com']], ['sweet.example.org', ['sweet.example.org', 'walk.example.com']], [null, ['sweet.example.org', 'walk.example.com']], ['walk.example.com', ['walk.example.com', 'sweet.example.org']]]) {
    const r = run(...at ? ['--at', at] : []); assert.equal(r.code, 0, r.said); assert.deepEqual(read('wrangler.json').routes, all.map(pattern => ({ pattern, custom_domain: true }))); assert.equal(read('wrangler.json').workers_dev, true); assert.equal(front(read('made.json')), all[0]); assert.ok(!/example\.(com|org)/.test(r.said));
  }
  const before = asked().length; for (const bad of ['detour.somebody.workers.dev', 'https://walk.example.com', 'walk.example.com/x', '*.example.com', 'walk', '']) assert.equal(run('--at', bad).code, 1, bad); assert.equal(asked().length, before, 'and nothing was asked of Cloudflare');
});
test('the runner at Cloudflare is told which domain is its own', () => { const c = at => config({ services: {}, cloud: { image: 'x', on: true }, at }); assert.deepEqual(c(['walk.example.com', 'old.example.com']).vars, { AT: 'cloud', OWN: 'walk.example.com' }); assert.deepEqual(c().vars, { AT: 'cloud' }); });
test("it leaves a Worker alone that it didn't make", t => { const { run, asked } = setup(t, { taken: true }), r = run(); assert.equal(r.code, 1); assert.match(r.said, /isn't ours/); assert.equal(asked().length, 1); });
test('the tunnel comes back when it stops, until the runner does, and its key is on no command line', async () => {
  const runs = [], run = (cmd, args) => { const child = new EventEmitter(); runs.push({ child, args }); return child; }, log = [];
  const tunnel = dig({ tunnel: 'one' }, { run, again: 5, log: l => log.push(l) }); assert.equal(runs.length, 1); assert.deepEqual(runs[0].args.slice(-3), ['tunnel', 'run', 'one']); assert.ok(!runs[0].args.includes('--token'));
  runs[0].child.emit('close'); await new Promise(ok => setTimeout(ok, 40)); assert.equal(runs.length, 2); assert.equal(log.length, 1);
  tunnel.fill(); runs[1].child.emit('close'); await new Promise(ok => setTimeout(ok, 40)); assert.equal(runs.length, 2);
});
