// Reading the file with all the places (server/map.mjs, server/parquet.mjs): the cases every runtime has to get right, a column that DuckDB really wrote, everything we could think of that can be wrong with a file, and some thousands broken at random.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { constants, zstdCompressSync, zstdDecompressSync } from 'node:zlib';
import { boxOf, cellOf, regionOf, rowOf } from '../server/map.mjs';
import { Unreadable, columnOf } from '../server/parquet.mjs';
import { fileOf, layercake } from './layercake.mjs';
import { CASES, CELL, R, TOWN, asked, spot } from './map.mjs';

for (const [name, work] of Object.entries(CASES)) test(name, work);

test('map: a square is known by its corner in the southwest, and a place that is not on Earth has none', () => { for (const [area, cell] of [['45.52,-122.68', '45.50,-122.70'], ['45.55,-122.7', '45.55,-122.70'], ['45.5,-122.65', '45.50,-122.65'], ['-33.87,151.21', '-33.90,151.20'], ['99.99,0', null], ['0,200', null]]) assert.equal(cellOf(area), cell, area); });

test('parquet: a column that DuckDB wrote says what somebody else reads in it, and not a letter less will do', () => {
  const { kind, rows, column, hours, different, first: [at, says], sha256, bytes } = JSON.parse(readFileSync(new URL('fixtures/opening-hours.json', import.meta.url), 'utf8')), real = Buffer.from(bytes, 'base64'), get = columnOf(real, kind, rows, column), all = Array.from({ length: rows }, (_, i) => get(i));
  assert.equal(all.filter(v => v !== null).length, hours); assert.equal(new Set(all.filter(v => v !== null)).size, different); assert.deepEqual([all.findIndex(v => v !== null), all[at]], [at, says]); assert.equal(createHash('sha256').update(all.map(v => v ?? '').join('\n')).digest('hex'), sha256);
  const [from, size, nulls] = column; for (const [b, k, n, about] of [[real.subarray(1), kind, rows, column], [real.subarray(0, -1), kind, rows, [from, size - 1, nulls]], [real, kind, rows - 1, column], [real, kind, rows + 1, column], [real, kind, rows, [from, size, nulls - 1]], [real, { ...kind, def: 2 }, rows, column], [real, { ...kind, isText: false }, rows, [...column, -200, 200]]]) assert.throws(() => columnOf(b, k, n, about), Unreadable);
});

/** Has something else written at one step of making the file, for one of its columns when it's given. */
const change = (step, column, made, kind) => (now, what, where) => now === step && (!column || where.column === column) && (!kind || where.kind === kind) && !where.block ? made(what, where) : what;
const four = n => { const b = Buffer.alloc(4); b.writeFloatLE(n); return b; }, set = (path, v) => fields => { const all = structuredClone(fields), keys = path.slice(0, -1); let one = all; for (const k of keys) one = one[k][1]; if (v === undefined) delete one[path.at(-1)]; else one[path.at(-1)] = [one[path.at(-1)]?.[0] ?? 6, v]; return all; };
/** The same town, crowded: where the same thing comes often enough, it's written down once, with how often. */
const crowd = TOWN.map(b => [b, b, b, b].flat().map(p => ({ ...p, sign: 'Q1' }))), nth = (all, i, v) => all.map((x, k) => k === i ? v : x), RULE = 'opening_hours', NAME = 'name.list.element', X = 'bbox.xmin';
/** Everything that can be wrong with a file, and what the reader says about it. Everything around the mistake fits, so if nobody looked for this one thing, places would get each other's hours, or something would never end. */
const WRONG = {
  'an index beyond the dictionary': [change('indexes', RULE, (all, { words }) => nth(all, 0, words)), /means something that isn't there/], 'a spot beyond the dictionary': [change('indexes', 'bbox.ymin', (all, { words }) => nth(all, 0, words)), /means something that isn't there/, crowd],
  'an index too many': [change('indexes', 'brand:wikidata', all => [...all, 0]), /more than there should be/, crowd],
  'an index too few': [change('indexes', 'brand:wikidata', all => all.slice(1)), /fewer than there should be/, crowd],
  'one more place has hours than there are hours': [change('full levels', RULE, all => all.map(() => 1)), /fewer than there should be|some of its rows are missing/],
  'a level that means nothing': [change('full levels', X, all => nth(all, 0, 3)), /means something that isn't there/],
  'a level too many': [change('full levels', RULE, () => Array(300).fill(1)), /more than there should be/],
  'a level too few': [change('full levels', 'brand:wikidata', all => all.slice(1)), /fewer than there should be/, crowd],
  'a list that goes on before it began': [change('list levels', NAME, all => nth(all, 0, 1)), /more rows than it should|rows are missing/],
  'a list that swallows the next row': [change('list levels', NAME, all => nth(all, 3, 1)), /rows are missing/],
  'a list that is two': [change('list levels', NAME, all => all.map(() => 0)), /more rows than it should/],
  'another number of rows without anything': [change('chunk', RULE, set([12, 3], 0)), /rows are missing/],
  'more rows than its columns have': [change('block', null, set([3], 6)), /doesn't have all its rows/],
  'fewer rows than its columns have': [change('block', null, set([3], 4)), /doesn't have all its rows/],
  'more rows than any block has': [change('chunk', RULE, set([5], 2 ** 18 + 1)), /too big/],
  'no rows': [change('block', null, set([3], 0)), /doesn't have all its rows/],
  'more rows than all the blocks have': [change('book', null, set([3], 99)), /doesn't add up/],
  'a column less in one block': [change('block', null, f => set([1], [12, f[1][1][1].slice(0, -1)])(f)), /doesn't have all its rows/],
  'two columns in each other\'s place': [change('block', null, f => { const all = f[1][1][1]; return set([1], [12, all.with(3, all[6]).with(6, all[3])])(f); }), /on top of each other|nobody here can read/],
  'a page that is bigger than it says': [change('head', RULE, set([2], 5)), /can't be unpacked/],
  'a page that says it is bigger than it is': [change('head', RULE, f => set([2], f[2][1] + 1)(f)), /another size than it says/],
  'a page that says it is as big as the sky': [change('head', RULE, set([2], 6 * 2 ** 20 + 1)), /too big/],
  'a page without a size': [change('head', RULE, set([2])), /too big, or nothing/],
  'a page that goes on in the next column': [change('head', RULE, f => set([3], f[3][1] + 1)(f)), /too soon|can't be unpacked/],
  'a page that ends before it does': [change('packed', RULE, b => b.subarray(0, -2)), /another size than it says|can't be unpacked/],
  'a page that nobody packed': [change('packed', RULE, b => Buffer.alloc(b.length, 65)), /can't be unpacked/],
  'a page that wants 128 MB to be unpacked': [change('packed', RULE, () => Buffer.concat([Buffer.from([0x28, 0xb5, 0x2f, 0xfd, 0, 27 - 10 << 3]), Buffer.from([9, 0, 0]), Buffer.from('x')])), /can't be unpacked/],
  'a page of another kind': [change('head', RULE, set([1], 3), 'data'), /isn't all on one page/],
  'a page with another number of values': [change('head', RULE, f => set([5, 1], f[5][1][1][1] + 1)(f), 'data'), /isn't all on one page/],
  'levels written the old way': [change('head', RULE, set([5, 3], 4), 'data'), /levels are written in some other way/], 'lists written the old way': [change('head', NAME, set([5, 4], 4), 'data'), /levels are written in some other way/],
  'values written in some other way': [change('head', RULE, set([5, 2], 5), 'data'), /values are written in some other way/], 'a dictionary written in some other way': [change('head', RULE, set([7, 2], 3), 'dictionary'), /dictionary is written in some other way/],
  'an index without a dictionary': [change('head', NAME, set([5, 2], 2), 'data'), /values are written in some other way/],
  'numbers of too many bits': [change('page', RULE, b => { const n = Buffer.from(b); n[4 + n.readUInt32LE(0)] = 25; return n; }, 'data'), /too long/],
  'a dictionary with fewer words than it says': [change('head', RULE, set([7, 1], 9), 'dictionary'), /a text is missing|fewer texts/], 'a dictionary with more words than it says': [change('head', RULE, set([7, 1], 1), 'dictionary'), /texts don't add up/], 'a dictionary with a million words': [change('head', RULE, set([7, 1], 1e6), 'dictionary'), /fewer texts than it says/],
  'a text that is longer than the page': [change('page', NAME, b => { const n = Buffer.from(b); n.writeUInt32LE(2 ** 31, n.indexOf('Kite Hill') - 4); return n; }), /longer than what there is/],
  'a text that is a letter shorter': [change('page', NAME, b => { const n = Buffer.from(b), at = n.indexOf('Kite Hill') - 4; n.writeUInt32LE(8, at); return n; }), /a text/],
  'something behind the last text': [change('page', NAME, b => Buffer.concat([b, Buffer.alloc(3)])), /texts don't add up/], 'something behind the last number': [change('page', X, b => Buffer.concat([b, Buffer.alloc(3)])), /numbers don't add up/], 'a number less': [change('page', X, b => b.subarray(0, -4)), /numbers don't add up/],
  'a text that is none': [change('page', NAME, b => { const n = Buffer.from(b); n[n.indexOf('Lucky')] = 0xff; return n; }), /a text isn't one/],
  'levels that are longer than the page': [change('page', RULE, b => { const n = Buffer.from(b); n.writeUInt32LE(1e9, 0); return n; }, 'data'), /too soon/],
  'runs of nothing, over and over': [change('full', RULE, () => Buffer.alloc(5000)), /after the end/], 'a run that never says how long it is': [change('full', RULE, () => Buffer.alloc(20, 0xff)), /never ends|too big/], 'a run of more than there is': [change('full', RULE, () => Buffer.from([0xff, 0xff, 0xff, 0x7f, 1])), /too soon/],
  'a place outside of where its block is': [change('chunk', X, set([12, 5], four(-122.68))), /where it can't be/], 'a place that is no number': [change('chunk', X, set([12, 5], four(NaN))), /how big its numbers are/], 'a block that is nowhere': [change('chunk', X, set([12, 5])), /how big its numbers are/], 'a block that ends before it begins': [change('chunk', X, set([12, 5], four(-123))), /how big its numbers are/],
  'two columns in the same place': [change('chunk', 'website', f => set([9], 4)(set([11])(f))), /on top of each other/], 'a column that reaches into the next': [change('chunk', RULE, f => set([7], f[7][1] + 1)(f)), /on top of each other/], 'a column in the table of contents': [change('chunk', 'bbox.ymax', set([7], 1e6)), /on top of each other/], 'a column of no length': [change('chunk', RULE, set([7], 0)), /on top of each other/], 'values before their dictionary': [change('chunk', RULE, f => set([9], f[11][1] - 1)(f)), /on top of each other/],
  'a column that is too long to read': [change('packed', RULE, b => Buffer.concat([b, Buffer.alloc(2 ** 22)]), 'data'), /too big/], 'a column that says it unpacks to too much': [change('chunk', RULE, set([6], 6 * 2 ** 20 + 1)), /too big/],
  'a column packed in some other way': [change('chunk', RULE, set([4], 1)), /nobody here can read/], 'a column that holds something else': [change('chunk', RULE, set([1], 4)), /nobody here can read/], 'a list of spots': [change('book', null, f => { const all = structuredClone(f); all[2][1][1].at(-4)[3][1] = 2; return all; }), /nobody here can read/], 'a spot in words': [change('chunk', X, set([1], 6)), /nobody here can read/], 'a column by another name': [change('chunk', RULE, set([3], [8, ['closing_hours']])), /nobody here can read/], 'a column with a minus': [change('chunk', RULE, set([7], -5)), /below zero/],
  'without a column we need': [change('book', null, f => { const all = structuredClone(f); all[2][1][1].find(e => e[4][1] === RULE)[4][1] = 'closing_hours'; return all; }), /there's no opening_hours/], 'with a column twice': [change('book', null, f => { const all = structuredClone(f); all[2][1][1].find(e => e[4][1] === 'phone')[4][1] = RULE; return all; }), /there's no opening_hours/], 'a column that belongs to nobody': [change('book', null, f => { const all = structuredClone(f); all[2][1][1][0][5][1] = 9; return all; }), /belongs to nobody/], 'a box that is never full': [change('book', null, f => { const all = structuredClone(f); all[2][1][1].at(-5)[5][1] = 99; return all; }), /a column is missing/], 'boxes in boxes in boxes': [change('book', null, f => { const all = structuredClone(f), list = all[2][1][1]; for (const e of list.slice(1)) e[5] = [5, 1]; return all; }), /boxes in boxes/],
  'more blocks than there can be': [change('book', null, f => set([4], [12, Array(1501).fill(f[4][1][1][0])])(f)), /list is too long/], 'more columns than there can be': [change('block', null, f => set([1], [12, Array(201).fill(f[1][1][1][0])])(f)), /list is too long/], 'more boxes around them than there can be': [change('book', null, f => set([2], [12, Array(401).fill(f[2][1][1][0])])(f)), /list is too long/],
  'something behind the table of contents': [change('bytes', null, b => Buffer.concat([b, Buffer.alloc(1)])), /doesn't add up/], 'a table of contents that breaks off': [change('bytes', null, b => b.subarray(0, -40)), /too soon/], 'fields in no order': [change('bytes', null, b => Buffer.concat([Buffer.from([0x35, 2, 0x05, 2, 2]), b])), /out of order/], 'a list of millions': [change('bytes', null, () => Buffer.concat([Buffer.from([0x49, 0xfc, 0xff, 0xff, 0xff, 0x7f]), Buffer.alloc(1000)])), /list is too long/], 'things in things without an end': [change('bytes', null, () => Buffer.alloc(100_000, 0x1c)), /boxes in boxes/], 'lists in lists without an end': [change('bytes', null, () => Buffer.concat([Buffer.from([0x19]), Buffer.alloc(100_000, 0x19)])), /boxes in boxes/], 'a kind of thing nobody knows': [change('bytes', null, () => Buffer.from([0x1d, 0])), /nobody knows/],
};
test('parquet: whatever can be wrong with a file is found, and nothing of it is taken', async t => {
  // Every one of them goes wrong because of that one mistake, so the same places without it are a file like any other.
  for (const [why, [spoil, says, town = TOWN]] of Object.entries(WRONG)) { assert.ok((await asked(layercake(fileOf(town))).ask()).length > 3, why); await assert.rejects(asked(layercake(fileOf(town, { change: spoil }))).ask(), e => e instanceof Unreadable && says.test(e.message) || assert.fail(`${why}: ${e.message}`), why); }
  t.diagnostic(`${Object.keys(WRONG).length} ways`);
});

/** A second reader, as simple as can be, bit by bit and with a list for everything. It only ever gets a file that the real one took. It says what's written there, and it throws where something doesn't add up, because then nobody should have taken it. */
function second(file, cell) {
  const sure = (is, why) => { if (!is) throw new Error(`It was taken, but ${why}`); }; let p = 0, b; const byte = () => { sure(p < b.length, 'it ends too soon'); return b[p++]; }, some = n => { sure(p + n <= b.length, 'it ends too soon'); return b.subarray(p, p += n); };
  const number = () => { let n = 0n, at = 0n; for (;;) { const x = byte(); n |= BigInt(x & 127) << at; at += 7n; if (x < 128) return n; } }, signed = () => { const n = number(); return Number(n % 2n ? -(n + 1n) / 2n : n / 2n); };
  const value = kind => ({ 1: () => true, 2: () => false, 3: byte, 4: signed, 5: signed, 6: signed, 7: () => some(8), 8: () => some(Number(number())), 9: list, 10: list, 12: fields })[kind](), list = () => { const head = byte(), many = head >> 4 === 15 ? Number(number()) : head >> 4; return Array.from({ length: many }, () => (head & 15) < 3 ? byte() : value(head & 15)); };
  function fields() { const all = {}; for (let id = 0; ;) { const head = byte(); if (!head) return all; id = head >> 4 ? id + (head >> 4) : signed(); all[id] = value(head & 15); } }
  const at = (bytes, from) => { [b, p] = [bytes, from]; return fields(); }, bits = bytes => Array.from(bytes, x => x.toString(2).padStart(8, '0').split('').reverse().join('')).join(''), little = text => parseInt(text.split('').reverse().join('') || '0', 2);
  const runs = (bytes, wide, many) => { const out = []; [b, p] = [bytes, 0]; while (p < b.length) { sure(out.length < many, 'more comes after the last one'); const head = Number(number()), long = Math.floor(head / 2), all = bits(some(head % 2 ? long * wide : Math.ceil(wide / 8))); for (let i = 0; i < (head % 2 ? long * 8 : long); i++) out.push(head % 2 ? little(all.slice(i * wide, (i + 1) * wide)) : little(all)); } sure(out.length >= many, 'some are missing'); return out.slice(0, many); };
  const plain = (all, isText, many) => { let q = 0; const out = Array.from({ length: many }, () => { sure(q + 4 <= all.length, 'a value is missing'); if (!isText) return all.readFloatLE((q += 4) - 4); const n = all.readUInt32LE(q); q += 4 + n; sure(q <= all.length, 'a text goes on after the end'); return n > 1020 ? null : all.toString('utf8', q - n, q); }); sure(q === all.length, 'there is something behind the last value'); return out; };
  /** What each row has in a column, from its place in the file, its pages and what the table of contents says about them. */
  const column = (chunk, rows, isText, def, rep) => {
    const begin = chunk[11] ?? chunk[9], bytes = file.subarray(begin, begin + chunk[7]); let from = 0, words, cells;
    while (from < bytes.length) {
      const head = at(bytes, from), page = zstdDecompressSync(some(head[3])); from = p; sure(!cells, 'another page comes after the one with the values'); sure(page.length === head[2], 'a page has another size than it says'); if (head[1] === 2) { words = plain(page, isText, head[7][1]); continue; }
      let q = 0; const many = head[5][1], level = most => { if (!most) return Array(many).fill(0); const n = page.readUInt32LE(q); q += 4 + n; sure(q <= page.length, 'its levels go on after the end'); return runs(page.subarray(q - n, q), most.toString(2).length, many); }, lists = level(rep), fulls = level(def), full = fulls.filter(d => d === def).length; sure([...lists.map(l => l <= rep), ...fulls.map(d => d <= def)].every(Boolean) && !lists[0], 'a level means nothing');
      const all = head[5][2] === 0 ? plain(page.subarray(q), isText, full) : runs(page.subarray(q + 1), page[q], full).map(i => { sure(i < words.length, 'something is not in the dictionary'); return words[i]; }); cells = []; for (let i = 0; i < many; i++) { const v = fulls[i] === def ? all.shift() : null; if (!lists[i]) cells.push(v); } sure(many === chunk[5] && many - full === chunk[12][3], 'the table of contents says something else');
    }
    sure(cells.length === rows, 'it has more rows than its block, or fewer'); return cells;
  };
  const end = file.length - 8, [s, w, n, e] = regionOf(cell).map(Number), [south, west, north, east] = boxOf(cell).map(Number), found = []; let last = 4;
  for (const { 1: chunks, 3: rows } of at(file.subarray(end - file.readUInt32LE(end), end), 0)[4]) {
    const all = chunks.map(c => c[3]); for (const c of all) { const begin = c[11] ?? c[9]; sure(begin >= last, 'two columns lie on top of each other'); last = begin + c[7]; }
    const of = name => all.find(c => c[3]?.map(String).join('.') === name), [x, y] = [of(X), of('bbox.ymin')], ends = c => [c[12][6], c[12][5]].map(b => b.readFloatLE(0)); if (ends(x)[0] > e || ends(x)[1] < w || ends(y)[0] > n || ends(y)[1] < s) continue;
    const [lon, lat, rule] = [column(x, rows, false, 2, 0), column(y, rows, false, 2, 0), column(of(RULE), rows, true, 1, 0)], isIn = i => rule[i] && lat[i] >= s && lat[i] <= n && lon[i] >= w && lon[i] <= e; for (const [c, all] of [[x, lon], [y, lat]]) sure(all.every(v => v === null || (v >= ends(c)[0] - 1e-4 && v <= ends(c)[1] + 1e-4)), 'something is where its block is not');
    if (!rule.some((_, i) => isIn(i))) continue; const name = column(of(NAME), rows, true, 3, 1), [site, brand, sign] = ['website', 'brand', 'brand:wikidata'].map(c => column(of(c), rows, true, 1, 0));
    // The number is good to have. When that column doesn't add up, or isn't there, everything else still counts.
    let phone = []; try { phone = column(of('phone'), rows, true, 1, 0); } catch { /* and nobody has one */ }
    rule.forEach((opening_hours, i) => { if (isIn(i)) found.push(rowOf({ tags: { name: name[i], opening_hours, website: site[i], brand: brand[i], 'brand:wikidata': sign[i], phone: phone[i] }, lat: lat[i], lon: lon[i] })); });
  }
  return found.filter(r => r && r[1] >= south && r[1] <= north && r[2] >= west && r[2] <= east);
}

/** Whoever has the file, in as few words as it takes, because this is about thousands of them. */
const plainly = file => async (_, { headers }) => { const [, a, b] = /^bytes=(\d*)-(\d+)$/.exec(headers.range), from = a ? Number(a) : file.length - Number(b), to = a ? Number(b) : file.length - 1, said = { etag: '"x"', 'content-range': `bytes ${from}-${to}/${file.length}` }; return { status: 206, headers: { get: name => said[name] ?? null }, body: Object.assign([file.subarray(from, to + 1)], { cancel: async () => {} }) }; };
/** Dice that fall the same way every time. */
const dice = seed => n => { seed = seed + 0x6d2b79f5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) % n; };
/** Something wrong with some bytes: one is another, some are gone, some come twice, or two pieces changed places. */
function spoiled(b, roll) {
  const n = Buffer.from(b); if (!n.length) return Buffer.from([roll(256)]); const i = roll(n.length), j = Math.min(n.length, i + 1 + roll(12)), k = roll(n.length);
  return [() => { n[i] ^= 1 << roll(8); return n; }, () => { n[i] = [0, 1, 127, 128, 255, roll(256)][roll(6)]; return n; }, () => Buffer.concat([n.subarray(0, i), n.subarray(j)]), () => Buffer.concat([n.subarray(0, j), n.subarray(i)]), () => n.subarray(0, i), () => Buffer.concat([n.subarray(0, k), n.subarray(i, j), n.subarray(k)]), () => { n.writeUIntLE(roll(2 ** 31), Math.min(i, Math.max(0, n.length - 4)), Math.min(4, n.length)); return n; }][roll(7)]();
}
const wrong = (n, roll) => [n + 1, n - 1, 0, 1, n * 2, Math.floor(n / 2), n + 128, 2 ** 31, 2 ** 45, roll(50)][roll(10)];
/** And with a thing that has numbered fields, somewhere in it: a number, some bytes, a field that's gone, or a list with one less, one twice or two the other way round. */
function amiss(fields, roll) {
  const all = structuredClone(fields), spots = [], look = (kind, v, put, drop) => { if (kind === 12) for (const id of Object.keys(v)) look(...v[id], x => { v[id][1] = x; }, () => { delete v[id]; }); else if (kind === 9) { if (v[1].length) spots.push(() => { const i = roll(v[1].length); v[1].splice(...[[i, 1], [i, 0, v[1][i]], [i, 1, v[1][roll(v[1].length)]]][roll(3)]); }); v[1].forEach((one, i) => look(v[0], one, x => { v[1][i] = x; })); } else { spots.push(() => put(kind === 8 ? spoiled(Buffer.from(v), roll) : wrong(v, roll))); if (drop) spots.push(drop); } };
  look(12, all); if (spots.length) spots[roll(spots.length)](); return all;
}
test('parquet: of thousands of files that are broken at random each is read right or not at all, and none of them for long', { timeout: 300_000 }, async t => {
  const packed = new Map(), pack = b => { const k = b.toString('latin1'); if (!packed.has(k)) packed.set(k, zstdCompressSync(b)); return packed.get(k); }, TOWNS = [TOWN, crowd, [Array.from({ length: 90 }, (_, i) => ({ ...(i % 9 && { name: `Shop ${i % 40}` }), at: spot(i % 7, i % 5), ...(i % 4 && { rule: `Mo-Su 0${i % 10}:00-1${i % 7}:00` }), ...(i % 3 === 0 && { site: `https://shop${i}.example/` }), ...(i % 8 === 0 && { brand: 'Two Scoops' }) })), TOWN[2], TOWN[0]]];
  // How often each step comes when a file is made, so that any of them can go wrong. Two times out of three it's in one of the columns we read.
  const OURS = [X, 'bbox.ymin', RULE, NAME, 'website', 'brand', 'brand:wikidata', 'phone'], steps = TOWNS.map(town => { const all = {}; fileOf(town, { packed: pack, change: (step, what, { column }) => { (all[step] ??= []).push(!column || OURS.includes(column)); return what; } }); return all; }), spoil = { 'full levels': 1, 'list levels': 1, indexes: 1, values: 1 };
  const said = { right: 0, no: 0, numbers: 0 }, whys = new Map(), FILES = 4000; let longest = 0;
  for (let n = 0; n < FILES; n++) {
    const roll = dice(n), k = n % TOWNS.length, whole = roll(6) === 0, names = Object.keys(steps[k]), step = names[roll(names.length)], all = steps[k][step], ours = all.map((is, i) => is || !roll(3) ? i : -1).filter(i => i >= 0), nth = ours[roll(ours.length)]; let seen = 0, hit = null;
    const change = (now, what, { column }) => { if (whole || now !== step || seen++ !== nth) return what; hit = column; if (Buffer.isBuffer(what)) return spoiled(what, roll); if (!Array.isArray(what)) return amiss(what, roll); const c = what.slice(), i = roll(c.length || 1); if (now === 'values') c[i] = [c[i]?.[0] ?? 0, c[i]?.[1] ?? 1, c[roll(c.length || 1)]?.[2] ?? null]; else if (spoil[now]) [() => { c[i] = wrong(c[i] ?? 0, roll) % 2 ** 20; }, () => c.splice(i, 1), () => c.splice(i, 0, c[i] ?? 0), () => { [c[i], c[0]] = [c[0] ?? 0, c[i] ?? 0]; }][roll(4)](); return c; };
    let file; try { file = fileOf(TOWNS[k], { change, packed: pack }); } catch { continue; } if (whole) file = spoiled(file, roll); const from = process.cpuUsage(); let rows, why;
    try { rows = await asked({ send: plainly(file) }).ask(); } catch (e) { why = e; } const { user, system } = process.cpuUsage(from), took = (user + system) / 1000; longest = Math.max(longest, took); assert.ok(took < 200, `file ${n} took ${took} ms`);
    if (why) { assert.ok(why instanceof Unreadable || /^(?:That isn't the map we know|The map has no answer)$/.test(why.message), `file ${n}: ${why.stack}`); said.no++; const w = why.message; whys.set(w, (whys.get(w) ?? 0) + 1); }
    else {
      // A number is left out sooner than anything else, but it's never another one, and it's only gone where its own column, or something about all of them, was hit.
      const truth = second(file, CELL), but = all => all.map(r => r.slice(0, 6)), where = `file ${n}, ${whole ? 'anywhere' : step}`; assert.deepEqual(but(rows), but(truth), where); said.right++;
      const numbers = rows.filter((r, i) => { assert.ok(r[6] === truth[i][6] || (r[6] === '' && (whole || !hit || hit === 'phone')), where); return r[6]; }).length; if (numbers) said.numbers++;
    }
  }
  assert.ok(said.right + said.no >= 3500 && said.right > 500 && said.numbers > 300 && said.no > 1500, JSON.stringify(said)); t.diagnostic(`${said.no} refused for ${whys.size} reasons, ${said.right} read right, at most ${longest.toFixed(0)} ms for one`);
});
