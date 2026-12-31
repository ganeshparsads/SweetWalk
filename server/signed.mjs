// Whether it's really Apple, Google or Facebook who says who somebody is. Somebody who signs in brings a token along that one of them made for one app, one phone's key and one moment, and signed (docs/accounts.md).
// Nothing in it is believed before all of it was checked, and what it's checked against is ours: how it has to be signed, where their keys are, and which app it's for. The token goes nowhere from here, and nothing here writes it down or says what was in it.
// It's one checker for all of them, so whatever holds for Apple holds for whoever comes next. What's different is a line in MAKERS.
import { createHash } from 'node:crypto';
import { upTo } from '../edge/worker.mjs';

const MINUTE = 60_000, DAY = 24 * 60 * MINUTE, PATIENCE = 5000;
/** The most that's read of what one of them answers. */
export const MOST = 65_536;
/** How long after it was made a token counts, how far their clock may be ahead of ours, the longest one that's read, and the shortest key that's good enough, in bits. */
export const OLD = 10 * MINUTE, AHEAD = 2 * MINUTE, LONGEST = 4096, BITS = 2048;
/** Their keys are asked for once a day. A number nobody knows makes us look again, every ten minutes at most, and when nobody answers, the last ones do for a week. */
export const STAY = DAY, AGAIN = 10 * MINUTE, LAST = 7 * DAY;

/** Who can say so: what they're called, how they name themselves in a token, and the one address their keys come from. `app` is what our number at them looks like. Apple goes by the name of the app. */
export const MAKERS = {
  apple: { name: 'Apple', from: ['https://appleid.apple.com'], keys: 'https://appleid.apple.com/auth/keys' },
  google: { name: 'Google', from: ['https://accounts.google.com', 'accounts.google.com'], keys: 'https://www.googleapis.com/oauth2/v3/certs', app: /^\d{1,20}-[a-z\d]{1,64}\.apps\.googleusercontent\.com$/ },
  facebook: { name: 'Facebook', from: ['https://www.facebook.com'], keys: 'https://www.facebook.com/.well-known/oauth/openid/jwks/', app: /^\d{5,20}$/ },
};

/** What a phone asks them to put in the token: a print of the open half of its key. The words in front make it a print for this and for nothing else. */
export const nonceOf = key => createHash('sha256').update('detour runner 1 sign in').update(key).digest('base64url');

export const plain = v => v !== null && typeof v === 'object' && !Array.isArray(v), word = (s, most) => typeof s === 'string' && s.length > 0 && s.length <= most && !/[\p{C}\p{Z}]/u.test(s); const whole = Number.isSafeInteger;
/** The bytes of one part, if it's written the one way there is. */
const part = s => { const bytes = Buffer.from(s, 'base64url'); return bytes.length > 0 && bytes.toString('base64url') === s ? bytes : null; };
const bitsOf = n => BigInt(`0x${part(n).toString('hex')}`).toString(2).length;
/** What an object in a token says. Null when it isn't one, or when a field is in there twice: of those JSON.parse shows the last, and somebody else's reader may go by the first. */
export function read(bytes) {
  const text = bytes.toString(); let said; try { said = JSON.parse(text); } catch { return null; }
  let deep = 0, named = 0; for (const [sign, colon] of text.matchAll(/"(?:[^"\\]|\\.)*"(\s*:)?|[{}[\]]/gs)) { if (sign === '{' || sign === '[') deep++; else if (sign === '}' || sign === ']') deep--; else if (colon && deep === 1) named++; }
  return plain(said) && Object.keys(said).length === named ? said : null;
}
/** What has to be true of a token before anybody looks at who signed it, and what the log says when it isn't. So nonsense never makes us ask anybody for anything. */
const checks = ({ name, from }, app) => [
  [`it isn't signed the way ${name} signs`, ({ alg, crit }) => alg === 'RS256' && crit === undefined],
  ["it doesn't say with which key", ({ kid }) => word(kid, 100)],
  [`it isn't from ${name}`, (_, { iss }) => from.includes(iss)],
  ["it's for another app", (_, { aud }) => aud === app],
  ['it has run out', (_, { exp }, at) => whole(exp) && exp * 1000 > at],
  ['it was made too long ago', (_, { iat }, at) => whole(iat) && at - iat * 1000 <= OLD],
  ['it was made tomorrow', (_, { iat }, at) => iat * 1000 - at <= AHEAD],
  ["it's for another phone's key", (_, { nonce }, at, key) => nonce === nonceOf(key)],
  ["it doesn't say who it is", (_, { sub }) => word(sub, 255)],
];
/** Their keys, out of what they sent: the ones that sign this way. None when it's something else. */
const keysIn = said => (Array.isArray(said?.keys) ? said.keys : []).filter(k => plain(k) && k.kty === 'RSA' && (k.use ?? 'sig') === 'sig' && (k.alg ?? 'RS256') === 'RS256' && word(k.kid, 100) && [k.n, k.e].every(s => typeof s === 'string' && part(s))).map(({ kid, n, e }) => ({ kid, n, e }));
const signed = async ({ n, e }, text, sig) => { try { const way = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }; return await crypto.subtle.verify(way, await crypto.subtle.importKey('jwk', { kty: 'RSA', n, e, alg: 'RS256', ext: true }, way, false, ['verify']), sig, Buffer.from(text)); } catch { return false; } };

/** `maker` is one of MAKERS, and `app` what a token of theirs has to be for. `send` is how they're asked, and tests hand in somebody else. Their keys are kept in `storage`, where a sleep doesn't forget them. They're public. */
export function createChecker({ storage, maker, app, send = fetch, now = Date.now }) {
  // Apple's keys had a table of their own before there was anybody else.
  const { name, keys: from } = MAKERS[maker], CHECKS = checks(MAKERS[maker], app), all = (q, ...v) => storage.sql.exec(q, ...v).toArray(); all('CREATE TABLE IF NOT EXISTS makers (name TEXT PRIMARY KEY, keys TEXT NOT NULL, got INTEGER NOT NULL, tried INTEGER NOT NULL) STRICT, WITHOUT ROWID'); all('DROP TABLE IF EXISTS apple');
  const kept = () => { const [r] = all('SELECT keys, got, tried FROM makers WHERE name = ?', maker); return r ? { ...r, keys: JSON.parse(r.keys) } : { keys: [], got: 0, tried: 0 }; };
  let looking = null;
  /** Asks once, however many people sign in at the same moment. What doesn't look like keys changes nothing: the ones from before are still theirs. */
  const look = () => looking ??= (async () => {
    const at = now(); let keys = [];
    try { const r = await send(from, { headers: { accept: 'application/json', 'user-agent': 'detour-keys-check' }, redirect: 'manual', signal: AbortSignal.timeout(PATIENCE) }), bytes = r.status === 200 ? await upTo(MOST, r.body) : void r.body?.cancel().catch(() => {}); keys = keysIn(JSON.parse(new TextDecoder().decode(bytes))); } catch {}
    const had = kept(), it = keys.length ? { keys, got: at } : had; all('INSERT OR REPLACE INTO makers VALUES (?, ?, ?, ?)', maker, JSON.stringify(it.keys), it.got, at);
  })().finally(() => { looking = null; });
  /** Their key with that number. `silent` means that nobody can say, because they haven't answered. */
  async function keyOf(kid) {
    let it = kept(); const at = now(), named = () => it.keys.find(k => k.kid === kid);
    if ((at - it.got >= STAY || !named()) && (at - it.tried >= AGAIN || at - it.got >= LAST)) { await look(); it = kept(); }
    if (at - it.got >= LAST) return { silent: true };
    return { key: named(), silent: !named() && it.tried > it.got };
  }
  /** Who that is, by the number they're known by in this app: `{ who }`. Or `{ why }` it's refused, or `{ silent }` when somebody would have to be asked and doesn't answer. `key` is the 65 bytes of the key that signed for it. */
  return async function who(token, key) {
    const parts = typeof token === 'string' && token.length <= LONGEST ? token.split('.') : [], [head, said, sig] = parts.length === 3 ? parts.map(part) : [], about = head && read(head), claims = said && read(said);
    if (!about || !claims || !sig) return { why: "it isn't a token" };
    const why = CHECKS.find(([, fits]) => !fits(about, claims, now(), key))?.[0]; if (why) return { why };
    const { key: theirs, silent } = await keyOf(about.kid); if (silent) return { silent };
    if (!theirs) return { why: `it isn't signed with a key of ${name}'s` }; if (bitsOf(theirs.n) < BITS) return { why: 'the key it was signed with is too short' };
    return await signed(theirs, token.slice(0, token.lastIndexOf('.')), sig) ? { who: claims.sub } : { why: `${name} didn't sign it` };
  };
}
