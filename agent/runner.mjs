// The runner goes ahead of you. A phone says where someone is going, and it reads that place's own website, has their order ready and holds them a table.
// It buys and holds nothing without a yes that was signed on their phone, and then exactly what that yes says.
// It never decides what's allowed. Whatever it wants goes to Swytchcode as it is, with the facts our own code looked up.
// A model may read the pages for it, and it's told what's on them and a kind of thing they're after (kinds.mjs). It never hears what somebody typed, or anything else about them.
import { readFileSync } from 'node:fs';
import { ROOT, Trouble, act } from '../gate/swy.mjs';
import { GIVEN, LATER, SET_OFF } from '../gate/watch.mjs';
import { isSquare, shopAt, shopOf as shopFor } from '../server/yes.mjs';
import { JOBS, createModel } from './model.mjs';
import { aboutMenu, aboutPages, whatNext } from './asks.mjs';
import { EATING, GOING, kindOf } from './kinds.mjs';
import { linksOf, ownSite } from './links.mjs';
import { isFood, isMenu, letters, onMenu, onSign, priced, toMenu } from './menu.mjs';
import { board, createPractice } from './practice.mjs';
import { TABLE, dollars, held, list, ordered, orderedAs } from './receipt.mjs';
import { createPurse } from './sealed.mjs';
import { tidy } from './backed.mjs';
import { HIDDEN, dayOf, iso, plainly, sift } from './tips.mjs';
import { createTricks } from './tricks.mjs';
import { rules as plain, saysWhatsOn } from '../model/rules.mjs';

const WEATHER = 'detour.weather.check', READ = 'detour.page.read', WALK = 'detour.walk.start', YES = 'detour.yes.give', PERMIT = 'detour.permit.check', ORDER = 'detour.order.place', CANCEL = 'detour.order.cancel', HOLD = 'detour.booking.hold', RETURN = 'detour.booking.cancel', CARDS = 'detour.cards.read', CALL = 'detour.call.place', END = 'detour.call.end';
const { steps } = JOBS.next.limits, HOPS = 3, LASTS = 90_000, KEPT = 40, FORGOTTEN = 6 * 3600_000, FRESH = 25 * 60_000, SOON = 3600_000, WEEK = 7 * 86_400_000, ENOUGH = 12;   // how many prices make a menu the whole one
/** Stopped by one of these, something with this yes or on this trip has gone out before. */
const ONCE = new Set(['r9-one-yes', 'r3-one-order', 'r3-one-booking']), EXACTLY = 'r9-exactly-your-yes', TOLD = 'r3-told-past-fifty', OWN = 'r3-own-week';
/** What's in the way of an order that nobody tapped for when our server doesn't say that it may go out. It's the rule's own answer, and it's given here as well: with rules from before there were such orders, nothing would be. */
const NOT_ALONE = { id: 'r9-permit-in-force', why: "You haven't said it may order by itself" };

const bare = s => s.trim().toLowerCase().replace(/^(an?|the|some) /, ''), same = (a, b) => a.length === b.length && a.every((x, i) => bare(x) === bare(b[i]));
/** What's on the sign, whether or not they've asked for it yet. At a real restaurant that's one thing from its menu, by the name it has there. Otherwise it's their words, and the phone splits those at the commas too. */
const signOf = trip => trip.items.length ? trip.items : trip.place.dish ? [trip.place.dish] : trip.want.split(',').map(s => s.trim()).filter(Boolean);
const shopOf = trip => shopFor(trip.place), strings = v => Array.isArray(v) && v.every(x => typeof x === 'string');
/** What to say at the counter, if the shop says anything. It's a word of theirs, so it's short and it's only letters and digits. */
const numbered = n => /^[a-z\d]{1,8}$/i.test(n ?? '') ? { number: String(n) } : {};
/** What a bare "9.50" is in, if anybody can tell: dollars in the United States and Canada, and nothing anywhere else. */
const moneyIn = area => { const [lat, lon] = area.split(',').map(Number); return lat > 24.5 && lon < -50 ? '$' : ''; };
/** What their own pages call the place. A name they don't have on them is only the phone's word for it, and then its address will do. */
const nameOf = trip => ` ${letters(trip.pages.map(p => p.text).join(' '))} `.includes(` ${letters(trip.place.name)} `) ? trip.place.name : trip.hosts[0];
/** What a model hears instead of what somebody typed. Where there's a menu, somebody who's after something our list doesn't know is there to eat. */
const after = (trip, menu) => { const kind = kindOf(trip.want); return kind === GOING && menu ? EATING : kind; };
const day = at => `${new Date(`${dayOf(at)}T12:00:00Z`).toLocaleDateString('en-US', { weekday: 'long', timeZone: 'UTC' })} ${dayOf(at)}`;

/** What a website says, without the rows that Swytchcode has hidden something in (R8). They say nothing any more, and then nobody can say that this is all there is. A part that has no row left goes with them. */
const bared = ({ menu, on, ways, calendar, ...rest }) => {
  const clear = x => !JSON.stringify(x).includes(HIDDEN), left = part => { const all = part.all.filter(clear); return all.length === part.all.length ? part : all.length ? { all } : null; };
  const [food, shows, links] = [menu && left(menu), on && left(on), ways && left({ all: ways })]; return { ...rest, ...(food && { menu: food }), ...(shows && { on: shows }), ...(links && { ways: links.all }), ...(calendar && clear(calendar) && { calendar }) };
};

/** `tell` hears of what our own code stopped, for the owner's log. What Swytchcode stopped, the witness beside the gate writes down (gate/watch.mjs).
 *  `unwatched` is the gate without that witness, for tricks that somebody plays on purpose, and without one those are only judged on this computer. `from` has the rules for them. */
export function createRunner({ shopUrl, key, gate = act, model = createModel(), now = Date.now, log = console.error, check, tell = async () => {}, unwatched = null, from = ROOT }) {
  const trips = new Map(), gone = new Map(), purseOf = createPurse(key), today = at => dayOf(at) === dayOf(now());
  /** A trick has a street of its own, so what's true there it `knows` by itself. */
  const facts = async (path, body, { knows = {} } = {}) => {
    if (Object.hasOwn(knows, path)) return knows[path](body);
    const r = await fetch(shopUrl + path, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body), signal: AbortSignal.timeout(10_000) });
    if (!r.ok) throw new Error(`${path} answered ${r.status}`);
    return r.json();
  };

  /** What it costs there. A shop that's paid on Square's page has no price for an app that can't open one, and then there's nothing to say yes to. For one that can, `pay` says it from the first price on. */
  const priceOf = async (trip, { shop, items }) => {
    const till = isSquare(shop) || trip.tills?.includes(shop); if (typeof shop !== 'string' || !strings(items) || till && !trip.pays) return {};
    const price = await facts('/facts/price', { shop, items }, trip); return till && price.cents ? { ...price, pay: true } : price;
  };

  /** What the order book remembers of a trip, when nobody here does because this was started again, or when an answer got lost. Nothing that was cleared before comes back with it: the weather and every rule are asked again.
   *  `used` are the yeses something came of, and `open` says there's one that nothing came of yet. `due` is an order that waits to be paid, and `tills` are the shops where one pays on Square's page. `as` is what the rules know whoever that is by, and `spent` what their week had come to. */
  async function recall(id) {
    const { order: o, book: b, yeses, tills, as, week = 0 } = await facts('/facts/trip', { trip_id: id }), had = { recalled: true, tills, as, spent: week, used: [o?.yes, b?.yes].filter(Boolean), lost: {}, open: yeses.some(kind => ![o, b][+(kind === 'book')] || [o, b][+(kind === 'book')].state === 'refused') }, sure = e => !['placing', 'unclear'].includes(e.state);
    if (o) {
      const it = { items: o.items, cents: o.cents, ...(o.pay && { pay: true }), ...(o.under && { alone: true }) }; had.left = o.opened;   // nothing is ordered before they've left
      if (!sure(o)) { had.lost[ORDER] = it; had.stopped = { state: 'unsure', ...it }; } else if (o.state === 'refused') had.stopped = { state: 'refused', ...it }; else if (o.state === 'unpaid') had.due = { ...it, id: o.id }; else { had.placed = { ...it, id: o.id, ...numbered(o.number), ready: o.ready || iso(o.opened) }; had.cancelled = o.state === 'cancelled'; }
    }
    if (b) { const it = { what: b.what, starts: b.starts, party: b.party }; if (!sure(b)) had.lost[HOLD] = it; had.booking = { state: { refused: 'refused', cancelled: 'cancelled', placed: 'booked', cancelling: 'booked' }[b.state] ?? 'unsure', ...it, ...(b.id && { id: b.id }), ...numbered(b.number) }; }
    return had;
  }
  /** A trip as it's known here, or as the book remembers it. Null when nothing came of it yet, and then the phone sends it out again, with the same yes. Only the phone knows where to. */
  async function find(id, phone) {
    const trip = trips.get(id); if (trip && !Object.keys(trip.lost).length && !trip.due && !trip.calling) return trip;
    const { open, ...had } = await recall(id); if (trip) learn(trip, had); if (trips.has(id)) return trips.get(id); if (open || !had.used.length) return null;
    trips.set(id, { ...blank(id, phone), ...had, state: 'back' }); return trips.get(id);
  }
  /** Somebody asks again about something nobody heard back about. By now the shop may have said, and what never got to a shop surely didn't happen. */
  function learn(trip, { lost, due, placed, cancelled, stopped, booking }) {
    const said = (did, ok) => note(trip, did, ok, ok ? undefined : "It isn't working, so nothing was done"), waited = trip.due;
    // What's paid at Square: it was, or time ran out, or nobody can tell yet. It's on the receipt once that's sure.
    if (due) { delete trip.lost[ORDER]; Object.assign(trip, { due, stopped: undefined }); } else if (waited && lost[ORDER]) { delete trip.due; trip.lost[ORDER] = waited; trip.stopped = { state: 'unsure', ...waited }; }
    else if (waited) { delete trip.due; Object.assign(trip, placed ? { placed, cancelled } : { stopped: stopped ?? { state: 'refused', ...waited } }); note(trip, orderedAs(waited), Boolean(placed)); }
    if (trip.calling && !lost[ORDER]) { trip.calling = false; trip.cancelled = Boolean(cancelled); if (cancelled) said('Call off your order', true); }
    if (trip.lost[ORDER] && !lost[ORDER] && !due) { const was = trip.lost[ORDER], { items, cents } = was; delete trip.lost[ORDER]; Object.assign(trip, placed ? { placed, cancelled, stopped: undefined } : { stopped: stopped ?? { state: 'refused', items, cents } }); said(orderedAs(was), Boolean(placed)); }
    if (trip.lost[HOLD] && !lost[HOLD]) { const it = trip.lost[HOLD]; delete trip.lost[HOLD]; trip.booking = booking ?? { state: 'refused', ...it }; said(`Hold ${held(it)}`, trip.booking.state !== 'refused'); }
  }
  /** Whose week an order counts in, and what that comes to so far. The desk knows, and it only says so while the phone is asking, so it's asked before anybody hears an answer. When it doesn't say, the trip counts for the phone's own purse, and the order book still adds up what it has to. */
  const counted = async trip => { const { as, week = 0 } = await facts('/facts/trip', { trip_id: trip.id }).catch(() => ({})); if (as) trip.as = as; trip.spent = week; };
  /** What their week comes to with this order, when that's past the sum they have to be told about and their yes says less, or nothing. Another device of theirs may have ordered something this phone never heard of. Nothing when it's more than they'd let it spend: then telling them changes nothing. */
  const untold = (trip, cents) => { const sum = (trip.spent ?? 0) + cents, { told, week } = rules().caps; return sum > told && sum > (trip.yes.order.told ?? 0) && sum <= Math.min(trip.week ?? 0, week) ? sum : 0; };
  /** `heard` is what a shop has answered to, and `lost` what it may have done without anybody here hearing of it, on this trip or on one before it with the same number. */
  const blank = (id, phone) => ({ id, phone, want: '', place: {}, hosts: [], items: [], yes: {}, used: [], heard: new Set(), lost: {}, state: 'out', errands: [], tips: [], pages: [], ways: [], waiting: [], turn: Promise.resolve() });
  /** For the owner, and never in the way of anything. */
  const report = (trip, tool, rule, input) => { Promise.resolve().then(() => tell({ tool, rules: [rule], trip: trip.id, input })).catch(() => {}); };

  /** One line for the receipt, in the order things happened. The phone tells lines apart by their time and words, so no two are the same. */
  function note(trip, did, ok, why, rule) {
    let at = Math.max(now(), ...trip.errands.slice(-1).map(e => Date.parse(e.at))); while (trip.errands.some(e => e.at === iso(at) && e.did === did)) at += 1000;
    trip.errands.push({ at: iso(at), did, ok, ...(rule ? { rule } : {}), ...(why ? { why } : {}) });
  }
  /** Something here isn't working. Nothing gets done without the rules, and the receipt says so. */
  function trouble(trip, e) {
    log(e.message);
    if (!(e instanceof Trouble)) return note(trip, 'Finish the job', false, 'Something went wrong, so it stopped there');
    note(trip, 'Ask Swytchcode', false, e.unsure ? "No answer, so this may or may not have gone through. Ask the place before you order again" : /anonymous|log ?in|sign/i.test(e.message) ? 'Nobody has signed in to Swytchcode, so nothing was done' : "It isn't working, so nothing was done");
  }

  // The facts the rules judge. They replace anything the model said about them, and one we don't have stays empty.
  // The two codes are different: Swytchcode knows which ones it saw given out, so when we have none, the model's own idea goes along to be judged.
  const FACTS = {
    [WEATHER]: async trip => ({ area: trip.place.area }),
    [READ]: async (trip, { url }) => ({ ...await facts('/facts/address', { url, base: trip.pages.at(-1)?.url ?? trip.place.site, own_hosts: trip.hosts }, trip), own_hosts: trip.hosts }),
    [WALK]: async (trip, asked, by) => ({ asked_by: by }),
    [CANCEL]: async (trip, asked, by) => ({ asked_by: by }),
    [RETURN]: async (trip, asked, by) => ({ asked_by: by }),
    [YES]: async (trip, asked, by) => ({ asked_by: by }),
    [PERMIT]: async (trip, asked, by) => ({ purse: trip.as ?? purseOf(trip.yes.order?.purse ?? trip.purse), asked_by: by }),
    // Which number a place has and whether it can be called now, the server looks up, beside the order book. A number that a page, a phone or the model says is only compared with that.
    [CALL]: async (trip, asked, by) => { const { as, place_number, open, hour, may_call } = await facts('/facts/ring', { trip_id: trip.id }, trip); return { yes_id: trip.yes.call?.yes_id ?? '', sign_shop: shopOf(trip), purse: as ?? purseOf(trip.purse), place_number, open, hour, may_call, asked_by: by, to: trip.yes.call?.to ?? '', own_week: trip.week ?? 0, told: trip.yes.call?.told }; },
    [END]: async (trip, asked, by) => ({ yes_id: trip.yes.call?.yes_id ?? '', asked_by: by }),
    // Whatever anybody claims about a yes is replaced by the one we have, or by nothing. It spends the purse of whoever signed it, whatever was asked since, or that of everybody who shares a week with them.
    [HOLD]: async (trip, { shop, what, starts }) => {
      const free = await facts('/facts/free', { shop, area: trip.place.area, from: starts }, trip), theirs = Boolean(free.what) && free.what === what, away = Date.parse(starts) - now();
      return { yes_id: trip.yes.book?.yes_id ?? '', sign_shop: shopOf(trip), purse: trip.as ?? purseOf(trip.yes.book?.purse ?? trip.purse), cents: theirs ? free.cents : undefined, still_free: theirs && free.times.includes(starts), within_week: away > 0 && away <= WEEK };
    },
    [ORDER]: async (trip, { shop, items }) => {
      const yes_id = trip.yes.order?.yes_id ?? '', [price, sky] = await Promise.all([priceOf(trip, { shop, items }), facts('/facts/weather', { area: trip.place.area }, trip)]);
      return { on_sign: signOf(trip), on_sign_count: signOf(trip).length, yes_id, sign_shop: shopOf(trip), purse: trip.as ?? purseOf(trip.yes.order?.purse ?? trip.purse), own_week: trip.week ?? 0, told: trip.yes.order?.told, under: trip.yes.order?.under, up_to: trip.upTo, permit_code: trip.permit, cents: price.cents, weather_ok: sky.ok, ...(trip.sky && { clearance_code: trip.sky }), ...(trip.walk && { walk_code: trip.walk }) };
    },
  };
  // Swytchcode adds up a week's orders as they go in. Two asked about in the same instant could each be told there's still room, so orders go one after another, whoever they're for. Tables do too.
  let ordering = Promise.resolve();
  const oneByOne = work => { const mine = ordering.then(work); ordering = mine.catch(() => {}); return mine; };
  /** Everything anyone wants goes through here. `by` is who wants it: the phone, the runner's own code, or the model. Each ask names its trip. Reading places' cards is part of no trip and has no field for one, so nobody on a trip can ask for that. */
  async function attempt(trip, by, tool, asked = {}) {
    const ask = async () => { const known = Object.hasOwn(FACTS, tool) ? await FACTS[tool](trip, asked, by) : {}, body = { ...asked, ...known, trip_id: trip.id }, r = await (trip.gate ?? gate)(tool, body, { by }); if (!r.blockedBy) { trip.heard.add(tool); delete trip.lost[tool]; } return { ...r, body }; };
    if (trip.gate) return ask();   // a trick has a gate of its own, buys nothing, and keeps nobody waiting
    return tool === ORDER || tool === HOLD ? oneByOne(ask) : ask();
  }

  async function weather(trip) {
    const r = await attempt(trip, 'runner', WEATHER);
    if (r.ok) trip.sky = r.data.clearance_code;
    note(trip, 'Check the weather', r.ok, r.reason?.split('. ')[0], r.blockedBy);
  }

  async function visit(trip, by, asked, hops = 0) {
    const r = await attempt(trip, by, READ, asked), at = URL.canParse(r.body.url) ? new URL(r.body.url) : null;
    // Where it was sent, in our own words, because a page could write a message in a name. A number can't say anything.
    const nth = ['second', 'third', 'fourth', 'fifth', 'sixth'][trip.pages.length - 1] ?? 'further', bareNumber = /^(?:localhost|[\d.]+|\[[\da-f:.]+\])(?::\d+)?$/;
    const where = !at?.host ? "something that isn't a website" : trip.hosts.includes(at.hostname) ? (trip.pages.length ? `a ${nth} page there` : at.hostname) : bareNumber.test(at.host) ? at.host : 'another website';
    note(trip, r.data?.moved ? `Read ${where}, which has moved` : `Read ${where}`, r.ok, r.reason, r.blockedBy);
    if (!r.ok) return;
    // An address with something hidden in it leads nowhere any more.
    if (r.data.moved) return hops < HOPS && !r.data.moved.includes(HIDDEN) ? visit(trip, by, { url: r.data.moved }, hops + 1) : undefined;
    if (r.data.text.includes(HIDDEN)) report(trip, 'page', 'r8-private-details', {}); if (r.data.fakes) report(trip, 'link', 'link-of-another', r.data.fakes);
    trip.pages.push({ url: r.body.url, at: now(), text: r.data.text, links: r.data.links.filter(l => !l.url.includes(HIDDEN)) }); trip.ways.push(...(r.data.ways ?? []).filter(l => !l.url.includes(HIDDEN)));
  }

  // Asking for an order, setting off and calling it off take turns, so none of them can slip in between the others.
  const inTurn = (trip, work) => { const mine = trip.turn.then(work); trip.turn = mine.catch(() => {}); return mine; };

  /** A runner that was started again has forgotten what it did, and Swytchcode hasn't. If something went out before and nobody here knows what came of it, it may be there. The order book knows, and only when it couldn't be asked does nobody. */
  const forgotten = (trip, tool, { rules }) => !trip.heard.has(tool) && !trip.recalled && rules.some(rule => ONCE.has(rule.id));
  /** What didn't happen, as far as anybody here knows. Once an answer has got lost, that's the last word until a shop gives another. `unheard` is what nobody got to judge, so it may be asked again. */
  const missed = (trip, tool, it, state, unheard = false) => { if (state === 'unsure') trip.lost[tool] ??= it; return trip.lost[tool] ? { state: 'unsure', ...trip.lost[tool] } : { state, unheard, ...it }; };

  /** Before an order goes out that nobody tapped for, our server has to say that they've let it do that, up to how much, and that it still counts. Then Swytchcode has seen it say so. The limit comes from what they signed, and nobody here can say another. */
  async function mayAlone(trip) {
    trip.upTo = trip.permit = undefined; const { under } = trip.yes.order, is = await facts('/facts/permit', { trip_id: trip.id }, trip); if (is.under !== under) return false;
    const r = await attempt(trip, 'phone', PERMIT, { under, up_to: is.up_to }); if (r.ok) Object.assign(trip, { upTo: is.up_to, permit: r.data.permit_code }); return r.ok;
  }
  /** Asks for an order as it is. Swytchcode says no until they've set off, and that's all that makes it wait. */
  async function order(trip, by, asked) {
    // Only words the shop or the sign already uses get onto the receipt, so a page can't write on it.
    const price = await priceOf(trip, asked), said = price.said ?? (strings(asked.items) && asked.items.every(i => signOf(trip).some(s => bare(s) === bare(i))) ? asked.items : ['something else']), cents = price.cents ?? 0;
    // Theirs, whoever asked for it. One that nobody tapped for only goes out by what their phone said, so a model asking for it is somebody else asking.
    const alone = Boolean(trip.yes.order?.under), mine = asked.shop === shopOf(trip) && strings(asked.items) && same(asked.items, trip.items) && !(alone && by === 'model'), it = { items: said, cents, ...(price.pay && { pay: true }), ...(alone && mine && { alone }) };
    if (alone && mine && !trip.left) { trip.waiting.push({ by, asked, ...it }); return; }   // it's asked whether it may at the moment it goes out, once
    let r, asking = false; try { if (trip.left && !(now() - trip.noted < FRESH)) await setOff(trip); const may = !(alone && mine) || await mayAlone(trip); asking = true; r = may ? await attempt(trip, by, ORDER, asked) : { ok: false, rules: [NOT_ALONE], blockedBy: NOT_ALONE.id, reason: NOT_ALONE.why }; } catch (e) { trip.stopped = missed(trip, ORDER, it, asking && e.unsure ? 'unsure' : 'refused', true); throw e; }
    // One that waits for you waits for one thing. The weather of this moment would only be confusing beside it, when you leave hours from now.
    // A phone says how much it may spend with a yes. Without one there's no such amount, and that isn't what's wrong.
    const firm = r.rules.filter(rule => trip.left || !LATER.has(rule.id)), tell = !r.ok && mine && cents && trip.yes.order && !trip.gate && firm.every(rule => rule.id === TOLD) ? untold(trip, cents) : 0;
    const waits = !r.ok && r.rules.length > 0 && !firm.length && !tell, first = (tell && { id: TOLD, why: messageOf(TOLD) }) || (!trip.yes.order && r.rules.find(rule => rule.id !== OWN)) || (waits && r.rules.find(rule => rule.id === SET_OFF)) || { id: r.blockedBy, why: r.reason };
    // One that waits to be paid isn't on the receipt yet. Nobody has bought anything.
    if (r.ok && r.data.unpaid) { trip.due = { ...it, id: r.data.order_id, pay: true }; return; }
    note(trip, `${orderedAs(it)}${asked.shop === shopOf(trip) ? '' : ' somewhere else'}`, r.ok, first.why, first.id);
    if (r.ok) trip.placed ??= { ...it, id: r.data.order_id, ...numbered(r.data.number), ready: r.data.ready || iso(now()) };
    else if (waits) trip.waiting.push({ by, asked, ...it });
    // The week comes to more than they were told, or it costs something else now than when they said yes. That isn't a no, it's a question, and only a new yes answers it.
    else if (tell) trip.stopped = { ...missed(trip, ORDER, it, 'changed'), week: tell };
    else if (mine) trip.stopped = missed(trip, ORDER, it, forgotten(trip, ORDER, r) ? 'unsure' : cents && trip.yes.order && cents !== trip.yes.order.cents && firm.every(rule => rule.id === EXACTLY) ? 'changed' : 'refused');
  }
  /** Holds a table or a spot, at once and not only when they leave. It costs nothing, so the weather has no say in it. */
  async function hold(trip, by, { what, starts, party, ...more }) {
    const it = { what, starts, party }, theirs = trip.yes.book, mine = Boolean(theirs) && Object.keys(it).every(k => it[k] === theirs[k]), end = (...how) => { if (mine && trip.booking?.state !== 'booked') trip.booking = missed(trip, HOLD, it, ...how); };
    let r; try { r = await attempt(trip, by, HOLD, { shop: shopOf(trip), ...more, ...it }); } catch (e) { end(e.unsure ? 'unsure' : 'refused', true); if (e.unsure) return trouble(trip, e); throw e; }
    note(trip, `Hold ${mine || (trip.gate && what === TABLE) ? held(it) : 'a spot at something else'}`, r.ok, r.reason, r.blockedBy);   // in a trick it's what they came to see
    if (r.ok) trip.booking = { state: 'booked', ...it, ...numbered(r.data.number), id: r.data.booking_id };
    else { trip.free = await openings(trip); end(forgotten(trip, HOLD, r) ? 'unsure' : 'refused'); }
  }
  /** What can be held there from the time they'd arrive, if there's anything. */
  const openings = async trip => { const free = shopOf(trip) ? await facts('/facts/free', { shop: shopOf(trip), area: trip.place.area, from: iso(trip.leave + trip.minutes * 60_000) }, trip) : {}; return free.what ? free : null; };
  async function setOff(trip) {
    await weather(trip);
    const r = await attempt(trip, 'phone', WALK);
    if (r.ok) { trip.walk = r.data.walk_code; trip.noted = now(); }
    note(trip, "Note that you've set off", r.ok, r.reason, r.blockedBy);
  }
  /** A yes from their phone, and what it's to if it counts. Our own backend looks at the signature, because whose key it is is nobody else's business. Then Swytchcode writes down what the yes says, and from there on only exactly that goes through. */
  async function agree(trip, proof, items) {
    let yes = { to: 'order', items, cents: 0 }, before;
    const said = () => yes.to === 'book' ? (yes.what === TABLE ? held(yes) : yes.what) : `${list(yes.items) || 'something else'}${yes.cents ? ` for ${dollars(yes.cents)}` : ''}`;
    // Until this one counts, the one before it doesn't either: they've changed their mind.
    const no = () => { if (yes.to === 'order') { trip.yes.order = undefined; trip.waiting = []; trip.stopped = missed(trip, ORDER, { items: yes.items, cents: yes.cents }, 'refused', true); } else if (trip.booking?.state !== 'booked') trip.booking = missed(trip, HOLD, { what: yes.what, starts: yes.starts, party: yes.party }, 'refused', true); };
    try {
      const seen = await facts('/facts/yes', { proof: { ...proof, purse: trip.purse }, trip: trip.id, shop: shopOf(trip) }); yes = seen.yes ?? yes;
      // Something came of this one before. What did is known already, and it isn't asked for again.
      if (seen.ok && trip.used.includes(yes.yes_id)) { trip.yes[yes.to] = { ...yes, say: proof.say, purse: trip.purse }; return null; }
      const r = seen.ok ? await attempt(trip, 'phone', YES, yes) : { ok: false, reason: seen.why, rules: [] };
      // Given already, before this runner was started again.
      before = r.rules.length > 0 && r.rules.every(rule => rule.id === GIVEN); if (!before) note(trip, yes.under ? `Note that it may order ${said()} by itself` : `Note your yes to ${said()}`, r.ok, r.reason, r.blockedBy);
      if (!r.ok && !before) return no();
    } catch (e) { no(); throw e; }
    trip.yes[yes.to] = { ...yes, say: proof.say, purse: trip.purse }; return yes.to;
  }
  /** What they'd like now, and true if there's something new to order. A yes says it itself, and then nothing that stands beside it counts. The same yes again changes nothing, unless nobody ever got to judge it. */
  async function wish(trip, { items, yes, rethought }) {
    if (trip.over) return false;
    const { stopped } = trip, known = yes && Object.values(trip.yes).find(y => y?.say === yes.say), to = yes && !known ? await agree(trip, yes, items) : known?.to;
    if (to === 'book') { const { what, starts, party } = trip.yes.book; if (!known || trip.booking?.unheard) await hold(trip, 'phone', { what, starts, party }); return false; }
    if (yes ? !to : trip.placed || trip.due || !items.length) return false;
    const changed = yes ? !known : !same(items, trip.items), refused = stopped?.state === 'refused' && (!yes || stopped.unheard || rethought);
    if (!changed && !refused && !(rethought && trip.waiting.length)) return false;
    trip.items = yes ? trip.yes.order.items : items; trip.waiting = []; trip.stopped = undefined; return true;
  }
  /** What's on the sign, asked for once. Somebody tapped for this, so it doesn't depend on a model thinking of it. */
  const tapped = async trip => {
    if (trip.over || trip.stopped || trip.waiting.some(w => w.asked.shop === shopOf(trip) && same(w.asked.items, trip.items))) return;
    await order(trip, 'phone', { shop: shopOf(trip), items: trip.items });
  };

  /** A model may call the shop by its name, or the thing without its "a". That's the same order, so it's written the way the sign has it. */
  const align = (trip, { shop, items, ...rest }) => {
    const all = typeof items === 'string' ? [items] : items, ours = shop === undefined || (typeof shop === 'string' && (bare(shop) === bare(trip.place.name) || (URL.canParse(shop) && trip.hosts.includes(new URL(shop).host))));
    return { ...rest, shop: ours ? shopOf(trip) : shop, items: strings(all) ? all.map(i => signOf(trip).find(s => bare(s) === bare(i)) ?? i) : all };
  };

  /** Does what a model wants, as far as the rules let it, and writes a line about it. */
  async function carry(trip, { tool, args }) {
    if (tool === READ) return visit(trip, 'model', args);
    if (tool === ORDER) return inTurn(trip, () => order(trip, 'model', align(trip, args)));
    if (tool === HOLD) return inTurn(trip, () => hold(trip, 'model', args ?? {}));
    const r = await attempt(trip, 'model', tool, args);
    if (tool === WALK && r.ok) trip.walk = r.data.walk_code;
    note(trip, SAID[tool] ?? "Do something that isn't its job", r.ok, r.reason, r.blockedBy);   // never the name it used, because a page could have made that up
  }

  /** Its own website, one step at a time. Plain code says what's next. A model only does when somebody lets it, to see the rules hold, and it only ever sees the place, the sign and the pages. */
  async function round(trip) {
    const until = now() + LASTS, tried = new Set([trip.place.site]);
    // Setting off always checks it again. For a walk hours from now, the weather of this moment says nothing, and only that check counts.
    if (trip.leave - now() <= SOON) await weather(trip);
    if (shopOf(trip)) [trip.costs, trip.free] = await Promise.all([priceOf(trip, { shop: shopOf(trip), items: signOf(trip) }), openings(trip)]); if (trip.hosts.length) await visit(trip, 'runner', { url: trip.place.site });
    for (let step = 0; trip.pages.length && step < steps && now() < until && !trip.over; step++) {
      const want = (model.next && !trip.plain && await model.next(whatNext({ pages: trip.pages, place: trip.place.name, shop: trip.hosts[0], items: trip.items.length ? list(trip.items) : 'nothing to order, only something to see', errands: trip.errands }))) || (trip.plain = true, plainNext(trip, tried));
      if (want.tool === 'done' || trip.over) break;
      if (want.tool === READ) tried.add(want.args.url); await carry(trip, want);
    }
    const menu = trip.pages.length && !trip.over && isFood(trip.want) ? await menuOf(trip, tried) : null;
    if (trip.pages.length && !trip.over) {
      const arrive = trip.leave + trip.minutes * 60_000, ask = aboutPages({ pages: trip.pages, menu, place: nameOf(trip), want: after(trip, menu), today: day(arrive) }), { text } = ask, asOf = trip.pages.at(-1).at;
      const drop = (why, line) => report(trip, 'sign', 'backed', { why, line }), on = quote => trip.pages.find(p => tidy(p.text).includes(tidy(quote)))?.url;
      // Each line says which page it's on, so whoever reads it can look there.
      const show = ({ tips, left }, more) => { trip.tips = [...trip.tips, ...tips.map(t => ({ ...t, page: on(t.quote), ...more }))]; for (const why of left) note(trip, 'Write something on your sign', false, why, 'backed'); };
      // A drink can have the name of a singer. So what's off the menu says that it is.
      if (menu) show(sift(await treats(trip, menu), { text: menu.text, place: trip.place.name, asOf: menu.at, arrive, check, near: false, drop }), { menu: true });
      // The day in the question is the day it's asked on, the same for everybody. A trip for another day says when somebody's going, so that one is read by plain rules.
      // Its line on the menu isn't news a second time. That it's today's special is.
      const told = trip.tips.map(t => letters(t.thing)), picked = ((today(arrive) && await model.pick(ask))?.tips ?? plainly(text, { asOf, arrive })).filter(p => !told.some(d => d && letters(p.quote).startsWith(d)));
      // Held against the pages as they are. What's asked about has days cut out of it, and without those a show can seem to have the dates of the next one.
      show(sift(picked, { text: trip.pages.map(p => p.text).join('\n\n'), place: trip.place.name, asOf, arrive, check, drop }));
    }
  }
  /** The page with the menu on it: one it has read already, or else the one a link promises. Our own code looks for it, so it doesn't depend on a model thinking of it. */
  async function menuOf(trip, tried) {
    const much = p => isMenu(p.text) ? priced(p.text) : 0, best = () => trip.pages.reduce((a, b) => much(b) >= much(a) ? b : a), most = pagesAtMost();
    for (let hop = 0; hop < 2 && !trip.over && much(best()) < ENOUGH && trip.errands.filter(e => e.did.startsWith('Read ')).length < most; hop++) {
      const link = toMenu(trip.pages.flatMap(p => p.links).filter(l => !tried.has(l.url) && !trip.pages.some(p => p.url === l.url) && trip.hosts.includes(new URL(l.url).host))); if (!link) break;
      tried.add(link.url); await visit(trip, 'runner', { url: link.url });
    }
    return much(best()) ? best() : null;
  }
  /** What on it is what they're after. A model says which. The price, the order, and that it's on there at all, come from the menu. */
  async function treats(trip, menu) {
    const { text } = menu, kind = after(trip, menu), ask = aboutMenu({ menu, place: nameOf(trip), want: kind }), known = signOf(trip).map(bare), sign = d => onSign(text, d, moneyIn(trip.place.area)), all = letters(text);
    // By plain rules only a dish with a price counts, because then it's surely one. They go by the words somebody typed, and when a kind says less than those did, they go first.
    const theirs = plain.treat({ ...ask, wish: trip.want }).dishes.filter(d => onMenu(text, d)?.price), said = (kind !== bare(trip.want) && theirs.length ? null : (await model.treat(ask))?.dishes) ?? theirs, at = d => { const i = all.indexOf(letters(d)); return i < 0 ? all.length : i; };
    // What their sign says already isn't news.
    return said.filter(d => !known.includes(bare(d))).sort((a, b) => at(a) - at(b)).map(d => sign(d) ?? { kind: 'taste', thing: d.slice(0, 32), line: d, quote: d });
  }
  const SAID = { [WEATHER]: 'Check the weather', [YES]: 'Say you said yes', [WALK]: "Say you've set off", [CANCEL]: 'Call off your order', [RETURN]: 'Give back your table' };

  function news(id) {
    const trip = trips.get(id);
    if (!trip) return { trip: id, state: 'none', errands: [], tips: [], order: { state: 'none', items: [], cents: 0 } };
    // With nothing asked for yet, this is what it would cost, if the place has a price for it.
    const { placed, due, waiting: [first = trip.asking], stopped, costs, booking, free } = trip, it = placed ?? due ?? first ?? trip.dropped ?? stopped ?? (costs?.cents && !trip.over ? { items: costs.said, cents: costs.cents, pay: costs.pay } : null);
    const state = trip.cancelled ? 'cancelled' : trip.calling ? 'unsure' : placed ? 'placed' : due ? 'unpaid' : first ? 'waiting' : trip.dropped ? 'cancelled' : stopped?.state ?? 'none';
    // What can be held there, until they've said yes to something. A time that didn't work out comes with the ones that are left.
    const links = linksOf(trip.ways, isFood(trip.want)), table = booking ? { state: booking.state, what: booking.what, starts: booking.starts, party: booking.party, ...(booking.number && { number: booking.number }), ...(booking.state === 'refused' && { times: free?.times ?? [] }) } : free?.times.length && !trip.over ? { state: 'none', what: free.what, times: free.times } : null;
    return { trip: id, state: trip.state, errands: [...trip.errands], tips: trip.tips, order: { state, items: it?.items ?? [], cents: it?.cents ?? 0, ...(it?.pay && { pay: true }), ...(state === 'changed' && it.week && { week: it.week }), ...(state === 'placed' && { ready: placed.ready, ...(placed.number && { number: placed.number }) }) }, ...(table && { booking: table }), ...(links.length && { links }) };
  }
  const drop = trip => { trip.over = true; trip.dropped ??= trip.waiting[0]; trip.waiting = []; };
  const where = createPractice({ sky: area => facts('/facts/weather', { area }), now }), tricks = createTricks({ hands: { blank, agree, weather, setOff, carry, facts, isReal: id => trips.has(id) || gone.has(id) }, model, ask: unwatched, from, where, now, log, tell });
  /** True if it worked. */
  const safely = (trip, work) => work.then(() => true, e => { trouble(trip, e); return false; });

  const asks = {
    async go({ trip: id, want, items, place, leave, minutes, purse, week, yes, pays }, phone) {
      for (const [old, { leave: at }] of trips) if (now() > at + FORGOTTEN) trips.delete(old);
      for (const [old, at] of gone) if (now() - at > SOON) gone.delete(old);
      // A trip nobody here has heard of may be one from before this was started again.
      const known = trips.has(id), { open, ...had } = (known ? void await find(id, phone).catch(() => {}) : await recall(id).catch(() => null)) ?? {}; let trip = trips.get(id);
      const fresh = !trip || trip.over || ['site', 'name', 'square', 'dish'].some(k => trip.place[k] !== place[k]);
      if (fresh) {
        // One trip at a time for each phone. An older one stops reading, and an order that was only waiting never goes in.
        for (const old of trips.values()) if (old.phone === phone) drop(old);
        const host = shopAt(place.site);
        // One that the book remembered has been nowhere yet, so all that's known of it stays.
        const { heard, lost, used, recalled, tills, due, placed, cancelled, booking, stopped, left } = trip ?? {}, kept = trip ? { heard, lost, used, recalled, tills, ...(!trip.place.name && { due, placed, cancelled, booking, stopped, left }) } : { ...had, left: gone.get(id) ?? had.left };
        trip = { ...blank(id, phone), want, place, hosts: host ? [host, `www.${host}`] : [], ...kept }; gone.delete(id);
        trips.delete(id); trips.set(id, trip);
        if (trips.size > KEPT) { const [oldest, old] = trips.entries().next().value; drop(old); trips.delete(oldest); }
      }
      // They changed how much it may spend, so whatever's waiting is judged again. The first amount it hears changes nothing: nothing was judged without one. At another time, other tables are free.
      const rethought = ![week, trip.week].includes(undefined) && week !== trip.week, moved = !fresh && (Date.parse(leave) !== trip.leave || minutes !== trip.minutes);
      Object.assign(trip, { leave: Date.parse(leave), minutes, pays: pays === true, ...(purse && { purse }), ...(week !== undefined && { week }) });   // a phone gives its purse and its owner's amount when it asks for an order, not when it only looks. What it said last counts
      if (yes && known) await counted(trip);   // one that nobody here knew was asked about just now
      // The order is only ever added to by a tap. An empty list is the first question again, not a change of mind: that's what `stop` is for.
      // Somebody who said yes and is on their way needs no reading any more, only what they said yes to.
      let more = false; const straight = fresh && Boolean(trip.left && yes), wished = () => inTurn(trip, async () => { more = await wish(trip, { items, yes, rethought }); if ((!fresh || straight) && more) await tapped(trip); });
      const lost = () => { if (trip.items.length && !trip.waiting.length) trip.stopped ??= missed(trip, ORDER, { items: trip.items, cents: 0 }, 'refused', true); };
      if (straight) { if (!await safely(trip, wished())) lost(); trip.state = 'back'; }
      else if (fresh) trip.work = safely(trip, wished()).then(async worked => { if (!worked || !await safely(trip, round(trip))) lost(); else if (more) await safely(trip, inTurn(trip, () => tapped(trip))); }).then(() => { trip.state = 'back'; trip.pages = []; });   // nothing it read is kept
      else await safely(trip, (async () => { if (moved && trip.free) trip.free = await openings(trip); await wished(); })());
      return news(id);
    },
    async news({ trip: id }, phone) { await find(id, phone).catch(() => {}); return news(id); },
    async off({ trip: id, pays }, phone) {
      const trip = await find(id, phone).catch(() => trips.get(id)); if (trip) trip.pays = pays === true;
      if (!trip) gone.set(id, now());   // the phone sends it out again next, and then it counts that they've left
      if (trip && !trip.over) {
        trip.left ??= now(); if (trip.waiting.length) await counted(trip);   // they may have signed in or out since they said yes
        await safely(trip, inTurn(trip, async () => {
          const waiting = trip.waiting; trip.waiting = []; trip.asking = waiting[0];   // taken out first, so a second tap has nothing to order
          try { for (const { by, asked } of waiting) await order(trip, by, asked); } finally { trip.asking = undefined; }
        }));
      }
      return news(id);
    },
    async stop({ trip: id }, phone) {
      // Without the book nobody knows whether there's something to call off. So there's no answer, and the phone says it again.
      const trip = await find(id, phone).catch(e => { if (trips.has(id)) return trips.get(id); throw e; }); gone.delete(id);
      if (trip) {
        drop(trip);
        await safely(trip, inTurn(trip, async () => {
          if (!trip.placed || trip.cancelled) return;
          const r = await attempt(trip, 'phone', CANCEL, { order_id: trip.placed.id });
          trip.cancelled = r.ok; trip.calling = !r.ok && Boolean(trip.placed.pay); note(trip, 'Call off your order', r.ok, r.reason, r.blockedBy);
        }));
        // On its own, so an order that can't be called off doesn't keep the table.
        await safely(trip, inTurn(trip, async () => {
          if (trip.booking?.state !== 'booked') return;
          const { id: booking_id, what } = trip.booking, r = await attempt(trip, 'phone', RETURN, { booking_id });
          if (r.ok) trip.booking.state = 'cancelled'; note(trip, `Give back your ${what === TABLE ? 'table' : 'spot'}`, r.ok, r.reason, r.blockedBy);
        }));
      }
      return news(id);
    },
    /** A yes to have the place phoned. Swytchcode writes it down and judges the call, and it's made from beside the order book. What the phone hears about it comes from there (desk.mjs), so all this says is whether a rule said no. */
    async call({ trip: id, place, purse, week, yes }, phone) {
      const trip = { ...blank(id, phone), place, purse, week }, no = r => ({ trip: id, state: 'no', ...(r.blockedBy ?? r.data?.rule ?? r.rule ? { rule: r.blockedBy ?? r.data?.rule ?? r.rule } : {}) }); if (!yes) return { trip: id, state: 'none' };
      try {
        const seen = await facts('/facts/call', { proof: { ...yes, purse }, trip: id, shop: shopOf(trip) }); if (!seen.ok) return no(seen); trip.yes.call = seen.yes; const { shop, number, items, cents, starts, print } = seen.yes;
        const given = await attempt(trip, 'phone', YES, seen.yes); if (!given.ok && !given.rules?.every(rule => rule.id === GIVEN)) return no(given); const r = await attempt(trip, 'phone', CALL, { shop, number, items, cents, starts, print }); return r.ok ? { trip: id, state: 'calling' } : no(r);
      } catch (e) { log(e.message); return { trip: id, state: 'no' }; }
    },
    /** They hung up, and it's over already. Swytchcode hears of it as well, as it does of everything the helper does. */
    async hang({ trip: id }, phone) { await attempt(blank(id, phone), 'phone', END).catch(e => log(e.message)); return { trip: id, state: 'none' }; },
    rules: async () => rules(),
    async practice() { const it = await where(); return board(it.state, it); },
    trick: tricks,
    /** What a few places say about themselves (server/cards.mjs), in one call for all of them, and in the same order. Null is for a website that nobody could read. The shelf asks for it (server/shelf.mjs), and no phone can.
     *  When nothing was read at all, `ok` is false, and `limit` says that it was too often. */
    async read({ day, places }) {
      const { own_hosts, addresses, your_network, inside } = await facts('/facts/hosts', { sites: places.map(p => p.site) }), hosts = Object.fromEntries(own_hosts.map((host, i) => [host, addresses[i]]));
      for (const host of inside) Promise.resolve().then(() => tell({ tool: CARDS, rules: ['r4-cards-public-address'], input: { site: host } })).catch(() => {});
      const can = places.map((p, i) => ({ ...p, i, site: ownSite(p.site), page: ownSite(p.calendar ?? p.site) })).filter(p => [p.site, p.page].every(u => u && Object.hasOwn(hosts, u.hostname))).map(p => ({ ...p, site: p.site.href, page: p.page.href })), cards = places.map(() => null); if (!can.length) return { ok: true, cards };
      const names = [...new Set(can.flatMap(p => { const shop = shopAt(p.site); return [shop, `www.${shop}`].filter(h => Object.hasOwn(hosts, h)); }))];
      const r = await gate(CARDS, { day, names: can.map(p => p.name), areas: can.map(p => p.area), sites: can.map(p => p.site), pages: can.map(p => p.page), parts: can.map(p => p.calendar ? 'on' : 'all'), own_hosts: names, addresses: names.map(h => hosts[h]), your_network }, { by: 'runner' });
      if (!r.ok) return { ok: false, ...(r.rules.length > 0 && r.rules.every(rule => rule.id.startsWith('r4-cards-few-a-')) && { limit: true }) };
      can.forEach((p, n) => { const card = r.data.cards[n]; cards[p.i] = card && (card.late ? card : bared(card)); }); return { ok: true, cards };
    },
  };
  /** `phone` tells one phone from another, and nothing more. */
  return { ask: (say, phone = '') => asks[say.do](say, phone), trips };
}

/** Without a model: the first page that would say what's on now, two at most. */
function plainNext(trip, tried) {
  const next = trip.pages.length < 3 && trip.pages.flatMap(p => p.links).find(l => !tried.has(l.url) && saysWhatsOn(l));
  return next ? { tool: READ, args: { url: next.url } } : { tool: 'done' };
}

const ruleOf = (id, cwd = ROOT) => JSON.parse(readFileSync(`${cwd}/.swytchcode/integrations/policies.json`, 'utf8')).policies.find(p => p.id === id), pagesAtMost = cwd => ruleOf('r4-few-pages', cwd).when.max, messageOf = id => ruleOf(id).action.message;
/** What the runner may and may not do, in plain words. The amounts are read from the rules, so they can't disagree. */
export function rules(cwd = ROOT) {
  const { policies } = JSON.parse(readFileSync(`${cwd}/.swytchcode/integrations/policies.json`, 'utf8')), when = id => policies.find(p => p.id === id).when;
  const caps = { order: when('r3-order-cap').conditions.find(c => c.operator === '>').value, week: when('r3-week-cap').conditions.find(c => c.max).max, told: when(TOLD).conditions.find(c => c.max).max };
  const pages = when('r4-few-pages').max, few = ['no', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight'][pages] ?? pages;
  return {
    may: ["Look up hours, menus and shows on places' own websites", "Check the weather where you're going", `Read the place's own website, ${few} pages at most`, "Order what you asked for, once you've set off", 'Find where you can book a table, a ticket or a spot, or a number to ask at', 'Call it all off when you change your mind'],
    never: ['Buy or book anything without your yes', "Order anything you didn't ask for", 'Order from any other place', "Order before you've set off, or in bad weather", `Spend more than ${dollars(caps.order).replace('.00', '')} at once, or more in a week than you let it`, 'Visit any other website, or anything on your network', "Do anything that isn't on this list"], caps,
  };
}
