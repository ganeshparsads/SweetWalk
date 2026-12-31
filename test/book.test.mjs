// The order book and the log on this computer, with its memory and with a file under them. What they have to get right is in book.mjs.
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, rmSync, statSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test, { describe } from 'node:test';
import { newKey } from '../answers/server.mjs';
import { start } from '../dev.mjs';
import { createBackend } from '../server/backend.mjs';
import { LIMITS, WHY } from '../server/book.mjs';
import { createDisk } from '../server/disk.mjs';
import { linked } from '../server/link.mjs';
import { CASES, desk } from './book.mjs';
import { createPhone } from './phone.mjs';
import { listen } from './project.mjs';
import { SAMPLES } from './samples.mjs';
import { PEN, TRIP, go } from './world.mjs';

const { policies } = JSON.parse(readFileSync(new URL('../.swytchcode/integrations/policies.json', import.meta.url), 'utf8'));
const DISKS = { memory: () => () => createDisk(), 'a file': t => { const dir = mkdtempSync(join(tmpdir(), 'detour-')); let n = 0; const open = []; t.after(() => { open.forEach(d => d.close()); rmSync(dir, { recursive: true, force: true }); }); return () => { const d = createDisk(join(dir, `${n++}.db`)); open.push(d); return d; }; } };

for (const [where, disk] of Object.entries(DISKS)) describe(`book: with ${where} under it`, () => { for (const [name, work] of Object.entries(CASES)) test(name, async t => { const make = disk(t); await work(make(), make); }); });

test("book: its limits and its words are the rules' own", () => {
  const said = id => policies.find(p => p.id === id), most = when => [when, ...(when.conditions ?? []).flatMap(c => [c, ...c.conditions ?? []])];
  const theirs = { 'r3-order-cap': most(said('r3-order-cap').when).find(c => c.operator === '>').value, 'r3-week-cap': most(said('r3-week-cap').when).find(c => c.max).max, 'r3-told-past-fifty': most(said('r3-told-past-fifty').when).find(c => c.max).max, 'r3-week-everyone': said('r3-week-everyone').when.max, 'r3-few-bookings': most(said('r3-few-bookings').when).find(c => c.max).max, 'r3-few-people': most(said('r3-few-people').when).find(c => c.operator === '>').value };
  assert.deepEqual(LIMITS, theirs); for (const [id, why] of Object.entries(WHY)) if (id !== 'yes-too-old') assert.equal(why, said(id).action.message, id); assert.equal(said('r3-own-week').when.conditions.find(c => c.operator === '>').value, LIMITS['r3-week-cap'], 'nobody can set their own limit any higher');
  assert.deepEqual(['r3-week-cap', 'r3-week-everyone', 'r3-few-bookings'].map(id => most(said(id).when).find(c => c.window).window), ['7d', '7d', '24h']);
});

test("book: what can't be written down whole isn't written down at all", async () => {
  const disk = createDisk(); let full = false; const d = desk({ ...disk, sql: { exec: (q, ...v) => { if (full && q.startsWith('DELETE FROM yeses WHERE yes =')) throw new Error('full'); return disk.sql.exec(q, ...v); } } }), { asked } = await d.order();
  full = true; assert.throws(() => d.ask('open', asked)); assert.deepEqual(d.entries(), []); full = false; assert.equal(d.ask('open', asked).state, 'placing'); assert.equal(d.entries().length, 1); disk.close();
});
test("book: a shop that's asked again for the same yes sells it once, though the book never heard of the first time", async t => {
  const disk = createDisk(), d = desk(disk), { asked: { yes, kind, trip, ...it } } = await d.order(); let lost = true; const shop = createBackend({ weather: async () => null, book: linked(async (way, text) => { if (lost && way === 'settle') throw new Error('lost'); return d.desk.ask(way, text); }) }), url = `http://localhost:${await listen(shop.server)}/orders`; t.after(() => { shop.server.close(); shop.server.closeAllConnections(); disk.close(); });
  const buy = async () => { const r = await fetch(url, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ yes_id: yes, trip_id: trip, ...it }) }); assert.equal(r.status, 200); return r.json(); }, first = await buy(); assert.equal(d.entries()[0].state, 'placing'); lost = false; assert.deepEqual(await buy(), first); assert.equal(shop.orders.length, 1); assert.deepEqual([d.entries()[0].state, d.entries()[0].id], ['placed', first.order_id]);
});
test('book: `npm start` keeps it in a file nobody else can read, so an order is known when it was started again', async t => {
  const dir = mkdtempSync(join(tmpdir(), 'detour-')), kept = join(dir, 'book.db'), runnerKey = newKey(), key = newKey(), leave = `${new Date(Date.now() + 1800_000).toISOString().slice(0, 19)}Z`, off = { v: 1, do: 'off', trip: TRIP }; t.after(() => rmSync(dir, { recursive: true, force: true }));
  const once = async work => { const s = await start({ offline: true, weather: async () => SAMPLES.clear, key, runnerKey, kept, ports: [0, 0, 0] }), phone = createPhone({ url: `http://127.0.0.1:${s.door.address().port}`, key: runnerKey }); try { return await work(phone, s); } finally { s.close(); } };
  const order = await once(async (phone, s) => { await phone.ask(PEN.order(go({ leave }), 950, Date.now())); let n; do n = await phone.ask({ ...off, do: 'news' }); while (n.state === 'out'); n = await phone.ask(off); assert.equal(n.order.state, 'placed'); assert.equal(s.orders.length, 1); return n.order; }); assert.equal(statSync(kept).mode & 0o777, 0o600);
  await once(async (phone, s) => { assert.equal(s.orders.length, 0); assert.deepEqual((await phone.ask({ ...off, do: 'news' })).order, order); assert.equal((await phone.ask({ ...off, do: 'stop' })).order.state, 'cancelled'); }); await once(async phone => assert.equal((await phone.ask({ ...off, do: 'news' })).order.state, 'cancelled'));
});
// The app's own tests start all of this at a set hour. The part that checks a yes went by the real clock, so at night each of theirs came from the future and none counted.
test('book: a server that is started at another hour goes by that hour everywhere', async () => {
  // The last Wednesday and the next one, at noon in Portland. On a Monday, or late in the evening, there's no table to be had there.
  for (const way of [1, -1]) {
    let at = Math.floor(Date.now() / 86_400_000) * 86_400_000 + 20 * 3600_000; do at += way * 86_400_000; while (new Date(at).getUTCDay() !== 3);
    const hours = Math.round((at - Date.now()) / 3600_000), runnerKey = newKey(), s = await start({ offline: true, now: () => at, weather: async () => SAMPLES.clear, key: newKey(), runnerKey, ports: [0, 0, 0] }), phone = createPhone({ url: `http://127.0.0.1:${s.door.address().port}`, key: runnerKey }), say = go({ leave: `${new Date(at + 1800_000).toISOString().slice(0, 19)}Z` });
    try {
      let n = await phone.ask(say); while (n.state === 'out') n = await phone.ask({ v: 1, do: 'news', trip: TRIP });
      n = await phone.ask(PEN.book(say, { starts: n.booking.times[0] }, at)); assert.equal(n.booking.state, 'booked', `${hours} hours from now: ${n.errands.at(-1).why}`);
      n = await phone.ask(PEN.order(go({ leave: say.leave }), 950, at)); assert.equal(n.order.state, 'waiting', `${hours} hours from now: ${n.errands.at(-1).why}`); assert.equal((await phone.ask({ v: 1, do: 'off', trip: TRIP })).order.state, 'placed'); assert.deepEqual([s.orders.length, s.bookings.length], [1, 1]);
    } finally { s.close(); }
  }
});
