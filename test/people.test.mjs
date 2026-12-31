// Signing in on this computer, with its memory and with a file under it. What it has to get right is in people.mjs.
import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { mkdtempSync, readFileSync, readdirSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test, { describe } from 'node:test';
import { createLink, createPurse } from '../agent/sealed.mjs';
import { newKey } from '../answers/server.mjs';
import { start } from '../dev.mjs';
import { createLetters, letter } from '../edge/letter.mjs';
import { page } from '../gate/report.mjs';
import { LIMITS } from '../server/book.mjs';
import { GOOD, LANGS, mailOf } from '../server/codes.mjs';
import { createDisk } from '../server/disk.mjs';
import { DAY, HOUR } from './book.mjs';
import { kept, look, news, off, tap } from './kept.mjs';
import { CASES, NUMBERS, SAM, SECRET, createStandIn, me, signedDesk } from './people.mjs';
import { createPen } from './pen.mjs';
import { createPhone } from './phone.mjs';
import { SAMPLES } from './samples.mjs';
import { ANOTHER, KEY, NOON, PEN, go, world } from './world.mjs';

const DISKS = { memory: () => () => createDisk(), 'a file': t => { const dir = mkdtempSync(join(tmpdir(), 'detour-')); let n = 0; const open = []; t.after(() => { open.forEach(d => d.close()); rmSync(dir, { recursive: true, force: true }); }); return () => { const d = createDisk(join(dir, `${n++}.db`)); open.push(d); return d; }; } };

for (const [where, disk] of Object.entries(DISKS)) describe(`people: with ${where} under it`, () => { for (const [name, work] of Object.entries(CASES)) test(name, async t => { const make = disk(t); await work(make(), make); }); });

/** Numbers that look like chance and are the same again for the same seed. */
const dice = seed => n => { seed = seed + 0x6D2B79F5 | 0; let x = Math.imul(seed ^ seed >>> 15, 1 | seed); x = x + Math.imul(x ^ x >>> 7, 61 | x) ^ x; return ((x ^ x >>> 14) >>> 0) % n; };
/** Two thousand made-up lives of four phones and two people who come in every way there is, held against a count of our own that knows nothing of the book's. `SEED=… node --test test/people.test.mjs` tells the same ones again. */
test('people: no order of signing in, out, deleting, switching and ordering gets anybody past a limit', async t => {
  const seed = Number(process.env.SEED ?? crypto.getRandomValues(new Uint32Array(1))[0]), roll = dice(seed), pick = all => all[roll(all.length)], pens = Array.from({ length: 4 }, (_, n) => createPen(`phone ${n}`)), d = await signedDesk(createDisk(), { ways: ['google', 'facebook', 'email'] }), ends = {}, came = {}; t.diagnostic(`SEED=${seed}`);
  for (let story = 0; story < 2000; story++) {
    for (const table of ['people', 'came', 'entries', 'yeses', 'codes', 'mailed']) d.rows(`DELETE FROM ${table}`); const whose = new Map(), spent = [], told = [];
    const many = roll(2); for (let left = (many ? 14 : 4) + roll(9); left; left--) {
      const n = roll(many ? 2 : pens.length), pen = pens[n], what = pick(['in', 'in', 'out', 'gone', ...many ? [] : ['wait'], 'buy', 'buy', 'buy', 'buy', 'buy']), where = () => `SEED=${seed}, story ${story}: ${told.join(', ')}`; d.t += 1000 + roll(HOUR);
      if (what === 'wait') { d.t += roll(5 * DAY); told.push('a while later'); }
      // Whoever comes in another way is somebody else, whatever they're called there. An address that was written to three times in an hour has to wait, and then nothing has changed.
      if (what === 'in') { const who = pick(['Sam', 'Maya']), way = pick(['apple', 'apple', 'google', 'facebook', 'email']), { is } = await d.through(way, pen, way === 'email' ? { Sam: SAM, Maya: 'Maya' }[who] : who); told.push(`${n} in as ${who} with ${way}: ${is}`); came[`${way} ${is}`] = (came[`${way} ${is}`] ?? 0) + 1; assert.ok(is === 'in' || way === 'email' && is === 'wait', where()); if (is === 'in') whose.set(pen, `${way} ${who}`); }
      if (what === 'out') { told.push(`${n} out`); assert.equal((await d.me(pen, 'out')).is, 'out', where()); whose.delete(pen); }
      if (what === 'gone') { const who = whose.get(pen); told.push(`${n} deletes ${who}`); assert.equal((await d.me(pen, 'gone')).is, 'out', where()); for (const p of pens) if (who && whose.get(p) === who) whose.delete(p); }
      if (what !== 'buy') continue;
      const cents = pick(many ? [1500, 2500] : [100, 950, 1500, 2500, 2500]), week = pick(many ? [6000, 20_000] : [1500, 2500, 4000]), since = d.t - 7 * DAY, sum = of => spent.filter(o => o.at > since && of(o.pen)).reduce((all, o) => all + o.cents, cents), own = sum(p => p === pen), all = sum(p => p === pen || (whose.has(pen) && whose.get(p) === whose.get(pen)));
      const says = pick([undefined, own, all, all, all]), r = await d.buy(pen, cents, { week, told: says }); told.push(`${n} buys for ${cents} of ${week}, told ${says}: ${r}`); if (r === true) spent.push({ pen, cents, at: d.t }); ends[r] = (ends[r] ?? 0) + 1;
      if (r === true) assert.ok(own <= LIMITS['r3-week-cap'] && all <= LIMITS['r3-week-cap'], where()); assert.equal(r, all > LIMITS['r3-week-cap'] ? 'r3-week-cap' : all > week ? 'r3-own-week' : all > LIMITS['r3-told-past-fifty'] && !(says >= all) ? 'r3-told-past-fifty' : true, where());
    }
  }
  t.diagnostic(JSON.stringify([ends, came])); assert.ok(['apple in', 'google in', 'facebook in', 'email in'].every(way => came[way] > 300) && came['email in'] > 10 * (came['email wait'] ?? 0)); assert.ok(['true', 'r3-own-week', 'r3-told-past-fifty'].every(end => ends[end] > 300), 'and plenty of each came up');
});

test('people: the message with a code says what it is and nothing more, in both languages', () => {
  for (const [lang, subject, text] of [['en', 'Your code for Sweet Walk', "Your code is 012345.\n\nIt's good for ten minutes, on the phone or iPad that asked for it.\n\nIf you didn't ask for it, ignore this message.\n"], ['es', 'Tu código de Sweet Walk', 'Tu código es 012345.\n\nSirve durante diez minutos, en el iPhone o iPad que lo pidió.\n\nSi no lo pediste, ignora este mensaje.\n']]) {
    const said = letter({ to: POST, code: '012345', lang, own: 'walk.example' }); assert.deepEqual(said, { from: { email: 'signin@walk.example', name: 'Sweet Walk' }, to: POST, subject, text }, 'as plain text, with no file, no picture, no second address and no line of its own in its head'); assert.doesNotMatch(subject, /\d/, 'Cloudflare keeps the subject in a list for 31 days'); assert.doesNotMatch(text, /https?:|www\.|<|@|walk\.example/, 'nothing to tap, and nothing that tells us whether somebody read it');
  }
  assert.deepEqual(LANGS, ['en', 'es']); assert.equal(GOOD, 10 * 60_000, 'which is what both of them say'); for (const env of [{}, { EMAIL: { send() {} } }, { OWN: 'walk.example' }]) assert.equal(createLetters(env), null);
  // Nobody can work out the next code from the ones before. Only one place makes any, and only one sends.
  const code = f => readFileSync(new URL(`../${f}`, import.meta.url), 'utf8'), makes = code('server/codes.mjs'); assert.ok(/import \{[^}]*\brandomInt\b[^}]*\} from 'node:crypto';/.test(makes)); assert.ok(makes.includes('const code = String(randomInt(') && !makes.includes('Math.random'), 'they come from the system'); for (const dir of ['server', 'edge', 'agent', 'gate']) for (const f of readdirSync(new URL(`../${dir}/`, import.meta.url)).filter(f => f.endsWith('.mjs') && f !== 'letter.mjs')) assert.doesNotMatch(code(`${dir}/${f}`), /\bEMAIL\.send\b|\bbinding\.send\b/, f);
});
test('people: what somebody types for an address is written the one way both sides know', () => { const { account: { mails } } = JSON.parse(readFileSync(new URL('../shared/runner.json', import.meta.url))); for (const [typed, written] of mails.good) { assert.equal(mailOf(typed), written); assert.equal(mailOf(written), written); } assert.ok(mails.bad.length > 35); for (const typed of mails.bad) assert.equal(mailOf(typed), null, JSON.stringify(typed)); for (const odd of [null, undefined, 7, [], ['sam@mail.example'], {}]) assert.equal(mailOf(odd), null); });

/** Two phones in a world with the real runner, where Swytchcode's own tester judges every order before the book hears of it. `buy` is a whole trip of one of them, and says how it ended: `placed`, or the rule. `asked` has what Swytchcode heard, and `sent` whether it let that through. */
const twoPhones = async (body, options = {}) => { let t = NOON; const now = () => t, apple = await createStandIn(now); return world(async w => {
  const trip = n => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`, says = async (pen, what) => { t += 1000; return w.desk.me(me(pen, what, t, what === 'in' ? await apple.token(SAM, pen) : undefined)); }, last = (tool = 'detour.order.place') => w.asked.filter(a => a.tool === tool).at(-1); let n = 0;
  const begin = async (pen, items, week) => { const it = { trip: trip(++n), want: items[0], ...(week && { week }) }; await w.ask(go({ ...it, items: [] }), pen.purse); await w.back(it.trip); await w.ask(go({ ...it, items, purse: pen.purse }), pen.purse); await w.back(it.trip); return it.trip; }, leave = async (pen, trip) => { await w.ask({ ...off, trip }, pen.purse); const { order, errands } = await w.back(trip); return order.state === 'placed' ? 'placed' : errands.at(-1).rule; };
  return body({ ...w, now, trip: () => trip(++n), says, last, begin, leave, buy: async (pen, items, week) => leave(pen, await begin(pen, items, week)), sit: async pen => { const id = trip(++n), say = go({ trip: id, items: [] }); await w.ask(say, pen.purse); const { booking } = await w.back(id); await w.ask({ ...pen.book(say, { starts: booking.times[0] }, now()), purse: pen.purse }, pen.purse); const { booking: after, errands } = await w.back(id); return after.state === 'booked' ? 'booked' : errands.at(-1).rule; } });
}, { now, accounts: { secret: SECRET, send: apple.send }, ...options }); };

test('people: Swytchcode counts all phones of one person together, too', async () => {
  await twoPhones(async w => {
    assert.equal(await w.buy(PEN, ['a candle']), 'placed'); assert.equal(w.last().args.purse, createPurse(KEY)(PEN.purse), 'a phone that nobody signed in on counts for itself, as ever'); for (const [pen, devices] of [[PEN, 1], [ANOTHER, 2]]) assert.deepEqual(await w.says(pen, 'in'), { is: 'in', devices, cents: 1800 });
    const heard = []; for (const pen of [PEN, ANOTHER]) { assert.equal(await w.buy(pen, ['dumplings']), 'placed'); heard.push(w.last().args.purse); } assert.equal(heard[0], heard[1], 'the same purse from both'); assert.ok(!heard.includes(createPurse(KEY)(PEN.purse)) && !heard.includes(createPurse(KEY)(ANOTHER.purse)));
  });
  // Here it has heard of everything they spent, and it's Swytchcode that says no: nothing of it got as far as the shop or the book.
  await twoPhones(async w => {
    await w.says(PEN, 'in'); await w.says(ANOTHER, 'in'); assert.equal(await w.buy(PEN, ['a candle']), 'placed'); assert.equal(await w.buy(ANOTHER, ['a candle']), 'placed', '$18 and $18'); for (const pen of [PEN, ANOTHER]) { assert.equal(await w.buy(pen, ['dumplings']), 'r3-own-week', 'and $9.50 more would be too much'); assert.equal(w.last().sent, false); } assert.equal(await w.buy(ANOTHER, ['jasmine tea']), 'placed', 'but $3.50 is not'); assert.equal(w.orders().length, 3);
  });
  await twoPhones(async w => { await w.says(PEN, 'in'); await w.says(ANOTHER, 'in'); assert.equal(await w.buy(PEN, ['dumplings'], 1500), 'placed'); assert.equal(await w.buy(ANOTHER, ['dumplings'], 1500), 'r3-own-week', 'their own lower limit, whichever phone it was spent on'); assert.equal(w.last().sent, false); });
  await twoPhones(async w => { await w.says(PEN, 'in'); await w.says(ANOTHER, 'in'); for (const pen of [PEN, ANOTHER, PEN]) assert.equal(await w.sit(pen), 'booked'); assert.equal(await w.sit(ANOTHER), 'r3-few-bookings'); assert.equal(w.last('detour.booking.hold').sent, false); });
  // Without that, the same two phones are strangers to each other.
  await twoPhones(async w => { for (const pen of [PEN, ANOTHER]) { assert.equal(await w.buy(pen, ['a candle']), 'placed'); assert.equal(await w.buy(pen, ['a candle']), 'placed'); } assert.equal(await w.buy(PEN, ['dumplings']), 'r3-own-week'); });
});
test("people: past $50 a phone that doesn't know what the other one ordered hears what it really comes to, and asks once more with that", () => twoPhones(async w => {
  await w.says(PEN, 'in'); await w.says(ANOTHER, 'in'); const week = 20_000, order = async (pen, told) => { const trip = w.trip(), ask = { ...go({ trip, want: 'a candle', items: ['a candle'] }), week }; await w.ask({ ...ask, items: [] }, pen.purse); await w.back(trip); const say = sum => w.ask(pen.order(ask, 1800, w.now(), { ...(sum && { told: sum }), yes: w.trip() }), pen.purse); return { say, now: await say(told), off: () => w.leave(pen, trip), state: async () => (await w.back(trip)).order }; };
  for (const pen of [PEN, PEN]) { const one = await order(pen); assert.equal(one.now.order.state, 'waiting'); assert.equal(await one.off(), 'placed'); }
  // The other phone thinks this is its first.
  const third = await order(ANOTHER); assert.deepEqual(third.now.order, { state: 'changed', items: ['a candle'], cents: 1800, week: 5400 }, 'at once, and not only when they leave'); assert.deepEqual((({ rule, ok, why }) => [rule, ok, why])(third.now.errands.at(-1)), ['r3-told-past-fifty', false, "Past $50 in a week only if you've been told"]);
  assert.equal(await third.off(), 'r3-told-past-fifty', 'nothing goes in without an answer'); assert.equal(w.orders().length, 2);
  assert.equal((await third.say(5400)).order.state, 'placed', 'they said yes to that, on their way'); assert.equal(w.last().args.told, 5400); assert.equal(w.orders().length, 3);
  // A phone that claims too little, or that somebody has changed, is caught by the order book's own sum.
  const fourth = await order(PEN, 5001); assert.deepEqual([fourth.now.order.state, fourth.now.order.week], ['changed', 7200], 'Swytchcode has seen a sum, and it is the wrong one'); assert.equal(w.orders().length, 3);
  assert.equal((await fourth.say(7200)).order.state, 'waiting'); assert.equal(await fourth.off(), 'placed'); assert.equal(w.orders().length, 4);
}));
test('people: signing in between the yes and setting off counts, and so does signing out', () => twoPhones(async w => {
  const trip = await w.begin(PEN, ['a candle']); await w.says(PEN, 'in'); assert.equal(await w.leave(PEN, trip), 'placed'); const theirs = w.last().args.purse; assert.notEqual(theirs, createPurse(KEY)(PEN.purse));
  const next = await w.begin(PEN, ['jasmine tea']); await w.says(PEN, 'out'); assert.equal(await w.leave(PEN, next), 'placed'); assert.equal(w.last().args.purse, createPurse(KEY)(PEN.purse));
  // And after the runner was started again, when only the book knows the trip.
  await w.says(PEN, 'in'); const late = await w.begin(PEN, ['jasmine tea']); w.restart(); await w.ask(go({ trip: late, want: 'jasmine tea', items: ['jasmine tea'] }), PEN.purse); await w.back(late); await w.leave(PEN, late); assert.equal(w.last().args.purse, theirs);
}));

/** Who stands in for Google in the test that needs it. */
const others = {}, POST = 'sam@mail.example';
/** The whole way at Cloudflare: a sealed ask, the object with the desk in it, and Apple behind the `fetch` that object really uses. The clock only moves when somebody says something, so nobody says the same words twice. */
const there = async (t, body, options) => {
  t.mock.timers.enable({ apis: ['Date'], now: NOON }); const apple = await createStandIn(() => Date.now()), tokens = [], token = async (...a) => { const made = await apple.token(...a); tokens.push(made); return made; };
  return kept(c => body({ ...c, apple, tokens, token, later: ms => t.mock.timers.tick(ms), says: async (pen, what, made, more) => { t.mock.timers.tick(1000); return c.ask(me(pen, what, Date.now(), what === 'in' && made !== null ? made ?? await token(SAM, pen) : undefined, undefined, more)); } }), { beside: { 'appleid.apple.com': apple.send, 'www.googleapis.com': (...a) => others.google.send(...a) }, ...options });
};
test('people: at Cloudflare nobody wakes for it, and all the container learns is whom an order counts for', t => there(t, async c => {
  assert.deepEqual(await c.says(PEN, 'how'), { is: 'out' }); assert.deepEqual(await c.says(PEN, 'in'), { is: 'in', devices: 1, cents: 0 }); c.deploy(); assert.deepEqual(await c.says(ANOTHER, 'in'), { is: 'in', devices: 2, cents: 0 }); assert.equal(c.apple.asked.length, 1, "and Apple's keys are kept through that"); assert.deepEqual([c.starts(), c.log.filter(l => !l.intercepts)], [0, []], 'nobody even looked for it');
  const its = c.rows('runner', 'SELECT person FROM people')[0].person; await c.ask(look()); await c.back(); await c.ask(tap()); await c.back(); await c.ask(off); assert.equal((await c.ask(news)).order.state, 'placed'); assert.deepEqual(await c.says(ANOTHER, 'how'), { is: 'in', devices: 2, cents: 950 }, 'and there it is, on the other phone');
  // Also while it's awake. Whatever comes of it, not a word gets there.
  const log = c.log.length, heard = c.heard.length; assert.deepEqual(await c.says(PEN, 'in', await c.token(SAM, PEN, { claims: { aud: 'app.somebody.else' } })), { is: 'refused' }); assert.equal(await c.ask({ ...me(PEN, 'gone', Date.now()), key: ANOTHER.key }), null); await c.says(ANOTHER, 'out'); await c.says(PEN, 'gone'); assert.deepEqual([c.log.length, c.heard.length], [log, heard]);
  const link = createLink(c.env.RUNNER_KEY, { remembered: true }), knocks = c.log.filter(l => l.knocked && l.body).map(l => link.open(Buffer.from(l.body))?.say).filter(Boolean), got = JSON.stringify([c.heard, knocks, c.log.map(l => l.started?.env)]); assert.ok(knocks.length >= 4 && knocks.every(say => say.do !== 'me') && c.heard.some(h => h.includes('"as":')));
  for (const s of [SAM, its, c.env.OWNER_KEY, 'apple', 'account', 'devices', ...c.tokens.flatMap(s => s.split('.')).filter(s => s.length > 40)]) assert.ok(!got.includes(s), s);
}));
test('people: every way there is comes to the container as little as Apple does, and only what somebody set up is there', t => { const sent = []; return there(t, async c => {
  const google = await createStandIn(() => Date.now(), 'google'), ways = { v: 1, do: 'ways' }; others.google = google; assert.deepEqual(await c.ask(ways), { ways: { apple: true } }, 'nobody set anything up'); assert.deepEqual(await c.says(PEN, 'mail', undefined, { to: POST, lang: 'en' }), { is: 'closed' });
  Object.assign(c.env, { GOOGLE_CLIENT: `${NUMBERS.google}\n`, FACEBOOK_APP: 'not a number', EMAIL: { send: async said => { sent.push(said); } } }); c.deploy(); assert.deepEqual(await c.ask(ways), { ways: { apple: true, google: NUMBERS.google } }, "and without a domain of ours there's nobody it could come from"); c.env.OWN = 'walk.example'; c.deploy(); assert.deepEqual(await c.ask(ways), { ways: { apple: true, google: NUMBERS.google, email: true } }); for (const more of [{ v: 2 }, { trip: '6F1C1C62-6C55-4E0B-9B52-0F6D0E1B7A11' }]) assert.equal(await c.ask({ ...ways, ...more }), null);
  assert.deepEqual(await c.says(PEN, 'in', await google.token('110169484474386276334', PEN), { through: 'google' }), { is: 'in', devices: 1, cents: 0 }); assert.equal(google.asked.length, 1);
  assert.deepEqual(await c.says(ANOTHER, 'mail', undefined, { to: POST, lang: 'es' }), { is: 'sent' }); const [{ from, to, subject, text, ...more }] = sent, [, code] = /(\d{6})/.exec(text); assert.deepEqual([from, to, more], [{ email: 'signin@walk.example', name: 'Sweet Walk' }, POST, {}]); assert.ok(!subject.includes(code)); c.deploy(); assert.deepEqual(await c.says(ANOTHER, 'in', null, { through: 'email', to: POST, code }), { is: 'in', devices: 1, cents: 0 }); assert.equal(c.starts(), 0, 'and all the while the container slept');
  // It wakes for a walk, and hears nothing of any of that. Neither does the log.
  await c.ask(look()); await c.back(); c.env.EMAIL.send = async () => { throw Object.assign(new Error(POST), { code: 'E_SENDER_DOMAIN_NOT_AVAILABLE' }); }; assert.deepEqual(await c.says(PEN, 'mail', undefined, { to: POST, lang: 'en' }), { is: 'unsure' }); const log = await c.tell({ v: 1, do: 'log', since: 0 }); assert.match(page(log), /E_SENDER_DOMAIN_NOT_AVAILABLE/); assert.match(page(log), /Look whether the domain is set up for sending/);
  const got = JSON.stringify([c.heard, c.log.map(l => l.started?.env), log]); for (const s of [POST, 'mail.example', code, NUMBERS.google, 'EMAIL', 'signin@', '110169484474386276334']) assert.ok(!got.includes(s), s);
}); });
test('people: at Cloudflare it ends at Apple too, with a key that no container ever hears of', t => there(t, async c => {
  const { key, id, team } = c.apple.sign; Object.assign(c.env, { SIGN_KEY: key, SIGN_KEY_ID: id, APPLE_TEAM: team }); assert.equal((await c.says(PEN, 'in')).ends, true); t.mock.timers.tick(1000);
  assert.deepEqual(await c.ask(me(PEN, 'gone', Date.now(), undefined, c.apple.code())), { is: 'out', ended: true }); assert.deepEqual([c.apple.over, c.starts()], [[SAM], 0]); await c.ask(look()); await c.back(); assert.ok(!JSON.stringify(c.log.map(l => l.started?.env)).includes('SIGN'));
}));
test("people: of somebody who signed in, the server keeps two scrambled numbers and two days, and nothing else", t => there(t, async c => {
  await c.says(PEN, 'in'); const [row, ...more] = c.rows('runner', 'SELECT * FROM people'); assert.equal(more.length, 0); assert.deepEqual(Object.keys(row).sort(), ['person', 'purse', 'seen', 'since'], 'whoever keeps more says so in the policy and in docs/accounts.md first'); assert.ok(!JSON.stringify(row).includes(SAM));
}));
test('people: what nobody should ask gets the answer that nonsense gets, and the owner reads why', t => there(t, async c => {
  const { account } = JSON.parse(readFileSync(new URL('../shared/runner.json', import.meta.url))), said = async bytes => { const r = await c.knock(bytes); return [r.status, await r.text(), JSON.stringify([...r.headers])]; }, none = await said(randomBytes(3072)); assert.equal(none[0], 404); await c.says(ANOTHER, 'in');
  for (const answer of account.ways.answers) assert.ok(Object.keys(answer.ways).every(way => ['apple', 'google', 'facebook', 'email'].includes(way))); assert.deepEqual(await c.ask(account.ways.asks[0]), account.ways.answers[0]);
  for (const ask of [...account.refused.map(r => r.ask), ...account.ways.refused.map(r => r.ask), ...account.asks, me(PEN, 'in', Date.now()), { ...me(PEN, 'how', Date.now()), token: 'a.b.c' }, { ...me(PEN, 'gone', Date.now()), key: ANOTHER.key }, me(PEN, 'how', Date.now() - 121_000), me(PEN, 'everything', Date.now())]) assert.deepEqual(await said(c.phone.sealed(ask).bytes), none, JSON.stringify(ask).slice(0, 120));
  assert.equal(await c.tell(me(PEN, 'how', Date.now())), null, "the owner's key opens the log and nobody's account"); assert.equal(c.starts(), 0); assert.equal((await c.says(ANOTHER, 'how')).is, 'in');
  await c.says(PEN, 'in', await c.token(SAM, ANOTHER)); const log = await c.tell({ v: 1, do: 'log', since: 0 }), text = page(log); assert.match(text, /The log is whole/); for (const line of ['SERIOUS: Something about an account', 'account-not-signed, only a phone itself can say something about its account', "it isn't from right now", "it isn't anything a phone says", 'WORTH A LOOK: Signing in', "account-not-apple, Apple didn't say that this is somebody with our app", "it's for another phone's key"]) assert.ok(text.includes(line), `${line}\n${text}`); for (const token of c.tokens) for (const part of token.split('.').filter(s => s.length > 40)) assert.ok(!JSON.stringify(log).includes(part));
}));
test('people: without a key that only the owner has, nobody signs in, and everything else goes on', t => there(t, async c => {
  c.env.OWNER_KEY = undefined; for (const what of ['how', 'in']) assert.deepEqual(await c.says(PEN, what), { is: 'closed' }, what); assert.equal(c.apple.asked.length, 0); await c.ask(look()); await c.back(); await c.ask(tap()); await c.back(); assert.equal((await c.ask(off)).order.state, 'placed');
}));
test('people: the helper on your own computer can do it too, and where nobody may ask Apple it says so', async () => {
  const apple = await createStandIn(), runnerKey = newKey(); for (const accounts of [{ secret: SECRET, send: apple.send }, undefined]) {
    const s = await start({ offline: true, weather: async () => SAMPLES.clear, key: newKey(), runnerKey, accounts, ports: [0, 0, 0] }), phone = createPhone({ url: `http://127.0.0.1:${s.door.address().port}`, key: runnerKey }); try { assert.deepEqual(await phone.ask(me(PEN, 'in', Date.now(), await apple.token(SAM, PEN))), accounts ? { is: 'in', devices: 1, cents: 0 } : { is: 'closed' }); assert.equal(await phone.ask({ ...me(PEN, 'gone', Date.now()), key: ANOTHER.key }), null); } finally { s.close(); }
  }
});
