// The door of the page where anybody can try to trick the helper in a browser. It gives the page, and it takes a trick or the question how far one is. Everything else gets the same empty answer as at the other doors: a walk, an order, a payment, a note that asks for help choosing, a letter.
// It takes no key, so there's none in the page to be found. What can be asked is what a phone can ask about a trick (agent/shapes.mjs). Where somebody comes from goes along to whoever counts them (server/room.mjs), and no further.
// It's the same on a computer (server/try.mjs).
import { isAsk } from '../agent/shapes.mjs';
import { SCRIPT, STYLE, page } from './board.mjs';
import { sent, speaks } from './page.mjs';
import { preview } from './share.mjs';
import { isOurs, nothing, upTo } from './worker.mjs';

export const TRY = '/try';
/** A signed yes and 300 letters fit in there, whatever the letters are. */
const LONGEST = 4096, JSON_TYPE = 'application/json';
/** It may talk to its own address, and nobody can put anything into it but text: its script never makes an exception to that, and no other script runs (try.test.mjs).
 *  The policy doesn't say `trusted-types 'none'` on top of it. What makes the picture for a link in Messages reads a page with a script of Apple's own that does make such an exception, and with those words it reads nothing: the link has no title and no picture there. */
const MAY = "connect-src 'self'; require-trusted-types-for 'script'; ";

/** `play` takes an ask to the helper, with the address it comes from, and brings its answer, or null. `calm` says whether somebody at that address may knock again already. `reads` finds out who reads what somebody writes, and that and `code` are for the page (board.mjs). `card` says where the picture for a link to it is (share.mjs). */
export const createTry = ({ calm, play, reads, code, card, now = Date.now }) => async request => {
  try {
    const { protocol, origin, pathname, search } = new URL(request.url), { method, headers } = request, from = headers.get('cf-connecting-ip') ?? ''; if (protocol !== 'https:' || pathname !== TRY) return nothing();
    // Some of those who show links ask whether there's a page before they read it.
    if (['GET', 'HEAD'].includes(method)) { const lang = speaks(request), r = await calm(from) ? await sent(page({ lang, now: now(), reads: await reads(), code, head: preview('try', lang, { card }) }), { script: SCRIPT, style: STYLE, may: MAY }) : nothing(); return method === 'HEAD' ? new Response(null, r) : r; }
    if (method !== 'POST' || search || headers.get('content-type') !== JSON_TYPE || !isOurs(headers, origin) || !await calm(from)) return nothing();
    const say = JSON.parse(new TextDecoder('utf-8', { fatal: true }).decode(await upTo(LONGEST, request.body) ?? new Uint8Array())); if (say?.do !== 'trick' || !isAsk(say)) return nothing();
    const told = await play(say, from); return told ? new Response(JSON.stringify(told), { headers: { 'content-type': JSON_TYPE, 'cache-control': 'no-store', 'x-content-type-options': 'nosniff' } }) : nothing();
  } catch { return nothing(); }   // nobody could read that, or the helper isn't there
};
