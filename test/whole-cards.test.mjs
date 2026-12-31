// A phone asks what a few places say about themselves, and everything that has a part in it is there: the object at Cloudflare with its shelf, the container, the rules, the reader and the websites. Only the internet isn't.
import assert from 'node:assert/strict';
import http from 'node:http';
import test from 'node:test';
import { count, dayOf } from '../agent/dated.mjs';
import { ANSWERS, createLink, keyFor, seal } from '../agent/sealed.mjs';
import { newKey } from '../answers/server.mjs';
import { start } from '../dev.mjs';
import { isCard } from '../server/card.mjs';
import { MONTH } from '../server/room.mjs';
import { createSellers } from '../server/sellers.mjs';
import { cloud } from './cloud.mjs';
import { LISTED, PHONE, SELLERS, at, kept } from './kept.mjs';
import { fileOf, layercake } from './layercake.mjs';
import { createPhone } from './phone.mjs';
import { listen } from './project.mjs';
import { SAMPLES } from './samples.mjs';
import { CART, PAGE, READS, square } from './sellers.mjs';
import { HOME, PEN, PUBLIC, TRIP, go } from './world.mjs';

const AREA = '45.52,-122.68', NAMES = { luckyfold: 'Lucky Fold', cornermarket: 'Corner Market', crumbandsons: 'Crumb & Sons', twoscoops: 'Two Scoops', secondchapter: 'Second Chapter', thekettle: 'The Kettle', thecellar: 'The Cellar' }, TOOL = 'detour.cards.read';
const today = () => new Date(Date.now()).toISOString().slice(0, 10), street = (...hosts) => hosts.map(h => ({ name: NAMES[h], site: `https://${h}.example/`, area: AREA })), about = (places, day = today()) => ({ v: 1, do: 'cards', day, places }), wait = ms => new Promise(ok => setTimeout(ok, ms));
/** Asks again for as long as there's more to come, as a phone does. */
const all = async (ask, say) => { for (let n = 0; n < 12; n++) { const said = await ask(say); if (!said?.more) return said; await wait(250); } throw new Error('There is always more'); };
/** Websites on this computer, under names that seem to be on the internet. Each request is written down. `inside` is where a name leads that leads into somebody's network. */
async function websites(answer, inside = {}) {
  const came = [], server = http.createServer((req, res) => { came.push(`${req.headers.host}${req.url}`); const said = req.url === '/robots.txt' ? '' : answer(req.headers.host, req.url); if (said === undefined) return; if (said === null) return res.writeHead(404).end(); res.writeHead(200, { 'content-type': 'text/html' }).end(said); }), port = await listen(server);
  return { came, close: () => { server.close(); server.closeAllConnections(); }, reader: { networks: () => [HOME], lookup: async host => ({ address: inside[host] ?? PUBLIC }), dial: where => ({ host: '127.0.0.1', port: where.host === '127.0.0.1' ? where.port : port }) } };
}

test('a phone asks about the whole street, and hears what each of them says about itself', () => kept(async ({ ask, asked, starts, heard }) => {
  const hosts = Object.keys(NAMES), say = about(street(...hosts)), { cards, more } = await all(ask, say), by = Object.fromEntries(hosts.map((h, i) => [h, cards[i]])); assert.equal(more, undefined);
  cards.forEach((card, i) => { assert.ok(card, hosts[i]); assert.ok(isCard(card, say.day, [`${hosts[i]}.example`]), JSON.stringify(card)); assert.equal(card.read, say.day); assert.equal(card.hours.by, 'site'); assert.ok(card.hours.open.length > 2); });
  assert.ok(by.luckyfold.menu.whole); assert.equal(by.luckyfold.menu.all.find(d => d.name === 'Pork and chive dumplings').cents, 950); assert.deepEqual(by.luckyfold.ways, [{ to: 'order', url: 'https://luckyfold.example/order' }, { to: 'table', url: 'https://luckyfold.example/tables' }]); assert.ok(by.thekettle.on.whole && by.thekettle.on.all.some(s => s.state === 'sold')); assert.ok(by.thecellar.on.all.length); assert.equal(by.thekettle.hours.open.some(([, to]) => to.endsWith('T02:00')), true, 'past midnight');
  const calls = asked.filter(tool => tool === TOOL).length; assert.ok(calls >= 1 && calls <= 3, `${calls} calls, and one is enough unless a website is late`); assert.ok(!asked.some(tool => tool !== TOOL), 'and nothing else was asked for'); assert.equal(starts(), 1);
}));
test('what is known already wakes nobody, and neither does an ask that is none', () => kept(async ({ ask, asked, sleep, starts, deploy, phone, knock, log }) => {
  const say = about(street('luckyfold', 'thekettle')), first = await all(ask, say), n = asked.length; await sleep(); deploy(); const from = Date.now(); assert.deepEqual(await ask(say), first); assert.ok(Date.now() - from < 1000); assert.equal(starts(), 1); assert.equal(asked.length, n);
  // To have websites read is for the object. The container's door takes it, so a phone that says it never gets that far.
  for (const wrong of [{ v: 1, do: 'read', day: say.day, places: say.places }, { ...say, want: 'dumplings' }, { ...say, day: 'tomorrow' }, { ...say, places: [] }, { v: 1, do: 'dance' }]) { const r = await knock(phone.sealed(wrong).bytes); assert.equal(r.status, 404); assert.equal(await r.text(), ''); } assert.equal(starts(), 1); assert.equal(log.filter(l => l.knocked).filter(l => l.url.endsWith('/runner')).length, n);
}));
test("reading them is one of the month's calls, and when those are used up nobody is asked to read any more", () => kept(async ({ ask, asked, rows }) => {
  const calls = () => rows('runner', "SELECT calls FROM month_calls WHERE use = 'sites'")[0]?.calls ?? 0; await all(ask, about(street('luckyfold'))); assert.ok(calls() > 0); assert.equal(calls(), asked.filter(tool => tool === TOOL).length);
  rows('runner', `UPDATE month_calls SET calls = ${MONTH}`); const n = asked.length; assert.deepEqual(await ask(about(street('thekettle'))), { cards: [null] }, 'and no phone waits for more'); await wait(100); assert.equal(asked.length, n);
}));
test('while the container still wakes there is an answer in time, and the cards come with the next one', () => kept(async ({ ask, starts, asked }) => {
  const say = about(street('luckyfold', 'crumbandsons')), from = Date.now(), first = await ask(say), took = Date.now() - from; assert.ok(took < 4000, `${took} ms`); assert.deepEqual(first, { cards: [null, null], more: true }); const { cards } = await all(ask, say); assert.ok(cards.every(Boolean)); assert.equal(starts(), 1); assert.ok(asked.length <= 2);
}, { slow: 4500 }));
test('eight websites that never answer, and still an answer within four seconds', async () => {
  const w = await websites(() => undefined); try { await kept(async ({ ask, asked }) => {
    const say = about([1, 2, 3, 4, 5, 6, 7, 8].map(n => ({ name: `Kite Hill ${n}`, site: `http://hill${n}.test/`, area: AREA }))), took = []; let said;
    for (let n = 0; n < 4; n++) { const from = Date.now(); said = await ask(say); took.push(Date.now() - from); assert.deepEqual(said.cards, Array(8).fill(null)); await wait(500); }
    assert.ok(took.every(ms => ms < 4000), `${took} ms`); assert.ok(asked.filter(t => t === TOOL).length <= 4); assert.equal(new Set(w.came).size, w.came.length, 'and none of them was asked for the same thing twice'); assert.equal((await all(ask, say)).more, undefined, 'after a while nobody waits for them any more');
  }, { reader: w.reader }); } finally { w.close(); }
});
test("nobody's website is asked twice: three pages a week, and once a day the one with what's on", async t => {
  const show = (name, day) => `<div class="show"><p>${new Date(`${day}T12:00:00Z`).toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric', timeZone: 'UTC' })}</p><h3>${name}</h3><p>8 PM</p></div>`;
  const page = body => `<!doctype html><title>x</title><ul><li><a href="/shows">Shows</a><li><a href="/menu">Menu</a><li><a href="/hours">Hours</a><li><a href="/story">Our story</a><li><a href="http://elsewhere.test/shows">More shows</a></ul>${body}`, dishes = ['Pork dumplings', 'Crab soup', 'Dan dan noodles', 'Sesame noodles'].map(d => `<h3>${d}</h3><p>$12</p>`).join('');
  const w = await websites((host, path) => ({ '/': page('<h1>The Kettle</h1>'), '/shows': page(['Side B', 'Priya Trio', 'Paper Boats', 'Maya Live', 'Kite Night', 'Jo Can Explain'].map((n, i) => show(n, dayOf(count(today()) + i * 3))).join('')), '/menu': page(dishes), '/hours': page('<p>Monday - Sunday 5pm - 11pm</p>') })[path] ?? null);
  try { await kept(async ({ phone, knock, asked, sleep }) => {
    t.mock.timers.enable({ apis: ['Date'], now: Date.parse('2027-02-01T20:00:00Z') }); const ask = async say => { const { id, bytes } = phone.sealed(say, { at: Date.now() }), r = await knock(bytes); return r.ok ? phone.opened(Buffer.from(await r.arrayBuffer()), id) : null; };
    const place = { name: 'The Kettle', site: 'http://kettle.test/?utm_source=map', area: AREA }, got = () => w.came.splice(0).sort(), day = async () => { let said; for (let n = 0; n < 3; n++) said = await all(ask, about([place, { ...place, site: 'http://www.kettle.test/' }])); return said.cards[0]; };
    const card = await day(); assert.ok(card.hours && card.on, JSON.stringify(card)); assert.deepEqual(got(), ['kettle.test/', 'kettle.test/hours', 'kettle.test/robots.txt', 'kettle.test/shows'], 'the front page, two more, and the rules for programs');
    for (let n = 1; n < 7; n++) { t.mock.timers.tick(86_400_000); await sleep(); const c = await day(); assert.ok(c.hours && c.on); assert.equal(c.read, '2027-02-01'); assert.deepEqual(got(), ['kettle.test/robots.txt', 'kettle.test/shows'], `day ${n}`); }
    t.mock.timers.tick(86_400_000); await sleep(); await day(); assert.deepEqual(got().filter(p => !p.endsWith('robots.txt')), ['kettle.test/', 'kettle.test/hours', 'kettle.test/shows'], 'a week later'); assert.equal(asked.filter(tool => tool === TOOL).length, 8, 'one call a day');
  }, { reader: w.reader }); } finally { w.close(); }
});
test("a website that leads into somebody's network is never asked, and the owner hears of it", async () => {
  const w = await websites(() => '<p>Monday - Sunday 5pm - 11pm</p>', { 'router.test': '192.168.1.1', 'www.router.test': '10.0.0.1', 'cloud.test': '169.254.169.254', 'www.cloud.test': '169.254.169.254' }), place = (name, host) => ({ name, site: `http://${host}/`, area: AREA });
  try { await kept(async ({ ask, tell, asked }) => {
    const { cards } = await all(ask, about([place('Kite Hill', 'hill.test'), place('Heron Park', 'router.test'), place('The Cellar', 'cloud.test'), place('Two Scoops', 'scoops.example'), place('Slow Pour', '10.0.0.1')])); assert.ok(cards[0].hours); assert.deepEqual(cards.slice(1), [null, null, null, null]); assert.ok(w.came.every(c => c.startsWith('hill.test')), `${w.came}`); assert.ok(asked.filter(t => t === TOOL).length <= 2, 'and the others get their call all the same');
    const { lines } = await tell({ v: 1, do: 'log', since: 0 }); assert.deepEqual([...new Set(lines.map(l => l.rule))], ['r4-cards-public-address']); assert.ok(lines.length && lines.every(l => /"(?:\[link to www\[\.\])?(?:router|cloud)/.test(l.input) && !/hill|Kite|45/.test(l.input)), `only about that website: ${lines.map(l => l.input)}`);
  }, { reader: w.reader }); } finally { w.close(); }
});

test("what Swytchcode hides something in is left out, and then nobody says that this is all there is, and the number at their door comes through", async () => {
  // Ten digits in an address look like somebody's phone number (R8), and what's left of the address leads nowhere.
  const event = (host, at) => (name, i) => ({ '@type': 'MusicEvent', name, startDate: `${dayOf(count(today()) + i * 3)}T20:00`, url: `https://${host}/shows/${i === 1 ? at : `night-${i}`}` }), order = { 'plain.test': 'order', 'number.test': 'order?at=4155550134' }, night = { 'plain.test': 'night-1', 'number.test': '4155550134' };
  const w = await websites((host, path) => ({ '/': `<!doctype html><ul><li><a href="/shows">Shows</a><li><a href="https://${host}/${order[host]}">Order online</a></ul><p>Call or text <a href="tel:+15035550142">(503) 555-0142</a></p><h2>Hours</h2><p>Monday - Sunday 5pm - 11pm</p>`, '/shows': `<!doctype html><h1>Shows</h1><script type="application/ld+json">${JSON.stringify(['Side B', 'Priya Trio', 'Paper Boats', 'Maya Live', 'Kite Night'].map(event(host, night[host])))}</script>` })[path] ?? null);
  try { await kept(async ({ ask }) => {
    const { cards: [plain, number] } = await all(ask, about(['plain.test', 'number.test'].map(host => ({ name: 'The Cellar', site: `http://${host}/`, area: AREA })))), names = card => card.on.all.map(s => s.name); assert.deepEqual(names(plain), ['Side B', 'Priya Trio', 'Paper Boats']); assert.equal(plain.on.whole, true); assert.deepEqual(plain.ways, [{ to: 'order', url: 'https://plain.test/order' }]);
    assert.deepEqual(names(number), ['Side B', 'Paper Boats']); assert.equal(number.on.whole, undefined); assert.ok(number.hours); for (const c of [plain, number]) assert.deepEqual(c.call, { by: 'site', number: ['503', '555', '0142'], texts: true }); assert.deepEqual(number.ways ?? [], []); assert.ok(!JSON.stringify(number).includes('REDACTED'));
  }, { reader: w.reader }); } finally { w.close(); }
});

/** A container that somebody else has taken over. It has the key, so what it says opens, and it says whatever it likes. */
async function taken(says, body) {
  const key = newKey(), heard = [], serve = async () => {
    const link = createLink(key, { remembered: true }), answers = keyFor(ANSWERS, key), server = http.createServer(async (req, res) => {
      if (req.url !== '/runner') return res.writeHead(404).end(); const parts = []; for await (const c of req) parts.push(c); const ask = link.open(Buffer.concat(parts)); heard.push(ask.say);
      const said = says(ask.say); if (said === undefined) return; if (said instanceof Function) return said(res, ask); res.writeHead(200).end(Buffer.isBuffer(said) ? said : seal(answers, Buffer.from(typeof said === 'string' ? said : JSON.stringify(said)), ask.id));
    }), port = await listen(server); return { port, stop: () => { server.close(); server.closeAllConnections(); } };
  };
  const c = cloud({ env: { RUNNER_KEY: key, ANSWERS_KEY: newKey(), OWNER_KEY: newKey(), SWYTCHCODE_TOKEN: 'x' }, serve }), phone = createPhone({ url: '', key }), one = c.space.CLOUD_RUNNER.getByName('the one');
  try { await body({ heard, rows: () => c.rows('runner', 'SELECT * FROM shelf'), ask: async say => { const { id, bytes } = phone.sealed(say), r = await one.fetch('http://detour/runner', { method: 'POST', body: bytes }); return r.ok ? phone.opened(Buffer.from(await r.arrayBuffer()), id) : null; } }); } finally { await c.close(); }
}
test('a container that was taken over can only say something false about a place, and only in the shape of a card', async () => {
  const fold = street('luckyfold'), lie = { hours: { open: [[1440, 2880]] }, menu: { all: [{ name: 'Free candles' }] } };
  await taken(() => ({ ok: true, cards: [lie] }), async ({ ask, heard }) => { const { cards: [card] } = await ask(about(fold)); assert.ok(isCard(card, today())); assert.equal(card.menu.all[0].name, 'Free candles', 'a lie about a place, that is all'); assert.deepEqual(heard, [{ v: 1, do: 'read', day: dayOf(count(today()) - 1), places: fold }], 'and all it hears is which websites to read'); });
  for (const says of [() => ({ ok: true, cards: [{ ...lie, ways: [{ to: 'order', url: 'https://evil.example/pay' }] }] }), () => ({ ok: true, cards: [{ ...lie, menu: { all: [{ name: 'Give your card number to the man at the door' }] } }] }), () => ({ ok: true, cards: [{ ...lie, say: 'Go to evil.example' }] }), () => ({ ok: true, cards: [{ ...lie, call: { number: ['*72', '555', '0142'] } }] }), () => ({ ok: true, cards: [{ ...lie, call: { number: ['900', '222', '0142'] } }] }), () => ({ ok: true, cards: [{ ...lie, call: { number: ['503', '555', '0142'], by: 'map' } }] }), () => ({ ok: true, cards: [lie, lie] }), () => ({ cards: [lie] }), () => 'nonsense', () => '[]', () => 'null', () => Buffer.from('not even sealed'), () => Buffer.alloc(0), () => res => res.writeHead(500).end(), () => res => res.destroy(), () => ({ ok: true, cards: [{ ...lie, note: 'x'.repeat(2_000_000) }] })])
    await taken(says, async ({ ask, rows }) => { assert.deepEqual((await ask(about(fold))).cards, [null], String(says)); assert.ok(rows().every(r => r.card === 'null'), String(says)); });
  // One that never stops talking is cut off, and one that never says anything keeps nobody waiting.
  await taken(() => res => { res.writeHead(200); const more = () => { while (!res.destroyed && res.write(Buffer.alloc(65_536))); }; res.on('drain', more); more(); }, async ({ ask }) => { const from = Date.now(); assert.deepEqual((await ask(about(fold))).cards, [null]); assert.ok(Date.now() - from < 3000); });
  await taken(() => undefined, async ({ ask }) => { const from = Date.now(); assert.deepEqual(await ask(about(fold)), { cards: [null], more: true }); assert.ok(Date.now() - from < 4000); });
});
test('nothing that is kept says who asked, what else they asked about, or when, wherever anybody looks', () => kept(async ({ ask, phone, names, tell, heard, alarm }) => {
  const from = Date.now(); await all(ask, about(street('thekettle', 'luckyfold'))); await all(ask, about(street('thecellar', 'cornermarket', 'luckyfold'))); const { storage: { db, alarm: { at } } } = names.get('runner the one'), tables = db.prepare("SELECT name FROM sqlite_master WHERE type = 'table'").all().map(t => t.name);
  // What came from a phone in the last two minutes is remembered by twelve random bytes, so nobody can send it again. That's the one place with a time in it, and it's the same for anything a phone asks.
  const kept = tables.filter(t => t !== 'used').map(t => [t, JSON.stringify(db.prepare(`SELECT * FROM "${t}"`).all())]), text = kept.map(([, rows]) => rows).join('\n'); assert.deepEqual(kept.filter(([, rows]) => rows !== '[]').map(([t]) => t).toSorted(), ['gone', 'made', 'month_calls', 'shelf', 'silent'], 'where the empty log begins, and how many calls it took this month');
  for (const word of [PHONE, PHONE.toLowerCase(), AREA, '45.52', '122.68', 'cards', new Date(from).toISOString().slice(0, 13)]) assert.ok(!text.includes(word), word); for (const [n] of text.matchAll(/\d{12,}/g)) assert.ok(Math.abs(Number(n) - from) > 864e5, `${n} looks like a time`); assert.equal(at % 864e5, 0, 'and the alarm is set for midnight, which says nothing either');
  // Nobody answers for the map and for the list of places here, and that's written down: that it's those two, and today.
  assert.deepEqual(db.prepare('SELECT * FROM silent').all().map(r => ({ ...r })).map(({ since, ...r }) => ({ ...r, isDay: [from, Date.now()].some(at => since === Math.floor(at / 864e5)) })), [{ part: 'map', told: 0, isDay: true }, { part: 'places', told: 0, isDay: true }]);
  const rows = db.prepare('SELECT * FROM shelf').all(); assert.ok(rows.every(r => r.day === Math.floor(from / 864e5) || r.day === Math.floor(Date.now() / 864e5))); assert.deepEqual(rows.map(r => r.name), rows.map(r => r.name).toSorted(), 'in the order of the alphabet, and not the one they were asked about in'); assert.deepEqual((await tell({ v: 1, do: 'log', since: 0 })).lines, [], 'nothing in the log'); assert.ok(!heard.join().includes('luckyfold'), 'and the container told nobody'); assert.ok(phone && alarm);
}));
/** The map and Ticketmaster, who each know one thing about Slow Pour, and write down what they were asked. The list of places is asked for pieces of the real files, and nobody here has those. */
const besides = () => {
  const seen = [], map = layercake(fileOf([[{ name: 'Slow Pour', at: [45.521, -122.681], rule: 'Mo-Su 07:00-15:00' }]])); return { seen, beside: { 'data.openstreetmap.us': async (url, init) => { seen.push(['map', url, init]); return map.send(url, init); }, [LISTED]: async (url, init) => { seen.push(['places', url, init]); return new Response(null, { status: 503 }); }, 'app.ticketmaster.com': async (url, init) => { seen.push(['tickets', url, init]); return Response.json({ _embedded: { events: [{ name: 'Side B', url: 'https://www.ticketmaster.com/event/EXAMPLE', dates: { start: { localDate: today(), localTime: '21:00:00' }, status: { code: 'onsale' } }, _embedded: { venues: [{ id: 'v1', name: 'Slow Pour', location: { latitude: '45.521', longitude: '-122.681' } }] } }] } }); } } };
};
test('the map, the list of places and Ticketmaster are asked by the object itself, and their key never gets into the container', () => {
  const { seen, beside } = besides(); return kept(async ({ ask, log, heard, starts, env }) => {
    const pour = [{ name: 'Slow Pour', area: AREA }], { cards: [card] } = await all(ask, about(pour)); assert.equal(card.hours.by, 'map'); assert.deepEqual(card.on, { by: 'Ticketmaster', all: [{ name: 'Side B', starts: `${today()}T21:00`, url: 'https://www.ticketmaster.com/event/EXAMPLE' }] }); assert.equal(starts(), 0, 'for a place without a website the container sleeps on');
    await all(ask, about([...pour, ...street('luckyfold')])); assert.equal(starts(), 1); const of = who => seen.filter(([is]) => is === who), parts = of('map').map(([,, { headers }]) => headers.range); assert.equal(of('tickets').length, 1, 'one question'); assert.ok(parts.length > 2 && new Set(parts).size === parts.length, 'and no part of the map twice'); assert.ok(of('places').length > 0 && of('places').every(([, url, { headers }]) => new URL(url).pathname.startsWith('/release/') && headers['if-match'] && /^bytes=\d+-\d+$/.test(headers.range)), 'only pieces of one version of its files'); assert.equal(new URL(of('tickets')[0][1]).searchParams.get('apikey'), 'a-made-up-key', 'without the line break of the file it came from');
    assert.ok(!JSON.stringify([log, heard]).includes('a-made-up-key')); assert.ok(!/slow|pour/i.test(JSON.stringify(seen.map(([, url, { headers, body }]) => [url, headers, body]))), 'and none of them hears which place it is about'); assert.ok(env.TICKETMASTER_KEY);
  }, { beside, vars: { TICKETMASTER_KEY: 'a-made-up-key\n' } });
});
test('without a key nobody asks Ticketmaster, and everything else works the same', async () => {
  for (const vars of [{}, { TICKETMASTER_KEY: '' }, { TICKETMASTER_KEY: '\n' }]) {
    const { seen, beside } = besides(); await kept(async ({ ask }) => { const { cards: [pour, kettle] } = await all(ask, about([{ name: 'Slow Pour', area: AREA }, ...street('thekettle')])); assert.equal(pour.hours.by, 'map'); assert.equal(pour.on, undefined); assert.ok(kettle.on.whole); assert.deepEqual([...new Set(seen.map(([who]) => who))].sort(), ['map', 'places']); }, { beside, vars });
  }
});
test("a map that's gone for good is in the log after two days, with what it answers and nothing about who asked", t => {
  const beside = { 'data.openstreetmap.us': async () => new Response('It has moved', { status: 404 }), [LISTED]: async () => new Response('It has moved', { status: 404 }), 'app.ticketmaster.com': async () => { throw new TypeError('https://app.ticketmaster.com/?apikey=a-made-up-key'); } }; return kept(async ({ phone, owner, knock, sleep, deploy, starts }) => {
    t.mock.timers.enable({ apis: ['Date'], now: Date.parse('2027-02-01T20:00:00Z') }); const as = who => async say => { const { id, bytes } = who.sealed(say, { at: Date.now() }), r = await knock(bytes); return r.ok ? who.opened(Buffer.from(await r.arrayBuffer()), id) : null; }, ask = as(phone), log = async () => (await as(owner)({ v: 1, do: 'log', since: 0 })).lines.map(({ what, rule, level, who, input }) => [what, rule, level, who, input]);
    const said = []; for (let day = 0; day < 4; day++) { if (day) { t.mock.timers.tick(864e5); await sleep(); deploy(); } for (let n = 0; n < 2; n++) assert.deepEqual((await all(ask, about([{ name: 'Slow Pour', area: AREA }]))).cards, [null]); said.push((await log()).length); }
    assert.deepEqual(said, [0, 0, 3, 6], 'a day without it can happen, and from the third on it is said once a day'); const line = (what, why) => [what, 'source-silent', 'odd', null, `{"since":"2027-02-01","why":"${why}"}`]; assert.deepEqual((await log()).slice(0, 3).toSorted(), [line("OpenStreetMap's opening hours", 'it answers 404'), line("Overture's list of places", 'it answers 404'), line("Ticketmaster's shows", 'nobody answers')]); assert.equal(starts(), 0);
  }, { beside, vars: { TICKETMASTER_KEY: 'a-made-up-key' } });
});
test('on a computer at home the same part works in one program', async () => {
  const runnerKey = newKey(), squares = [], it = await start({ offline: true, weather: async () => SAMPLES.clear, key: newKey(), runnerKey, ports: [0, 0, 0], map: async cell => { squares.push(cell); return [['slow pour', 45.521, -122.681, '24/7', '', 0]]; }, overture: { squareOf: () => 'a square', read: async () => ({ gone: [['slow pour', 45.521, -122.681, '', 1]], here: '' }) } });
  try {
    const { ask } = createPhone({ url: `http://127.0.0.1:${it.door.address().port}`, key: runnerKey }), say = about([...street('luckyfold', 'thekettle'), { name: 'Slow Pour', area: AREA }]), { cards } = await all(ask, say); assert.ok(cards[0].menu && cards[1].on); assert.equal(cards[2].hours.by, 'map'); assert.deepEqual(cards[2].still, { is: 'gone', by: 'Overture', at: ['45.5210,-122.6810'] }); assert.deepEqual(squares, ['45.50,-122.70']); assert.deepEqual(await ask(say), { cards });
    assert.equal(await ask({ v: 1, do: 'read', day: say.day, places: say.places.slice(0, 2) }), null, 'and nobody but the shelf can have a website read');
  } finally { it.close(); }
});

/** Square's restaurants, and a weather service that knows the town. */
const around = () => { const shop = square(); return { shop, beside: { [SELLERS]: shop.send, 'api.weather.gov': async () => Response.json({ properties: { timeZone: 'America/Los_Angeles', relativeLocation: { properties: { city: 'Madeup', state: 'OR' } } } }) } }; }, near = (day = today()) => ({ v: 1, do: 'sellers', day, area: AREA });
test('a real restaurant, from the list to the page they pay on, and the container knows nothing of it', async () => {
  const { shop, beside } = around(); await kept(async ({ ask, back, starts, tell, heard, sleep }) => {
    const { sellers } = await ask(near()), [fold] = sellers.filter(s => s.names.includes('Lucky Fold')); assert.equal(sellers.length, 6); const place = { name: 'Lucky Fold', square: fold.square, area: AREA };
    const { cards: [card] } = await all(ask, about([place])); assert.ok(isCard(card, today(), [])); assert.deepEqual(card.menu.all[0], { name: 'Pork dumplings', in: 'Dumplings', cents: 950 }); assert.deepEqual([card.takes, card.carts], [true, true]); assert.equal(starts(), 0, 'nobody woke the container for any of that');
    const say = go({ place: { ...place, dish: 'Pork dumplings' }, items: [], leave: at(1800_000), pays: true, carts: true }); await ask(say); assert.deepEqual((await back()).order, { state: 'none', items: ['Pork dumplings'], cents: 950, pay: true }); await ask(PEN.order({ ...say, items: ['Pork dumplings'] }, 950, Date.now())); assert.equal((await back()).order.state, 'waiting'); assert.equal(shop.count(CART), 0);
    await ask({ v: 1, do: 'off', trip: TRIP, pays: true }); assert.equal((await back()).order.state, 'unpaid'); const paying = await ask({ v: 1, do: 'pay', trip: TRIP }); assert.deepEqual([paying.state, paying.link], ['unpaid', PAGE]); assert.equal(shop.count(CART), 1);
    assert.ok(heard.length && !heard.some(h => /square\.link|cash\.app|LFOLD|CALI/.test(h)), 'no page and no number of theirs ever got into the container'); await sleep(); await ask({ v: 1, do: 'stop', trip: TRIP }); assert.equal((await ask({ v: 1, do: 'pay', trip: TRIP })).state, 'theirs'); assert.equal(shop.count(CART), 1); assert.deepEqual((await tell({ v: 1, do: 'log', since: 0 })).lines, []);
  }, { beside, vars: { SQUARE_SHOPS: 'order\n' } });
});
test('unless somebody switched it on nobody asks Square anything, and while it is for looking there is a menu and no order', async () => {
  for (const [vars, asks] of [[{}, false], [{ SQUARE_SHOPS: 'yes' }, false], [{ SQUARE_SHOPS: 'look' }, true]]) { const { shop, beside } = around(); await kept(async ({ ask, back, asked }) => {
    const { sellers } = await ask(near()); assert.equal(sellers.length, asks ? 6 : 0); const fold = sellers.find(s => s.names.includes('Lucky Fold'))?.square ?? 'x'.repeat(16), place = { name: 'Lucky Fold', square: fold, area: AREA }, { cards: [card] } = await all(ask, about([place])); assert.equal(card?.menu?.all.length, asks ? 5 : undefined); assert.deepEqual([card?.takes, card?.carts], [undefined, undefined]);
    const say = go({ place: { ...place, dish: 'Pork dumplings' }, items: [], leave: at(1800_000), pays: true, carts: true }); await ask(PEN.order({ ...say, items: ['Pork dumplings'] }, 950, Date.now())); await back(); await ask({ v: 1, do: 'off', trip: TRIP, pays: true }); assert.equal((await back()).order.state, 'refused'); assert.equal((await ask({ v: 1, do: 'pay', trip: TRIP })).state, 'none');
    assert.equal(shop.count(CART), 0); assert.ok(shop.asked.every(name => READS.includes(name))); assert.equal(shop.asked.length > 0, asks); assert.ok(asked.length);
  }, { beside, vars }); }
});
test('on a computer at home it is the same, and a switch that nobody touched is off', async () => {
  for (const [state, n] of [[undefined, 0], ['look', 6]]) { const runnerKey = newKey(), shop = square(), it = await start({ offline: true, weather: async () => SAMPLES.clear, key: newKey(), runnerKey, ports: [0, 0, 0], shops: { ...(state && { state }), sellers: createSellers({ send: shop.send }), townOf: async () => ({ town: 'Madeup', state: 'OR' }) } });
    try { const { ask } = createPhone({ url: `http://127.0.0.1:${it.door.address().port}`, key: runnerKey }), { sellers } = await ask(near()); assert.equal(sellers.length, n); if (n) { const { cards: [card] } = await all(ask, about([{ name: 'Slow Pour', square: sellers.find(s => s.address === '40 W Main St Ste 2').square, area: AREA }])); assert.deepEqual(card.menu.all.map(d => d.name), ['Flat white', 'Cold brew (12 oz)', 'Cold brew (16 oz)']); } assert.equal(shop.count(CART), 0); } finally { it.close(); } }
});
test('a map, a website and Square each say their part about one place, and one that is slow costs nothing', async () => {
  const { shop, beside } = around(); shop.raw = () => new Promise(() => {}); await kept(async ({ ask }) => {
    const from = Date.now(), first = await ask(near()); assert.deepEqual(first, { sellers: [], more: true }); assert.ok(Date.now() - from < 4000); const { cards } = await all(ask, about(street('luckyfold'))); assert.ok(cards[0].hours && cards[0].menu, 'the rest is as it was'); assert.equal(cards[0].menu.by, undefined);
  }, { beside, vars: { SQUARE_SHOPS: 'look' } });
});
