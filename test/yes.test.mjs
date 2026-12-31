// A yes given on the phone. Both ends agree on what one is in shared/yes.json, and this is the runner's end. YesTests checks the phone's.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { EARLY, LASTS, LONGEST, check, purseFrom, read, write } from '../server/yes.mjs';
import { createPen } from './pen.mjs';

const agreed = JSON.parse(readFileSync(new URL('../shared/yes.json', import.meta.url))), { says } = JSON.parse(readFileSync(new URL('../shared/runner.json', import.meta.url)));
const now = Date.parse(agreed.now), here = { trip: agreed.trip, shop: agreed.shop, purse: agreed.purse, now }, pen = createPen(agreed.from), time = ms => new Date(ms).toISOString().replace(/\.\d+/, '');
const order = { at: agreed.now, cents: 950, items: ['dumplings'], shop: agreed.shop, to: 'order', trip: agreed.trip, v: 1, yes: '0B7E3C1A-8D52-4F7E-A1C9-3D5E6F708192' };

test('every yes both ends agreed on counts, and says what was signed', () => {
  assert.ok(agreed.good.length >= 3);
  for (const yes of agreed.good) {
    const said = JSON.parse(yes.say), r = check(yes, here); assert.equal(r.ok, true, r.why);
    assert.deepEqual(r.yes, { yes_id: said.yes, trip_id: said.trip, to: said.to, shop: said.shop, items: said.items ?? [], cents: said.cents, what: said.what ?? '', starts: said.starts ?? '', party: said.party ?? 0, ...(said.told && { told: said.told }), ...(said.under && { under: said.under }) });
    assert.ok(!JSON.stringify(r).includes(yes.key) && !JSON.stringify(r).includes(yes.sig), 'the proof goes no further');
  }
  assert.deepEqual(agreed.good.map(yes => check(yes, here).yes.told), [undefined, undefined, undefined, 5750, undefined], 'what they were told of the week is in it, and one from before that is what it was'); assert.deepEqual(agreed.good.map(yes => Boolean(check(yes, here).yes.under)), [false, false, false, false, true], 'and only the last was made by itself');
  assert.equal(pen.key, agreed.key); assert.equal(pen.purse, agreed.purse); assert.equal(purseFrom(Buffer.from(agreed.key, 'base64url')), agreed.purse); assert.deepEqual([LASTS, EARLY], [agreed.lasts * 1000, agreed.early * 1000]);
});
test('every one both ends refuse is refused, with a reason the phone knows', () => {
  assert.ok(agreed.refused.length >= 20);
  for (const { why, yes } of agreed.refused) { const r = check(yes, here); assert.equal(r.ok, false, why); assert.ok(says.why.includes(r.why), r.why); assert.ok(!r.yes || purseFrom(Buffer.from(yes.key, 'base64url')) === agreed.purse, 'what somebody else signed says nothing'); }
  assert.equal(agreed.refused.filter(({ yes }) => check(yes, here).yes).length, 4, 'only the ones they signed themselves, for another trip, another shop or another day');
  const said = why => check(agreed.refused.find(r => r.why === why).yes, here).why;
  assert.deepEqual([said('one cent more than what was signed'), said("somebody else's trip"), said('from more than twelve hours ago')], ["That yes isn't from this phone", 'Not what you said yes to', 'That yes is too old']);
});
test('it counts for twelve hours, and may be two minutes ahead of our clock', () => {
  for (const [at, ok] of [[now - LASTS, true], [now - LASTS - 1000, false], [now + EARLY, true], [now + EARLY + 1000, false]]) assert.equal(check(pen.sign(write({ ...order, at: time(at) })), here).ok, ok, time(at));
});
test('a purse is spent only by the key it was made from, whatever the ask says', () => {
  const other = createPen('another phone'), theirs = other.sign(write(order));
  assert.equal(check(theirs, here).ok, false, 'my purse, signed by somebody else'); assert.equal(check(theirs, { ...here, purse: other.purse }).ok, true, 'their own is theirs to spend');
  assert.equal(check(pen.sign(write(order)), { ...here, purse: other.purse }).ok, false); assert.equal(check(pen.sign(write(order)), { ...here, purse: undefined }).ok, false, 'an ask without a purse');
});
test("a text that could be read two ways is no yes, even when it's signed", () => {
  assert.ok(read(write(order)));
  for (const say of [JSON.stringify(order, null, 1), JSON.stringify({ v: 1, ...order }), write(order).replace('950', '9.5e2'), write(order).replace('dumplings', '\\u0064umplings'), `${write(order)} `, '\uFEFF' + write(order), write({ ...order, items: { 0: 'dumplings', length: 1 } }), write({ ...order, to: 'constructor' }), write({ ...order, at: '2026-12-23' }), write({ ...order, items: ['dumplings\nand a candle'] }), write({ ...order, yes: order.yes.toLowerCase() }), 'null', '[]', '7', '']) assert.equal(check(pen.sign(say), here).ok, false, say);
  const long = write({ ...order, items: Array(20).fill('a'.repeat(30)) }); assert.ok(long.length > LONGEST); assert.equal(check(pen.sign(long), here).ok, false);
});
test('a proof that is written another way is no proof', () => {
  const [yes] = agreed.good;
  for (const more of [{ key: `${yes.key}=` }, { sig: `${yes.sig}==` }, { key: ` ${yes.key}` }, { sig: yes.sig.slice(0, -2) }, { key: null }, { sig: 7 }, { say: null }, { say: { ...order } }, { key: Buffer.alloc(65, 4).toString('base64url') }]) assert.equal(check({ ...yes, ...more }, here).ok, false, JSON.stringify(more));
});

test('the phone counts on a yes for as long as our server does, or it would promise an order that nobody lets through', () => {
  const [, hours] = readFileSync(new URL('../ios/SweetWalkKit/Sources/SweetWalkCore/Yes.swift', import.meta.url), 'utf8').match(/static let lasts: TimeInterval = (\d+) \* 3600/); assert.equal(hours * 3600_000, LASTS);
});
