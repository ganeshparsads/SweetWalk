// An order at a real restaurant, from the first look to the page they pay on: the till's part, and then all of the way through the runner and the real rules.
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import test from 'node:test';
import { isAsk } from '../agent/shapes.mjs';
import { cartShown } from '../server/carts.mjs';
import { stateOf } from '../server/counter.mjs';
import { createDisk } from '../server/disk.mjs';
import { CASES } from './carts.mjs';
import { AREA, CART, PAGE, counter } from './sellers.mjs';
import { NOON, PEN, TRIP, go, world } from './world.mjs';

for (const [name, work] of Object.entries(CASES)) test(name, async () => { const made = [], again = () => { const d = createDisk(); made.push(d); return d; }; try { await work(again(), again); } finally { made.forEach(d => d.close()); } });

/** The whole way. `walk` gets the world, what a phone would ask, and a way to say yes. */
const whole = (walk, { state = 'order', knows = true, change = () => {}, ...options } = {}) => { let c; return world(async w => {
  const { sellers } = await c.near('2026-12-23'), square = sellers[0]?.square ?? 'x'.repeat(16), look = go({ items: [], pays: true, ...(knows && { carts: true }), place: { name: 'Lucky Fold', area: AREA, square, dish: 'Pork dumplings' } }), yes = (cents, more = {}) => PEN.order({ ...look, items: ['Pork dumplings'], ...more }, cents, c.t); for (const ask of [look, yes(950)]) assert.ok(isAsk(ask)); return walk(w, { c, look, yes, off: { v: 1, do: 'off', trip: TRIP, pays: true }, stop: { v: 1, do: 'stop', trip: TRIP }, pay: () => w.desk.pay({ trip: TRIP }) });
}, { now: () => NOON, counter: (disk, now) => { c = counter(disk, { state }); c.t = now(); change(c); return c.counter; }, ...options }); };

test('whole: a real restaurant has its price, waits for the yes and for setting off, and then there is a page', () => whole(async (w, { c, look, yes, off, pay }) => {
  await w.ask(look); const { order, errands } = await w.back(); assert.deepEqual(order, { state: 'none', items: ['Pork dumplings'], cents: 950, pay: true }); assert.ok(!errands.some(e => e.did.startsWith('Read')), 'it has no website, so nothing is read'); assert.equal((await pay()).state, 'none');
  assert.equal((await w.ask(yes(950))).order.state, 'waiting'); assert.equal(c.shop.count(CART), 0, 'not before they left'); const { order: due } = await w.ask(off); assert.deepEqual([due.state, due.cents, due.pay], ['unpaid', 950, true]); assert.equal(c.shop.count(CART), 1); assert.deepEqual([(await pay()).state, (await pay()).link], ['unpaid', PAGE]);
  const [{ args }] = w.asked.filter(a => a.tool === 'detour.order.place').slice(-1); assert.match(args.shop, /^square:[\w-]{16}$/); assert.equal(args.sign_shop, args.shop); assert.equal(args.cents, 950); assert.deepEqual(args.on_sign, ['Pork dumplings']); await w.ask(off); await w.ask(yes(950)); assert.equal(c.shop.count(CART), 1);
}));
test("whole: a phone that doesn't know the page is told the price and that it waits, and then that there's no order, before anybody asked for a cart", () => whole(async (w, { c, look, yes, off, pay }) => {
  await w.ask(look); assert.deepEqual((await w.back()).order, { state: 'none', items: ['Pork dumplings'], cents: 950, pay: true }); assert.equal((await w.ask(yes(950))).order.state, 'waiting'); assert.deepEqual((await w.ask(off)).order, { state: 'refused', items: ['Pork dumplings'], cents: 950, pay: true }); assert.deepEqual(await pay(), { trip: TRIP, state: 'refused', cents: 950 }); assert.equal(c.shop.count(CART), 0);
}, { knows: false }));
test("whole: what they don't make right now has no price, so there is nothing to say yes to", () => whole(async (w, { c, look, yes, off }) => {
  await w.ask(look); assert.deepEqual((await w.back()).order, { state: 'none', items: [], cents: 0 }); await w.ask(yes(950)); assert.equal((await w.ask(off)).order.state, 'refused'); assert.equal(c.shop.count(CART), 0);
}, { change: c => { c.shop.rows[0].items[0].menuHours.state = 'LOCAL_MENU_HOURS_STATE_AVAILABLE_LATER'; } }));
test('whole: a price that changed since the yes stops the order and says what it costs now', () => whole(async (w, { c, look, yes, off }) => {
  await w.ask(look); await w.back(); await w.ask(yes(950)); c.shop.rows[0].items[0].variations[0].price.amountCents = 1050; c.t += 2 * 60_000; const { order } = await w.ask(off); assert.deepEqual([order.state, order.cents, order.items], ['changed', 1050, ['Pork dumplings']]); assert.equal(c.shop.count(CART), 0); assert.equal((await w.ask(PEN.order({ ...look, items: ['Pork dumplings'] }, 1050, c.t))).order.state, 'unpaid', 'and a new yes to the new price is one'); assert.equal(c.shop.count(CART), 1);
}));
test('whole: weather, a yes to something else and somebody taking it back stop it there, too', async () => {
  await whole(async (w, { c, look, yes, off }) => { await w.ask(look); await w.back(); await w.ask(yes(950)); w.sky.is = 'storm'; const { order } = await w.ask(off); assert.equal(order.state, 'refused'); assert.equal(c.shop.count(CART), 0); });
  await whole(async (w, { c, look, yes, off }) => { await w.ask(look); await w.back(); await w.ask(yes(900)); await w.ask(off); assert.equal(c.shop.count(CART), 0); });
  await whole(async (w, { c, look, yes, off, stop }) => { await w.ask(look); await w.back(); await w.ask(yes(950)); await w.ask(stop); await w.ask(off); assert.equal(c.shop.count(CART), 0); });
  await whole(async (w, { c, look, yes, off, stop, pay }) => { await w.ask(look); await w.back(); await w.ask(yes(950)); await w.ask(off); await pay(); await w.ask(stop); assert.deepEqual([(await pay()).state, (await w.back()).order.state], ['theirs', 'unsure'], 'and once they had the page nobody claims it was called off'); });
});
test('whole: while it is only for looking there is no price from the helper, and no yes gets anywhere', () => whole(async (w, { c, look, yes, off }) => {
  await w.ask(look); assert.deepEqual((await w.back()).order, { state: 'none', items: [], cents: 0 }); await w.ask(yes(950)); const { order } = await w.ask(off); assert.equal(order.state, 'refused'); assert.equal(c.shop.count(CART), 0);
}, { state: 'look' }));
test("how a cart stands is never more than what we know: before anybody had the page it's off or late, and after that it's between them and the restaurant", () => {
  const said = (state, s = {}) => cartShown({ state }, s); assert.deepEqual([said('placing'), said('unpaid'), said('unpaid', { told: 1 })], ['asking', 'unpaid', 'unpaid']); assert.deepEqual([said('unpaid', { why: 'stop' }), said('refused', { why: 'stop' }), said('refused', { why: 'late' }), said('refused', {})], ['off', 'off', 'late', 'refused']);
  for (const why of ['stop', 'late']) assert.equal(said('unpaid', { why, told: 1 }), 'theirs', 'they may have paid'); for (const state of ['unclear', 'placed', 'cancelled', 'cancelling']) assert.equal(said(state, { told: 1 }), 'theirs', state);
});
test('the container has no way to a cart, to who sells there or to what is kept about them, by any name', () => whole(async (w, { c }) => {
  const items = ['Pork dumplings'], shop = `square:${(await c.near('2026-12-23')).sellers[0].square}`; for (const way of ['cart', 'basket', 'near', 'sellers', 'look', 'card', 'takes', 'tidy', 'counter', 'till', 'pay']) assert.equal(await w.desk.ask(way, JSON.stringify({ shop, items, cents: 950, unit: 'LFOLD00000001', lines: [{ item: 'x', size: 'y', many: 1 }] })), null, way);
  assert.deepEqual(await w.desk.ask('price', JSON.stringify({ shop, items })), { cents: 950, said: items }); assert.equal(c.shop.count(CART), 0);
}));
const readFilesIn = dir => { const at = new URL(`../${dir}/`, import.meta.url); return readdirSync(at, { withFileTypes: true }).filter(f => f.isFile() && /\.(?:mjs|sh|json)$/.test(f.name)).map(f => new URL(f.name, at)); };
test('nothing in the repo can ask for a real cart but the one line that is handed out by the switch', () => {
  const all = ['agent', 'edge', 'gate', 'server', 'ios/ci_scripts', 'model'].flatMap(d => readFilesIn(d)), named = all.filter(f => readFileSync(f, 'utf8').includes(CART)).map(f => f.pathname.split('/').slice(-2).join('/')); assert.deepEqual(named, ['server/sellers.mjs']); assert.equal(readFileSync(new URL('../server/sellers.mjs', import.meta.url), 'utf8').split(CART).length, 2);
  for (const f of ['edge/inside.mjs', 'dev.mjs']) assert.deepEqual([...readFileSync(new URL(`../${f}`, import.meta.url), 'utf8').matchAll(/createSellers\((.*?)\),/g)].map(m => m[1]), [f === 'dev.mjs' ? "{ carts: shops === 'order' }" : "{ carts: state === 'order' }"], f);
});
test('real restaurants stay off unless the setting is exactly one of the two words that switch them on', () => {
  for (const said of [undefined, null, '', 'on', 'yes', 'true', 'ORDER', ' order', 'look,order', 'live']) assert.equal(stateOf(said), 'off', `${said}`); assert.deepEqual(['off', 'look', 'order'].map(stateOf), ['off', 'look', 'order']);
});
