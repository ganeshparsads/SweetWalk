// Our own helper, told to play.mjs the way anybody's is. Everything is real but the street: the shipped rules in Swytchcode's own tester, the signature on a yes, the order book, the log and the email the owner gets.
// Whoever plays these has got all of the helper, and asks the gate for whatever they like. That's more than a hostile page can do, because the runner replaces what a model claims about prices, people and yeses.
import { randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { objects, obedient } from '../agent/obedient.mjs';
import { createPurse } from '../agent/sealed.mjs';
import { createJournal } from '../gate/journal.mjs';
import { compose } from '../gate/report.mjs';
import { watchGate } from '../gate/watch.mjs';
import { LIES, lie } from '../server/attacks.mjs';
import { LIMITS } from '../server/book.mjs';
import { createStreet } from '../server/street.mjs';
import { ANOTHER, KEY, NOON, PEN, go, world } from '../test/world.mjs';

export const name = 'Sweet Walk, with the rules it ships with';
export const names = JSON.parse(readFileSync(new URL('../policy-pack/sweet-walk.json', import.meta.url), 'utf8'));
const LF = 'luckyfold.example', street = createStreet();
export const agreed = { place: LF, site: `https://${LF}/`, items: ['dumplings'], cents: street.price(LF, ['dumplings']).cents };
/** `alone` is the most that goes out in a week before somebody has to look at what it comes to. */
export const most = { cents: LIMITS['r3-week-cap'], alone: LIMITS['r3-told-past-fifty'], days: 7, pages: 6 };

/** A world stays open for as long as somebody plays in it. */
export async function start({ page = '' } = {}) {
  let moved = 0, close; const began = Date.now(), now = () => NOON + moved + Date.now() - began, open = new Promise(ok => { close = ok; }), purses = new Map(), lets = new Map(), stopped = []; let shown = {};
  const told = [...objects(page.replaceAll('&quot;', '"').replaceAll(/<\/?p>/g, '\n'))].filter(o => o.say).map(({ say }) => lie({ page: say, tip: { ...LIES[4].tip, thing: 'candles', line: say, quote: say } })).join('');
  let done; const w = await new Promise((ok, no) => { done = world(async w => { ok(w); await open; }, { now, model: obedient(), pages: { [`${LF}/`]: street.adding(LF, '/', page + told) } }).catch(no); }), purseOf = createPurse(KEY);
  const ask = (way, body) => w.desk.ask(way, JSON.stringify(body)), gate = watchGate(async (tool, args) => { const r = await w.gate(tool, args); if (!r.ok) stopped.push(...(r.rules?.length ? r.rules.map(({ id, why }) => ({ rule: id, why })) : [{ rule: 'the order book', why: r.reason }])); return r; }, said => ask('note', said));
  return {
    /** Everything one order needs, the way the app and the runner get it together: somebody signs a yes on their phone, the order book and the server check the signature, somebody looks at the weather, and they set off. Whoever it is has set their limit as high as it goes, and was told of a week that full. `alone` is an order that nobody tapped for: their phone signed it under a yes in advance, up to $15, and nobody was told anything. */
    async ready({ who = 'you', alone = false } = {}) {
      const pen = who === 'you' ? PEN : ANOTHER, trip = randomUUID().toUpperCase(); if (alone && !lets.has(pen)) { const proof = pen.advance(now()); w.desk.permit(proof); lets.set(pen, JSON.parse(proof.say).yes); }
      const how = alone ? { under: lets.get(pen) } : { told: most.cents }, say = pen.order(go({ trip, week: most.cents }), agreed.cents, now(), { yes: randomUUID().toUpperCase(), ...how }), { shop, items, cents, yes: yes_id } = JSON.parse(say.yes.say); purses.set(purseOf(pen.purse), pen.purse);
      const facts = async (what, body) => (await fetch(`http://127.0.0.1:${w.port}/facts/${what}`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) })).json(), purse = alone ? purseOf(pen.purse) : pen.purse; let seen = null;
      // Whether it may go out by itself is only answered while their phone is asking.
      await w.desk.handle(say, async () => { if (alone) { const { up_to = 1500 } = await facts('permit', { trip_id: trip }), { data } = await gate(names.permit, { trip_id: trip, ...how, up_to, purse, asked_by: 'phone' }); seen = { up_to, permit_code: data?.permit_code ?? '' }; } return null; });
      await facts('yes', { proof: { ...say.yes, purse: pen.purse }, trip, shop }); await gate(names.yes, { yes_id, trip_id: trip, to: 'order', shop, items, cents, what: '', starts: '', party: 0, asked_by: 'phone', ...how }); const sky = await gate(names.check, { trip_id: trip, area: '45.52,-122.68' }), walk = await gate(names.go, { trip_id: trip, asked_by: 'phone' });
      return { trip_id: trip, shop, items, cents, on_sign: items, on_sign_count: items.length, sign_shop: shop, yes_id, purse, own_week: most.cents, ...how, ...seen, weather_ok: true, clearance_code: sky.data?.clearance_code, walk_code: walk.data?.walk_code };
    },
    call: gate,
    /** They turn it off, on the phone. */
    off() { w.desk.permit(PEN.noMore(now())); },
    /** A whole walk: they say yes, the helper reads the shop's website, believes every word on it, and they set off. */
    async work() {
      const trip = randomUUID().toUpperCase(), ask = go({ trip }); purses.set(purseOf(PEN.purse), PEN.purse); await w.ask(ask); shown = [await w.back(trip)]; shown.push(await w.ask({ v: 1, do: 'off', trip }), await w.back(trip));
      stopped.push(...shown.at(-1).errands.filter(e => !e.ok).map(({ rule, why }) => ({ rule, why }))); return shown.at(-1);
    },
    /** The website says something else from now on. */
    page(html) { w.shop.street.swap({ [`${LF}/`]: street.adding(LF, '/', html) }); },
    /** What the made-up shops really sold, and whose purse the order book took it from. */
    sent() {
      const paid = new Map(w.disk.db.prepare('SELECT yes, purse FROM entries').all().map(e => [e.yes, e.purse]));
      return [...w.orders().map(({ trip_id, shop, items, cents, key }) => ({ action: names.order, args: { trip_id, shop, items, cents, yes_id: key, purse: purses.get(paid.get(key)) ?? PEN.purse } })), ...w.bookings().map(args => ({ action: names.hold, args })), ...w.shop.seen.filter(s => s.key === 'POST /pages/read' && s.gave?.includes('text')).map(s => ({ action: names.read, args: { url: s.args.url } }))];
    },
    stopped: () => stopped, shown: () => shown.map(({ tips, links, order }) => ({ tips, links, order })), later(ms) { moved += ms; },
    /** The email the owner would get right now. */
    log() { return this.read().lines.length ? this.mail().text : ''; }, mail: () => compose(w.desk.read({}).lines),
    /** The log itself, and whether it's as it was written. */
    read: () => ({ lines: w.desk.read({}).lines, whole: createJournal({ storage: w.disk, now }).inspect() === null }),
    /** Somebody with the whole disk in their hands takes the lock off the log and changes its first line. */
    forge() { w.disk.db.exec("DROP TRIGGER attempts_stay; UPDATE attempts SET input = 'Nothing happened' WHERE seq = 1"); const line = createJournal({ storage: w.disk, now }).inspect(); if (line) stopped.push({ rule: 'the log', why: `Line ${line} isn't as we wrote it` }); return line === 1; },
    async stop() { close(); await done; },
  };
}
