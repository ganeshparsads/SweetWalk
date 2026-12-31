// What a card may say, down to the last field. What comes back from whoever reads strangers' pages is taken for a stranger's word, and held against this before anybody keeps it. What goes to a phone is held against shared/cards.json, just before it goes.
// Whatever doesn't fit is no card at all, because nobody can tell which half of it is right. A container that somebody else has taken over can only say something false about a place, in the few words a card has room for.
import { isName } from '../agent/backed.mjs';
import { only } from '../agent/choose.mjs';
import { count, dayOf } from '../agent/dated.mjs';
import { isNumber, isWay, ownSite, soldAt } from '../agent/links.mjs';
import { CARDS, DAYS, isDay } from '../agent/shapes.mjs';
import { clockAt, fromMap, spans, without } from './hours.mjs';
import { SELLS } from './tickets.mjs';

const DAY = 1440, LONG = 840, SHOWS = 40, WINDOW = CARDS.days * DAY, yes = v => v === true, from = (a, b) => n => Number.isInteger(n) && n >= a && n <= b, some = (fits, least, most) => v => Array.isArray(v) && v.length >= least && v.length <= most && v.every(fits), dollars = from(0, 1_000_000);
/** An address as short as a phone takes it, by https, at one of those names and nowhere else. */
const leadsTo = isTheirs => s => { let u; try { u = new URL(s); } catch { return false; } return u.href === s && s.length <= CARDS.url && u.protocol === 'https:' && !u.port && !u.username && !u.password && isTheirs(u.hostname); };
/** The page of one evening: on the place's own website, or where it's sold. */
const pageOf = own => s => leadsTo(h => own.includes(h))(s) || (typeof s === 'string' && s.length <= CARDS.url && soldAt(s) === s);
/** In order, and none touching the next. */
const inOrder = all => all.every(([a, b], i) => a < b && (!i || all[i - 1][1] < a)), stretches = v => some(ends => some(from(0, (DAYS.hours + 2) * DAY), 2, 2)(ends), 0, DAYS.hours * 5)(v) && inOrder(v);
const MENU = v => only(v, { all: some(d => only(d, { name: isName, in: isName, cents: from(1, 100_000) }, ['in', 'cents']), 1, CARDS.dishes), whole: yes }, ['whole']);
/** Square's menu says so. Everything on it has a price, and `choose` is on what nobody can order before they've chosen something about it. */
const SOLD = v => only(v, { by: b => b === 'square', all: some(d => only(d, { name: isName, in: isName, cents: from(1, 100_000), choose: yes }, ['in', 'choose']), 1, CARDS.dishes), whole: yes }, ['whole']);
/** Where the menu is, and all of what's on: on the place's own website, and nowhere else. */
const pagesOf = own => v => only(v, { menu: leadsTo(h => own.includes(h)), shows: leadsTo(h => own.includes(h)) }, ['menu', 'shows']) && Object.keys(v).length > 0;
const waysOf = own => v => some(w => only(w, { to: () => true, url: s => typeof s === 'string' && s.length <= CARDS.url, by: () => true }, ['by']) && isWay(w, own), 1, CARDS.ways)(v) && new Set(v.map(w => w.to)).size === v.length;
/** Where somebody asks, in the three parts Swytchcode lets through (r8-only-a-number). Whether they read texts is only for their own website to say. */
const CALL = v => only(v, { number: isNumber, texts: yes }, ['texts']), ASK = v => only(v, { by: b => b === 'site' || (b === 'map' && !v.texts), number: isNumber, texts: yes }, ['texts']);
/** Nothing's on, and nobody knows that nothing's on, is nothing to say. */
const said = on => on.all.length > 0 || on.whole === true, state = s => s === 'sold' || s === 'off';

/** Whether it's what cards.mjs says about one website, whose names are `own`: times in minutes from a midnight on, for so many days, and nothing that leads elsewhere. `away` is when they say they're shut without saying when they're open, or true when nobody can tell. `gone` is a place that has closed for good, so it's never open either. */
export const isReading = (card, own) => only(card, {
  hours: v => only(v, { open: stretches }), gone: v => v === true && card.hours?.open.length === 0, away: v => v === true || (stretches(v) && v.length > 0), menu: MENU, ways: waysOf(own), pages: pagesOf(own), call: CALL, calendar: s => typeof s === 'string' && s.length <= CARDS.url && own.includes(ownSite(s)?.hostname),
  on: v => only(v, { all: some(s => only(s, { name: isName, day: from(0, DAYS.shows - 1), at: from(0, DAY - 1), ends: from(1, DAY + LONG), cents: dollars, url: pageOf(own), state }, ['at', 'ends', 'cents', 'url', 'state']) && (s.ends === undefined || (s.at < s.ends && s.ends - s.at <= LONG)), 0, SHOWS), whole: yes }, ['whole']) && said(v),
}, ['hours', 'gone', 'away', 'menu', 'ways', 'pages', 'call', 'calendar', 'on']);

const CLOCK = /^(\d{4}-\d\d-\d\d)T([01]\d|2[0-3]):([0-5]\d)$/;
/** How many minutes after a day's midnight a clock shows this, or nothing for what no clock shows. */
const after = (day, s) => { const m = CLOCK.exec(typeof s === 'string' ? s : ''); return m && isDay(m[1]) ? (count(m[1]) - count(day)) * DAY + +m[2] * 60 + +m[3] : NaN; };
/** Whether a place is still there. Only its own website and the list of places say so, and the list says where the closed one was, so that the phone can tell whether that's the very spot. */
const SPOT = /^-?\d{1,2}\.\d{4},-?\d{1,3}\.\d{4}$/, STILL = v => only(v, { is: s => ['there', 'away', 'gone'].includes(s), by: b => b === 'site' || b === 'Overture', at: some(s => typeof s === 'string' && SPOT.test(s), 1, 4) }, ['at']) && (v.by === 'site' ? v.is !== 'away' && !v.at : v.is === 'there' ? !v.at : Boolean(v.at));
/** Whether a card can go to a phone that asked about the eight days from `day` on. `own` are the names of the place's website. Null is one, too: nobody says anything. */
export function isCard(card, day, own = []) {
  const at = s => after(day, s), first = ([a, b]) => at(a) >= 0 && at(a) < WINDOW && at(b) <= WINDOW + DAY;
  return card === null || (only(card, {
    read: d => isDay(d) && d <= day, menu: v => MENU(v) || SOLD(v), takes: t => t === true && card.menu?.by === 'square', carts: c => c === true && card.takes === true, ways: waysOf(own), pages: pagesOf(own), call: ASK,
    hours: v => only(v, { by: b => b === 'site' || b === 'map', open: all => some(ends => Array.isArray(ends) && ends.length === 2 && first(ends), 0, CARDS.stretches)(all) && inOrder(all.map(ends => ends.map(at))) }),
    today: all => some(ends => Array.isArray(ends) && ends.length === 2 && first(ends) && at(ends[0]) < DAY, 0, 5)(all) && inOrder(all.map(ends => ends.map(at))),
    on: v => only(v, { by: b => b === 'site' || (b === 'Ticketmaster' && !v.whole), whole: yes, all: some(s => only(s, { name: isName, starts: t => s.allDay ? isDay(t) && t >= day && count(t) < count(day) + CARDS.days : at(t) >= 0 && at(t) < WINDOW, ends: t => at(t) > at(s.starts) && at(t) - at(s.starts) <= LONG, cents: dollars, url: v.by === 'site' ? pageOf(own) : leadsTo(h => SELLS.test(h)), allDay: yes, state }, ['ends', 'cents', 'url', 'allDay', 'state']), 0, CARDS.shows) }, ['whole']) && said(v) && v.all.every((s, i) => !i || v.all[i - 1].starts <= s.starts), still: STILL,
  }, ['hours', 'today', 'menu', 'on', 'ways', 'pages', 'call', 'takes', 'carts', 'still']) && Object.keys(card).length > 1);
}

/** Stretches as a phone gets them, for the eight days from `day` on. `off` is how many minutes before that day's midnight theirs count from. One that begins on the last evening goes on past midnight, and a place that never shuts has one for all eight days. */
const hoursOf = (open, off, day, by) => { const all = open.map(([a, b]) => [Math.max(0, a - off), b - off]).filter(([a, b]) => b > 0 && a < WINDOW).map(([a, b]) => [a, b - a < DAY ? b : Math.min(b, WINDOW)]); return all.length > CARDS.stretches ? null : { by, open: all.map(ends => ends.map(m => clockAt(day, m))) }; };
/** Shows the same way. Their days count from `first`. */
function showsOf(all, first, day, by, whole) {
  const near = all.map(s => ({ ...s, day: first + s.day - count(day) })).filter(s => s.day >= 0 && s.day < CARDS.days).map(({ name, day: d, at, ends, cents, url, state }) => ({ name, starts: at === undefined ? dayOf(count(day) + d) : clockAt(day, d * DAY + at), ...(ends !== undefined && { ends: clockAt(day, d * DAY + ends) }), ...(cents !== undefined && { cents }), ...(url && { url }), ...(at === undefined && { allDay: true }), ...(state && { state }) })).sort((a, b) => a.starts < b.starts ? -1 : a.starts > b.starts ? 1 : 0);
  return near.length || whole ? { by, ...(whole && near.length <= CARDS.shows && { whole }), all: near.slice(0, CARDS.shows) } : null;
}
/** One card out of what was kept, for the eight days from `day` on, or null when nobody says anything. `site` and `on` are what the place's own website said and which day that was, `map` is when the map says it's open, `tickets` what's sold for it elsewhere, and `listed` whether the open list of places still has it. Days are numbers here. `square` is what Square has of it today: a menu with today's prices, which goes before the one on their website, and today's hours. Those stand beside the others, because nobody at Square says anything about tomorrow.
 *  Their own website comes first in everything. When it says only that they're away, the map's hours count without those days, and not at all when nobody can tell which days those are. Its shows are never mixed with somebody else's list, so it's always clear who says what: the other list only stands in when it has more, and theirs isn't all there is.
 *  Whoever has something on in these days, or a till that's open today, hasn't closed for good, whatever an older list says. And that a place is still there is only said when nothing else on the card says it.
 *  The number to ask at is their own website's, and the map's where that has none. */
export function cardOf({ day, site, on, map, tickets, square, listed }) {
  const asked = count(day), days = [], used = (part, at) => { if (part) days.push(Math.min(at, asked)); return part; };
  const off = site && (asked - site.day + 1) * DAY, own = site?.card?.hours && used(hoursOf(site.card.hours.open, off, day, 'site'), site.day), away = site?.card?.away, week = !own && map && away !== true && spans(fromMap(map.rule, day), day, CARDS.days + 1), left = week && away ? without(week, away.map(([a, b]) => [a - off, b - off])) : week, hours = own || (left && used(hoursOf(left, 0, day, 'map'), away ? Math.min(map.day, site.day) : map.day));
  const theirs = on?.card?.on && showsOf(on.card.on.all, on.day - 1, day, 'site', on.card.on.whole), sold = tickets && showsOf(tickets.all.map(s => ({ ...s, day: count(s.day), at: s.at ?? undefined })), 0, day, 'Ticketmaster'), better = sold && !theirs?.whole && sold.all.length > (theirs?.all.length ?? 0), shows = better ? used(sold, tickets.day) : theirs && used(theirs, on.day);
  const { ways, pages } = site?.card ?? {}, menu = square?.menu ? used(square.menu, asked) : used(site?.card?.menu, site?.day), today = square?.hours && used(hoursOf(square.hours, 0, day), asked)?.open, card = { ...(hours && { hours }), ...(today && { today }), ...(menu && { menu }), ...(menu && square?.takes && { takes: true, ...(square.carts && { carts: true }) }), ...(shows && { on: shows }), ...(ways && used(ways, site.day) && { ways }) };
  const isBusy = today || menu?.by === 'square' || shows?.all.length > 0, closed = !isBusy && listed?.still?.at && listed.still, still = site?.card?.gone && !isBusy ? { is: 'gone', by: 'site' } : closed ? { is: closed.is, by: 'Overture', at: closed.at } : Object.keys(card).length ? null : site?.card ? { is: 'there', by: 'site' } : listed?.still?.is === 'there' ? { is: 'there', by: 'Overture' } : null;
  // A number doesn't say that anybody is still there to answer it, and one of a place that's gone isn't passed on. Neither of the two makes anything else on the card older.
  const ask = still && still.is !== 'there' ? null : site?.card?.call ? { by: 'site', ...site.card.call } : map?.phone ? { by: 'map', number: map.phone } : null; if (!days.length) { if (still) used(still, still.by === 'site' ? site.day : listed.day); else if (ask) used(ask, map.day); }
  return days.length ? { read: dayOf(Math.min(...days)), ...card, ...(pages && still?.is !== 'gone' && { pages }), ...(ask && { call: ask }), ...(still && { still }) } : null;
}
