// A trip to a shop with a till, all the way through the real Worker, its object and the container, with the pretend Square behind the object (square.mjs).
// What the till itself has to get right is in tills.mjs. Here it's about who hears what, and what the phone gets to see.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test, { describe, it } from 'node:test';
import { SQUARE, WAITS } from '../server/till.mjs';
import { kept, look, news, off, steps, stop, tap } from './kept.mjs';
import { TRIP } from './world.mjs';

/** What an answer is made of, without what's in it. */
const { paying } = JSON.parse(readFileSync(new URL('../shared/runner.json', import.meta.url))), shape = o => JSON.stringify(Object.entries(o).map(([k, v]) => [k, Array.isArray(v) ? 'list' : /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/.test(v) ? 'date' : typeof v]).sort());
const PAYS = { pays: true }, going = { ...off, ...PAYS }, pay = { v: 1, do: 'pay', trip: TRIP }, HOUR = 3600_000, NOON = Date.parse('2026-12-23T18:00:00Z');
const clocked = (t, body, options) => { t.mock.timers.enable({ apis: ['Date'], now: NOON }); return kept(c => body({ ...c, later: ms => t.mock.timers.tick(ms) }), { till: true, ...options }); };
/** Up to the page: they looked, said yes, and left. */
async function left(c, more = PAYS) { await c.ask({ ...look(), ...more }); const seen = await c.back(); const waits = await c.ask(tap(more)), told = await c.ask({ ...off, ...more }); return { seen, waits, told }; }
/** And what a phone does until it has the answer it waits for. */
async function until(c, state, say = pay) { for (let n = 0; n < 5; n++) { c.later(2000); const r = await c.ask(say); if ((r?.order?.state ?? r?.state) === state) return r; } assert.fail(`it never got to ${state}`); }

test('paid: after they left the page is there in one ask, and once it is paid the next one says so', t => clocked(t, async c => {
  const { seen, waits, told } = await left(c); assert.deepEqual([seen.order, waits.order], ['none', 'waiting'].map(state => ({ state, items: ['dumplings'], cents: 950, pay: true })), 'it says where one pays before anybody says yes'); assert.deepEqual(told.order, { state: 'unpaid', items: ['dumplings'], cents: 950, pay: true }); assert.ok(!told.errands.some(e => e.ok && e.did.startsWith('Order ')), "nothing on the receipt says that anything was ordered");
  // The container sleeps through all of it, and stays asleep.
  await c.sleep(); const starts = c.starts(), log = c.log.length, { link, ...rest } = await c.ask(pay); assert.deepEqual(rest, { trip: TRIP, state: 'unpaid', cents: 950, until: `${new Date(NOON + WAITS).toISOString().slice(0, 19)}Z` }); assert.equal(new URL(link).host, SQUARE.test.pages); c.s.pay(link); c.later(2000);
  const paid = await c.ask(pay), ready = `${new Date(NOON + 14 * 60_000).toISOString().slice(0, 19)}Z`; assert.deepEqual(paid, { trip: TRIP, state: 'paid', cents: 950, number: paid.number, ready }); assert.deepEqual([c.starts(), c.log.length], [starts, log], 'and nobody knocked there');
  assert.deepEqual((await c.ask(news)).order, { state: 'placed', items: ['dumplings'], cents: 950, pay: true, ready, number: paid.number }); assert.deepEqual((await c.ask(going)).order.state, 'placed'); assert.deepEqual(c.orders(), [], 'the made-up shop in the container sold nothing');
}));
test("paid: a container that stays awake hears it from the book, and it's on the receipt once it's paid", t => clocked(t, async c => {
  await left(c); assert.equal((await c.ask(news)).order.state, 'unpaid'); const { link } = await c.ask(pay); c.s.pay(link); await until(c, 'paid'); const { order, errands } = await c.ask(news); assert.equal(order.state, 'placed'); assert.deepEqual(errands.filter(e => e.did.startsWith('Order ')).map(e => [e.did, e.ok, e.rule]), [['Order dumplings for $9.50', false, 'r5-after-you-set-off'], ['Order dumplings for $9.50', true, undefined]], 'first it waited for them to leave'); assert.deepEqual((await c.ask(news)).errands, errands, 'and once');
  const over = await c.ask(stop); assert.equal(over.order.state, 'cancelled'); assert.deepEqual(over.errands.at(-1).did, 'Call off your order'); assert.ok(over.errands.at(-1).ok); assert.equal(c.s.refunded().length, 1); assert.equal((await c.ask(pay)).state, 'back');
}));
test("paid: Swytchcode is asked as often as before, and first", async t => {
  const calls = async till => { let all; await clocked(t, async c => { await left(c); await c.ask({ ...look(), ...PAYS, items: ['jasmine tea'] }); assert.deepEqual((await c.back()).order.items, ['dumplings'], 'another look changes nothing that was agreed'); await c.ask(going); if (till) { const { link } = await c.ask(pay); assert.equal(c.s.seen[0].path, '/v2/locations/main'); c.s.pay(link); for (let i = 0; i < 5; i++) await until(c, 'paid'); await c.ask(news); } await c.ask(stop); all = [...c.asked]; }, { till }); t.mock.timers.reset(); return all; };
  const before = await calls(false), now = await calls(true); assert.deepEqual(now, before); assert.equal(now.filter(tool => tool === 'detour.order.place').length, 2, 'once when they said yes, and once when they left');
  // A rule that says no stands before the till. So a storm, and an order nobody left for, never get to Square.
  await clocked(t, async c => { c.sky.is = 'storm'; const { told } = await left(c); assert.equal(told.order.state, 'refused'); assert.equal(c.s.seen.length, 0); assert.equal((await c.ask(pay)).state, 'none'); }); t.mock.timers.reset();
  await clocked(t, async c => { await c.ask({ ...look(), ...PAYS }); await c.back(); await c.ask(tap(PAYS)); assert.equal(c.s.seen.length, 0); });
});
test("paid: the container never hears of the key, of the page or of anything of Square's", t => {
  const said = []; for (const way of ['log', 'error', 'warn', 'info', 'debug']) t.mock.method(console, way, (...a) => { said.push(a.join(' ')); });
  return clocked(t, async c => {
    await left(c); await c.ask(news); const { link } = await c.ask(pay), { number } = c.rows('runner', 'SELECT number FROM sales')[0], hidden = () => [...Object.values(c.keys), link, new URL(link).host, ...c.s.links().map(l => l.id), ...c.s.orders().map(o => o.id), ...c.s.payments().map(p => p.id), ...c.s.refunded().map(r => r.id)], all = () => JSON.stringify([c.heard, c.log, c.up.map(u => u.orders)]);
    await c.ask(news); assert.ok(c.heard.filter(h => h.includes('"unpaid"')).length >= 3, 'it asked again while the page was open'); for (const s of [...hidden(), number]) assert.ok(!all().includes(s), s); c.s.pay(link); await until(c, 'paid'); await c.ask(news); await c.ask(stop); assert.ok(c.s.refunded().length); for (const s of hidden()) assert.ok(!all().includes(s), s);
    const { env } = c.log.find(l => l.started).started; assert.deepEqual(Object.keys(env), ['RUNNER_KEY', 'SWYTCHCODE_TOKEN'], 'and this is all it is ever told');
    const tables = c.rows('runner', "SELECT name FROM sqlite_master WHERE type = 'table'").map(t => c.rows('runner', `SELECT * FROM ${t.name}`)); for (const key of Object.values(c.keys)) assert.ok(!JSON.stringify([tables, await c.tell({ v: 1, do: 'log', since: 0 }), said]).includes(key)); assert.deepEqual(said, []);
  });
});
test("paid: an app that can't pay is told of no price, and nothing it says gets to Square", t => clocked(t, async c => {
  const { seen, told } = await left(c, {}); assert.deepEqual(seen.order, { state: 'none', items: [], cents: 0 }); assert.equal(told.order.state, 'refused'); assert.ok(!('pay' in told.order)); const line = told.errands.find(e => e.did.startsWith('Order ')); assert.deepEqual([line.ok, line.why], [false, 'No order without a price']); assert.equal(c.s.seen.length, 0); assert.deepEqual(c.orders(), []); assert.equal((await c.ask(pay)).state, 'none');
  assert.ok(seen.tips.length && seen.booking.times.length, 'and everything else is as it was');
}));
test('paid: one that nobody pays is gone after ten minutes, without anybody asking', t => clocked(t, async c => {
  await left(c); await c.sleep(); c.later(60_000); await c.alarm.ring(); assert.equal(c.alarm.at, NOON + WAITS, 'to the second'); c.later(WAITS - 90_000); await c.alarm.ring(); assert.equal(c.alarm.at, NOON + WAITS, 'also when it rang for something else just before'); c.later(30_000); await c.alarm.ring(); assert.deepEqual(c.s.links(), []); assert.equal(c.starts(), 1, 'and it wakes nobody'); assert.equal((await c.ask(pay)).state, 'late'); assert.equal((await c.ask(news)).order.state, 'refused'); assert.ok(c.alarm.at > Date.now() + 59_000 && c.alarm.at < NOON + 9 * 24 * HOUR);
}));
test('paid: wherever the object starts again, the phone gets there', t => clocked(t, async c => {
  await c.ask({ ...look(), ...PAYS }); await c.back(); await c.ask(tap(PAYS)); c.deploy(); await c.ask(going); c.deploy(); const { link } = await c.ask(pay); c.deploy(); assert.equal((await c.ask(pay)).link, link); c.s.pay(link); c.deploy(); assert.equal((await c.ask(pay)).state, 'paid'); c.deploy(); assert.equal((await c.ask(stop)).order.state, 'cancelled'); c.deploy(); assert.equal((await c.ask(pay)).state, 'back'); assert.deepEqual([c.s.orders().length, c.s.refunded().length], [1, 1]);
}));
test("paid: nobody else's phone, no other key and no other shape gets an answer", t => clocked(t, async c => {
  await left(c); const nothing = async say => { const r = await c.knock(c.phone.sealed(say).bytes); return [r.status, await r.text(), [...r.headers]]; }, none = [404, '', []];
  for (const say of [{ v: 1, do: 'pay' }, { v: 2, do: 'pay', trip: TRIP }, { ...pay, trip: 'x' }, { ...pay, paid: true }, { ...pay, cents: 1 }, { ...pay, link: 'https://square.link/u/x' }, { ...pay, trip: [TRIP] }]) assert.deepEqual(await nothing(say), none, JSON.stringify(say)); assert.equal(await c.tell(pay), null, "the owner's key opens the log and not somebody's page");
  const { bytes } = c.phone.sealed(pay); assert.equal((await c.knock(bytes)).status, 200); assert.equal((await c.knock(bytes)).status, 404, 'an ask counts once'); assert.deepEqual(await c.ask({ ...pay, trip: TRIP.replace(/1$/, '2') }), { trip: TRIP.replace(/1$/, '2'), state: 'none', cents: 0 }, 'and about another trip there is nothing to say');
}));
test('paid: real money takes its own key and somebody who switched it on', async t => {
  for (const [vars, money] of [[{}, 'test'], [{ SQUARE_LIVE_KEY: 'x' }, 'test'], [{ MONEY: 'live' }, 'test'], [{ SQUARE_LIVE_KEY: 'x', MONEY: 'yes' }, 'test'], [{ SQUARE_LIVE_KEY: 'x', MONEY: 'live' }, 'live']]) { await clocked(t, async c => { if (vars.SQUARE_LIVE_KEY) c.env.SQUARE_LIVE_KEY = `${c.keys.live}\n`; const { told } = await left(c); assert.equal(told.order.state, 'unpaid'); assert.ok(c.s.seen.length && c.s.seen.every(r => r.money === money), JSON.stringify(vars)); assert.equal(new URL((await c.ask(pay)).link).host, SQUARE[money].pages); }, { vars }); t.mock.timers.reset(); }
});

describe('paid: every way it can end has a state that is true, and none says ordered before it is paid', () => {
  // What a phone hears from the till, what the news says of the same order, and whether Square has the money.
  const ENDS = {
    asking: ['unpaid', 0, async c => { c.s.on = async () => { throw new Error('out of reach'); }; await left(c); }], unpaid: ['unpaid', 0, async c => { await left(c); }], paid: ['placed', 950, async c => { await bought(c); }],
    late: ['refused', 0, async c => { await left(c); c.later(WAITS); }], refused: ['refused', 0, async c => { c.s.place.status = 'INACTIVE'; await left(c); }], off: ['refused', 0, async c => { await left(c); await c.ask(stop); }],
    back: ['cancelled', 0, async c => { await bought(c); await c.ask(stop); }], kept: ['placed', 950, async c => { await bought(c); c.s.pickup('PREPARED'); await c.ask(stop); }], owed: ['cancelled', 950, async c => { await bought(c); await c.ask(stop); c.s.finish('FAILED'); c.s.payments()[0].refunded_money = undefined; c.later(HOUR); await c.alarm.ring(); }],
    unsure: ['unsure', 950, async c => { await bought(c); c.s.on = async (req, work) => { if (req.path === '/v2/refunds') throw new Error('out of reach'); return work(); }; await c.ask(stop); }],
  };
  const bought = async c => { await left(c); c.s.pay((await c.ask(pay)).link); await until(c, 'paid'); await c.ask(news); };
  it('and there is no other', () => assert.deepEqual([...new Set(paying.pay.map(a => a.state))].sort(), [...Object.keys(ENDS), 'none'].sort()));
  for (const [state, [order, has, how]] of Object.entries(ENDS)) it(state, t => clocked(t, async c => {
    await how(c); c.later(2000); const said = await c.ask(pay), told = await c.ask(news); assert.equal(said.state, state); assert.equal(told.order.state, order); assert.ok(paying.pay.some(a => a.state === state && shape(a) === shape(said)), `as agreed: ${JSON.stringify(said)}`); assert.ok(paying.news.some(n => n.order.state === order && shape(n.order) === shape(told.order)), `as agreed: ${JSON.stringify(told.order)}`); const money = c.s.payments().filter(p => p.status === 'COMPLETED').reduce((n, p) => n + p.amount_money.amount - (p.refunded_money?.amount ?? 0), 0); assert.equal(money, has);
    assert.equal('number' in said, ['paid', 'kept'].includes(state), 'a number to say at the counter comes with something to pick up'); assert.equal('link' in said, state === 'unpaid'); assert.equal(said.cents, 950); if (['paid', 'kept'].includes(state)) assert.equal(told.order.number, said.number);
    assert.equal(told.errands.some(e => e.ok && e.did.startsWith('Order ')), ['paid', 'kept', 'back', 'owed', 'unsure'].includes(state), 'the receipt says ordered when it was paid, and not before'); await c.sleep(); const later = await c.ask(news); assert.equal(later.order.state, order, 'and a container that was asleep says the same');
  }));
});

describe('paid: wherever the container dies', () => {
  async function dying(t, nth) {
    let step = 0, cut = null, counting = false, end;
    await kept(async c => {
      const say = async (ask, fits) => { for (let n = 0; n < 60; n++) { const r = await c.ask(ask); if (r && fits(r)) return r; await new Promise(ok => setTimeout(ok, 5)); } assert.fail(`${cut}: no answer to ${ask.do}`); };
      await c.ask({ ...look(), ...PAYS }); await c.back(); counting = true; const yes = tap(PAYS); await say(yes, r => r.state !== 'out'); let told = await say(going, () => true); for (let n = 0; n < 5 && ['none', 'waiting'].includes(told.order.state); n++) { await say(yes, r => r.state !== 'out'); told = await say(going, () => true); } counting = false; if (told.order.state === 'unsure') told = await say(news, () => true);
      end = told.order.state; const { state, link } = await c.ask(pay); assert.ok(c.s.orders().length <= 1, `${cut}: one page at most`); assert.equal(state, { unpaid: 'unpaid', refused: 'none' }[end], `${cut}: ${JSON.stringify(told.order)}`);
      if (link) { c.s.pay(link); t.mock.timers.tick(2000); assert.equal((await c.ask(pay)).state, 'paid', cut); assert.equal((await c.ask(news)).order.state, 'placed', cut); assert.equal((await c.ask(stop)).order.state, 'cancelled', cut); assert.deepEqual([c.s.orders().length, c.s.refunded().length], [1, 1]); }
    }, { till: true, cut: what => { if (!counting || cut !== null || step++ !== nth) return false; cut = what; return true; } });
    return cut && [cut, end];
  }
  it('there is one page at most, and nothing is bought that was not paid', async t => {
    t.mock.timers.enable({ apis: ['Date'], now: NOON });
    const ends = await steps(nth => dying(t, nth)), many = Object.keys(ends).length;
    assert.deepEqual(['before open', 'after open', 'before detour.order.place', 'after detour.order.place'].map(step => ends[step]), ['refused', 'unpaid', 'unpaid', 'unpaid']); assert.ok(many > 8, `${many} steps`);
  });
});
