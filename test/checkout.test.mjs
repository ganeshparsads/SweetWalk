// Buying and holding: nothing without a yes from their phone, and then exactly that, once. The street and the rules are real here, and so are the signatures.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { Trouble } from '../gate/swy.mjs';
import { ANOTHER, KEY, NOON, PEN, PURSE, TRIP, go, no, world } from './world.mjs';
import { createPurse } from '../agent/sealed.mjs';

const LF = 'luckyfold.example', off = { v: 1, do: 'off', trip: TRIP }, stop = { v: 1, do: 'stop', trip: TRIP }, look = go({ items: [] }), tap = go();
const at = (h, m = 0, day = 23) => `2026-12-${day}T${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}:00Z`, SOON = at(20, 45), table = (more = {}, ask = look, pen = PEN) => pen.book(ask, { starts: SOON, ...more }, NOON);
const calls = (w, tool) => w.asked.filter(a => a.tool === tool), last = n => { const { did, ok, rule, why } = n.errands.at(-1); return ok ? [did] : [did, rule, why]; }, given = n => n.errands.filter(e => e.did.startsWith('Note your yes')).map(({ did, ok, why }) => ok ? did : `${did}: ${why}`);
const sent = w => w.shop.seen.filter(s => !s.key.startsWith('POST /facts/')).map(s => s.key);

test('a price that goes up after the yes is asked about again, and nothing goes in until they say yes to that', () => world(async w => {
  await w.ask(look); await w.back(); assert.equal((await w.ask(tap)).order.state, 'waiting'); w.shop.street.charge(LF, 'dumplings', 1050);
  const out = await w.ask(off); assert.deepEqual(out.order, { state: 'changed', items: ['dumplings'], cents: 1050 }, "today's price, and no sign of an order"); assert.deepEqual(last(out), ['Order dumplings for $10.50', 'r9-exactly-your-yes', 'Not what you said yes to']); assert.equal(w.orders().length, 0);
  assert.deepEqual((await w.ask(off)).errands, out.errands, 'tapped again, nothing more is tried');
  const { order } = await w.ask(tap); assert.deepEqual([order.state, order.cents, order.number], ['placed', 1050, 'D42']); assert.deepEqual(w.orders().map(o => o.cents), [1050]);
}));
test('a price that has gone up before the yes arrives is found at once', () => world(async w => {
  const old = w.say(tap); w.shop.street.charge(LF, 'dumplings', 1050); await w.ask(old); assert.deepEqual((await w.back()).order, { state: 'changed', items: ['dumplings'], cents: 1050 });
  assert.equal((await w.ask(off)).order.state, 'changed'); assert.equal(w.orders().length, 0); w.shop.street.charge(LF, 'dumplings', 850); const cheaper = await w.ask(tap); assert.deepEqual([cheaper.order.state, cheaper.order.cents], ['placed', 850], 'a lower price is another price too, and needs its own yes');
}));
test("a second yes takes the first one's place", () => world(async w => {
  await w.ask(look); await w.back(); await w.ask(tap); const { order, errands } = await w.ask(go({ items: ['chili crisp wontons'] })); assert.deepEqual([order.state, order.items], ['waiting', ['chili crisp wontons']]);
  assert.deepEqual(given({ errands }), ['Note your yes to dumplings for $9.50', 'Note your yes to chili crisp wontons for $11.00']); await w.ask(off); assert.deepEqual(w.orders().map(o => o.items), [['chili crisp wontons']]);
}));
test('the same yes again changes nothing, before the order goes in and after', () => world(async w => {
  await w.ask(look); await w.back(); const first = await w.ask(tap), before = w.asked.length; for (let i = 0; i < 3; i++) assert.deepEqual(await w.ask(tap), first); assert.equal(w.asked.length, before, 'and Swytchcode is asked nothing');
  const placed = await w.ask(off), after = w.asked.length; assert.deepEqual(await w.ask(tap), placed); assert.equal(w.asked.length, after); assert.equal(w.orders().length, 1);
}));
test('looking at the sign again is no change of mind: what waits goes on waiting, and goes in', () => world(async w => {
  await w.ask(look); await w.back(); const { order, errands } = await w.ask(tap); assert.equal(order.state, 'waiting'); const again = await w.ask(look); assert.deepEqual([again.order, again.errands], [order, errands]); assert.equal((await w.ask(off)).order.state, 'placed');
}));
test('one yes buys once: three taps in the same instant, and three times setting off', () => world(async w => {
  await w.ask(look); await w.back(); await Promise.all([tap, tap, tap].map(t => w.ask(t))); assert.equal(calls(w, 'detour.yes.give').length, 1); await Promise.all([off, off, off].map(o => w.ask(o))); assert.equal(w.orders().length, 1);
}));
test("Swytchcode's yes is only for what was signed: one nobody signed, or with other words in it, is worth nothing", () => world(async w => {
  // Straight at the rules, the way somebody would who has taken the runner over.
  await w.ask(look); await w.back(); const made = { yes_id: 'Y9', trip_id: TRIP, to: 'order', shop: LF, items: ['a candle'], cents: 1800, what: '', starts: '', party: 0, asked_by: 'phone' }, give = yes => w.gate('detour.yes.give', yes), buy = async more => (await w.gate('detour.order.place', { trip_id: TRIP, shop: LF, on_sign: ['a candle'], on_sign_count: 1, sign_shop: LF, purse: 'p', own_week: 4000, cents: 1800, weather_ok: true, items: ['a candle'], ...more })).rules.map(r => r.id);
  assert.deepEqual([await give(made), await give({ ...made, yes_id: 'Y8', asked_by: 'model' })].map(r => [r.ok, r.reason]), [[false, "That yes isn't from this phone"], [false, 'Only your phone can do that']]); assert.ok((await buy({ yes_id: 'Y9' })).includes('r9-your-yes'));
  await fetch(`http://localhost:${w.port}/facts/yes`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ proof: { ...PEN.order(tap, 950, NOON, { yes: '00000000-0000-4000-8000-00000000000C' }).yes, purse: PURSE }, trip: TRIP, shop: LF }) });
  const changed = await give({ ...made, yes_id: '00000000-0000-4000-8000-00000000000C' }); assert.deepEqual([changed.ok, changed.reason], [false, 'Not what you said yes to']); assert.ok((await buy({ yes_id: '00000000-0000-4000-8000-00000000000C' })).includes('r9-your-yes')); assert.equal(w.orders().length, 0);
}));
test('our server never answers for a yes it has refused, whoever asks', () => world(async w => {
  const post = async (path, body) => { const r = await fetch(`http://localhost:${w.port}${path}`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) }); return { status: r.status, ...await r.json() }; };
  for (const [hours, good] of [[1, true], [13, false]]) {
    const { yes: proof, purse } = PEN.order(tap, 950, NOON - hours * 3600_000), seen = await post('/facts/yes', { proof: { ...proof, purse }, trip: TRIP, shop: LF }); assert.equal(seen.ok, good); assert.equal(seen.yes.cents, 950, 'what it was to is known either way');
    const { status, reasons } = await post('/yes', { asked_by: 'phone', ...seen.yes }); assert.deepEqual([status, reasons], good ? [200, undefined] : [409, ["That yes isn't from this phone"]]);
  }
}));
test('three of the same order in the same instant, and only one gets past the rules', () => world(async w => {
  await w.ask(look); await w.back(); await w.ask(tap); const [{ args }] = calls(w, 'detour.order.place').slice(-1), sky = await w.gate('detour.weather.check', { trip_id: TRIP, area: '45.52,-122.68' }), walk = await w.gate('detour.walk.start', { trip_id: TRIP, asked_by: 'phone' });
  const three = await Promise.all([1, 2, 3].map(() => w.gate('detour.order.place', { ...args, clearance_code: sky.data.clearance_code, walk_code: walk.data.walk_code }))); assert.deepEqual(three.map(r => r.ok), [true, false, false]); assert.ok(three.slice(1).every(r => r.rules.some(x => x.id === 'r9-one-yes'))); assert.equal(w.orders().length, 1);
}, { off: ['r3-one-order'] }));

test('a helper that was started again takes the same yes, says nothing twice, and the order goes in once', () => world(async w => {
  await w.ask(look); await w.back(); await w.ask(tap); w.restart(); await w.ask(tap); const { order, errands } = await w.back(); assert.equal(order.state, 'waiting'); assert.deepEqual(given({ errands }), [], 'given already is no news, and no trouble'); assert.equal(calls(w, 'detour.yes.give').length, 2);
  assert.equal((await w.ask(off)).order.state, 'placed'); assert.equal(w.orders().length, 1);
}));
test('a yes outlives the helper: started again, it hears that they left, asks where to, and orders at once', () => world(async w => {
  await w.ask(look); await w.back(); await w.ask(tap); w.restart(); const before = w.asked.length, gone = await w.ask(off); assert.equal(gone.state, 'none', "it doesn't know where they were going, and says so"); assert.equal(w.asked.length, before);
  const { state, order, errands } = await w.ask(tap); assert.deepEqual([state, order.state, order.ready, order.number], ['back', 'placed', '2026-12-23T20:14:00Z', 'D42'], 'the phone says it again with the same yes, and has its answer'); assert.equal(w.orders().length, 1);
  assert.deepEqual(w.asked.slice(before).map(a => a.tool), ['detour.yes.give', 'detour.weather.check', 'detour.walk.start', 'detour.order.place'], 'after a fresh look at the weather and with every rule asked, and without reading it all again'); assert.deepEqual(errands.map(e => [e.did, e.ok]), [['Check the weather', true], ["Note that you've set off", true], ['Order dumplings for $9.50', true]]);
  assert.deepEqual((await w.ask(off)).order, order); assert.deepEqual((await w.ask(tap)).order, order); assert.equal(w.orders().length, 1);
}, { now: () => NOON }));   // the clock stands still: on a busy computer the second would have moved on by the time it's ordered
test('nothing that was cleared before counts afterwards: in a storm it stays home', () => world(async w => {
  await w.ask(look); await w.back(); await w.ask(tap); w.restart(); w.sky.is = 'storm'; await w.ask(off); const { order, errands } = await w.ask(tap); assert.equal(order.state, 'refused'); assert.ok(errands.some(e => e.rule?.startsWith('r1-'))); assert.equal(w.orders().length, 0);
}));
test("a helper that was started again after the order went in knows it, and can still call it off", async () => {
  // With $15 a week the first $9.50 also stands in the way of a second. That's no reason to say it was refused.
  for (const week of [1500, 4000]) for (const next of ['news', 'off', 'go']) await world(async w => {
    const ask = go({ week }); await w.ask(ask); await w.back(); const { order } = await w.ask(off); assert.equal(order.state, 'placed'); w.restart(); const before = w.asked.length;
    const again = await w.ask(next === 'go' ? ask : { ...off, do: next }); assert.deepEqual(again.order, order, `${next}, $${week / 100} a week`); assert.deepEqual((await w.back()).order, order); assert.ok(!w.asked.slice(before).some(a => a.tool === 'detour.order.place'), "it doesn't even ask"); assert.equal((await w.anew(ask)).order.state, 'placed', 'and a new yes makes no second one'); assert.equal(w.orders().length, 1);
    w.restart(); assert.equal((await w.ask(stop)).order.state, 'cancelled'); assert.deepEqual(w.orders().map(o => o.cancelled), [true]); w.restart(); assert.equal((await w.ask({ ...off, do: 'news' })).order.state, 'cancelled', 'and that is remembered too');
  });
});
test("when the order book can't be asked, a helper that was started again doesn't know, says so, and never orders twice", async () => {
  for (const week of [1500, 4000]) await world(async w => {
    const ask = go({ week }); await w.ask(ask); await w.back(); assert.equal((await w.ask(off)).order.state, 'placed'); w.restart(); w.away.add('about');
    await w.ask(ask); const back = await w.back(); assert.equal(back.order.state, 'unsure', `$${week / 100} a week`); assert.equal((await w.ask(off)).order.state, 'unsure'); assert.equal((await w.anew(ask)).order.state, 'unsure', 'and a new yes makes it no surer'); assert.equal(w.orders().length, 1); w.restart(); await assert.rejects(w.ask(stop), 'and to calling off it says nothing, so the phone says it again');
    w.away.clear(); assert.equal((await w.ask(stop)).order.state, 'cancelled'); assert.deepEqual(w.orders().map(o => o.cancelled), [true]);
  });
});
test('an answer that got lost stays the last word, whatever else goes wrong after it, until the order book can say', () => world(async w => {
  await w.ask(tap); await w.back(); w.lost.next = 9; w.away.add('about'); assert.equal((await w.ask(off)).order.state, 'unsure'); w.lost.next = 0; w.shop.street.charge(LF, 'dumplings', 1050); assert.equal((await w.ask(tap)).order.state, 'unsure', 'another price');
  const old = PEN.order(tap, 950, NOON - 13 * 3600_000); assert.deepEqual((await w.ask(old)).order, { state: 'unsure', items: ['dumplings'], cents: 950 }, 'a yes that is too old'); assert.equal(w.orders().length, 1);
  w.away.clear(); const { order, errands } = await w.ask(off); assert.equal(order.state, 'placed'); assert.deepEqual([errands.at(-1).did, errands.at(-1).ok], ['Order dumplings for $9.50', true], 'and the receipt says so'); assert.equal((await w.ask(stop)).order.state, 'cancelled');
}));
test("what never got to a shop surely wasn't ordered, and it says that", () => world(async w => {
  await w.ask(tap); await w.back(); w.away.add('open'); const { order, errands } = await w.ask(off); assert.equal(order.state, 'refused'); assert.equal(errands.at(-1).why, "It isn't working, so nothing was done"); assert.equal((await w.ask(table())).booking.state, 'refused'); assert.deepEqual([w.orders(), w.bookings()], [[], []], 'without the order book nothing is bought and nothing is held');
}));
test("when Swytchcode isn't there the yes isn't lost: the same one counts once it's back", () => { let down = true; return world(async w => {
  await w.ask(tap); assert.equal((await w.back()).order.state, 'refused'); down = false; assert.equal((await w.ask(tap)).order.state, 'waiting'); assert.equal((await w.ask(off)).order.state, 'placed');
}, { wrap: ask => (tool, body) => { if (down) throw new Trouble('policies.json is invalid'); return ask(tool, body); } }); });

test("only what was signed counts: what's asked for beside it adds nothing", () => world(async w => {
  await w.ask(look); await w.back(); const { yes } = PEN.order(tap, 950, NOON); await w.ask({ ...go({ items: ['a candle'], week: 4000 }), purse: PURSE, yes }); await w.ask(off); assert.deepEqual(w.orders().map(o => [o.items, o.cents]), [[['dumplings'], 950]]);
  await w.ask({ ...table(), items: ['a candle'] }); assert.equal(w.orders().length, 1, 'a yes to a table is none to a candle'); assert.equal(w.bookings().length, 1);
}));
test("a yes that doesn't count is on the receipt with the reason, and Swytchcode never hears of it", async () => {
  const bad = { "That yes isn't from this phone": { ...ANOTHER.order(tap, 950, NOON), purse: PURSE }, 'That yes is too old': PEN.order(tap, 950, NOON - 13 * 3600_000), 'Not what you said yes to': PEN.order(tap, 950, NOON, { trip: '00000000-0000-4000-8000-000000000009' }) };
  for (const [why, ask] of Object.entries(bad)) await world(async w => {
    await w.ask(look); await w.back(); assert.equal((await w.ask(go({ items: ['jasmine tea'] }))).order.state, 'waiting'); const { order, errands } = await w.ask(ask);
    assert.deepEqual([order.state, order.items], ['refused', ['dumplings']]); assert.match(errands.at(-1).did, /^Note your yes to dumplings/); assert.deepEqual([errands.at(-1).ok, errands.at(-1).why, errands.at(-1).rule], [false, why, undefined]); assert.equal(calls(w, 'detour.yes.give').length, 1);
    await w.ask(off); assert.equal(w.orders().length, 0, "what they'd said yes to before that is off as well, because they changed their mind");
  });
});
test('an order spends the purse of whoever signed the yes, whatever was asked since', async () => { for (const silent of [false, true]) await world(async w => {
  if (silent) w.away.add('about');   // the book says whose week it is, and when it doesn't, that's still known here
  await w.ask(look); await w.back(); await w.ask(tap); await w.ask({ ...go({ purse: ANOTHER.purse, week: 1500 }), yes: null }); await w.ask(off); assert.equal(w.orders().length, 1); assert.equal(calls(w, 'detour.order.place').at(-1).args.purse, createPurse(KEY)(PURSE));
}); });
test('an app from before there were yeses gets an answer it knows, and buys nothing', () => world(async w => {
  await w.ask(look); await w.back(); const { order, errands } = await w.ask({ ...tap, yes: null }); assert.deepEqual(order, { state: 'refused', items: ['dumplings'], cents: 950 }); assert.deepEqual(last({ errands }), ['Order dumplings for $9.50', 'r9-your-yes', 'Not without your yes']);
  w.shop.street.charge(LF, 'dumplings', 1050); assert.equal((await w.ask({ ...tap, yes: null })).order.state, 'refused', 'and never one it has no word for'); await w.ask(off); assert.equal(w.orders().length, 0);
}));

test('a table is held at once, in any weather, and given back with the plan', () => world(async w => {
  await w.ask(look); const { booking } = await w.back(); assert.deepEqual(booking, { state: 'none', what: 'a table', times: [SOON, at(21, 15), at(22, 15), at(22, 45)] }, 'the first from when they get there, and 1:45 is taken');
  assert.ok(!w.asked.some(a => a.tool.startsWith('detour.booking')), 'knowing what is free is not holding it');
  const on = await w.ask(table()); assert.deepEqual(on.booking, { state: 'booked', what: 'a table', starts: SOON, party: 2, number: 'T7' }); assert.deepEqual(on.errands.slice(-2).map(e => [e.did, e.ok]), [['Note your yes to a table for 2', true], ['Hold a table for 2', true]]);
  assert.equal(on.order.state, 'none'); assert.deepEqual(w.bookings().map(b => [b.shop, b.what, b.starts, b.party]), [[LF, 'a table', SOON, 2]]); assert.equal((await w.ask(table())).errands.length, on.errands.length, 'the same yes again changes nothing'); assert.ok(!('weather_ok' in calls(w, 'detour.booking.hold')[0].args));
  const over = await w.ask(stop); assert.equal(over.booking.state, 'cancelled'); assert.deepEqual(last(over), ['Give back your table']); assert.equal(w.bookings()[0].cancelled, true); assert.equal(over.order.state, 'none', 'there was no order to call off'); assert.deepEqual((await w.ask(stop)).errands, over.errands);
}, { weather: 'storm' }));
test('leaving at another time asks what is free then', () => world(async w => {
  await w.ask(look); const { booking } = await w.back(), later = { ...look, leave: at(22) }; assert.equal(booking.times[0], SOON); assert.deepEqual((await w.ask(later)).booking.times, [at(22, 15), at(22, 45), at(23, 15), at(23, 45)]);
}));
test('a plan that moves to go with its table keeps its order: the same yes, nothing done twice, and ready when they get there', () => { let hour = NOON; return world(async w => {
  await w.ask(look); await w.back(); const { purse, week, yes } = w.say(tap); await w.ask({ ...tap, purse, week, yes }); const held = await w.ask(table({ starts: at(22, 15) })), before = w.asked.length; assert.deepEqual([held.booking.state, held.order.state], ['booked', 'waiting']);
  // Fourteen minutes away, so they leave a minute past ten.
  const moved = await w.ask({ ...tap, purse, week, yes, leave: at(22, 1) }); assert.deepEqual([moved.booking, moved.order, moved.errands], [held.booking, held.order, held.errands]); assert.equal(w.asked.length, before, 'and Swytchcode is asked nothing');
  hour = Date.parse(at(22, 1)); const { order } = await w.ask(off); assert.deepEqual([order.state, order.ready, order.cents], ['placed', at(22, 15), 950]); assert.equal(w.orders().length, 1);
}, { now: () => hour }); });
test('a yes that has run out by the time they leave orders nothing, and another one given later that day does', () => { let hour = NOON; const late = at(8, 45, 24); return world(async w => {
  await w.ask(look); await w.back(); await w.ask(tap); await w.ask({ ...look, leave: late }); hour = Date.parse(late); const old = await w.ask(off); assert.equal(old.order.state, 'refused'); assert.equal(w.orders().length, 0);
}, { now: () => hour }).then(() => { hour = NOON; return world(async w => {
  await w.ask(look); await w.back(); await w.ask(tap); await w.ask({ ...look, leave: late }); hour = Date.parse(at(23)); await w.ask({ ...PEN.order(tap, 950, hour), leave: late }); hour = Date.parse(late); const { order } = await w.ask(off); assert.equal(order.state, 'placed'); assert.equal(w.orders().length, 1);
}, { now: () => hour }); }); });
test('a place at something that is on is held the same way, under its own name', () => world(async w => {
  const ask = go({ want: 'poetry', items: [], place: { name: 'Second Chapter', site: 'https://secondchapter.example/', area: '45.52,-122.68' } }), starts = '2026-12-24T03:30:00Z'; await w.ask(ask); assert.deepEqual((await w.back()).booking, { state: 'none', what: 'Poetry night', times: [starts] });
  const on = await w.ask(table({ what: 'Poetry night', starts, party: 1 }, ask)); assert.deepEqual(on.errands.slice(-2).map(e => e.did), ['Note your yes to Poetry night', 'Hold a spot at Poetry night']); assert.equal(on.booking.state, 'booked'); assert.deepEqual(last(await w.ask(stop)), ['Give back your spot']);
}));
test("a time that's gone says so and offers what's left, and another yes gets one of those", () => world(async w => {
  await w.ask(look); await w.back(); w.shop.street.take(LF, SOON); const { booking, errands } = await w.ask(table()); assert.deepEqual(booking, { state: 'refused', what: 'a table', starts: SOON, party: 2, times: [at(21, 15), at(22, 15), at(22, 45), at(23, 15)] });
  assert.deepEqual(last({ errands }), ['Hold a table for 2', 'r3-still-free', 'That time is taken']); const next = await w.ask(table({ starts: at(21, 15) })); assert.deepEqual([next.booking.state, next.booking.starts], ['booked', at(21, 15)]); assert.equal(w.bookings().length, 1);
}));
test('it holds only what costs nothing, for eight at most, in the next seven days, and one a trip', async () => {
  // It's Wednesday noon there, so seven days from now is next Wednesday at noon.
  for (const [more, why] of [[{ party: 8 }], [{ party: 9 }, 'At most eight people'], [{ starts: at(19, 45, 30) }], [{ starts: at(20, 15, 30) }, 'Only in the next seven days'], [{ starts: at(19, 45) }, 'Only in the next seven days'], [{ what: 'the whole place' }, 'Only what costs nothing']]) await world(async w => {
    await w.ask(look); await w.back(); const { booking, errands } = await w.ask(table(more)); assert.deepEqual([booking.state, errands.at(-1).why, w.bookings().length], why ? ['refused', why, 0] : ['booked', undefined, 1], JSON.stringify(more));
  });
  await world(async w => { await w.ask(look); await w.back(); w.shop.street.charge(LF, 'a table', 500); const { errands } = await w.ask(table()); assert.deepEqual(last({ errands }), ['Hold a table for 2', 'r3-costs-nothing', 'Only what costs nothing']); assert.equal(w.bookings().length, 0); });
  await world(async w => { await w.ask(look); await w.back(); await w.ask(table()); const twice = await w.ask(table({ starts: at(21, 15) })); assert.deepEqual(last(twice), ['Hold a table for 2', 'r3-one-booking', 'One table or spot a trip']); assert.deepEqual([twice.booking.state, twice.booking.starts], ['booked', SOON], 'the first one stands'); assert.equal(w.bookings().length, 1); });
});
test('at most three tables a day from one purse, and nobody else has to do without', () => world(async w => {
  const id = n => `00000000-0000-4000-8000-00000000000${n}`, hold = async (n, pen) => { const ask = go({ trip: id(n), items: [] }); await w.ask(ask, `phone ${n}`); await w.back(id(n)); const { booking, errands } = await w.ask(table({}, ask, pen), `phone ${n}`); return booking.state === 'booked' ? 'booked' : errands.at(-1).rule; };
  assert.deepEqual([await hold(1), await hold(2), await hold(3), await hold(4), await hold(5, ANOTHER)], ['booked', 'booked', 'booked', 'r3-few-bookings', 'booked']);
}));
test("a table whose answer got lost may be there, and isn't asked for again", () => world(async w => {
  await w.ask(look); await w.back(); w.lost.path = '/bookings'; w.lost.next = 9; const lost = await w.ask(table()); assert.deepEqual(lost.booking, { state: 'unsure', what: 'a table', starts: SOON, party: 2 }); assert.match(lost.errands.at(-1).why, /may or may not have gone through/); assert.equal(w.bookings().length, 1);
  w.away.add('about'); w.lost.next = 0; assert.deepEqual((await w.ask(table())).errands, lost.errands); w.restart(); await w.ask(table()); assert.equal((await w.back()).booking.state, 'unsure', 'nor by a helper that was started again'); assert.equal(w.bookings().length, 1);
  w.away.clear(); const { booking } = await w.ask({ ...off, do: 'news' }); assert.deepEqual(booking, { state: 'booked', what: 'a table', starts: SOON, party: 2, number: 'T7' }, 'the order book knows, as soon as it can be asked'); w.restart(); assert.equal((await w.ask(stop)).booking.state, 'cancelled'); assert.deepEqual(w.bookings().map(b => b.cancelled), [true]);
}));
test("a table for somebody whose helper has just started is held first, and then it reads", () => world(async w => {
  await w.ask(table()); const { booking, errands, tips } = await w.back(); assert.equal(booking.state, 'booked'); assert.deepEqual(errands.slice(0, 3).map(e => e.did), ['Note your yes to a table for 2', 'Hold a table for 2', 'Check the weather']); assert.ok(tips.length > 0);
}));
test('an order and a table are called off each on their own, and what a shop keeps stays as it was', async () => {
  const both = async w => { await w.ask(look); await w.back(); await w.ask(tap); await w.ask(table()); const on = await w.ask(off); assert.deepEqual([on.order.state, on.booking.state], ['placed', 'booked']); };
  await world(async w => { await both(w); const over = await w.ask(stop); assert.deepEqual([over.order.state, over.booking.state], ['cancelled', 'cancelled']); assert.deepEqual(over.errands.slice(-2).map(e => e.did), ['Call off your order', 'Give back your table']); });
  await world(async w => { await both(w); w.shop.orders.length = 0; const over = await w.ask(stop); assert.deepEqual([over.order.state, over.order.number, over.booking.state], ['placed', 'D42', 'cancelled']); });
  await world(async w => { await both(w); w.shop.bookings.length = 0; const over = await w.ask(stop); assert.deepEqual([over.order.state, over.booking.state, over.booking.number], ['cancelled', 'booked', 'T7']); });
});
test('whatever answer is lost on the way to a table, it is done once', async () => {
  for (const path of ['/yes', '/bookings', '/bookings/cancel']) await world(async w => { await w.ask(look); await w.back(); w.lost.path = path; w.lost.next = 1; assert.equal((await w.ask(table())).booking.state, 'booked', path); assert.equal((await w.ask(stop)).booking.state, 'cancelled', path); assert.equal(w.lost.next, 0, `${path} did get lost`); assert.equal(w.bookings().length, 1); });
});

test("what a shop calls the order is a word of theirs: short, and only letters and digits", async () => {
  const gate = number => async tool => ({ ok: true, blockedBy: null, rules: [], data: { clearance_code: 'c', walk_code: 'w', text: '', links: [], order_id: 'o', booking_id: 'b', number } });
  for (const [number, shown] of [['D42', 'D42'], ['a7', 'a7'], [42, '42'], ['123456789', undefined], ['CALL 555', undefined], ['<b>', undefined], ['', undefined], [null, undefined], [{}, undefined]]) await world(async w => {
    await w.ask(look); await w.back(); await w.ask(table()); await w.ask(tap); await w.ask(off); const { order, booking } = await w.back(); assert.equal(order.state, 'placed'); assert.deepEqual([order.number, booking.number, 'number' in order], [shown, shown, shown !== undefined], JSON.stringify(number));
  }, { gate: gate(number) });
});
test("the key and the signature go to our own backend and no further: not to Swytchcode, a shop, a model, a log or a page", () => { const told = [], tell = name => async v => { told.push(v); return name === 'next' ? { tool: 'done' } : null; }; return world(async w => {
  await w.ask(go({ week: 4000 })); await w.back(); await w.ask(table()); await w.ask(off); await w.ask(stop); w.restart(); await w.ask(tap); await w.back(); await w.ask({ ...ANOTHER.order(tap, 950, NOON), purse: PURSE });
  const { yes } = PEN.order(tap, 950, NOON), all = JSON.stringify([w.asked, w.shop.seen, w.came, told, w.said, w.shop.orders, w.shop.bookings, await (await fetch(`http://localhost:${w.port}/orders`)).text(), [...w.runner.trips.values()].map(({ turn, work, ...kept }) => kept).map(({ purse, yes, ...kept }) => kept)]);
  assert.ok(told.length && w.asked.length && w.came.length); for (const pen of [PEN, ANOTHER]) { assert.ok(!all.includes(pen.key)); assert.ok(!all.toUpperCase().includes(pen.purse)); assert.ok(!all.includes(pen.key.slice(4, 40))); } assert.ok(!all.includes('"sig"') && !all.includes(yes.sig.slice(0, 20)));
}, { model: { ...no, next: tell('next'), pick: tell('pick'), treat: tell('treat') } }); });
test("what a trip takes of the month's calls", () => world(async w => {
  await w.ask(look); await w.back(); assert.equal(sent(w).length, 4, 'looking: the weather and three pages'); await w.ask(tap); assert.equal(sent(w).length, 5, 'a yes'); await w.ask(off); assert.equal(sent(w).length, 8, 'setting off, the weather again, and the order'); await w.ask(table()); assert.equal(sent(w).length, 10, 'a table is a yes and a booking'); await w.ask(stop); assert.equal(sent(w).length, 12);
}));
test('everything the contract says it can write is something it does write', () => { const { says } = JSON.parse(readFileSync(new URL('../shared/runner.json', import.meta.url))), rules = JSON.parse(readFileSync(new URL('../.swytchcode/integrations/policies.json', import.meta.url))).policies.map(p => p.action.message);
  const ours = ['../server/yes.mjs', '../server/street.mjs', '../server/backend.mjs', '../server/desk.mjs'].map(f => readFileSync(new URL(f, import.meta.url), 'utf8')).join(); for (const why of says.why) assert.ok(rules.includes(why) || ours.includes(why), why);
  for (const { id, action } of JSON.parse(readFileSync(new URL('../.swytchcode/integrations/policies.json', import.meta.url))).policies) if (id.startsWith('r9-')) assert.ok(says.why.includes(action.message), id);
});
