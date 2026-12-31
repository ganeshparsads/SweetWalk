// The way in from anywhere. It runs at Cloudflare and passes on four kinds of message, and everything else gets the same empty answer as nonsense.
// It also has a few pages, and one form on one of them (page.mjs, beta.mjs).
// Three of the messages go to your computer, through a private tunnel, or to the runner that Cloudflare keeps for you, in inside.mjs. edge/cloud.mjs says which.
// What the phone and the runner say is sealed before it gets here, a note that asks for help choosing too, and so are the letters friends leave each other. Nothing in this file opens any of it.
// What Retell says about a call isn't sealed. It has a mark, and whoever gets it checks that (server/voice.mjs).
import { network } from '../server/address.mjs';
import { asksFor } from './beta.mjs';
import { asks } from './front.mjs';
import { pageAt, replied } from './page.mjs';
import { HOMES } from './share.mjs';

/** Where Retell says what came of a call, and the header with the mark that only it can make (server/voice.mjs). */
export const CALLS = '/calls', MARK = 'x-retell-signature';
export const DOORS = {
  '/runner': { to: 'RUNNER', type: 'application/octet-stream', most: 8192 },
  '/answers': { to: 'ANSWERS', type: 'application/json', most: 256, key: true },
  // With everything that was said on a call of three minutes, a report is long. Without a mark nobody behind the door hears of it.
  [CALLS]: { to: 'RUNNER', type: 'application/json', most: 1_048_576, mark: MARK },
  // The boxes friends leave each other letters in (friends.mjs) are always at Cloudflare, whoever answers the rest. The key keeps out noise and protects nothing: every copy of the app has it.
  '/friends': { to: 'FRIENDS', type: 'application/json', most: 16_640, key: true, stays: true },
};
/** Behind each door there's one of each, at Cloudflare or at home. */
const behind = (env, { to, stays }) => stays || env.AT === 'cloud' ? env[`CLOUD_${to}`].getByName('the one') : env[to];
export const nothing = () => new Response(null, { status: 404 });

/** Null once it's longer than that, without waiting for the rest. */
export async function upTo(most, body) {
  const parts = []; let size = 0;
  for await (const part of body ?? []) { size += part.length; if (size > most) return null; parts.push(part); }
  const all = new Uint8Array(size); let at = 0;
  for (const part of parts) { all.set(part, at); at += part.length; }
  return all;
}

/** Whether a page of ours is asking. Browsers say where an ask comes from, and no website can change what they say. Older ones only name the address, and newer ones may leave that out for a page that tells nobody where it was opened. */
export const isOurs = (headers, origin) => { const site = headers.get('sec-fetch-site'), from = headers.get('origin'); return site === null ? from === origin : site === 'same-origin' && [null, 'null', origin].includes(from); };

/** Whether somebody may knock again already. It's their network that counts, because at home everybody has more addresses than anybody can count. An address that isn't one gets no further. */
const calm = async (request, env) => { const from = request.headers.get('cf-connecting-ip'); return (await env.KNOCKS.limit({ key: from ? network(from) : '' })).success; };
/** Whoever only asks whether a page is there gets the same answer without it. */
const show = async (request, env, page) => { try { const r = await calm(request, env) && await page(request, env) || nothing(); return request.method === 'HEAD' ? new Response(null, r) : r; } catch { return nothing(); } };

/** The one form there is, on the page at the address itself. What's in it is one mail address and nothing else, and it's only taken from that page. What somebody wrote isn't in the answer, and an address that's on the list already gets the same one as a new one. */
const FORM = 'application/x-www-form-urlencoded', SAID = 1024;
async function signsUp(request, env, origin) {
  if (!asks(env) || !isOurs(request.headers, origin) || !await calm(request, env)) return nothing();
  const body = await upTo(SAID, request.body), said = body && [...new URLSearchParams(new TextDecoder().decode(body))]; if (said?.length !== 1 || said[0][0] !== 'mail') return nothing();
  return replied(request, await asksFor(said[0][1], env), env);
}

export default {
  async fetch(request, env) {
    const { protocol, origin, pathname, search } = new URL(request.url), door = Object.hasOwn(DOORS, pathname) ? DOORS[pathname] : null, type = request.headers.get('content-type');
    // Somebody opened a friend's link in a browser, or reads what we do with what we hear.
    const page = ['GET', 'HEAD'].includes(request.method) && protocol === 'https:' ? pageAt(pathname, env) : null; if (page) return show(request, env, page);
    if (Object.values(HOMES).includes(pathname) && !search && protocol === 'https:' && request.method === 'POST' && type === FORM) return signsUp(request, env, origin).catch(nothing);
    const mark = door?.mark && request.headers.get(door.mark), kind = mark ? type?.split(';')[0].trim() : type;   // Retell may say how it's written behind the type
    if (!door || search || protocol !== 'https:' || request.method !== 'POST' || kind !== door.type || door.mark && !mark) return nothing();
    try {
      if (!await calm(request, env)) return nothing();
      const body = await upTo(door.most, request.body);
      if (!body?.length) return nothing();
      // Only these go on. Where the phone is calling from stays here.
      const headers = { 'content-type': type, ...(mark && { [door.mark]: mark }) }, key = door.key && request.headers.get('authorization');
      if (key) headers.authorization = key;
      const r = await behind(env, door).fetch(`http://detour${pathname}`, { method: 'POST', headers, body, signal: AbortSignal.timeout(12_000) });
      return r.ok ? new Response(r.status === 204 ? null : r.body, { status: r.status, headers: { 'content-type': type, 'cache-control': 'no-store' } }) : nothing();
    } catch { return nothing(); }   // whoever is behind the door is asleep, or isn't there
  },
};
