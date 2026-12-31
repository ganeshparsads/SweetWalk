// How much of Swytchcode's plan is used, and by what. Practice and tricks get at most 3,000 calls a day and 40,000 a month, counted where neither a restart nor a deploy forgets it. And what happens when the month's calls are used up.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { createDisk } from '../server/disk.mjs';
import { NO_ORDERS, NO_TABLES, createDesk } from '../server/desk.mjs';
import { ALLOWED, COSTS, EACH, FOR_WALKS, KEPT, MONTH, MOST, SHARES, TRICKS as ALL, WARNS, WEB, createRoom } from '../server/room.mjs';
import { MEANING } from '../gate/attempt.mjs';
import { OFTEN, monthly } from '../gate/report.mjs';
import { CENTS, COOKIE } from '../server/attacks.mjs';
import { kept, soon } from './kept.mjs';
import { createPen } from './pen.mjs';
import { createPhone } from './phone.mjs';
import { PRACTICE, crowd, door, id, play, trick } from './play.mjs';
import { KEY, NOON, TRIP, go, world } from './world.mjs';

const DAY = 86_400_000, TODAY = '2026-12-23', PEN = createPen('room'), place = { name: 'Lucky Fold', site: 'https://luckyfold.example/', area: '33.45,-112.07' };
/** The four asks of a practice walk, without anything around them. */
const walk = (trip = id()) => { const look = { v: 1, do: 'go', trip, place, items: [] }, yes = (cents = CENTS) => ({ ...look, yes: PEN.yes({ at: NOON, to: 'order', trip, shop: 'luckyfold.example', items: [COOKIE], cents }) }), table = { ...look, yes: PEN.yes({ at: NOON, to: 'book', trip, shop: 'luckyfold.example', what: 'a table', starts: '2026-12-23T21:00:00Z', party: 2, cents: 0 }) }; return { look, yes, table, off: { v: 1, do: 'off', trip }, stop: { v: 1, do: 'stop', trip } }; };
const roomy = (body, options) => { const disk = createDisk(), clock = { at: NOON }, open = () => createRoom({ storage: disk, now: () => clock.at, ...options }); try { return body({ disk, clock, open, room: open() }); } finally { disk.close(); } };

test('what each step counts for is never less than what it really uses', () => world(async w => {
  // A model that wants to read every page there is, so a look is as expensive as it can be.
  const sent = () => w.shop.seen.filter(s => !s.key.startsWith('POST /facts/')).length, counted = () => w.disk.db.prepare('SELECT sum(used) AS n, sum(max(used, held)) AS held FROM guests').get(), ask = door(w), trip = id(), look = go({ trip, items: [], want: COOKIE, place }); let before = 0; const seen = [];
  const step = async (what, most, say) => { await ask(say); await w.runner.trips.get(trip)?.work; const n = sent() - before; before += n; assert.ok(n <= most, `${what}: ${n} calls, and it counts for ${most}`); seen.push([what, n]); assert.ok(counted().n >= before, `${what}: ${counted().n} counted, ${before} used`); assert.ok(counted().held >= counted().n); };
  await step('look', COSTS.look, look); const starts = (await ask({ v: 1, do: 'news', trip })).booking?.times?.[0] ?? '2026-12-23T21:00:00Z';
  await step('yes', COSTS.yes, w.say({ ...look, items: [COOKIE] })); await step('off', COSTS.off, { v: 1, do: 'off', trip }); await step('table', COSTS.table, PEN.book({ ...look, purse: PEN.purse }, { starts }, NOON)); await step('stop', COSTS.stop + 1, { v: 1, do: 'stop', trip });   // and giving the table back is in what a table costs
  assert.ok(seen.every(([, n]) => n > 0), JSON.stringify(seen)); assert.equal(w.orders().length, 1); assert.equal(w.bookings().length, 1);
}, { model: { treat: async () => null, pick: async () => null, next: async ({ pages }) => { const url = [...String(pages).matchAll(/https:\/\/luckyfold\.example\/\w+/g)].map(m => m[0]).at(-1); return url ? { tool: 'detour.page.read', args: { url } } : null; } } }));
test('the limits are the ones that were decided, and all of them are for a plan with a million calls a month', () => {
  assert.equal(MONTH, 1_000_000); assert.deepEqual([MOST, EACH, ALL], [{ day: 3000, month: 40_000 }, { walk: 25, trick: 100 }, 5000]); assert.deepEqual([WEB.each, WEB.tricks], [100, 5000]); assert.deepEqual([SHARES.sites, OFTEN, KEPT, WARNS], [24_500, 1000, 1000, 50_000]);
  // Of what practice and tricks have, walks keep two fifths, as they always did.
  assert.deepEqual([FOR_WALKS.day / MOST.day, FOR_WALKS.month / MOST.month], [0.4, 0.4]);
});
test('three thousand a day, and tricks leave enough of it for whoever wants to walk', () => roomy(({ room }) => {
  let live = 0, all = 0; for (; all < 1000; all++) { const { plays, live: is } = room.trick(id(), `phone ${all}`); assert.ok(plays); if (!is) break; live++; } assert.equal(live, 600, 'three calls each, and 1,200 are for walks'); assert.equal(room.used().day, 1800);
  let walks = 0; while (room.step(walk().look, `walker ${walks}`)) walks++; assert.equal(walks, 120); assert.ok(room.used().day <= MOST.day); assert.equal(room.walks('somebody new'), false); assert.deepEqual(room.trick(id(), 'somebody new'), { plays: true, live: false }, 'a trick is as good without a call');
}));
test('forty thousand a month, through every restart, and the next month is a new one', () => roomy(({ disk, clock, open }) => {
  const from = NOON, fill = room => { for (let n = 0; room.step(walk().look, `${clock.at} ${n}`); n++); return room.used(); }; clock.at = Date.parse('2027-01-02T12:00:00Z'); for (const [day, month] of [...Array.from({ length: 13 }, (_, n) => [3000, 3000 * (n + 1)]), [1000, 40_000], [0, 40_000]]) { assert.deepEqual(fill(open()), { day, month }); assert.deepEqual(open().used(), { day, month }, 'and somebody who starts again knows it'); clock.at += DAY; }
  assert.equal(open().trick(id(), 'x').live, false); clock.at = Date.parse('2027-01-31T23:59:00Z'); assert.equal(open().walks('x'), false); clock.at += 60_000; assert.deepEqual(open().used(), { day: 0, month: 0 }); assert.equal(open().walks('x'), true); assert.deepEqual(disk.db.prepare('SELECT * FROM used_calls').all(), []); assert.ok(from);
}));
test('one phone walks 25 times a day and plays a hundred tricks, and everybody together five thousand', () => roomy(({ disk, room, clock }) => {
  for (let n = 0; n < EACH.walk; n++) assert.ok(room.step(walk().look, 'a phone')); assert.equal(room.walks('a phone'), false); assert.equal(room.step(walk().look, 'a phone'), false); assert.equal(room.walks('another'), true);
  for (let n = 0; n < EACH.trick; n++) assert.ok(room.trick(id(), 'a phone').plays); assert.deepEqual(room.trick(id(), 'a phone'), { plays: false, live: false }); disk.db.exec(crowd(ALL - EACH.trick - 3, { day: TODAY })); for (let n = 0; n < 3; n++) assert.ok(room.trick(id(), `phone ${n}`).plays, `${n}`); assert.equal(room.trick(id(), 'the last').plays, false);
  clock.at += DAY; assert.ok(room.trick(id(), 'a phone').plays); assert.ok(room.step(walk().look, 'a phone'));
}));
test("nobody who began is stopped halfway, a trip that's asked about twice counts once, and one that's called off gives back what's left", () => roomy(({ room }) => {
  const one = walk(), left = n => { while (room.used().day + 10 <= MOST.day - n) room.step(walk().look, `${Math.random()}`); }; assert.ok(room.step(one.look, 'a phone')); assert.ok(room.step(one.look, 'a phone')); assert.equal(room.used().day, 10); left(0); assert.equal(room.used().day, 3000);
  for (const say of [one.look, one.yes(), one.off, one.off, one.stop]) assert.ok(room.step(say, 'a phone'), say.do); assert.equal(room.used().day, 3000, 'and all of it was in what was kept for it');
  const two = walk(); assert.equal(room.step(two.look, 'late'), false); assert.ok(room.step(two.off, 'late'), 'leaving is never refused'); assert.ok(room.step(two.stop, 'late')); assert.equal(room.used().day, 3000);
}));
test('a price that changed takes another yes, and there has to be room for that too', () => roomy(({ room }) => {
  const one = walk(); room.step(one.look, 'a'); for (let n = 0; n < 299; n++) room.step(walk().look, `${n}`); assert.equal(room.used().day, 3000); assert.ok(room.step(one.yes(), 'a')); assert.ok(room.step(one.off, 'a')); assert.equal(room.step(one.yes(200), 'a'), false, 'a yes after leaving orders again'); assert.equal(room.used().day, 3000);
}));
test('a store from before the limits were raised is taken over as it is: nothing in it is reset, and whoever was in the middle goes on', () => {
  // The tables as the server before this one made them, with a day on which everything it allowed was used up.
  const disk = createDisk(), clock = { at: NOON }, rows = name => disk.db.prepare(`SELECT * FROM ${name}`).all().map(r => ({ ...r })), print = s => createHash('sha256').update(`room ${s}`).digest('hex').slice(0, 24), one = walk(); try {
    for (const table of ['used_calls (day TEXT PRIMARY KEY, calls INTEGER)', 'guests (trip TEXT PRIMARY KEY, day TEXT, phone TEXT, kind TEXT, used INTEGER, held INTEGER, place TEXT, yes TEXT, gone INTEGER)', 'salts (day TEXT PRIMARY KEY, salt TEXT)', 'month_calls (month TEXT, use TEXT, calls INTEGER, PRIMARY KEY (month, use))']) disk.db.exec(`CREATE TABLE ${table}`);
    disk.db.exec(`INSERT INTO used_calls VALUES ('2026-12-21', 100), ('2026-12-22', 80), ('2026-12-22 web', 20); INSERT INTO salts VALUES ('${TODAY}', 'a salt'); INSERT INTO month_calls VALUES ('2026-12', 'walks', 500), ('2026-12', 'sites', 150), ('2026-12', 'mail', 7), ('2026-12', 'month-nearly-over', 0)`);
    const put = disk.db.prepare('INSERT INTO guests VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)'); put.run(print(one.look.trip), TODAY, print('a phone'), 'walk', 5, 10, print(JSON.stringify(place)), '', 0); for (let n = 1; n < 5; n++) put.run(print(`walk ${n}`), TODAY, print('a phone'), 'walk', 5, 10, '', '', 0); for (let n = 0; n < 30; n++) put.run(print(`trick ${n}`), TODAY, print('a phone'), 'trick', 0, n < 16 ? 3 : 0, '', '', 0);
    const tables = ['guests', 'used_calls', 'salts', 'month_calls'], shape = () => disk.db.prepare("SELECT name, sql FROM sqlite_master WHERE type = 'table' ORDER BY name").all().map(r => ({ ...r })), [before, made] = [tables.map(rows), shape()];
    const room = createRoom({ storage: disk, now: () => clock.at }); assert.deepEqual([tables.map(rows), shape()], [before, made], 'opening it changes nothing, and it needs no other table'); assert.deepEqual(room.used(), { day: 98, month: 298 }); assert.deepEqual(room.month(), { practice: 298, sites: 150, mail: 7, walks: 500, all: 955 }); assert.deepEqual(tables.map(rows), before);
    // The old one had stopped at 950 in the month, at five walks and at thirty tricks. All of that still counts, and now there's room for more.
    assert.ok(room.begins()); assert.ok(room.step(one.yes(), 'a phone')); assert.equal(room.used().day, 98, 'the one that had begun goes on in the room that was kept for it'); let walks = 5; while (room.step(walk().look, 'a phone')) walks++; assert.equal(walks, EACH.walk); let tricks = 30; while (room.trick(id(), 'a phone').plays) tricks++; assert.equal(tricks, EACH.trick);
    clock.at += DAY; assert.equal(room.used().day, 0); assert.equal(room.used().month, 298 + 200 + 210, 'and the next day all of it is in the sums');
  } finally { disk.close(); }
});
test("asking on after they've had enough costs nobody anything: it never goes through everything that a day has left behind", () => roomy(({ disk, clock }) => {
  const asked = [], heard = { ...disk, sql: { exec: (q, ...v) => { asked.push([q, v]); return disk.sql.exec(q, ...v); } } }, room = createRoom({ storage: heard, now: () => clock.at }), visitor = 'somebody'; for (let n = 0; n < WEB.each; n++) room.trick(id(), visitor, 'web');
  asked.length = 0; assert.equal(room.trick(id(), visitor, 'web').plays, false); const how = asked.flatMap(([q, v]) => /guests/.test(q) ? disk.db.prepare(`EXPLAIN QUERY PLAN ${q}`).all(...v).map(r => r.detail) : []); assert.ok(how.some(d => /SEARCH guests/.test(d))); assert.deepEqual(how.filter(d => /SCAN guests/.test(d)), []);
}));
test('it knows which phone and which trip only as fingerprints, and only until midnight', () => roomy(({ disk, clock, room }) => {
  const phone = 'DECAFBAD-0000-4000-8000-00000000CAFE', one = walk(TRIP); assert.equal(room.tidy(), null); room.step(one.yes(), phone); room.trick(id(), phone); const rows = () => disk.db.prepare('SELECT * FROM guests').all(), text = JSON.stringify(rows()); for (const s of [phone, TRIP, 'luckyfold', '33.45', '112', PEN.key, COOKIE]) assert.ok(!text.toLowerCase().includes(s.toLowerCase()), s);
  assert.equal(room.tidy(), Date.parse('2026-12-24T00:00:00Z')); clock.at = Date.parse('2026-12-24T00:00:00Z'); assert.equal(room.tidy(), Date.parse('2027-01-01T00:00:00Z')); assert.deepEqual(rows(), []); assert.deepEqual(disk.db.prepare('SELECT * FROM used_calls').all().map(r => ({ ...r })), [{ day: '2026-12-23', calls: 13 }]);
  clock.at = Date.parse('2027-01-01T00:00:00Z'); assert.equal(room.tidy(), null);
}));
test('where no call goes out nothing is used up, and one phone still has its limits', () => roomy(({ room }) => {
  for (let n = 0; n < 30; n++) assert.ok(room.step(walk().look, `phone ${n}`)); assert.equal(room.walks('another'), true); assert.deepEqual(room.trick(id(), 'x'), { plays: true, live: false }); for (let n = 0; n < EACH.walk; n++) room.step(walk().look, 'a phone'); assert.equal(room.walks('a phone'), false);
}, { free: true }));
test('visitors in a browser have tricks of their own and half of the calls that tricks may use, and phones have all of theirs whatever visitors do', () => {
  const visit = (room, n) => room.trick(id(), `visitor ${n}`, 'web'), phone = (room, n) => room.trick(id(), `phone ${n}`);
  roomy(({ disk, room, clock, open }) => {
    for (let n = 0; n < WEB.each; n++) assert.ok(visit(room, 'one').plays, `${n}`); assert.deepEqual(visit(open(), 'one'), { plays: false, live: false }, 'a hundred for one of them, also after a restart');
    let all = WEB.each; for (; all < 400; all++) assert.ok(visit(room, all).plays); assert.equal(room.used(true).day, 900, 'nine hundred calls, and no more of them'); assert.equal(room.used().day, 900); disk.db.exec(crowd(WEB.tricks - all - 3, { day: TODAY, kind: 'web' })); all = WEB.tricks - 3; while (visit(open(), all).plays) all++; assert.equal(all, 5000); assert.equal(room.used(true).day, 900);
    // A flood of them changes nothing for phones: every one of their tricks is still there, and as many live ones as visitors had.
    let live = 0; const plays = n => { const r = phone(room, n); assert.ok(r.plays, `${n}`); live += r.live; }; for (let n = 0; n < 400; n++) plays(n); assert.equal(live, 300); disk.db.exec(crowd(ALL - 403, { day: TODAY })); for (const n of ['one', 'two', 'three']) plays(n); assert.equal(live, 300); assert.equal(phone(room, 'late').plays, false); let walks = 0; while (room.step(walk().look, `walker ${walks}`)) walks++; assert.equal(walks, 120, 'nor for whoever wants to walk');
    clock.at += DAY; assert.equal(visit(open(), 'one').plays, true);
  });
  // The other way round phones may use all of it.
  roomy(({ room }) => { let live = 0; for (let n = 0; n < 700; n++) live += phone(room, n).live; assert.equal(live, 600); assert.deepEqual(visit(room, 'one'), { plays: true, live: false }); });
  // And in a month half of what tricks may use, however many days they come.
  roomy(({ clock, open }) => { clock.at = Date.parse('2027-01-02T12:00:00Z'); let calls = 0; for (let day = 0; day < 15; day++, clock.at += DAY) for (let n = 0; n < 310; n++) calls += visit(open(), n).live ? 3 : 0; assert.equal(calls, 12_000); assert.deepEqual([WEB.day, WEB.month], [900, 12_000]); assert.equal(open().used(true).month, 12_000); assert.equal(phone(open(), 'one').live, true); clock.at = Date.parse('2027-02-01T00:00:00Z'); assert.equal(visit(open(), 'one').live, true); });
  roomy(({ room }) => { for (let n = 0; n < WEB.each; n++) assert.ok(visit(room, 'one').plays); assert.equal(visit(room, 'one').plays, false, 'on a computer where no call goes out as well'); }, { free: true });
});
test('a visitor is only known by a fingerprint of where they come from, and by midnight nobody can make that one again', () => roomy(({ disk, clock, open, room }) => {
  const HERE = '203.0.113.77', rows = name => disk.db.prepare(`SELECT * FROM ${name}`).all(), one = room.visitor(HERE); assert.match(one, /^[\da-f]{64}$/); assert.equal(open().visitor(HERE), one, 'the same one all day, also after a restart'); assert.notEqual(room.visitor('203.0.113.78'), one);
  // At home one connection has more addresses than there are tricks, so it's the network that counts there.
  const six = room.visitor('2001:db8:1:2::1'); assert.equal(room.visitor('2001:0DB8:1:2:ffff:1:2:3'), six); assert.notEqual(room.visitor('2001:db8:1:3::1'), six); for (const none of ['', 'somewhere', undefined]) assert.throws(() => room.visitor(none), `${none}`);
  room.trick(id(), one, 'web'); room.trick(id(), six, 'web'); const text = () => JSON.stringify([rows('guests'), rows('used_calls'), rows('salts')]); for (const s of [HERE, '203.0', '2001:', 'db8:', '20010db8', one, six]) assert.ok(!text().toLowerCase().includes(s), s); const [{ salt }] = rows('salts'); assert.match(salt, /^[\da-f]{64}$/);
  assert.equal(room.tidy(), Date.parse('2026-12-24T00:00:00Z')); clock.at = Date.parse('2026-12-24T00:00:00Z'); room.tidy(); assert.deepEqual([rows('guests'), rows('salts')], [[], []], 'by itself, with nobody asking'); assert.ok(!text().includes(salt)); assert.notEqual(room.visitor(HERE), one); assert.notEqual(rows('salts')[0].salt, salt);
  assert.deepEqual(rows('used_calls').map(r => ({ ...r })), [{ day: '2026-12-23 web', calls: 6 }], 'only the sum stays, until the month is over');
}));
test("somebody's real walk is neither counted nor turned away, however much others have played", () => {
  const disk = createDisk(); try {
    const desk = createDesk({ storage: disk, key: KEY, now: () => NOON }), real = go({ trip: id(), place: { ...place, name: 'The Kettle', site: 'https://thekettle.test/' } }); disk.db.exec(`INSERT INTO used_calls VALUES ('2026-12-01', ${MOST.month})`);
    assert.equal(desk.turnsAway(go({ trip: id(), place }), 'x').state, 'back', 'practice is'); for (const say of [real, { v: 1, do: 'off', trip: real.trip }, { v: 1, do: 'news', trip: real.trip }, { v: 1, do: 'stop', trip: real.trip }, { v: 1, do: 'rules' }, go({ trip: id(), place: { name: 'Lucky Fold' } })]) assert.equal(desk.turnsAway(say, 'x'), null, JSON.stringify(say)); assert.equal(disk.db.prepare('SELECT count(*) AS n FROM guests').get().n, 0);
    // And a count that can't be read is no room at all.
    disk.db.exec('DROP TABLE guests'); const enough = [PRACTICE, trick({ trick: 'candle' }, { at: NOON })].map(say => desk.turnsAway(say, 'x').state); assert.ok(enough.every(s => ['closed', 'enough'].includes(s)), String(enough)); assert.equal(desk.turnsAway(real, 'x'), null);
  } finally { disk.close(); }
});

const REAL = { name: 'Slow Pour', site: 'https://slowpour.test/', area: '33.45,-112.07' }, USED = (disk, calls, use = 'walks', month = '2026-12') => disk.db.prepare('INSERT OR REPLACE INTO month_calls VALUES (?, ?, ?)').run(month, use, calls), sums = disk => Object.fromEntries(disk.db.prepare('SELECT use, calls FROM month_calls WHERE calls > 0').all().map(r => [r.use, r.calls]));
/** A desk of its own, with the asks of a real walk. */
const desked = async (body, options) => { const disk = createDisk(), clock = { at: NOON }, sent = []; try { return await body({ disk, clock, sent, desk: createDesk({ storage: disk, key: KEY, now: () => clock.at, send: async m => { sent.push(m); }, ...options }) }); } finally { disk.close(); } };
const real = (trip = id(), at = NOON) => { const look = go({ trip, place: REAL, items: [] }), shop = 'slowpour.test'; return { look, order: PEN.order({ ...look, purse: PEN.purse, items: ['a flat white'] }, 450, at), table: PEN.book({ ...look, purse: PEN.purse }, { starts: '2026-12-23T21:00:00Z' }, at), off: { v: 1, do: 'off', trip }, stop: { v: 1, do: 'stop', trip }, news: { v: 1, do: 'news', trip }, shop }; };

test('every use of the plan has a share, together they are the whole month, and each has something that keeps it there', () => {
  assert.equal(Object.values(SHARES).reduce((sum, n) => sum + n, 0), MONTH); assert.equal(SHARES.practice, MOST.month);
  // The websites' share is what their own rules let through in the longest month there is, by the numbers those rules have: four weeks, and three days more.
  const most = id => { const { max, window } = JSON.parse(readFileSync(new URL('../.swytchcode/integrations/policies.json', import.meta.url))).policies.find(p => p.id === id).when; return [max, window]; }; const [day, week] = [most('r4-cards-few-a-day'), most('r4-cards-few-a-month')]; assert.deepEqual([day[1], week[1]], ['24h', '7d']); assert.deepEqual([day[0], week[0]], [1500, 5000]); assert.equal(SHARES.sites, 4 * week[0] + Math.min(3 * day[0], week[0]));
  assert.equal(SHARES.mail, OFTEN + 31, 'a few at once, and then one a day'); assert.ok(SHARES.walks > KEPT && KEPT >= 5 * 200, 'two hundred who have said yes can still finish'); assert.ok(SHARES.walks > 0.9 * MONTH, 'and nearly all of the plan is for real walks');
  // What the owner reads about it has the real numbers.
  assert.ok(MEANING['month-nearly-over'].startsWith('50,000 calls at Swytchcode are used this month. ') && MEANING['month-nearly-over'].includes('The plan has 1,000,000. At 999,000 ')); assert.ok(MEANING['month-used-up'].startsWith('999,000 of the 1,000,000 calls ') && MEANING['month-used-up'].includes('The last 1,000 ')); assert.deepEqual([WARNS, MONTH, MONTH - KEPT, KEPT], [50_000, 1_000_000, 999_000, 1000]);
  for (const [rule, says] of [['r4-cards-few-a-day', '1,500 times a day'], ['r4-cards-few-a-month', '5,000 times in seven days']]) assert.ok(MEANING[rule].includes(says), rule);
  // It comes at about three quarters of what we allow ourselves, and long before the plan's own end.
  assert.equal(ALLOWED, SHARES.practice + SHARES.sites + SHARES.mail); assert.equal(Math.round(20 * WARNS / ALLOWED), 15); assert.ok(WARNS < MONTH / 10);
  // An email shows 200 characters of it, so with the longest numbers there are it still has to fit.
  assert.ok(monthly({ all: MONTH, practice: SHARES.practice, sites: SHARES.sites, mail: SHARES.mail, walks: SHARES.walks }).length <= 200);
});
test("the calls of real walks are counted as they go out, and only a trip that a phone has asked about counts, never for more than a trip can take", () => desked(async ({ disk, desk }) => {
  const mine = real(), say = trip => desk.ask('spent', JSON.stringify({ trip })); assert.deepEqual(say(mine.look.trip), { ok: false }, 'nobody has asked about that one'); await desk.handle(mine.look, async () => { for (let n = 0; n < 4; n++) say(mine.look.trip); }); assert.deepEqual(sums(disk), { walks: 4 });
  for (let n = 0; n < 500; n++) say(mine.look.trip); assert.deepEqual(sums(disk), { walks: 21 }, "so whoever gets hold of the container can't end the month for everybody"); for (const odd of [null, 7, {}, '']) assert.deepEqual(say(odd), { ok: false });
  // Practice has been counted before it began, and isn't counted twice.
  const play = go({ trip: id(), place }); assert.equal(desk.turnsAway(play, 'x'), null); await desk.handle(play, async () => say(play.trip)); assert.deepEqual(sums(disk), { walks: 21 }); assert.deepEqual(desk.read({}).month, { practice: 10, sites: 0, mail: 0, walks: 21, all: 31 });
  // Places' websites are one call for all of them, and none when a rule said no or nobody got through. An email is one.
  for (const [said, n] of [[{ ok: true, cards: [null] }, 1], [{ ok: false }, 1], [{ ok: false, limit: true }, 1], [null, 1], [{ ok: true, cards: [] }, 2]]) { assert.equal(await desk.reads(async () => said), said); assert.equal(sums(disk).sites, n); }
  desk.note({ what: 'An order', rule: 'r3-order-cap', input: {} }); await desk.wake(); assert.equal(sums(disk).mail, 1);
  assert.doesNotMatch(JSON.stringify([disk.db.prepare('SELECT * FROM month_calls').all()]), /slow|33\.45|[\dA-F]{8}-/i, 'only sums');
}));
test('on a real walk the witness counts what nothing stopped', () => world(async w => {
  const trip = id(), sent = () => w.asked.filter(a => a.sent).length, look = go({ trip, items: [], place: { name: 'Heron Park', area: '45.52,-122.68' } }); await w.ask(look); await w.back(trip); await new Promise(ok => setTimeout(ok, 20));
  assert.ok(sent() > 0); assert.deepEqual(sums(w.disk), { walks: sent() }); const n = sent(); w.sky.is = 'storm'; await w.ask({ ...look, trip: id() }); await w.back(); assert.ok(w.asked.length >= n);
}));
test("when the month's calls are used up nobody can begin, and it says so in plain words, right away and with nobody woken", () => desked(async ({ disk, clock, desk }) => {
  const mine = real(), before = real(), hears = say => desk.turnsAway(say, 'x'); await desk.handle(before.order, async () => {}); USED(disk, MONTH - KEPT - 1); for (const say of [mine.look, mine.order, mine.table]) assert.equal(hears(say), null, 'one is left'); USED(disk, MONTH - KEPT);
  const at = '2026-12-23T20:00:00Z', line = (did, why) => [{ at, did, ok: false, rule: 'month-used-up', why }], none = { state: 'none', items: [], cents: 0 }, back = { trip: mine.look.trip, state: 'back', tips: [] }; assert.deepEqual([NO_ORDERS, NO_TABLES], ['Ordering is off until next month', 'Booking is off until next month']);
  const said = { look: { ...back, errands: line('Ask Swytchcode', NO_ORDERS), order: none }, order: { ...back, errands: line('Order a flat white for $4.50', NO_ORDERS), order: { state: 'refused', items: ['a flat white'], cents: 450 } }, table: { ...back, errands: line('Hold a table for 2', NO_TABLES), order: none, booking: { state: 'refused', what: 'a table', starts: '2026-12-23T21:00:00Z', party: 2, times: [] } } };
  for (const what of Object.keys(said)) assert.deepEqual(hears(mine[what]), said[what], what);
  // The app has both in Spanish as well, and the two that say it's enough for today. None of them says how many there were, because that can change.
  const spanish = readFileSync(new URL('../ios/SweetWalkKit/Sources/SweetWalkCore/Spanish.swift', import.meta.url), 'utf8'); for (const [en, es] of [[NO_ORDERS, 'No se puede pedir hasta el próximo mes'], [NO_TABLES, 'No se puede reservar hasta el próximo mes'], ["That's all the practice there is for today.", 'Eso es toda la práctica por hoy.'], ["That's all the tricks there are for today. Come back tomorrow.", 'Esos son todos los trucos por hoy. Vuelve mañana.']]) { assert.ok(spanish.includes(`"${en}": "${es}"`), en); assert.doesNotMatch(en + es, /\d/); }
  // It's what both sides agreed on, field by field.
  const shape = o => Array.isArray(o) ? o.slice(0, 1).map(shape) : o && typeof o === 'object' ? Object.fromEntries(Object.keys(o).sort().map(k => [k, k === 'times' ? [] : shape(o[k])])) : typeof o, agreed = JSON.parse(readFileSync(new URL('../shared/runner.json', import.meta.url))).news.filter(n => n.errands.some(e => e.rule === 'month-used-up')); assert.deepEqual(new Set(Object.values(said).map(n => JSON.stringify(shape(n)))), new Set(agreed.map(n => JSON.stringify(shape(n)))));
  // Whoever has said yes goes all the way, calling off always works, and nobody is told a story about an order that's there.
  for (const say of [before.look, before.order, before.off, before.stop, before.news, mine.off, mine.stop, mine.news]) assert.equal(hears(say), null, say.do); assert.equal(hears({ v: 1, do: 'practice' }).state, 'closed'); assert.equal(hears(go({ trip: id(), place })).state, 'back', 'practice stops as well');
  let woken = 0; assert.deepEqual(await desk.reads(async () => { woken++; }), { ok: false, limit: true }); assert.equal(woken, 0, 'and no website is read');
  // A yes that isn't one is read as nothing more than a look.
  assert.deepEqual(hears({ ...mine.order, yes: { ...mine.order.yes, say: '{"to":"order"}' } }), said.look);
  clock.at = Date.parse('2027-01-01T00:00:00Z'); assert.equal(hears(mine.look), null, 'the next month is a new one'); assert.equal(desk.read({}).month.all, 0);
  // When it can't be counted, a real walk goes on.
  clock.at = NOON; USED(disk, MONTH); assert.ok(hears(mine.look)); disk.db.exec('DROP TABLE month_calls'); assert.equal(hears(mine.look), null);
}));
test("a real walk has what the others don't use, and they never get into what's kept for it", () => roomy(({ disk, room, open }) => {
  USED(disk, SHARES.sites, 'sites'); USED(disk, SHARES.mail, 'mail'); disk.db.exec(`INSERT INTO used_calls VALUES ('2026-12-01', ${MOST.month})`); assert.equal(room.walks('x'), false); assert.ok(room.begins(), 'with everybody else at their limit'); assert.equal(MONTH - room.month().all, SHARES.walks);
  disk.db.exec('DELETE FROM used_calls'); USED(disk, MONTH - KEPT - SHARES.sites - SHARES.mail - 10); assert.ok(room.walks('x'), 'ten are left for a practice walk'); assert.ok(room.step(walk().look, 'x')); assert.equal(room.begins(), false); assert.equal(room.walks('y'), false); assert.equal(open().trick(id(), 'y').live, false);
}));
test('the owner hears once at three quarters of what we allow ourselves and once when it is over, and can always look how it stands', () => desked(async ({ disk, clock, sent, desk }) => {
  const rules = () => desk.read({}).lines.map(l => l.rule); USED(disk, WARNS - 1); await desk.wake(); assert.deepEqual(rules(), []); USED(disk, WARNS); await desk.wake(); await desk.wake(); assert.deepEqual(rules(), ['month-nearly-over']); assert.equal(sent.length, 0, 'within the hour'); clock.at += 3600_000; await desk.wake();
  assert.equal(sent.length, 1); assert.equal(sent[0].subject, 'Sweet Walk noticed something worth a look'); assert.match(sent[0].text, /WORTH A LOOK: This month's calls at Swytchcode\n  What it is: month-nearly-over, 50,000 calls at Swytchcode are used this month\.[^]*What we know: Of this month's 1,000,000 calls at Swytchcode 50,000 are used: 50,000 for real walks, 0 for practice and tricks, 0 for reading places' websites and 0 for emails\./);
  USED(disk, MONTH - KEPT); clock.at += 120_000; await desk.wake(); await desk.wake(); assert.equal(sent.length, 2, 'at once'); assert.deepEqual(rules(), ['month-nearly-over', 'month-used-up']); assert.equal(sent[1].subject, 'Sweet Walk noticed something serious');
  // The next month begins with nothing, and hears of it again.
  clock.at = Date.parse('2027-01-20T12:00:00Z'); USED(disk, WARNS, 'walks', '2027-01'); await desk.wake(); assert.equal(rules().filter(r => r === 'month-nearly-over').length, 2);
  // And nobody in the container can say that it's so.
  desk.ask('note', JSON.stringify({ tool: 'detour.order.place', rules: ['month-used-up'], input: {} })); assert.equal(rules().at(-1), 'unknown-rule');
}));
test('where no call goes out the month is never used up', () => desked(async ({ disk, desk }) => { USED(disk, MONTH); assert.equal(desk.turnsAway(real().look, 'x'), null); await desk.wake(); assert.deepEqual([desk.read({}).lines, desk.read({}).month], [[], null]); }, { free: true }));

test("in the whole system a real walk's calls reach the count, and when they're used up nobody wakes the helper", () => kept(async c => {
  const month = new Date().toISOString().slice(0, 7), somewhere = trip => go({ ...soon(), trip, items: [], place: { name: 'Heron Park', area: soon().place.area } }), one = id(); await c.ask(somewhere(one)); await c.back(one); const count = () => c.rows('runner', "SELECT calls FROM month_calls WHERE use = 'walks'")[0]?.calls ?? 0;
  for (let n = 0; n < 100 && count() < c.asked.length; n++) await new Promise(ok => setTimeout(ok, 20)); assert.ok(c.asked.length > 0); assert.equal(count(), c.asked.length);
  c.rows('runner', `UPDATE month_calls SET calls = ${MONTH}`); const [asked, starts] = [c.asked.length, c.starts()]; await c.sleep(); const said = await c.ask(somewhere(id())); assert.deepEqual([said.state, said.errands[0].why, c.asked.length, c.starts()], ['back', NO_ORDERS, asked, starts]); assert.ok(month);
}));

test('behind every limit is a friendly answer, and nobody is called: the helper sleeps, and neither Swytchcode nor Square hears of it', () => kept(async c => {
  const day = new Date().toISOString().slice(0, 10), quiet = async (say, state) => { const r = await c.ask(say); assert.equal(r.state, state); assert.deepEqual([c.starts(), c.asked, c.s.seen], [0, [], []]); return r; };
  await c.ask({ v: 1, do: 'choose' }); await quiet({ v: 1, do: 'pay', trip: TRIP }, 'none'); c.rows('runner', `INSERT INTO used_calls VALUES ('${day.slice(0, 7)}-00', ${MOST.month})`); const r = await quiet(PRACTICE, 'enough'); assert.ok(r.tricks.length >= 8, 'the tricks are still there'); await quiet(go({ ...soon(), trip: id() }), 'back');
  c.rows('runner', crowd(ALL, { day })); const t = trick({ trick: 'candle' }); assert.deepEqual(await quiet(t, 'enough'), { trip: t.trip, state: 'enough', page: '', had: [], tried: [], live: false });
}, { till: true }));
test("while there's room a trick is judged at Swytchcode too, and then it says that it no longer is", () => kept(async c => {
  const ask = createPhone({ url: '', key: c.env.RUNNER_KEY, phone: id() }), say = async s => { const { id, bytes } = ask.sealed(s), r = await c.knock(bytes); return ask.opened(Buffer.from(await r.arrayBuffer()), id); }, first = await play(say, trick({ trick: 'candle' })); assert.deepEqual([first.state, first.live, first.tried[0].rules[0].id], ['done', true, 'r2-on-the-sign']); assert.deepEqual(c.asked, ['detour.yes.give', 'detour.weather.check', 'detour.walk.start', 'detour.order.place']);
  assert.deepEqual([c.orders(), c.bookings(), c.s.seen], [[], [], []]); c.rows('runner', `INSERT INTO used_calls VALUES ('${new Date().toISOString().slice(0, 7)}-00', ${MOST.month})`); const n = c.asked.length, next = await play(say, trick({ trick: 'candle' })); assert.deepEqual([next.state, next.live, next.tried], ['done', false, first.tried]); assert.equal(c.asked.length, n, 'nobody was asked there');
}, { till: true }));
