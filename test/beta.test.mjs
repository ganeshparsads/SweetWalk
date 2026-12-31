// People ask for the beta on the page at the address itself. This goes the whole way: the form, the door, the list, and the owner who reads it. Nobody's address may turn up anywhere else on that way.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import test from 'node:test';
import { newKey } from '../answers/server.mjs';
import { MOST } from '../edge/beta.mjs';
import { WORDS } from '../edge/front.mjs';
import { leads } from '../edge/image.mjs';
import front from '../edge/inside.mjs';
import { HOMES } from '../edge/share.mjs';
import { ALEX, CASES, JO, SAM } from './beta.mjs';
import { cloud, storage } from './cloud.mjs';
import { kept } from './kept.mjs';
import { createPhone } from './phone.mjs';

const HOME = 'https://detour.example', FORM = 'application/x-www-form-urlencoded', LANGS = Object.keys(WORDS), OURS = { 'sec-fetch-site': 'same-origin', origin: HOME };
const said = mail => new URLSearchParams({ mail }).toString();
/** The server, with whoever knocks at the front of it. Nothing here needs the runner's container, so one that starts is a mistake. */
function server(vars = {}) {
  const keys = { RUNNER_KEY: newKey(), ANSWERS_KEY: newKey(), OWNER_KEY: newKey() }, knocks = [], calm = { is: true }, env = { AT: 'cloud', ...keys, ...vars, KNOCKS: { limit: async ({ key }) => { knocks.push(key); return { success: calm.is }; } } }, it = cloud({ env, serve: async () => { throw new Error('nobody should wake'); } }); Object.assign(env, it.space);
  const send = (body, { url = `${HOME}/`, method = 'POST', lang = 'en', type = FORM, at = env, ...headers } = {}) => front.fetch(new Request(url, { method, headers: { 'accept-language': lang, 'cf-connecting-ip': '203.0.113.7', ...(type && { 'content-type': type }), ...headers }, ...(body !== undefined && { body }) }), at);
  const asks = key => async say => { const phone = createPhone({ url: '', key }), { id, bytes } = phone.sealed(say), r = await send(bytes, { url: `${HOME}/runner`, type: 'application/octet-stream' }); return r.status === 200 ? phone.opened(Buffer.from(await r.arrayBuffer()), id) : null; };
  return { it, env, keys, knocks, calm, send, asks, signs: (mail, more) => send(said(mail), { ...OURS, ...more }), rows: () => it.names.has('beta the one') ? it.rows('beta', 'SELECT * FROM beta').map(r => ({ ...r })) : [] };
}

for (const [name, work] of Object.entries(CASES)) test(name, () => work(storage()));

test('site: somebody signs up, the owner reads who it was, and takes them off again', async () => {
  for (const lang of LANGS) {
    const s = server(), w = WORDS[lang], tell = s.asks(s.keys.OWNER_KEY), page = await (await s.send(undefined, { method: 'GET', type: null, lang })).text(), [, method, action] = page.match(/<form method="(\w+)" action="([^"]+)">/), [, name] = page.match(/<form [^]*?<input [^>]*name="(\w+)"/);
    // What the browser would send is read off the page, so the two sides can't drift apart.
    assert.equal(page.match(/<form [^]*<\/form>/)[0].match(/<input|<select|<textarea/g).length, 1); const r = await s.send(new URLSearchParams({ [name]: JO }).toString(), { ...OURS, lang, method: method.toUpperCase(), url: new URL(action, HOME).href }), html = await r.text(); assert.equal(r.status, 200); assert.ok(html.includes(`<html lang="${lang}">`) && html.includes(w.done.text)); assert.ok(!html.includes('<form'));
    const day = new Date().toISOString().slice(0, 10); assert.deepEqual(await tell({ v: 1, do: 'beta' }), { rows: [{ mail: JO, day }], next: null }); assert.deepEqual(await tell({ v: 1, do: 'beta', forget: JO }), { gone: 1 }); assert.deepEqual(await tell({ v: 1, do: 'beta' }), { rows: [], next: null });
  }
});
test('site: whoever is on the list already gets the same answer to the last letter', async () => {
  const s = server(), heard = async r => [r.status, Object.fromEntries(r.headers), createHash('sha256').update(await r.text()).digest('hex')], first = await heard(await s.signs(JO)); assert.deepEqual(await heard(await s.signs(JO)), first); assert.deepEqual(await heard(await s.signs(SAM)), first); assert.deepEqual(await heard(await s.signs(` ${JO.toUpperCase()}`)), first); assert.equal(s.rows().length, 2);
});
test('site: an address is on the list and nowhere else: not on a page, in a log, in an address or with any other object', async t => {
  const heard = []; for (const how of ['log', 'info', 'warn', 'error', 'debug']) t.mock.method(console, how, (...all) => heard.push(all.join(' ')));
  const s = server(), odd = 'zebra-nobody@sweetwalk.example', pages = []; for (const mail of [odd, `${odd}"><script>alert(1)</script>`, `zebra-nobody ${'x'.repeat(300)}`]) { const r = await s.signs(mail); pages.push(JSON.stringify([...r.headers]), await r.text()); }
  const broken = { ...s.env, CLOUD_BETA: { getByName: () => ({ fetch: async (_, { body }) => { throw new Error(body); } }) } }, r = await s.signs(odd, { at: broken }); assert.equal(r.status, 503, 'even when it breaks'); pages.push(await r.text());
  for (const text of [...pages, ...heard, JSON.stringify(s.knocks), JSON.stringify(s.it.log), JSON.stringify(await s.asks(s.keys.OWNER_KEY)({ v: 1, do: 'log', since: 0 }))]) assert.ok(!text.includes('zebra-nobody'), text.slice(0, 200));
  const holds = [...s.it.names].filter(([, one]) => one.storage.db.prepare("SELECT name FROM sqlite_master WHERE type = 'table'").all().some(({ name }) => JSON.stringify(one.storage.db.prepare(`SELECT * FROM "${name}"`).all()).includes('zebra-nobody'))).map(([name]) => name); assert.deepEqual(holds, ['beta the one']);
  assert.deepEqual(s.it.rows('beta', "SELECT name FROM sqlite_master WHERE type = 'table'").map(r => r.name), ['beta'], 'and nothing else is in there');
});
test("site: only the owner's key reads the list or takes anybody off it", async () => {
  const s = server(); await s.signs(JO); for (const key of [s.keys.RUNNER_KEY, s.keys.ANSWERS_KEY, newKey()]) for (const more of [{}, { after: '' }, { forget: JO }, { forget: 'all' }]) assert.equal(await s.asks(key)({ v: 1, do: 'beta', ...more }), null); assert.equal(s.rows().length, 1);
  for (const [path, how] of [['/beta', { method: 'GET', type: null }], ['/beta', {}], ['/?mail=all', { method: 'GET', type: null }], ['/beta', { url: 'https://beta.internal/' }]]) { const text = await (await s.send(how.method ? undefined : said(SAM), { ...OURS, url: `${HOME}${path}`, ...how })).text(); assert.ok(!text.includes(JO), path); }
  assert.equal(await s.asks(s.keys.OWNER_KEY)({ v: 2, do: 'beta' }), null); assert.ok(!s.it.names.has('runner the one') || !s.it.log.some(l => l.started), 'and nobody wakes for it');
});
test('site: only a form on our own page may post, and everything else gets what nonsense gets', async () => {
  const s = server(), body = said(JO), empty = async (what, r) => { assert.deepEqual([r.status, (await r.text()).length, [...r.headers]], [404, 0, []], what); };
  for (const [what, how] of Object.entries({
    'from another website': { 'sec-fetch-site': 'cross-site', origin: 'https://other.example' }, 'from a neighbor of ours': { 'sec-fetch-site': 'same-site', origin: 'https://other.detour.example' }, 'typed into the address': { 'sec-fetch-site': 'none' }, 'one that says it is ours and names another': { 'sec-fetch-site': 'same-origin', origin: 'https://other.example' }, 'without a word of where from': {}, 'an old browser on another website': { origin: 'https://other.example' }, 'an old browser that hides where': { origin: 'null' },
    'another type': { ...OURS, type: 'application/json' }, 'no type': { ...OURS, type: null }, 'a file': { ...OURS, type: 'multipart/form-data; boundary=x' }, 'with something behind the address': { ...OURS, url: `${HOME}/?mail=x` }, 'not over https': { ...OURS, url: 'http://detour.example/', origin: 'http://detour.example' }, 'at another page': { ...OURS, url: `${HOME}/privacy` }, 'another way': { ...OURS, method: 'PUT' },
  })) await empty(what, await s.send(body, how));
  for (const [what, wrong] of Object.entries({ 'nothing in it': '', 'another name': `email=${JO}`, 'two of them': `${body}&${said(SAM)}`, 'more than it asks for': `${body}&name=Jo`, 'more than a kilobyte': `${body}${'%20'.repeat(400)}` })) await empty(what, await s.send(wrong, OURS)); assert.deepEqual(s.rows(), []);
  // An older browser only names the address, and that has to be ours.
  assert.equal((await s.send(body, { origin: HOME })).status, 200); assert.equal(s.rows().length, 1);
});
test('site: a flood ends at the door, and whoever wrote no address hears so and may try again', async () => {
  const s = server(); s.calm.is = false; assert.equal((await s.signs(JO)).status, 404); assert.deepEqual([s.knocks, s.rows()], [['203.0.113.7'], []]); s.calm.is = true;
  for (const lang of LANGS) for (const wrong of ['', 'jo-madeup', `${'j'.repeat(240)}@sweetwalk.example`, '<b>jo</b>@sweetwalk.example']) { const r = await s.signs(wrong, { lang }), html = await r.text(); assert.equal(r.status, 400); assert.ok(html.includes(`<h1 class="title big"><b>${WORDS[lang].wrong.title}</b>`) && html.includes(`<form method="post" action="${HOMES[lang]}">`)); assert.ok(!wrong || !html.includes(wrong)); assert.match(r.headers.get('content-security-policy'), /form-action 'self'/); }
  assert.deepEqual(s.rows(), []); assert.ok(MOST.all <= 10_000 && MOST.day <= MOST.all, 'Apple takes no more');
});
test('site: where there is somewhere better to go, or nowhere to keep it, nobody is asked for an address', async () => {
  for (const vars of [{ BETA_URL: 'https://testflight.apple.com/join/AbCd1234' }, { STORE_URL: 'https://apps.apple.com/us/app/sweet-walk/id1234567890' }]) { const s = server(vars); assert.ok(!(await (await s.send(undefined, { method: 'GET', type: null })).text()).includes('<form')); assert.equal((await s.signs(JO)).status, 404); assert.deepEqual(s.rows(), []); }
  const s = server(), { CLOUD_BETA, ...without } = s.env; assert.ok(CLOUD_BETA); assert.ok(!(await (await s.send(undefined, { method: 'GET', type: null, at: without })).text()).includes('<form')); assert.equal((await s.signs(JO, { at: without })).status, 404);
});
test("site: the runner's container has no way to the list", async () => {
  for (const from of ['edge/start.mjs', 'edge/post.mjs']) assert.ok(!leads(from).some(file => /beta/.test(file)), from);
  await kept(async c => {
    const r = await front.fetch(new Request(`${HOME}/`, { method: 'POST', headers: { 'content-type': FORM, ...OURS }, body: said(ALEX) }), c.env); assert.equal(r.status, 200); await c.ask({ v: 1, do: 'rules' }); await c.ask({ v: 1, do: 'go', trip: '6F1C1C62-6C55-4E0B-9B52-0F6D0E1B7A11', want: 'dumplings', items: [], place: { name: 'Lucky Fold', site: 'https://luckyfold.example/', area: '45.52,-122.68' }, leave: `${new Date(Date.now() + 18e5).toISOString().slice(0, 19)}Z`, minutes: 14 }); await c.back(); assert.ok(c.starts() >= 1);
    // These are all the names that lead anywhere from in there, and what it's told when it starts. None of them knows of the list, whatever it's asked.
    const doors = c.log.filter(l => l.intercepts), names = [...new Set(doors.map(l => l.intercepts))]; assert.ok(names.length >= 1 && !names.some(name => /beta/.test(name)), names.join()); assert.ok(!JSON.stringify(c.log.filter(l => l.started)).includes('BETA'));
    for (const { intercepts, to } of doors) for (const path of ['', 'beta', 'log', 'read']) for (const say of [{ v: 1, do: 'beta' }, { v: 1, do: 'beta', forget: 'all' }, { mail: SAM }, { after: '' }]) { const r = await to.fetch(new Request(`http://${intercepts}/${path}`, { method: 'POST', body: JSON.stringify(say) }), c.env).catch(() => null), text = await r?.text() ?? ''; assert.ok(!text.includes(ALEX), `${intercepts}/${path}`); }
    assert.deepEqual(c.rows('beta', 'SELECT mail FROM beta').map(r => r.mail), [ALEX]); assert.ok(!c.heard.join().includes(ALEX));
  });
});
