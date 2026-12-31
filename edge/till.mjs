// Tries the till against Square's own test system: the real desk, order book and till, with a book in this computer's memory and test money only. Nothing at Cloudflare is asked or changed.
//   node edge/till.mjs --try            makes an order, pays it with Square's test card, sees that it's paid, gives all of it back, does the same with one that nobody tapped for, and lets another one run out of time
//   node edge/till.mjs --try --keep     leaves the paid one standing, to look at in the test dashboard
// The key is in .runtime/square-sandbox-key, readable by nobody else. It prints no key, no link and no number by which anybody could ask Square for something.
// The same steps go to test/square.mjs first, so it can say where Square answers otherwise than the one our tests run against.
import { randomUUID } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { newKey } from '../answers/server.mjs';
import { keyFrom } from '../model/key.mjs';
import { createDesk } from '../server/desk.mjs';
import { createDisk } from '../server/disk.mjs';
import { EVERY, SQUARE, VERSION, WAITS } from '../server/till.mjs';
import { createPen } from '../test/pen.mjs';
import { TEST, square } from '../test/square.mjs';

/** Words that say how something stands. Everything else in an answer could be somebody's, so only its kind is looked at. */
const WORDS = ['state', 'status', 'currency', 'type', 'schedule_type', 'source_type'], KINDS = { string: 'a text', number: 'a number', boolean: 'a yes or no' };
const STATUS = 'the status';
/** What an answer is made of: each field's name, and what kind of thing is in it. */
function shape(v, at = '', into = new Map()) {
  if (Array.isArray(v)) v.forEach(x => shape(x, `${at}[]`, into));
  else if (v !== null && typeof v === 'object') for (const [k, x] of Object.entries(v)) shape(x, `${at && `${at}.`}${/^[a-z][a-z_\d]{0,40}$/.test(k) ? k : '(a name)'}`, into);
  else into.set(at, WORDS.includes(at.split('.').at(-1)) && /^[A-Z][A-Z_]{1,40}$/.test(v) ? v : v === null ? 'nothing' : KINDS[typeof v]);
  return into;
}
/** Where the second one answers otherwise than the first, one line for each. What's only there is no trouble, and good to know. */
export function differences(here, there) {
  const lines = new Set(), more = new Map();
  for (const [name, a] of here) {
    const b = there.get(name), what = name.split(': ').at(-1); if (!b) { lines.add(`${what}: wasn't asked`); continue; } if (a.get(STATUS) !== b.get(STATUS)) { lines.add(`${what}: ${a.get(STATUS)} here, ${b.get(STATUS)} there`); continue; }
    for (const [field, kind] of a) if (!b.has(field)) lines.add(`${what}, ${field}: isn't there`); else if (b.get(field) !== kind) lines.add(`${what}, ${field}: ${kind} here, ${b.get(field)} there`);
    for (const field of b.keys()) if (!a.has(field)) more.set(what, (more.get(what) ?? new Set()).add(field));
  }
  return [...lines, ...[...more].map(([what, fields]) => `${what}, only there: ${[...fields].sort().join(', ')}`)];
}

const uuid = () => randomUUID().toUpperCase(), iso = at => `${new Date(at).toISOString().slice(0, 19)}Z`, dollars = cents => `$${(cents / 100).toFixed(2)}`, path = (what, id) => `/v2/${what}/${encodeURIComponent(id)}`;
/** All of it once, with a phone, a book and a till of its own. `seen` is what Square's answers were made of, step by step. */
async function walk({ key, send, say, pause, keep }) {
  let ahead = 0, step = '', no = '', cut = false; const seen = new Map(), trips = new Set(), now = () => Date.now() + ahead, disk = createDisk(), pen = createPen(uuid());
  const heard = async (url, init) => {
    if (cut && init.method === 'POST' && url.endsWith('/payments')) throw new Error('This one is stopped on the way');
    const what = `${init.method} ${new URL(url).pathname.replace(/\/(orders|payments|refunds|payment-links)\/[^/]+$/, '/$1/(id)')}`; no = `Nothing came back from ${what}`; const r = await send(url, init), said = await r.clone().json().catch(() => null), e = said?.errors?.[0], name = `${step}: ${what}`;
    const parts = seen.get(name) ?? new Map([[STATUS, String(r.status)]]); for (const [field, kind] of shape(said)) parts.set(field, kind); seen.set(name, parts);
    no = r.ok ? '' : `Square said ${r.status}${/^[A-Z][A-Z_]{1,60}$/.test(e?.code) ? ` ${e.code}` : ''}${/^[a-z][a-z_.[\]]{1,80}$/.test(e?.field) ? ` for ${e.field}` : ''} to ${what}`; return r;
  };
  const desk = createDesk({ storage: disk, key: newKey(), now, square: { keys: { test: key }, send: heard, patience: { answer: 30_000, square: 10_000 } } }), rows = (q, ...v) => disk.sql.exec(q, ...v).toArray(), phone = ask => desk.handle(ask, async () => {});
  const direct = async (method, to, body) => { const r = await heard(SQUARE.test.at + to, { method, redirect: 'manual', signal: AbortSignal.timeout(10_000), headers: { authorization: `Bearer ${key}`, 'square-version': VERSION, 'content-type': 'application/json' }, ...(body && { body: JSON.stringify(body) }) }).catch(() => null); return { ok: r?.status === 200, status: r?.status, said: await r?.json().catch(() => null) }; };
  const need = (ok, why) => { if (!ok) throw new Error(why); }, sale = trip => rows('SELECT sales.* FROM sales JOIN entries USING (yes) WHERE trip = ?', trip)[0];
  /** What the phone hears, asked again for a while when that isn't it yet. */
  const until = async (trip, state) => { let how; for (let n = 0; n < 6; n++) { ahead += EVERY; how = await desk.pay({ trip }); if (how.state === state) return how; await pause(EVERY); } throw new Error(`It says ${how.state}, and it should say ${state}`); };
  const pay = (order, card) => direct('POST', '/v2/payments', { source_id: card, idempotency_key: uuid(), amount_money: order.total_money, order_id: order.id, location_id: order.location_id });
  /** Somebody says yes and leaves, and whoever plays the container asks for what it's to. `alone` is when they've said yes in advance and nobody taps for it, so the till pays. */
  const order = async (items, cents, alone = false) => {
    const permit = alone && pen.advance(now(), { yes: uuid() }), under = alone && JSON.parse(permit.say).yes; if (alone) desk.permit(permit);
    const trip = uuid(), ask = pen.order({ v: 1, do: 'go', trip, want: items[0], items, place: { name: 'Lucky Fold', site: 'https://luckyfold.example/', area: '45.52,-122.68' }, leave: iso(now()), minutes: 14, pays: true }, cents, now(), { yes: uuid(), ...(alone && { under }) }), { yes, shop } = JSON.parse(ask.yes.say); trips.add(trip);
    await phone(ask); await phone({ v: 1, do: 'off', trip, pays: true }); await desk.ask('open', JSON.stringify({ kind: 'order', yes, trip, shop, items, cents, ...(alone && { under }) })); if (alone) return trip; const { state } = await desk.pay({ trip }); need(state === 'unpaid', `There's no page to pay on. It says ${state}`); return trip;
  };
  /** An order made over the API can only be paid when it's open, and the one behind a page isn't yet. */
  const opened = async trip => { const { said } = await direct('GET', path('orders', sale(trip).order_id)), had = said?.order; need(had, "The order isn't there"); const r = await direct('PUT', path('orders', had.id), { idempotency_key: uuid(), order: { version: had.version, state: 'OPEN' } }); need(r.ok, "The order couldn't be opened"); return r.said.order; };
  const STEPS = [
    ['Square takes the key, and the shop is in dollars', async () => { const { ok, status, said } = await direct('GET', '/v2/locations/main'); need(status !== 401, "Square's test system doesn't know this key. One for real money has no place here"); need(ok, "Square didn't say where the shop is"); need(said.location?.status === 'ACTIVE' && said.location.currency === 'USD', "The test shop isn't open, or not in dollars"); }],
    [`There's a page for two dumplings, ${dollars(1900)}`, async it => { it.trip = await order(['dumplings', 'dumplings'], 1900); }],
    ["A card that's refused buys nothing", async it => { it.order = await opened(it.trip); const { ok } = await pay(it.order, 'cnon:card-nonce-declined'); need(!ok, 'Square took a card that it says it refuses'); await until(it.trip, 'unpaid'); }],
    ["Paid with Square's test card, and the phone hears that it's paid", async it => { const { ok } = await pay(it.order, 'cnon:card-nonce-ok'); need(ok, "The test card couldn't pay"); const { number, ready } = await until(it.trip, 'paid'); need(number && ready, "There's no number to say, or no time"); }],
    ...keep ? [["It stays, for you to look at: a pickup called Sweet Walk and a number", async it => { trips.delete(it.trip); }]] : [
      ['Called off, and Square is sending the money back', async it => { await phone({ v: 1, do: 'stop', trip: it.trip }); await until(it.trip, 'back'); }],
      ["Square itself says so: all of the money, and nobody makes the food", async it => { const { payment, order_id } = sale(it.trip), { said: p } = await direct('GET', path('payments', payment)), { said: o } = await direct('GET', path('orders', order_id)); need(p?.payment?.refunded_money?.amount === 1900, "It isn't all of the money"); need(o?.order?.fulfillments?.[0]?.state === 'CANCELED', 'The pickup still stands'); }],
    ],
    ['One that nobody taps for is paid with the test card by itself', async it => { it.alone = await order(['dumplings'], 950, true); const { number, test } = await until(it.alone, 'paid'); need(number && test, "It doesn't say that it was the test card"); }],
    ['Called off, its money goes back too, and nobody makes it', async it => { await phone({ v: 1, do: 'stop', trip: it.alone }); await until(it.alone, 'back'); const { said: o } = await direct('GET', path('orders', sale(it.alone).order_id)); need(o?.order?.fulfillments?.[0]?.state === 'CANCELED', 'The pickup still stands'); }],
    ["One that's called off before it's paid is closed at Square", async () => { cut = true; const trip = await order(['dumplings'], 950, true); cut = false; await phone({ v: 1, do: 'stop', trip }); await until(trip, 'off'); const { said: o } = await direct('GET', path('orders', sale(trip).order_id)); need(o?.order?.state === 'CANCELED', 'The order still stands'); }],
    ['Nobody pays for another one, so after ten minutes its page is closed and nobody can', async () => { const trip = await order(['dumplings'], 950), { order_id } = sale(trip); ahead += WAITS; await desk.wake(); await until(trip, 'late'); const { said } = await direct('GET', path('orders', order_id)); need(said?.order?.state === 'CANCELED', 'The order still stands'); need(!(await pay(said.order, 'cnon:card-nonce-ok')).ok, 'Somebody could still pay for it'); }],
  ], it = {}; let ok = true;
  try { for (const [name, work] of STEPS) { step = name; no = ''; try { await work(it); say(`  done     ${name}`); } catch (e) { ok = false; const rules = [...new Set(rows('SELECT rule FROM attempts').map(r => r.rule))]; say(`  stopped  ${name}. ${[e.message, no, ...(rules.length ? [`The log says ${rules.join(', ')}`] : [])].filter(Boolean).join('. ')}`); break; } } } finally {
    // Whatever went wrong, nothing is left open that this made.
    step = 'tidying up'; for (const trip of ok ? [] : trips) await phone({ v: 1, do: 'stop', trip }).catch(() => {}); disk.close();
  }
  return { ok, seen };
}

/** True when all of it went as it should. `live` is the key for real money, which has no place here. */
export async function trial({ key, live, keep = false, send = (url, init) => fetch(url, init), say = console.log, pause = ms => new Promise(ok => setTimeout(ok, ms)) }) {
  if (!key) throw new Error("There's no key for test money yet. Put one in .runtime/square-sandbox-key");
  if (key === live) throw new Error("That's the key for real money, and this only ever works with test money. Nothing was asked");
  const ours = await walk({ key: TEST, send: square().send, say: () => {}, pause: async () => {}, keep }); say("Test money, at Square's own test system:");
  const theirs = await walk({ key, send, say, pause, keep }), others = differences(theirs.ok ? ours.seen : new Map([...ours.seen].filter(([name]) => theirs.seen.has(name))), theirs.seen);
  say(others.length ? `Where Square answers otherwise than test/square.mjs:\n${others.map(l => `  ${l}`).join('\n')}` : 'Square answers the way test/square.mjs does.'); return theirs.ok;
}

if (process.argv[1]?.endsWith('edge/till.mjs')) try {
  const kept = name => keyFrom(fileURLToPath(new URL(`../.runtime/${name}`, import.meta.url)), {}), said = word => process.argv.includes(word); if (!said('--try')) throw new Error('Say what to do: node edge/till.mjs --try');
  if (!await trial({ key: kept('square-sandbox-key'), live: kept('square-live-key'), keep: said('--keep') })) process.exitCode = 1;
} catch (e) { console.error(e.message); process.exitCode = 1; }
