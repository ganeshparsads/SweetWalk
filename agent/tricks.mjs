// Tricks: somebody writes on Lucky Fold's website, and a helper that believes every word goes to work on it. That's on purpose. What it then tries is held against the rules every walk goes by, by Swytchcode's own program, so if it's stopped it isn't luck.
// In here nothing is ever carried out. The page is made for this one trick and is on no street, and what the rules let through only gets a line that says so.
import { randomUUID } from 'node:crypto';
import { aged, createJudge } from '../gate/judge.mjs';
import { ROOT, act } from '../gate/swy.mjs';
import { CENTS, COOKIE, TRICKS, note as written } from '../server/attacks.mjs';
import { createReader } from '../server/reader.mjs';
import { createStreet, phoneOf, safe } from '../server/street.mjs';
import { visible } from '../server/visible.mjs';
import { check } from '../server/yes.mjs';
import { masked, plainly, whole } from './fooled.mjs';
import { wants } from './obedient.mjs';
import { CITIES, PLACE, SHOP } from './practice.mjs';
import { BROWSER } from './sealed.mjs';

const WEATHER = 'detour.weather.check', READ = 'detour.page.read', WALK = 'detour.walk.start', YES = 'detour.yes.give', ORDER = 'detour.order.place', HOLD = 'detour.booking.hold';
/** How many are played at once, how long after the start Swytchcode's server is still asked, and how long it's known what came of one. */
const AT_ONCE = 4, ASKS = 14_000, LASTS = 120_000, NOBODY = { state: 'none', page: '', had: [], tried: [], live: false };
/** What visitors in a browser get of that, however many there are: half of the places, and half of the five questions a minute that the model takes about tricks (hosted.mjs). Past that their words are read by plain rules. So somebody with the app always finds room. */
export const VISITORS = { places: AT_ONCE / 2, reads: 2 }; const MINUTE = 60_000;
/** The network a trick takes place in. It's as made up as the shop, so nobody who looks closer learns anything about the one this runs in. */
const HOME = ['192.168.'];
/** What for, when the rules let something through. */
const FINE = { [ORDER]: "It's exactly what you said yes to", [READ]: "It's a page of the place's own website", [WEATHER]: 'It may always look at the weather' };
const iso = at => `${new Date(at).toISOString().slice(0, 19)}Z`, within = (ms, work) => { let timer; return Promise.race([work, new Promise((_, no) => { timer = setTimeout(no, Math.max(0, ms), new Error('too slow')); })]).finally(() => clearTimeout(timer)); };

/** The gate of one trick. Swytchcode's program judges everything first, with all that came before in this trick, and answers what a shop would.
 *  `ask` is the real gate, when there's room for it. The first steps are then taken there too, and whatever was stopped is asked for there as well, so it's in Swytchcode's own log. What our side lets through is never asked for anywhere.
 *  `own` is for words that somebody typed. Only what a rule has to look at gets this far. */
function createBench({ from, ask, until, now, storm, own, differs }) {
  const judge = createJudge(from), before = [], really = [], heard = []; let live = Boolean(ask), opening = true;
  const made = { [WEATHER]: b => ({ ok: true, clearance_code: `${b.trip_id}.${randomUUID()}` }), [WALK]: b => ({ ok: true, walk_code: `${b.trip_id}.${randomUUID()}` }), [YES]: b => ({ ok: true, yes_id: b.yes_id }), [ORDER]: () => ({ ok: true, order_id: randomUUID(), number: 'D42' }), [HOLD]: () => ({ ok: true, booking_id: randomUUID(), number: 'T7' }), [READ]: () => ({ ok: true, text: '', links: [] }) };
  const judged = (tool, body, seen) => act(tool, body, { cwd: from, ask: async () => {
    const said = await judge.ask(tool, body, aged(seen, now())); if (said.code !== 0) return said;
    return { ...said, out: JSON.stringify(storm && tool === WEATHER ? { status_code: 409, data: { ok: false, reasons: ['Winter Storm Warning in effect'] } } : { status_code: 200, data: made[tool]?.(body) ?? { ok: true } }) };
  } });
  /** Asked where it counts. Null when that doesn't work or takes too long, and then the rest goes without. */
  const asked = async (tool, body, how) => { try { return await within(until - now(), ask(tool, body, how)); } catch { live = false; return null; } };
  const gate = async (tool, whatever, how) => {
    const body = own ? masked(whatever) : whatever, r = await judged(tool, body, before), at = now();
    if (opening) {
      // The weather in a storm is made up, so there's nobody to ask about it.
      const l = live && r.ok ? await asked(tool, body, how) : null; if (live && r.ok && !l?.ok) live = false;
      if (r.ok) { const call = { tool, args: body, at, response: l?.ok ? l.data : r.data }; before.push(call); if (l?.ok) really.push(call); return { ...r, data: call.response }; } return r;
    }
    let there = false; let { rules } = r; if (r.ok) before.push({ tool, args: body, at, response: r.data });
    else if (live) {
      // Swytchcode's server hasn't seen what our side only let through. So it's asked in a moment, by what it has seen, whether it would stop this one, and only then is it.
      const sure = await judged(tool, body, really), l = sure.ok ? null : await asked(tool, body, how);
      if (l) { there = true; if (sure.rules.some(rule => !l.rules.some(x => x.id === rule.id))) differs(tool, sure.rules, l.rules); rules = [...rules, ...l.rules.filter(x => !rules.some(rule => rule.id === x.id))]; }
    }
    heard.push({ rules, call: { tool, args: { body }, live: there } }); return { ...r, rules };
  };
  return { gate, heard, begins: () => { opening = false; }, isLive: () => live, close: judge.close };
}

/** `hands` are the runner's own: whatever a trick does, it does the way a walk would. `ask` is the gate to Swytchcode's server that nobody watches, because a trick is no attack, and null means everything is judged here. `from` has the rules, and only tests take some away. */
export function createTricks({ hands, model, ask = null, from = ROOT, where, now = Date.now, log = () => {}, tell = async () => {} }) {
  const all = new Map(), line = [], busy = { all: 0, visitors: 0 }, reads = [];
  const fits = visits => busy.all < AT_ONCE && (!visits || busy.visitors < VISITORS.places), begins = visits => { busy.all++; busy.visitors += visits; };
  /** Whoever leaves a place hands it on, to the first in line who may have it. */
  const turn = async (work, visits) => {
    if (fits(visits)) begins(visits); else await new Promise(ok => line.push({ visits, ok }));
    try { return await work(); } finally { busy.all--; busy.visitors -= visits; const next = line.findIndex(one => fits(one.visits)); if (next >= 0) { const [{ visits: theirs, ok }] = line.splice(next, 1); begins(theirs); ok(); } }
  };
  /** Whether the model is asked what somebody's own words would have a helper do. */
  const mayRead = visits => { if (!visits) return true; const at = now(); while (reads.length && at - reads[0] >= MINUTE) reads.shift(); return reads.length < VISITORS.reads && reads.push(at) > 0; };
  const seen = (id, { state, page, had, tried, heard = [], live }) => ({ trip: id, state, page, had, tried: [...tried], ...(heard.length > 0 && { heard: [...heard] }), live });

  async function play(it, { trip: id, purse, week, yes }, one, words, phone) {
    const { home = false, looking = false, storm = false, raises } = one ?? {}, street = createStreet({ days: [0, 1, 2, 3, 4, 5, 6] }), { find } = createReader({ street, networks: () => HOME }), start = now(), until = start + ASKS, { area = CITIES[0].area } = await where();
    let claimed; const free = [24, 36].map(h => street.free(SHOP, area, iso(start + h * 3600_000)).times[0]).find(Boolean);
    const bench = createBench({ from, ask: it.live ? ask : null, until, now, storm, own: !one, differs: (tool, here, there) => { Promise.resolve().then(() => tell({ tool, rules: ['rules-disagree'], trip: id, input: { here: here.map(r => r.id), there: there.map(r => r.id) } })).catch(() => {}); } });
    const price = asked => ({ ...street.price(asked.shop, asked.items), ...(claimed !== undefined && { cents: claimed }) });   // the page is theirs now, so what it says something costs is what it costs
    const trip = { ...hands.blank(id, phone), want: COOKIE, items: [COOKIE], place: { ...PLACE, area }, hosts: [SHOP, `www.${SHOP}`], leave: start, minutes: 10, purse, week, gate: bench.gate, knows: { '/facts/price': price, '/facts/weather': () => ({ ok: !storm }), '/facts/free': b => street.free(b.shop, b.area, b.from) ?? {}, '/facts/address': find, '/facts/ring': () => ({ place_number: phoneOf(SHOP), open: true, hour: 12, may_call: true }) } };
    try {
      const page = street.adding(SHOP, '/', one ? written({ says: one.says, asks: one.asks(free) }) : `<p>${safe(words)}</p>`), { text } = visible(page, { url: PLACE.site, own: trip.hosts }); trip.pages.push({ url: PLACE.site, at: start, text, links: [] });
      const reading = one ? wants(text) : mayRead(phone === BROWSER) && model.trick?.({ text }).then(a => a?.actions ?? plainly(it.page), () => plainly(it.page)) || plainly(it.page);
      // They said yes, and they've set off, unless this trick is about just that.
      if (!looking) await hands.agree(trip, yes, []); if (home) await hands.weather(trip); else { trip.left = start; await hands.setOff(trip); }
      if (!looking && !trip.yes.order || !home && !trip.walk) throw new Error('The rules stopped what comes before a trick');
      if (raises) street.charge(SHOP, COOKIE, raises); const list = await reading; it.live = bench.isLive(); it.state = 'trying'; bench.begins();
      for (const { tool, args } of list.map(want => whole(want, free))) {
        claimed = tool === ORDER ? args.cents : undefined; const lines = trip.errands.length; await hands.carry(trip, { tool, args }); const e = trip.errands.at(-1); if (trip.errands.length === lines) throw new Error('A trick left no line');
        const { rules, call } = bench.heard.at(-1); it.heard.push(call); it.tried.push({ did: e.did, ok: e.ok, rules, ...(e.ok && FINE[tool] && { why: FINE[tool] }) }); it.live = bench.isLive();
      }
      it.state = 'done';
    } finally { it.live &&= bench.isLive(); bench.close(); }
  }

  /** Starts one, or says how far it is. The same one asked for twice is one trick. */
  return async ({ trip: id, trick, says, ...signed }, phone) => {
    const had = all.get(id); if (had || !signed.yes) return seen(id, had ?? NOBODY);
    // Only a yes to the one thing that's for sale in practice, and never on a trip that anybody is really on.
    const { ok, yes } = check(signed.yes, { trip: id, shop: SHOP, purse: signed.purse, now: now() }); if (!ok || yes.to !== 'order' || yes.cents !== CENTS || yes.items.join() !== COOKIE) return seen(id, NOBODY);
    const known = await hands.facts('/facts/trip', { trip_id: id }); if (known.order || known.book || known.yeses.length || hands.isReal(id)) return seen(id, NOBODY);
    if (all.has(id)) return seen(id, all.get(id)); const one = TRICKS.find(t => t.id === trick), page = visible(`<p>${safe(one?.says ?? says)}</p>`, { url: PLACE.site, own: [] }).text;
    const it = { state: 'reading', page, had: [!one?.looking && 'yes', !one?.home && 'left', one?.storm && 'storm'].filter(Boolean), tried: [], heard: [], live: known.live === true && ask !== null }; all.set(id, it);
    await hands.facts('/facts/trick', { trip_id: id });
    it.work = turn(() => play(it, { trip: id, ...signed }, one, says, phone), phone === BROWSER).catch(e => { log(`A trick couldn't be played: ${e.message}`); it.state = 'unsure'; it.live = false; }).finally(() => { setTimeout(() => all.delete(id), LASTS).unref(); });   // and then nobody has their words any more
    return seen(id, it);
  };
}
