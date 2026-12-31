// The coach where it really works: behind the door at Cloudflare and on your own computer, with what the phone and the helper agreed on in shared/coach.json.
import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import test from 'node:test';
import { BECAUSE, GOALS, MOST, WHYS, createCoach, isStroll } from '../agent/coach.mjs';
import { createLink, createPurse } from '../agent/sealed.mjs';
import { canTake, isAsk } from '../agent/shapes.mjs';
import { newKey } from '../answers/server.mjs';
import { start } from '../dev.mjs';
import { read } from '../server/coach.mjs';
import { createDisk } from '../server/disk.mjs';
import agreed from '../shared/coach.json' with { type: 'json' };
import note from '../shared/note.json' with { type: 'json' };
import { NOON } from './book.mjs';
import { PAD, PHONE, PROFILE, dayOf, fullest, gone, hear, passed, went } from './coach.mjs';
import { kept, look, tap } from './kept.mjs';
import { signedDesk } from './people.mjs';
import { createPhone } from './phone.mjs';
import { SAMPLES } from './samples.mjs';
import { PEN } from './world.mjs';

const shape = v => Array.isArray(v) ? 'list' : v && typeof v === 'object' ? Object.fromEntries(Object.keys(v).sort().map(k => [k, shape(v[k])])) : typeof v;
test('coached: both ends mean the same words and the same limits', () => {
  assert.deepEqual([agreed.because, agreed.why, agreed.goals], [BECAUSE, WHYS, GOALS]); for (const [k, n] of Object.entries(agreed.most)) assert.equal(MOST[k], n, k);
  for (const ask of agreed.asks) { assert.ok(isAsk(ask)); assert.ok(read(ask.say), ask.say); assert.equal(PEN.key, ask.key); assert.deepEqual(canTake({ v: 1, do: 'can', ask }), { can: true }); }
  for (const { why, ask } of agreed.refused) assert.equal(read(ask.say), null, why);
  const all = JSON.parse(agreed.asks[0].say).strolls; assert.ok(all.every(isStroll)); assert.deepEqual([...new Set(all.flatMap(Object.keys))].sort(), ['company', 'day', 'did', 'id', 'instead', 'kind', 'known', 'minutes', 'ordered', 'part', 'sky', 'way', 'why', 'worth']);
});
test('coached: everything it can answer is in there', async () => {
  const set = agreed.answers.filter(a => a.is === 'set'); assert.deepEqual([...new Set(set.map(a => a.aim.turn))].sort(), [...agreed.turns].sort()); const { because, ...plan } = await createCoach(async () => '{"pick":1,"because":"kind"}', { roll: () => 0.5 })({ profile: PROFILE, strolls: [went(8)], now: { day: dayOf(0), part: 'midday' } }); assert.equal(because, 'kind'); assert.deepEqual(shape(plan), shape(set[0]));
});

/** The whole way at Cloudflare. The clock stands still until somebody moves it. */
const there = (t, body, options) => { t.mock.timers.enable({ apis: ['Date'], now: NOON }); return kept(c => body({ ...c, says: (pen, more) => { t.mock.timers.tick(1000); return c.ask(hear(pen, { at: Date.now(), ...more })); } }), options); };
test('coached: at Cloudflare it remembers somebody through a deploy, wakes nobody, and forgets on a word', t => there(t, async c => {
  const first = await c.says(PHONE, { profile: PROFILE, strolls: [went(8), went(9)] }); assert.deepEqual([first.is, first.by, first.aim], ['set', 'rules', { days: 2, minutes: 11, turn: 'up' }]); c.deploy(); const again = await c.says(PHONE, { strolls: [went(0)] }); assert.deepEqual([again.aim, again.week], [first.aim, { days: 1, minutes: 20 }]);
  assert.deepEqual((await c.says(PAD)).aim.turn, 'start', "and another phone hears nothing of it"); assert.equal(c.starts(), 0); assert.equal(c.rows('runner', 'SELECT * FROM strolls').length, 3);
  t.mock.timers.tick(1000); assert.deepEqual(await c.ask(gone(PHONE, Date.now())), { is: 'gone' }); const [left, ...more] = c.rows('runner', 'SELECT purse FROM coached'); assert.deepEqual([left.purse, more], [createPurse(c.env.RUNNER_KEY)(PAD.purse), []], 'the number itself is written nowhere'); assert.equal(c.rows('runner', 'SELECT * FROM strolls').length, 0); assert.equal((await c.says(PHONE)).aim.turn, 'start');
}));
test('coached: the fullest message there can be gets through both doors', t => there(t, async c => assert.equal((await c.ask(fullest(PHONE, note))).is, 'set')));
test('coached: nonsense gets the answer that all nonsense gets', t => there(t, async c => {
  const said = async bytes => { const r = await c.knock(bytes); return [r.status, await r.text(), JSON.stringify([...r.headers])]; }, none = await said(randomBytes(2048)); assert.equal(none[0], 404);
  for (const ask of [...agreed.asks, ...agreed.refused.map(r => r.ask), { ...hear(PHONE, { at: Date.now() }), key: PAD.key }, { ...hear(PHONE, { at: Date.now() }), purse: PAD.purse }]) assert.deepEqual(await said(c.phone.sealed(ask).bytes), none, JSON.stringify(ask).slice(0, 120)); assert.equal(c.rows('runner', 'SELECT * FROM coached').length, 0);
}));
test('coached: the container never hears a word of it', t => there(t, async c => {
  await c.says(PHONE, { profile: PROFILE, strolls: [passed(1, 'mood', { kind: 'climbing' })] }); await c.ask(look()); await c.back(); await c.says(PHONE); await c.ask(tap()); await c.back();
  const link = createLink(c.env.RUNNER_KEY, { remembered: true }), knocks = c.log.filter(l => l.knocked && l.body).map(l => link.open(Buffer.from(l.body))?.say).filter(Boolean); assert.ok(knocks.length > 0 && knocks.every(say => say.do !== 'coach')); assert.ok(!JSON.stringify([c.heard, knocks]).includes('climbing'));
}));
test('coached: on your own computer it works the same', async () => {
  const asked = [], runnerKey = newKey(), help = Object.assign(async parts => { asked.push(parts); return '{"pick":1,"because":"kind"}'; }, {}), s = await start({ offline: true, weather: async () => SAMPLES.clear, key: newKey(), runnerKey, help, ports: [0, 0, 0] }), phone = createPhone({ url: `http://127.0.0.1:${s.door.address().port}`, key: runnerKey });
  try { const day = new Date().toISOString().slice(0, 10), said = await phone.ask(hear(PHONE, { at: Date.now(), now: { day }, profile: PROFILE })); assert.equal(said.by, 'model'); assert.equal(asked.length, 1); assert.ok(!JSON.stringify(asked).includes(PHONE.purse) && !JSON.stringify(asked).includes(PHONE.key)); assert.equal(await phone.ask({ ...hear(PHONE, { at: Date.now() }), key: PAD.key }), null); } finally { s.close(); }
});

test('coached: whoever signs in has one coach on all their phones, and deleting the account ends that too', async () => {
  const d = await signedDesk(createDisk()), says = (pen, more) => { d.t += 1000; return d.desk.coach(hear(pen, { at: d.t, now: { day: new Date(d.t).toISOString().slice(0, 10) }, ...more })); }, left = () => ['coached', 'strolls', 'nudges'].map(t => d.rows(`SELECT * FROM ${t}`).length);
  await d.join(PHONE); await says(PHONE, { profile: PROFILE, strolls: [went(0)] }); assert.equal((await says(PAD)).week.days, 0); await d.join(PAD); assert.equal((await says(PAD)).week.days, 1);
  d.t += 1000; await d.me(PAD, 'out'); assert.equal((await says(PAD)).week.days, 0, 'signed out it is on its own again'); assert.deepEqual(left(), [2, 1, 2]); await d.join(PAD); d.t += 1000; await d.me(PHONE, 'gone'); assert.deepEqual(left(), [0, 0, 0]);
});
