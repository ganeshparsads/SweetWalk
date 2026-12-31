// Reads single columns out of a Parquet file. That's how a table is published that's too big to hold: its rows come in blocks, each column of a block is in one piece, and a table of contents at the end says where. Bytes go in here and values come out. Where the bytes are from is somebody else's business (ranges.mjs).
// It believes nothing it reads. Every number in there is held against what's really there before anybody goes by it, and what doesn't add up to the last byte is refused as a whole, because a list that has slipped by one gives every place its neighbor's hours.
// It knows one way to write a column, and no other: one dictionary at the most, then one page with everything, both packed with Zstandard. DuckDB does it like that for the map (map.mjs), and Arrow for the list of places (overture.mjs). What the numbers mean is at https://parquet.apache.org/docs/file-format/.
import { constants, zstdDecompressSync } from 'node:zlib';

/** The most there may be of anything, with room to grow, because one column that's too big anywhere on Earth is a file nobody can read. Today there are 514 blocks of 122,880 rows with 79 columns, and the longest one of ours is 0.8 MB packed and 3 MB unpacked. Blocks times columns is what a table of contents takes its time for. A text on OpenStreetMap has 255 letters at the most, and a letter four bytes. A column of the list of places is nine boxes deep. */
const MOST = { blocks: 1500, columns: 200, values: 2 ** 18, packed: 2 ** 22, bytes: 6 * 2 ** 20, text: 255 * 4, deep: 12 };
/** Something in there doesn't add up. */
export class Unreadable extends Error {}
const no = why => { throw new Unreadable(`Nobody can read that: ${why}`); };

/** What somebody wants to know from a thing with numbered fields: a number, some bytes, another such thing, or a list of them, as [what, how many at the most, what's made of each]. */
const WHOLE = 'whole', BYTES = 'bytes';
/** Goes through bytes once, from the first to the last and never past it. Things with numbered fields are written the way Thrift does it, its compact way. */
function through(b) {
  let at = 0; const left = () => b.length - at, pass = n => n <= left() ? at += n : no('it ends too soon'), take = n => b.subarray(at, pass(n)), byte = () => at < b.length ? b[at++] : no('it ends too soon');
  const count = () => { let n = 0; for (let i = 0, by = 1; i < 10; i++, by *= 128) { const x = byte(); n += (x & 127) * by; if (x < 128) return Number.isSafeInteger(n) ? n : no('a number is too big'); } return no('a number never ends'); };
  /** The same with room for a minus, and nothing we want to know has one. */
  const whole = () => { const n = count(); return n % 2 ? no('a number is below zero') : n / 2; };
  const listed = () => { const head = byte(); return { kind: head & 15, many: head >> 4 < 15 ? head >> 4 : count() }; };
  const skip = (kind, deep) => {
    if (deep > MOST.deep) no('boxes in boxes'); if (kind === 1 || kind === 2) return; if (kind === 3) byte(); else if (kind > 3 && kind < 7) count(); else if (kind === 7) pass(8); else if (kind === 8) pass(count()); else if (kind === 12) thing({}, deep + 1);
    else if (kind === 9 || kind === 10) { const all = listed(); if (all.kind < 3) pass(all.many); else for (let i = 0; i < all.many; i++) skip(all.kind, deep + 1); } else no("there's something nobody knows");
  };
  const read = (want, kind, deep) => {
    if (want === WHOLE) return kind > 3 && kind < 7 ? whole() : no("a number isn't one");
    if (want === BYTES) return kind === 8 ? take(count()) : no("a text isn't one");
    if (!Array.isArray(want)) return kind === 12 ? thing(want, deep + 1) : no("a thing isn't one");
    if (kind !== 9) no("a list isn't one"); const [what, most, made = one => one] = want, all = listed(), out = []; if (all.many > most) no('a list is too long');
    for (let i = 0; i < all.many; i++) { const one = made(read(what, all.kind, deep + 1), i); if (one !== undefined) out.push(one); } return out;
  };
  /** One thing, as { number: what's there }. What nobody wants is passed over, and nothing comes twice, because the numbers only go up. */
  const thing = (want, deep = 0) => {
    if (deep > MOST.deep) no('boxes in boxes'); const had = {};
    for (let id = 0; ;) { const head = byte(); if (!head) return had; const next = head >> 4 ? id + (head >> 4) : whole(); if (next <= id) no('its fields are out of order'); id = next; if (want[id]) had[id] = read(want[id], head & 15, deep); else skip(head & 15, deep); }
  };
  return { left, take, count, thing };
}

const COLUMN = { 3: { 1: WHOLE, 3: [BYTES, MOST.deep, String], 4: WHOLE, 5: WHOLE, 6: WHOLE, 7: WHOLE, 9: WHOLE, 11: WHOLE, 12: { 3: WHOLE, 5: BYTES, 6: BYTES } } }, TEXT = 6, NUMBER = 4, WIDE = 5, ZSTD = 6;
/** The columns, out of the list of what's in what: each by its name, with what it holds and how many boxes and lists it's in. */
function columnsOf(all) {
  const out = []; let i = 0;
  const go = (above, def, rep) => { const { 3: how = 0, 4: name, 5: inside = 0, 1: holds } = all[i++] ?? no('a column is missing'), path = [...above, String(name)]; if (path.length > MOST.deep) no('boxes in boxes'); def += how ? 1 : 0; rep += how === 2 ? 1 : 0; if (!inside) out.push({ name: path.join('.'), holds, def, rep }); else for (let k = 0; k < inside; k++) go(path, def, rep); };
  const top = all[i++]?.[5]; for (let k = 0; k < top; k++) go([], 0, 0); return i === all.length ? out : no('a column belongs to nobody');
}
/** The table of contents, as short as it can be kept. `wanted` are the columns somebody needs, as { name: 'text' or 'number' }, and `end` is where all columns are over. What comes back is what's known about these columns everywhere, and for each block how many rows it has, and then for each of them [where it begins, how long it is, how many of its values are nothing, and then for a list how many values it has, or for numbers the smallest and the biggest]. */
export function contentsOf(bytes, wanted, end) {
  const all = []; let columns, mine, behind = 4, rows = 0;
  const column = ({ 3: c } = {}, i) => {
    if (!columns) { columns = columnsOf(all); mine = Object.keys(wanted).map(name => columns.filter(c => c.name === name).length === 1 ? columns.findIndex(c => c.name === name) : no(`there's no ${name}`)); }
    const start = c?.[11] ?? c?.[9], size = c?.[7], is = columns[i]; if (!(start >= behind && size > 0 && start + size <= end) || c[9] >= start + size || c[9] < start) no('its columns lie on top of each other'); behind = start + size; if (!mine.includes(i)) return {};
    const { 3: nulls, 5: high, 6: low } = c[12] ?? {}, isNumber = wanted[is.name] === 'number';
    if (c[1] !== is.holds || !(isNumber ? [NUMBER, WIDE] : [TEXT]).includes(is.holds) || (isNumber && is.rep) || c[3]?.join('.') !== is.name || c[4] !== ZSTD) no('a column is of a kind nobody here can read');
    if (!(size <= MOST.packed && c[6] <= MOST.bytes && c[5] <= MOST.values && nulls <= c[5])) no('a column is too big');
    // Rounded away from each other, because they're kept, and four digits are ten meters.
    const ends = isNumber ? [low, high].map(b => is.holds === WIDE ? b?.length === 8 ? b.readDoubleLE(0) : NaN : b?.length === 4 ? b.readFloatLE(0) : NaN) : []; if (isNumber && !(ends[0] <= ends[1] && ends.every(Number.isFinite))) no('nobody knows how big its numbers are');
    return { many: c[5], about: [start, size, nulls, ...(is.rep ? [c[5]] : []), ...(isNumber ? [Math.floor(ends[0] * 1e4) / 1e4, Math.ceil(ends[1] * 1e4) / 1e4] : [])] };
  };
  const block = ({ 1: has = [], 3: many }) => { if (!(many > 0) || has.length !== columns?.length || !mine.every(i => columns[i].rep ? has[i].many >= many : has[i].many === many)) no("a block doesn't have all its rows"); rows += many; return [many, ...mine.map(i => has[i].about)]; };
  // The first list has the columns and the boxes they're in.
  const book = through(bytes), { 3: total, 4: blocks = [] } = book.thing({ 2: [{ 1: WHOLE, 3: WHOLE, 4: BYTES, 5: WHOLE }, MOST.columns * 2, one => { all.push(one); }], 3: WHOLE, 4: [{ 1: [COLUMN, MOST.columns, column], 3: WHOLE }, MOST.blocks, block] });
  if (book.left() || !blocks.length || total !== rows) no("its table of contents doesn't add up"); return { kinds: mine.map(i => { const { name, holds, def, rep } = columns[i]; return { name, isText: holds === TEXT, ...(holds === WIDE && { isWide: true }), def, rep }; }), blocks };
}

const PAGE = { 1: WHOLE, 2: WHOLE, 3: WHOLE, 5: { 1: WHOLE, 2: WHOLE, 3: WHOLE, 4: WHOLE }, 7: { 1: WHOLE, 2: WHOLE } }, PLAIN = 0, LISTED = [2, 8], RUNS = 3, utf8 = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true });
/** Whoever packs can write down any size, so there's exactly as much room as the page asks for, and never more than what's left for its column. */
function unpacked(b, long, room) {
  if (!(long > 0 && long <= room)) no('a page is too big, or nothing'); let out;
  try { out = zstdDecompressSync(b, { maxOutputLength: long, params: { [constants.ZSTD_d_windowLogMax]: 22 } }); } catch { no("a page can't be unpacked"); }
  return out.length === long ? out : no('a page has another size than it says');
}
/** So many numbers of a few bits each, in runs: one number over and over, or many side by side, eight at a time. With the last one the bytes are over too, and none is above `top`. */
function runs(b, bits, many, top) {
  const out = new Uint32Array(many), all = through(b), mask = 2 ** bits - 1; let n = 0; if (!(bits <= 24)) no('its numbers are too long');
  while (all.left()) {
    const head = all.count(), long = Math.floor(head / 2); if (!long || n === many) no('it goes on after the end');
    if (head % 2) { const side = all.take(long * bits), to = Math.min(many, n + long * 8); for (let at = 0; n < to; at += bits) { const i = at >> 3; out[n++] = (side[i] | side[i + 1] << 8 | side[i + 2] << 16 | side[i + 3] << 24) >>> (at & 7) & mask; } }
    else { if (long > many - n) no('there are more than there should be'); out.fill(all.take(Math.ceil(bits / 8)).reduceRight((v, x) => v * 256 + x, 0), n, n += long); }
  }
  if (n !== many) no('there are fewer than there should be'); for (let i = 0; i < many; i++) if (out[i] > top) no("it means something that isn't there"); return out;
}
/** Values, one behind the other: a number takes four bytes, or eight where it's a wide one, and before a text stands how long it is. A text is only made of its bytes when somebody asks for it, and one that's longer than any can be is as good as none. */
function values(b, { isText, isWide }, many) {
  if (!isText) return b.length === many * (isWide ? 8 : 4) ? { many, at: isWide ? i => b.readDoubleLE(i * 8) : i => b.readFloatLE(i * 4) } : no("its numbers don't add up");
  if (!(many * 4 <= b.length)) no('there are fewer texts than it says'); const from = new Uint32Array(many + 1), had = []; let at = 0;
  for (let i = 0; i < many; i++) { from[i] = at; if (at + 4 > b.length) no('a text is missing'); at += 4 + b.readUInt32LE(at); if (at > b.length) no('a text is longer than what there is'); }
  if (at !== b.length) no("its texts don't add up"); from[many] = at; return { many, at: i => from[i + 1] - from[i] - 4 > MOST.text ? null : had[i] ??= textOf(b.subarray(from[i] + 4, from[i + 1])) };
}
const textOf = b => { try { return utf8.decode(b); } catch { return no("a text isn't one"); } };
/** Where no row has anything, Arrow writes a dictionary without a word in it. */
const EMPTY = Buffer.alloc(0);
/** One column of a block, as a way to ask what a row has there: a text, a number, or null. Of a list it's the first. `kind` and `about` are what the table of contents says. */
export function columnOf(bytes, kind, rows, about) {
  const { isText, def, rep } = kind, [, size, nulls, ...more] = about, many = rep ? more.shift() : rows, [low, high] = more; if (bytes.length !== size) no('it has another length than it should');
  const pages = through(bytes); let room = MOST.bytes; const page = () => { const head = pages.thing(PAGE), packed = pages.take(head[3]), body = head[1] === 2 && head[2] === 0 && head[7]?.[1] === 0 ? EMPTY : unpacked(packed, head[2], room); room -= body.length; return { ...head, body }; };
  let one = page(), all = null; if (one[1] === 2) { if (![PLAIN, 2].includes(one[7]?.[2])) no('its dictionary is written in some other way'); all = values(one.body, kind, one[7][1]); one = page(); }
  const { 5: how, body } = one; if (one[1] !== 0 || pages.left() || how?.[1] !== many) no("it isn't all on one page");
  // Which value is a row's own. A row begins wherever a list doesn't go on, and one that has nothing says so.
  const inside = through(body), level = (most, way) => !most ? null : way === RUNS ? runs(inside.take(inside.take(4).readUInt32LE(0)), 32 - Math.clz32(most), many, most) : no('its levels are written in some other way'), again = level(rep, how[4]), full = level(def, how[3]);
  const own = new Int32Array(rows).fill(-1); let row = -1, had = 0;
  for (let i = 0; i < many; i++) { const isNew = !again || !again[i]; if (isNew ? ++row === rows : row < 0) no('it has more rows than it should'); if (!full || full[i] === def) { if (isNew) own[row] = had; had++; } }
  if (row !== rows - 1 || many - had !== nulls) no('some of its rows are missing');
  const rest = inside.take(inside.left()); let which = null; if (how[2] === PLAIN) all = values(rest, kind, had); else if (LISTED.includes(how[2]) && all && rest.length) which = runs(rest.subarray(1), rest[0], had, all.many - 1); else no('its values are written in some other way');
  if (!isText) for (let i = 0; i < all.many; i++) { const v = all.at(i); if (!(v >= low && v <= high)) no("a number is where it can't be"); }
  return at => own[at] < 0 ? null : all.at(which ? which[own[at]] : own[at]);
}
