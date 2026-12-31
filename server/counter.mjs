// The counter: the real restaurants that take orders through Square, as far as we need to know them. A phone hears which ones there are around somewhere, a card gets their menu, and the till has a cart made there (carts.mjs).
// It sits beside the order book, because an order hangs on what it says. The container, which reads strangers' pages, can only ask it for a price.
// Three states, and somebody has to choose the last two on purpose. `off`: nobody asks Square anything. `look`: there are menus and prices, and ordering is up to them on the restaurant's own page. `order`: the helper can have a cart made.
// A real restaurant often has no website, so it's known by a word of ours, made from its name and its street. That's the same word on the phone, in what they sign, in the book and at the till.
import { createHash } from 'node:crypto';
import { namesFood } from '../agent/menu.mjs';
import { CARDS } from '../agent/shapes.mjs';
import { beside } from './map.mjs';
import { kindsOf } from './sellers.mjs';
import { createSilence, whyOf } from './silent.mjs';
import { isSquare } from './yes.mjs';

const MINUTE = 60_000, HOUR = 60 * MINUTE, DAY = 24 * HOUR, NEAR = 'near', MENU = 'menu', WHO = 'who', ASKED = 'asked';
/** How long something counts, in steps of so long. A list is good for six hours and a menu for one. Who a restaurant is stays longer than a yes does (yes.mjs). Only the step is written down, never the minute, and never who asked. */
export const STEP = { [NEAR]: 6 * HOUR, [MENU]: HOUR, [WHO]: DAY, [ASKED]: DAY }, LASTS = { [NEAR]: 1, [MENU]: 1, [WHO]: 3, [ASKED]: 1 };
/** How often a day anybody is asked, how many menus are read at once, and for how long somebody who didn't answer is left alone. */
export const MOST = { [NEAR]: 400, [MENU]: 3000 }, ATONCE = 4, LEAVE = 15 * MINUTE;
/** A menu that's a minute old is today's price. An older one is looked up again before anything hangs on it. */
export const FRESH = MINUTE;
export const STATES = ['off', 'look', 'order'], stateOf = said => STATES.includes(said) ? said : 'off';
/** What a restaurant is known by. */
export const idOf = ({ brand, name, address }) => createHash('sha256').update([brand, name, address].join('\n')).digest('base64url').slice(0, 16);
/** The number and the first real word of a street. "1716 L St" and "1716 L Street, Rear Alley" are one door. */
const door = address => { const [n, ...rest] = address.toLowerCase().split(/[\s,.]+/); return `${n} ${rest.find(w => w.length > 1 && !/^(?:north|south|east|west|n|s|e|w)$/.test(w)) ?? rest[0] ?? ''}`; };
const eats = kinds => kinds.filter(k => k === 'bakery' || namesFood(k)), pause = ms => { let timer; return { over: new Promise(ok => { timer = setTimeout(ok, ms); }), stop: () => clearTimeout(timer) }; };

/** `sellers` is Square's own service (sellers.mjs), and `townOf` knows the town an area is in (nws.mjs). `state` is one of the three. `later` hears of work that goes on after an answer, and `tell` of what the owner should know. */
export function createCounter({ storage, state = 'off', sellers, townOf = async () => null, now = Date.now, patience = 3500, later = () => {}, tell = () => {} }) {
  const is = stateOf(state), all = (q, ...v) => storage.sql.exec(q, ...v).toArray(), step = part => Math.floor(now() / STEP[part]), busy = new Map(), seen = new Map(), waiting = []; let free = ATONCE, resting = 0;
  all('CREATE TABLE IF NOT EXISTS counter (name TEXT, part TEXT, step INTEGER, card TEXT, PRIMARY KEY (name, part)) WITHOUT ROWID');
  const heard = createSilence({ storage, tell, now, whose: { square: "Square's restaurants" } });
  const get = (name, part) => { const [row] = all('SELECT step, card FROM counter WHERE name = ? AND part = ?', name, part), age = row ? step(part) - row.step : -1; return age >= 0 && age < LASTS[part] ? { card: JSON.parse(row.card) } : null; };
  const put = (name, part, card) => { all('INSERT OR REPLACE INTO counter VALUES (?, ?, ?, ?)', name, part, step(part), JSON.stringify(card)); return card; };
  const who = id => get(id, WHO)?.card ?? null;
  /** One question to Square, if there's one left today and it isn't being left alone. A few at a time, so eight menus don't come as eight at once. */
  async function ask(part, work) {
    const n = get(part, ASKED)?.card ?? 0; if (n >= MOST[part]) throw new Error('Enough for today'); put(part, ASKED, n + 1);
    if (free) free--; else await new Promise(ok => waiting.push(ok));
    try { const said = await work(); heard('square'); return said; } catch (e) { resting = now() + LEAVE; heard('square', whyOf(e)); throw e; } finally { if (waiting.length) waiting.shift()(); else free++; }
  }
  /** Whoever asks for the same thing while it's on its way gets the same answer. */
  const once = (key, work) => { if (!busy.has(key)) { const mine = work().finally(() => busy.delete(key)); mine.catch(() => {}); busy.set(key, mine); later(mine.catch(() => {})); } return busy.get(key); };

  /** Writes down who somebody is. What was found out about them before stays: the way their menu is found, and what they sell. Two rows of one name at one street are one, and then nobody can tell whose hours they are. */
  function meet(area, day, rows) {
    const found = new Map(); for (const r of rows) { const id = idOf(r); found.set(id, found.has(id) ? { ...found.get(id), hours: null } : r); }
    for (const [id, { brand, name, address, about, hours }] of found) put(id, WHO, { ...who(id), brand, name, address, area, day, hours, kinds: [...new Set([...eats(kindsOf(brand, name, about)), ...who(id)?.sells ?? []])] });
    return [...found.keys()];
  }
  const around = (area, day) => once(`${NEAR} ${area}`, async () => put(`${area} ${day}`, NEAR, meet(area, day, await ask(NEAR, () => sellers.near(area)))));
  /** The menu of exactly that restaurant. Square finds it by its street and its town, or by its street and a point nearby, and says no rather than name another one. Still, a menu is only theirs if it has the number theirs had before, and if nobody at another door has it. */
  const read = id => once(`${MENU} ${id}`, async () => {
    const it = who(id); if (!it) return null; const [lat, lon] = it.area.split(','), near = await townOf(it.area).catch(() => null), ways = it.at ? [it.at] : [...(near ? [`${it.address}, ${near.town}, ${near.state}`] : []), `${it.address} near ${lat}, ${lon}${near ? `, ${near.state}` : ''}`];
    let menu = null, at = ''; for (at of ways) { menu = await ask(MENU, () => sellers.menu({ brand: it.brand, at })); if (menu) break; }
    const others = menu ? all('SELECT name, card FROM counter WHERE part = ? AND name <> ?', WHO, id).map(r => JSON.parse(r.card)).filter(o => o.unit === menu.unit && door(o.address) !== door(it.address)) : [];
    if (menu && (others.length || (it.unit && it.unit !== menu.unit))) menu = null; seen.set(id, { at: now(), menu }); for (const [k, s] of seen) if (now() - s.at > FRESH) seen.delete(k); put(id, MENU, menu);
    if (menu) { const sells = eats(kindsOf(...menu.dishes.map(d => d.name))); put(id, WHO, { ...who(id) ?? it, at, unit: menu.unit, sells, kinds: [...new Set([...it.kinds, ...sells])] }); } return menu;
  });
  /** What's on the menu this minute. It throws when nobody can say. */
  const fresh = async id => { const had = seen.get(id); return had && now() - had.at <= FRESH ? had.menu : read(id); };
  const rests = () => now() < resting, idFor = shop => isSquare(shop) ? shop.slice(shop.indexOf(':') + 1) : '';
  /** What some things cost there together, each named exactly as it is on the menu, or null when one of them isn't to be had with one tap, or they don't make it right now. */
  const bill = (menu, items) => { const all = items.map(name => menu?.dishes.find(d => d.name === name && !d.choose && !d.later)); return all.length && all.every(Boolean) ? { all, cents: all.reduce((n, d) => n + d.cents, 0) } : null; };

  return {
    state: is,
    /** Which restaurants around there take orders, as shared/sellers.json has it. While Square is still asked, there's more to come. A phone whose day isn't about ours hears nothing. */
    async near({ day, area }) {
      const none = { sellers: [] }; if (is === 'off' || Math.abs(Date.parse(day) - now()) > 1.6 * DAY) return none; const kept = () => get(`${area} ${day}`, NEAR)?.card;
      if (!kept() && !rests()) { const late = pause(patience); await Promise.race([late.over, around(area, day).catch(() => {})]); late.stop(); }
      const ids = kept(); if (!ids) return { ...none, ...(busy.has(`${NEAR} ${area}`) && { more: true }) };
      return { sellers: ids.flatMap(id => { const it = who(id); return it ? [{ square: id, names: [...new Set([it.brand, it.name])], address: it.address, ...(it.kinds.length && { sells: it.kinds }), ...(it.day === day && it.hours?.length === 0 && { shut: true }) }] : []; }) };
    },
    /** Has the menus of these read that nobody has read this hour. What comes back is what somebody could wait for. */
    look: ids => is === 'off' || rests() ? [] : ids.filter(id => who(id) && !get(id, MENU)).map(id => read(id).catch(() => {})),
    /** Whether the menu of one is still being read. */
    isBusy: id => busy.has(`${MENU} ${id}`),
    /** What a card gets to say about one, on the day that's asked about: its menu, today's hours, and whether an order can be made there. `carts` says that we know the page such an order has, and a phone that knows it too says so in its go. Null for one we don't know, or that isn't near where the phone says it is. */
    card(id, day, area) {
      const it = is === 'off' ? null : who(id); if (!it || !beside(it.area).nearBy(area)) return null; const menu = get(id, MENU)?.card, dishes = menu?.dishes.map(({ name, in: part, cents, choose }) => ({ name, ...(part && { in: part }), cents, ...(choose && { choose }) }));
      return { ...(it.hours && it.day === day && { hours: it.hours }), ...(dishes?.length && { menu: { by: 'square', ...(!menu.lost && { whole: true }), all: dishes } }), ...(dishes?.length && is === 'order' && { takes: true, carts: true }) };
    },
    /** Whether a shop is one of these and an order can be made there. */
    takes: shop => is === 'order' && Boolean(who(idFor(shop))),
    /** What some things cost there right now, for the container. Nothing at all unless an order can be made there, and then there's nothing to say yes to. */
    async price({ shop, items }) {
      if (!this.takes(shop) || !Array.isArray(items) || !items.length || items.length > 20) return {};
      const paid = bill(await fresh(idFor(shop)).catch(() => null), items); return paid ? { cents: paid.cents, said: paid.all.map(d => d.name) } : {};
    },
    /** What the cart is made of, looked up again right before: { unit, lines }, or { no } with what's in the way. It throws when Square can't say, and then nobody orders anything. */
    async basket({ shop, items, cents }) {
      const id = idFor(shop), it = who(id); if (!this.takes(shop)) return { no: 'SWITCHED_OFF' };
      const [menu, rows] = await Promise.all([fresh(id), ask(NEAR, () => sellers.open(it.area, it.brand))]), paid = bill(menu, items);
      if (!rows.some(r => idOf(r) === id)) return { no: 'NOT_OPEN' }; if (!paid) return { no: 'NOT_ON_THE_MENU' }; if (paid.cents !== cents) return { no: 'ANOTHER_PRICE' };
      return { unit: menu.unit, lines: [...new Set(paid.all)].map(d => ({ item: d.item, size: d.size, many: paid.all.filter(x => x === d).length })) };
    },
    /** Asks for the cart itself. There's nothing to ask unless somebody switched orders on. */
    cart: basket => is === 'order' && sellers.cart ? sellers.cart(basket) : Promise.resolve({ no: 'SWITCHED_OFF' }),
    /** What has had its time goes. It says when the next will have, or null. */
    tidy() {
      for (const part of Object.keys(LASTS)) all('DELETE FROM counter WHERE part = ? AND (step > ? OR step <= ?)', part, step(part), step(part) - LASTS[part]);
      const next = all('SELECT part, min(step) AS step FROM counter GROUP BY part').map(r => (r.step + LASTS[r.part]) * STEP[r.part]); return next.length ? Math.min(...next) : null;
    },
  };
}
