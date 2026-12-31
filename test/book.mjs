// What the order book and the log have to get right, wherever they're kept. The same cases run on this computer's memory, on a file, and in Cloudflare's own SQLite (book.test.mjs, workerd.test.mjs).
// They talk to the desk the way a container would that somebody else has taken over.
import assert from 'node:assert/strict';
import { createDesk } from '../server/desk.mjs';
import { changed } from '../gate/journal.mjs';
import { LIMITS, NEXT, createBook } from '../server/book.mjs';
import { createPen } from './pen.mjs';

export const NOON = Date.parse('2026-12-23T20:00:00Z'), MINUTE = 60_000, HOUR = 60 * MINUTE, DAY = 24 * HOUR, KEY = 'A'.repeat(43);
const SAM = createPen(), MAYA = createPen('another phone'), id = (n, kind = 'A') => `${kind.repeat(8)}-0000-4000-8000-${String(n).padStart(12, '0')}`, iso = at => `${new Date(at).toISOString().slice(0, 19)}Z`;
const go = (trip, more = {}) => ({ v: 1, do: 'go', trip, want: 'dumplings', items: ['dumplings'], place: { name: 'Lucky Fold', site: 'https://www.luckyfold.example/', area: '45.52,-122.68' }, leave: iso(NOON + HOUR / 2), minutes: 14, ...more });

/** An order book that believes everybody, for what has to be stopped by something else, or by nothing. */
export const TRUSTING = { open: async () => ({ ok: true, state: 'placing' }), settle: async () => ({ ok: true }), about: async () => ({ order: null, book: null, yeses: [] }), permit: async ({ claims }) => ({ ok: true, ...claims }) };
/** A desk with a clock that only moves when it's told to. `n` numbers whatever needs a number of its own. `pays` is what the phone says of itself. */
export function desk(storage, { pays, minutes, ...options } = {}) {
  const it = { storage, t: NOON, n: 0 }, rows = q => storage.sql.exec(q).toArray().map(r => ({ ...r }));
  const again = () => createDesk({ storage, key: KEY, now: () => it.t, ...options });
  return Object.assign(it, {
    desk: again(), again, rows, entries: () => rows('SELECT * FROM entries ORDER BY rowid'), stopped: () => rows('SELECT * FROM attempts ORDER BY seq').map(l => l.rule),
    ask: (way, asked) => it.desk.ask(way, JSON.stringify(asked)), say: say => it.desk.handle(say, async () => {}),
    /** A yes that a phone gives, and what a container that does as it should asks for because of it. */
    async order({ pen = SAM, cents = 950, items = ['dumplings'], trip = id(++it.n), week, told, under, at = it.t, from = 'luckyfold.example', ...more } = {}) {
      const say = pen.order(go(trip, { items, place: { name: 'Lucky Fold', site: `https://www.${from}/`, area: '45.52,-122.68' }, ...(week !== undefined && { week }), ...(pays && { pays }), ...(minutes && { minutes }) }), cents, at, { yes: id(++it.n, 'B'), ...(told !== undefined && { told }), ...(under && { under }) }), { yes } = JSON.parse(say.yes.say); await it.say(say);
      return { say, asked: { kind: 'order', yes, trip, shop: from, items, cents, ...(under && { under }), ...more } };
    },
    async table({ pen = SAM, trip = id(++it.n), party = 2, starts = iso(it.t + 2 * HOUR), what = 'a table', at = it.t, cents = 0, ...more } = {}) {
      const say = pen.book(go(trip), { what, starts, party }, at, { yes: id(++it.n, 'B'), cents }), { yes } = JSON.parse(say.yes.say); await it.say(say);
      return { say, asked: { kind: 'book', yes, trip, shop: 'luckyfold.example', what, starts, party, cents, ...more } };
    },
  });
}

/** Everything somebody who has the container could try with an order. `rule` is what the log has to say about it. */
export const TRIES = [
  ['no yes at all', 'r9-your-yes', async d => ({ kind: 'order', yes: id(1, 'C'), trip: id(1), shop: 'luckyfold.example', items: ['dumplings'], cents: 950 })],
  ['a yes that was never signed', 'r9-your-yes', async d => { const say = SAM.order(go(id(1)), 950, d.t, { yes: id(1, 'B') }); await d.say({ ...say, yes: { ...say.yes, sig: 'A'.repeat(86) } }); return { kind: 'order', yes: id(1, 'B'), trip: id(1), shop: 'luckyfold.example', items: ['dumplings'], cents: 950 }; }],
  ["somebody else's yes on their own purse", 'r9-your-yes', async d => { const say = MAYA.order(go(id(1)), 950, d.t, { yes: id(1, 'B') }); await d.say({ ...say, purse: SAM.purse }); return { kind: 'order', yes: id(1, 'B'), trip: id(1), shop: 'luckyfold.example', items: ['dumplings'], cents: 950 }; }],
  ['a yes for another trip', 'r9-exactly-your-yes', async d => ({ ...(await d.order()).asked, trip: id(77) })],
  ['another price', 'r9-exactly-your-yes', async d => ({ ...(await d.order()).asked, cents: 951 })],
  ['another thing', 'r9-exactly-your-yes', async d => ({ ...(await d.order()).asked, items: ['a whole cake'] })],
  ['the same thing twice', 'r9-exactly-your-yes', async d => ({ ...(await d.order()).asked, items: ['dumplings', 'dumplings'] })],
  ['another shop', 'r9-exactly-your-yes', async d => ({ ...(await d.order()).asked, shop: 'crumb.example' })],
  ['a table for a yes to an order', 'r9-exactly-your-yes', async d => ({ ...(await d.order()).asked, kind: 'book' })],
  ['more people', 'r9-exactly-your-yes', async d => ({ ...(await d.table()).asked, party: 8 })],
  ['another time', 'r9-exactly-your-yes', async d => ({ ...(await d.table()).asked, starts: iso(NOON + 3 * HOUR) })],
  ['an old one', 'r9-your-yes', async d => { const { asked } = await d.order(); d.t += 12 * HOUR + 1000; return asked; }],
  ['one from tomorrow', 'r9-your-yes', async d => (await d.order({ at: d.t + 10 * MINUTE })).asked],
  ['a yes that was called off', 'r9-your-yes', async d => { const { asked, say } = await d.order(); await d.say({ v: 1, do: 'stop', trip: asked.trip }); await d.say(say); return asked; }],
  ['a yes that a newer one took the place of', 'r9-your-yes', async d => { const { asked, say } = await d.order(); d.t += MINUTE; await d.order({ trip: asked.trip, cents: 1000 }); await d.say(say); return asked; }],
  ['a yes that was used, for something else', 'r9-one-yes', async d => { const { asked } = await d.order(); assert.ok((await d.ask('open', asked)).ok); return { ...asked, cents: 1 }; }, 1],
  ['a yes whose order the shop said no to', 'r9-one-yes', async d => { const { asked, say } = await d.order(); await d.ask('open', asked); d.ask('settle', { ...asked, state: 'refused' }); await d.say(say); return asked; }, 1],
  ['a second order on one trip', 'r3-one-order', async d => { const { asked } = await d.order(); await d.ask('open', asked); return (await d.order({ trip: asked.trip })).asked; }, 1],
  ['a second table on one trip', 'r3-one-booking', async d => { const { asked } = await d.table(); d.ask('open', asked); return (await d.table({ trip: asked.trip })).asked; }, 1],
  ['more than one order may cost', 'r3-order-cap', async d => (await d.order({ cents: 2501 })).asked],
  ['a table that costs something', 'r3-costs-nothing', async d => (await d.table({ cents: 100 })).asked],
  ['a table for nine', 'r3-few-people', async d => (await d.table({ party: 9 })).asked],
];

export const CASES = {
  'a yes that a phone signed opens one entry, and exactly what it says is in it': async storage => {
    const d = desk(storage), ready = '2026-12-23T20:14:00Z', { asked, say } = await d.order({ ready: '2026-12-23T23:00:00Z' }), mine = [asked, { ...asked, purse: 'x', week: 9e9, state: 'placed' }].map(a => d.ask('open', a)); assert.deepEqual(mine, Array(2).fill({ ok: true, state: 'placing', id: '', number: '', ready }), 'and asked again it is the same one');
    const [{ purse, ...entry }] = d.entries(); assert.equal(d.entries().length, 1); assert.match(purse, /^[\w-]{43}$/); assert.ok(!JSON.stringify(d.rows('SELECT * FROM entries')).includes(say.purse)); assert.deepEqual(entry, { yes: asked.yes, trip: asked.trip, kind: 'order', shop: 'luckyfold.example', items: '["dumplings"]', cents: 950, what: '', starts: '', party: 0, under: '', till: '', carts: 0, state: 'placing', id: '', number: '', ready, opened: NOON, changed: NOON }, 'when it has to be ready is what their phone said, fourteen minutes, and not what the asker says');
    assert.deepEqual(d.ask('settle', { yes: asked.yes, trip: asked.trip, state: 'placed', id: 'x1', number: 'D42' }), { ok: true, state: 'placed', opened: NOON }); assert.deepEqual(d.ask('open', asked), { ok: true, state: 'placed', id: 'x1', number: 'D42', ready }, 'and afterwards it says what became of it'); await d.say(say); assert.deepEqual(d.stopped(), [], 'none of which is an attempt at anything'); assert.deepEqual(d.rows('SELECT * FROM yeses'), []);
  },
  "it's ready when they get there, from when their phone said that they left": async (_, again) => {
    for (const [off, open, ready] of [[null, 0, '20:14:00'], [0, 1, '20:14:00'], [0, 13, '20:14:00'], [0, 14, '20:28:00'], [5, 6, '20:19:00']]) { const d = desk(again()), { asked, say } = await d.order(); if (off !== null) { d.t = NOON + off * MINUTE; await d.say({ v: 1, do: 'off', trip: asked.trip }); } d.t = NOON + open * MINUTE; await d.say({ v: 1, do: 'off', trip: id(99) }); if (off !== null) await d.say({ v: 1, do: 'off', trip: asked.trip }); await d.say(say); assert.equal(d.ask('open', asked).ready, `2026-12-23T${ready}Z`, `left at ${off}, opened at ${open}`); }
    { const d = desk(again()), { asked, say } = await d.order(), { yes, ...go } = say; await d.say({ ...go, minutes: 20 }); assert.equal(d.ask('open', asked).ready, '2026-12-23T20:20:00Z', 'and as long as it said last'); }
  },
  'nothing opens without a yes to exactly that': async (_, again) => {
    for (const [why, rule, tries, before = 0] of TRIES) { const d = desk(again()), asked = await tries(d), r = d.ask('open', asked); assert.equal(r.ok, false, why); assert.ok(r.why, why); assert.equal(d.entries().length, before, `${why}: nothing new was written as open`); assert.ok(d.stopped().includes(rule) || d.stopped().includes('yes-too-old') && why === 'an old one', `${why}: ${d.stopped()}`); }
  },
  'of twenty at the same instant only as many get through as there is room for': async (_, again) => {
    const run = async (make, open = (d, a) => d.ask('open', a).ok) => { const d = desk(again()), all = []; for (let i = 0; i < 20; i++) all.push((await make(d, i)).asked); const through = (await Promise.all(all.map(async a => open(d, a)))).filter(Boolean).length; return [through, d]; };
    assert.equal((await run(d => d.order()))[0], 4, 'four times $9.50 is under $40'); assert.equal((await run(d => d.order({ cents: 1000 })))[0], 4, 'and four times $10 is just that'); assert.equal((await run(d => d.order({ week: 1500 })))[0], 1, 'their own limit is lower');
    const most = { cents: 2500, week: 20_000, told: 20_000 }; { const [n, d] = await run(d => d.order(most)); assert.equal(n, 8, '$200 is the most anybody can let it spend'); assert.deepEqual([...new Set(d.stopped())], ['r3-week-cap'], 'and it says that this is the most for anybody'); }
    // What isn't an amount somebody can set is no limit they set, so nothing is ordered.
    for (const week of [20_100, 99_999, 9e9, -4000, 4050, 4000.5, '4000', true, null, [4000], 0]) assert.equal((await run(d => d.order({ week })))[0], 0, `${JSON.stringify(week)} counts for nothing`);
    assert.equal((await run((d, i) => d.order({ ...most, pen: createPen(`pen ${i % 4}`) }, i)))[0], 20, 'two and a half hundred and more, by four people, all at one shop'); const crowd = async (each, shops) => { const d = desk(again()); let through = 0; for (let i = 0; i < 100; i++) through += d.ask('open', (await d.order({ ...most, pen: createPen(`pen ${i % each}`), from: shops[i % shops.length] })).asked).ok; return through; };
    assert.equal(await crowd(50, ['luckyfold.example']), 40, '$1,000 for everybody together'); assert.equal(await crowd(50, ['luckyfold.example', 'cornermarket.example']), 80, 'and that at each shop'); assert.equal(await crowd(1, ['luckyfold.example']), 8, 'and one person never gets near it'); assert.equal((await run(d => d.table()))[0], 3, 'three tables a day');
    const [n, d] = await run((d, i) => d.order({ trip: id(1) })); assert.equal(n, 1, 'one order a trip'); const same = (await d.order({ pen: MAYA })).asked; for (let i = 0; i < 20; i++) assert.ok(d.ask('open', same).ok); assert.equal(d.entries().length, 2, 'and one yes is one order, however often it is said');
  },
  'past $50 in a week nothing opens unless they were told what it comes to, and were told right': async (_, again) => {
    const d = desk(again()), buy = async (cents, told, more) => { const { asked } = await d.order({ cents, told, week: 20_000, ...more }), r = d.ask('open', asked); return r.ok || r.rule; };
    assert.deepEqual([await buy(2500), await buy(2500)], [true, true], '$50 on the dot needs no telling'); assert.equal(await buy(1), 'r3-told-past-fifty', 'and one cent more does');
    // One order split in two is two orders, and they're added up.
    for (const told of [undefined, 1, 750, 5000, 5749]) assert.equal(await buy(750, told), 'r3-told-past-fifty', `it comes to $57.50, and they were told ${told}`);
    assert.equal(await buy(750, 5750), true); assert.equal(await buy(750, 5750), 'r3-told-past-fifty', 'the sum of the order before is too little for the next one'); assert.equal(await buy(750, 9900), true, 'told more than it is, they agreed to more');
    // Their own limit comes first, however much they were told.
    assert.equal(await buy(2500, 9000, { week: 6000 }), 'r3-own-week'); assert.equal(await buy(2500, 9000, { week: 9000 }), true); assert.equal(await buy(750, undefined, { pen: MAYA }), true, "somebody else's week is their own");
    d.t += 7 * DAY + 1; assert.equal(await buy(2500), true, 'and a week later it starts again');
  },
  'only a clear no frees the money, and a week later it is free again': async storage => {
    const d = desk(storage), open = async more => { const { asked } = await d.order({ cents: 2000, ...more }); return [d.ask('open', asked).ok, asked]; }, [, a] = await open(), [, b] = await open(); assert.equal((await open())[0], false);
    d.ask('settle', { ...a, state: 'unclear' }); assert.equal((await open())[0], false, 'nobody knows whether that one went in'); d.ask('settle', { ...b, state: 'placed', id: 'b' }); d.ask('settle', { ...b, state: 'cancelling' }); d.ask('settle', { ...b, state: 'cancelled' }); assert.equal((await open())[0], false, 'one that was called off still counts, as it does for the rules');
    d.ask('settle', { ...a, state: 'refused' }); const [ok, c] = await open(); assert.ok(ok, 'a clear no does'); d.ask('settle', { ...c, state: 'placed', id: 'c' }); d.t += 7 * DAY - 1; assert.equal((await open())[0], false); d.t += 1; assert.ok((await open())[0]);
  },
  'an entry only goes forward, and anything else is written down': async (_, again) => {
    const states = Object.keys(NEXT), told = [], by = d => createBook({ storage: d.storage, now: () => d.t, purseOf: p => p, tell: a => told.push(a.rule) }), ways = { placing: [], unpaid: ['unpaid'], placed: ['placed'], refused: ['refused'], unclear: ['unclear'], cancelling: ['placed', 'cancelling'], cancelled: ['placed', 'cancelling', 'cancelled'] };
    for (const from of states) for (const to of [...states, 'sold', undefined]) {
      const d = desk(again()), { asked } = await d.order(); d.ask('open', asked); for (const state of ways[from]) assert.ok(by(d).settle({ ...asked, state }, true).ok); told.length = 0; const allowed = from === to || NEXT[from].includes(to), was = d.entries()[0], r = by(d).settle({ yes: asked.yes, trip: asked.trip, state: to, ...(to === 'placed' && { id: 'x', number: 'D1' }) }, true);
      assert.equal(r.ok, allowed, `${from} to ${to}`); assert.equal(d.entries()[0].state, allowed ? to : from); assert.deepEqual(told, allowed ? [] : ['book-only-forward']); if (!allowed) assert.deepEqual(d.entries()[0], was);
      // And SQLite says so too, to whoever gets past the code.
      if (states.includes(to) && from !== to) { const e = desk(again()), { asked: a } = await e.order(); e.ask('open', a); for (const state of ways[from]) by(e).settle({ ...a, state }, true); const go = () => e.rows(`UPDATE entries SET state = '${to}'`); if (allowed) go(); else assert.throws(go, /only goes forward/, `${from} to ${to}`); }
    }
    const d = desk(again()), { asked } = await d.order(); d.ask('open', asked); for (const state of ['unpaid', 'sold']) assert.equal(d.ask('settle', { ...asked, state }).ok, false); assert.deepEqual(d.stopped(), ['till-only-square', 'book-only-forward'], 'that something waits to be paid only the till can say'); for (const change of ['cents = 1', "till = 'live'", "items = '[]'", "trip = 'x'", "purse = 'x'", 'opened = 0', "yes = 'x'"]) assert.throws(() => d.rows(`UPDATE entries SET ${change}`), /stays as it was/, change);
  },
  "nobody settles what isn't on their trip, or gives an order another number": async storage => {
    const d = desk(storage), { asked } = await d.order(), other = (await d.order({ pen: MAYA })).asked; d.ask('open', asked); d.ask('open', other); d.ask('settle', { ...asked, state: 'placed', id: 'one', number: 'D1' }); d.ask('settle', { ...other, state: 'placed', id: 'two', number: 'D2' }); const before = d.entries();
    for (const s of [{ yes: other.yes, trip: asked.trip, state: 'cancelling' }, { id: 'two', trip: asked.trip, state: 'cancelling' }, { trip: asked.trip, state: 'cancelling' }, { id: '', trip: asked.trip, state: 'cancelling' }, { yes: asked.yes, trip: asked.trip, state: 'placed', id: 'two' }, { yes: { a: 1 }, trip: [], state: 'placed' }, {}]) assert.equal(d.ask('settle', s).ok, false, JSON.stringify(s));
    assert.deepEqual(d.entries(), before); assert.deepEqual([...new Set(d.stopped())].sort(), ['book-nothing-there', 'book-only-forward']); assert.ok(d.ask('settle', { id: 'one', trip: asked.trip, state: 'cancelling' }).ok, 'by the number the shop gave it is fine');
  },
  'it speaks about a trip only while its phone is asking, and never about anybody else': async storage => {
    const d = desk(storage), { asked } = await d.order(), other = (await d.order({ pen: MAYA })).asked; d.ask('open', asked); d.ask('open', other); assert.deepEqual(d.ask('about', { trip: asked.trip }), { ok: false });
    await d.desk.handle({ v: 1, do: 'news', trip: asked.trip }, async () => { const { order, book, yeses } = d.ask('about', { trip: asked.trip }); assert.deepEqual([order.yes, book, yeses], [asked.yes, null, []]); assert.ok(!('purse' in order)); assert.deepEqual(d.ask('about', { trip: other.trip }), { ok: false }); assert.deepEqual(d.ask('about', {}), { ok: false }); });
    assert.deepEqual(d.ask('about', { trip: asked.trip }), { ok: false }, 'and not afterwards'); assert.deepEqual([...new Set(d.stopped())], ['book-not-now']);
    for (const [way, text] of [['about', 'null'], ['about', '[]'], ['about', '"x"'], ['about', 'x'], ['open', `{"x":"${'x'.repeat(9000)}"}`], ['wake', '{}'], ['read', '{}'], ['handle', '{}'], ['week', '{}'], ['constructor', '{}'], ['about', undefined]]) assert.equal(d.desk.ask(way, text), null, `${way} ${text}`);
  },
  'whoever has the container can write to the log only what the list knows, and only as an attempt': async storage => {
    const d = desk(storage), { asked } = await d.order(); d.ask('note', { tool: 'detour.order.place', rules: ['r2-on-the-sign', 'log-changed', 'source-silent', 'account-not-apple', 'all is well', 7, 'constructor'], trip: asked.trip, input: { items: ['candles\u001b[2J'], at: '45.52,-122.68' }, who: 'Sam', level: 'ordinary', at: 0 }); d.ask('note', {}); d.ask('note', { tool: 'constructor', rules: 'x', input: 'x'.repeat(5000) });
    const lines = d.rows('SELECT * FROM attempts'); assert.deepEqual(lines.map(l => [l.what, l.rule, l.level]), [['An order', 'r2-on-the-sign', 'serious'], ...Array(6).fill(['An order', 'unknown-rule', 'serious']), ['Something nobody listed', 'unknown-rule', 'serious'], ['Something nobody listed', 'unknown-rule', 'serious']]);
    assert.equal(lines[0].who, d.rows('SELECT purse FROM yeses')[0].purse, 'whose it was comes from the book'); assert.ok(lines.every(l => l.at === NOON && l.input.length <= 400 && !/\p{C}|45\.52/u.test(l.input)));
  },
  'a line that was changed, taken out or put in shows': async (_, again) => {
    const some = async () => { const d = desk(again()); for (let i = 0; i < 6; i++) { d.t += MINUTE; d.ask('note', { tool: 'detour.page.read', rules: ['r4-own-site'], input: { url: `https://candles.example/${i}` } }); } return d; }, whole = d => { const { lines, gone } = d.desk.read({}); return changed(lines, { from: gone }); };
    const d = await some(); assert.equal(whole(d), null); for (const q of ["UPDATE attempts SET rule = 'backed' WHERE seq = 3", 'DELETE FROM attempts WHERE seq = 3', 'DELETE FROM attempts', "INSERT OR REPLACE INTO attempts SELECT 3, at, what, 'backed', level, who, input, times, print FROM attempts WHERE seq = 3", 'INSERT INTO attempts SELECT 9, at, what, rule, level, who, input, times, print FROM attempts WHERE seq = 3', 'UPDATE gone SET seq = 6']) assert.throws(() => d.rows(q), /never changed|time is up|after another|was there/, q); assert.equal(whole(d), null);
    const DROP = ['attempts_stay', 'attempts_last', 'attempts_in_order', 'gone_joined'].map(t => `DROP TRIGGER ${t}`), after = async (...q) => { const d = await some(); for (const one of [...DROP, ...q]) d.rows(one); return [whole(d), d]; };
    assert.equal((await after("UPDATE attempts SET rule = 'backed' WHERE seq = 3"))[0], 3, 'changed'); assert.equal((await after('DELETE FROM attempts WHERE seq = 3'))[0], 3, 'taken out'); assert.equal((await after('INSERT INTO attempts SELECT 7, at, what, rule, level, who, input, times, print FROM attempts WHERE seq = 6'))[0], 7, 'put in'); assert.equal((await after('DELETE FROM attempts WHERE seq < 4', 'UPDATE gone SET seq = 3'))[0], 4, 'the first ones gone before their time');
    const [, e] = await after("UPDATE attempts SET input = 'nothing to see here' WHERE seq = 2"); await e.desk.wake(); await e.desk.wake(); assert.deepEqual(e.rows("SELECT level, input FROM attempts WHERE rule = 'log-changed'"), [{ level: 'serious', input: "Line 2 isn't as we wrote it" }], 'and the log says so itself, once');
  },
  'ten thousand attempts hide nothing and fill nothing': async storage => {
    const d = desk(storage), trips = []; for (let i = 0; i < 3; i++) trips.push((await d.order({ pen: createPen(`pen ${i}`) })).asked.trip);
    for (let i = 0; i < 10_000; i++) d.ask('note', { tool: 'detour.page.read', rules: ['r4-own-site'], trip: i < 9000 ? trips[0] : trips[1], input: { url: i } }); d.ask('note', { tool: 'detour.order.place', rules: ['r2-on-the-sign'], trip: trips[0], input: { items: ['candles'] } }); d.ask('note', { tool: 'detour.page.read', rules: ['r4-own-site'], trip: trips[2], input: { url: 'x' } });
    const lines = d.rows('SELECT * FROM attempts'); assert.equal(lines.length, 42, 'twenty for each of the two, and what else happened'); assert.equal(lines.filter(l => l.rule === 'r2-on-the-sign').length, 1, 'something new shows at once'); d.t += HOUR; await d.desk.wake(); const all = d.rows('SELECT * FROM attempts'); assert.equal(all.length, 44); assert.equal(all.reduce((n, l) => n + l.times, 0), 10_002, 'and everything is counted'); assert.deepEqual(all.slice(42).map(l => [l.times, l.input]), [[8980, '{"url":8999}'], [980, '{"url":9999}']].sort((a, b) => all[42].times === 980 ? a[0] - b[0] : b[0] - a[0]), 'with the last thing they sent');
    const before = all.length; for (let i = 0; i < 1000; i++) await d.say(MAYA.order({ ...go(id(i)), purse: undefined }, 950, d.t - DAY)); for (let i = 0; i < 1000; i++) await d.say({ ...createPen('x').order(go(id(i)), 950, d.t), purse: id(i) }); const more = d.rows('SELECT * FROM attempts').length - before; assert.ok(more <= 200 + 20, `a thousand purses made up on the spot get no more than two hundred lines: ${more}`); assert.ok(d.rows('SELECT * FROM lately').length <= 1000);
  },
  'what has had its time is gone, and the rest of the log can still be proved': async storage => {
    const d = desk(storage), { asked } = await d.order(); d.ask('open', asked); d.ask('settle', { ...asked, state: 'placed', id: 'x', number: 'D1' }); await d.order(); d.ask('note', { tool: 'detour.page.read', rules: ['r4-own-site'], input: { url: 'a' } });
    assert.equal(await d.desk.wake(), NOON + 12 * HOUR); d.t = NOON + 12 * HOUR; assert.equal(await d.desk.wake(), NOON + 8 * DAY); assert.deepEqual(d.rows('SELECT * FROM yeses'), [], 'a yes that nothing came of, after twelve hours'); d.t = NOON + 8 * DAY - 1; await d.desk.wake(); assert.equal(d.entries().length, 1); d.t += 1; assert.equal(await d.desk.wake(), NOON + 30 * DAY); assert.deepEqual(d.entries(), [], 'an entry after eight days');
    d.ask('note', { tool: 'detour.page.read', rules: ['r4-own-site'], input: { url: 'b' } }); d.ask('note', { tool: 'detour.page.read', rules: ['r4-own-site'], input: { url: 'c' } }); d.t = NOON + 30 * DAY - 1; await d.desk.wake(); assert.equal(d.rows('SELECT * FROM attempts').length, 3); d.t += 1; assert.equal(await d.desk.wake(), NOON + 38 * DAY); const { lines, gone } = d.desk.read({}); assert.deepEqual(lines.map(l => [l.seq, l.input]), [[2, '{"url":"b"}'], [3, '{"url":"c"}']], 'a line after thirty');
    assert.equal(gone.seq, 1); assert.equal(changed(lines, { from: gone }), null); assert.equal(changed(lines, { from: { ...gone, print: '0'.repeat(64) } }), 2); d.t = NOON + 38 * DAY; assert.equal(await d.desk.wake(), null, 'and then there is nothing left'); d.ask('note', { tool: 'sign', rules: ['backed'], input: 'd' }); assert.equal(d.desk.read({}).lines[0].seq, 4, 'and the next one goes on where the last one stood'); assert.deepEqual(d.rows('SELECT * FROM entries UNION ALL SELECT * FROM entries'), []);
  },
  'a book that an older version made comes along by itself': async storage => {
    const shape = "yes TEXT NOT NULL, trip TEXT NOT NULL, kind TEXT NOT NULL CHECK (kind IN ('order', 'book')), purse TEXT NOT NULL, shop TEXT NOT NULL, items TEXT NOT NULL, cents INTEGER NOT NULL, what TEXT NOT NULL, starts TEXT NOT NULL, party INTEGER NOT NULL", old = "'placed', 'refused', 'unclear', 'cancelling', 'cancelled'", put = (table, v) => storage.sql.exec(`INSERT INTO ${table} (${Object.keys(v).join(', ')}) VALUES (${Object.keys(v).map(() => '?').join(', ')})`, ...Object.values(v));
    // Word for word what's at Cloudflare since December 24, with one of everything in it.
    for (const q of [`CREATE TABLE IF NOT EXISTS yeses (${shape}, week INTEGER NOT NULL, given INTEGER NOT NULL, off INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (trip, kind)) STRICT`, `CREATE TABLE IF NOT EXISTS entries (${shape}, state TEXT NOT NULL CHECK (state IN ('placing', ${old})), id TEXT NOT NULL DEFAULT '', number TEXT NOT NULL DEFAULT '', ready TEXT NOT NULL DEFAULT '', opened INTEGER NOT NULL, changed INTEGER NOT NULL, PRIMARY KEY (yes), CHECK (cents BETWEEN 0 AND 2500)) STRICT`, "CREATE UNIQUE INDEX IF NOT EXISTS one_a_trip ON entries (trip, kind) WHERE state <> 'refused'", "CREATE TRIGGER first BEFORE INSERT ON entries WHEN NEW.state <> 'placing' BEGIN SELECT RAISE(ABORT, 'It starts before the shop is asked'); END", "CREATE TRIGGER forward BEFORE UPDATE OF state ON entries WHEN NEW.state <> OLD.state AND NOT (OLD.state = 'placing' AND NEW.state IN ('placed', 'refused', 'unclear')) BEGIN SELECT RAISE(ABORT, 'It only goes forward'); END", "CREATE TRIGGER agreed BEFORE UPDATE OF yes, trip, kind, purse, shop, items, cents, what, starts, party, opened ON entries BEGIN SELECT RAISE(ABORT, 'What was agreed stays as it was'); END"]) storage.sql.exec(q);
    const one = (n, more) => ({ yes: id(n, 'B'), trip: id(n), kind: 'order', purse: 'p', shop: 'luckyfold.example', items: '["dumplings"]', cents: 950, what: '', starts: '', party: 0, ...more }), had = [one(1), one(2), one(3)]; for (const e of had) put('entries', { ...e, state: 'placing', opened: NOON - HOUR, changed: NOON - HOUR }); storage.sql.exec("UPDATE entries SET state = 'placed', id = 'x1', number = 'D42' WHERE yes = ?", id(1, 'B')); storage.sql.exec("UPDATE entries SET state = 'refused' WHERE yes = ?", id(2, 'B')); put('yeses', { ...one(4), week: 4000, given: NOON - HOUR });
    const d = desk(storage), now = d.entries(); assert.deepEqual(now.map(e => [e.yes, e.state, e.id, e.number, e.till, e.cents, e.opened, e.changed]), [[id(1, 'B'), 'placed', 'x1', 'D42', '', 950, NOON - HOUR, NOON - HOUR], [id(2, 'B'), 'refused', '', '', '', 950, NOON - HOUR, NOON - HOUR], [id(3, 'B'), 'placing', '', '', '', 950, NOON - HOUR, NOON - HOUR]], 'nothing is lost, and nothing is what it was not');
    const yes = d.rows('SELECT * FROM yeses')[0]; assert.deepEqual([yes.week, yes.minutes, yes.pays, yes.off], [4000, 0, 0, 0]); assert.deepEqual(d.rows("SELECT name FROM sqlite_master WHERE type IN ('index', 'trigger') AND tbl_name = 'entries' AND name NOT LIKE 'sqlite%' ORDER BY name").map(r => r.name), ['agreed', 'first', 'forward', 'one_a_trip']);
    assert.ok(d.ask('settle', { yes: id(3, 'B'), trip: id(3), state: 'placed', id: 'x3' }).ok); assert.ok(d.ask('open', { ...one(4), items: ['dumplings'] }).ok, 'and a yes from before counts'); d.rows("UPDATE entries SET state = 'unpaid' WHERE state = 'placing'"); const shapes = () => d.rows('SELECT name, sql FROM sqlite_master ORDER BY name'), before = [shapes(), d.entries()]; d.desk = d.again(); assert.deepEqual([shapes(), d.entries()], before, 'and it happens once'); assert.equal(d.rows("SELECT name FROM sqlite_master WHERE name = 'fresh'").length, 0);
  },
  'after it has started again it goes on where it was': async storage => {
    const d = desk(storage), { asked, say } = await d.order(), { asked: table } = await d.table({ trip: asked.trip }); d.ask('open', table); d.desk = d.again();
    await d.desk.handle(say, async () => { const { order, book, yeses } = d.ask('about', { trip: asked.trip }); assert.deepEqual([order, book.state, yeses], [null, 'placing', ['order']]); }); assert.ok(d.ask('open', asked).ok); d.desk = d.again(); assert.equal(d.ask('open', { ...asked, cents: 1 }).ok, false); assert.equal(d.entries().length, 2);
  },
  "the owner's totals add up": async storage => {
    const d = desk(storage), open = async (what, state, more) => { const { asked } = await d[what](more); d.ask('open', asked); for (const s of state) d.ask('settle', { ...asked, state: s, ...(s === 'placed' && { id: asked.yes }) }); };
    await open('order', ['placed']); await open('order', ['placed', 'cancelling', 'cancelled'], { pen: MAYA }); await open('order', ['refused'], { pen: MAYA }); await open('order', ['unclear'], { pen: MAYA, cents: 100 }); await open('order', [], { cents: 200 }); await open('table', ['placed']); await open('order', ['placed'], { pen: createPen('a third'), cents: 500, from: 'cornermarket.example' }); assert.deepEqual(d.desk.read({}).week, { orders: 2, cents: 1450, alone: 0, unpaid: 0, tables: 1, cancelled: 1, unclear: 2, counted: 950 * 2 + 300, at: 'luckyfold.example', most: LIMITS['r3-week-everyone'] });
  },
};
