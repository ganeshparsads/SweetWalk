// What the open list of places has to get right (server/overture.mjs), wherever it's asked from: the same cases on this computer and in Cloudflare's own runtime (overture.test.mjs, workerd.test.mjs). Nobody asks the real host. The files are made up, and written the way the real ones are.
import assert from 'node:assert/strict';
import { NOTHING } from '../server/map.mjs';
import { MOST, PLACES, createPlaces, folderOf, stillIn } from '../server/overture.mjs';
import { indexOf } from '../server/places.mjs';
import { box, fileOf, layercake, leaf } from './layercake.mjs';

export const AREA = '45.52,-122.68', RELEASE = '2026-12-16.0', SHUT = 'permanently_closed', AWAY = 'temporarily_closed';
/** So many meters north and east of the middle of everything here. */
export const step = (north, east) => [45.52 + north / 111_200, -122.68 + east / 77_900];
/** How Arrow writes the real files: numbers with eight bytes, always with a dictionary, and those that lead into it under a newer name. Between the columns that count are some that nobody asked for. */
const TEXT = { isText: true }, WIDE = { isWide: true };
export const LIST = {
  by: 'parquet-cpp-arrow version 17.0.0', ways: [0, 8], always: true,
  columns: [
    ['id', p => p.id ?? 'made-up', TEXT], ['confidence', () => .9, WIDE], ['websites.list.element', p => p.site && [p.site].flat(), { isText: true, def: 3, rep: 1 }], ['names.primary', p => p.name, { isText: true, def: 2 }], ['names.rules.list.element.perspectives.countries.list.element', () => null, { isText: true, def: 7, rep: 2 }], ['operating_status', p => p.is, TEXT],
    ['theme', () => 'places', TEXT], ['bbox.xmin', p => p.at[1], { isWide: true, def: 2 }], ['bbox.ymin', p => p.at[0], { isWide: true, def: 2 }],
  ],
  schema: [box('schema', 7, 0), leaf('id', true), leaf('confidence', false, true), box('websites', 1), box('list', 1, 2), leaf('element', true), box('names', 2), leaf('primary', true), box('rules', 1), box('list', 1, 2), box('element', 1), box('perspectives', 1), box('countries', 1), box('list', 1, 2), leaf('element', true), leaf('operating_status', true), leaf('theme', true), box('bbox', 2), leaf('xmin', false, true), leaf('ymin', false, true)],
};
export const written = (blocks, options) => fileOf(blocks, { table: LIST, ...options });

const PAIR = 'https://luckyfold.example/', far = [[{ name: 'Far away', at: [45.9, -122.1], is: 'open' }, { name: 'Farther', at: [46.3, -121.4], is: SHUT }]];
/** Two files. In the first there's a block with most of the town and one that lies somewhere else, and in the second is who comes a second time, because the list isn't sorted by name. */
export const TOWN = [
  [[
    { name: 'The Lucky Fold', at: step(0, 0), is: SHUT, site: PAIR }, { name: 'Slow Pour', at: step(0, 0), is: 'open', site: 'https://slowpour.example/' },
    { name: 'Corner Market', at: step(200, 100), is: SHUT }, { name: 'The Kettle', at: step(-300, 50), is: SHUT }, { name: 'Two Scoops', at: step(-250, -300), is: SHUT }, { name: 'Second Chapter', at: step(100, -200), is: AWAY }, { name: 'Crumb & Sons', at: step(300, 300), is: SHUT, site: 'https://crumbandsons.example/' },
    { name: 'Kite Hill', at: step(50, 50) }, { name: 'The Cellar', at: step(-100, 0), is: SHUT, site: 'https://thecellar.example/' }, { at: step(10, 10), is: SHUT }, { name: 'Heron Park', at: step(-100, -100), is: 'open' },
  ], ...far],
  [[{ name: 'corner market', at: step(260, 130), is: 'open' }, { name: 'Kettle', at: step(-320, 60) }, { name: 'Two Scoops', at: step(300, 200), is: 'open' }, { name: 'The Cellar Wine Bar', at: step(-120, 40), is: 'open' }, { name: 'Side B', at: step(-110, 10), is: 'open', site: 'http://www.thecellar.example/about' }]],
];
/** Whoever keeps the files, with a list of what's there. `seen` is everything that was asked, over all of them. */
export function bucket(files, { releases = ['2026-11-18.0', RELEASE], answer = () => null } = {}) {
  const seen = [], folder = folderOf(releases.at(-1)), all = files.map((file, i) => layercake(file, { url: `${PLACES}${folder}part-${i}.zstd.parquet`, tag: `"made-up-${i}"`, seen, answer: (one, more) => answer(one, { ...more, n: seen.length }) })), xml = inside => new Response(`<?xml version="1.0" encoding="UTF-8"?>\n<ListBucketResult><IsTruncated>false</IsTruncated>${inside}</ListBucketResult>`);
  return { seen, files: all, send: async (url, asked = {}) => {
    const u = new URL(url), one = all.find(f => f.url === u.href); if (one) return one.send(url, asked); seen.push({ url: u.href, headers: asked.headers ?? {} });
    if (u.searchParams.get('prefix') === 'release/') return xml(releases.map(r => `<CommonPrefixes><Prefix>release/${r}/</Prefix></CommonPrefixes>`).join('')); return u.searchParams.get('prefix') === folder ? xml(all.map(f => `<Contents><Key>${f.url.slice(PLACES.length)}</Key><ETag>${f.tag.replaceAll('"', '&quot;')}</ETag><Size>${f.file.length}</Size></Contents>`).join('')) : new Response('', { status: 404 });
  } };
}
/** The list as somebody finds it who has made overture.json from these very files. What's `seen` begins after that. */
export async function listed(files = TOWN.map(b => written(b)), options, more) { const it = bucket(files, options), from = await indexOf({ send: it.send }); it.seen.length = 0; return { it, from, ...createPlaces({ send: it.send, from, ...more }) }; }

const own = { 'The Lucky Fold': PAIR, 'Crumb & Sons': 'https://crumbandsons.example/' }, says = (kept, name, site = own[name], area = AREA) => stillIn(kept, { name, area, site }), spot = (north, east) => step(north, east).map(n => n.toFixed(4)).join();
const none = { message: 'The map has no answer' };
export const CASES = {
  'places: one that has closed for good is found, with the spot it was at': async () => {
    const { read, squareOf } = await listed(), kept = await read(squareOf(AREA)); assert.deepEqual(says(kept, 'The Lucky Fold'), { is: 'gone', at: [spot(0, 0)] }); assert.deepEqual(says(kept, 'Lucky Fold'), { is: 'gone', at: [spot(0, 0)] }, 'however somebody writes it'); assert.deepEqual(says(kept, 'LUCKY FOLD', undefined), { is: 'gone', at: [spot(0, 0)] }, 'and without a website');
    assert.deepEqual(says(kept, 'Lucky Fold Dumplings', PAIR), { is: 'gone', at: [spot(0, 0)] }, 'or with the same website and nearly the same name'); assert.deepEqual(says(kept, 'Second Chapter'), { is: 'away', at: [spot(100, -200)] }, 'one that has only closed for now is another matter');
  },
  'places: nobody is taken for a closed one who only is where it was, has its name nearby, or another website': async () => {
    const { read, squareOf } = await listed(), kept = await read(squareOf(AREA)), there = { is: 'there' };
    assert.deepEqual(says(kept, 'Slow Pour', 'https://slowpour.example/'), there, 'who has moved in where the other one was'); assert.deepEqual(says(kept, 'Corner Market'), there, 'who is in the list a second time, and open'); assert.equal(says(kept, 'The Kettle'), null, 'or a second time, and nobody says anything about it');
    assert.equal(says(kept, 'The Lucky Fold', 'https://luckyfold-uptown.example/'), null, 'who has another website'); assert.equal(says(kept, 'Lucky Fold Dumplings', undefined), null, 'who only has nearly the same name'); assert.equal(says(kept, 'The Cellar', 'https://thecellar.example/'), null, 'who goes on under a longer name, or whose website somebody next door has');
    assert.equal(says(kept, 'The Lucky Fold', PAIR, '45.54,-122.68'), null, 'who is somewhere else in town'); assert.equal(says(kept, 'Kite Hill'), null, 'and who is in the list, and nothing more'); assert.equal(says(kept, 'Nobody We Know'), null);
    // It moved half a kilometer. Which of the two is meant only the phone knows, so it hears where the closed one was, and nothing about the new one.
    assert.deepEqual(says(kept, 'Two Scoops'), { is: 'gone', at: [spot(-250, -300)] });
  },
  'places: what is kept says who has closed, and nobody can read out of it who has not': async () => {
    const { read, squareOf } = await listed(), kept = await read(squareOf(AREA)); assert.deepEqual(kept.gone.map(r => r[0]).sort(), ['crumb sons', 'lucky fold', 'second chapter', 'two scoops']); assert.ok(Buffer.from(kept.here, 'base64').length <= 4 * 5 * 4); assert.deepEqual(Object.keys(kept), ['gone', 'here']); assert.ok(!/slow|pour|heron/i.test(JSON.stringify(kept)));
    assert.deepEqual(says(kept, 'Heron Park'), { is: 'there' }); for (const lost of [{}, NOTHING, { gone: [], here: '' }]) assert.equal(stillIn(lost, { name: 'Heron Park', area: AREA }), null);
  },
  'places: whoever has the files learns which square somebody asked about, and nothing smaller': async () => {
    const { it, read, squareOf } = await listed(); assert.equal(squareOf(AREA), '45.50,-122.70,5'); for (const a of ['45.50,-122.70', '45.54,-122.66', '45.52,-122.7']) assert.equal(squareOf(a), '45.50,-122.70,5', a); assert.equal(squareOf('45.55,-122.68'), '45.55,-122.70,5'); assert.equal(squareOf('99,0'), null); assert.equal(squareOf('somewhere'), null);
    await read(squareOf(AREA)); assert.ok(it.seen.length); for (const { url, method, headers, body, redirect } of it.seen) { assert.ok(it.files.some(f => f.url === url), url); assert.deepEqual([method, body, redirect], ['GET', undefined, 'manual']); assert.deepEqual(Object.keys(headers).sort(), ['accept-encoding', 'if-match', 'range', 'user-agent']); assert.equal(headers['user-agent'], 'places-check'); }
  },
  'places: only what is needed is read, once each, and nothing of a piece that lies somewhere else': async () => {
    const { it, read, squareOf, from } = await listed(); await read(squareOf(AREA)); const ours = it.seen.map(s => `${s.url} ${s.headers.range}`); assert.equal(new Set(ours).size, ours.length); assert.equal(from.blocks.length, 3); assert.ok(it.seen.length <= 2 * 4, `${it.seen.length} questions about two pieces`); const size = it.files.reduce((n, f) => n + f.file.length, 0); assert.ok(it.seen.reduce((n, s) => n + s.bytes, 0) < size / 2);
    const n = it.seen.length; assert.deepEqual(await read(squareOf('-33.87,151.21')), { gone: [], here: '' }); assert.deepEqual(await read(squareOf('46.10,-121.80')), { gone: [], here: '' }, 'where a piece could have something, and has nothing'); assert.ok(it.seen.slice(n).every(s => s.url.endsWith('part-0.zstd.parquet')), 'and in another country nobody is asked');
  },
  'places: a square takes 6 MB at the most, one with too much in it gets smaller, and one that still has too much has nothing': async () => {
    // What's behind a packed page is nobody's business, so a file can be made as long as we like.
    const fat = (bytes, blocks) => written(blocks, { change: (now, what, where) => now === 'packed' && where.column === 'names.primary' && where.kind === 'data' ? Buffer.concat([what, Buffer.alloc(bytes)]) : what }), row = (lat, lon, more) => ({ name: 'Slow Pour', at: [lat, lon], is: 'open', ...more }), total = it => it.seen.reduce((n, s) => n + (s.bytes ?? 0), 0);
    const spread = await listed([fat(2_500_000, [[row(45.512, -122.69)], [row(45.514, -122.688)], [row(45.547, -122.652)]])]); assert.equal(MOST.read, 6_000_000); assert.equal(spread.squareOf('45.51,-122.69'), '45.50,-122.70,2'); assert.equal(spread.squareOf('45.54,-122.66'), '45.54,-122.66,2'); assert.equal(spread.squareOf('45.60,-122.70'), '45.60,-122.70,5');
    assert.ok((await spread.read('45.50,-122.70,2')).here); assert.ok(total(spread.it) > 5_000_000 && total(spread.it) <= MOST.read, `${total(spread.it)} bytes`);
    const packed = await listed([fat(2_500_000, [[row(45.512, -122.69)], [row(45.514, -122.688)], [row(45.513, -122.689)]])]); assert.equal(await packed.read(packed.squareOf('45.51,-122.69')), NOTHING); assert.ok(total(packed.it) < 10_000, "it's known before the long columns are read");
    const many = await listed([written(Array.from({ length: MOST.blocks + 1 }, () => [row(45.512, -122.69)]))]); assert.equal(await many.read(many.squareOf('45.51,-122.69')), NOTHING); assert.equal(many.it.seen.length, 0, 'nor can it be in any number of pieces');
  },
  'places: half an answer is none, and another file in its place is noticed': async () => {
    const no = { 'nobody may': [() => new Response('no', { status: 403 }), none], 'it is gone': [() => new Response('gone', { status: 404 }), none], 'somewhere else': [() => new Response(null, { status: 302, headers: { location: 'https://evil.example/' } }), none], 'another one': [() => new Response(null, { status: 412 }), /isn't the one that overture.json is about/], 'nobody there': [() => { throw new Error('nobody there'); }, /^Error: nobody there/] };
    for (const [what, [said, why]] of Object.entries(no)) for (const at of [1, 2, 3, 4]) { let isReady = false; const { it, read, squareOf } = await listed(undefined, { answer: (_, { n }) => isReady && n === at ? said() : null }); isReady = true; await assert.rejects(read(squareOf(AREA)), why, `${what}, question ${at} of ${it.seen.length}`); }
    const { it, read, squareOf } = await listed(); it.files[0].tag = '"another"'; await assert.rejects(read(squareOf(AREA)), /isn't the one/); const wrong = await listed(); wrong.from.blocks[0][1]++; await assert.rejects(createPlaces({ send: wrong.it.send, from: wrong.from }).read('45.50,-122.70,5'), /Nobody can read that/);
  },
  'places: nobody waits for one that is slow, and what is on its way is called back': async () => {
    let called = 0, slow = false; const never = signal => new Promise((_, no) => signal.addEventListener('abort', () => { called++; no(signal.reason); })), { read, squareOf } = await listed(undefined, { answer: (_, { signal }) => slow ? never(signal) : null }, { patience: 60 }); slow = true;
    const from = Date.now(); await assert.rejects(read(squareOf(AREA))); assert.ok(Date.now() - from < 2000); assert.ok(called > 1);
  },
};
