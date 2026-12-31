// A stand-in for whoever publishes the file with all the places (server/map.mjs), and for the file itself, as small as a test needs it. It's written the way DuckDB writes the real one: the same columns with others in between, levels in runs, a dictionary where that's shorter, and everything packed.
// It gives out ranges as the real host does, and writes down what it was asked, so a test can say what somebody there could learn.
// A test can have something wrong written at any step, and everything after that step fits again. So nobody but the reader can notice.
import { zstdCompressSync } from 'node:zlib';
import { MAP } from '../server/map.mjs';

const I32 = 5, I64 = 6, TEXT = 8, LIST = 9, THING = 12, number = n => { const out = []; do { const low = n % 128; n = Math.floor(n / 128); out.push(n ? low + 128 : low); } while (n); return Buffer.from(out); };
const written = (kind, v) => kind === THING ? thing(v) : kind === TEXT ? Buffer.concat([number(Buffer.byteLength(v)), Buffer.from(v)]) : kind === LIST ? Buffer.concat([v[1].length < 15 ? Buffer.from([v[1].length << 4 | v[0]]) : Buffer.concat([Buffer.from([0xf0 | v[0]]), number(v[1].length)]), ...v[1].map(one => written(v[0], one))]) : number(v < 0 ? -2 * v - 1 : 2 * v);
/** A thing with numbered fields the way Thrift writes one, out of { number: [kind, value] }. */
export const thing = fields => { const parts = []; let last = 0; for (const [id, [kind, v]] of Object.entries(fields)) { parts.push(Buffer.from([id - last << 4 | kind]), written(kind, v)); last = Number(id); } return Buffer.concat([...parts, Buffer.from([0])]); };

const little = (n, long) => { const b = Buffer.alloc(long); for (let i = 0; i < long; i++) b[i] = Math.floor(n / 256 ** i) % 256; return b; }, bitsOf = most => most.toString(2).length;
/** Numbers of a few bits each: what comes eight times or more in one go, and the others side by side, with the last ones filled up to 256. */
export function runs(all, bits) {
  const parts = [], same = i => { let n = 1; while (i + n < all.length && all[i + n] === all[i]) n++; return n; };
  for (let i = 0; i < all.length;) {
    if (same(i) >= 8) { const n = same(i); parts.push(number(n * 2), little(all[i], Math.ceil(bits / 8))); i += n; continue; }
    let to = i + 8; while (to < all.length && to - i < 256 && same(to) < 8) to += 8; const many = to < all.length ? to - i : 256, side = Buffer.alloc(many * bits / 8);
    for (let k = 0; k < many && i + k < all.length; k++) for (let b = 0; b < bits; b++) if (Math.floor(all[i + k] / 2 ** b) % 2) side[k * bits + b >> 3] |= 1 << (k * bits + b) % 8; parts.push(number(many / 8 * 2 + 1), side); i += many;
  }
  return Buffer.concat(parts);
}
const long = b => Buffer.concat([little(b.length, 4), b]), float = n => { const b = Buffer.alloc(4); b.writeFloatLE(n); return b; }, double = n => { const b = Buffer.alloc(8); b.writeDoubleLE(n); return b; }, plain = ({ isText, isWide }, all) => Buffer.concat(all.map(v => isText ? long(Buffer.from(v)) : isWide ? double(v) : float(v)));

/** The columns of the real file that count, in their order, and a few that nobody asked for. `def` and `rep` are how many boxes and lists a value is in. */
const COLUMNS = [
  ['id', p => p.id ?? 7], ['name.list.element', p => p.name === undefined ? null : [p.name].flat(), { isText: true, def: 3, rep: 1 }], ['operator', () => 'nobody of ours', { isText: true }], ['brand', p => p.brand, { isText: true }], ['brand:wikidata', p => p.sign, { isText: true }], ['phone', p => p.phone ?? '555-0142', { isText: true }], ['website', p => p.site, { isText: true }], ['opening_hours', p => p.rule, { isText: true }], ['sport', () => null, { isText: true }],
  ['bbox.xmin', p => p.at[1], { def: 2 }], ['bbox.ymin', p => p.at[0], { def: 2 }], ['bbox.xmax', p => p.at[1], { def: 2 }], ['bbox.ymax', p => p.at[0], { def: 2 }],
];
export const leaf = (name, isText, isWide) => ({ 1: [I32, isText ? 6 : isWide ? 5 : 4], 3: [I32, 1], 4: [TEXT, name] }), box = (name, inside, how = 1) => ({ 3: [I32, how], 4: [TEXT, name], 5: [I32, inside] });
const SCHEMA = [box('duckdb_schema', 10, 0), leaf('id'), box('name', 1), box('list', 1, 2), leaf('element', true), ...['operator', 'brand', 'brand:wikidata', 'phone', 'website', 'opening_hours', 'sport'].map(n => leaf(n, true)), box('bbox', 4), ...['xmin', 'ymin', 'xmax', 'ymax'].map(n => leaf(n))];

/** How the map is written, and by whom. `ways` is what a dictionary and the numbers that lead into it are called, and with `always` there's one even when it isn't shorter. */
export const MAPS = { columns: COLUMNS, schema: SCHEMA, by: 'DuckDB version v1.5.5', ways: [2, 2], always: false };
/** The file. `blocks` is a list of blocks of places, { name, at: [lat, lon], rule, site, brand, sign, phone }, and nothing in it has to be there but `at`. `table` is how another list is written (overture.mjs). `change(step, what, where)` can give back something else for `what` at every step: the levels and indexes of a page, the page, how it's packed, its head, what the table of contents says about a column and a block, all of that, and its bytes. */
export function fileOf(blocks, { change = (_, what) => what, packed = b => zstdCompressSync(b), table: { columns: COLUMNS, schema: SCHEMA, by, ways, always } = MAPS } = {}) {
  const parts = [Buffer.from('PAR1')]; let at = 4; const add = b => { parts.push(b); at += b.length; };
  const groups = blocks.map((places, block) => {
    const columns = COLUMNS.map(([column, of, { isText = false, isWide = false, def = 1, rep = 0 } = {}]) => {
      const what = { isText, isWide }, where = { block, column }, begin = at, cells = places.map(p => of(p) ?? null); let raw = 0;
      const all = change('values', cells.flatMap(v => !rep ? [[0, v === null ? 0 : def, v]] : v === null ? [[0, 0, null]] : !v.length ? [[0, 1, null]] : v.map((one, i) => [i ? 1 : 0, one === null ? 2 : def, one])), where), full = all.filter(([, d]) => d === def).map(([, , v]) => v), words = [...new Set(full)], isListed = always || words.length < full.length / (isText ? 1 : 2);
      const page = (kind, body, head) => { const b = change('page', body, { ...where, kind }), z = change('packed', packed(b), { ...where, kind }), h = thing(change('head', { 1: [I32, kind === 'dictionary' ? 2 : 0], 2: [I32, b.length], 3: [I32, z.length], ...head }, { ...where, kind })); add(h); add(z); raw += h.length + b.length; };
      const listAt = isListed ? at : null; if (isListed) page('dictionary', plain(what, words), { 7: [THING, { 1: [I32, words.length], 2: [I32, ways[0]] }] });
      const dataAt = at, level = (most, i, what) => most ? long(change(what, runs(change(`${what} levels`, all.map(a => a[i]), where), bitsOf(most)), where)) : Buffer.alloc(0), bits = bitsOf(Math.max(words.length - 1, 1));
      page('data', Buffer.concat([level(rep, 0, 'list'), level(def, 1, 'full'), isListed ? Buffer.concat([Buffer.from([bits]), runs(change('indexes', full.map(v => words.indexOf(v)), { ...where, words: words.length }), bits)]) : plain(what, full)]), { 5: [THING, { 1: [I32, all.length], 2: [I32, isListed ? ways[1] : 0], 3: [I32, 3], 4: [I32, 3] }] });
      const ends = full.length && !isText ? [Math.max(...full), Math.min(...full)].map(isWide ? double : float) : full.length ? [full.toSorted().at(-1), full.toSorted()[0]].map(s => Buffer.from(s)) : [];
      return { 2: [I64, 0], 3: [THING, change('chunk', { 1: [I32, isText ? 6 : isWide ? 5 : 4], 2: [LIST, [I32, [isListed ? ways[1] : 0]]], 3: [LIST, [TEXT, column.split('.')]], 4: [I32, 6], 5: [I64, all.length], 6: [I64, raw], 7: [I64, at - begin], 9: [I64, dataAt], ...(listAt && { 11: [I64, listAt] }), 12: [THING, { 3: [I64, all.length - full.length], 4: [I64, words.length], ...(ends.length && { 5: [TEXT, ends[0]], 6: [TEXT, ends[1]] }) }] }, where)] };
    });
    return change('block', { 1: [LIST, [THING, columns]], 2: [I64, 1000], 3: [I64, places.length] }, { block });
  });
  const book = change('bytes', thing(change('book', { 1: [I32, 1], 2: [LIST, [THING, SCHEMA]], 3: [I64, blocks.flat().length], 4: [LIST, [THING, groups]], 5: [LIST, [THING, [{ 1: [TEXT, 'made'], 2: [TEXT, 'up'] }]]], 6: [TEXT, by] }, {})), {}); add(book); add(little(book.length, 4)); add(Buffer.from('PAR1')); return Buffer.concat(parts);
}

/** Whoever has the file, at `url`. `file` and `tag` can be another one from one request to the next, and `answer` can say something else than the real host would. `seen` is every request that came, with how many bytes went back. */
export function layercake(file, more = {}) {
  const it = { file, url: MAP, tag: '"a-made-up-tag-1"', seen: [], answer: () => null, ...more };
  it.send = async (url, { method = 'GET', headers = {}, body, redirect, signal } = {}) => {
    const one = { url: String(url), method, headers: Object.fromEntries(new Headers(headers)), body, redirect, bytes: 0 }; it.seen.push(one); const said = await it.answer(one, { signal, n: it.seen.length }); if (said) return said; if (one.url !== it.url || method !== 'GET') return new Response('no such file', { status: 404 });
    const tag = one.headers['if-match'], size = it.file.length, base = { etag: it.tag, 'accept-ranges': 'bytes', 'content-type': 'application/octet-stream' }; if (tag && tag !== it.tag) return new Response(null, { status: 412 });
    const [, a, b] = /^bytes=(\d*)-(\d*)$/.exec(one.headers.range ?? '') ?? [], from = a ? Number(a) : b ? size - Number(b) : 0, to = a && b ? Math.min(Number(b), size - 1) : size - 1; if (from < 0 || from > to) return new Response(null, { status: 416 }); one.bytes = to - from + 1;
    return new Response(it.file.subarray(from, to + 1), { status: one.headers.range ? 206 : 200, headers: { ...base, 'content-length': String(one.bytes), ...(one.headers.range && { 'content-range': `bytes ${from}-${to}/${size}` }) } });
  };
  return it;
}
