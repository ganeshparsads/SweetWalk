// What the map has to get right (server/map.mjs), wherever it's asked from: the same cases on this computer and in Cloudflare's own runtime (map.test.mjs, workerd.test.mjs). Nobody asks the real host. layercake.mjs stands in for it, with a file that's written like the real one.
import assert from 'node:assert/strict';
import { MAP, MOST, NOTHING, boxOf, createMap, regionOf } from '../server/map.mjs';
import { MAPS, fileOf, layercake } from './layercake.mjs';

export const CELL = '45.50,-122.70', DAY = '2026-12-27', R = 'Mo-Su 11:00-21:00';
/** So many kilometers north and east of the middle of everything here. */
export const spot = (north, east) => [45.52 + north / 111.2, -122.68 + east / 77.9];
/** Four blocks: two with places in the same region, one that only reaches into it, and one on the other side of the world. */
export const TOWN = [
  [{ name: 'The Lucky Fold', at: spot(0, 0), rule: 'Tu-Su 11:00-21:00', site: 'www.luckyfold.example', phone: '+1 503-555-0142' }, { name: ['Crumb & Sons', 'The Old Crumb'], at: spot(2.4, .8), rule: 'Mo-Su 07:00-15:00', brand: 'Crumb', phone: '+1 503-555-0143;+1 503-555-0144' }, { name: 'Kite Hill', at: spot(.2, .1), site: 'https://kitehill.example/' }, { at: spot(.3, .1), rule: R }, { name: 'Slow Pour', at: spot(-.5, -.5), rule: R, sign: 'Q42', site: 'https://slowpour.example/shops/9', phone: '(503) 555-0145' }],
  [{ name: 'Two Scoops', at: spot(4, 0), rule: R }, { name: 'Corner Market', at: spot(6, 0), rule: R }, { name: 'Heron Park', at: spot(30, 9), rule: 'sunrise-sunset' }, { name: 'The Cellar', at: spot(0, .2), rule: 'Fr,Sa 20:00-26:00', site: 'https://www.yelp.com/biz/the-cellar' }],
  [{ name: 'The Kettle', at: spot(80, 0), rule: R }, { name: 'Second Chapter', at: spot(-80, 0), rule: R }, { name: 'Kite Hill', at: spot(1, 1) }],
  [{ name: 'Far away', at: [-33.87, 151.21], rule: R }],
];
const HERE = [['lucky fold', 45.52, -122.68, 'Tu-Su 11:00-21:00', 'https://www.luckyfold.example/', 0, '5035550142'], ['crumb sons', 45.5416, -122.6697, 'Mo-Su 07:00-15:00', '', 1, ''], ['slow pour', 45.5155, -122.6864, R, 'https://slowpour.example/shops/9', 1, '5035550145'], ['two scoops', 45.556, -122.68, R, '', 0, ''], ['cellar', 45.52, -122.6774, 'Fr,Sa 20:00-26:00', '', 0, '']];
/** A map with everything around it. `it` is whoever has the file, and `book` where the table of contents stays, as the shelf keeps it. */
export const asked = (it, options) => { const book = { card: null, puts: 0, get() { return this.card && JSON.parse(this.card); }, put(card) { this.puts++; this.card = card && JSON.stringify(card); } }, map = createMap({ send: it.send, ...options }); return { book, ask: (cell = CELL, day = DAY) => map(cell, day, book) }; };
const ranges = it => it.seen.map(s => s.headers.range), isBook = s => s.headers.range === 'bytes=-8', none = { message: 'The map has no answer' }, broken = { message: /^Nobody can read that: / };

export const CASES = {
  'map: a square has every place with a name and hours, and nothing about it but what tells it from the others': async () => {
    const it = layercake(fileOf(TOWN)), { ask } = asked(it); assert.deepEqual(await ask(), HERE); assert.deepEqual((await ask('45.55,-122.70')).map(r => r[0]), ['crumb sons', 'two scoops', 'corner market'], 'with as much around it as twins are looked for');
    assert.deepEqual((await ask('45.75,-122.60')).map(r => r[0]), ['heron park']); assert.deepEqual(await ask('45.95,-122.95'), []); assert.deepEqual((await ask('-33.90,151.20')).map(r => r[0]), ['far away']); assert.deepEqual(await ask('0.00,0.00'), [], 'where nothing is, nothing is read');
  },
  'map: a table of contents is read once for each version of the file, whoever asks, and stays small': async () => {
    const it = layercake(fileOf(TOWN)), { ask, book } = asked(it); await ask(); await ask('45.45,-122.70'); await ask('-33.90,151.20'); assert.equal(it.seen.filter(isBook).length, 1); assert.equal(book.puts, 1);
    const again = createMap({ send: it.send }), n = it.seen.length; assert.deepEqual(await again(CELL, DAY, book), HERE, 'also after it started again'); assert.ok(it.seen.slice(n).every(s => !isBook(s) && s.headers['if-match'] === it.tag)); assert.ok(it.seen.slice(1).every(s => s.headers['if-match'] === it.tag), 'and everything after the first question is about that one version');
    // As many blocks as the real file has today, 514, with numbers as long as they are there.
    const [one] = JSON.parse(book.card).blocks.map(([rows, ...columns]) => [122_880, ...columns.map(([, , , ...more]) => [4_123_456_789, 805_438, 122_880, ...more.map(() => -122.6801)])]); assert.ok(514 * JSON.stringify(one).length < 150_000, `${514 * JSON.stringify(one).length} letters`);
  },
  'map: another file in its place is noticed, and nothing of two versions is ever mixed': async () => {
    const moved = TOWN.map(b => b.toReversed().map(p => ({ ...p, rule: p.rule && 'Mo-Su 10:00-14:00' }))), now = fileOf(moved), then = ['two scoops', 'cellar'], swap = it => { it.file = now; it.tag = '"a-made-up-tag-2"'; }, all = rows => assert.ok(rows.length === 5 && rows.every(r => r[3] === 'Mo-Su 10:00-14:00') && then.every(n => rows.some(r => r[0] === n)), JSON.stringify(rows));
    // It can happen before any of the questions there are.
    const plain = layercake(fileOf(TOWN)); await asked(plain).ask(); for (let at = 1; at <= plain.seen.length; at++) { const it = layercake(fileOf(TOWN), { answer: (_, { n }) => { if (n === at) swap(it); return null; } }), { ask, book } = asked(it); all(await ask()); assert.equal(it.seen.filter(isBook).length, at === 1 ? 1 : 2, 'the table of contents is read once more, from the top'); assert.equal(JSON.parse(book.card).tag, it.tag); }
    // One that hands out the new file without a word about what was asked for.
    const deaf = layercake(fileOf(TOWN), { answer: (one, { n }) => { if (n === 5) swap(deaf); delete one.headers['if-match']; return null; } }); all(await asked(deaf).ask()); const early = layercake(fileOf(TOWN)), kept = asked(early); await kept.ask(); swap(early); all(await kept.ask(CELL, '2026-12-28'));
    // And one that puts another one there every time is left alone.
    let n = 0; const restless = layercake(fileOf(TOWN), { answer: () => { restless.tag = `"a-made-up-tag-${n++}"`; return null; } }); await assert.rejects(asked(restless).ask(), /another one/); assert.equal(restless.seen.filter(isBook).length, 2);
  },
  'map: without a tag that says which version it is, nobody goes by it': async () => {
    for (const tag of ['', 'W/"a-made-up-tag-1"', 'a-made-up-tag-1', `"${'x'.repeat(200)}"`]) { const it = layercake(fileOf(TOWN), { tag }); await assert.rejects(asked(it).ask(), none, tag); assert.equal(it.seen.length, 1); }
    const it = layercake(fileOf(TOWN), { answer: (_, { n }) => { if (n === 4) it.tag = ''; return null; } }); await assert.rejects(asked(it).ask(), none, 'or when it stops saying so');
  },
  'map: whoever has the file learns which region somebody asked about, and nothing smaller': async () => {
    const file = fileOf(TOWN), of = async cell => { const it = layercake(file); await asked(it).ask(cell); return it.seen; }, first = await of(CELL); assert.ok(first.length > 6);
    for (const { url, method, headers, body, redirect } of first) { assert.deepEqual([url, method, body, redirect], [MAP, 'GET', undefined, 'manual']); assert.deepEqual(Object.keys(headers).filter(h => h !== 'if-match'), ['accept-encoding', 'range', 'user-agent']); assert.deepEqual([headers['accept-encoding'], headers['user-agent']], ['identity', 'detour-map-check']); assert.match(headers.range, /^bytes=(-8|\d+-\d+)$/); }
    // Every one of the hundred squares of half a degree asks for the same bytes, wherever its places are, and even when there are none.
    for (let i = 0; i < 100; i += 7) { const cell = [45.5 + Math.floor(i / 10) * .05, -123 + i % 10 * .05].map(n => n.toFixed(2)).join(); assert.deepEqual((await of(cell)).map(s => s.headers.range).sort(), first.map(s => s.headers.range).sort(), cell); }
    assert.notDeepEqual((await of('45.45,-122.70')).map(s => s.headers.range).sort(), first.map(s => s.headers.range).sort()); const [s, w, n, e] = regionOf(CELL).map(Number); assert.ok((n - s) * 111 > 50 && (e - w) * 77 > 35);
    for (const [lat, lon] of [[45.5, -123], [45.95, -122.55], [45.5, -122.55], [-34, 151], [-33.55, 151.45], [0, 0], [-.05, -.05], [64.1, -21.95]]) { const cell = [lat, lon].map(n => n.toFixed(2)).join(), a = boxOf(cell).map(Number), b = regionOf(cell).map(Number); assert.ok(b[0] <= a[0] && b[1] <= a[1] && b[2] >= a[2] && b[3] >= a[3], `everything a square looks at is in its region: ${cell}`); }
  },
  'map: the next square of a region costs nothing that day': async () => {
    const it = layercake(fileOf(TOWN)), { ask } = asked(it), [a, b] = await Promise.all([ask(), ask('45.55,-122.70')]), n = it.seen.length; assert.equal(a.length, 5); assert.equal(b.length, 3); assert.equal(new Set(ranges(it)).size, n, 'two at once are one, too'); await ask('45.75,-122.60'); assert.equal(it.seen.length, n); await ask(CELL, '2026-12-28'); assert.ok(it.seen.length > n, 'and the day after somebody looks again');
    const down = layercake(fileOf(TOWN), { answer: (_, { n }) => n < 3 ? new Response('busy', { status: 503 }) : null }), bad = asked(down); await assert.rejects(bad.ask()); await assert.rejects(bad.ask('45.55,-122.70')); assert.equal((await bad.ask()).length, 5, 'what went wrong is not remembered');
  },
  'map: names are only read where something with hours is, and what lies side by side comes in one piece': async () => {
    const it = layercake(fileOf(TOWN)); await asked(it).ask(); assert.equal(it.seen.length, 2 + 3 * 2 + 2 * 2, 'three blocks could be in the region and two are, and the numbers lie beside the websites'); assert.ok(!ranges(it).some((r, i) => ranges(it).indexOf(r) !== i)); const all = it.seen.slice(2).map(s => s.headers.range.match(/\d+/g).map(Number)).sort((a, b) => a[0] - b[0]); assert.ok(all.every(([from], i) => !i || all[i - 1][1] < from), 'and no byte twice');
  },
  'map: what is not the part that was asked for is not read, and half an answer is none': async () => {
    const file = fileOf(TOWN), good = layercake(file); await asked(good).ask(); const steps = good.seen.length, tag = good.tag; let given = 0, stopped = 0; const endless = () => new Response(new ReadableStream({ pull(c) { given++; c.enqueue(new Uint8Array(65_536)); }, cancel() { stopped++; } }, { highWaterMark: 0 }), { status: 200, headers: { etag: tag } });
    const BAD = {
      'all of it': endless, 'no': () => new Response('no', { status: 403 }), 'too many': () => new Response('busy', { status: 429 }), 'broken': () => new Response('oh', { status: 500 }), 'somewhere else': () => new Response(null, { status: 302, headers: { location: 'https://evil.example/pois.parquet' } }), 'gone': async () => { throw new TypeError('fetch failed'); }, 'nothing': r => new Response(null, r), 'half of it': (r, b) => new Response(b.subarray(0, b.length >> 1), r), 'a byte more': (r, b) => new Response(Buffer.concat([b, b.subarray(0, 1)]), r),
      'no word about which part': ({ status, headers: { etag } }, b) => new Response(b, { status, headers: { etag } }), 'another part': (r, b, [from, to, size]) => new Response(b, { ...r, headers: { ...r.headers, 'content-range': `bytes ${from - 1}-${to - 1}/${size}` } }), 'the same part of a longer file': (r, b, [from, to, size]) => new Response(b, { ...r, headers: { ...r.headers, 'content-range': `bytes ${from}-${to}/${size + 1}` } }), 'a part of another file': (r, b, [from, to, size]) => new Response(b, { ...r, headers: { ...r.headers, 'content-range': `bytes ${from - 1}-${to}/${size}` } }), 'nobody knows how long': (r, b, [from, to]) => new Response(b, { ...r, headers: { ...r.headers, 'content-range': `bytes ${from}-${to}/*` } }),
      'breaks off': (r, b) => new Response(new ReadableStream({ start(c) { c.enqueue(new Uint8Array(b.subarray(0, 2))); c.error(new Error('gone')); } }), r),
    };
    for (const [why, bad] of Object.entries(BAD)) for (let at = 1; at <= steps; at++) {
      const it = layercake(file, { answer: (one, { n }) => { if (n !== at) return null; const [, a, b] = /^bytes=(\d*)-(\d+)$/.exec(one.headers.range), from = a ? Number(a) : file.length - Number(b), to = a ? Number(b) : file.length - 1; return bad({ status: 206, headers: { etag: tag, 'content-range': `bytes ${from}-${to}/${file.length}` } }, file.subarray(from, to + 1), [from, to, file.length]); } });
      await assert.rejects(asked(it).ask(), ['gone', 'breaks off'].includes(why) ? { message: /^(?:fetch failed|gone)$/ } : none, `${why}, question ${at}`);
    }
    assert.ok(given <= steps * 2, `${given} pieces of a file nobody wanted`); assert.equal(stopped, steps);
  },
  'map: nobody waits for one that is slow, or for one that stops in the middle, and what is on its way is called back': async () => {
    const file = fileOf(TOWN), called = [], never = signal => new Promise((_, no) => signal.addEventListener('abort', () => { called.push(1); no(signal.reason); })), good = layercake(file); await asked(good).ask();
    for (let at = 1; at <= good.seen.length; at += 3) for (const slow of [signal => never(signal), signal => new Response(new ReadableStream({ async pull(c) { c.enqueue(new Uint8Array(1)); await never(signal).catch(e => c.error(e)); } }), { status: 206, headers: { etag: good.tag, 'content-range': 'bytes 1-2/3' } })]) {
      const it = layercake(file, { answer: (_, { n, signal }) => n === at ? slow(signal) : null }), from = Date.now(); await assert.rejects(asked(it, { patience: 60 }).ask()); assert.ok(Date.now() - from < 2000);
    }
    // One no is enough. The others that were on their way are called back, and nobody asks for the rest.
    called.length = 0; const it = layercake(fileOf(Array.from({ length: 12 }, () => TOWN[0])), { answer: (_, { n, signal }) => n < 3 ? null : n === 5 ? new Response('no', { status: 503 }) : never(signal) }); await assert.rejects(asked(it).ask(), none); assert.ok(called.length > 2); assert.ok(it.seen.length <= 2 + 8, `${it.seen.length} questions`);
  },
  'map: a region takes 8 MB at the most, and one that would take more has nothing, for everybody in it': async () => {
    // What's behind a packed page is nobody's business, so the file can be made as long as we like.
    const fat = (many, bytes, column = 'opening_hours') => fileOf(Array.from({ length: many }, () => TOWN[0]), { change: (step, what, where) => step === 'packed' && where.column === column && where.kind === 'data' ? Buffer.concat([what, Buffer.alloc(bytes)]) : what }), take = async file => { const it = layercake(file), { ask, book } = asked(it, { patience: 60_000 }), rows = await ask(); return { it, rows, book, read: it.seen.slice(2).reduce((n, s) => n + s.bytes, 0) }; };
    const most = await take(fat(4, 1_990_000)); assert.equal(most.rows.length, 4 * 3); assert.ok(most.read > 7_900_000 && most.read <= MOST.read, `${most.read} bytes`); assert.equal(MOST.read, 8_000_000);
    const more = await take(fat(5, 1_700_000)); assert.equal(more.rows, NOTHING, 'and whoever asked can tell it from a square with nothing in it'); assert.equal(more.read, 0, "it's known before anything is read"); const names = await take(fat(5, 1_700_000, 'name.list.element')); assert.deepEqual(names.rows, []); assert.ok(names.read < 10_000, 'and before any name is');
    const crowd = await take(fileOf(Array.from({ length: MOST.blocks + 1 }, () => TOWN[0]))); assert.deepEqual([crowd.rows, crowd.read], [[], 0], 'nor can it be in any number of blocks');
  },
  'map: no more than a few parts are on their way at a time, and a table of contents that is too long is not read': async () => {
    let now = 0, most = 0; const it = layercake(fileOf(Array.from({ length: 12 }, () => TOWN[0]))), { ask } = asked({ send: async (...a) => { most = Math.max(most, ++now); await new Promise(ok => setTimeout(ok, 2)); try { return await it.send(...a); } finally { now--; } } }); assert.equal((await ask()).length, 12 * 3); assert.ok(most <= 12 && most > 3, `${most} at once`);
    const end = Buffer.from('....PAR1'); end.writeUInt32LE(MOST.book + 1); const long = layercake(fileOf(TOWN), { answer: () => new Response(end, { status: 206, headers: { etag: '"x"', 'content-range': 'bytes 4000000000-4000000007/4000000008' } }) }); await assert.rejects(asked(long).ask(), /isn't the map we know/); assert.equal(long.seen.length, 1); assert.equal(MOST.book, 8_000_000);
    for (const [file, why] of [[Buffer.from('PAR1\0\0\0\0PAR1'), /isn't the map/], [Buffer.from('\xff\0\0\0PAR1', 'latin1'), /isn't the map/], [Buffer.concat([fileOf(TOWN).subarray(0, -4), Buffer.from('PAR2')]), /isn't the map/]]) await assert.rejects(asked(layercake(file)).ask(), why);
  },
  'map: a region or a square with more places than anybody can keep has nothing, and that is no reason to leave the map alone': async () => {
    const crowd = (n, site, far = 1) => asked(layercake(fileOf([Array.from({ length: n }, (_, i) => ({ name: `Shop ${i % 50}`, at: spot(i % 40 / 10 * far, i % 37 / 10), rule: R, site }))]))), long = 'https://slowpour.example/'.padEnd(290, 'x'); assert.equal((await crowd(15_000).ask()).length, 15_000);
    const some = await crowd(2000, long).ask(), most = Math.floor(MOST.square / (JSON.stringify(some).length / 2000)) - 20, full = await crowd(most, long).ask(); assert.equal(full.length, most); assert.ok(JSON.stringify(full).length > MOST.square * .98); const over = crowd(most + 200, long); assert.deepEqual(await over.ask(), []); assert.ok((await over.ask('45.50,-122.65')).length > 1000, 'the next square has its own');
    // A place takes 400 bytes and two for every letter it has, and the last one that fits is the last one there may be.
    const takes = i => 400 + 2 * `${R}Shop ${i % 50}`.length; let fits = 0; for (let room = MOST.region - takes(0); room >= 0; room -= takes(fits)) fits++; assert.ok(fits > 40_000); assert.ok((await crowd(fits, undefined, 9).ask()).length > 5000); assert.deepEqual(await crowd(fits + 1, undefined, 9).ask(), []);
    // And then nobody goes on asking.
    const greedy = layercake(fileOf(Array(16).fill(Array.from({ length: 2200 }, (_, i) => ({ name: 'Slow Pour', at: spot(1, i % 30 / 10), rule: `${i} `.padEnd(1020, 'x') }))))); assert.deepEqual(await asked(greedy).ask(), []); assert.ok(greedy.seen.length < 2 + 2 * 10, `${greedy.seen.length} questions`);
  },
  'map: a text that is longer than any on OpenStreetMap can be is as good as none, and nobody else is any the worse for it': async () => {
    // 255 letters of four bytes are the most there can be. These have three bytes each, so all of them are few enough letters to count.
    const say = n => '\u5b57'.repeat(n), town = [{ name: 'The Kettle', at: spot(1, 1), rule: say(340) }, { name: 'Slow Pour', at: spot(1, 2), rule: say(341) }, { name: 'Two Scoops', at: spot(1, 3), rule: R, brand: say(341) }, { name: say(341), at: spot(1, 4), rule: R }, { name: 'Kite Hill', at: spot(2, 1), rule: R }];
    assert.deepEqual((await asked(layercake(fileOf([town]))).ask()).map(r => [r[0], r[3].length, r[5]]), [['kettle', 340, 0], ['two scoops', R.length, 0], ['kite hill', R.length, 0]]);
  },
  'map: without the phone numbers, or with some that nobody can read, everything else is there all the same': async () => {
    const bare = HERE.map(r => [...r.slice(0, 6), '']), is = async (file, why) => { const it = layercake(file), { ask, book } = asked(it); assert.deepEqual(await ask(), bare, why); await ask(CELL, '2026-12-28'); assert.equal(it.seen.filter(isBook).length, 1, `${why}: and its table of contents stays`); assert.equal(book.puts, 1); };
    const gone = { ...MAPS, columns: MAPS.columns.filter(([name]) => name !== 'phone'), schema: MAPS.schema.filter(one => one[4]?.[1] !== 'phone').map((one, i) => i ? one : { ...one, 5: [one[5][0], one[5][1] - 1] }) };
    await is(fileOf(TOWN, { table: gone }), 'none any more'); const only = (step, do_) => ({ change: (at, what, where) => at === step && where.column === 'phone' ? do_(what) : what });
    await is(fileOf(TOWN, only('chunk', c => ({ ...c, 1: [5, 1] }))), 'of another kind'); await is(fileOf(TOWN, only('packed', b => Buffer.concat([b.subarray(0, -1), Buffer.from([7])]))), 'nobody can unpack them'); await is(fileOf(TOWN, only('packed', b => Buffer.concat([b, Buffer.alloc(3_990_000)]))), 'there are too many of them');
  },
  'map: a table of contents that led to something nobody can read is let go of, and one that is for something else is not used': async () => {
    const it = layercake(fileOf(TOWN)), { ask, book } = asked(it); await ask(); const good = book.card, spoil = change => { const b = JSON.parse(good); change(b); book.card = JSON.stringify(b); }; spoil(b => { b.blocks[0][3][2]++; }); await assert.rejects(ask(CELL, '2026-12-28'), broken); assert.equal(book.card, null); assert.deepEqual(await ask(CELL, '2026-12-28'), HERE); assert.equal(book.card, good);
    spoil(b => { [b.kinds[4].name, b.kinds[5].name] = [b.kinds[5].name, b.kinds[4].name]; }); const n = it.seen.length; assert.deepEqual(await ask(CELL, '2026-12-29'), HERE, 'an older one had the columns in another order'); assert.ok(it.seen.slice(n).some(isBook));
    it.answer = () => new Response('busy', { status: 503 }); await assert.rejects(ask(CELL, '2026-12-30'), none); assert.equal(book.card, good, 'and a host that is down says nothing against it');
  },
};
