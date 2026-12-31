// The files that the page at the address itself shows: the trailer, its still, and a few screens of the app. And the pictures that other places show with a link to one of our pages (share.mjs). They're put beside the Worker when it's deployed (open.mjs), and it's told which are there, how long each is, and a print of what's in it.
// Nobody gets at them but through here, so an address that isn't one of them stays as empty as any other.
import { FILM, SCREENS, STILL } from './front.mjs';
import { CARDS } from './share.mjs';

export const FILES = [FILM, STILL, ...SCREENS, ...CARDS];
const KINDS = { jpg: 'image/jpeg', mp4: 'video/mp4', png: 'image/png' };
/** The names of those that are there. Without the place they're in, none is. */
export const there = ({ FILES: place, SHOWN }) => new Set(place ? FILES.filter(name => Object.hasOwn(SHOWN ?? {}, name)) : []);
/** Where the picture for a link is, if it's there. Whoever shows links keeps a picture for weeks under its address, so a new one gets another address. */
export const cards = env => name => there(env).has(name) ? `/${name}?v=${env.SHOWN[name][1]}` : null;

/** Which part of a file somebody asks for: from the first letter to the last one, `null` for all of it, or `false` when there's nothing there. Several parts at once nobody needs, so whoever asks for that gets all of it, and so does whoever asks for nonsense. */
export function part(range, size) {
  const [, a, b] = /^bytes=(\d*)-(\d*)$/.exec(range ?? '') ?? []; if (a === undefined || !a && !b || a && b && Number(a) > Number(b)) return null;
  const from = a ? Number(a) : Math.max(size - Number(b), 0), to = a && b ? Math.min(Number(b), size - 1) : size - 1; return from < size && (a || Number(b)) ? [from, to] : false;
}
/** Only that part of what comes by, and nothing is read after it. */
const cut = ([from, to]) => { let at = 0; return new TransformStream({ transform(piece, out) { const a = Math.max(from - at, 0), b = Math.min(to + 1 - at, piece.length); if (b > a) out.enqueue(piece.subarray(a, b)); at += piece.length; if (at > to) out.terminate(); } }); };
/** Cloudflare only says how long something is when it knows that it is. Node takes our word for it. */
const sized = (body, size) => globalThis.FixedLengthStream ? body.pipeThrough(new globalThis.FixedLengthStream(size)) : body;

/** One of the files, or the part of it that was asked for. Safari plays nothing that it can't have in parts, and what Cloudflare keeps the files in doesn't say that it gives any. So it's always asked for the whole file, and the part is cut out here. */
export async function handed(name, request, env) {
  if (!there(env).has(name)) return null; const [size, print] = env.SHOWN[name], tag = `"${print}"`, asked = request.headers.get('if-range');
  const how = { 'content-type': KINDS[name.split('.').at(-1)], 'accept-ranges': 'bytes', etag: tag, 'cache-control': 'max-age=3600', 'x-content-type-options': 'nosniff', 'cross-origin-resource-policy': CARDS.includes(name) ? 'cross-origin' : 'same-origin' };
  // A part of something that has changed since fits nothing that somebody has already.
  const one = asked === null || asked === tag ? part(request.headers.get('range'), size) : null; if (one === false) return new Response(null, { status: 416, headers: { ...how, 'content-range': `bytes */${size}` } });
  const [from, to] = one ?? [0, size - 1], long = to - from + 1, headers = { ...how, 'content-length': String(long), ...(one && { 'content-range': `bytes ${from}-${to}/${size}` }) }, status = one ? 206 : 200; if (request.method === 'HEAD') return new Response(null, { status, headers });
  const r = await env.FILES.fetch(`https://files.internal/${name}`); if (r.status !== 200) return null; return new Response(sized(one ? r.body.pipeThrough(cut(one)) : r.body, long), { status, headers });
}
