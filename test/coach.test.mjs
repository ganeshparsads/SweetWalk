// The coach: how it decides what somebody should go for, and what it hears about them. What's kept of that is in keeper-of-coach.test.mjs.
import assert from 'node:assert/strict';
import test from 'node:test';
import { BECAUSE, LEAST, MOST, SAYS, START, STEP, aimOf, beliefs, createCoach, draw, heard, holds, ideas, isNow, isProfile, isStroll, told, weekOf, weeksOf } from '../agent/coach.mjs';
import note from '../shared/note.json' with { type: 'json' };
import { PROFILE, countOf, dayOf, dice, passed, went } from './coach.mjs';

const TODAY = countOf(dayOf(0)), NOW = { day: dayOf(0), part: 'midday', sky: 'cold' }, week = more => ({ days: 0, minutes: 0, usual: 0, far: 0, ...more }), good = (aim, more) => week({ days: aim.days, usual: aim.minutes, ...more });

test('coach: a walk has a kind of place and never which one', () => {
  assert.ok(isStroll(went())); assert.ok(isStroll(passed(1, 'far'))); assert.ok(isStroll(went(0, { worth: true, ordered: true, sky: 'dry', instead: 'TV' })));
  for (const no of [{ place: 'Lucky Fold' }, { kind: 'Lucky Fold' }, { day: '2026-02-30' }, { day: '2026-12-29T18:00:00Z' }, { minutes: 0 }, { minutes: 7.5 }, { minutes: 500 }, { id: 'sam' }, { why: 'far' }, { worth: 'yes' }]) assert.ok(!isStroll(went(0, no)), JSON.stringify(no));
  for (const no of [{ worth: true }, { ordered: true }, { why: 'it hurts' }]) assert.ok(!isStroll({ ...passed(), ...no }), JSON.stringify(no));
});
test('coach: what they say about themselves is numbers and words from our own lists', () => {
  assert.ok(isProfile(PROFILE)); for (const no of [{ name: 'Sam' }, { most: 90 }, { days: 8 }, { joys: ['pottery with Maya'] }, { goals: ['lose weight'] }, { weight: 80 }]) assert.ok(!isProfile({ ...PROFILE, ...no }), JSON.stringify(no));
  assert.ok(isNow(NOW)); assert.ok(isNow({ day: NOW.day, part: 'evening' })); assert.ok(!isNow({ ...NOW, area: '45.52,-122.68' }));
});
test('coach: weeks begin on Monday, and one with nothing in it is there too', () => {
  assert.equal(new Date(weekOf(countOf('2026-12-27')) * 864e5).toISOString().slice(0, 10), '2026-12-21'); assert.equal(weekOf(countOf('2026-12-28')), countOf('2026-12-28'));
  const { past, now } = weeksOf([went(21), went(21, { minutes: 20 }), passed(20, 'far'), went(0)], TODAY); assert.deepEqual(past.map(w => [w.days, w.minutes, w.far]), [[1, 60, 1], [0, 0, 0], [0, 0, 0]]); assert.deepEqual([now.days, now.minutes], [1, 20]);
  assert.deepEqual(weeksOf([], TODAY).past, []);
});

test('coach: everybody begins gently, and never above what they want', () => {
  assert.deepEqual(aimOf([]), { ...START, turn: 'start' }); assert.deepEqual(aimOf([], { most: 5, days: 1 }), { days: 1, minutes: 5, turn: 'start' });
});
test('coach: a good week makes the next one a little more, minutes and days by turns', () => {
  const past = [], steps = []; for (let i = 0; i < 4; i++) { past.push(good(aimOf(past, PROFILE))); const { days, minutes, turn } = aimOf(past, PROFILE); steps.push([days, minutes, turn]); }
  assert.deepEqual(steps, [[2, 11, 'up'], [3, 11, 'up'], [3, 12, 'up'], [4, 12, 'up']]);
  assert.deepEqual(aimOf([week({ days: 3, usual: 50 })], { most: 60, days: 5 }), { days: 3, minutes: 53, turn: 'up' }, 'three minutes, however far they go already');
});
test('coach: too far makes it shorter, and a week that did not work out makes it easier', () => {
  assert.deepEqual(aimOf([week({ days: 2, usual: 10, far: 2 })], PROFILE), { days: 2, minutes: 9, turn: 'easier' }, 'even when they went as often as they should');
  assert.deepEqual(aimOf([week()], PROFILE), { days: 1, minutes: 9, turn: 'easier' }); assert.deepEqual(aimOf([week({ days: 1, usual: 10 })], PROFILE), { days: 2, minutes: 10, turn: 'same' });
  assert.deepEqual(aimOf(Array(50).fill(week()), PROFILE), { ...LEAST, turn: 'easier' }, 'and it never ends at nothing');
});
test('coach: whoever does more by themselves goes on from there', () => assert.deepEqual(aimOf([week({ days: 3, usual: 20 })], PROFILE), { days: 3, minutes: 22, turn: 'up' }));
test('coach: at what they want it stays', () => assert.deepEqual(aimOf([week({ days: 7, usual: 60 })], PROFILE), { days: 4, minutes: 30, turn: 'same' }));
/** Five hundred made-up years. `SEED=… node --test test/coach.test.mjs` tells the same ones again. */
test('coach: nobody is ever pushed by more than a small step, or past what they want', t => {
  const seed = Number(process.env.SEED ?? crypto.getRandomValues(new Uint32Array(1))[0]), roll = dice(seed), pick = n => Math.floor(roll() * n); t.diagnostic(`SEED=${seed}`);
  for (let life = 0; life < 500; life++) {
    const profile = { most: 5 + pick(56), days: 1 + pick(7) }, past = [];
    for (let w = 0; w < 52; w++) {
      const was = aimOf(past, profile); past.push(week({ days: pick(8), usual: pick(61), far: pick(4) })); const { days, usual, far } = past.at(-1), is = aimOf(past, profile), where = `SEED=${seed}, life ${life}, week ${w}`;
      assert.ok(is.minutes <= profile.most && is.days <= profile.days && is.minutes >= LEAST.minutes && is.days >= LEAST.days, where); assert.ok(is.minutes <= Math.max(was.minutes, usual) + STEP && is.days <= Math.max(was.days, days) + 1, where);
      if (far >= 2) assert.ok(is.minutes < was.minutes || is.minutes === LEAST.minutes, where);
    }
  }
});

test('coach: "too far" says nothing against the place, and a bad time nothing against the way', () => {
  const far = beliefs([passed(0, 'far', { minutes: 30, kind: 'trail' })], TODAY); assert.deepEqual([...far.keys()], ['far/long']); assert.deepEqual([...beliefs([passed(0, 'time')], TODAY).keys()], ['part/afternoon']); assert.deepEqual([...beliefs([passed(0, 'mood')], TODAY).keys()], ['kind/bakery']);
});
test('coach: what was long ago counts less, and a walk that was not worth it counts against its kind', () => {
  assert.equal(beliefs([went(45)], TODAY).get('kind/bakery').yes, 0.5); const no = beliefs([went(0, { worth: false })], TODAY); assert.deepEqual([no.get('kind/bakery').no, no.get('part/afternoon').yes], [1, 1]);
});
test("coach: what's hardly known gets its turn, and what's settled stays settled", () => {
  const roll = dice(7), spread = (all, joy) => { const got = Array.from({ length: 2000 }, () => draw(all, 'kind/x', joy, roll)), m = got.reduce((a, b) => a + b) / got.length; return [m, Math.sqrt(got.reduce((a, b) => a + (b - m) ** 2, 0) / got.length)]; };
  const [m, wide] = spread(new Map(), false), [high, thin] = spread(new Map([['kind/x', { yes: 40, no: 5 }]]), false); assert.ok(Math.abs(m - 0.5) < 0.03 && wide > 0.2, `${m} ${wide}`); assert.ok(Math.abs(high - 0.87) < 0.02 && thin < 0.07, `${high} ${thin}`); assert.ok(spread(new Map(), true)[0] > m, 'what they said gets them out goes first');
});

const listed = (strolls, profile = PROFILE, now = NOW, seed = 1) => { const all = beliefs(strolls, TODAY), aim = aimOf(weeksOf(strolls, TODAY).past, profile); return { list: ideas({ profile, strolls, aim, now, all, roll: dice(seed) }), aim, all, profile, strolls }; };
test('coach: it has something for somebody nobody knows, and nothing it offers is too much', () => {
  const { list } = listed([], null); assert.ok(list.length >= 3); assert.ok(list.every(i => ['park', 'coffee', 'bakery'].includes(i.kind) && i.minutes <= START.minutes));
  for (let seed = 0; seed < 200; seed++) { const { list, aim } = listed([went(9), went(8, { kind: 'trail', minutes: 25 }), passed(3, 'mood', { kind: 'soup' })], PROFILE, NOW, seed); assert.ok(list.length >= 2 && list.length <= MOST.ideas); for (const i of list) assert.ok(i.minutes <= aim.minutes && i.minutes >= LEAST.minutes && note.kinds.includes(i.kind) && note.parts.indexOf(i.part) >= 1, JSON.stringify(i)); assert.ok(list.some(i => i.minutes < aim.minutes), 'a short one too'); }
});
test('coach: over time it is what gets them out that comes first', () => {
  const strolls = [...Array(12)].flatMap((_, i) => [went(60 - i * 4, { kind: 'climbing' }), passed(59 - i * 4, 'mood', { kind: 'soup' })]); let climbing = 0, soup = 0;
  for (let seed = 0; seed < 300; seed++) { const [best] = listed(strolls, { ...PROFILE, joys: ['soup'] }, NOW, seed).list; climbing += best.kind === 'climbing'; soup += best.kind === 'soup'; } assert.ok(climbing > 200 && soup < 15, `${climbing} ${soup}`);
});
test('coach: a reason has to be true', () => {
  const it = listed([went(9), went(8)]); assert.equal(holds(it, { kind: 'bakery', part: 'afternoon', minutes: 11, days: 8 }).further, true); assert.deepEqual(holds(listed([], null), { kind: 'park', part: 'midday', minutes: 10, days: Infinity }), { kind: false, part: false, further: false, easy: false, change: false });
});

test('coach: the model hears the last times in order, what was suggested before, and nothing that says who it is', () => {
  const strolls = [went(9, { worth: true }), passed(4, 'far', { kind: 'trail', minutes: 30 }), went(1, { kind: 'coffee', company: 'together', instead: 'ordering in', ordered: true })], it = listed(strolls), { now: w } = weeksOf(strolls, TODAY);
  const text = told({ ...it, nudges: [{ day: TODAY - 1, kind: 'coffee', minutes: 10, went: true }, { day: TODAY, kind: 'soup', minutes: 10, went: false }], week: w, now: NOW });
  const at = ['9 days ago: went for bakery, 10 minutes on foot, in the afternoon, new to them, worth it', '4 days ago: passed on trail, 30 minutes on foot, in the afternoon, new to them, too far', 'yesterday: went for coffee', 'yesterday: coffee, 10 minutes, and they went', "today: soup, 10 minutes, and they didn't go for it", '\n1. '].map(l => text.indexOf(l)); assert.ok(at.every((n, i) => n > (at[i - 1] ?? -1)), text);
  for (const s of strolls) assert.ok(!text.includes(s.id) && !text.includes(s.day)); assert.ok(!/\d{4}-\d\d/.test(text)); assert.ok(told({ ...listed([], null), week: w, now: NOW }).includes('This is their first.'));
  const many = listed(Array.from({ length: 300 }, (_, i) => went(300 - i))); assert.equal(told({ ...many, week: w, now: NOW }).match(/went for/g).length, MOST.lately, 'however long they have been here');
});
test('coach: it never speaks of a body, of guilt or of what somebody missed', () => assert.ok(!/calori|weight|\bfat\b|burn|guilt|shame|should have|missed|streak|lazy/i.test(SAYS)));
test('coach: of what the model says only a number on the list and a word that is true count', () => {
  const list = [{}, {}]; assert.deepEqual(heard('{"pick":2,"because":"kind"}', list), { pick: 1, because: 'kind' }); assert.deepEqual(heard('Sure! {"pick":1,"because":"you are lazy"}', list), { pick: 0, because: null }); for (const no of ['', null, '{"pick":3}', '{"pick":0}', '{"pick":"1"}', 'go for a run', '{"minutes":90}']) assert.equal(heard(no, list), null, no);
});
test('coach: whatever the model says, how much is up to us', async () => {
  const strolls = [went(9), went(8)], think = say => createCoach(say, { roll: dice(3) })({ profile: PROFILE, strolls, now: NOW }), plain = await think(null); assert.equal(plain.by, 'rules'); assert.ok(plain.next.minutes <= plain.aim.minutes);
  const said = await think(async () => '{"pick":2,"because":"further","minutes":90,"aim":{"days":7}}'); assert.equal(said.by, 'model'); assert.deepEqual(said.aim, plain.aim); assert.notDeepEqual(said.next, plain.next); assert.ok(BECAUSE.includes(said.because));
  for (const silent of [async () => null, async () => { throw new Error('gone'); }, async () => 'no']) assert.deepEqual(await think(silent), plain, 'without a word from it the first one is the answer');
  const lied = await createCoach(async () => '{"pick":1,"because":"change"}', { roll: dice(3) })({ strolls: [], now: NOW }); assert.equal(lied.by, 'model'); assert.notEqual(lied.because, 'change', 'nobody who has never been out is told that it has been a while');
  let asked = 0; await createCoach(async () => { asked++; return null; })({ strolls, now: NOW }, false); assert.equal(asked, 0);
});
