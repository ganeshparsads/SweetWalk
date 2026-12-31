// What people have written down in OpenStreetMap about the places around somewhere: when they're open, and sometimes which website is really theirs, and the number at the door. A card only goes by it when a place's own website doesn't say (shelf.mjs), and only when it's surely the same place.
// Whoever shows any of it names "© OpenStreetMap contributors", because the data comes with the ODbL (docs/sources.md).
// OpenStreetMap US publishes all places of the world as one file, for programs that only need a part of it. Its table of contents says where on Earth each block of it is, and out of a few blocks this reads the few columns it needs. How they're written is parquet.mjs's business.
// What's read is the same for everything within half a degree, about fifty kilometers. So whoever has the file can tell which region somebody asked about, and nothing smaller, and the next square of that region costs nothing.
import { samePlace } from '../agent/dated.mjs';
import { numberOf, ownSite } from '../agent/links.mjs';
import { letters } from '../agent/menu.mjs';
import { Unreadable, contentsOf } from './parquet.mjs';
import { Replaced, TooMuch, asking, each, open } from './ranges.mjs';
import { shopAt } from './yes.mjs';

export const MAP = 'https://data.openstreetmap.us/layercake/pois.parquet';
/** A degree to the north, in kilometers. */
export const KM = 111.2;
const SIZE = 0.05, REGION = 0.5, CLOSE = 1.5, AWAY = 6, HALF = 0.005, SLACK = 0.001, PATIENCE = 9000;
/** The columns we need. Where something is and when it's open is read first, and the others only of blocks that have something with hours in the region. A building is where its corner in the southwest is. That's a few meters from its middle, and the middle would take two more columns, which are the long ones.
 *  The phone numbers are the least of it: when they're missing, too long or nobody can read them, everything else is there all the same. */
const COLUMNS = { 'bbox.xmin': 'number', 'bbox.ymin': 'number', opening_hours: 'text', 'name.list.element': 'text', website: 'text', brand: 'text', 'brand:wikidata': 'text', phone: 'text' }, FIRST = [0, 1, 2], THEN = [3, 4, 5, 6], PHONE = 7;
/** The most that's read of a table of contents and for one region, in bytes, the most blocks it can be in, and the most room its places can take, at 400 bytes for each and two for every letter. Today's table of contents has 5 MB, and the slowest one of 8 MB that anybody could write takes a fifth of a second to read. New York is the most crowded region we've read, and its places take 13 MB. A square is kept in one piece, and nothing at Cloudflare keeps more than 2 MB in one. In the most crowded one, in the south of Manhattan, there are 8,568 places in 0.9 MB. */
export const MOST = { book: 8_000_000, read: 8_000_000, blocks: 16, region: 20_000_000, square: 1_900_000 };

/** The square an area is in, about five kilometers from edge to edge, by its corner in the southwest. Null for a place that isn't on Earth. */
export function cellOf(area) {
  const at = area.split(',').map(Number); if (at.length !== 2 || !at.every(Number.isFinite) || Math.abs(at[0]) > 85 || Math.abs(at[1]) > 180) return null;
  return at.map(n => (Math.floor(n / SIZE + 1e-6) * SIZE).toFixed(2)).join(',');
}
/** The four sides of what lies around a corner, south, west, north and east, and `edge` kilometers beside it. That's as far as twins are looked for, so that a place at the edge isn't alone there by mistake. */
export const around = ([lat, lon], size, edge = CLOSE) => { const up = edge / KM, wide = up / Math.cos((Math.abs(lat) + size) * Math.PI / 180); return [lat - up, lon - wide, lat + size + up, lon + size + wide].map(n => n.toFixed(3)); };
export const boxOf = cell => around(cell.split(',').map(Number), SIZE);
/** The same for the whole region a square is in. */
export const regionOf = cell => around(cell.split(',').map(n => Math.floor(n / REGION + 1e-6) * REGION), REGION);
const within = sides => { const [s, w, n, e] = sides.map(Number); return (lat, lon) => lat !== null && lon !== null && lat >= s && lat <= n && lon >= w && lon <= e; };
export const middleOf = cell => cell.split(',').map(n => Number(n) + SIZE / 2);
/** Kilometers between two points that are close to each other. */
export const apart = ([a, b], [c, d]) => Math.hypot(a - c, (b - d) * Math.cos(a * Math.PI / 180)) * KM;

/** What everybody in such a region gets. Nobody else gets this very list, so it can be told from a square with nothing in it. */
export const NOTHING = Object.freeze([]);

/** Asks the map about one square. What comes of it is one row for each place that has a name and hours: its name as `called` has it, where it is, when it's open, its website, whether it's one of a chain, and its phone number. It throws when nobody answers, or only half.
 *  `kept` is where the table of contents stays, { get, put }, because it's long, and the same until there's another file. The region somebody asked about last is remembered for that `day`. */
export function createMap({ send = fetch, patience = PATIENCE } = {}) {
  let mine = null, last = {}; const own = { get: () => mine, put: book => { mine = book; } };
  /** The table of contents of the file that's there now. Its last eight bytes say how long that is. */
  async function contents(ask) {
    const { bytes: end, ...file } = await ask('-8', 8), long = end.readUInt32LE(0), at = file.size - 8 - long; if (end.toString('latin1', 4) !== 'PAR1' || !long || long > MOST.book || at < 4) throw new Unreadable("That isn't the map we know");
    const { bytes } = await ask(`${at}-${at + long - 1}`, long, file), { phone, ...others } = COLUMNS;
    try { return { ...file, ...contentsOf(bytes, COLUMNS, at) }; } catch { const book = contentsOf(bytes, others, at); book.kinds.push({ name: 'phone', none: true }); return { ...file, ...book }; }
  }
  /** Everything with hours in a region. It holds one unpacked column at a time, and of the texts only what's in the region. */
  async function placesIn(sides, book, ask) {
    const [s, w, n, e] = sides.map(Number), isIn = within(sides), long = (blocks, some) => blocks.reduce((sum, b) => some.reduce((sum, k) => sum + b[k + 1][1], sum), 0), near = book.blocks.filter(([, x, y]) => x[3] <= e && x[4] >= w && y[3] <= n && y[4] >= s); if (near.length > MOST.blocks || long(near, FIRST) > MOST.read) throw new TooMuch();
    let room = MOST.region; const hold = (text, more = 0) => { if (text !== null && (room -= text.length * 2 + more) < 0) throw new TooMuch(); return text; };
    const found = (await each(near, async b => {
      const one = await open(ask, book, b, FIRST), [lon, lat] = [0, 1].map(k => { const says = one(k), all = new Float64Array(b[0]); for (let i = 0; i < b[0]; i++) all[i] = says(i) ?? NaN; return all; }), rule = one(2), at = [];
      for (let i = 0; i < b[0]; i++) if (isIn(lat[i], lon[i])) { const says = hold(rule(i), 400); if (says) at.push({ i, lat: lat[i], lon: lon[i], rule: says }); } return { b, at };
    })).filter(f => f.at.length);
    const fits = some => long(near, FIRST) + long(found.map(f => f.b), some) <= MOST.read, some = !book.kinds[PHONE].none && fits([...THEN, PHONE]) ? [...THEN, PHONE] : THEN; if (!fits(some)) throw new TooMuch();
    return (await each(found, async ({ b, at }) => {
      const one = await open(ask, book, b, some), [names, sites, brands, ids] = THEN.map(k => { const says = one(k); return at.map(({ i }) => hold(says(i))); }); let phones = []; if (some.includes(PHONE)) try { const says = one(PHONE); phones = at.map(({ i }) => numberOf(says(i))?.join('')); } catch (e) { if (!(e instanceof Unreadable)) throw e; }
      return at.map(({ lat, lon, rule }, i) => rowOf({ tags: { name: names[i], opening_hours: rule, website: sites[i], brand: brands[i], 'brand:wikidata': ids[i], phone: phones[i] }, lat, lon })).filter(Boolean);
    })).flat();
  }
  /** All of it in one go, and once more from the top when somebody put another file there in the middle. A table of contents that led to something nobody can read goes, too. Whatever is still on its way when it's over is called back.
   *  A region that takes too much has nothing, for everybody in it, because half of it could be missing the twin of a place. That isn't an error: nobody would be asked again for a quarter of an hour, about any other region either. */
  async function read(sides, kept) {
    const stop = new AbortController(), timer = setTimeout(() => stop.abort(), patience), ask = asking(MAP, { send, signal: stop.signal, agent: 'detour-map-check' }), had = () => { const book = kept.get(); return String(book?.kinds.map(k => k.name)) === String(Object.keys(COLUMNS)) ? book : null; };
    try {
      for (let again = false; ; again = true) try { let book = had(); if (!book) kept.put(book = await contents(ask)); return await placesIn(sides, book, ask); }
      catch (e) { if (e instanceof TooMuch) return NOTHING; const isNew = e instanceof Replaced; if (isNew || e instanceof Unreadable) kept.put(null); if (again || !isNew) throw e; }
    } finally { clearTimeout(timer); stop.abort(); }
  }
  return async (cell, day, kept = own) => {
    const sides = regionOf(cell), key = `${sides} ${day}`; if (last.key !== key) { const now = { key, places: read(sides, kept) }; last = now; now.places.catch(() => { if (last === now) last = {}; }); }
    const all = await last.places, isIn = within(boxOf(cell)), rows = all === NOTHING ? all : all.filter(([, lat, lon]) => isIn(lat, lon)); return Buffer.byteLength(JSON.stringify(rows)) > MOST.square ? [] : rows;
  };
}
const short = (s, most) => typeof s === 'string' && s.length > 0 && s.length <= most;
export function rowOf({ tags, lat, lon }) {
  const { name, opening_hours: rule, website: web } = tags, site = short(web, 300) && ownSite(/^https?:/i.test(web) ? web : `https://${web}`);
  return short(name, 100) && short(rule, 400) && [lat, lon].every(Number.isFinite) ? [called(name), ...[lat, lon].map(n => +n.toFixed(4)), rule, site ? site.href : '', tags.brand || tags['brand:wikidata'] ? 1 : 0, numberOf(tags.phone)?.join('') ?? ''] : null;
}

/** A place's name as far as it tells places apart. Two people write the same one down in two ways. */
export const called = s => letters(s).split(' ').filter(w => w !== 'the' && w !== 'and').join(' ').replace(/\btheatre\b/g, 'theater').replace(/\bcentre\b/g, 'center');
/** How a point lies to an area that was rounded to about a kilometer: in it or just beside it, and close enough for two places to be taken for each other. `nearBy` is another area that somebody could walk to from there. */
export const beside = area => { const here = area.split(',').map(Number); return { within: (lat, lon) => Math.abs(lat - here[0]) <= HALF + SLACK && Math.abs(lon - here[1]) <= HALF + SLACK, nearTo: (lat, lon) => apart(here, [lat, lon]) < CLOSE, nearBy: other => apart(here, other.split(',').map(Number)) < AWAY }; };
/** What the map says about a place, { rule, site, phone }, when it's surely the same one: it goes by the same name, or by the same website and nearly the same name, it's in the same square kilometer, and it doesn't have another website.
 *  Where the map has two of them nearby, they have to say the same, because nobody can tell which one is meant. And one of a chain only counts by a page of its own, because the next one can be just as close, and the map doesn't have its hours.
 *  In five cities 49 of 278 places were sure that way, all of them the right one. Of 9,733 places whose hours the map doesn't have, 13 would have got somebody else's. */
export function sameIn(rows, { name, area, site }) {
  const { within, nearTo } = beside(area), is = called(name), own = site ? shopAt(site) : null, theirs = web => web ? shopAt(web) : null, near = rows.filter(([, lat, lon]) => nearTo(lat, lon));
  const fits = near.filter(([n, , , , web]) => (n === is || (own && theirs(web) === own && samePlace(n, is))) && !(own && web && theirs(web) !== own));
  const page = site && new URL(site).pathname !== '/' ? site : null; if (fits.some(([, , , , web, chain]) => chain && web !== page)) return null;
  if (!fits.some(([, lat, lon]) => within(lat, lon)) || new Set(fits.map(([, , , rule]) => rule)).size > 1) return null; const sites = new Set(fits.map(([, , , , web]) => web).filter(Boolean));
  const phones = new Set(fits.map(([, , , , , , n]) => n).filter(Boolean));
  return { rule: fits[0][3], site: sites.size === 1 ? [...sites][0] : null, phone: phones.size === 1 ? numberOf([...phones][0]) : null };
}
