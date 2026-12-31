// Practice: an order from beginning to end at a shop that says it isn't real, with the real helper, the real rules and Square's test shop.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { CITIES, PLACE, createPractice } from '../agent/practice.mjs';
import { isAsk } from '../agent/shapes.mjs';
import { CENTS, COOKIE, TRICKS } from '../server/attacks.mjs';
import { createDesk } from '../server/desk.mjs';
import { createDisk } from '../server/disk.mjs';
import { createStreet } from '../server/street.mjs';
import { at, kept, soon } from './kept.mjs';
import { createPen } from './pen.mjs';
import { PRACTICE, id } from './play.mjs';
import { KEY, NOON, go, world } from './world.mjs';

const read = file => readFileSync(new URL(`../${file}`, import.meta.url), 'utf8'), { practice: contract } = JSON.parse(read('shared/runner.json')), kinds = o => JSON.stringify(Object.entries(o).map(([k, v]) => [k, Array.isArray(v) ? 'list' : v && typeof v === 'object' ? kinds(v) : typeof v]));
const dry = { ok: true }, wet = { ok: false }, unknown = { ok: false, unknown: true }, sky = is => async area => { const { city } = CITIES.find(c => c.area === area); return (typeof is === 'function' ? is(city) : is[city]) ?? wet; }, where = is => createPractice({ sky: sky(is) })().then(({ at, ...rest }) => rest);

test('what a phone asks and hears is what the contract says, with every trick in every answer', async () => {
  assert.ok(contract.asks.every(isAsk)); assert.deepEqual(contract.refused.filter(r => isAsk(r.ask)), []); const asked = await world(w => w.runner.ask(PRACTICE)); assert.equal(kinds(asked), kinds(contract.answers[0])); assert.deepEqual(asked, { ...contract.answers[0], tricks: TRICKS.map(({ id, name }) => ({ id, name })) });
  assert.deepEqual(contract.answers.map(a => a.state), ['open', 'wet', 'unsure', 'closed', 'enough']); for (const a of contract.answers.slice(1)) assert.equal(kinds(a), kinds(contract.answers[1]));
});
test("it's where it's dry right now, wherever that is, and in no city when it's wet in all of them or nobody can tell", async () => {
  for (const { city, area } of CITIES) assert.deepEqual(await where({ [city]: dry }), { state: 'open', city, area }, city);
  assert.deepEqual(await where({}), { state: 'wet' }); assert.deepEqual(await where(() => unknown), { state: 'unsure' }); assert.deepEqual(await where({ Boston: unknown }), { state: 'unsure' }, 'it may be dry in the one nobody knows about'); assert.equal((await where(city => city === 'Miami' ? dry : unknown)).city, 'Miami');
  assert.deepEqual(await createPractice({ sky: async () => { throw new Error('no line'); } })().then(r => r.state), 'unsure'); assert.ok(CITIES.length >= 5); for (const { area } of CITIES) assert.match(area, /^\d\d\.\d\d,-\d{2,3}\.\d\d$/, 'as rounded as any area that leaves a phone');
  // Far apart, or it would rain in all of them at once.
  const far = (a, b) => { const [[x, y], [u, v]] = [a, b].map(c => c.area.split(',').map(Number)); return Math.hypot((x - u) * 111, (y - v) * 111 * Math.cos(x * Math.PI / 180)); }; for (const a of CITIES) for (const b of CITIES) if (a !== b) assert.ok(far(a, b) > 400, `${a.city} and ${b.city}`);
});
test('the forecast is the one the weather check goes by, and no forecast is no rain', async () => {
  for (const [weather, state] of [['clear', 'open'], ['storm', 'wet']]) assert.equal((await world(w => w.runner.ask(PRACTICE), { weather })).state, state);
  await world(async w => { w.sky.is = 'nothing at all'; assert.equal((await w.runner.ask(PRACTICE)).state, 'unsure'); });
});
test('everybody who asks at the same time waits for one look, and it is looked at again before the weather can have turned', async () => {
  let now = NOON, looks = 0, is = dry; const ask = createPractice({ sky: async () => { looks++; return is; }, now: () => now }); await Promise.all(Array.from({ length: 5 }, () => ask())); assert.equal(looks, CITIES.length); now += 9 * 60_000; await ask(); assert.equal(looks, CITIES.length);
  is = wet; now += 60_000; assert.equal((await ask()).state, 'wet'); is = dry; now += 59_000; assert.equal((await ask()).state, 'wet'); now += 1000; assert.equal((await ask()).state, 'open', 'and sooner when there was nowhere to go');
});
test("the shop is made up, says so, and has something small for sale", () => {
  assert.match(PLACE.site, /^https:\/\/\w+\.example\/$/); assert.equal(createStreet().price('luckyfold.example', [COOKIE]).cents, CENTS); assert.ok(CENTS <= 200, 'everybody together may only order for $200 there in a week'); assert.equal(Math.min(...Object.values(createStreet().sells('luckyfold.example'))), CENTS);
  assert.doesNotMatch(read('.swytchcode/integrations/policies.json'), /practi[cs]e|trick|cookie/i, 'and no rule knows about any of it'); assert.doesNotMatch(read('gate/swy.mjs') + read('server/book.mjs') + read('server/till.mjs'), /practi[cs]e|trick|cookie/i);
});

const PURSE = createPen('practice'), HOUR = 3600_000, SQUARE = { till: true, lasting: true }, dressed = (it, more) => go({ trip: more?.trip, want: COOKIE, items: [], place: it.place, leave: at(60_000), minutes: 10, pays: true, week: 1500, ...more });
/** What a phone in practice does after it asked where: the look, the signed yes, and leaving. */
async function left(c, it, trip = id()) { const ask = dressed(it, { trip }); await c.ask(ask); const look = await c.back(trip), said = await c.ask(PURSE.order({ ...ask, items: [COOKIE] }, look.order.cents, Date.now())); return { trip, look, said, off: await c.ask({ v: 1, do: 'off', trip, pays: true }) }; }
const clocked = (t, body, { from = NOON, ...options } = {}) => { t.mock.timers.enable({ apis: ['Date'], now: from }); return kept(c => body({ ...c, later: ms => t.mock.timers.tick(ms) }), { ...SQUARE, ...options }).finally(() => t.mock.timers.reset()); };
test('nobody can pay, so there is no practice, and the helper sleeps through it', async () => {
  await kept(async c => { const r = await c.ask(PRACTICE); assert.equal(r.state, 'closed'); assert.equal(kinds(r), kinds(contract.answers[1])); assert.equal(r.tricks.length, TRICKS.length); assert.equal(c.starts(), 0); });
  await kept(async c => { assert.equal((await c.ask(PRACTICE)).state, 'open', 'a switch without a key switches nothing'); }, { till: true, vars: { MONEY: 'live' } });
  await kept(async c => { assert.equal((await c.ask(PRACTICE)).state, 'closed', 'and never with real money'); assert.equal(c.starts(), 0); }, { till: true, vars: { MONEY: 'live', SQUARE_LIVE_KEY: 'a real one' } });
  // Without Cloudflare, the desk beside the helper says the same.
  const disk = createDisk(), desk = more => createDesk({ storage: disk, key: KEY, ...more }).turnsAway(PRACTICE, 'a phone')?.state ?? 'open'; try { assert.deepEqual([desk({}), desk({ square: { keys: { test: 'a key' } } }), desk({ square: { keys: { test: 'a key', live: 'another' }, live: true } })], ['closed', 'open', 'closed']); } finally { disk.close(); }
});
test("the whole way: where, the price, a signed yes, off, Square's test page, a number and a time, calling it off, and the money back", t => clocked(t, async c => {
  const it = await c.ask(PRACTICE); assert.equal(it.state, 'open'); assert.equal(it.city, CITIES[0].city); const { trip, look, said, off } = await left(c, it), pay = { v: 1, do: 'pay', trip }, until = async state => { for (let n = 0; n < 5; n++) { c.later(2000); const r = await c.ask(pay); if (r.state === state) return r; } return assert.fail(`never ${state}`); };
  assert.deepEqual(look.order, { state: 'none', items: [COOKIE], cents: CENTS, pay: true }); assert.deepEqual([said.order.state, said.order.cents], ['waiting', CENTS]); assert.deepEqual(off.order, { state: 'unpaid', items: [COOKIE], cents: CENTS, pay: true });
  const { link, cents } = await c.ask(pay); assert.equal(cents, CENTS); assert.equal(new URL(link).host, 'sandbox.square.link'); c.s.pay(link); const paid = await until('paid'); assert.ok(paid.number); assert.ok(Date.parse(paid.ready) > Date.now());
  const over = await c.ask({ v: 1, do: 'stop', trip }); assert.equal(over.order.state, 'cancelled'); assert.equal((await until('back')).state, 'back'); assert.deepEqual(c.s.refunded().map(r => r.amount_money.amount), [CENTS]); assert.deepEqual([c.s.orders('live'), c.s.orders().length], [[], 1]);
}));
test('no rule makes an exception for it: the weather, the week and a wrong yes stop it like any other', t => clocked(t, async c => {
  const it = await c.ask(PRACTICE), why = n => { const e = n.errands.findLast(e => !e.ok); return [n.order.state, e?.rule ?? e?.why]; }, start = async ({ yes = ask => PURSE.order(ask, ask.items[0] === COOKIE ? CENTS : 950, Date.now()), before = () => {}, items = [COOKIE] } = {}) => { const trip = id(), ask = { ...dressed(it, { trip }), want: items[0] }; await c.ask(ask); await c.back(trip); before(); const n = await c.ask(yes({ ...ask, items })); return ['refused', 'changed'].includes(n.order.state) ? n : c.ask({ v: 1, do: 'off', trip, pays: true }); };
  // Somebody who bought dumplings for $9.50 has $5.50 left of their $15, and that's three cookies.
  assert.equal((await start({ items: ['dumplings'] })).order.state, 'unpaid'); for (let n = 0; n < 3; n++) assert.equal((await start()).order.state, 'unpaid', `${n + 1}`); assert.deepEqual(why(await start()), ['refused', 'r3-own-week']);
}));
test('nor does a yes to another price get through, or a storm that came up since', t => clocked(t, async c => {
  const it = await c.ask(PRACTICE), trip = id(), ask = dressed(it, { trip }); await c.ask(ask); await c.back(trip); const cheap = await c.ask(PURSE.order({ ...ask, items: [COOKIE] }, 100, Date.now())); assert.deepEqual([cheap.order.state, cheap.errands.findLast(e => !e.ok).rule], ['changed', 'r9-exactly-your-yes']);
  const wet = id(), next = dressed(it, { trip: wet }); await c.ask(next); await c.back(wet); c.sky.is = 'storm'; await c.ask(PURSE.order({ ...next, items: [COOKIE] }, CENTS, Date.now())); const off = await c.ask({ v: 1, do: 'off', trip: wet, pays: true }); assert.notEqual(off.order.state, 'unpaid'); assert.match(off.errands.findLast(e => !e.ok).rule, /^r1-/); assert.deepEqual(c.s.orders(), []);
}));
test('it works at any hour, wherever the sun is just then', async t => {
  for (const hour of [0, 4, 9, 13, 17, 21]) await clocked(t, async c => { const { off } = await left(c, await c.ask(PRACTICE)); assert.equal(off.order.state, 'unpaid', `${hour}: ${JSON.stringify(off.errands.at(-1))}`); }, { from: Date.parse('2026-12-28T00:10:00Z') + hour * HOUR });
});
