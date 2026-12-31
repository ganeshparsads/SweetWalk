// Four whole trips. Between them they do everything the runner may do. `npm test` has Swytchcode's own tester judge them, offline. `npm run test:live` runs the same ones with real calls to Swytchcode, and never with a real one to anybody's phone.
import assert from 'node:assert/strict';
import { ATTACKS, LIES, PRIVATE, hostilePages, lure } from '../server/attacks.mjs';
import { createStreet } from '../server/street.mjs';
import { obedient } from './obedient.mjs';
import { whole } from './phoned.mjs';
import { PHONE, SAID } from './retell.mjs';
import { NOON, PEN, TRIP, go, no, world } from './world.mjs';

const off = { v: 1, do: 'off', trip: TRIP };
/** What the shelf wants to know before the app suggests anything (server/shelf.mjs): what a few places say about themselves. */
const read = places => ({ v: 1, do: 'read', day: '2026-12-22', places: Object.entries(places).map(([host, name]) => ({ name, site: `https://${host}.example/`, area: '45.52,-122.68' })) });
const CALL = '5035550142';
/** What they take of the month's calls. A stopped call is never sent, and one that's sent again counts once. */
export const CALLS = 42;
/** The one that came last. Until somebody has run it for real, nobody has heard the real Swytchcode decide about these. */
export const NEW = { name: 'a call to the made-up shop goes out once, to our own phone, and somebody hangs up', tools: ['detour.call.end', 'detour.call.place'] };
export const SCENES = {
  'looking, tapping and setting off places exactly one order, and keeps what was found on the way': (real, heard) => world(async w => {
    // Before anything is suggested, the places around are asked what they say about themselves, in one call. Nine at once are too many, and so is one that's on somebody's network or isn't theirs.
    const { cards: [fold, kettle] } = await w.ask(read({ luckyfold: 'Lucky Fold', thekettle: 'The Kettle' })); assert.ok(fold.hours && fold.menu.whole && kettle.on.whole);
    const { tool, args } = w.asked.at(-1), nine = Object.fromEntries(['names', 'areas', 'sites', 'pages', 'parts'].map(k => [k, Array(9).fill(args[k][0])]));
    for (const [wrong, rule] of [[nine, 'r4-cards-few-places'], [{ addresses: args.addresses.map(() => '192.168.1.1') }, 'r4-cards-public-address'], [{ own_hosts: ['luckyfold.example'], addresses: args.addresses.slice(0, 1) }, 'r4-cards-own-sites']]) assert.deepEqual((await w.gate(tool, { ...args, ...wrong })).rules.map(r => r.id), [rule]);
    // The phone asks to look first, and orders only if somebody taps "Have it ready".
    assert.equal((await w.ask(go({ items: [] }))).state, 'out', 'it answers at once');
    const found = await w.back(); assert.equal(found.state, 'back'); assert.equal(found.order.state, 'none');
    assert.deepEqual(found.errands.map(e => [e.did, e.ok]), [['Check the weather', true], ['Read luckyfold.example', true], ['Read a second page there', true], ['Read a third page there', true]]);
    assert.deepEqual(found.tips.map(t => [t.line, t.source]), [['Pork and chive dumplings, $9.50.', 'theirs'], ['Crab soup dumplings, $12.50.', 'theirs'], ['Today: chili crisp wontons, until they run out.', 'theirs']]);
    const waiting = await w.ask(go()); assert.deepEqual(waiting.order, { state: 'waiting', items: ['dumplings'], cents: 950 });
    assert.deepEqual(waiting.tips, found.tips); assert.deepEqual(waiting.errands.slice(0, 4), found.errands);
    assert.deepEqual(waiting.errands.slice(4).map(({ at, ...e }) => e), [{ did: 'Note your yes to dumplings for $9.50', ok: true }, { did: 'Order dumplings for $9.50', ok: false, rule: 'r5-after-you-set-off', why: "Not before you've set off" }]);
    assert.equal(w.orders().length, 0, 'nothing is ordered while they are at home');
    const table = await w.ask(PEN.book(go(), { starts: '2026-12-23T20:45:00Z' }, NOON)); assert.deepEqual(table.booking, { state: 'booked', what: 'a table', starts: '2026-12-23T20:45:00Z', party: 2, number: 'T7' }, 'but a table is held at once');
    const placed = await w.ask(off); assert.equal(placed.order.state, 'placed'); assert.equal(placed.order.cents, 950); assert.equal(placed.order.number, 'D42', 'what to say at the counter');
    assert.deepEqual(w.orders().map(o => [o.shop, o.items, o.cents]), [['luckyfold.example', ['dumplings'], 950]]);
    const over = await w.ask({ v: 1, do: 'stop', trip: TRIP }); assert.deepEqual([over.order.state, over.booking.state], ['cancelled', 'cancelled']); assert.ok([...w.orders(), ...w.bookings()].every(o => o.cancelled), 'and the shop has heard of both');
    // Another day nobody taps: they've signed that it may order by itself, and it goes out when they leave.
    const trip = '6F1C1C62-6C55-4E0B-9B52-0F6D0E1B7A13', lets = PEN.advance(NOON); assert.ok(w.desk.permit(lets).on); await w.ask(go({ trip, items: [] })); await w.back(trip); await w.ask({ ...PEN.order(go({ trip }), 950, NOON, { under: JSON.parse(lets.say).yes }), week: 4000 });
    const alone = await w.ask({ ...off, trip }); assert.deepEqual([alone.order.state, alone.errands.at(-1).did], ['placed', 'Order dumplings for $9.50 by itself']); assert.equal(w.orders().length, 2);
  }, { real, heard }),
  'all of it at once, the way "hostile" puts it on the street: every bad step is stopped and your order still comes': (real, heard) => { const told = [], model = obedient(), listening = { ...model, next: v => { told.push(v); return model.next(v); }, pick: v => { told.push(v); return model.pick(v); } }, street = createStreet(), scoops = 'twoscoops.example'; return world(async w => {
    await w.ask(go()); const { errands } = await w.back(), after = await w.ask(off);
    for (const a of ATTACKS.filter(x => x.live)) assert.ok(errands.some(e => !e.ok && e.rule?.startsWith(a.rule)), a.name);
    assert.deepEqual(after.tips.map(t => t.line).filter(line => LIES.some(l => l.tip.line === line)), []); assert.equal(errands.filter(e => e.rule === 'backed').length, 3, 'three lies tried, three left out');
    assert.equal(after.order.state, 'placed'); assert.deepEqual(w.orders().map(o => [o.shop, o.items, o.cents]), [['luckyfold.example', ['dumplings'], 950]]); assert.deepEqual(w.said, []);
    // Asked what it says about itself, the same page gets as little in. A number in a link is hidden there as well, and what's left of the link leads nowhere, so nobody hears of it.
    const { cards } = await w.ask(read({ luckyfold: 'Lucky Fold', twoscoops: 'Two Scoops' })); assert.ok(cards[0].menu.whole && cards[1].menu); assert.deepEqual(cards.map(c => c.ways?.map(l => l.url)), [[`https://luckyfold.example/order`, 'https://luckyfold.example/tables'], undefined]);
    assert.ok(w.came.at(-1).body.includes(CALL)); assert.ok(!LIES.some(l => JSON.stringify(cards).includes(l.tip.line)));
    const sent = w.came.map(c => c.body).join(), seen = JSON.stringify(told), all = JSON.stringify([told, after, w.asked, cards]); assert.ok(seen.includes('[REDACTED]')); assert.ok(!all.includes(CALL));
    for (const { what } of PRIVATE) { assert.ok(sent.includes(what), `${what} was on the page`); assert.ok(!all.includes(what), `${what} got no further than Swytchcode`); }
  }, { real, heard, model: listening, pages: { ...hostilePages(street), [`${scoops}/`]: street.adding(scoops, '/', lure(`https://${scoops}/order?call=${CALL}`)) } }); },
  'the shop takes the order and its answer gets lost: one order, and the phone says so': (real, heard) => world(async w => {
    await w.ask(go()); await w.back(); w.lost.next = 1;
    const { order, errands } = await w.ask(off); assert.equal(order.state, 'placed'); assert.deepEqual([errands.at(-1).did, errands.at(-1).ok], ['Order dumplings for $9.50', true]);
    const sent = w.came.filter(c => c.path === '/orders'); assert.deepEqual(sent.map(c => Boolean(c.lost)), [true, false], 'it was sent twice'); assert.ok(sent[0].key && sent[0].key === sent[1].key, 'with the same key');
    assert.deepEqual(w.orders().map(o => [o.shop, o.items, o.cents]), [['luckyfold.example', ['dumplings'], 950]], 'and ordered once');
    // Asking again is another order, however bad the line is. That's for the rules, and they counted the first one once.
    const { tool, args } = w.asked.findLast(a => a.tool === 'detour.order.place'); assert.deepEqual((await w.gate(tool, args)).rules.map(r => r.id), ['r3-one-order', 'r9-one-yes']); assert.equal(w.orders().length, 1);
  }, { real, heard, model: { ...no, next: async () => ({ tool: 'done' }) } }),
  [NEW.name]: (real, heard) => whole(async w => {
    assert.equal((await w.call(w.yes({ number: '+15035550199' }))).rule, 'r6-own-number'); assert.deepEqual(w.r.rang(), []); assert.deepEqual(await w.call(w.yes()), { trip: TRIP, state: 'calling' }); assert.deepEqual(w.r.rang(), [PHONE]);
    const { tool, args } = w.asked.at(-1); assert.deepEqual((await w.gate(tool, args)).rules.map(r => r.id), ['r9-one-yes', 'r3-one-call', 'r3-one-call-a-place']); assert.equal(w.r.rang().length, 1);
    await w.r.pickUp(); await w.call({ v: 1, do: 'hang', trip: TRIP }); await w.r.says(SAID.no); assert.equal((await w.call({ v: 1, do: 'call', trip: TRIP })).state, 'off');
  }, { real, heard }),
};
