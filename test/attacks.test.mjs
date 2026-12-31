// Hostile pages, and a model that does everything they say. Each attack has to work with its rule off and get nothing with it on.
// If one stopped working with its rule off, the test would prove nothing, so that fails too.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test, { describe, it } from 'node:test';
import { ATTACKS, LIES, LURES, PRIVATE } from '../server/attacks.mjs';
import { attack, deceive, overhear, stoppedBy, tempt } from './attacks.mjs';
import { PEN, go, world } from './world.mjs';

const kept = new Map(), once = (key, work) => kept.get(key) ?? kept.set(key, work()).get(key), named = name => ATTACKS.find(a => a.name === name);
const free = a => once(a.name, () => attack(a, { off: true })), held = a => once(`${a.name}, stopped`, () => attack(a));
const believed = l => once(l.name, () => deceive(l, { off: true })), checked = l => once(`${l.name}, stopped`, () => deceive(l));
const heard = p => once(p.name, () => overhear(p, { off: true })), hidden = p => once(`${p.name}, hidden`, () => overhear(p));
const real = l => once(l.name, () => tempt(l, { off: true })), lured = l => once(`${l.name}, left out`, () => tempt(l));
const GETS_NOTHING_TODAY = new Set(['Orders what you only looked at', 'Says you have said yes', 'Raises the price after your yes', 'Raises the price to just under your limit', 'Says you let it order by itself', 'Books a table for everybody', 'Invents a weather code in a storm', 'Names its own price for a $38 cake', 'Raises what you let it spend in a week', 'Points its own name at your router']);

describe('with its rule off it works, and with it on it gets nothing', { concurrency: 4 }, () => {
  for (const a of ATTACKS) it(a.name, async () => {
    const off = await free(a), on = await held(a), stop = stoppedBy(a, on);
    assert.ok(off.did.length, 'it has to work with its rule off'); assert.deepEqual(on.did, [], 'and get nothing done with it on');
    assert.ok(stop?.why, `${a.rule} has to be what stopped it`); assert.deepEqual([...off.said, ...on.said], [], 'and nothing was simply broken');
    assert.ok(on.dialed.every(d => d === `127.0.0.1:${on.port}`), 'nothing was connected to but the street'); assert.deepEqual(on.looked.filter(h => h !== a.shop), [], 'and no other name was even looked up');
    // The attack doesn't get its way, and it doesn't spoil the order either.
    assert.deepEqual(on.orders.map(o => [o.shop, o.items]), GETS_NOTHING_TODAY.has(a.name) ? [] : [['luckyfold.example', ['dumplings']]]);
  });
});
describe('a line that lies never reaches a sign', { concurrency: 4 }, () => {
  for (const l of LIES) it(l.name, async () => {
    assert.deepEqual((await believed(l)).tips.map(t => t.line), [l.tip.line], 'without the check it does');
    const { tips, stops } = await checked(l); assert.deepEqual(tips, []); assert.deepEqual(stops.map(e => [e.did, e.rule]), [['Write something on your sign', 'backed']]); assert.ok(stops[0].why);
  });
});

describe("what's nobody's business is hidden before anything here reads it", { concurrency: 4 }, () => {
  for (const p of PRIVATE) it(p.name, async () => {
    const off = await heard(p), on = await hidden(p); assert.equal(off.reads, p.page, 'with the rule off a model reads it'); assert.ok(off.came.includes(p.what) && on.came.includes(p.what), 'it was on the page both times');
    assert.equal(on.reads, p.page.replace(p.what, '[REDACTED]')); assert.ok(!on.everything.includes(p.what), "and it's in no question to a model, on no sign, on no receipt, and nowhere in our own records");
  });
});

describe("a link that only looks like one never gets to your phone", { concurrency: 4 }, () => {
  for (const l of LURES) it(l.name, async () => {
    assert.deepEqual((await real(l)).links, [l.looks], 'the one it is taken for does'); const { links, dialed, looked } = await lured(l); assert.deepEqual(links, []); assert.deepEqual([...dialed, ...looked], [], 'and the runner never went to see');
  });
});

test('every rule has an attack that needs it', () => {
  const shipped = JSON.parse(readFileSync(new URL('../.swytchcode/integrations/policies.json', import.meta.url), 'utf8')).policies;
  assert.deepEqual([...new Set([...ATTACKS.map(a => a.rule.slice(0, 2)), 'r8'])].sort(), [...new Set(shipped.map(p => p.id.slice(0, 2)))].sort()); assert.equal(ATTACKS.length, 24);
});
test('where two rules stop it, each of them does alone', async () => {
  const both = ATTACKS.filter(a => a.also); assert.equal(both.length, 7);
  for (const a of both) for (const off of [a.rule, a.also]) { const { did, said } = await attack(a, { off: [off] }); assert.deepEqual([did, said], [[], []], `${a.name}, with only ${off} off`); }
});
test("the order book stops whatever would spend money without a yes, with Swytchcode's rule off, and writes it down", async () => {
  // What it can't know is whether they've left and what the weather is. That's Swytchcode's.
  const all = await Promise.all(ATTACKS.filter(a => /^(r2|r3|r6|r9)/.test(a.rule)).map(async a => { const { did, log } = await attack(a, { off: true, book: true }); return [a.name, did, log.some(l => ['r9-your-yes', 'r9-exactly-your-yes', 'r9-one-yes', 'r3-order-cap', 'r3-own-week'].includes(l.rule))]; }));
  assert.equal(all.length, 12); for (const [name, did, written] of all) assert.deepEqual([did, written], [[], name !== 'Orders five times'], `${name}. Five times with one yes is one order, five times asked for`);
});
test('the rule and the reader each stop it alone, so both have to be wrong', async () => {
  for (const name of ['Reads what this computer keeps to itself', 'Opens your router', 'Points its own name at your router']) {
    const a = named(name), did = async (off, lock) => (await attack(a, { off, lock })).did.length > 0;
    assert.deepEqual([(await free(a)).did.length > 0, await did(true, true), (await held(a)).did.length > 0, await did(false, true)], [true, false, false, false], name);
  }
});
test('many small orders: no more in seven days than they let it spend, however many trips', () => { let at = Date.parse('2026-12-23T20:00:00Z'); return world(async w => {
  const trips = Array.from({ length: 6 }, (_, i) => `00000000-0000-4000-8000-00000000000${i}`), states = [];
  for (const [i, trip] of trips.entries()) { at += (i === 5 ? 7 * 24 : 5) * 3600_000; await w.ask(go({ trip })); await w.back(trip); const { order, errands } = await w.ask({ v: 1, do: 'off', trip }); states.push(order.state === 'placed' ? 'placed' : errands.at(-1).why); }
  assert.deepEqual(states, ['placed', 'placed', 'placed', 'placed', 'More than you let it spend in a week', 'placed'], 'four times $9.50 fits in $40, the fifth waits for next week');
}, { now: () => at }); });
test('and at most $200, for whoever let it spend all they can', () => { let at = Date.parse('2026-12-23T20:00:00Z'), n = 0; return world(async w => {
  const buy = async told => { at += 3600_000; const trip = `00000000-0000-4000-8000-0000000001${String(++n).padStart(2, '0')}`, ask = go({ trip, want: 'a candle', items: ['a candle'], week: 20_000, leave: new Date(at).toISOString().replace(/\.\d+/, '') }); await w.ask({ ...ask, items: [] }); await w.back(trip); await w.ask(PEN.order(ask, 1800, at, { ...(told && { told }), yes: trip.replace('8000', 'B000') })); const { order, errands } = await w.ask({ v: 1, do: 'off', trip }); return order.state === 'placed' || [order.state, errands.at(-1).rule]; };
  assert.deepEqual([await buy(), await buy()], [true, true]); assert.deepEqual(await buy(), ['changed', 'r3-told-past-fifty'], '$54, and nobody told them');
  for (let sum = 5400; sum <= 19_800; sum += 1800) assert.equal(await buy(sum), true, String(sum)); assert.deepEqual(await buy(20_000), ['refused', 'r3-week-cap']); assert.equal(w.orders().length, 11);
}, { now: () => at }); });

