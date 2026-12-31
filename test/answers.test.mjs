// What can be opened to the network, and the collector behind one of its two doors. Each test names the item it guards. The runner's own door is in sealed.test.mjs.
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { mkdtempSync, readFileSync, rmSync, statSync } from 'node:fs';
import net from 'node:net';
import { networkInterfaces, tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { pathToFileURL } from 'node:url';
import { address, loadKey, withHome } from '../answers/lan.mjs';
import { createModel } from '../agent/model.mjs';
import { createAnswers, isAnswer, newKey, total } from '../answers/server.mjs';
import { simulate, TRUTH } from '../answers/simulate.mjs';
import { start } from '../dev.mjs';
import { createPhone } from './phone.mjs';
import { SAMPLES } from './samples.mjs';
import { PEN, go, no } from './world.mjs';

const rules = JSON.parse(readFileSync(new URL('../shared/answers.json', import.meta.url))), key = newKey(), runnerKey = newKey(), weather = async () => SAMPLES.clear, ports = [0, 0, 0, 0];
const send = (url, body, auth = `Bearer ${key}`) => fetch(`${url}/answers`, { method: 'POST', headers: auth ? { authorization: auth } : {}, body: typeof body === 'string' ? body : JSON.stringify(body) }).then(r => r.status);
async function collector(body) {
  const server = createAnswers({ key }); await new Promise(ok => server.listen(0, '127.0.0.1', ok));
  try { await body(`http://127.0.0.1:${server.address().port}`, server); } finally { server.close(); server.closeAllConnections(); }
}

/** Starts everything the way `npm start` does, and writes down every address anything in here listens on. */
async function started(options, body) {
  const heard = [], listen = net.Server.prototype.listen; net.Server.prototype.listen = function (...args) { this.once('listening', () => heard.push(this)); return listen.apply(this, args); };
  try { const s = await start({ weather, key, runnerKey, ports, ...options }); try { return await body(s, heard); } finally { s.close(); } } finally { net.Server.prototype.listen = listen; }
}
test('S1: nothing is reachable from the network unless asked', () => started({}, async (s, heard) => {
  assert.equal(heard.length, 5); for (const server of heard) assert.equal(server.address().address, '127.0.0.1');
}));
test('without an account, the same rules judge every call, and none of them goes to Swytchcode', () => started({ offline: true, model: no, gate: () => { throw new Error('a live call'); } }, async s => {
  const phone = createPhone({ url: `http://127.0.0.1:${s.door.address().port}`, key: runnerKey }), trip = randomUUID().toUpperCase(), leave = `${new Date().toISOString().slice(0, 19)}Z`;
  const back = async () => { for (let n; ; await new Promise(ok => setTimeout(ok, 100))) if ((n = await phone.ask({ v: 1, do: 'news', trip })).state !== 'out') return n; };
  await phone.ask(PEN.order(go({ trip, leave }), 950, Date.now())); assert.equal((await back()).order.state, 'waiting'); assert.equal(s.orders.length, 0, 'nothing before the walk');
  assert.equal((await phone.ask({ v: 1, do: 'off', trip })).order.state, 'placed'); assert.deepEqual(s.orders.map(o => o.items), [['dumplings']]);
}));
test('S2: opened to the network, every request needs the key', () => collector(async url => {
  const good = rules.good[2];
  for (const auth of [null, '', 'Bearer', `Bearer ${newKey()}`, key, `bearer ${key}`, `Bearer ${key}x`, `Bearer ${key.slice(0, -1)}`]) assert.equal(await send(url, good, auth), 401, String(auth).slice(0, 12));
  assert.equal(await send(url, good), 204);
  assert.equal((await fetch(`${url}/totals`)).status, 401);
  assert.throws(() => createAnswers({ key: 'short' })); assert.throws(() => createAnswers({}));
}));
test("S3: opened to it, only the runner's door, the answers and the friends' boxes are, and the market and the page for tricks stay on this computer", () => started({ lan: true }, async (s, heard) => {
  const name = server => Object.keys(s).find(k => s[k] === server); assert.deepEqual(heard.filter(x => x.address().address !== '127.0.0.1').map(name).sort(), ['answers', 'door', 'friends']); assert.equal(s.shop.address().address, '127.0.0.1');
  const ip = address(), reach = server => new Promise(ok => { const c = net.connect(server.address().port, ip).on('connect', () => { c.destroy(); ok(true); }).on('error', () => ok(false)); });
  if (ip) { for (const server of [s.shop, s.tries]) assert.equal(await reach(server), false); for (const server of [s.answers, s.door, s.friends]) assert.equal(await reach(server), true, 'the check itself works'); }
  const knock = authorization => fetch(`http://127.0.0.1:${s.friends.address().port}/friends`, { method: 'POST', headers: { 'content-type': 'application/json', ...(authorization && { authorization }) }, body: JSON.stringify({ v: 1, do: 'read', boxes: ['A'.repeat(22)] }) }).then(r => r.status);
  assert.deepEqual([await knock(), await knock(`Bearer ${runnerKey}`), await knock(`Bearer ${key}`)], [404, 404, 200], "and there, too, it takes the app's key");
}));
test('the model has to be on this computer too', () => { for (const url of ['http://192.168.1.20:8791/v1', 'https://api.example.com/v1', 'http://localhost.example/v1']) assert.throws(() => createModel({ url }), /on this computer/); });
/** A folder of its own, gone when the test is. */
const drawer = t => { const path = mkdtempSync(join(tmpdir(), 'detour-')); t.after(() => rmSync(path, { recursive: true, force: true })); return pathToFileURL(`${path}/`); };
test('the runner has a key of its own, because the answers\' key crosses the Wi-Fi in the open', t => {
  const folder = drawer(t), [answers, runner] = [loadKey(folder), loadKey(folder, 'runner-key')];
  assert.notEqual(answers, runner); assert.equal(loadKey(folder, 'runner-key'), runner); assert.equal(statSync(new URL('runner-key', folder)).mode & 0o777, 0o600);
});
test('S4: the key is never printed, and only its owner can read the file', async t => {
  const folder = drawer(t), first = loadKey(folder);
  assert.match(first, /^[\w-]{43}$/); assert.equal(loadKey(folder), first, 'made once'); assert.notEqual(newKey(), newKey());
  assert.equal(statSync(new URL('key', folder)).mode & 0o777, 0o600);
  const code = `import{createAnswers}from${JSON.stringify(new URL('../answers/server.mjs', import.meta.url).href)};const s=createAnswers({key:process.env.K});s.listen(0,'127.0.0.1',async()=>{const u='http://127.0.0.1:'+s.address().port+'/answers';for(const[a,b]of[['Bearer '+process.env.K,'{"a":true,"q":"worth","v":1}'],['Bearer nope','{}'],['Bearer '+process.env.K,'garbage']])await fetch(u,{method:'POST',headers:{authorization:a},body:b});process.exit()})`;
  const out = await new Promise(ok => { let text = ''; const p = spawn(process.execPath, ['--input-type=module', '-e', code], { env: { ...process.env, K: key } }); p.stdout.on('data', d => text += d); p.stderr.on('data', d => text += d); p.on('exit', () => ok(text)); });
  assert.equal(out, '', 'the collector prints nothing at all');
  for (const line of readFileSync(new URL('../dev.mjs', import.meta.url), 'utf8').split('\n').filter(l => l.includes('console.'))) assert.doesNotMatch(line, /\$\{[^}]*key/i, '`npm start` says where the keys are and not what they are');
  const ignored = readFileSync(new URL('../.gitignore', import.meta.url), 'utf8').split('\n'); for (const line of ['.runtime', 'ios/Local.xcconfig']) assert.ok(ignored.includes(line));
});
test('S5: long, broken and slow requests are turned away', () => collector(async (url, server) => {
  assert.equal(await send(url, 'x'.repeat(300)), 413);
  for (const body of ['', '{', 'null', '"yes"']) assert.equal(await send(url, body), 400, body);
  const { port } = server.address(), slow = net.connect(port, '127.0.0.1');
  slow.on('error', () => {}); slow.write(`POST /answers HTTP/1.1\r\nhost: x\r\nauthorization: Bearer ${key}\r\ncontent-length: 40\r\n\r\n{`);
  const dropped = await new Promise(ok => { slow.on('close', () => ok(true)).resume(); setTimeout(ok, 6500, false).unref(); }); slow.destroy();
  assert.ok(dropped, 'a half-sent answer is dropped');
  assert.equal(await send(url, rules.good[2]), 204, 'still working afterwards');
}));

test('it takes exactly the message the app shows, and nothing that could name someone', () => collector(async url => {
  for (const m of rules.good) { assert.ok(isAnswer(m)); assert.equal(await send(url, m), 204); }
  for (const { why, message } of rules.bad) { assert.ok(!isAnswer(message), why); assert.equal(await send(url, message), 400, why); }
}));
test('no total is shown under 1,000 answers', () => { assert.equal(total({ yes: 500, no: 499 }), null); assert.equal(total({}), null); assert.equal(total({ yes: 500, no: 500 }).share, 0.5); });
test('the lies cancel out: 3,000 made-up phones give back the truth they were built with', async () => {
  const { totals } = await simulate(3000);
  // Four standard errors, so luck alone fails this about once in 3,000 runs.
  for (const [k, truth] of Object.entries(TRUTH)) assert.ok(Math.abs(totals[k].share - truth) < totals[k].give * 2.04, `${k}: ${totals[k].share} for ${truth}`);
});
test('setting the address keeps everything else in the file', () => {
  const before = 'DEVELOPMENT_TEAM = ABC\nSWEETWALK_HOME = old:1\n// note\nSWEETWALK_KEY = oldkey\n';
  const lines = { home: '10.0.0.2:8789', key: 'k', runner: '10.0.0.2:8790', runnerKey: 'r' }, after = 'DEVELOPMENT_TEAM = ABC\n// note\nSWEETWALK_HOME = 10.0.0.2:8789\nSWEETWALK_KEY = k\nSWEETWALK_RUNNER = 10.0.0.2:8790\nSWEETWALK_RUNNER_KEY = r\n';
  assert.equal(withHome(before, lines), after); assert.equal(withHome(after, lines), after);
  // Friends come on top where there's a server for them. Apple only looks after links of a real domain, so only then is the app signed for them, and nothing of that stays behind.
  const near = withHome(before, { ...lines, friends: '10.0.0.2:8792' }), far = withHome(near, { ...lines, friends: 'walk.example.com' }); assert.equal(near, `${after}SWEETWALK_FRIENDS = 10.0.0.2:8792\n`); assert.equal(far, `${after}SWEETWALK_FRIENDS = walk.example.com\nSWEETWALK_RIGHTS = SweetWalk/Friends.entitlements\n`); assert.equal(withHome(far, lines), after);
  for (const odd of ['10.0.0.2', 'localhost:8792', 'walk.example.com:8792']) assert.ok(!withHome('', { ...lines, friends: odd }).includes('RIGHTS'), odd);
  // Each line reaches the app: a setting, empty unless that file sets it, and a name in the app's own list.
  const project = readFileSync(new URL('../ios/project.yml', import.meta.url), 'utf8'), empty = readFileSync(new URL('../ios/SweetWalk.xcconfig', import.meta.url), 'utf8');
  for (const [setting, name] of [['SWEETWALK_HOME', 'SweetWalkHome'], ['SWEETWALK_KEY', 'SweetWalkKey'], ['SWEETWALK_RUNNER', 'SweetWalkRunner'], ['SWEETWALK_RUNNER_KEY', 'SweetWalkRunnerKey'], ['SWEETWALK_FRIENDS', 'SweetWalkFriends'], ['SWEETWALK_RIGHTS', 'SweetWalkRights'], ['SWEETWALK_MAIL', 'SweetWalkMail'], ['SWEETWALK_GOOGLE', 'SweetWalkGoogle'], ['SWEETWALK_FACEBOOK', 'SweetWalkFacebook']]) { assert.ok(project.includes(`        ${name}: $(${setting})\n`), name); assert.match(empty, new RegExp(`^${setting} =$`, 'm')); }
});
test('a network address is found without the ones that lead nowhere', () => assert.equal(address({ lo0: [{ family: 'IPv4', internal: true, address: '127.0.0.1' }], en0: [{ family: 'IPv6', internal: false, address: 'fe80::1' }, { family: 'IPv4', internal: false, address: '169.254.1.1' }, { family: 'IPv4', internal: false, address: '10.0.0.4' }] }), '10.0.0.4'));
