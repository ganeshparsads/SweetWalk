// A yes to have a place phoned, signed on the phone it was given on. It's checked twice, in the container before Swytchcode hears of it, and beside the order book before anybody is called (calls.mjs).
// It's for one thing, which is food and drink ordered ahead for pickup, and there's no other kind of yes that has anybody phoned. It's never a yes to an order, and a yes to an order is never one of these.
import { createHash } from 'node:crypto';
import { EARLY, isTime, purseFrom, signer, write } from './yes.mjs';

const MINUTE = 60_000;
/** How long it's good for, how far ahead somebody may say they'll be there, and the most that an order may cost, in cents. */
export const GOOD = 10 * MINUTE, AHEAD = 180 * MINUTE, MOST = 2500;
/** What's wrong with one, by the names of Swytchcode's rules. */
export const NOT = { 'r9-ten-minutes': 'Not without your yes from the last ten minutes', 'r9-exactly-that-call': 'Not what you said yes to' };

const isId = s => typeof s === 'string' && /^[\dA-F]{8}(-[\dA-F]{4}){3}-[\dA-F]{12}$/.test(s), words = s => typeof s === 'string' && s.trim().length > 0 && s.length <= 60 && !/\p{Cc}/u.test(s);
/** A first name and nothing else: one word of letters. It's said aloud to a stranger, and it's read by a model, so there's no room in it for a sentence. */
export const isName = s => typeof s === 'string' && [...s].length <= 20 && /^\p{L}[\p{L}\p{M}'\u2019-]*$/u.test(s);
/** What a yes to a call says, and all of it: `cents` is the most it may cost, `starts` when they'll be there, and `number` the one on the board they read. */
const SAYS = { at: isTime, cents: n => Number.isInteger(n) && n >= 1 && n <= MOST, items: v => Array.isArray(v) && v.length > 0 && v.length <= 20 && v.every(words), name: isName, number: s => typeof s === 'string' && /^\+1\d{10}$/.test(s), shop: words, starts: isTime, to: v => v === 'pickup', trip: isId, v: v => v === 1, yes: isId };
/** What it says only when the board said it too: what the week comes to with it, once that's past $50. An order's yes has the same (yes.mjs). */
const TOLD = n => Number.isInteger(n) && n >= 1 && n <= 100_000;
/** What a signed text says, or null if it isn't a yes to a call. It's written the one way there is, as every yes is (yes.mjs), and none of those is one of these. */
export function read(say) {
  let yes; try { yes = JSON.parse(say); } catch { return null; }
  if (yes === null || typeof yes !== 'object') return null; const all = Object.hasOwn(yes, 'told') ? { ...SAYS, told: TOLD } : SAYS;
  if (Object.keys(yes).length !== Object.keys(all).length || !Object.entries(all).every(([k, fits]) => fits(yes[k])) || write(yes) !== say) return null;
  const away = Date.parse(yes.starts) - Date.parse(yes.at); return away >= 0 && away <= AHEAD ? yes : null;
}
/** Swytchcode compares everything a yes says except the name, which it never hears. This stands for all of the text. It's made from the signature too, so nobody can find the name out by trying. */
export const printOf = ({ say, sig }) => createHash('sha256').update(`${say} ${sig}`).digest('hex');
/** Whether it's theirs, for this and from just now, and what it says, in the words Swytchcode's rules have for it. The name isn't in there. */
export function check(proof, { trip, shop, purse, now }) {
  const pub = signer(proof), yes = pub && read(proof.say); if (!yes || purseFrom(pub) !== purse) return { ok: false, rule: 'r9-ten-minutes', why: NOT['r9-ten-minutes'] };
  const age = now - Date.parse(yes.at), rule = yes.trip !== trip || yes.shop !== shop ? 'r9-exactly-that-call' : age > GOOD || age < -EARLY ? 'r9-ten-minutes' : null;
  return rule ? { ok: false, rule, why: NOT[rule] } : { ok: true, name: yes.name, yes: { yes_id: yes.yes, trip_id: yes.trip, to: yes.to, shop: yes.shop, items: yes.items, cents: yes.cents, what: '', starts: yes.starts, party: 0, number: yes.number, ...(yes.told !== undefined && { told: yes.told }), print: printOf(proof) } };
}
