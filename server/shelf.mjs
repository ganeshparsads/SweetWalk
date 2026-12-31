// What places say about themselves, kept for a while, so nobody's website is asked twice and a phone hears back in a moment. A phone asks about up to eight places, and gets a card for each as shared/cards.json has it.
// What's kept is what a place publishes, by its website, with the day it was read. Not who asked, not what else they asked about, and not when. So nobody who gets hold of it learns where anybody was going.
// It asks four. Whoever reads the websites, in one call for all of them, and that one is taken for a stranger (card.mjs). OpenStreetMap, when a place's own website doesn't say when it's open. Ticketmaster, when there's a key and the website doesn't say all of what's on. And the open list of places from Overture, for whether a place has closed for good. Nobody waits long for any of them: what isn't there yet comes along the next time.
// The same code works in the object at Cloudflare, on your computer and in tests, as the desk does (desk.mjs).
import { createHash } from 'node:crypto';
import { only } from '../agent/choose.mjs';
import { count, dayOf } from '../agent/dated.mjs';
import { ownSite } from '../agent/links.mjs';
import { cardOf, isCard, isReading } from './card.mjs';
import { NOTHING, called, cellOf, sameIn } from './map.mjs';
import { stillIn } from './overture.mjs';
import { createSilence, whyOf } from './silent.mjs';
import { showsAt } from './tickets.mjs';
import { shopAt } from './yes.mjs';

const DAY = 864e5, MINUTE = 60_000, SOLD = 'tickets', MAP = 'map', LIST = 'places', BOOK = 'contents';
/** Which reader a website was read by (cards.mjs). When it stops saying something that was wrong, this goes up, and nothing is told any more from what the one before it had read. Otherwise that could go on for a week. */
export const READER = 2;
const ALL = `all ${READER}`, ON = `on ${READER}`;
/** For how many days something counts. What's on can be sold out tomorrow, and a website that nobody could read may be there again. There's a new list of places every month. */
export const LASTS = { [ALL]: 7, [ON]: 1, [MAP]: 7, [SOLD]: 1, [LIST]: 30, [BOOK]: 7 }, UNREAD = 1;
/** How many squares of the map a day anybody is asked about, how many addresses of one website are read in a week, and for how long somebody who didn't answer is left alone. */
export const SQUARES = { [MAP]: 100, [SOLD]: 300, [LIST]: 100 }, LEAVE = 15 * MINUTE;
const OTHERS = [MAP, SOLD, LIST], FEW = 4, GAP = 600, WHOSE = { [MAP]: "OpenStreetMap's opening hours", [SOLD]: "Ticketmaster's shows", [LIST]: "Overture's list of places" };
/** What was put behind an address to see where somebody comes from. */
const TRACKS = /^(?:utm_\w+|srsltid|y_source|gclid|fbclid|msclkid|mc_[ce]id|_ga)$/i;

const pause = ms => { let timer; return { over: new Promise(ok => { timer = setTimeout(ok, ms); }), stop: () => clearTimeout(timer) }; };
/** A website by its own name, and the address to read it at. Two branches of a shop can have a page each. */
function siteOf(site) { const u = ownSite(site); if (!u) return null; for (const k of [...u.searchParams.keys()]) if (TRACKS.test(k)) u.searchParams.delete(k); const host = shopAt(u.href); return { host, url: u.href, key: `${host}${u.pathname.replace(/(?<=.)\/$/, '')}${u.search}`, own: [host, `www.${host}`] }; }
/** Tells one place from another that has the same website, and says no more than that. */
const print = ({ name, area }) => createHash('sha256').update(`${called(name)}\n${area}`).digest('base64url').slice(0, 16);

/** `read` has a few websites read: { day, places } in, and { ok, cards } out, or { ok: false, limit } (agent/runner.mjs). `map` and `tickets` get what's in one square of the map (map.mjs, tickets.mjs), `overture` has squares of its own (overture.mjs), and without them nobody is asked.
 *  The map is a long file with a table of contents, and that's kept here too, so the map is handed a drawer for it.
 *  `counter` knows the restaurants that sell through Square (counter.mjs), and has their menus.
 *  `patience` is how long a phone waits at the most, and `brief` how long it waits for those three alone. `later` hears of work that goes on after the answer, and `tell` of a source that has had nothing for anybody for more than a day. */
export function createShelf({ storage, read, map = null, tickets = null, overture = null, counter = null, now = Date.now, patience = 3500, brief = 1200, gap = GAP, later = () => {}, tell = () => {} }) {
  const { sql } = storage, busy = new Map(), alone = { [MAP]: 0, [SOLD]: 0, [LIST]: 0 }, lines = {}; let resting = 0;
  // Without a number for each row there's nothing that says which came first, so nothing says what was asked for together.
  sql.exec('CREATE TABLE IF NOT EXISTS shelf (name TEXT, part TEXT, whose TEXT, day INTEGER, card TEXT, PRIMARY KEY (name, part)) WITHOUT ROWID');
  const heard = createSilence({ storage, tell, now, whose: WHOSE });
  const today = () => Math.floor(now() / DAY), all = (q, ...v) => sql.exec(q, ...v).toArray(), rests = () => now() < resting, isSpent = () => resting - now() > MINUTE;
  const get = (name, part) => { const [row] = all('SELECT whose, day, card FROM shelf WHERE name = ? AND part = ?', name, part), age = row ? today() - row.day : -1; return age >= 0 && age < (row.card === 'null' ? UNREAD : LASTS[part]) ? { whose: row.whose, day: row.day, card: JSON.parse(row.card) } : null; };
  const put = (name, part, whose, day, card) => { all('INSERT OR REPLACE INTO shelf VALUES (?, ?, ?, ?, ?)', name, part, whose, day, JSON.stringify(card)); };
  const start = (key, work) => { busy.set(key, work); later(work); };
  /** Somebody who looks into it every day keeps it, and otherwise it goes after a week like everything else. */
  const drawer = { get() { const had = get(BOOK, BOOK); if (had?.card && had.day < today()) drawer.put(had.card); return had?.card ?? null; }, put: card => put(BOOK, BOOK, '', today(), card) };
  /** How many addresses of one website were read this week. */
  const readOf = host => all(`SELECT count(*) AS n FROM shelf WHERE part = '${ALL}' AND day > ? AND substr(name, 1, ?) = ?`, today() - LASTS[ALL], host.length + 1, `${host}/`)[0].n;

  /** What's known about a place by now, what there is still to read, and what somebody else could add. */
  function about(place, square) {
    const { name, area } = place, cell = cellOf(area), theirs = siteOf(place.site), near = cell && square(cell, MAP), same = near?.card && sameIn(near.card, { name, area, site: theirs?.url }), site = theirs ?? siteOf(same?.site), whose = print(place), kept = site && get(site.key, ALL), mine = kept?.whose === whose && kept.card ? kept : null, on = mine && get(site.key, ON), spot = overture?.squareOf(area), listed = spot && square(spot, LIST);
    const wants = !site ? null : !kept ? readOf(site.host) < FEW ? ALL : null : mine?.card.calendar && !on ? ON : null, sold = cell && square(cell, SOLD);
    return { name, area, at: { [MAP]: cell, [SOLD]: cell, [LIST]: spot }, whose, ...site, wants, calendar: mine?.card.calendar, lacks: { [MAP]: !mine?.card.hours, [SOLD]: !on?.card?.on?.whole, [LIST]: !mine?.card.gone }, card: day => cardOf({ day, square: place.square && counter?.card(place.square, day, area), site: mine, on, map: same && { rule: same.rule, phone: same.phone, day: near.day }, tickets: sold && { all: showsAt(sold.card, place), day: sold.day }, listed: listed?.card && { still: stillIn(listed.card, { name, area, site: site?.url }), day: listed.day } }) };
  }
  /** Eight places are mostly in one or two squares, and a square is a lot to read. */
  const squares = () => { const had = new Map(); return (cell, part) => { const k = `${part} ${cell}`; if (!had.has(k)) had.set(k, get(cell, part)); return had.get(k); }; };

  /** Has the websites read that nobody has read yet, in one call. A limit is over at midnight, and after any other trouble everybody gets a minute. */
  function readThem(known) {
    const fresh = new Map(); if (rests()) return;
    const room = host => readOf(host) + [...busy.keys(), ...fresh.keys()].filter(k => k.startsWith(`${host}/`)).length < FEW;
    for (const k of known) if (k.wants && !busy.has(k.key) && !fresh.has(k.key) && (k.wants === ON || room(k.host))) fresh.set(k.key, k);
    if (!fresh.size) return; const t = today(), them = [...fresh.values()];
    const work = Promise.resolve().then(() => read({ day: dayOf(t - 1), places: them.map(k => ({ name: k.name, site: k.url, area: k.area, ...(k.wants === ON && { calendar: k.calendar }) })) })).then(said => {
      if (said?.ok !== true || !Array.isArray(said.cards) || said.cards.length !== them.length) { resting = said?.limit === true ? (t + 1) * DAY : now() + MINUTE; return; }
      them.forEach((k, i) => {
        const card = said.cards[i]; if (only(card, { late: v => v === true })) return;   // it's still being read, and comes with the next call
        const { on, ...rest } = isReading(card, k.own) ? card : { none: true }; if (k.wants === ALL) put(k.key, ALL, k.whose, t, rest.none ? null : rest); if (k.wants === ON || !rest.none) put(k.key, ON, k.whose, t, rest.none ? null : { ...(on && { on }) });
      });
    }).catch(() => { resting = now() + MINUTE; }).finally(() => { for (const key of fresh.keys()) busy.delete(key); });
    for (const key of fresh.keys()) start(key, work);
  }
  /** Asks one of the other three about a square, one question at a time. */
  function askAbout(part, cell) {
    const source = { [MAP]: map, [SOLD]: tickets, [LIST]: overture?.read }[part], key = `${part} ${cell}`, left = () => now() < alone[part]; if (!source || !cell || busy.has(key) || left() || get(cell, part)) return;
    if (all('SELECT count(*) AS n FROM shelf WHERE part = ? AND day = ?', part, today())[0].n + [...busy.keys()].filter(k => k.startsWith(`${part} `)).length >= SQUARES[part]) return;
    const work = (lines[part] ?? Promise.resolve()).then(async () => { if (left()) return; const t = today(), rows = await source(cell, dayOf(t), drawer); put(cell, part, '', t, rows); heard(part, rows === NOTHING && 'a region takes more than there is room for'); })
      .catch(e => { alone[part] = now() + LEAVE; heard(part, whyOf(e)); }).catch(() => {}).finally(() => busy.delete(key));
    lines[part] = work.then(() => pause(gap).over); start(key, work);
  }
  return {
    /** The answer to what a phone asked, as shared/cards.json has it. A phone whose day isn't about ours is told nothing, because nobody reads that far ahead.
     *  After trouble it says that there's more to come, or a phone would take our trouble for a place that says nothing, and not ask again for an hour. Once the limit is reached there's no more today. */
    async ask({ day, places }) {
      const cards = places.map(() => null); if (Math.abs(count(day) - today()) > 1) return { cards };
      const known = (square => places.map(p => about(p, square)))(squares()), mine = key => busy.has(key) ? [busy.get(key)] : []; readThem(known);
      const sold = places.map(p => p.square).filter(Boolean), menus = counter?.look(sold) ?? [];
      for (const part of OTHERS) for (const k of known) if (k.lacks[part]) askAbout(part, k.at[part]);
      const others = k => OTHERS.filter(part => k.lacks[part]).map(part => `${part} ${k.at[part]}`), [soon, late] = [pause(brief), pause(patience)];
      await Promise.race([late.over, Promise.all([...menus, ...known.flatMap(k => mine(k.key)), Promise.race([soon.over, Promise.all(known.flatMap(others).flatMap(mine))])])]); soon.stop(); late.stop();
      const then = (square => places.map(p => about(p, square)))(squares()), more = then.some(k => (k.wants && (busy.has(k.key) || !isSpent())) || others(k).some(key => busy.has(key))) || sold.some(id => counter?.isBusy(id));
      return { cards: then.map(k => { const card = k.card(day); return isCard(card, day, k.own) ? card : null; }), ...(more && { more }) };
    },
    /** What has had its time goes. It says when there's something to do again, which is at midnight, or null when there's nothing left. */
    tidy() {
      const t = today(); all(`DELETE FROM shelf WHERE day > ? OR day <= ? - CASE WHEN card = 'null' THEN ${UNREAD} ${Object.entries(LASTS).map(([part, days]) => `WHEN part = '${part}' THEN ${days}`).join(' ')} ELSE ${UNREAD} END`, t, t);
      return all('SELECT 1 FROM shelf LIMIT 1').length ? (t + 1) * DAY : null;
    },
  };
}
