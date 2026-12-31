// The phone's pen, for tests: it makes a key and signs a yes the way the app does. The real one never leaves a phone. Nobody's purse is behind these.
import { createECDH, createHash, createPrivateKey, sign } from 'node:crypto';
import { purseFrom, write } from '../server/yes.mjs';

/** What somebody lets it spend in a week when a test doesn't say. */
export const WEEK = 4000;
const uuid = seed => purseFrom(Buffer.from(seed));
/** The same words always make the same key, so a test can be read again tomorrow. Those of shared/yes.json make the key in there. */
export function createPen(from = 'sweet walk, an example and nothing else') {
  const e = createECDH('prime256v1'); e.setPrivateKey(createHash('sha256').update(from).digest());
  const pub = e.getPublicKey(), b64 = b => b.toString('base64url'), key = createPrivateKey({ format: 'jwk', key: { kty: 'EC', crv: 'P-256', d: b64(e.getPrivateKey()), x: b64(pub.subarray(1, 33)), y: b64(pub.subarray(33)) } }).export({ format: 'pem', type: 'pkcs8' });   // as text, because Cloudflare's Node takes no key object here
  const time = at => `${new Date(at).toISOString().slice(0, 19)}Z`, shop = ({ place }) => place.square ? `square:${place.square}` : new URL(place.site).hostname.replace(/^www\./, '');
  const pen = {
    key: b64(pub), purse: purseFrom(pub),
    /** Signs any text at all, which is what a phone somebody has broken into would do. */
    sign: say => ({ say, key: pen.key, sig: b64(sign('sha256', Buffer.from(say), { key, dsaEncoding: 'ieee-p1363' })) }),
    /** The same words at the same second are the same yes, unless it's told a number of its own. */
    yes: ({ at, ...to }) => pen.sign(write({ at: time(at), v: 1, yes: uuid(JSON.stringify([time(at), to])), ...to })),
    /** An ask as the app sends it when somebody says yes to an order, or to a table: what they see is what's signed, the purse is the pen's own, and what they let it spend in a week always goes along. */
    order: (ask, cents, at, more) => ({ week: WEEK, ...ask, purse: pen.purse, yes: pen.yes({ at, to: 'order', trip: ask.trip, shop: shop(ask), items: ask.items, cents, ...more }) }),
    book: (ask, { what = 'a table', starts, party = 2 }, at, more) => ({ week: WEEK, ...ask, items: [], purse: pen.purse, yes: pen.yes({ at, to: 'book', trip: ask.trip, shop: shop(ask), what, starts, party, cents: 0, ...more }) }),
    /** A yes to have a place phoned: who for, which number they saw, the most it may cost, and when they'll be there. What they let it spend in a week goes along here too. */
    call: ({ trip, place, items = ['dumplings'], week = WEEK, v = 1 }, { name = 'Sam', number = '+15035550142', cents = 1200, starts }, at, more) => ({ v, do: 'call', trip, purse: pen.purse, week, place, yes: pen.yes({ at, to: 'pickup', trip, shop: shop({ place }), items, cents, name, number, starts, ...more }) }),
    /** A yes in advance, up to so much an order for thirty days, and the word that turns it off. */
    advance: (at, more) => pen.sign(write({ at: time(at), each: 1500, to: 'advance', until: time(at + 30 * 86_400_000), v: 1, yes: uuid(`in advance ${at}`), ...more })),
    noMore: (at, off = uuid('whichever')) => pen.sign(write({ at: time(at), off, to: 'advance', v: 1 })),
  };
  return pen;
}
