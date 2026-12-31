// The open list of places (server/overture.mjs, server/places.mjs): the cases every runtime has to get right, what can be wrong with one of its files, and the real overture.json, which says where in this month's files everything is.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { around } from '../server/map.mjs';
import { COLUMNS, MOST, createPlaces } from '../server/overture.mjs';
import { Unreadable } from '../server/parquet.mjs';
import { aged, indexOf, written as asText } from '../server/places.mjs';
import { AREA, CASES, RELEASE, TOWN, bucket, listed, written } from './overture.mjs';

for (const [name, work] of Object.entries(CASES)) test(name, work);

const real = JSON.parse(readFileSync(new URL('../server/overture.json', import.meta.url), 'utf8'));
test('places: the file that says where everything is can be read, piece by piece', () => {
  assert.deepEqual(real.kinds.map(k => k.name), Object.keys(COLUMNS)); assert.ok(real.blocks.length && real.files.length); for (const b of real.blocks) assert.ok(b.length === 22 && b.every(Number.isSafeInteger) && b[0] < real.files.length && b[2] <= b[3] && b[4] <= b[5], String(b));
});
// Only the last two lists stay up. With an older one nobody hears any more that a place has closed, so whoever puts the server up is told in time.
test('places: whoever puts the server up is told how old the list is, and when it takes a new one', () => {
  const on = day => aged({ release: '2026-12-16.0' }, Date.parse(day)); assert.equal(on('2027-01-30'), 'The list of closed places is from 2026-12-16.');
  assert.match(on('2027-01-31'), /^The list of closed places is from 2026-12-16, 46 days ago\. .*npm run places/); assert.match(aged(real), /^The list of closed places is from \d{4}-\d\d-\d\d[.,]/);
});
test('places: nowhere in the United States does the first question about a square read more than 6 MB', t => {
  const { squareOf } = createPlaces({ send: () => assert.fail('nobody is asked') }), long = b => b[7] + b[11] + b[14] + b[17] + b[20], reads = ([lat, lon, size]) => { const [s, w, n, e] = around([lat, lon], size / 100, 1).map(n => n * 1e4); return real.blocks.filter(b => b[4] <= n && b[5] >= s && b[2] <= e && b[3] >= w); };
  // Roughly how much each square takes, with a wide edge around it. Then those that could be too much are looked at closely. A piece as large as a state lies where few people live, and is only counted then.
  const all = new Map(), cell = n => Math.floor(n / 500); for (const b of real.blocks) if ((b[3] - b[2]) * (b[5] - b[4]) < 4e7) for (let lat = cell(b[4] - 200); lat <= cell(b[5] + 200); lat++) for (let lon = cell(b[2] - 300); lon <= cell(b[3] + 300); lon++) { const k = `${lat},${lon}`; all.set(k, (all.get(k) ?? 0) + long(b)); }
  const full = [...all].filter(([, n]) => n > 3e6).map(([k]) => k.split(',').map(n => n * 5)), small = new Set(), squares = new Set(); let most = 0;
  for (const [south, west] of full) for (let i = 0; i < 25; i++) { const square = squareOf(`${(south + i % 5) / 100},${(west + Math.floor(i / 5)) / 100}`); if (squares.has(square)) continue; squares.add(square); if (square.endsWith(',2')) small.add(`${south / 100},${west / 100}`); const some = reads(square.split(',').map(Number)), sum = some.reduce((n, b) => n + long(b), 0); most = Math.max(most, sum); assert.ok(sum <= MOST.read && some.length <= MOST.blocks, `${square} takes ${sum} bytes in ${some.length} pieces`); }
  assert.ok(all.size > 40_000 && full.length > 10, `${all.size} ${full.length}`); assert.deepEqual([...small].sort(), ['40.7,-74', '40.75,-74'], 'and only the middle of Manhattan needs smaller ones'); t.diagnostic(`${all.size} squares, ${full.length} looked at closely, at most ${(most / 1e6).toFixed(1)} MB`);
});
test('places: the command takes the newest list there is, and reads its tables of contents and nothing else', async () => {
  const files = TOWN.map(b => written(b)), it = bucket(files), list = await indexOf({ send: it.send }), book = f => f.readUInt32LE(f.length - 8); assert.equal(list.release, RELEASE); assert.deepEqual(list.files.map(f => f[1]), files.map(f => f.length)); assert.equal(it.seen.reduce((n, s) => n + (s.bytes ?? 0), 0), files.reduce((n, f) => n + 8 + book(f), 0)); assert.deepEqual(JSON.parse(asText(list)), list);
  assert.ok(it.seen.every(s => s.headers['user-agent'] === 'places-check')); const abroad = await indexOf({ send: bucket([written([[{ name: 'Far away', at: [-33.87, 151.21] }], ...TOWN[0]])]).send }); assert.equal(abroad.blocks.length, 2, 'what lies in another country is left out');
  for (const send of [async () => new Response('no', { status: 500 }), async () => new Response('<IsTruncated>true</IsTruncated>'), async () => new Response('hello'), bucket(files, { releases: ['latest'] }).send]) await assert.rejects(indexOf({ send }), Unreadable);
});

const DOUBLE = n => { const b = Buffer.alloc(8); b.writeDoubleLE(n); return b; }, X = 'bbox.xmin', at = (now, column, made, kind) => (step, what, where) => step === now && where.column === column && (!kind || where.kind === kind) && !where.block ? made(what, where) : what, end = (id, b) => f => { const all = structuredClone(f); all[12][1][id][1] = b; return all; };
test('parquet: numbers of eight bytes are held against everything that numbers of four are', async () => {
  const WRONG = {
    'half a number': [at('page', X, b => b.subarray(0, -4), 'dictionary'), /numbers don't add up/], 'numbers of four bytes under the name of eight': [at('page', X, b => b.subarray(0, b.length / 2), 'dictionary'), /numbers don't add up/], 'a place outside of where its piece is': [at('chunk', X, end(5, DOUBLE(-122.68))), /where it can't be/], 'a place that is no number': [at('chunk', X, end(5, DOUBLE(NaN))), /how big its numbers are/],
    'an end of four bytes': [at('chunk', X, end(5, DOUBLE(-122).subarray(4))), /how big its numbers are/], 'a place in words': [at('chunk', X, f => { const all = structuredClone(f); all[1][1] = 6; return all; }), /nobody here can read/], 'an index beyond the dictionary': [at('indexes', 'bbox.ymin', (all, { words }) => all.with(0, words)), /means something that isn't there/],
  };
  for (const [why, [change, says]] of Object.entries(WRONG)) await assert.rejects(listed([written([TOWN[0][0]], { change })]).then(({ read, squareOf }) => read(squareOf(AREA))), e => e instanceof Unreadable && says.test(e.message) || assert.fail(`${why}: ${e.stack}`), why);
  const { read, squareOf } = await listed([written([TOWN[0][0]])]); assert.equal((await read(squareOf(AREA))).gone.length, 7);
  // In a small country there can be a whole piece that nobody has said anything about.
  const quiet = await listed([written([TOWN[0][0].map(({ is, site, ...p }) => p)])]); assert.deepEqual(await quiet.read(quiet.squareOf(AREA)), { gone: [], here: '' });
});
