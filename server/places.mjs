// `npm run places` writes overture.json: where in the newest open list of places each piece of the United States is (overture.mjs). There's a new list every month, and Overture Maps Foundation only keeps the last two, so this has to run about once a month. test/overture.test.mjs says when it's time.
// It reads the tables of contents of the 16 files, about 50 MB, and nothing of the 13 GB of places.
import { COLUMNS, PLACES, folderOf, rowOf } from './overture.mjs';
import { Unreadable, contentsOf } from './parquet.mjs';
import { asking, each } from './ranges.mjs';

const BOOK = 8_000_000, FILES = 64, AGENT = 'places-check', no = why => { throw new Unreadable(why); };
/** The United States as a few boxes, south, west, north and east: the 48 states, Alaska, Hawaii and Puerto Rico. A piece that touches one of them is in, so a strip of the neighbors is, too. */
const US = [[24.3, -125.1, 49.5, -66.8], [51, -180, 71.6, -129.9], [18.8, -160.6, 22.4, -154.6], [17.6, -67.4, 18.6, -64.5]];

/** What a folder there has in it, as whoever keeps it says so. */
async function listOf(send, folder, tag) {
  const r = await send(`${PLACES}?list-type=2&prefix=${encodeURIComponent(folder)}&delimiter=%2F`, { headers: { 'user-agent': AGENT }, redirect: 'manual' }), said = r.status === 200 ? await r.text() : no(`the list of files answers ${r.status}`);
  if (/<IsTruncated>true/.test(said)) no('there are more files than anybody can list at once'); return [...said.matchAll(new RegExp(`<${tag}>(.*?)</${tag}>`, 'gs'))].map(m => Object.fromEntries([...m[1].matchAll(/<(\w+)>([^<]*)<\/\1>/g)].map(([, k, v]) => [k, v.replaceAll('&quot;', '"')])));
}
/** All of overture.json, for the newest list there is. */
export async function indexOf({ send = fetch, tell = () => {} } = {}) {
  const release = (await listOf(send, 'release/', 'CommonPrefixes')).map(f => /^release\/(\d{4}-\d\d-\d\d\.\d+)\/$/.exec(f.Prefix)?.[1]).filter(Boolean).sort().at(-1) ?? no("there's no list of places");
  const folder = folderOf(release), files = (await listOf(send, folder, 'Contents')).filter(f => f.Key.endsWith('.parquet')).map(f => [f.Key.slice(folder.length), Number(f.Size), f.ETag]); if (!files.length || files.length > FILES || files.some(([name, size, tag]) => !/^[\w.-]+$/.test(name) || !(size > 0) || !/^"[^"]{1,100}"$/.test(tag))) no("its files aren't what they were");
  let kinds; const blocks = (await each(files.keys().toArray(), async k => {
    const [name, size, tag] = files[k], ask = asking(`${PLACES}${folder}${name}`, { send, agent: AGENT }), file = { size, tag }, { bytes: end } = await ask(`${size - 8}-${size - 1}`, 8, file), long = end.readUInt32LE(0), at = size - 8 - long;
    if (end.toString('latin1', 4) !== 'PAR1' || !long || long > BOOK || at < 4) no("its files aren't what they were"); const book = contentsOf((await ask(`${at}-${at + long - 1}`, long, file)).bytes, COLUMNS, at);
    kinds ??= book.kinds; if (JSON.stringify(book.kinds) !== JSON.stringify(kinds)) no("its files don't have the same columns"); tell(name, long);
    return book.blocks.map(b => rowOf(k, b)).filter(([, , w, e, s, n]) => US.some(([a, b, c, d]) => s <= c * 1e4 && n >= a * 1e4 && w <= d * 1e4 && e >= b * 1e4));
  })).flat();
  return { about: 'Where in the open list of places each piece of the United States is. `npm run places` writes this, and nobody else (places.mjs).', release, kinds, files, blocks };
}
/** How old the list is that this server reads. A new one comes out every month and only the last two stay up, so after 45 days it's time. */
export function aged({ release }, now = Date.now()) {
  const day = release.slice(0, 10), old = Math.floor((now - Date.parse(day)) / 864e5), is = `The list of closed places is from ${day}`;
  return old <= 45 ? `${is}.` : `${is}, ${old} days ago. There's a new one every month, and the old ones are taken away. Run \`npm run places\`, commit server/overture.json, and put the server up again.`;
}
/** One line for each piece, so that it's clear what a new list changes. */
export const written = ({ blocks, ...rest }) => `${JSON.stringify(rest, null, 1).slice(0, -2)},\n "blocks": [\n${blocks.map(b => JSON.stringify(b)).join(',\n')}\n]}\n`;

if (process.argv?.[1]?.endsWith('server/places.mjs')) {
  let read = 0; const list = await indexOf({ tell: (name, long) => { read += long; console.log(`${name.slice(0, 10)}  ${(long / 1e6).toFixed(1)} MB`); } }), text = written(list);
  (await import('node:fs')).writeFileSync(new URL('overture.json', import.meta.url), text); console.log(`\nThe list of ${list.release.slice(0, 10)}: ${list.blocks.length} pieces in ${list.files.length} files, ${(text.length / 1e3).toFixed(0)} kB in server/overture.json, for ${(read / 1e6).toFixed(0)} MB read. Now run \`node --test test/overture.test.mjs\`.`);
}
