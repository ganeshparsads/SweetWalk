// Reads parts of a long file that somebody else publishes, and never the whole of it. Which parts are needed is up to whoever asks (map.mjs, overture.mjs), and what's in them is parquet.mjs's business.
import { upTo } from '../edge/worker.mjs';
import { columnOf } from './parquet.mjs';

/** So many questions are on their way at once. */
const FEW = 4;
/** Somebody has put another file there since its table of contents was read. */
export class Replaced extends Error {}
/** A place on the map takes more than anybody should read or hold for it. */
export class TooMuch extends Error {}

/** The same for each of them, a few at a time. When it goes wrong with one, nobody begins with the next. */
export async function each(all, work) {
  const out = []; let next = 0; const go = async () => { while (next < all.length) { const i = next++; try { out[i] = await work(all[i]); } catch (e) { next = all.length; throw e; } } };
  await Promise.all(Array.from({ length: FEW }, go)); return out;
}
/** So many bytes of a file, and of no other version of it than `book` is about. Whatever else comes back isn't read. `agent` is what we're called there. */
export const asking = (url, { send, signal, agent }) => async (range, long, book) => {
  const r = await send(url, { headers: { 'user-agent': agent, 'accept-encoding': 'identity', range: `bytes=${range}`, ...(book && { 'if-match': book.tag }) }, redirect: 'manual', signal }), tag = r.headers.get('etag') ?? '';
  const [, from, to, size] = (/^bytes (\d+)-(\d+)\/(\d+)$/.exec(r.headers.get('content-range') ?? '') ?? []).map(Number), fits = r.status === 206 && /^"[^"]{1,100}"$/.test(tag) && to - from + 1 === long && (book ? tag === book.tag && size === book.size && range === `${from}-${to}` : to === size - 1);
  const all = fits ? await upTo(long, r.body) : void r.body?.cancel().catch(() => {}); if (all?.length === long) return { tag, size, bytes: Buffer.from(all.buffer) };
  throw book && (r.status === 412 || (r.status === 206 && tag && tag !== book.tag)) ? new Replaced('The map is another one now') : Object.assign(new Error('The map has no answer'), { status: r.status });
};
/** Some columns of a block. Those that lie side by side come in one piece, also when there are up to `gap` bytes between them, and each is only unpacked when somebody opens it. */
export async function open(ask, book, [rows, ...columns], some, gap = 0) {
  const pieces = []; for (const k of some.toSorted((a, b) => columns[a][0] - columns[b][0])) { const [at, size] = columns[k], before = pieces.at(-1); if (at - before?.at - before?.long <= gap) before.long = at + size - before.at; else pieces.push({ at, long: size }); }
  await Promise.all(pieces.map(async p => { p.bytes = (await ask(`${p.at}-${p.at + p.long - 1}`, p.long, book)).bytes; }));
  return k => { const [at, size] = columns[k], p = pieces.findLast(p => p.at <= at); return columnOf(p.bytes.subarray(at - p.at, at - p.at + size), book.kinds[k], rows, columns[k]); };
}
