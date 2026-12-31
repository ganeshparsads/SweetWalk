// What the coach remembers, on this computer's memory. Nobody can say or ask anything for somebody else, it's all gone when they say so, and nothing lasts longer than it should.
import assert from 'node:assert/strict';
import test from 'node:test';
import { MOST } from '../agent/coach.mjs';
import { LASTS, LIMITS, LONGEST, createKeeper, read, write } from '../server/coach.mjs';
import { createDisk } from '../server/disk.mjs';
import { EARLY, read as readYes } from '../server/yes.mjs';
import { read as readMe } from '../server/people.mjs';
import note from '../shared/note.json' with { type: 'json' };
import { DAY, NOON } from './book.mjs';
import { HERS, PAD, PHONE, PROFILE, dayOf, fullest, gone, hear, id, iso, passed, signed, went } from './coach.mjs';

const PLAN = { is: 'set', by: 'rules', aim: { days: 2, minutes: 10, turn: 'start' }, week: { days: 0, minutes: 0 }, next: { kind: 'bakery', part: 'midday', minutes: 10 } };
/** A keeper with a coach that only writes down what it heard. */
function keeper({ think = async () => PLAN, ...options } = {}) {
  const storage = createDisk(), it = { storage, t: NOON, heard: [], rows: q => storage.sql.exec(q).toArray().map(r => ({ ...r })), again: () => { it.keeper = createKeeper({ storage, now: () => it.t, think: async (...a) => { it.heard.push(a); return think(...a); }, ...options }); } };
  it.again(); it.says = (pen, more) => it.keeper.ask(hear(pen, { at: it.t, ...more })); it.last = () => it.heard.at(-1)[0]; it.all = () => ['coached', 'strolls', 'nudges'].map(t => it.rows(`SELECT * FROM ${t}`).length); return it;
}

test('kept: what somebody says is there the next time, and through a start', async () => {
  const k = keeper(), walk = went(3), no = passed(1, 'far'); assert.deepEqual(await k.says(PHONE, { profile: PROFILE, strolls: [no, walk] }), PLAN); k.again(); await k.says(PHONE);
  assert.deepEqual([k.last().profile, k.last().strolls], [PROFILE, [walk, no]], 'the oldest first'); assert.deepEqual(k.last().now, { day: dayOf(0), part: 'midday' });
});
test('kept: a walk said twice is one walk, and the later word counts', async () => { const k = keeper(), walk = went(0); await k.says(PHONE, { strolls: [walk] }); await k.says(PHONE, { strolls: [{ ...walk, worth: true }] }); assert.deepEqual(k.last().strolls, [{ ...walk, worth: true }]); });
test("kept: nobody hears or changes anything of somebody else's", async () => {
  const k = keeper(), walk = went(0); await k.says(PHONE, { profile: PROFILE, strolls: [walk] }); await k.says(HERS, { strolls: [{ ...walk, kind: 'soup' }] }); assert.deepEqual([k.last().profile, k.last().strolls.map(s => s.kind)], [null, ['soup']], 'the same number is no way in');
  await k.keeper.ask(gone(HERS, k.t)); await k.says(PHONE); assert.deepEqual(k.last().strolls, [walk]);
});
test('kept: only what a phone signed itself, right now, and written the one way counts', async () => {
  const k = keeper(), good = hear(PHONE), said = JSON.parse(good.say), other = hear(HERS);
  for (const no of [{ ...good, key: other.key }, { ...good, sig: other.sig }, { ...good, say: good.say.replace('midday', 'evening') }, PHONE.sign(JSON.stringify(said, null, 1)), PHONE.sign(JSON.stringify({ v: 1, ...said })), signed(PHONE, { ...said, purse: HERS.purse }), signed(PHONE, { ...said, v: 2 }), signed(PHONE, { ...said, coach: 'all' }), signed(PHONE, { ...said, strolls: [went(-1)] }), signed(PHONE, { ...said, strolls: [went(MOST.back + 1)] }), signed(PHONE, { ...said, now: { day: dayOf(2), part: 'midday' } }), signed(PHONE, { v: 1, at: said.at, coach: 'gone', now: said.now })]) assert.equal(await k.keeper.ask(no), null, no.say);
  const twice = went(0); assert.equal(await k.says(PHONE, { strolls: [twice, twice] }), null); assert.equal(await k.says(PHONE, { strolls: Array.from({ length: MOST.strolls + 1 }, () => went(0)) }), null);
  for (const late of [EARLY + 1000, -EARLY - 1000]) assert.equal(await k.keeper.ask(hear(PHONE, { at: k.t + late })), null); assert.deepEqual([k.heard.length, k.all()], [0, [0, 0, 0]]);
});
test('kept: a word to the coach is no yes and nothing about an account, and neither of those is one to the coach', () => {
  for (const { say } of [hear(PHONE), gone(PHONE)]) { assert.equal(readYes(say), null); assert.equal(readMe(say), null); } assert.equal(read(write({ at: iso(NOON), me: 'gone', v: 1 })), null);
});
test('kept: the fullest message there can be fits', async () => { const k = keeper(), full = fullest(PHONE, note); assert.ok(full.say.length <= LONGEST, `${full.say.length}`); assert.ok(JSON.stringify(full).length < 8000, `${JSON.stringify(full).length}`); assert.equal((await k.keeper.ask(full)).is, 'set'); });
test('kept: phones of one person know the same, and forget it together', async () => {
  let its = [PHONE.purse, PAD.purse]; const k = keeper({ together: p => its.includes(p) ? its : [p] }); await k.says(PHONE, { profile: PROFILE, strolls: [went(1)] }); await k.says(PAD, { strolls: [went(0)] }); assert.equal(k.last().strolls.length, 2); assert.deepEqual(k.last().profile, PROFILE);
  await k.says(HERS, { strolls: [went(0)] }); assert.equal(k.last().strolls.length, 1); k.t += 1000; assert.deepEqual(await k.keeper.ask(gone(PAD, k.t)), { is: 'gone' }); assert.deepEqual(k.all(), [1, 1, 1], 'and hers stays');
});
test("kept: what's forgotten doesn't come back with something they had signed before", async () => { const k = keeper(), before = hear(PHONE, { strolls: [went(0)] }); k.t += 1000; await k.keeper.ask(gone(PHONE, k.t)); assert.deepEqual(await k.keeper.ask(before), { is: 'gone' }); assert.deepEqual(k.all(), [0, 0, 0]); k.t += 1000; await k.says(PHONE); assert.deepEqual(k.last().strolls, [], 'and a new start is one'); });
test('kept: what is forgotten while the model thinks is not written down after that', async () => { let go; const k = keeper({ think: () => new Promise(ok => { go = () => ok(PLAN); }) }), asking = k.says(PHONE, { strolls: [went(0)] }); await null; k.keeper.forget(PHONE.purse); go(); await asking; assert.deepEqual(k.all(), [0, 0, 0]); });
test('kept: it learns whether what it suggested got them out', async () => {
  const k = keeper(); await k.says(PHONE); k.t += DAY; const day = dayOf(1); await k.keeper.ask(hear(PHONE, { at: k.t, now: { day }, strolls: [{ ...went(0), day }] })); assert.deepEqual(k.last().nudges.map(n => [n.kind, n.minutes, n.went]), [['bakery', 10, true]]);
  k.t += 3 * DAY; await k.keeper.ask(hear(PHONE, { at: k.t, now: { day: dayOf(4) } })); assert.deepEqual(k.last().nudges.map(n => n.went), [true, true]); k.t += DAY; await k.keeper.ask(hear(PHONE, { at: k.t, now: { day: dayOf(5) } })); assert.deepEqual(k.last().nudges.map(n => n.went), [true, true, false]);
});
test('kept: there is only so much of everything', async () => {
  const k = keeper(); for (let i = 0; i < LIMITS.asked + 2; i++) await k.says(PHONE); assert.deepEqual(k.heard.map(h => h[1]).slice(-3), [true, false, false], 'then it answers without the model'); k.t += DAY; await k.keeper.ask(hear(PHONE, { at: k.t })); assert.equal(k.heard.at(-1)[1], true, 'until tomorrow');
  const many = keeper(); for (let i = 0; i * MOST.strolls < LIMITS.heard + 24; i++) await many.says(PHONE, { strolls: Array.from({ length: MOST.strolls }, () => went(i)) }); assert.equal(many.all()[1], LIMITS.heard);
  const full = keeper(); full.storage.transactionSync(() => { for (let i = 0; i < LIMITS.strolls; i++) full.storage.sql.exec('INSERT INTO strolls VALUES (?, ?, ?, ?)', PHONE.purse, id(), Math.floor(NOON / DAY) - 300, '{"did":"passed"}'); }); await full.says(PHONE, { strolls: [went(0)] }); assert.equal(full.all()[1], LIMITS.strolls); assert.equal(full.last().strolls.at(-1).day, dayOf(0), 'the newest stay');
  const busy = keeper(); busy.storage.transactionSync(() => { for (let i = 0; i < LIMITS.fresh; i++) busy.storage.sql.exec('INSERT INTO coached VALUES (?, NULL, ?, ?, 0, 0)', `p${i}`, Math.floor(NOON / DAY), Math.floor(NOON / DAY)); }); assert.deepEqual(await busy.says(PHONE, { strolls: [went(0)] }), { is: 'enough' }); assert.equal(busy.all()[1], 0);
});
test('kept: half a year without a word, and nothing is left. A walk goes after a year anyway', async () => {
  const k = keeper(); assert.equal(k.keeper.tidy(), null); await k.says(PHONE, { profile: PROFILE, strolls: [went(300), went(0)] }); const next = k.keeper.tidy(); assert.ok(next > k.t && next <= k.t + (LIMITS.nudges + 1) * DAY);
  k.t += 70 * DAY; k.keeper.tidy(); assert.deepEqual(k.all(), [1, 1, 0]); k.t = NOON + (LASTS - 1) * DAY; k.keeper.tidy(); assert.equal(k.all()[0], 1); k.t += DAY; k.keeper.tidy(); assert.deepEqual(k.all(), [0, 0, 0]); assert.equal(k.keeper.tidy(), null);
});
