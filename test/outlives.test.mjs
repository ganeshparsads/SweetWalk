// What was agreed outlives the helper that agreed it. Here the container sleeps, is replaced and dies at every step there is, and the phone does what the app does.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test, { describe, it } from 'node:test';
import { leads } from '../edge/image.mjs';
import { LASTS } from '../server/yes.mjs';
import { KEPT } from '../server/book.mjs';
import { STAYS } from '../gate/journal.mjs';
import { page } from '../gate/report.mjs';
import { PHONE, TooLate, book, kept, look, news, off, steps, stop, tap } from './kept.mjs';
import { obedient } from './obedient.mjs';
import { ANOTHER, PURSE, TRIP, go } from './world.mjs';

const HOUR = 3600_000;
/** What the app does with a yes once somebody has left: it says that they have, and a helper that doesn't know the trip hears it again, with the same yes. When nobody answers, it asks again. See `ask` in ios/SweetWalkKit/Sources/SweetWalkCore/Run.swift. */
async function walk({ ask }, { order, seat, told }) {
  for (let n = 0; n < 300; n++) {
    const say = !told || told.state === 'none' ? order ?? seat : seat && !told.booking?.number && ['none', undefined].includes(told.booking?.state) && told.state === 'back' ? seat : told.order.state === 'waiting' ? off : told.state === 'out' ? news : null; if (!say) return told;
    told = await ask(say) ?? told; await new Promise(ok => setTimeout(ok, 10));
  }
  assert.fail(`it never came to an end: ${JSON.stringify(told)}`);
}
/** The clock is ours, so hours pass at once. */
const clocked = (t, body, options) => { t.mock.timers.enable({ apis: ['Date'], now: Date.parse('2026-12-23T18:00:00Z') }); return kept(c => body({ ...c, later: hours => t.mock.timers.tick(hours * HOUR) }), options); };

const NIGHTS = { 'a sleep': c => c.sleep(), 'a deploy': c => { c.deploy(); c.at.image = 'registry.example/runner@sha256:2'; }, 'a sleep and a deploy': async c => { await c.sleep(); c.deploy(); } };
describe('a yes at ten counts when they leave at five', () => {
  for (const [name, between] of Object.entries(NIGHTS)) it(`with ${name} in between`, t => clocked(t, async c => {
    await c.ask(look()); await c.back(); const order = tap(); assert.equal((await c.ask(order)).order.state, 'waiting'); c.later(7); await between(c); const before = c.asked.length;
    const told = await walk(c, { order, told: await c.ask(off) }); assert.deepEqual([told.state, told.order.state, told.order.number, told.order.ready], ['back', 'placed', 'D42', '2026-12-24T01:14:00Z']); assert.equal(c.orders().length, 1, 'once'); assert.equal(c.starts(), 2);
    assert.deepEqual(c.asked.slice(before), ['detour.yes.give', 'detour.weather.check', 'detour.walk.start', 'detour.order.place'], 'after a fresh look at the weather, and with every rule asked again');
    await c.ask(off); await c.ask(order); assert.equal(c.orders().length, 1, 'and still once'); assert.deepEqual(c.rows('runner', 'SELECT * FROM attempts'), [], 'and none of it is an attempt at anything');
  }));
  it('and in a storm it stays home, whatever the weather was at ten', t => clocked(t, async c => {
    await c.ask(look()); await c.back(); const order = tap(); await c.ask(order); c.later(7); await c.sleep(); c.sky.is = 'storm'; const told = await walk(c, { order, told: await c.ask(off) }); assert.equal(told.order.state, 'refused'); assert.ok(told.errands.some(e => e.rule?.startsWith('r1-'))); assert.deepEqual(c.orders(), []);
  }));
  it("and a day later it's too old, and it says so", t => clocked(t, async c => {
    await c.ask(look()); await c.back(); const order = tap(); await c.ask(order); c.later(13); await c.sleep(); const told = await walk(c, { order, told: await c.ask(off) }); assert.equal(told.order.state, 'refused'); assert.deepEqual(c.orders(), []);
  }));
});

describe('what was ordered and held is never forgotten', () => {
  // Real shops remember what they sold. The made-up ones are gone with the container, and take the book's word for it.
  for (const lasting of [true, false]) for (const [name, between] of Object.entries(NIGHTS)) it(`with ${name} before every question, at ${lasting ? 'shops that remember' : 'shops that forgot'}`, t => clocked(t, async c => {
    await c.ask(look()); const order = tap(), seat = book((await c.back()).booking.times[0]); await c.ask(order); const before = await c.ask(seat); assert.equal(before.booking.state, 'booked'); const { order: placed } = await c.ask(off); assert.equal(placed.state, 'placed'); assert.ok(placed.number && placed.ready);
    for (const say of [news, off, order, seat]) { c.later(3); await between(c); const calls = c.asked.length, told = await c.ask(say); assert.deepEqual([told.state, told.order, told.booking], ['back', placed, before.booking], say.do); assert.ok(!c.asked.slice(calls).some(tool => /place|hold/.test(tool)), 'and nothing is asked for again'); assert.deepEqual((await c.back()).order, placed); }
    await between(c); const calls = c.asked.length, over = await c.ask(stop); assert.deepEqual([over.order.state, over.booking.state], ['cancelled', 'cancelled']); assert.deepEqual(c.asked.slice(calls), ['detour.order.cancel', 'detour.booking.cancel'], 'one call for each'); assert.deepEqual([c.orders().length, c.bookings().length], [1, 1]);
    if (lasting) assert.ok([...c.orders(), ...c.bookings()].every(o => o.cancelled), 'at the shop, too');
    await between(c); const after = await c.ask(news); assert.deepEqual([after.order.state, after.booking.state], ['cancelled', 'cancelled'], 'and that stays known as well'); assert.deepEqual(c.rows('runner', 'SELECT state FROM entries').map(e => e.state), ['cancelled', 'cancelled']);
  }, { lasting }));
});

describe('wherever the container dies between the yes and the answer', () => {
  const RIGHT = { placed: 1, refused: 0, booked: 1 };
  /** One trip whose container dies at the `nth` step, counted from the yes on. False once there's no such step any more. */
  async function dying(nth, kind, lasting) {
    let step = 0, cut = null, counting = false, done;
    await kept(async c => {
      await c.ask(look()); const { booking } = await c.back(); if (!booking) throw new TooLate('no table was found, three times over'); const say = kind === 'order' ? { order: tap() } : { seat: book(booking.times[0]) }; counting = true;
      if (kind === 'order') await c.ask(say.order); const first = await walk(c, { ...say, told: kind === 'order' ? { state: 'back', order: { state: 'waiting' } } : null }), state = n => kind === 'order' ? n.order.state : n.booking?.state;
      counting = false; const told = state(first) === 'unsure' ? await c.ask(news) : first, sold = kind === 'order' ? c.orders() : c.bookings(), at = `${cut ?? 'nowhere'}: ${JSON.stringify(told)}`; done = state(told);
      assert.ok(sold.length <= 1, `${at}: never twice`); if (done === 'unsure') assert.ok(!lasting, `${at}: a shop that remembers can say`); else assert.equal(sold.length, RIGHT[done], `${at}: it's what the shop says`);
      if (cut === null) assert.equal(sold.length, 1); if (sold.length && lasting) { assert.equal(kind === 'order' ? told.order.number : told.booking.number, sold[0].number, at); await c.sleep(); assert.equal(state(await c.ask(stop)), 'cancelled', at); assert.equal(sold[0].cancelled, true); }
    }, { lasting, cut: what => { if (!counting || cut !== null || step++ !== nth) return false; cut = what; return true; } });
    return cut && [cut, done];
  }
  it('and a trip whose pages came too late once goes again', async () => {
    const tries = {}, slow = nth => { const n = tries[nth] = (tries[nth] ?? 0) + 1; if (nth >= 9) return null; if (nth % 4 === 1 && n === 1) throw new TooLate(); return nth % 4 === 2 && n < 3 ? null : [`step ${nth}`, 'fine']; };
    assert.deepEqual(Object.keys(await steps(async nth => slow(nth))), Array.from({ length: 9 }, (_, n) => `step ${n}`)); await assert.rejects(steps(async () => { throw new TooLate('never'); }), TooLate); await assert.rejects(steps(async () => { throw new Error('something else'); }), /something else/);
  });
  for (const kind of ['order', 'book']) for (const lasting of [true, false]) it(`${kind === 'order' ? 'an order' : 'a table'}, at ${lasting ? 'a shop that remembers' : 'a shop that went with it'}`, async () => {
    const ends = await steps(nth => dying(nth, kind, lasting)), good = kind === 'order' ? 'placed' : 'booked', action = kind === 'order' ? 'detour.order.place' : 'detour.booking.hold'; for (const what of ['detour.yes.give', ...(kind === 'order' ? ['detour.weather.check', 'detour.walk.start'] : [])]) for (const when of ['before', 'after']) assert.equal(ends[`${when} ${what}`], good, `${when} ${what} there's nothing to lose`);
    // Swytchcode has counted it by then, so it isn't sent a second time, and surely nothing was bought. Once the book has opened it, only a shop that remembers can say. After it sold something it's there, even though nobody had heard yet.
    assert.deepEqual([`before ${action}`, 'before open', 'after open', 'before settle', 'after settle', `after ${action}`].map(step => ends[step]), [good, 'refused', lasting ? 'refused' : 'unsure', lasting ? good : 'unsure', good, good]);
  });
});

/** Every column there is. Whoever adds one says here what's in it, and in docs/runner.md for how long. */
const COLUMNS = { coached: ['purse', 'profile', 'since', 'seen', 'heard', 'asked'], strolls: ['purse', 'id', 'day', 'said'], nudges: ['purse', 'day', 'kind', 'minutes'],
  used: ['nonce', 'at'], made: ['container'], spent: ['day', 'credits'], kept: ['print', 'text', 'until'],
  yeses: ['yes', 'trip', 'kind', 'purse', 'shop', 'items', 'cents', 'what', 'starts', 'party', 'under', 'week', 'told', 'minutes', 'gone', 'pays', 'carts', 'given', 'off'], entries: ['yes', 'trip', 'kind', 'purse', 'shop', 'items', 'cents', 'what', 'starts', 'party', 'under', 'till', 'carts', 'state', 'id', 'number', 'ready', 'opened', 'changed'], permits: ['purse', 'id', 'each', 'given', 'until', 'off'],
  sales: ['yes', 'number', 'place', 'link_id', 'link', 'order_id', 'payment', 'refund', 'told', 'why', 'until', 'next', 'tries'],
  attempts: ['seq', 'at', 'what', 'rule', 'level', 'who', 'input', 'times', 'print'], gone: ['one', 'seq', 'print'], lately: ['hour', 'kind', 'who', 'lines', 'more', 'input'], emails: ['at', 'through', 'kinds'], mailing: ['one', 'failures', 'until'], unsent: ['one', 'why'],
  guests: ['trip', 'day', 'phone', 'kind', 'used', 'held', 'place', 'yes', 'gone'], used_calls: ['day', 'calls'], month_calls: ['month', 'use', 'calls'], salts: ['day', 'salt'],
  people: ['purse', 'person', 'since', 'seen'], came: ['day', 'n'], makers: ['name', 'keys', 'got', 'tried'],
  calls: ['yes', 'trip', 'purse', 'shop', 'number', 'items', 'cents', 'starts', 'name', 'print', 'week', 'sum', 'counted', 'given', 'state', 'result', 'id', 'off', 'read', 'total', 'ready', 'words', 'told', 'wipe', 'opened', 'changed', 'next', 'tries'], quiet: ['phone', 'at'],
  counter: ['name', 'part', 'step', 'card'], silent: ['part', 'since', 'told'],
};
test("of a whole trip only what was agreed is kept, nothing that says who somebody is or where, and all of it goes when its time is up", t => clocked(t, async c => {
  // Everything that's nobody's business has something in it that's easy to find again.
  const place = { name: 'Zebra Lane 4', site: 'https://luckyfold.example/', area: '45.52,-122.68' }, want = 'dumplings for zebra', dump = () => Object.fromEntries(Object.keys(COLUMNS).map(name => [name, c.rows('runner', `SELECT * FROM ${name}`).map(r => ({ ...r }))])), order = tap({ place, want });
  await c.ask({ ...look(), place, want }); const seat = book((await c.back()).booking.times[0]); await c.ask(order); await c.ask({ ...seat, place, want }); await c.ask(off); const other = '6F1C1C62-6C55-4E0B-9B52-0F6D0E1B7A12';
  // And something for the log: a yes that somebody else signed, one that waits, and a storm.
  await c.ask({ ...order, trip: other, purse: ANOTHER.purse }); c.sky.is = 'storm'; await c.back(other); const waits = tap({ place, want, trip: other, purse: ANOTHER.purse }); await c.ask({ ...waits, ...ANOTHER.order(go({ trip: other, leave: waits.leave }), 950, Date.now()), place, want }); await c.back(other); await c.ask({ ...off, trip: other });
  const all = dump(); for (const [name, columns] of Object.entries(COLUMNS)) assert.deepEqual(c.rows('runner', `PRAGMA table_info(${name})`).map(r => r.name), columns, name); assert.deepEqual(c.rows('runner', "SELECT name FROM sqlite_master WHERE type = 'table'").map(r => r.name).sort(), Object.keys(COLUMNS).sort());
  assert.deepEqual(all.entries.map(e => [e.kind, e.state, e.trip]), [['book', 'placed', TRIP], ['order', 'placed', TRIP]]); assert.equal(all.yeses.length, 1); assert.ok(all.attempts.length >= 2, 'there is something in every one of them that matters');
  const text = JSON.stringify(all).toLowerCase(), raw = [order, seat, waits].flatMap(say => [say.yes.sig, say.yes.key ?? say.purse, JSON.parse(say.yes.say).at]), secrets = ['zebra', '45.52', '122.68', PHONE, PURSE, ANOTHER.purse, ...raw, c.env.RUNNER_KEY, c.env.OWNER_KEY, c.env.SWYTCHCODE_TOKEN];
  for (const s of secrets) for (const form of [s, Buffer.from(s).toString('base64url'), Buffer.from(s).toString('hex')]) assert.ok(!text.includes(form.toLowerCase()), s);
  // An hour after the last of it, twelve hours, eight days and thirty: each time what's due is gone, and nothing else is.
  const left = () => { const { entries, yeses, attempts } = dump(); return [yeses.length > 0, entries.length > 0, attempts.length > 0]; }, until = async ms => { c.later(ms / HOUR); await c.alarm.ring(); };
  await until(LASTS - HOUR); assert.deepEqual(left(), [true, true, true]); await until(HOUR + 1); assert.deepEqual(left(), [false, true, true]); await until(KEPT - LASTS - HOUR); assert.deepEqual(left(), [false, true, true]); await until(HOUR); assert.deepEqual(left(), [false, false, true]);
  await until(STAYS - KEPT - HOUR); assert.deepEqual(left(), [false, false, true]); assert.match(page(await c.tell({ v: 1, do: 'log', since: 0 })), /The log is whole/); await until(HOUR); assert.deepEqual(left(), [false, false, false]); const { attempts, gone, lately } = dump(); assert.deepEqual([attempts, lately], [[], []]); assert.ok(gone[0].seq > 0, 'only the fingerprint of the last line, so what comes next can be joined to it');
  await c.ask({ ...order, trip: other }); const read = await c.tell({ v: 1, do: 'log', since: 0 }); assert.equal(read.lines[0].seq, gone[0].seq + 1); assert.match(page(read), /The log is whole/);
}));
test('the alarm is always set for whatever has to go next', t => clocked(t, async c => {
  assert.equal(c.alarm.at, null, 'nothing yet'); await c.ask(look()); await c.back(); await c.ask(tap()); assert.equal(c.alarm.at, Date.now() + 60_000, 'a minute after an ask'); c.later(1); await c.alarm.ring(); assert.equal(c.alarm.at, Date.parse('2026-12-24T00:00:00Z'), 'then for the day, when nobody has to know any more who was in practice'); c.later(5); await c.alarm.ring(); assert.deepEqual(c.rows('runner', 'SELECT * FROM guests'), []); assert.equal(c.alarm.at, Date.parse('2026-12-23T18:00:00Z') + LASTS, 'then for the yes'); c.deploy();
  await c.ask(off); assert.equal(c.alarm.at, Date.now() + 60_000, 'sooner again, because somebody asked'); c.later(1); await c.alarm.ring(); const [{ changed }] = c.rows('runner', 'SELECT changed FROM entries'); assert.equal(c.alarm.at, changed + KEPT, 'and then for the order'); c.later(24 * 9); await c.alarm.ring(); assert.equal(c.alarm.at, null);
}));
test('nothing of it is written where Cloudflare could keep it', async t => {
  const said = []; for (const way of ['log', 'error', 'warn', 'info', 'debug']) t.mock.method(console, way, (...a) => { said.push(a.join(' ')); });
  for (const token of ['swy_key_made_up', '']) await kept(async c => { await c.ask(look()); await c.back(); await c.ask(tap()); await c.ask({ ...tap(), purse: ANOTHER.purse }); await c.ask(off); c.rows('runner', 'DROP TABLE attempts'); await c.ask(book()); await c.ask(stop); await c.alarm.ring(); await c.tell({ v: 1, do: 'log', since: 0 }); }, { token, model: obedient() }); assert.deepEqual(said, []);
  const files = [...new Set([...leads('edge/inside.mjs'), ...leads('edge/post.mjs')])].filter(f => /^(edge|gate|server)\/.*\.mjs$/.test(f)); for (const f of ['server/book.mjs', 'server/desk.mjs', 'gate/journal.mjs', 'gate/alerts.mjs', 'edge/post.mjs']) assert.ok(files.includes(f), f);
  for (const f of files) { const text = readFileSync(new URL(`../${f}`, import.meta.url), 'utf8'); assert.doesNotMatch(text, /console\./, f); for (const [, words] of text.matchAll(/new Error\(([^)]*)\)/g)) assert.doesNotMatch(words.replace('${r.status}', ''), /\$\{|\+/, `${f}: an error says nothing about anybody`); }
});
