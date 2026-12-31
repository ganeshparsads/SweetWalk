// A yes somebody gave on their phone: signed there, and read here. shared/yes.json has yeses both ends have to agree on, and some that both have to refuse.
// Only what's in the signed text counts. The key and the signature beside it are proof, and they stay here: Swytchcode only ever hears what the yes was to.
import { createHash, verify } from 'node:crypto';

export const LASTS = 12 * 3600_000, EARLY = 120_000, LONGEST = 600, LETTER = 4096;
/** What stands before the 65 bytes of any P-256 key, so Node knows what it's looking at. */
const HEAD = Buffer.from('3059301306072a8648ce3d020106082a8648ce3d030107034200', 'hex');
const bytes = (s, n) => { const b = Buffer.from(String(s), 'base64url'); return b.length === n && b.toString('base64url') === s ? b : null; };
const words = s => typeof s === 'string' && s.trim().length > 0 && s.length <= 200 && !/\p{Cc}/u.test(s), count = (from, to) => n => Number.isInteger(n) && n >= from && n <= to;
export const isId = s => typeof s === 'string' && /^[\dA-F]{8}(-[\dA-F]{4}){3}-[\dA-F]{12}$/.test(s);
export const isTime = s => typeof s === 'string' && /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/.test(s) && !Number.isNaN(Date.parse(s));
const ANY = { at: isTime, cents: count(0, 100_000), shop: words, trip: isId, v: v => v === 1, yes: isId };
const TO = { order: { ...ANY, items: v => Array.isArray(v) && v.length > 0 && v.length <= 20 && v.every(words) }, book: { ...ANY, party: count(1, 99), starts: isTime, what: words } };
/** What an order's yes says only when it's so. `told` is what the week comes to with it, once that's past $50 and the screen said it. `under` is the yes in advance it was made under (permit.mjs), so nobody can take it for one that somebody tapped. A yes without them reads as it always did.
 *  Past $50 a person has to look at the sum, so there's no yes with both. */
const MAY = { order: { told: count(1, 100_000), under: isId }, book: {} };

/** The number of the purse a key spends from. Whoever hasn't got the key can't spend it, and nobody needs to be told whose it is. */
export function purseFrom(key) { const h = createHash('sha256').update(key).digest('hex').slice(0, 32).toUpperCase(); return [h.slice(0, 8), h.slice(8, 12), h.slice(12, 16), h.slice(16, 20), h.slice(20)].join('-'); }
/** The one way to write a yes down: keys in order and nothing between them. */
export const write = yes => JSON.stringify(Object.fromEntries(Object.keys(yes).sort().map(k => [k, yes[k]])));

/** What a signed text says, or null if it isn't a yes. Written again it has to be the same text, so no two readers can see two prices in it. */
export function read(say) {
  let yes; try { yes = JSON.parse(say); } catch { return null; }
  const shape = yes && typeof yes === 'object' && typeof yes.to === 'string' && Object.hasOwn(TO, yes.to) && { ...TO[yes.to], ...Object.fromEntries(Object.entries(MAY[yes.to]).filter(([k]) => Object.hasOwn(yes, k))) };
  return shape && Object.keys(yes).length === Object.keys(shape).length + 1 && Object.entries(shape).every(([k, fits]) => fits(yes[k])) && !(Object.hasOwn(shape, 'told') && Object.hasOwn(shape, 'under')) && write(yes) === say ? yes : null;
}
/** The shop a yes has to name: the address of the place's own website. */
export const shopAt = site => site ? new URL(site).hostname.replace(/^www\./, '') : '';
/** A real restaurant that sells through Square often has no website, so it goes by the word the counter knows it by (counter.mjs). No website is called that, so nobody can take one for the other. */
export const shopOf = place => place?.square ? `square:${place.square}` : shopAt(place?.site), isSquare = shop => typeof shop === 'string' && /^square:[\w-]{16}$/.test(shop);
/** The key goes in as bytes. Handed a key object here, Cloudflare's own Node only throws, and then every real yes would be a no (test/workerd.test.mjs). */
function signed(say, key, sig) { try { return verify('sha256', Buffer.from(say), { key: Buffer.concat([HEAD, key]), format: 'der', type: 'spki', dsaEncoding: 'ieee-p1363' }, sig); } catch { return false; } }

/** Whose key signed a text, as its 65 bytes, or null when it isn't the one beside it. A yes and a word about an account are short. What the coach hears is longer (coach.mjs), and says so with `most`. */
export function signer({ say, key, sig }, most = LONGEST) { const pub = bytes(key, 65), mark = bytes(sig, 64); return typeof say === 'string' && say.length <= most && pub && mark && signed(say, pub, mark) ? pub : null; }

/** Whether it's theirs and for this, and what it says, which is all Swytchcode gets to hear of it. One that somebody else signed says nothing at all. Every field is always there, because the rules compare them all. Only `told` isn't, when they weren't told anything, and `under`, when they tapped for it. */
export function check(proof, { trip, shop, purse, now }) {
  const pub = signer(proof), yes = pub && read(proof.say), OTHER = "That yes isn't from this phone";
  if (!yes || purseFrom(pub) !== purse) return { ok: false, why: OTHER };
  const { items = [], what = '', starts = '', party = 0 } = yes, age = now - Date.parse(yes.at), why = yes.trip !== trip || yes.shop !== shop ? 'Not what you said yes to' : age > LASTS ? 'That yes is too old' : age < -EARLY ? OTHER : null;
  return { ok: !why, ...(why && { why }), yes: { yes_id: yes.yes, trip_id: yes.trip, to: yes.to, shop: yes.shop, items, cents: yes.cents, what, starts, party, ...(yes.told !== undefined && { told: yes.told }), ...(yes.under !== undefined && { under: yes.under }) } };
}
