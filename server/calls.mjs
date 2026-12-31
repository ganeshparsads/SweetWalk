// A call to a place, to order ahead there: the yes somebody signs for it, the book of calls, and how Retell AI is asked to make one. What the voice says is in voice.mjs.
// It sits beside the order book and never in the container (desk.mjs), because it has Retell's key and the number of our own phone. So the container never hears either, nor a word of what was said on a call.
// It believes nobody. What starts a call is a yes that it has seen signed by itself, and then exactly what that yes says. Swytchcode has judged the same by its own rules before, and both have to let it through.
// For now the only place there is one for is the made-up shop, and what rings is our own phone. The number that's dialed is a setting of the server's. What a phone, a page or a model says about a number is only ever compared.
import { createHmac } from 'node:crypto';
import { numberOf } from '../agent/links.mjs';
import { keyFor } from '../agent/sealed.mjs';
import { WHY as MONEY, LIMITS as SPEND, limit } from './book.mjs';
import { GOOD, MOST, NOT, check, read } from './callyes.mjs';
import { createStreet, isOpen, phoneOf } from './street.mjs';
import { HOST, asked, heard, isTheirs } from './voice.mjs';
import { shopOf } from './yes.mjs';

const MINUTE = 60_000, HOUR = 60 * MINUTE, DAY = 24 * HOUR, CALLS = 'detour runner 1 calls', street = createStreet();
/** The places that can be called. Our own phone rings for each of them. A real one doesn't belong in here before there's another way to its number than the settings, and Swytchcode has a rule of its own that says the same (r6-only-our-phone). */
export const PLACES = new Set(['luckyfold.example']);
/** How long an entry stays, how long after a call began or ended somebody waits for the report, and how long the words are there for a phone that's asking: a day until it first does, and then a minute. */
export const KEPT = 8 * DAY, WAITS = { all: 6 * MINUTE, ended: 2 * MINUTE }, TOLD = MINUTE;
/** What a call may cost counts toward the week that orders count in, by the order book's own numbers. */
const WEEK = 7 * DAY, OVER = ['r3-week-cap', 'r3-own-week', 'r3-told-past-fifty'];
/** How often in a day, by the names of Swytchcode's rules. The book counts for itself, and test/calls.test.mjs holds the two together. */
export const LIMITS = { 'r3-few-calls': 3, 'r3-one-call-a-place': 1, 'r3-few-calls-a-place': 5, 'r3-calls-everyone': 7 }, HOURS = [8, 21];
export const WHY = {
  ...NOT, 'r9-one-yes': 'A yes counts once',
  'r6-only-our-phone': 'Only the made-up shop can be called for now', 'r6-own-number': "Only at the place's own number", 'r6-may-be-called': 'They asked us not to call', 'r5-while-open': "They're closed", 'r5-decent-hours': 'Only between 8 in the morning and 9 in the evening',
  'r3-known-price': 'No order without a price', 'r3-order-cap': 'At most $25 an order', ...Object.fromEntries(OVER.map(rule => [rule, MONEY[rule]])), 'r3-one-order': 'One order a trip', 'r3-one-call': 'One call a trip', 'r3-few-calls': 'At most three calls a day', 'r3-one-call-a-place': 'One call a day to the same place', 'r3-few-calls-a-place': 'They had enough calls from us today', 'r3-calls-everyone': 'Enough calls for today',
  'call-signed-in': 'Only when you are signed in',
};

const LIVE = ['asking', 'calling', 'talking'], RESULTS = ['ordered', 'refused', 'nobody', 'unsure', 'off', 'failed'], either = all => all.map(s => `'${s}'`).join(', ');
const SCHEMA = [
  // `result` is empty until somebody knows. `off` is that they hung up, `read` that the report has been counted, `wipe` that it still has to go at Retell (1) or has gone there (2), `told` when the words first went to the phone, and `next` when there's something to do. `week` is what they let the helper spend in one, `sum` what they were told it comes to, and `counted` what this one takes out of it.
  `CREATE TABLE IF NOT EXISTS calls (yes TEXT PRIMARY KEY, trip TEXT NOT NULL, purse TEXT NOT NULL, shop TEXT NOT NULL, number TEXT NOT NULL, items TEXT NOT NULL, cents INTEGER NOT NULL CHECK (cents BETWEEN 1 AND ${MOST}), starts TEXT NOT NULL, name TEXT NOT NULL, print TEXT NOT NULL, week INTEGER NOT NULL, sum INTEGER NOT NULL, counted INTEGER NOT NULL DEFAULT 0, given INTEGER NOT NULL,
    state TEXT NOT NULL CHECK (state IN ('heard', ${either(LIVE)}, 'over')), result TEXT NOT NULL DEFAULT '' CHECK (result IN ('', ${either(RESULTS)})), id TEXT NOT NULL DEFAULT '', off INTEGER NOT NULL DEFAULT 0, read INTEGER NOT NULL DEFAULT 0, total INTEGER NOT NULL DEFAULT 0, ready TEXT NOT NULL DEFAULT '', words TEXT NOT NULL DEFAULT '', told INTEGER NOT NULL DEFAULT 0, wipe INTEGER NOT NULL DEFAULT 0,
    opened INTEGER NOT NULL DEFAULT 0, changed INTEGER NOT NULL, next INTEGER NOT NULL DEFAULT 0, tries INTEGER NOT NULL DEFAULT 0, CHECK (result <> 'ordered' OR total BETWEEN 1 AND cents)) STRICT`,
  "CREATE UNIQUE INDEX IF NOT EXISTS one_call_a_trip ON calls (trip) WHERE state <> 'heard'",
  'CREATE TABLE IF NOT EXISTS quiet (phone TEXT PRIMARY KEY, at INTEGER NOT NULL) STRICT',
];
const word = v => typeof v === 'string' ? v : '', iso = at => `${new Date(at).toISOString().slice(0, 19)}Z`, isZone = zone => { try { new Intl.DateTimeFormat('en-US', { timeZone: zone }); return zone !== ''; } catch { return false; } }, isUS = n => /^\+1\d{10}$/.test(n) && numberOf(n) !== null;
/** Nobody asks Retell the same thing again after this many tries without the owner hearing of it. */
const QUIET = 6;

/** `retell` is what a call needs: `key` and `agent` at Retell, `number` that it's from there, `phone` that rings, the time `zone` of that phone, and `hook`, where Retell sends its reports. With any of them missing or odd there are no calls, and everything else is as it was.
 *  `purseOf` makes what the rules know a purse by, `together` has every purse of the same person (people.mjs), `isIn` says whether they're signed in, `ordered` whether there's an order on a trip, and `used` what the week of some purses has come to, calls and all (book.mjs). `tell` hears of everything that wasn't right. */
export function createCalls({ storage, key, now = Date.now, purseOf, together = purse => [purse], isIn = () => false, ordered = () => false, used = purses => calls.spent(purses), tell = () => {}, retell = {}, send = (url, init) => fetch(url, init), patience = 10_000 }) {
  const { key: theirs = '', agent = '', number: from = '', phone = '', zone = '', hook = '' } = retell, on = /^[\w-]{8,200}$/.test(theirs) && /^[\w-]{8,100}$/.test(agent) && isUS(from) && isUS(phone) && from !== phone && isZone(zone) && /^https:\/\/[a-z\d.-]+\/calls$/.test(hook);
  const all = (q, ...v) => storage.sql.exec(q, ...v).toArray(), one = (q, ...v) => { const r = all(q, ...v)[0]; return r && { ...r, items: r.items && JSON.parse(r.items) }; }; let secret, noted = -Infinity;
  storage.transactionSync(() => { for (const line of SCHEMA) all(line); });
  const seal = text => createHmac('sha256', secret ??= keyFor(CALLS, key)).update(text).digest('base64url'), tag = yes => seal(`call ${yes}`), rings = () => seal(`phone ${phone}`);
  const change = (yes, what) => { all(`UPDATE calls SET ${Object.keys(what).map(k => `${k} = ?`).join(', ')} WHERE yes = ?`, ...Object.values(what), yes); return at(yes); }, at = yes => one('SELECT * FROM calls WHERE yes = ?', yes), made = trip => one("SELECT * FROM calls WHERE trip = ? AND state <> 'heard'", word(trip));
  /** What the owner gets to read: which place, and numbers. Never what was ordered, for whom, or a word that was said. */
  const warn = (rule, { purse = null, shop, cents } = {}, more = {}) => tell({ what: 'A call', rule, who: purse, input: { ...(shop && { shop }), ...(Number.isInteger(cents) && { cents }), ...more } });
  const no = (rule, row) => { warn(rule, row); return { ok: false, rule, why: WHY[rule] }; };

  /** The day and the time of the clock where our phone is. That's where the shop is, for a call. */
  const clock = ms => { const { year, month, day, hour, minute } = Object.fromEntries(new Intl.DateTimeFormat('en-US', { timeZone: zone, hourCycle: 'h23', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit' }).formatToParts(ms).map(p => [p.type, p.value])); return { day: `${year}-${month}-${day}`, time: `${hour}:${minute}`, hour: Number(hour) }; };
  const isDecent = ms => { const { hour } = clock(ms); return hour >= HOURS[0] && hour < HOURS[1]; }, isUp = (shop, ms) => { const { day, time } = clock(ms); return isOpen(shop, day, time); }, isQuiet = () => Boolean(all('SELECT 1 AS n FROM quiet WHERE phone = ?', rings()).length);
  /** The first limit that one more call would be past, or null. Every call that was begun counts, whatever came of it. */
  function full({ purse, shop }) {
    const since = now() - DAY, mine = together(purse), by = mine.map(() => '?').join(', '), n = (q, ...v) => all(`SELECT count(*) AS n FROM calls WHERE state <> 'heard' AND opened > ? ${q}`, since, ...v)[0].n;
    const had = { 'r3-few-calls': n(`AND purse IN (${by})`, ...mine), 'r3-one-call-a-place': n(`AND shop = ? AND purse IN (${by})`, shop, ...mine), 'r3-few-calls-a-place': n('AND shop = ?', shop), 'r3-calls-everyone': n('') };
    return Object.keys(LIMITS).find(rule => had[rule] >= LIMITS[rule]) ?? null;
  }
  /** Which limit on money it would be past, or null. Until it's known what it came to, a call counts with the most it may cost, together with everything that was ordered on all of their devices. */
  const dear = ({ purse, cents, week, sum }) => { const theirs = used(together(purse)) + cents, is = { 'r3-week-cap': theirs > SPEND['r3-week-cap'], 'r3-own-week': theirs > week, 'r3-told-past-fifty': theirs > SPEND['r3-told-past-fifty'] && theirs > sum }; return OVER.find(rule => is[rule]) ?? null; };
  /** Why that place can't be called for them now, or null. */
  const wrong = ({ purse, shop }, starts = now()) => !on || !PLACES.has(shop) ? 'r6-only-our-phone' : !isIn(purse) ? 'call-signed-in' : isQuiet() ? 'r6-may-be-called' : !isDecent(now()) ? 'r5-decent-hours' : !isUp(shop, now()) || !isUp(shop, starts) ? 'r5-while-open' : full({ purse, shop });

  /** One request. `said` is what Retell answered, and `no` that it surely did nothing, with its number for why. With neither, nobody can tell what came of it. */
  async function ask(method, path, body) {
    let r, said; try { r = await send(HOST + path, { method, redirect: 'manual', signal: AbortSignal.timeout(patience), headers: { authorization: `Bearer ${theirs}`, ...(body && { 'content-type': 'application/json' }) }, ...(body && { body: JSON.stringify(body) }) }); said = r.status === 204 ? {} : await r.json(); } catch { return {}; }
    if (r.status >= 200 && r.status < 300) return { said: said ?? {} }; return r.status >= 400 && r.status < 500 && r.status !== 408 ? { no: r.status } : {};
  }
  /** What's known for good. Whom it was for, what they wanted and the number they saw are gone from here on, and so is what it took out of their week, unless somebody took the order. */
  const finish = (row, result, more = {}) => change(row.yes, { state: 'over', result, name: '', items: '[]', number: '', counted: 0, changed: now(), next: row.id && row.wipe !== 2 ? now() : 0, wipe: row.wipe || (row.id ? 1 : 0), tries: 0, ...more });
  /** Rings the phone. The same key goes along both times, so an answer that got lost is asked for once more and nobody is called twice. After that nobody asks again: whether it rang, only a report can say. */
  async function ring(yes) {
    const row = at(yes), body = asked({ tag: tag(yes), name: row.name, place: street.called(row.shop), items: row.items, starts: row.starts, cents: row.cents }, { from, to: phone, agent, zone, hook });
    let r = await ask('POST', '/v2/create-phone-call', body); if (!r.said && !r.no) r = await ask('POST', '/v2/create-phone-call', body);
    if (r.no) { warn('call-said-no', row, { said: r.no }); return finish(at(yes), 'failed'); }
    const id = r.said?.call_id, is = at(yes); if (is.state === 'asking') change(yes, { state: 'calling' }); if (typeof id === 'string' && /^[\w-]{1,100}$/.test(id) && !is.id) change(yes, { id }); return at(yes).off ? end(at(yes)) : at(yes);
  }
  /** Hangs up. Retell says no to that only when the call is over. When it says nothing, it's asked again a few seconds later, and three minutes are the end of it anyway. */
  async function end(row) {
    if (!row.id || !LIVE.includes(row.state)) return row; const r = await ask('POST', `/v2/stop-call/${row.id}`), is = at(row.yes); if (!LIVE.includes(is.state)) return is;
    return r.said || [400, 404, 422].includes(r.no) ? change(row.yes, { state: 'over', changed: now(), next: now() + WAITS.ended }) : change(row.yes, { next: now() + 5000 });
  }
  /** Nobody reported in time. A call without a report is never an order. */
  const late = row => { const until = row.state === 'over' ? row.changed + WAITS.ended : row.opened + WAITS.all; return row.result || row.state === 'heard' || now() < until ? row : (row.off || warn('call-no-report', row), finish(row, row.off ? 'off' : 'unsure')); };
  /** What a report comes to. It's only an order when somebody took it, said what it comes to and when it's ready, and that's no more than the yes said. */
  function counts(row, r) {
    if (r.nobody) return { result: 'nobody' }; const fits = r.cents !== null && r.cents >= 1 && r.cents <= row.cents && r.minutes !== null;
    if (r.outcome === 'accepted' && fits) return { result: 'ordered', total: r.cents, counted: r.cents, ready: iso(now() + r.minutes * MINUTE) }; if (r.outcome === 'accepted') warn('call-odd-report', row, { most: row.cents, ...(r.cents !== null && { cents: r.cents }) });
    // They took it, and nobody knows for how much. Then it counts with the most.
    return { result: row.off ? 'off' : r.outcome === 'refused' ? 'refused' : 'unsure', counted: r.outcome === 'accepted' ? row.cents : 0 };
  }
  /** The call that a report is about when Retell's answer got lost, so nobody here knows what it's called there. What we called it goes along with every report. */
  const unheard = mark => mark ? all("SELECT yes FROM calls WHERE id = '' AND state <> 'heard'").map(({ yes }) => at(yes)).find(row => tag(row.yes) === mark) : undefined;
  const wiped = async row => { const r = await ask('DELETE', `/v2/delete-call/${row.id}`), tries = row.tries + 1; if (r.said) return change(row.yes, { wipe: 2, next: 0 }); if (tries === QUIET) warn('call-not-wiped', row); return change(row.yes, { tries, next: now() + Math.min(60, 2 ** row.tries) * MINUTE }); };

  const calls = {
    on,
    /** What a phone says, before anybody else hears of it. A yes to a call is checked here, and what it's to is kept for as long as it's good. */
    hear(say) {
      calls.tidy(); if (!on || say?.do !== 'call' || !say.yes) return; const purse = purseOf(word(say.purse)), shop = shopOf(say.place), r = check(say.yes, { trip: say.trip, shop, purse: say.purse, now: now() });
      if (!r.ok) { no(r.rule, { purse, shop }); return; } const { yes_id, trip_id, items, cents, starts, number, told = 0, print } = r.yes; if (at(yes_id)) return;   // sent again, because an answer got lost on the way
      all("DELETE FROM calls WHERE trip = ? AND state = 'heard'", trip_id);
      all("INSERT INTO calls (yes, trip, purse, shop, number, items, cents, starts, name, print, week, sum, given, state, changed) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'heard', ?)", yes_id, trip_id, purse, shop, number, JSON.stringify(items), cents, starts, r.name, print, limit(say.week), told, Date.parse(read(say.yes.say).at), now());
    },
    /** What Swytchcode's rules have to know and only somebody out here does. It's about the place and our phone, and not about anybody. */
    facts(trip) {
      const row = one("SELECT * FROM calls WHERE trip = ? AND state = 'heard'", word(trip)); if (!on || !row) return {};
      return { place_number: PLACES.has(row.shop) ? phoneOf(row.shop) : '', open: isUp(row.shop, now()) && isUp(row.shop, Date.parse(row.starts)), hour: clock(now()).hour, may_call: !isQuiet() };
    },
    /** Writes a call down, if there's a yes to exactly that and it's within every limit, and has it made. All in one step, so of any number at the same instant only as many get through as there's room for. Asked again for the same yes it says how that one stands, and nobody is called twice. */
    async place(said) {
      const r = storage.transactionSync(() => {
        const row = at(word(said.yes)), exactly = x => JSON.stringify([x.trip, x.shop, x.number, x.items, x.cents, x.starts, x.print]); if (!row || !on) return no('r9-ten-minutes', { shop: word(said.shop) });
        if (row.state !== 'heard') return exactly({ ...row, number: said.number, items: said.items }) === exactly(said) ? { ok: true } : no('r9-one-yes', row);
        if (now() - row.given > GOOD) return no('r9-ten-minutes', row); if (exactly(row) !== exactly(said)) return no('r9-exactly-that-call', row); if (ordered(row.trip)) return no('r3-one-order', row); if (made(row.trip)) return no('r3-one-call', row);
        const rule = wrong(row, Date.parse(row.starts)) ?? (row.number !== phoneOf(row.shop) ? 'r6-own-number' : !street.price(row.shop, row.items) ? 'r3-known-price' : dear(row)); if (rule) return no(rule, row);
        change(row.yes, { state: 'asking', counted: row.cents, opened: now(), changed: now(), next: now() + WAITS.all }); return { ok: true, fresh: true };
      });
      if (r.fresh) await ring(said.yes); return r.ok ? { ok: true, state: 'calling' } : r;
    },
    /** Their phone wants it over, and that's all it takes. Where Swytchcode is still thinking about it, the yes is gone, and then nobody is called. */
    async hang(trip) { const row = made(trip); if (!row) return calls.drop(trip); if (!LIVE.includes(row.state)) return; await end(change(row.yes, { off: 1 })); },
    /** What the calls of these purses take out of their week. */
    spent: purses => all(`SELECT coalesce(sum(counted), 0) AS cents FROM calls WHERE state <> 'heard' AND opened > ? AND purse IN (${purses.map(() => '?').join(', ')})`, now() - WEEK, ...purses)[0].cents,
    /** Whether a trip has a call that may have ordered something. */
    holds: trip => { const row = made(trip); return Boolean(row) && !['refused', 'nobody', 'failed'].includes(row.result); },
    isOff: trip => Boolean(made(trip)?.off),
    /** Whether somebody said yes to one and it isn't made yet. */
    asked: trip => Boolean(one("SELECT * FROM calls WHERE trip = ? AND state = 'heard'", word(trip))),
    /** One that came to nothing, because a rule said no or nobody answered. */
    drop: trip => { all("DELETE FROM calls WHERE trip = ? AND state = 'heard'", word(trip)); },
    /** Whose call that is, by the fingerprint the rules know them by, or null. */
    who: trip => (made(trip) ?? one("SELECT * FROM calls WHERE trip = ? AND state = 'heard'", word(trip)))?.purse ?? null,
    /** What a phone hears about the call on its own trip. When there's none and it says where it is, it hears whether there could be one, and then the number is there to show, with what their week has come to so far. The words of a call are handed out once, and a minute later they're gone. */
    how({ trip, place, purse }) {
      let row = made(trip); if (!row) { const shop = place && shopOf(place), can = place && purse && !ordered(trip) && wrong({ shop, purse: purseOf(purse) }) === null; return { trip, state: 'none', ...(can && { call: { by: 'site', number: numberOf(phoneOf(shop)) }, used: used(together(purseOf(purse))) }) }; }
      row = late(row); if (row.words && !row.told) row = change(row.yes, { told: now() }); const state = row.result || (row.state === 'asking' ? 'calling' : row.state);
      return { trip, state, ...(state === 'ordered' && { cents: row.total, ready: row.ready }), ...(row.words && now() - row.told < TOLD && { words: JSON.parse(row.words) }) };
    },
    /** A report from Retell, as it came, with the mark that says it's theirs. True when it was. Each counts once, a call only goes forward, and one that nobody here made is nobody's. */
    async report(text, mark) {
      if (!on || !mark) return false; if (!isTheirs(text, mark, theirs, now())) { if (now() - noted >= HOUR) { noted = now(); warn('call-not-signed'); } return false; }   // whoever makes up a thousand of them fills one line an hour
      const r = heard(text); if (!r) return true; let row = one('SELECT * FROM calls WHERE id = ?', r.id) ?? unheard(r.tag);
      if (!row) { warn('call-not-ours'); return true; } if (r.to !== phone) { warn('call-odd-report', row); return true; }
      if (!row.id) row = change(row.yes, { id: r.id }); if (r.stop && !isQuiet()) { all('INSERT OR IGNORE INTO quiet VALUES (?, ?)', rings(), now()); warn('call-not-again', row); }
      if (r.event === 'call_started') { if (['asking', 'calling'].includes(row.state)) row = change(row.yes, { state: 'talking' }); if (row.off) await end(row); return true; }
      if (row.read) return true; const said = r.words.length && !row.told ? { words: JSON.stringify(r.words) } : {};
      if (r.event === 'call_analyzed') finish(row, '', { read: 1, ...said, ...counts(row, r) }); else if (r.nobody) finish(row, 'nobody', said); else if (LIVE.includes(row.state)) change(row.yes, { state: 'over', changed: now(), next: now() + WAITS.ended, ...said });
      return true;
    },
    /** When there's something to do next. */
    due: () => { const { next } = all("SELECT min(next) AS next FROM calls WHERE next > 0")[0], { words } = all("SELECT min(iif(told > 0, told + ?, changed + ?)) AS words FROM calls WHERE words <> ''", TOLD, DAY)[0], some = [next, words].filter(Boolean); return some.length ? Math.min(...some) : null; },
    /** What has had its time goes: a yes nobody acted on, words that were handed out or that nobody came for, and an entry after eight days. It says when the next will have. */
    tidy() {
      const t = now(); all("DELETE FROM calls WHERE state = 'heard' AND given <= ?", t - GOOD); all("UPDATE calls SET words = '' WHERE words <> '' AND (told > 0 AND told <= ? OR changed <= ?)", t - TOLD, t - DAY); all("DELETE FROM calls WHERE state <> 'heard' AND changed <= ?", t - KEPT);
      const { heard, over } = all("SELECT (SELECT min(given) FROM calls WHERE state = 'heard') AS heard, (SELECT min(changed) FROM calls WHERE state <> 'heard') AS over")[0], next = [heard && heard + GOOD, over && over + KEPT].filter(Boolean); return next.length ? Math.min(...next) : null;
    },
    /** Takes up what's due: a call that's to be hung up, one that nobody reported on, and one that still has to go at Retell. */
    async wake() {
      await Promise.all(all('SELECT yes FROM calls WHERE next BETWEEN 1 AND ?', now()).map(async ({ yes }) => { const row = late(at(yes)); if (row.off && LIVE.includes(row.state)) await end(row); else if (row.wipe === 1 && row.next && row.next <= now()) await wiped(row); }));
      const next = [calls.tidy(), calls.due()].filter(Boolean); return next.length ? Math.min(...next) : null;
    },
  };
  return calls;
}
