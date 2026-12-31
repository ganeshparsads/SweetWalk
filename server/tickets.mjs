// What Ticketmaster sells for the places around somewhere. It comes second: a card only goes by it when a place's own website doesn't say all of what's on (shelf.mjs), and only when it's surely the same place.
// It takes a key, which the object at Cloudflare has and nobody else (edge/cloud.mjs). Without one nobody is asked. There are 5,000 questions a day and two a second, and this needs a few for each square of the map and day.
import { count, dayOf, once, showName } from '../agent/dated.mjs';
import { isDay } from '../agent/shapes.mjs';
import { upTo } from '../edge/worker.mjs';
import { beside, called, middleOf } from './map.mjs';

export const TICKETS = 'https://app.ticketmaster.com/discovery/v2/events.json';
/** Whose pages a show may lead to. They sell for each other. */
export const SELLS = /(?:^|\.)(?:ticketmaster|livenation|ticketweb|universe)\.com$/;
const AROUND = 5, SIZE = 200, PAGES = 3, GAP = 600, DAYS = 10, PATIENCE = 6000, LONGEST = 6_000_000;

/** A point as one word, the way they ask for it: halves of the world, over and over, five at a time. */
export function hashOf([lat, lon], long = 9) {
  const box = [[-180, 180], [-90, 90]], at = [lon, lat]; let word = '', bits = 0;
  for (let i = 0; i < long * 5; i++) { const side = box[i % 2], half = (side[0] + side[1]) / 2, up = at[i % 2] >= half; side[up ? 0 : 1] = half; bits = bits * 2 + +up; if (i % 5 === 4) { word += '0123456789bcdefghjkmnpqrstuvwxyz'[bits]; bits = 0; } }
  return word;
}
const pause = ms => new Promise(ok => setTimeout(ok, ms));
/** Asks what's on in one square, from the day before a day on. What comes of it is one row for each show. It throws when nobody answers. A list that ends too soon is no harm, because nobody takes it for all there is. */
export const createTickets = ({ key, send = fetch, patience = PATIENCE, gap = GAP }) => async (cell, day) => {
  const first = count(day), all = [];
  const one = async page => {
    const asked = new URLSearchParams({ apikey: key, geoPoint: hashOf(middleOf(cell)), radius: AROUND, unit: 'km', startDateTime: `${dayOf(first - 1)}T00:00:00Z`, endDateTime: `${dayOf(first + DAYS)}T00:00:00Z`, sort: 'date,asc', size: SIZE, page });
    const r = await send(`${TICKETS}?${asked}`, { headers: { accept: 'application/json', 'user-agent': 'detour-tickets-check' }, redirect: 'manual', signal: AbortSignal.timeout(patience) }), bytes = r.ok ? await upTo(LONGEST, r.body) : null; if (!bytes) throw Object.assign(new Error('Ticketmaster has no answer'), { status: r.status });
    const { _embedded, page: p } = JSON.parse(new TextDecoder().decode(bytes)); all.push(...(_embedded?.events ?? []).map(rowOf).filter(Boolean)); return p?.totalPages > page + 1;
  };
  let more = await one(0); for (let page = 1; more && page < PAGES; page++) { await pause(gap); more = await one(page).catch(() => false); }
  return all;
};
/** Something to buy beside the show. */
const EXTRA = /\b(?:vip|upgrades?|packages?|add-?ons?|suites?|premium seat\w*|shuttles?|fast lane|parking)\b/i;
/** One show: where it is, what it's called, its day, and the hour when they're sure of it. Null for one that nobody can say much about: without a day, on no sale, or at more than one place. */
export function rowOf(e) {
  const { start, status } = e?.dates ?? {}, venues = e?._embedded?.venues ?? [], [v] = venues, code = status?.code, name = typeof e?.name === 'string' && !EXTRA.test(e.name) ? showName(e.name) : null, at = [v?.location?.latitude, v?.location?.longitude].map(n => typeof n === 'string' || typeof n === 'number' ? Number(n) : NaN);
  if (e?.test || venues.length !== 1 || !name || !isDay(start?.localDate) || start.dateTBA || start.dateTBD || !['onsale', 'canceled', 'cancelled', 'postponed', 'rescheduled'].includes(code) || typeof v.name !== 'string' || v.name.length > 100 || !at.every(Number.isFinite)) return null;
  const clock = /^([01]\d|2[0-3]):([0-5]\d)/.exec(start.localTime ?? ''), sure = clock && !start.timeTBA && !start.noSpecificTime, costs = (e.priceRanges ?? []).flatMap(p => p?.currency === 'USD' ? [p.min, p.max] : [NaN]), url = sells(e.url);
  // "Aladdin Theater - OR": that's the place's name and where it is.
  const where = [v.state?.stateCode, v.state?.name, v.city?.name].filter(s => typeof s === 'string').map(called), [, plain, rest] = /^(.*\S)\s+[-\u2013]\s+(.+)$/.exec(v.name) ?? [];
  return { venue: called(rest && where.includes(called(rest)) ? plain : v.name), at, id: String(v.id ?? v.name), show: { name, day: start.localDate, at: sure ? +clock[1] * 60 + +clock[2] : null, state: /cancel|postpone/.test(code) ? 'off' : null, ...(costs.length && new Set(costs).size === 1 && costs[0] > 0 && { cents: Math.round(costs[0] * 100) }), ...(url && { url }) } };
}
const sells = s => { try { const u = new URL(s); return u.protocol === 'https:' && !u.port && !u.username && !u.password && SELLS.test(u.hostname) && u.href.length <= 300 ? u.href : null; } catch { return null; } };
/** The shows of a place, when it's surely the same one: the only one of that name nearby, and in the same square kilometer. */
export function showsAt(rows, { name, area }) {
  const { within, nearTo } = beside(area), is = called(name), same = rows.filter(r => r.venue === is && nearTo(...r.at)); return new Set(same.map(r => r.id)).size === 1 && within(...same[0].at) ? once(same.map(r => r.show)) : [];
}
