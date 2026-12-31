// What a page says to programs, in schema.org's words: blocks of JSON-LD, or the same written into its tags. A search engine reads these too, so they're the most careful thing on most websites.
// Whoever wrote the page can put anything in there. So there's an end to how much is read and how deep, and what comes out is only ever a list of plain objects.
import { PRIVATE, count, dayOf, nightsOf, showName, stateOf } from '../agent/dated.mjs';
import { soldAt } from '../agent/links.mjs';
import { away } from './hours.mjs';
import { tidy } from './visible.mjs';

const DEEP = 16, MOST = 6000, LONG = 600_000;

/** A block as it's meant. Many are wrapped in a comment, have a line break inside a text, or a comma too many. */
export function block(text) {
  if (text.length > LONG) return null;
  text = text.replace(/<!\[CDATA\[|\]\]>|<!--|-->/g, ''); const from = text.search(/[{[]/), to = Math.max(text.lastIndexOf('}'), text.lastIndexOf(']')); if (from < 0 || to < from) return null; const s = text.slice(from, to + 1);
  for (const mend of [s => s, s => s.replace(/[\u0000-\u001f]+/g, ' '), s => s.replace(/[\u0000-\u001f]+/g, ' ').replace(/,\s*([}\]])/g, '$1')]) try { return JSON.parse(mend(s)); } catch { /* not like that */ }
  return null;
}
export const typesOf = o => [o?.['@type']].flat().filter(t => typeof t === 'string').map(t => t.replace(/^.*[/#:]/, ''));
const isThing = o => o !== null && typeof o === 'object' && !Array.isArray(o);

/** Everything in the blocks, each with what it's in (`up`) and as what (`as`). A reference by @id leads to the thing itself. */
export function thingsIn(blocks) {
  const all = [], ids = new Map(), wait = blocks.map(o => [o, null, '', 0]); let steps = 0;
  for (let i = 0; i < wait.length && all.length < MOST && steps < MOST * 10; i++) {
    const [o, up, as, deep] = wait[i]; if (deep > DEEP || o === null || typeof o !== 'object') continue;
    if (Array.isArray(o)) { for (const x of o) if (steps++ < MOST * 10) wait.push([x, up, as, deep + 1]); continue; }
    const thing = { is: o, up, as, types: typesOf(o) }; all.push(thing); const id = o['@id']; if (typeof id === 'string' && Object.keys(o).length > 2 && !ids.has(id)) ids.set(id, o);
    for (const k in o) if (o[k] !== null && typeof o[k] === 'object' && steps++ < MOST * 10) wait.push([o[k], thing, k, deep + 1]);
  }
  all.find = o => isThing(o) && typeof o['@id'] === 'string' && Object.keys(o).length < 3 ? ids.get(o['@id']) ?? o : o;
  return all;
}

/** The same out of a page's tags. What an element is called belongs to the nearest thing around it, and its text is what somebody sees, unless the tag says it another way. */
export function tagged({ props, parents, at, lines }) {
  const things = new Map(), all = []; const within = (el, top) => { for (let n = 0; el >= 0 && n < 64; n++) { if (el === top) return true; el = parents[el]; } return false; };
  for (const p of props) {
    const mine = p.type !== undefined && p.el !== null ? { '@type': p.type.replace(/^.*\//, '') } : null; if (mine) things.set(p.el, mine);
    let owner = null; for (let el = p.on, n = 0; el >= 0 && n < 64 && !owner; n++) { owner = things.get(el) ?? null; el = parents[el]; }
    if (!p.prop || !owner) { if (mine) all.push(mine); continue; }
    let is = mine ?? p.is; if (is === undefined && p.el !== null) { const said = []; for (let i = p.line; i < lines.length && said.length < 4 && within(at[i], p.el); i++) said.push(lines[i]); is = said.join(' ').slice(0, 300); }
    for (const name of p.prop.split(/\s+/).slice(0, 3)) { const now = owner[name]; if (is !== undefined && is !== '' && !(Array.isArray(now) && now.length > 200)) owner[name] = now === undefined ? is : Array.isArray(now) ? (now.push(is), now) : [now, is]; }
  }
  return all;
}
/** All of it for one page. */
export const dataOf = page => thingsIn([...page.data.map(block).filter(Boolean), ...tagged(page)]);

// What's on, as a calendar says it to programs: a block on the page, a calendar file, or the calendar WordPress has. Each gives the same rows as the words do (dated.mjs): a show, its day on the clock of the place, and its hour in minutes when somebody said one.
// ---- Where something is, by its own data. One website can speak for theaters in three states, and somebody walks to one of them.
const STATES = 'AL Alabama,AK Alaska,AZ Arizona,AR Arkansas,CA California,CO Colorado,CT Connecticut,DE Delaware,DC District of Columbia,FL Florida,GA Georgia,HI Hawaii,ID Idaho,IL Illinois,IN Indiana,IA Iowa,KS Kansas,KY Kentucky,LA Louisiana,ME Maine,MD Maryland,MA Massachusetts,MI Michigan,MN Minnesota,MS Mississippi,MO Missouri,MT Montana,NE Nebraska,NV Nevada,NH New Hampshire,NJ New Jersey,NM New Mexico,NY New York,NC North Carolina,ND North Dakota,OH Ohio,OK Oklahoma,OR Oregon,PA Pennsylvania,PR Puerto Rico,RI Rhode Island,SC South Carolina,SD South Dakota,TN Tennessee,TX Texas,UT Utah,VT Vermont,VA Virginia,WA Washington,WV West Virginia,WI Wisconsin,WY Wyoming'.split(',').map(s => [s.slice(0, 2), s.slice(3)]);
const stateOn = s => { const w = s.replace(/[\s.]+$/, '').toLowerCase(); return STATES.find(([code, name]) => w === code.toLowerCase() || w === name.toLowerCase())?.[0] ?? (/^[A-Z]{2}$/.test(s.trim()) ? s.trim() : null); };
const ENDS_IN = new RegExp(`^(.{2,150}?)(?:, ?(${STATES.flat().join('|')})\\.?(?:,? \\d{5}(?:-\\d{4})?)?| (${STATES.flat().join('|')})\\.?,? \\d{5}(?:-\\d{4})?)(?:,? (?:USA?|United States(?: of America)?))?\\W*$`);
const STREET = /^(?:street|st|avenue|ave|road|rd|drive|dr|lane|ln|court|ct|boulevard|blvd|highway|hwy|parkway|pkwy|way|place|pl|square|sq|plaza|circle|broadway)[.,]?$/i, AFTER = /^(?:[ns][ew]|(?:north|south)(?:east|west)|(?:suite|ste|unit|floor|fl|room|bldg|building|#)\.? ?#?[\w-]+|(?!st\b)(?:street|avenue|ave|road|rd|blvd|boulevard))\.? (?=.{3})/i;
/** The town in what stands before a state, without the street and without what leads up to it: "100 E 2nd Street NW Kite Hill", "Movies in downtown Kite Hill". Null when nobody can tell where the street ends: "5 Elm Street North Heron Park" can be in two towns. */
function streetless(said) {
  let s = said.replace(/^.*(?:\b(?:in|at|near|downtown)\s|:\s*)(?=.)/i, '').trim(); if (!/\d/.test(s)) return s || null; const trim = () => { for (let was = ''; was !== s;) { was = s; s = s.replace(AFTER, ''); } }; trim();
  for (let k = 0; k < 4; k++) { const words = s.split(/\s+/), at = words.findIndex((w, i) => i > 0 && i < words.length - 1 && STREET.test(w)); if (at < 0) break; s = words.slice(at + 1).join(' '); trim(); } return !s || /\d|^(?:[nsew]|north|south|east|west)\.? /i.test(s) ? null : s;
}
/** The town and the state at the end of a line: "5 Elm Street, Kite Hill, OR 97000". */
export function townOn(line) { const m = line.length < 200 ? ENDS_IN.exec(line) : null; return m && { town: streetless(m[1].split(/,|\s[|\u2010-\u2015\u2022\u00b7:-]\s/).at(-1).trim()), state: stateOn(m[2] ?? m[3]) }; }
/** Where a thing is, as far as it says so: { town, state, geo }, or null. An address is a few fields, or one line with all of it. */
export function spotOf(at, find = o => o) {
  if (typeof at === 'string') return townOn(plainer(at)); if (!isThing(at)) return null;
  const a = find([at.address].flat()[0]) ?? (at.addressLocality || at.streetAddress ? at : null), g = find([at.geo].flat()[0]) ?? at, geo = away(g, '0,0') ? { latitude: +g.latitude, longitude: +g.longitude } : null, town = plainer(isThing(a) ? a.addressLocality : ''), state = isThing(a) ? stateOn(plainer(isThing(a.addressRegion) ? a.addressRegion.name : a.addressRegion)) : null;
  const said = typeof a === 'string' ? townOn(plainer(a)) : townOn(town) ?? (town || state ? { town: town || null, state } : isThing(a) ? townOn(plainer(a.streetAddress)) : null); return said || geo ? { town: null, state: null, ...said, ...(geo && { geo }) } : null;
}
const spelled = s => ` ${s.toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ').trim().replace(/^(?:st|ft|mt|pt)(?= )/, w => ({ st: 'saint', ft: 'fort', mt: 'mount', pt: 'point' })[w])} `;
/** Whether two names are one town's: "Boise" is what everybody says, and "Boise City" is what a government writes. */
export const sameTown = (a, b) => { const [x, y] = [a, b].map(spelled); return x.startsWith(y) || y.startsWith(x); };
/** Another place is this many kilometers away. An area is only known to about one. A point that's farther off than any town is wide, in the right town, is somebody's slip. */
export const NEAR = 1.5, WIDE = 50;
/** Whether that is where we ask about: true, false when it's somewhere else, or null when it doesn't say. A point on the map says more than a name does. `towns` are the names our town goes by. */
export function isHere(spot, { area, towns = [], state = null }) {
  if (!spot) return null; const other = Boolean(state && spot.state && spot.state !== state), same = spot.town && towns.length ? towns.some(t => sameTown(spot.town, t)) : null, far = spot.geo ? away(spot.geo, area) : null;
  if (far !== null && far < NEAR) return true; if (far !== null && !(same && !other && far > WIDE)) return false; return other ? false : same;
}

const FILES = 2000, ROWS = 300, EARLY = 540, plainer = s => tidy(String(s ?? '').slice(0, 1000).replace(/<[^>]{0,300}>/g, ' '));
const zones = new Map();
/** What a clock in a zone shows at a moment. Null for a zone nobody knows. */
export function clockIn(zone, ms) {
  let f = zones.get(zone); if (f === undefined) { try { f = new Intl.DateTimeFormat('en-CA', { timeZone: zone, hourCycle: 'h23', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit' }); } catch { f = null; } if (zones.size < 100) zones.set(zone, f); }
  if (!f || !Number.isFinite(ms)) return null; const p = Object.fromEntries(f.formatToParts(ms).map(x => [x.type, x.value])); return { day: `${p.year}-${p.month}-${p.day}`, at: +p.hour * 60 + +p.minute };
}
const moment = ({ day, at }) => (count(day) * 1440 + at) * 6e4;
/** The moment a clock in a zone shows this. Twice, because the clocks can change in between. */
function when(zone, said) { let ms = moment(said); for (let k = 0; k < 2; k++) { const c = clockIn(zone, ms); if (!c) return null; ms -= moment(c) - moment(said); } return ms; }

const STAMP = /^(\d{4}-\d\d-\d\d)(?:[T ]+(\d\d?):(\d\d)(?::\d\d(?:[.,]\d+)?)?\s*(Z|[+-]\d\d:?\d\d)?)?$/i, isDay = s => { const ms = Date.parse(`${s}T00:00:00Z`); return Number.isFinite(ms) && new Date(ms).toISOString().startsWith(s); };
/** A date as programs write it. `off` is how far its clock is from UTC in minutes, or null when it's just a clock. */
function stamp(s) { const m = STAMP.exec(String(s ?? '').trim()); if (!m || !isDay(m[1]) || +(m[2] ?? 0) > 23 || +(m[3] ?? 0) > 59) return null; return { day: m[1], at: m[2] === undefined ? null : +m[2] * 60 + +m[3], off: m[4] === undefined ? null : /z/i.test(m[4]) ? 0 : (m[4][0] === '-' ? -1 : 1) * (+m[4].slice(1, 3) * 60 + +m[4].slice(-2)) }; }
/** A calendar's times on the clock of the place. Some write UTC and mean it, and some write their own clock and put a Z behind it. All the times on a page together give that away, because hardly anything starts at four in the morning.
 *  Where nobody can tell, there's no hour, and no day either when that could be another one. Midnight is what a program writes when nobody told it an hour. */
export function clocks(stamps, zone) {
  const zero = stamps.filter(s => s?.off === 0 && s.at !== null), real = s => zone ? clockIn(zone, moment(s)) : null, odd = m => m > 0 && m < EARLY, raw = zero.filter(s => odd(s.at)).length, turned = zone ? zero.filter(s => odd(real(s).at)).length : 0, utc = zone && raw > 4 * turned, own = zone && turned > 4 * raw;
  return (s, end = false) => {
    const hour = at => at < EARLY && !end ? null : at;   // a night can end at one in the morning, and it doesn't start then
    if (!s || s.at === null) return s && { day: s.day, at: null }; if (s.off === null) return { day: s.day, at: hour(s.at) };
    if (s.off !== 0) { const here = real({ ...s, at: s.at - s.off }); return !here || (here.day === s.day && here.at === s.at) ? { day: s.day, at: hour(s.at) } : here.day === s.day ? { day: s.day, at: null } : null; }
    const here = real(s); return utc ? { day: here.day, at: hour(here.at) } : own ? { day: s.day, at: hour(s.at) } : (here ? here.day === s.day : s.at >= 600) && s.at > 0 ? { day: s.day, at: null } : null;
  };
}
/** The rows of a calendar for the `n` days from `day`. A night that ends after midnight is one night, a few days in a row are a row each, and what runs for weeks isn't somebody's evening. */
function listing(day, n) {
  const all = [], sum = { all, lost: 0, long: false, ahead: 0, many: 0, weekly: false };
  return { sum, put(said, from, to, more = {}) {
    if (!from) { sum.lost++; return; } const first = count(from.day) - count(day); let days = to ? count(to.day) - count(from.day) : 0; if (days > 0 && to.at !== null && to.at <= 360) days--; sum.ahead = Math.max(sum.ahead, first); if (first >= 0) sum.many++;
    if (first >= n || first + Math.max(0, days) < 0 || PRIVATE.test(said)) return; if (days > 3) { sum.long = true; return; } const name = all.length < ROWS ? showName(said) : null; if (!name) { sum.lost++; return; }
    const long = to && to.at !== null && from.at !== null ? moment(to) / 6e4 - moment(from) / 6e4 : 0, state = more.state ?? stateOf(said), on = []; for (let k = Math.max(0, -first); k <= Math.max(0, days) && first + k < n; k++) on.push(dayOf(count(from.day) + k));
    for (const day of days > 0 ? nightsOf(on, said) : on) all.push({ url: null, where: null, ...more, name, state, day, at: days > 0 ? null : from.at, ends: days > 0 || long < 15 || long > 840 ? null : from.at + long });
  } };
}

const EVENT = /^(?:Music|Comedy|Theater|Dance|Social|Literary|Screening|Exhibition|VisualArts|Childrens|Education|Food|Sports)?Event$|^Festival$/, events = things => things.filter(t => t.types.some(x => EVENT.test(x)) && t.as !== 'superEvent'), dollars = x => { const n = typeof x === 'string' ? Number(x.replace(/^\$/, '')) : x; return typeof n === 'number' && n > 0 && n < 5000 ? Math.round(n * 100) : null; };
/** Whether the times on a page can't be told without knowing the zone of the place. */
export const needsZone = things => events(things).some(t => [t.is.startDate].flat().some(s => stamp(s)?.off === 0));
/** What's on in the blocks for programs. A price is only there when it's the one price there is. */
export function eventsIn(things, day, n, { zone = null, own = [] } = {}) {
  const { sum, put } = listing(day, n), all = events(things), ours = u => { try { const to = new URL(u); return /^https?:$/.test(to.protocol) && own.includes(to.host) && to.href.length <= 300 ? to.href : null; } catch { return null; } }, page = (o, offers) => ours(typeof o.url === 'string' ? o.url : '') ?? [o.url, ...offers.map(x => x.url)].filter(u => typeof u === 'string' && u.length <= 300).map(soldAt).find(Boolean) ?? null, starts = t => [t.is.startDate].flat().map(stamp), local = clocks(all.flatMap(starts), zone);
  for (const t of all) {
    const o = t.is, offers = [o.offers].flat().map(things.find).filter(x => x && typeof x === 'object').flatMap(x => [x, ...[x.offers].flat().filter(y => y && typeof y === 'object')]), stock = offers.map(x => String(x.availability ?? '')).filter(Boolean), at = things.find([o.location].flat()[0]), said = plainer(o.name), status = JSON.stringify(o.eventStatus ?? '');
    if ([o.subEvent].flat().some(x => things.find(x)?.startDate) || /OnlineEventAttendanceMode|MovedOnline/.test(`${status}${o.eventAttendanceMode}`)) continue; if (o.eventSchedule && !o.startDate) { sum.lost++; continue; }
    const costs = new Set(offers.flatMap(x => [x.price, x.lowPrice, x.highPrice]).filter(x => x !== undefined && x !== null && x !== '').map(dollars)), cents = String(o.isAccessibleForFree).toLowerCase() === 'true' ? 0 : costs.size === 1 && offers.every(x => !x.priceCurrency || x.priceCurrency === 'USD') ? [...costs][0] : null;
    const state = /cancel|postpone/i.test(status) ? 'off' : stock.length && stock.every(s => /SoldOut|OutOfStock|Discontinued/i.test(s)) ? 'sold' : null, where = plainer(typeof at === 'string' ? '' : at?.name) || null, spot = spotOf(at, things.find); for (const s of starts(t).slice(0, 60)) put(said, local(s), local(stamp([o.endDate].flat()[0]), true), { state: state ?? stateOf(said), url: page(o, offers), where, ...(spot && { spot }), ...(cents !== null && { cents }) });
  }
  return sum;
}

const SHORT = ['SU', 'MO', 'TU', 'WE', 'TH', 'FR', 'SA'], monthOf = k => { const d = new Date(k * 864e5); return d.getUTCFullYear() * 12 + d.getUTCMonth(); }, dateOf = k => new Date(k * 864e5).getUTCDate(), weekday = k => (k + 4) % 7;
/** The days something is on again, of the `n` from `day` on. Null when it comes back in a way that isn't read here. */
function again(rule, first, until, day, n) {
  const r = Object.fromEntries(rule.toUpperCase().split(';').map(p => p.split('=')).filter(p => p.length === 2)), step = Number(r.INTERVAL ?? 1), start = count(first), from = count(day), by = (r.BYDAY ?? '').split(',').filter(Boolean).map(x => /^([+-]?\d)?(SU|MO|TU|WE|TH|FR|SA)$/.exec(x)), dates = (r.BYMONTHDAY ?? '').split(',').filter(Boolean).map(Number);
  if (!Number.isInteger(step) || step < 1 || by.includes(null) || dates.some(d => !(d > 0)) || ['BYSETPOS', 'BYWEEKNO', 'BYYEARDAY', 'BYHOUR'].some(k => r[k]) || !['DAILY', 'WEEKLY', 'MONTHLY', 'YEARLY'].includes(r.FREQ) || (r.UNTIL && !until)) return null;
  const week = k => Math.floor((k + (r.WKST === 'SU' ? 4 : 3)) / 7), named = k => by.some(b => b[2] === SHORT[weekday(k)]), on = k => {
    if (r.BYMONTH && !r.BYMONTH.split(',').map(Number).includes(monthOf(k) % 12 + 1)) return false; if (r.FREQ === 'DAILY') return (k - start) % step === 0 && (!by.length || named(k)); if (r.FREQ === 'WEEKLY') return (week(k) - week(start)) % step === 0 && (by.length ? named(k) : weekday(k) === weekday(start));
    if (r.FREQ === 'YEARLY') return !by.length && (monthOf(k) - monthOf(start)) % (12 * step) === 0 && dateOf(k) === dateOf(start); if ((monthOf(k) - monthOf(start)) % step !== 0) return false; const left = dateOf(k + 7) > dateOf(k) ? 2 : 1;
    return by.length ? by.some(b => b[2] === SHORT[weekday(k)] && (!b[1] || (Number(b[1]) > 0 ? Math.ceil(dateOf(k) / 7) === Number(b[1]) : Number(b[1]) === -1 && left === 1))) : (dates.length ? dates : [dateOf(start)]).includes(dateOf(k));
  };
  if ((r.FREQ === 'YEARLY' && by.length) || by.some(b => Number(b[1]) < -1)) return null; const end = Math.min(from + n - 1, until ? count(until) : Infinity), all = []; let left = r.COUNT === undefined ? Infinity : Number(r.COUNT); if (!(left > 0) || (left < Infinity && from - start > 800)) return null;
  for (let k = left < Infinity ? start : Math.max(start, from - 4); k <= end && left > 0; k++) if (on(k)) { left--; if (k >= from - 4) all.push(dayOf(k)); } return all;
}
/** What's on in a calendar file (.ics). A day without an hour ends on the first day after it. */
export function calendarIn(text, day, n, { zone = null } = {}) {
  const { sum, put } = listing(day, n), all = []; let now = null;
  for (const l of text.replace(/\r?\n[ \t]/g, '').split(/\r?\n/)) {
    if (/^BEGIN:VEVENT\s*$/i.test(l)) { if (all.length >= FILES) { sum.lost++; break; } now = { EXDATE: [] }; } else if (/^END:VEVENT\s*$/i.test(l)) { if (now) all.push(now); now = null; } else if (now && l.length < 5000) {
      const m = /^(DTSTART|DTEND|DURATION|RRULE|EXDATE|RDATE|RECURRENCE-ID|SUMMARY|STATUS|LOCATION|GEO|UID|CLASS)((?:;[^:]*)?):(.*)$/i.exec(l); if (!m) continue; const what = m[1].toUpperCase(), one = { is: m[3].trim(), tz: /TZID="?([^";:]+)/i.exec(m[2])?.[1] }; if (what === 'EXDATE') now.EXDATE.push(...one.is.split(',').slice(0, 400).map(is => ({ ...one, is }))); else now[what] ??= one;
    }
  }
  const read = o => { const m = /^(\d{4})(\d\d)(\d\d)(?:T(\d\d)(\d\d)(?:\d\d)?(Z)?)?$/i.exec(o?.is ?? ''); if (!m) return null; return { ...stamp(`${m[1]}-${m[2]}-${m[3]}${m[4] === undefined ? '' : ` ${m[4]}:${m[5]}${m[6] ?? ''}`}`), tz: o.tz }; }, zulu = clocks(all.flatMap(e => [read(e.DTSTART)]).filter(s => s?.day), zone);
  // A zone with a name is another clock only when it isn't the one of the place.
  const local = (s, end) => { if (!s?.day) return null; if (s.at === null || s.off === 0 || !s.tz || !zone || s.tz === zone) return s.off === 0 ? zulu(s, end) : { day: s.day, at: s.at }; const ms = when(s.tz, s); return ms === null ? { day: s.day, at: s.at } : clockIn(zone, ms); };
  const moved = new Set(all.filter(e => e['RECURRENCE-ID']).map(e => `${e.UID?.is}|${local(read(e['RECURRENCE-ID']))?.day}`)), words = s => plainer(String(s ?? '').replace(/\\n/gi, ' ').replace(/\\([,;\\])/g, '$1'));
  for (const e of all) {
    const from = local(read(e.DTSTART)); let to = e.DTEND ? local(read(e.DTEND), true) : null; if (!from) { sum.lost++; continue; } if (to && to.at === null) to = { day: dayOf(count(to.day) - 1), at: null }; if (from.at !== null && from.at < EARLY) from.at = null;
    if (/private|confidential/i.test(e.CLASS?.is ?? '')) continue; const said = words(e.SUMMARY?.is), [latitude, longitude] = (e.GEO?.is ?? '').split(';'), spot = spotOf({ address: words(e.LOCATION?.is), latitude, longitude }), more = { state: /cancelled/i.test(e.STATUS?.is ?? '') ? 'off' : stateOf(said), where: words(e.LOCATION?.is).split(/,| - /)[0].slice(0, 80) || null, ...(spot && { spot }) }, days = to ? count(to.day) - count(from.day) : 0;
    if (e.RDATE) sum.lost++; if (!e.RRULE) { put(said, from, to, more); continue; }
    const until = local(read({ is: /UNTIL=([\dTZ]+)/i.exec(e.RRULE.is)?.[1], tz: e.DTSTART.tz })), over = new Set(e.EXDATE.map(x => local(read(x))?.day)), on = read(e.DTSTART).off === 0 ? null : again(e.RRULE.is, from.day, until?.day, day, n); if (!on || days > 3) { sum.lost++; continue; }
    for (const d of on) if (!over.has(d) && !moved.has(`${e.UID?.is}|${d}`)) put(said, { day: d, at: from.at }, to && { day: dayOf(count(d) + days), at: to.at }, more); sum.ahead = Math.max(sum.ahead, until ? count(until.day) - count(day) : n);
  }
  return sum;
}
/** What's on in WordPress's calendar, as its own address for programs answers. It was asked for a month, in order. So a second page only matters when the first one ends before the days that count do. */
export function pressIn(text, day, n) {
  const { sum, put } = listing(day, n), is = block(text); if (!is || !Array.isArray(is.events)) return null;
  for (const e of is.events.slice(0, 200)) { if (!e || typeof e !== 'object') { sum.lost++; continue; } const all = e.all_day === true, v = e.venue, spot = spotOf({ address: { streetAddress: v?.address, addressLocality: v?.city, addressRegion: v?.state || v?.stateprovince }, latitude: v?.geo_lat, longitude: v?.geo_lng }), clock = s => { const t = stamp(s); return t && { day: t.day, at: all || t.at < EARLY && !all ? null : t.at }; }, to = stamp(e.end_date), costs = [e.cost_details?.values].flat().filter(Boolean), said = plainer(e.title), cents = /^free$/i.test(e.cost ?? '') ? 0 : costs.length === 1 ? dollars(costs[0]) : null; put(said, clock(e.start_date), to && { day: to.day, at: all ? null : to.at }, { state: stateOf(said), where: plainer(v?.venue) || null, ...(spot && { spot }), url: typeof e.url === 'string' ? e.url : null, ...(cents !== null && { cents }) }); }
  if (is.next_rest_url && sum.ahead < n) sum.lost++; return sum;
}
