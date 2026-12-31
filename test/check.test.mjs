// The knock at every door (edge/check.mjs), against our whole server on this computer, and against the same one with a door left open.
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { OPEN, knocks, main, strangers, told } from '../edge/check.mjs';
import front from '../edge/inside.mjs';
import { CARDS, HOME, ROBOTS } from '../edge/share.mjs';
import { FILES } from '../edge/shown.mjs';
import { DOORS } from '../edge/worker.mjs';
import { createFront } from '../server/front.mjs';
import { kept } from './kept.mjs';
import { listen } from './project.mjs';

/** Our server at a port on this computer. `change` stands in front of it and may answer in its place, which is what a mistake would do. */
const at = (body, change = () => null) => kept(async c => {
  const server = createFront(async request => {
    // Each of the two gets a request of its own. Of a cloned one, whoever stops listening halfway waits for the other for ever.
    const { url, method } = request, bytes = method === 'POST' ? Buffer.from(await request.arrayBuffer()) : null, anew = more => new Request(url, { method, headers: { ...Object.fromEntries(request.headers), ...more }, ...(bytes?.length && { body: bytes }) });
    return await change(anew(), c) || front.fetch(anew({ 'cf-connecting-ip': '203.0.113.7' }), c.env);
  }), url = `http://127.0.0.1:${await listen(server)}`; try { return await body(url, c); } finally { server.close(); server.closeAllConnections(); }
});
/** A real message from a phone of that server, two minutes old. */
const old = c => c.phone.sealed({ v: 1, do: 'rules' }, { at: Date.now() - 120_000 }).bytes;
const says = (body, status = 200, headers = {}) => new Response(body, { status, headers });

test('at our own server every address gives a stranger the same empty 404, and only the pages for everybody answer', () => at(async (url, c) => {
  const r = await strangers(url, { old: old(c) }); assert.deepEqual(r, { up: true, calm: true, open: [], pages: ['/', '/es', '/robots.txt', '/sitemap.xml', '/privacy', '/favicon.ico', '/friend', '/try'], pictures: 0, wrong: [], tried: knocks({ old: old(c) }).length }); assert.ok(r.tried > 70 && r.tried < 200, `${r.tried} is a lot, and fewer than one network may knock in a minute`);
  assert.deepEqual([c.starts(), c.orders(), c.asked], [0, [], []], 'and nobody was even woken'); assert.match(told(r).join('\n'), /✔ Every answer was the same empty 404\.\n {2}No page names a picture for links to it\.\n {2}Open to everybody, on purpose: \/, \/es, \/robots\.txt, \/sitemap\.xml, \/privacy, \/favicon\.ico, \/friend, \/try$/);
}));
test('a door left open is found, whichever way it is open', async () => {
  const path = r => new URL(r.url).pathname, has = (r, name) => r.headers.get(name) !== null, WAYS = {
    'the log for anybody': [r => path(r) === '/log' && says('{"lines":[]}'), ['GET /log, opened in a browser: 200 and 12 letters', 'POST /log, without a key: 200 and 12 letters', 'POST /log, with a wrong key: 200 and 12 letters']],
    'answers without a key': [r => path(r) === '/answers' && r.method === 'POST' && !has(r, 'authorization') && r.headers.get('content-type') === 'application/json' && r.text().then(t => t.startsWith('{') ? says(null, 204) : null), ['POST /answers, without a key: 204']],
    'letters with any key': [r => path(r) === '/friends' && has(r, 'authorization') && says('{"boxes":[]}'), ['POST /friends, with a wrong key: 200 and 12 letters']],
    'a no that says why': [r => path(r) === '/round' && r.method === 'POST' && says('Wrong key', 404), ['POST /round, without a key: 404 and 9 letters', 'POST /round, with a wrong key: 404 and 9 letters']],
    'a no with another number': [r => path(r) === '/.env' && says(null, 403), ['GET /.env, opened in a browser: 403']],
    'a form that any website may send': [r => path(r) === '/' && r.method === 'POST' && r.headers.get('content-type') === 'application/x-www-form-urlencoded' && r.headers.get('sec-fetch-site') !== 'same-origin' && says('Thank you'), ['POST /, with a form from another website: 200 and 9 letters', 'POST /, with a form from a neighbor: 200 and 9 letters', 'POST /, with a form from nowhere: 200 and 9 letters']],
    'a message that counts after its minute': [async (r, c) => path(r) === '/runner' && r.method === 'POST' && Buffer.from(await r.arrayBuffer()).equals(late.get(c)) && says('sealed'), ['POST /runner, with an old message from a real phone: 200 and 6 letters']],
  }, late = new Map();
  for (const [name, [change, want]] of Object.entries(WAYS)) await at(async (url, c) => { late.set(c, old(c)); const r = await strangers(url, { old: late.get(c) }); assert.deepEqual([r.up, r.calm, r.open], [true, true, want], name); assert.match(told(r).join('\n'), new RegExp(`✖ .*\\n${want.length} got an answer\\.`)); }, change);
});
test('empty answers show nothing where there is no server of ours, or when it stops listening', async () => {
  const nobody = createFront(async () => says(null, 404)), url = `http://127.0.0.1:${await listen(nobody)}`; try { const r = await strangers(url); assert.deepEqual([r.up, r.tried], [false, 0]); assert.match(told(r)[0], /^✖ There's no sign of our server here/); } finally { nobody.close(); nobody.closeAllConnections(); }
  let heard = 0; await at(async url => { const r = await strangers(url); assert.deepEqual([r.up, r.calm, r.open], [true, false, []]); assert.match(told(r).join('\n'), /✖ It stopped listening before the end/); }, () => ++heard > 20 && says(null, 404));
});
test("Cloudflare may put remarks above our robots.txt, and nothing but remarks", async () => {
  const front = (body, name = '/robots.txt', by = 'GET') => r => new URL(r.url).pathname === name && r.method === by && says(body), REMARKS = '# As a condition of accessing this website\n#\n\n  # search: building a search index\n';
  await at(async url => { const { open, wrong } = await strangers(url); assert.deepEqual([open, wrong], [[], []]); }, front(`${REMARKS}\n${ROBOTS}`));
  // Without our lines nobody is told where the sitemap is. That's no door, and it's wrong all the same.
  await at(async url => { const { open, wrong } = await strangers(url); assert.deepEqual([open, wrong], [[], ["robots.txt has nothing in it but remarks, so it doesn't say where our sitemap is"]]); }, front(REMARKS));
  for (const [many, ...is] of [[1, `${REMARKS}Disallow: /log\n`], [1, `${REMARKS}${ROBOTS}Disallow: /log\n`], [1, REMARKS, '/.env'], [1, REMARKS, '/robots.txt', 'POST']]) await at(async url => assert.equal((await strangers(url)).open.length, many, is.join(' ')), front(...is));
});
test('every page that names a picture for links to it is held to that: it is there, others may show it, and it has the size it says', async () => {
  const card = readFileSync(new URL(`../docs/art/share/${CARDS[0]}`, import.meta.url)), asked = [], place = (bytes = card) => ({ SHOWN: Object.fromEntries(FILES.map(name => [name, [bytes.length, 'print']])), FILES: { fetch: async url => { asked.push(new URL(url).pathname.slice(1)); return new Response(bytes); } } });
  const look = (files, change) => at(async (url, c) => { Object.assign(c.env, files); const { pictures, wrong, open } = await strangers(url); assert.deepEqual(open, []); return [pictures, [...new Set(wrong.map(line => line.replace(/that \/\w* names/, 'that a page names').replace(/^\/\w* names/, 'a page names')))], wrong.length]; }, change);
  // A stranger speaks no language, so it's the English one everywhere but on the page in Spanish.
  assert.deepEqual(await look(place()), [5, [], 0]); for (const name of CARDS.filter(name => !/-(?:friend|try)-es/.test(name))) assert.ok(asked.includes(name), name); assert.match(told({ up: true, calm: true, open: [], pages: [], pictures: 5, wrong: [], tried: 1 }).join('\n'), /✔ 5 pages name a picture for links to them, and each is there\./);
  const isCard = r => /^\/card/.test(new URL(r.url).pathname) && r.method === 'GET', CROSS = { 'content-type': 'image/png', 'cross-origin-resource-policy': 'cross-origin' }, turned = Buffer.from(card); turned.writeUInt32BE(630, 16);
  for (const [what, change] of [
    ["the picture that a page names isn't there: 404", r => isCard(r) && says(null, 404)], ['no other website may show the picture that a page names', r => isCard(r) && says(card, 200, { ...CROSS, 'cross-origin-resource-policy': 'same-origin' })],
    ...[says(card, 200, { ...CROSS, 'content-type': 'image/jpeg' }), says(turned, 200, CROSS), says(Buffer.concat([card, Buffer.alloc(300_000)]), 200, CROSS), says('not a picture', 200, CROSS)].map(r => ["the picture that a page names isn't a PNG of 1200 x 630 with 300000 bytes at most", q => isCard(q) && r.clone()]),
    ['a page names a picture at another address than ours', r => ['/', '/es', '/privacy', '/friend', '/try'].includes(new URL(r.url).pathname) && r.method === 'GET' && says('<p>Sweet Walk</p><meta property="og:image" content="https://pictures.example/a.png">', 200, { 'content-type': 'text/html' })],
  ]) assert.deepEqual(await look(place(), change), [5, [what], 5], what);
});
test('at our own address www in front leads to the same page, for good, and anywhere else nobody asks', async () => {
  const to = where => says(null, 301, { location: where }), look = (answer, base = HOME) => at(async url => {
    let asked = 0; const send = (where, init) => { const { host, pathname, search } = new URL(where); if (!host.startsWith('www.')) return fetch(`${url}${pathname}${search}`, init); asked++; assert.equal(where, 'https://www.sweetwalk.app/es?a=1'); return answer(); };
    const { up, open, wrong } = await strangers(base, { send }); assert.deepEqual([up, open], [true, []]); return [asked, wrong];
  });
  assert.deepEqual(await look(() => to(`${HOME}/es?a=1`)), [1, []]); assert.deepEqual(await look(() => to(`${HOME}/es?a=1`), 'https://walk.your.domain'), [0, []]);
  for (const [answer, status] of [[() => to(`${HOME}/`), 301], [() => to(`${HOME}/es`), 301], [() => to('https://somebody.example/es?a=1'), 301], [() => says(null, 302, { location: `${HOME}/es?a=1` }), 302], [() => says('<p>Sweet Walk</p>'), 200], [() => { throw new TypeError('fetch failed'); }, 'nothing']]) {
    const [asked, wrong] = await look(answer); assert.equal(asked, 1); assert.equal(wrong.length, 1, `${status}`); assert.ok(wrong[0].startsWith(`https://www.sweetwalk.app doesn't lead to the same page without the www: ${status}`), wrong[0]);
  }
});
test('a door that is new is tried without anybody adding it here', () => {
  const tried = knocks(); for (const [path, { key, mark }] of Object.entries(DOORS)) { const how = tried.filter(k => k[1] === path).map(k => k[0]); for (const what of ['opened in a browser', 'with nonsense', ...(mark ? ['without the mark that only Retell can make'] : ['with far too much', ...(key ? ['without a key', 'with a wrong key'] : ['with a message that a wrong key sealed', 'with an old message'])])]) assert.ok(how.includes(what), `${path} ${what}`); }
  for (const path of OPEN) assert.ok(tried.some(k => k[1] === path && k[2].method === 'POST'), path);
});
test('the command ends with 1 when something is open, and only takes an address it can knock at', async t => {
  const run = (...args) => new Promise(ok => { const p = spawn(process.execPath, ['--no-warnings', 'edge/check.mjs', ...args], { cwd: fileURLToPath(new URL('..', import.meta.url)), env: { PATH: process.env.PATH, HOME: '/nowhere' } }); let out = ''; for (const s of [p.stdout, p.stderr]) s.on('data', d => { out += d; }); p.on('close', code => ok({ code, out })); });
  const dir = mkdtempSync(join(tmpdir(), 'check-')), file = join(dir, 'old'); t.after(() => rmSync(dir, { recursive: true, force: true }));
  await at(async (url, c) => { writeFileSync(file, old(c)); const { code, out } = await run(url, '--old', file); assert.equal(code, 0, out); assert.ok(!out.includes(url), 'it prints no address'); });
  await at(async url => { const { code, out } = await run(url); assert.equal(code, 1); assert.match(out, /✖ GET \/log, opened in a browser: 200 and 2 letters/); }, r => new URL(r.url).pathname === '/log' && says('{}'));
  await at(async url => { const { code, out } = await run(url); assert.equal(code, 1); assert.match(out, /✖ Robots\.txt has nothing in it but remarks/); }, r => new URL(r.url).pathname === '/robots.txt' && r.method === 'GET' && says('# nothing\n'));
  for (const bad of [[], ['new.example'], ['http://new.example'], ['https://new.example/log'], ['https://new.example', '--old'], ['https://new.example', '--old', join(dir, 'nothing')]]) assert.equal(await main(bad, () => {}), 2, bad.join(' '));
  assert.equal(JSON.parse(readFileSync(new URL('../package.json', import.meta.url), 'utf8')).scripts.check, 'node edge/check.mjs');
});
