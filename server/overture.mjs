// Which places have closed, by the open list of all places that Overture Maps Foundation publishes every month, and which of the others somebody has confirmed. A place that has closed for good doesn't go up any more, once it's surely the same one.
// Hiding a good place by mistake is just as bad as sending somebody to an empty shop. So another business at the same address isn't meant, and as soon as the list has the same place nearby without saying that it's closed, nobody goes by the one that has.
// Whoever shows any of it names Overture Maps Foundation, because the data comes with the CDLA Permissive 2.0 and the Apache License 2.0 (docs/sources.md).
// The list is 16 files with 13 GB. Where in them each piece of the United States is, and how long, is in overture.json, which `npm run places` writes (places.mjs), so nobody has to read a table of contents before the first place. How a piece is written is parquet.mjs's business.
// What's read is the same for everything in one square of the map, about five kilometers wide, and in the middle of Manhattan two. So whoever has the files can tell which square somebody asked about, and nothing smaller.
import { samePlace } from '../agent/dated.mjs';
import { ownSite } from '../agent/links.mjs';
import { KM, NOTHING, apart, around, beside, called, cellOf } from './map.mjs';
import list from './overture.json' with { type: 'json' };
import { Unreadable } from './parquet.mjs';
import { Replaced, TooMuch, asking, each, open } from './ranges.mjs';
import { shopAt } from './yes.mjs';

export const PLACES = 'https://overturemaps-us-west-2.s3.us-west-2.amazonaws.com/', folderOf = release => `release/${release}/theme=places/type=place/`, AGENT = 'places-check';
/** The columns we need, in the order they have in the files. Where something is and whether it's still there is read first, and the long ones only of pieces that have something in the square. */
export const COLUMNS = { 'websites.list.element': 'text', 'names.primary': 'text', operating_status: 'text', 'bbox.xmin': 'number', 'bbox.ymin': 'number' };
const FIRST = [2, 3, 4], THEN = [0, 1], PATIENCE = 9000, SHUT = { permanently_closed: 1, temporarily_closed: 0 };
/** The most that's read for a square, in bytes, the most pieces it can be in, the most places anybody can hold for it, and the most that's kept of it, because nothing at Cloudflare keeps more than 2 MB in one. */
export const MOST = { read: 6_000_000, blocks: 40, places: 200_000, square: 1_900_000 };
/** In kilometers: how far beside a square it looks, how close the same place has to be to be taken for one that's still there, and how many spots a phone gets at the most. */
const EDGE = 1, TWIN = 0.2, SPOTS = 4;
/** How wide a square is, in hundredths of a degree. Where it'd take more than anybody should read, it's the smaller one. */
const SIZES = [5, 2];

/** Behind each column of a piece stands once more what it is, in about a hundred bytes. That's cheaper to read than to ask twice. */
const GAP = 500;

/** Four digits after the point are ten meters, and as whole numbers they're short. */
const FINE = 1e4;
/** One piece of the list as a row of whole numbers for overture.json: which file, how many places, how far it goes to the west, east, south and north, and for each column how far it begins behind the one before, how long it is, how many places have nothing there, and for a list how many values it has. */
export const rowOf = (file, [rows, ...columns]) => { let at = 0; const [x, y] = columns.slice(-2).map(c => c.slice(-2).map(n => Math.round(n * FINE))); return [file, rows, ...x, ...y, ...columns.flatMap(([start, size, nulls, ...more], k) => { const gap = start - at; at = start + size; return [gap, size, nulls, ...(k < columns.length - 2 ? more : [])]; })]; };
/** And back again, as `open` needs it. */
function blockOf([file, rows, west, east, south, north, ...rest], kinds) {
  let at = 0, i = 0; const [w, e, s, n] = [west, east, south, north].map(v => v / FINE);
  const columns = kinds.map((k, c) => { const [gap, size, nulls] = rest.slice(i, i += 3), start = at + gap; at = start + size; return [start, size, nulls, ...(k.rep ? [rest[i++]] : []), ...(k.isText ? [] : c === kinds.length - 2 ? [w, e] : [s, n])]; });
  return { file, sides: [s, w, n, e], block: [rows, ...columns] };
}

/** A name in a square kilometer, as one number. Two can have the same one, and in the most crowded square that's one in 50,000, for something that only says who goes first. */
const printOf = (name, lat, lon) => { let h = 0x811c9dc5; for (const b of Buffer.from(`${name}\n${lat},${lon}`)) h = Math.imul(h ^ b, 0x01000193) >>> 0; return h; };
/** The same area in whole numbers, so that nobody's zeros make a difference. */
const wholes = area => area.split(',').map(n => Math.round(Number(n) * 100));
/** Which areas a point can be meant by: the one it's in, and the next one when it's just beside it, as `beside` has it. */
const areasOf = n => [...new Set([-0.001, 0.001].map(by => Math.round((n + by) * 100)))];

/** Words that half of a city's businesses have in their name, so sharing one of them says nothing. */
const FIRMS = new Set('inc llc ltd co corp corporation company group associates partners management international usa new york'.split(' '));
/** What's kept of a square, out of the places in it that have `closed` and all `others`: `gone`, one row for each that has closed and isn't there a second time, with its name as `called` has it, where it was, its website, and 1 when it's for good. And `here`, which places in which square kilometer are surely open, as numbers that nobody can read a name out of. */
export function keptOf(closed, others) {
  const here = [], by = new Map(), all = [...closed], keys = r => [`=${r.name}`, ...new Set(r.name.split(' ').filter(w => !FIRMS.has(w))), ...(r.host ? [`@${r.host}`] : [])], isStillThere = new Set();
  // Whoever is meant twice shares a word or a website, and in a city that leaves few to compare.
  for (const r of all) for (const k of keys(r)) by.has(k) ? by.get(k).push(r) : by.set(k, [r]);
  for (const o of others) {
    if (o.status === 'open') for (const lat of areasOf(o.lat)) for (const lon of areasOf(o.lon)) here.push(printOf(o.name, lat, lon));
    // One that nobody says anything about can be open just as well, so it counts here, too.
    for (const k of keys(o)) for (const r of by.get(k) ?? []) if (Math.abs(r.lat - o.lat) * KM < TWIN && !isStillThere.has(r) && apart([r.lat, r.lon], [o.lat, o.lon]) < TWIN && (o.name === r.name || (o.host && o.host === r.host) || samePlace(o.name, r.name))) isStillThere.add(r);
  }
  return { gone: all.filter(r => !isStillThere.has(r)).map(r => [r.name, +r.lat.toFixed(4), +r.lon.toFixed(4), r.host, SHUT[r.status]]), here: Buffer.from(Uint32Array.from(here).sort().filter((p, i, all) => p !== all[i - 1]).buffer).toString('base64') };
}
/** What the list says about a place, or null: that it's closed, and at which spots, or that it's there. It's surely the same one when it goes by the same name, or by the same website and nearly the same name, it's in the same square kilometer, and it doesn't have another website.
 *  Whether it's the very spot only the phone can tell, because nobody else knows where exactly a place is that somebody might go to. */
export function stillIn({ gone = [], here = '' }, { name, area, site }) {
  const { within } = beside(area), is = called(name), own = site ? shopAt(site) : null, fits = gone.filter(([n, lat, lon, host]) => within(lat, lon) && (n === is || (own && host === own && samePlace(n, is))) && !(own && host && host !== own));
  if (fits.length) return { is: fits.every(([, , , , good]) => good) ? 'gone' : 'away', at: fits.slice(0, SPOTS).map(([, lat, lon]) => `${lat.toFixed(4)},${lon.toFixed(4)}`) };
  const all = Buffer.from(here, 'base64'), print = printOf(is, ...wholes(area)); for (let i = 0; i + 4 <= all.length; i += 4) if (all.readUInt32LE(i) === print) return { is: 'there' }; return null;
}

/** Asks the list about one square, as `squareOf` calls it. What comes of it is what `keptOf` keeps, NOTHING when the square takes more than anybody should read, and an error when nobody answers, or only half. Outside of what overture.json knows, nobody is asked. */
export function createPlaces({ send = fetch, patience = PATIENCE, from = list } = {}) {
  let all = null; const book = file => { const [name, size, tag] = from.files[file]; return { url: `${PLACES}${folderOf(from.release)}${name}`, size, tag, kinds: from.kinds }; }, long = (some, of) => some.reduce((sum, { block }) => of.reduce((sum, k) => sum + block[k + 1][1], sum), 0);
  /** The pieces that touch a square, and its sides. */
  const near = square => { all ??= from.blocks.map(b => blockOf(b, from.kinds)); const [lat, lon, size] = square.split(',').map(Number), sides = around([lat, lon], size / 100, EDGE).map(Number), [s, w, n, e] = sides; return { sides, blocks: all.filter(({ sides: [a, b, c, d] }) => a <= n && c >= s && b <= e && d >= w) }; };
  /** The square an area is in, by its corner in the southwest and how wide it is. Null for a place that isn't on Earth. */
  function squareOf(area) { if (!cellOf(area)) return null; let square; for (const size of SIZES) { square = `${wholes(area).map(n => (Math.floor(n / size) * size / 100).toFixed(2))},${size}`; if (long(near(square).blocks, [...FIRST, ...THEN]) <= MOST.read) break; } return square; }
  async function read(square) {
    const { sides: [s, w, n, e], blocks } = near(square); if (!blocks.length) return keptOf([], []); if (blocks.length > MOST.blocks || long(blocks, FIRST) > MOST.read) return NOTHING;
    const stop = new AbortController(), timer = setTimeout(() => stop.abort(), patience), pieces = (b, some) => { const it = book(b.file); return open(asking(it.url, { send, signal: stop.signal, agent: AGENT }), it, b.block, some, GAP); }; let room = MOST.places;
    try {
      const found = (await each(blocks, async b => {
        const one = await pieces(b, FIRST), [status, lon, lat] = FIRST.map(k => one(k)), at = [];
        for (let i = 0; i < b.block[0]; i++) { const y = lat(i), x = lon(i); if (y !== null && x !== null && y >= s && y <= n && x >= w && x <= e) { if (--room < 0) throw new TooMuch(); at.push({ i, lat: y, lon: x, status: status(i) }); } } return { b, at };
      })).filter(f => f.at.length);
      if (long(blocks, FIRST) + long(found.map(f => f.b), THEN) > MOST.read) throw new TooMuch();
      // In the middle of Manhattan that's 130,000 places, more than there's room for at once. So the pieces stay packed, and are gone through twice: for those that have closed, and then for all others.
      const packed = await each(found, async ({ b, at }) => ({ at, one: await pieces(b, THEN) })), rows = function* (isShut) { for (const { at, one } of packed) { const [site, name] = THEN.map(k => one(k)); for (const { i, ...r } of at) if (r.status in SHUT === isShut) { const is = called(name(i) ?? ''); if (is && is.length <= 100) yield { ...r, name: is, host: hostOf(site(i)) }; } } }, kept = keptOf(rows(true), rows(false));
      return Buffer.byteLength(JSON.stringify(kept)) > MOST.square ? NOTHING : kept;
    } catch (e) {
      if (e instanceof TooMuch) return NOTHING; if (e instanceof Replaced) throw new Unreadable("The list of places isn't the one that overture.json is about"); throw e;
    } finally { clearTimeout(timer); stop.abort(); }
  }
  return { squareOf, read };
}
/** A place's website by its own name, or nothing. A page at one of the big platforms isn't anybody's own. */
const hostOf = web => { const site = web && web.length <= 300 ? ownSite(/^https?:/i.test(web) ? web : `https://${web}`) : null; return site ? shopAt(site.href) : ''; };
