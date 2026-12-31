// Asks Square's real service whether its answers still look the way we read them (server/sellers.mjs): a list with open and closed restaurants, one that's open, one that's closed, and a menu.
//   npm run check -- square
// Nobody told us when that service looked different from what our stand-in said, so every order at a real restaurant was turned down on 2026-12-29. A release asks first (docs/releasing.md).
// It only reads, like anybody who looks around a town. It isn't handed a way to make a cart, and whatever would ask for anything but a list or a menu throws. It says how many there were, and never who.
import { UNREAD, answerIn, createSellers, hoursIn, rowsIn, textOf } from '../server/sellers.mjs';

/** The middle of a few towns, to about a kilometer, from the west to the east. It's hardly ever night in all of them, and one with enough open and closed restaurants is enough. */
export const TOWNS = ['47.61,-122.33', '39.74,-104.99', '32.22,-110.93', '41.88,-87.63', '40.73,-73.99'];
/** What may be asked. */
const READS = ['discover-nearby-restaurants', 'get-single-menu'];
/** So many have to be open and so many closed before a list shows anything. One in five may be odd, or have closed between two questions. */
const ENOUGH = 3, most = (n, of) => n * 5 >= of * 4, key = r => [r.brand, r.name, r.address].join('\n');

/** { wrong, found }: what has changed, for people, and how many there were of everything. `found.menu` is nothing when no town had enough to look at. It throws when Square doesn't answer. */
export async function square({ send = (url, init) => fetch(url, init), towns = TOWNS, patience } = {}) {
  let text = ''; const sellers = createSellers({ patience, send: async (url, init) => {
    const { method, params } = JSON.parse(init.body); if (method !== 'tools/call' || !READS.includes(params.name)) throw new Error('This only reads');
    const r = await send(url, init); if (r.ok) try { text = textOf(answerIn(await r.clone().text())); } catch {} return r;
  } });
  const wrong = new Set(), found = { towns: 0, open: 0, closed: 0 }, heard = async work => { text = ''; const rows = await work; return { rows, text }; };
  for (const town of towns) {
    found.towns++; const wide = await heard(sellers.near(town)), only = await heard(sellers.open(town));
    for (const { text } of [wide, only]) if (!/^(?:Here are|No) restaurants (?:found )?near /.test(text)) wrong.add("a list doesn't begin the way it did");
    // Every numbered line is somebody, and what stands before the hours is their street.
    const rows = rowsIn(wide.text), lines = wide.text.match(/^\d+\. /gm)?.length ?? 0, hours = [...wide.text.matchAll(/ \(hours: ([^()]*)\)\s*$/gm)].map(m => hoursIn(m[1]));
    if (!most(rows.length, lines) || (!lines && wide.text.startsWith('Here are'))) wrong.add(`only ${rows.length} of ${lines} rows of a list can be read`); if (!most(hours.filter(Boolean).length, hours.length) || (rows.length && !hours.length)) wrong.add(`only ${hours.filter(Boolean).length} of ${hours.length} hours in a list can be read`);
    // The two lists have to say the same about everybody, and that's how a heading with another name is found.
    const there = new Set(rowsIn(only.text).map(key)), open = rows.filter(r => r.open), closed = rows.filter(r => !r.open), odd = open.filter(r => !there.has(key(r))).length + closed.filter(r => there.has(key(r))).length;
    if (!most(rows.length - odd, rows.length)) wrong.add(`of ${rows.length} restaurants ${odd} are open in one list and closed in the other`); if (/^(?:Open now|Closed):\s*$/m.test(only.text)) wrong.add('there are headings where only the open ones were asked for');
    if (wrong.size) break; Object.assign(found, { open: open.length, closed: closed.length }); if (open.length < ENOUGH || closed.length < ENOUGH) continue;
    // Now the way an order asks: for one of them by its name. A name that two of them have says nothing about either.
    const once = all => all.filter(r => wide.rows.some(w => key(w) === key(r)) && rows.filter(o => o.brand === r.brand).length === 1), [one] = once(open), [shut] = once(closed); if (!one || !shut) continue;
    const is = await heard(sellers.open(town, one.brand)), not = await heard(sellers.open(town, shut.brand));
    if (!is.rows.some(r => key(r) === key(one))) wrong.add("one that's open can't be found by its name"); if (not.rows.some(r => key(r) === key(shut)) || (!not.rows.length && !/^No restaurants found near .* that are currently open\./.test(not.text))) wrong.add("one that's closed isn't said to be");
    // Not everybody's menu can be found by the street, so a few of them are asked for.
    for (const r of once(open).slice(0, 4)) { const menu = await sellers.menu({ brand: r.brand, at: `${r.address} near ${town.split(',').join(', ')}` }).catch(e => { if (e.message !== UNREAD) throw e; return null; }); if (menu?.dishes.length) { found.menu = menu.dishes.length; found.now = menu.dishes.filter(d => !d.later && !d.choose).length; break; } }
    if (!found.menu) wrong.add('no menu can be read'); break;
  }
  return { wrong: [...wrong], found };
}
/** What it comes to, for people. */
export function toldOf({ wrong, found }) {
  if (wrong.length) return [...wrong.map(w => `✖ Square: ${w}.`), "Real restaurants can't be relied on until server/sellers.mjs reads this again. Until then: node edge/cloud.mjs --shops look"];
  if (!found.menu) return [`✖ In ${found.towns} towns there weren't enough open and closed restaurants to look at. Try again during the day.`];
  return [`✔ Square's lists look the way we read them: ${found.open} restaurants open and ${found.closed} closed in town ${found.towns}, and both lists agree.`, "✔ One that's open is found by its name, and one that's closed isn't.", `✔ A menu can be read: ${found.menu} things, ${found.now} of them to be had with one tap.`, '  No cart was asked for.'];
}
/** 0 when all is as it was, 1 when something has changed, and 2 when nobody can say. */
export async function mainOf(say = console.log, how) {
  let r; try { r = await square(how); } catch (e) { say(`✖ Square doesn't answer (${e.status ?? e.name}), so nobody knows. Try again in a minute.`); return 2; }
  toldOf(r).forEach(line => say(line)); return r.wrong.length ? 1 : r.found.menu ? 0 : 2;
}
