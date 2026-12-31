// What signing in has to get right, wherever it's kept: with Apple, Google and Facebook, and with a code that comes by email. The same cases run on this computer's memory, on a file and in Cloudflare's own runtime (people.test.mjs, workerd.test.mjs).
// Apple, Google and Facebook are stand-ins: they have keys of their own, made when the tests begin, and sign whatever they're told to. No test asks a real one or sends a message, and nobody's number or address in here is a person's.
import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { APP } from '../edge/page.mjs';
import { ISSUER, REVOKE, SWAP } from '../server/apple.mjs';
import { GOOD, MAILS, TRIES, createCodes, mailOf, mailboxOf } from '../server/codes.mjs';
import { AGAIN, AHEAD, BITS, LAST, LONGEST, MAKERS, OLD, STAY, nonceOf } from '../server/signed.mjs';
import { LASTS, MOST } from '../server/people.mjs';
import { EARLY, read as readYes, write } from '../server/yes.mjs';
import { KEY_ID, TEAM, newPushKey } from './bells.mjs';
import { DAY, HOUR, KEY, MINUTE, NOON, desk } from './book.mjs';
import { createPen } from './pen.mjs';

/** The key that only the server has, and two people as Apple knows them in this app. */
export const SECRET = 'B'.repeat(43), SAM = '001234.00000000000000000000000000000001.0001', PRIYA = '001234.00000000000000000000000000000002.0002';
/** Our numbers at Google and Facebook, both made up, and two addresses at a domain that nobody can have. */
export const NUMBERS = { google: '123456789012-madeup0madeup0madeup0madeup00.apps.googleusercontent.com', facebook: '123456789012345' }, POST = 'sam@mail.example', OTHER = 'priya@mail.example';
const { keys: KEYS } = MAKERS.apple;
const PHONE = createPen(), PAD = createPen('another phone'), THIRD = createPen('a third one'), iso = at => `${new Date(at).toISOString().slice(0, 19)}Z`, b64 = v => Buffer.from(typeof v === 'string' ? v : JSON.stringify(v)).toString('base64url');
const WAY = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, pair = (bits = BITS) => crypto.subtle.generateKey({ ...WAY, modulusLength: bits, publicExponent: new Uint8Array([1, 0, 1]) }, true, ['sign', 'verify']);
/** Making them takes a moment, so all tests share them: the one Apple signs with, its next one, one that was never Apple's, and one that's too short. */
let made; const pairs = () => made ??= Promise.all([pair(), pair(), pair(), pair(BITS / 2)]).then(([first, next, foreign, short]) => ({ first, next, foreign, short }));
/** The key Apple gave us so we can end a sign-in there. */
let ours; const ourKey = () => ours ??= newPushKey();

/** Apple, as far as anybody here knows, or Google or Facebook. `on` answers when it's asked for its keys, and `asked` has every time it was. `ends` has every time it was asked to end a sign-in, and `over` whose are. In the way of that, `not` puts another answer. */
export async function createStandIn(now = Date.now, maker = 'apple') {
  const { name, from: [iss], keys: KEYS } = MAKERS[maker], app = NUMBERS[maker] ?? APP;
  const all = await pairs(), jwk = async (name, kid = name) => { const { kty, n, e } = await crypto.subtle.exportKey('jwk', all[name].publicKey); return { kty, kid, use: 'sig', alg: 'RS256', n, e }; }, keys = [await jwk('first')], { key, publicKey } = await ourKey(), codes = new Map(), fresh = new Map(); let n = 0;
  const it = {
    name, iss, app, at: KEYS, keys, jwk, asked: [], ends: [], over: [], not: {}, sign: { key, id: ` ${KEY_ID}\n`, team: TEAM },
    /** What somebody's phone gets once they've shown Apple who they are. It's good for five minutes, and once. */
    code: (sub = SAM) => { const made = `c${String(++n).padStart(4, '0')}.0.made.${b64(sub)}`; codes.set(made, { sub, at: now() }); return made; },
    /** As strict as Apple says it is: about how it's asked, about the few words that let us in, and about what's been used. */
    async end(url, { method, headers, body, redirect, signal }) {
      const said = Object.fromEntries(new URLSearchParams(body)), no = error => Response.json({ error, error_description: `no to ${body}` }, { status: 400 }), read = part => JSON.parse(Buffer.from(part, 'base64url')); it.ends.push({ url, said }); const other = it.not[url]?.(said); if (other !== undefined) return other;
      if (method !== 'POST' || redirect !== 'manual' || !(signal instanceof AbortSignal) || headers['content-type'] !== 'application/x-www-form-urlencoded') throw new Error("Apple isn't asked like that");
      const [head, words, signed] = said.client_secret.split('.'), { alg, kid } = read(head), { iss, iat, exp, aud, sub } = read(words), at = now() / 1000;
      if (alg !== 'ES256' || kid !== KEY_ID || iss !== TEAM || aud !== ISSUER || sub !== APP || said.client_id !== APP || iat > at || exp <= at || exp - iat > 300 || !await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, publicKey, Buffer.from(signed, 'base64url'), Buffer.from(`${head}.${words}`))) return no('invalid_client');
      if (url === SWAP) { const it = codes.get(said.code); codes.delete(said.code); if (said.grant_type !== 'authorization_code' || !it || at * 1000 - it.at > 5 * MINUTE) return no('invalid_grant'); const made = `r.${b64(it.sub)}.fresh`; fresh.set(made, it.sub); return Response.json({ access_token: `a.${b64(it.sub)}.access`, token_type: 'Bearer', expires_in: 3600, refresh_token: made, id_token: [b64({ alg: 'RS256' }), b64({ iss: ISSUER, aud: APP, sub: it.sub }), b64('signed')].join('.') }); }
      if (!fresh.has(said.token) || said.token_type_hint !== 'refresh_token') return no('invalid_grant'); it.over.push(fresh.get(said.token)); fresh.delete(said.token); return new Response(null);
    },
    on: () => Response.json({ keys: it.keys }, { headers: { 'cache-control': 'no-store' } }), send: async (url, init) => { if ([SWAP, REVOKE].includes(String(url))) return it.end(String(url), init); it.asked.push({ url: String(url), ...init, at: now() }); return it.on(init); },
    /** A token as Apple makes one, about `sub` and for a phone's key. What's in `claims` and `head` takes the place of what's right, and `by` signs it. */
    async token(sub = SAM, pen = PHONE, { claims = {}, head = {}, by = 'first', text } = {}) {
      const at = Math.floor(now() / 1000), said = { iss, aud: app, exp: at + 86_400, iat: at, sub, nonce: nonceOf(Buffer.from(pen.key, 'base64url')), nonce_supported: true, real_user_status: 2, ...claims }, sealed = `${b64({ kid: by, alg: 'RS256', ...head })}.${b64(text ?? JSON.stringify(said))}`;
      return `${sealed}.${Buffer.from(await crypto.subtle.sign(WAY, all[by].privateKey, Buffer.from(sealed))).toString('base64url')}`;
    },
  };
  return it;
}
/** What a phone says about its account, signed the way the app does. */
export const me = (pen, what, at, token, code, more) => ({ v: 1, do: 'me', ...pen.sign(write({ at: iso(at), me: what, v: 1, ...more })), ...(token && { token }), ...(code && { code }) });

/** A desk where people can sign in. `me` is a phone that says something, and `join` one that signs in, with a new token from Apple. With `ends` the desk has a key to end it at Apple, too, and `delete` is a phone that asks for that.
 *  `ways` are the other ways in it has. `through` signs in with one of them, and `post` has every message that went out. `mail` asks for a code, and `types` types one in. */
export async function signedDesk(storage, { ends = false, ways = [], mail, ...options } = {}) {
  let d; const now = () => d.t, apple = await createStandIn(now), google = await createStandIn(now, 'google'), facebook = await createStandIn(now, 'facebook'), post = [], send = (url, init) => [google, facebook].find(one => one.at === String(url))?.send(url, init) ?? apple.send(url, init);
  const more = { google: ways.includes('google') ? NUMBERS.google : '', facebook: ways.includes('facebook') ? NUMBERS.facebook : '', mail: ways.includes('email') ? mail ?? (async said => { post.push(said); }) : null };
  d = desk(storage, { accounts: { secret: SECRET, send, ...(ways.length && more), ...(ends && { sign: ends === true ? apple.sign : ends }) }, ...options });
  return Object.assign(d, {
    google, facebook, post, mail: (pen = PHONE, to = POST, lang = 'en') => d.desk.me(me(pen, 'mail', d.t, undefined, undefined, { to, lang })), types: (code, pen = PHONE, to = POST) => d.desk.me(me(pen, 'in', d.t, undefined, undefined, { through: 'email', to, code })), last: () => post.at(-1)?.code,
    async through(way, pen = PHONE, sub = SAM, token) { if (way === 'apple') return d.join(pen, sub); if (way !== 'email') return d.desk.me(me(pen, 'in', d.t, token ?? await d[way].token(sub, pen), undefined, { through: way })); const to = sub === SAM ? POST : OTHER; const { is } = await d.mail(pen, to); return is === 'sent' ? d.types(d.last(), pen, to) : { is }; },
    apple, me: (pen, what, token) => d.desk.me(me(pen, what, d.t, token)), join: async (pen = PHONE, sub = SAM) => d.me(pen, 'in', await apple.token(sub, pen)), delete: (pen = PHONE, code = apple.code()) => d.desk.me(me(pen, 'gone', d.t, undefined, code)), people: () => d.rows('SELECT * FROM people ORDER BY purse'),
    /** An order that somebody says yes to, all the way into the book. `true`, or the rule that said no. */
    async buy(pen = PHONE, cents = 950, more) { const { asked } = await d.order({ pen, cents, ...more }), r = d.ask('open', asked); return r.ok || r.rule; },
    async sit(pen = PHONE) { const { asked } = await d.table({ pen }), r = d.ask('open', asked); return r.ok || r.rule; },
    log: () => d.rows('SELECT what, rule, who, input FROM attempts ORDER BY seq'), logged: () => d.stopped().filter(rule => rule.startsWith('account-')),
  });
}

/** Every way a token can be wrong, each one right but for that, and what the log has to say about it. With another maker's name it's the same list. */
export const WRONG = [
  ["it isn't signed the way Apple signs", 'none at all', async a => { const [, said] = (await a.token()).split('.'); return `${b64({ kid: 'first', alg: 'none' })}.${said}.${b64('nothing')}`; }],
  ["it isn't signed the way Apple signs", 'with the open key as a secret', async a => { const [, said] = (await a.token()).split('.'), sealed = `${b64({ kid: 'first', alg: 'HS256' })}.${said}`; return `${sealed}.${createHmac('sha256', Buffer.from(a.keys[0].n, 'base64url')).update(sealed).digest('base64url')}`; }],
  ["it isn't signed the way Apple signs", 'says another way, though it was signed the right one', a => a.token(SAM, PHONE, { head: { alg: 'RS512' } })],
  ["it isn't signed the way Apple signs", "has something in it one must understand and we don't", a => a.token(SAM, PHONE, { head: { crit: ['b64'], b64: false } })],
  ["it doesn't say with which key", 'names no key', a => a.token(SAM, PHONE, { head: { kid: undefined } })],
  ["it isn't from Apple", 'from somebody else', a => a.token(SAM, PHONE, { claims: { iss: a.iss.replace('.com', '.example') } })],
  ["it isn't from Apple", 'from an address that begins like it', a => a.token(SAM, PHONE, { claims: { iss: `${a.iss}.example` } })],
  ["it's for another app", 'for another app', a => a.token(SAM, PHONE, { claims: { aud: 'app.somebody.else' } })],
  ["it's for another app", 'for our test copy', a => a.token(SAM, PHONE, { claims: { aud: `${a.app}.test` } })],
  ["it's for another app", 'for ours and another', a => a.token(SAM, PHONE, { claims: { aud: [a.app, 'app.somebody.else'] } })],
  ['it has run out', 'over', (a, d) => a.token(SAM, PHONE, { claims: { exp: d.t / 1000 } })],
  ['it has run out', "doesn't say until when", a => a.token(SAM, PHONE, { claims: { exp: undefined } })],
  ['it was made too long ago', 'older than ten minutes', (a, d) => a.token(SAM, PHONE, { claims: { iat: (d.t - OLD) / 1000 - 1 } })],
  ['it was made too long ago', "doesn't say since when", a => a.token(SAM, PHONE, { claims: { iat: undefined } })],
  ['it was made too long ago', 'says it in words', (a, d) => a.token(SAM, PHONE, { claims: { iat: String(d.t / 1000) } })],
  ['it was made tomorrow', 'more than two minutes ahead', (a, d) => a.token(SAM, PHONE, { claims: { iat: (d.t + AHEAD) / 1000 + 1 } })],
  ["it's for another phone's key", "for another phone's key", a => a.token(SAM, PAD)],
  ["it's for another phone's key", 'for no key', a => a.token(SAM, PHONE, { claims: { nonce: undefined } })],
  ["it's for another phone's key", 'for the key itself and not its print', a => a.token(SAM, PHONE, { claims: { nonce: PHONE.key } })],
  ["it doesn't say who it is", 'about nobody', a => a.token(SAM, PHONE, { claims: { sub: undefined } })],
  ["it doesn't say who it is", 'about an empty name', a => a.token('')],
  ["it doesn't say who it is", 'about a number and not a text', a => a.token(1234)],
  ["it doesn't say who it is", 'about 256 characters', a => a.token('1'.repeat(256))],
  ["it doesn't say who it is", 'about two lines', a => a.token('001234\n5678')],
  ["it isn't signed with a key of Apple's", 'with a key nobody at Apple has', a => a.token(SAM, PHONE, { by: 'foreign' })],
  ["Apple didn't sign it", "with somebody else's key and Apple's number", a => a.token(SAM, PHONE, { by: 'foreign', head: { kid: 'first' } })],
  ["Apple didn't sign it", 'changed afterwards', async a => { const [head, said, sig] = (await a.token()).split('.'); return `${head}.${b64(Buffer.from(said, 'base64url').toString().replace(SAM, PRIYA))}.${sig}`; }],
  ["Apple didn't sign it", 'with the signature of another one', async a => { const [head, said] = (await a.token()).split('.'); return `${head}.${said}.${(await a.token(PRIYA)).split('.')[2]}`; }],
  ['the key it was signed with is too short', 'with a key of 1,024 bits', async a => { a.keys.push(await a.jwk('short')); return a.token(SAM, PHONE, { by: 'short' }); }],
  ["it isn't a token", 'two parts', async a => (await a.token()).split('.').slice(0, 2).join('.')],
  ["it isn't a token", 'four parts', async a => `${await a.token()}.e30`],
  ["it isn't a token", 'without its signature', async a => `${(await a.token()).split('.').slice(0, 2).join('.')}.`],
  ["it isn't a token", 'the same field twice', (a, d) => a.token(SAM, PHONE, { text: JSON.stringify({ iss: a.iss, aud: a.app, exp: d.t / 1000 + 600, iat: d.t / 1000, nonce: nonceOf(Buffer.from(PHONE.key, 'base64url')), sub: PRIYA }).replace('"sub"', `"sub":"${SAM}","sub"`) })],
  ["it isn't a token", 'the same field twice, once in disguise', (a, d) => a.token(SAM, PHONE, { text: JSON.stringify({ iss: a.iss, aud: a.app, exp: d.t / 1000 + 600, iat: d.t / 1000, nonce: nonceOf(Buffer.from(PHONE.key, 'base64url')), sub: PRIYA }).replace('"sub"', `"s\\u0075b":"${SAM}","sub"`) })],
  ["it isn't a token", 'a list', a => a.token(SAM, PHONE, { text: '[]' })],
  ["it isn't a token", 'nine kilobytes', a => a.token(SAM, PHONE, { claims: { more: 'x'.repeat(9000) } })],
  ["it isn't a token", 'written another way', async a => { const [head, said, sig] = (await a.token()).split('.'); return `${head}=.${said}.${sig}`; }],
];

/** What somebody could type where an address goes, to get past a limit, into the head of a message, or to somebody else as well. */
export const HOSTILE = ['', ' ', 'sam', '@mail.example', 'sam@', 'sam@mail', 'sam@@mail.example', 'sam@mail..example', 'sam@.example', '.sam@mail.example', 'sam.@mail.example', 's..am@mail.example', 'sam@-mail.example', 'sam@mail-.example', 'sam@mail.e', 'sam@127.0.0.1', 'sam@[127.0.0.1]', 'sam@Mail.example', ' sam@mail.example', 'sam@mail.example ', 'sam@mail.example\n', 'sam@mail.example\r\nBcc: priya@mail.example', 'sam@mail.example%0d%0aBcc:priya@mail.example', 'sam\r\n@mail.example', 'sam@mail.example,priya@mail.example', 'sam@mail.example;priya@mail.example', 'sam@mail.example priya@mail.example', 'Sam <sam@mail.example>', '<sam@mail.example>', '"sam"@mail.example', '"sam@mail.example"@mail.example', 'sam(hi)@mail.example', 'sam\\@mail.example', 'sam@m\u0430il.example', 's\u00e1m@mail.example', 'sam\u200b@mail.example', 'sam\u0000@mail.example', `${'s'.repeat(65)}@mail.example`, `sam@${'m'.repeat(64)}.example`, `sam@${'mail.'.repeat(50)}example`, 'mailto:sam@mail.example', 'sam@mail.example/x', 'sam@mail.example?bcc=priya@mail.example'];

export const CASES = {
  "two phones of one person have one week, and so have their tables": async (storage, again) => {
    const d = await signedDesk(storage); assert.deepEqual(await d.me(PHONE, 'how'), { is: 'out' }); assert.deepEqual(await d.join(PHONE), { is: 'in', devices: 1, cents: 0 }); assert.deepEqual(await d.join(PAD), { is: 'in', devices: 2, cents: 0 });
    assert.equal(await d.buy(PHONE, 2500), true); assert.equal(await d.buy(PAD, 1500), true, '$25 and $15 are $40'); for (const pen of [PHONE, PAD]) { assert.equal(await d.buy(pen, 1), 'r3-own-week', 'and one cent more is too much for either'); assert.deepEqual(await d.me(pen, 'how'), { is: 'in', devices: 2, cents: 4000 }); }
    assert.equal(await d.buy(THIRD, 2500), true, 'somebody else has a week of their own'); d.t += 7 * DAY + 1; assert.equal(await d.buy(PAD, 2500), true, 'a week later it is free again'); assert.deepEqual(await d.me(PHONE, 'how'), { is: 'in', devices: 2, cents: 2500 });
    // Their own lower limit, too, on whichever phone it was set.
    { const d = await signedDesk(again()); await d.join(PHONE); await d.join(PAD); assert.equal(await d.buy(PHONE, 1000, { week: 1500 }), true); assert.equal(await d.buy(PAD, 501, { week: 1500 }), 'r3-own-week'); assert.equal(await d.buy(PAD, 500, { week: 1500 }), true); }
    { const d = await signedDesk(again()); await d.join(PHONE); await d.join(PAD); for (const pen of [PHONE, PAD, PHONE]) assert.equal(await d.sit(pen), true); assert.equal(await d.sit(PAD), 'r3-few-bookings', 'three tables a day, for both together'); assert.equal(await d.sit(THIRD), true); }
    // Without an account it's as it was: each phone is on its own.
    { const d = desk(again()), buy = async (pen, cents) => { const { asked } = await d.order({ pen, cents }); return d.ask('open', asked).ok; }; for (const pen of [PHONE, PAD]) assert.deepEqual([await buy(pen, 2500), await buy(pen, 1500), await buy(pen, 1)], [true, true, false]); assert.deepEqual(d.rows('SELECT * FROM people'), []); }
  },
  'the rules hear the same purse from both, and nobody hears why': async storage => {
    const d = await signedDesk(storage), as = async pen => { const { say } = await d.order({ pen }); let told; await d.desk.handle(say, async () => { told = d.ask('about', { trip: say.trip }); }); return told; }, before = [(await as(PHONE)).as, (await as(PAD)).as]; assert.notEqual(before[0], before[1]); for (const print of before) assert.match(print, /^[\w-]{43}$/);
    await d.join(PHONE); await d.join(PAD); const [one, two] = [await as(PHONE), await as(PAD)]; assert.equal(one.as, two.as); assert.deepEqual([one.week, two.week], [0, 0]); assert.match(one.as, /^[\w-]{43}$/); assert.ok(!before.includes(one.as)); assert.deepEqual(Object.keys(one).sort(), ['as', 'book', 'order', 'tills', 'week', 'yeses']); assert.ok(!JSON.stringify(d.people()).includes(one.as), "and it isn't the number that's kept");
    await d.me(PAD, 'out'); assert.deepEqual([(await as(PHONE)).as, (await as(PAD)).as], [one.as, before[1]]); await d.me(PHONE, 'gone'); assert.equal((await as(PHONE)).as, before[0]); assert.deepEqual(d.ask('about', { trip: 'nobody asks about it' }), { ok: false });
  },
  'a token counts only when all of it is right': async (_, again) => {
    for (const [why, name, make] of WRONG) {
      const d = await signedDesk(again()), token = await make(d.apple, d), wrote = () => JSON.stringify(['people', 'came', 'attempts'].map(t => d.rows(`SELECT * FROM ${t}`))); assert.deepEqual(await d.me(PHONE, 'in', token), { is: 'refused' }, name); assert.deepEqual([d.people(), d.rows('SELECT * FROM came')], [[], []], name);
      const [{ what, rule, input }, ...more] = d.log(); assert.deepEqual([what, rule, input, more], ['Signing in', 'account-not-apple', JSON.stringify({ why }), []], name); for (const part of [token, ...token.split('.').filter(p => p.length > 20), SAM, PRIYA]) assert.ok(!wrote().includes(part), `${name}: nothing of it is written down`);
      assert.deepEqual(await d.join(), { is: 'in', devices: 1, cents: 0 }, `${name}: and a right one still counts`);
    }
    // At the very edge of each it's still right.
    for (const claims of [d => ({ iat: (d.t - OLD) / 1000 }), d => ({ iat: (d.t + AHEAD) / 1000 }), d => ({ exp: d.t / 1000 + 1 }), () => ({ sub: '1'.repeat(255) }), () => ({ email_verified: 'true', events: { deep: { iss: 'x', aud: ['y'] } } })]) { const d = await signedDesk(again()); assert.equal((await d.me(PHONE, 'in', await d.apple.token(SAM, PHONE, { claims: claims(d) }))).is, 'in', String(claims)); }
    { const d = await signedDesk(again()), token = await d.apple.token(SAM, PHONE, { claims: { more: 'x'.repeat(LONGEST) } }); assert.ok(token.length > LONGEST); assert.deepEqual(await d.me(PHONE, 'in', token), { is: 'refused' }); assert.equal(d.apple.asked.length, 0, 'and for nonsense nobody asks Apple anything'); }
  },
  "somebody who overheard it can't do anything with it": async (storage, again) => {
    const d = await signedDesk(storage), token = await d.apple.token(SAM, PHONE), good = me(PHONE, 'in', d.t, token); assert.equal(await d.desk.me({ ...good, key: PAD.key }), null, "with another key beside it, it isn't signed"); assert.deepEqual(await d.me(PAD, 'in', token), { is: 'refused' }, 'and signed by another phone it is for the wrong key'); assert.deepEqual(d.people(), []);
    assert.equal((await d.desk.me(good)).is, 'in'); d.t += 1000; await d.me(PHONE, 'out'); assert.deepEqual(await d.desk.me(good), { is: 'out' }, 'the same words again do nothing'); assert.deepEqual(await d.me(PHONE, 'in', token), { is: 'refused' }, "and Apple's word counts once"); assert.deepEqual(d.people(), []);
    // Signing out and deleting, said again after somebody signed in once more.
    { const d = await signedDesk(again()); await d.join(); for (const what of ['out', 'gone']) { d.t += 1000; const said = me(PHONE, what, d.t); assert.deepEqual(await d.desk.me(said), { is: 'out' }); d.t += 1000; assert.equal((await d.join()).is, 'in'); assert.equal((await d.desk.me(said)).is, 'in', what); d.t += EARLY; assert.equal(await d.desk.me(said), null, `${what}: and later it says nothing at all`); assert.equal((await d.me(PHONE, 'how')).is, 'in'); } }
    // The clocks may differ by two minutes, and no more.
    { const d = await signedDesk(again()); for (const [off, is] of [[-EARLY, 'out'], [EARLY, 'out'], [-EARLY - 1000, undefined], [EARLY + 1000, undefined]]) assert.equal((await d.desk.me(me(PHONE, 'how', d.t + off)))?.is, is, String(off)); assert.deepEqual(d.logged(), ['account-not-signed', 'account-not-signed']); }
  },
  "what's said about an account is never a yes, and a yes says nothing about one": async storage => {
    const d = await signedDesk(storage), said = await Promise.all(['in', 'out', 'gone', 'how'].map(async what => me(PHONE, what, d.t, what === 'in' ? await d.apple.token() : undefined))); for (const { say } of said) assert.equal(readYes(say), null, say);
    const { say, asked } = await d.order(); for (const { say: text, key, sig } of said) { await d.say({ ...say, trip: asked.trip, yes: { say: text, key, sig } }); assert.equal(d.rows('SELECT * FROM yeses').length, 1, 'only the real one is there'); } assert.equal(await d.desk.me({ v: 1, do: 'me', ...say.yes }), null); assert.equal(await d.desk.me({ v: 1, do: 'me', ...say.yes, token: await d.apple.token() }), null);
    // Nor is anything that says a little more, less or something else, though that phone signed it.
    const at = iso(d.t); for (const text of [write({ at, me: 'in', v: 1, purse: PAD.purse }), write({ at, me: 'how', to: 'order', v: 1 }), write({ at, me: 'all', v: 1 }), write({ at, me: 'how', v: 2 }), write({ me: 'how', v: 1 }), write({ at: 'now', me: 'how', v: 1 }), `{"at":"${at}","me":"how","me":"gone","v":1}`, `{ "at":"${at}","me":"how","v":1}`, `{"v":1,"me":"how","at":"${at}"}`, 'null', '[]', 'how']) assert.equal(await d.desk.me({ v: 1, do: 'me', ...PHONE.sign(text) }), null, text);
    assert.deepEqual(d.people(), []);
  },
  "nobody can say or ask anything about somebody else's": async storage => {
    const d = await signedDesk(storage); await d.join(PHONE, SAM); await d.join(PAD, PRIYA); await d.buy(PAD, 1200); assert.deepEqual(await d.me(PHONE, 'how'), { is: 'in', devices: 1, cents: 0 }, 'it only hears of its own'); await d.me(PHONE, 'gone'); assert.deepEqual(await d.me(PAD, 'how'), { is: 'in', devices: 1, cents: 1200 }, 'and only ends its own'); assert.deepEqual(await d.me(THIRD, 'gone'), { is: 'out' }); assert.equal((await d.me(PAD, 'how')).is, 'in');
    const { say } = me(PAD, 'gone', d.t), { sig } = me(PAD, 'how', d.t), none = [{ ...me(PHONE, 'gone', d.t), key: PAD.key }, { v: 1, do: 'me', say, key: PAD.key, sig }, { v: 1, do: 'me', say, key: PAD.key, sig: 'A'.repeat(86) }, { v: 1, do: 'me', say, key: PAD.key, sig: '' }, { v: 1, do: 'me', say, key: '', sig }, { v: 1, do: 'me' }, { ...me(PAD, 'how', d.t), token: await d.apple.token(PRIYA, PAD) }, me(PAD, 'in', d.t)];
    for (const one of none) assert.equal(await d.desk.me(one), null, JSON.stringify(one)); assert.equal((await d.me(PAD, 'how')).is, 'in'); assert.deepEqual(d.logged(), none.map(() => 'account-not-signed'), 'and every one of them is in the log');
  },
  'signing out is for one phone, and gives nobody any more than a phone that never signed in': async storage => {
    const d = await signedDesk(storage); assert.equal(await d.buy(PAD, 2000), true, 'before it signed in'); await d.join(PHONE); assert.deepEqual(await d.join(PAD), { is: 'in', devices: 2, cents: 2000 }, 'what it spent before comes along'); assert.equal(await d.buy(PHONE, 1000), true); assert.equal(await d.buy(PAD, 1000), true); assert.equal(await d.buy(PAD, 1), 'r3-own-week');
    assert.deepEqual(await d.me(PAD, 'out'), { is: 'out' }); assert.equal((await d.me(PHONE, 'how')).devices, 1, 'the other one stays'); assert.equal(await d.buy(PAD, 1001), 'r3-own-week', 'what this one spent is still counted for it, whenever that was'); assert.equal(await d.buy(PAD, 1000), true); assert.equal(await d.buy(PAD, 1), 'r3-own-week'); d.t += 1000;
    assert.deepEqual(await d.join(PAD), { is: 'in', devices: 2, cents: 5000 }, 'and it comes along again'); assert.equal(await d.buy(PHONE, 1), 'r3-own-week', 'so now neither can spend anything'); d.t += 1000;
    // Coming in as somebody else is the same as leaving and coming in.
    assert.deepEqual(await d.join(PAD, PRIYA), { is: 'in', devices: 1, cents: 4000 }); assert.equal(await d.buy(PAD, 1), 'r3-own-week'); assert.equal((await d.me(PHONE, 'how')).cents, 1000);
  },
  'deleted is deleted: nothing says any more that they belonged together, or whose they were': async storage => {
    const d = await signedDesk(storage); await d.join(PHONE); await d.join(PAD); await d.join(THIRD, PRIYA); await d.buy(PHONE, 1000); const [{ person }] = d.people().filter(p => d.people().filter(o => o.person === p.person).length === 2), dump = () => JSON.stringify(d.rows("SELECT name FROM sqlite_master WHERE type = 'table'").map(({ name }) => d.rows(`SELECT * FROM ${name}`))); assert.ok(dump().includes(person));
    assert.deepEqual(await d.me(PAD, 'gone'), { is: 'out' }); assert.ok(!dump().includes(person)); assert.equal(d.people().length, 1, "and somebody else's is still there"); assert.deepEqual(await d.me(PHONE, 'how'), { is: 'out' }, 'the other one hears it the next time it looks'); assert.equal(await d.buy(PHONE, 3001), 'r3-order-cap'); assert.equal(await d.buy(PHONE, 2500), true); assert.equal(await d.buy(PHONE, 501), 'r3-own-week', 'what it spent is still counted for it');
  },
  'deleting an account ends it at Apple too, and nobody keeps what that took': async storage => {
    const d = await signedDesk(storage, { ends: true }); assert.deepEqual(await d.join(), { is: 'in', devices: 1, cents: 0, ends: true }, 'a phone hears that it can'); await d.join(PAD); await d.join(THIRD, PRIYA); assert.equal((await d.me(PHONE, 'how')).ends, true); const code = d.apple.code();
    assert.deepEqual(await d.delete(PHONE, code), { is: 'out', ended: true }); assert.deepEqual(d.apple.over, [SAM]); assert.deepEqual(d.apple.ends.map(e => e.url), ['https://appleid.apple.com/auth/token', 'https://appleid.apple.com/auth/revoke']); assert.equal(d.people().length, 1, "and somebody else's is still there"); assert.deepEqual(d.logged(), []);
    // The same words again only say how it stands. Whoever signs out ends nothing at Apple, and neither does somebody who isn't signed in.
    assert.deepEqual(await d.delete(PHONE, code), { is: 'out' }); await d.me(THIRD, 'out'); d.t += 1000; assert.deepEqual(await d.delete(PHONE), { is: 'out' }); assert.equal(d.apple.ends.length, 2); await d.join(); d.t += 1000; assert.deepEqual(await d.me(PHONE, 'gone'), { is: 'out' }, 'an app that knows nothing of codes hears what it always did'); assert.equal(d.apple.ends.length, 2);
    for (const what of ['in', 'out', 'how']) assert.equal(await d.desk.me(me(PHONE, what, d.t, what === 'in' ? await d.apple.token() : undefined, d.apple.code())), null, `nobody needs one for ${what}`);
    const kept = JSON.stringify([d.rows("SELECT name FROM sqlite_master WHERE type = 'table'").flatMap(({ name }) => d.rows(`SELECT * FROM ${name}`)), d.log()]); for (const it of [code, 'fresh', 'access', SAM, b64(SAM), ...d.apple.ends.map(e => e.said.client_secret)]) assert.ok(!kept.includes(it), it);
  },
  "whatever Apple says to that, here it's gone, and the app hears that it isn't over there": async (_, again) => {
    const NOT = {
      'the code was used before': [SWAP, () => Response.json({ error: 'invalid_grant' }, { status: 400 }), "Apple doesn't know the code, or it was used before"], "it doesn't know our key": [SWAP, () => Response.json({ error: 'invalid_client' }, { status: 400 }), "Apple doesn't take our key for that"], 'a reason nobody has heard of': [SWAP, ({ code }) => Response.json({ error: code }, { status: 400 }), 'Apple said no'], 'one that every object has': [SWAP, () => Response.json({ error: 'constructor' }, { status: 400 }), 'Apple said no'],
      'no line': [SWAP, () => { throw new Error('no line'); }, "Apple didn't answer"], 'an error': [SWAP, () => new Response('<h1>Maintenance</h1>', { status: 503 }), 'Apple said no'], 'somewhere else': [SWAP, () => new Response(null, { status: 302, headers: { location: 'https://keys.example/' } }), 'Apple said no'], 'a page': [SWAP, () => new Response('<h1>Hello</h1>'), 'Apple said something else'], 'far too much': [SWAP, () => new Response('x'.repeat(70_000)), "Apple didn't answer"], 'no token': [SWAP, () => Response.json({ id_token: 'a.b.c' }), 'Apple said something else'],
      'no when it ends': [REVOKE, () => Response.json({ error: 'invalid_client' }, { status: 400 }), "Apple doesn't take our key for that"], 'no line when it ends': [REVOKE, () => { throw new Error('no line'); }, "Apple didn't answer"],
    };
    for (const [name, [where, says, why]] of Object.entries(NOT)) {
      const d = await signedDesk(again(), { ends: true }); await d.join(); d.apple.not[where] = says; const code = d.apple.code(); assert.deepEqual(await d.delete(PHONE, code), { is: 'out', ended: false }, name); assert.deepEqual([d.people(), d.apple.over], [[], []], name);
      const [{ what, rule, input }, ...more] = d.log(); assert.deepEqual([what, rule, input, more], ['Deleting an account', 'account-not-ended', JSON.stringify({ why }), []], name);
    }
    // One that Apple made for somebody else ends nobody's, and one that's too old is as good as none.
    { const d = await signedDesk(again(), { ends: true }); await d.join(); assert.deepEqual(await d.delete(PHONE, d.apple.code(PRIYA)), { is: 'out', ended: false }); assert.deepEqual([d.apple.over, d.log()[0].input], [[], JSON.stringify({ why: "it's another person's" })]); await d.join(PAD); const old = d.apple.code(); d.t += 5 * MINUTE + 1000; assert.equal((await d.delete(PAD, old)).ended, false); }
    // Without the whole key nobody is asked, and it's gone here all the same.
    const { key, id, team } = (await createStandIn()).sign; for (const ends of [false, { key, id }, { key, team }, { id, team }, { key: ' ', id, team }, { key, id: 'mine', team }, { key, id, team: 'ours' }]) { const d = await signedDesk(again(), { ends }); assert.deepEqual(await d.join(), { is: 'in', devices: 1, cents: 0 }, 'and no phone hears that it could'); assert.deepEqual(await d.delete(), { is: 'out' }); assert.deepEqual([d.people(), d.apple.ends, d.logged()], [[], [], []]); }
    { const d = await signedDesk(again(), { ends: { key: 'nonsense', id, team } }); await d.join(); assert.deepEqual(await d.delete(), { is: 'out', ended: false }, "a key that isn't one is found out here, and still nothing is left"); assert.deepEqual([d.people(), d.apple.ends], [[], []]); }
  },
  "Apple's keys come from one place, and rarely": async (storage, again) => {
    const d = await signedDesk(storage), asked = () => d.apple.asked.length; await d.join(PHONE); await d.join(PAD); assert.equal(asked(), 1, 'once for everybody'); const [{ url, method = 'GET', redirect, signal, body, headers }] = d.apple.asked; assert.deepEqual([url, method, redirect, body], [KEYS, 'GET', 'manual', undefined]); assert.ok(signal instanceof AbortSignal); assert.deepEqual(Object.keys(headers).sort(), ['accept', 'user-agent']); assert.equal(KEYS, 'https://appleid.apple.com/auth/keys');
    d.t += STAY - 1000; await d.join(THIRD, PRIYA); assert.equal(asked(), 1); d.desk = d.again(); await d.me(THIRD, 'out'); d.t += 1000; await d.join(THIRD, PRIYA); assert.equal(asked(), 2, "a day later it's asked again, and starting again in between forgets nothing");
    // Many at once wait for one answer.
    { const d = await signedDesk(again()), pens = Array.from({ length: 8 }, (_, n) => createPen(`phone ${n}`)), tokens = await Promise.all(pens.map((pen, n) => d.apple.token(`somebody.${n}`, pen))); assert.deepEqual(new Set((await Promise.all(pens.map((pen, n) => d.me(pen, 'in', tokens[n])))).map(r => r.is)), new Set(['in'])); assert.equal(d.apple.asked.length, 1); }
    // Apple signs with another key from now on. Whoever makes a number up finds that out at most every ten minutes.
    { const d = await signedDesk(again()), asked = () => d.apple.asked.length, foreign = async () => d.me(PAD, 'in', await d.apple.token(SAM, PAD, { by: 'foreign' })); await d.join(PHONE); d.t += AGAIN - 1000; for (let n = 0; n < 5; n++) assert.deepEqual(await foreign(), { is: 'refused' }); assert.equal(asked(), 1); d.t += 1000; for (let n = 0; n < 5; n++) assert.deepEqual(await foreign(), { is: 'refused' }); assert.equal(asked(), 2);
      d.apple.keys.push(await d.apple.jwk('next')); const next = async () => (await d.me(PAD, 'in', await d.apple.token(SAM, PAD, { by: 'next' }))).is; assert.equal(await next(), 'refused'); d.t += AGAIN; assert.equal(await next(), 'in'); assert.equal(asked(), 3); }
  },
  "when Apple doesn't answer, the last keys do for a week, and whoever is signed in stays so": async (_, again) => {
    const NOTHING = { 'out of reach': async () => { throw new Error('no line'); }, 'an error': () => new Response('{"keys":[]}', { status: 503 }), 'somewhere else': () => new Response(null, { status: 302, headers: { location: 'https://keys.example/' } }), 'a page': () => new Response('<h1>Maintenance</h1>'), 'no keys': () => Response.json({ keys: [] }), 'something else': () => Response.json([]), 'keys that sign another way': async a => Response.json({ keys: [{ ...await a.jwk('first'), alg: 'RS512' }, { ...await a.jwk('first'), use: 'enc' }, { kty: 'EC', kid: 'first', crv: 'P-256', x: 'AA', y: 'AA' }] }), 'far too much': async a => Response.json({ keys: [await a.jwk('first')], more: 'x'.repeat(70_000) }) };
    for (const [name, nothing] of Object.entries(NOTHING)) {
      const d = await signedDesk(again()), right = d.apple.on; d.apple.on = () => nothing(d.apple); assert.deepEqual(await d.join(), { is: 'unsure' }, name); assert.deepEqual(d.logged(), ['account-no-keys'], name); assert.deepEqual(d.people(), []); d.apple.on = right; assert.equal((await d.join()).is, 'in', `${name}: and the next one asks again`);
      d.apple.on = () => nothing(d.apple); d.t += LAST - 1000; assert.equal((await d.join(PAD)).is, 'in', `${name}: a week long the last ones do`); d.t += 1000; assert.deepEqual(await d.join(THIRD), { is: 'unsure' }, name); assert.deepEqual(await d.me(PHONE, 'how'), { is: 'in', devices: 2, cents: 0 }, `${name}: whoever is in stays in`); assert.equal(await d.buy(PHONE), true, name);
    }
    // One it can't know yet isn't refused while nobody can ask.
    { const d = await signedDesk(again()); await d.join(); d.apple.on = NOTHING['out of reach']; d.t += AGAIN; assert.deepEqual(await d.me(PAD, 'in', await d.apple.token(SAM, PAD, { by: 'next' })), { is: 'unsure' }); }
    const d = await signedDesk(again(), { accounts: {} }); assert.deepEqual(await d.join(), { is: 'closed' }, 'and where nobody set it up, nobody can sign in'); assert.deepEqual(await d.me(PHONE, 'how'), { is: 'closed' }, 'which a phone hears before it asks Apple for anything'); for (const what of ['out', 'gone']) assert.deepEqual(await d.me(PHONE, what), { is: 'out' }, 'but whoever wants to be out of it is'); assert.equal(await d.buy(), true);
    // Whoever signed in while it was open stays so when it's closed.
    { const storage = again(), d = await signedDesk(storage); await d.join(); const later = desk(storage, { accounts: {} }); later.t = d.t; assert.deepEqual(await later.desk.me(me(PHONE, 'how', d.t)), { is: 'in', devices: 1, cents: 0 }); assert.deepEqual(await later.desk.me(me(PAD, 'how', d.t)), { is: 'closed' }); }
  },
  'ten phones for one person, and the one nobody has heard from for longest makes room': async storage => {
    const d = await signedDesk(storage), pens = Array.from({ length: MOST.devices + 1 }, (_, n) => createPen(`phone ${n}`)); for (const pen of pens.slice(0, MOST.devices)) { assert.equal((await d.join(pen)).is, 'in'); d.t += DAY; } assert.equal((await d.me(pens[0], 'how')).devices, 10, 'the first one looks once more, and then the second has been quiet for longest');
    assert.deepEqual(await d.join(pens[10]), { is: 'in', devices: 10, cents: 0 }); const is = []; for (const pen of pens) is.push((await d.me(pen, 'how')).is); assert.deepEqual(is, pens.map((_, n) => n === 1 ? 'out' : 'in')); assert.equal(MOST.devices, 10); assert.deepEqual(d.logged(), []);
  },
  'a thousand new ones a day, and no more, however they come and go': async storage => {
    const d = await signedDesk(storage); await d.join(PHONE); d.rows(`UPDATE came SET n = ${MOST.fresh - 2}`); assert.equal((await d.join(PAD)).is, 'in'); d.t += 1000; await d.me(PAD, 'out'); assert.equal((await d.join(PAD)).is, 'in', 'coming back counts again'); assert.deepEqual(await d.join(THIRD, PRIYA), { is: 'enough' }); assert.deepEqual(d.logged(), ['account-too-many']); assert.equal((await d.join(PHONE)).is, 'in', "one that's there already is no new one"); assert.equal(d.people().length, 2);
    d.t += DAY; assert.equal((await d.join(THIRD, PRIYA)).is, 'in', 'and the next day there is room again'); assert.equal(MOST.fresh, 1000);
  },
  'half a year without a word from it, and a phone is nobody\'s any more': async storage => {
    const d = await signedDesk(storage), day = Math.floor(NOON / DAY); await d.join(PHONE); await d.join(PAD); d.t += 100 * DAY; assert.equal((await d.me(PAD, 'how')).devices, 2); d.t += (LASTS - 101) * DAY; assert.equal(LASTS, 180); assert.equal(d.people().length, 2);
    const next = await d.desk.wake(); assert.ok(next <= (day + LASTS) * DAY, 'somebody looks when its day has come'); d.t = (day + LASTS) * DAY; await d.desk.wake(); assert.equal(d.people().length, 1, 'by itself, whether or not anybody asks'); assert.deepEqual(await d.me(PHONE, 'how'), { is: 'out' }); assert.equal((await d.me(PAD, 'how')).devices, 1); assert.deepEqual(d.people().map(p => [p.since, p.seen]), [[day, day + LASTS]], 'days, and nothing finer');
    // Its time is up to the day, whether or not somebody has cleaned up yet.
    await d.join(PHONE); assert.equal(await d.buy(PHONE, 2500), true); assert.equal(await d.buy(PAD, 1500), true); for (const pen of [PHONE, PAD]) assert.equal(await d.buy(pen, 1), 'r3-own-week'); d.rows(`UPDATE people SET seen = ${Math.floor(d.t / DAY) - LASTS} WHERE since = ${day}`); assert.equal(d.people().length, 2); assert.deepEqual([await d.buy(PHONE, 1500), await d.buy(PAD, 2500)], [true, true], 'so neither of them counts for the other any more');
    await d.desk.wake(); assert.equal(d.people().length, 1); d.t += LASTS * DAY; await d.desk.wake(); assert.deepEqual([d.people(), d.rows('SELECT * FROM came')], [[], []]);
  },
  "nothing that's kept, answered or logged says who somebody is": async storage => {
    const d = await signedDesk(storage), told = [], name = 'Zebra Quist', tokens = [], hear = async (...a) => { const said = await d.me(...a); told.push(said); d.t += MINUTE; return said; }, join = async (pen, sub, claims) => { const token = await d.apple.token(sub, pen, { claims: { email: 'zebra@somewhere.example', given_name: name, ...claims } }); tokens.push(token); return hear(pen, 'in', token); };
    await join(PHONE, SAM); await join(PAD, SAM); await join(THIRD, PRIYA); await join(PHONE, SAM, { aud: 'app.somebody.else' }); await join(PHONE, SAM, { nonce: name }); await d.buy(PHONE); await d.buy(PAD, 2501); await hear(PAD, 'how'); await hear(PAD, 'out'); d.apple.on = async () => { throw new Error(SAM); }; await hear(PAD, 'in', await d.apple.token(SAM, PAD, { by: 'next' })); await d.desk.me({ ...me(PAD, 'in', d.t, tokens[0]), key: PHONE.key }); await hear(THIRD, 'gone'); await d.desk.wake();
    const kept = d.rows("SELECT name FROM sqlite_master WHERE type = 'table'").flatMap(({ name }) => d.rows(`SELECT * FROM ${name}`)), all = JSON.stringify([kept, told, d.desk.read({ since: 0 })]).toLowerCase(); assert.ok(d.people().length === 1 && d.logged().length >= 4, 'something of each kind is there to look at');
    const secrets = [SAM, PRIYA, 'zebra', 'quist', KEY, SECRET, PHONE.purse, PAD.purse, THIRD.purse, PHONE.key, PAD.key, nonceOf(Buffer.from(PHONE.key, 'base64url')), ...tokens, ...tokens.flatMap(t => t.split('.'))]; for (const s of secrets) for (const form of [s, Buffer.from(s).toString('base64url'), Buffer.from(s).toString('hex')]) assert.ok(!all.includes(form.toLowerCase()), s.slice(0, 60));
    // Scrambled with the app's own key it would still be known to whoever has a copy of the app. So it's another one's, and another word's.
    const [{ person }] = d.people(); for (const key of [KEY, SECRET]) for (const text of [SAM, `detour runner 1 people${SAM}`]) assert.notEqual(person, createHmac('sha256', Buffer.from(key, 'base64url')).update(text).digest('base64url')); assert.ok(told.every(t => Object.keys(t).every(k => ['is', 'devices', 'cents'].includes(k))));
  },
  'every other way in is held to the same': async (_, again) => {
    for (const way of ['google', 'facebook']) {
      for (const [why, name, make] of WRONG) {
        const d = await signedDesk(again(), { ways: [way] }), it = d[way], says = why.replaceAll('Apple', it.name), token = await make(it, d); assert.deepEqual(await d.through(way, PHONE, SAM, token), { is: 'refused' }, `${way}: ${name}`); assert.deepEqual([d.people(), d.rows('SELECT * FROM came')], [[], []], name);
        const [{ what, rule, input }, ...more] = d.log(); assert.deepEqual([what, rule, input, more], ['Signing in', 'account-not-them', JSON.stringify({ why: says }), []], `${way}: ${name}`); assert.deepEqual(await d.through(way), { is: 'in', devices: 1, cents: 0 }, `${way}, ${name}: and a right one still counts`);
      }
      // One counts for whoever made it, and for nobody else, however right it is there.
      const d = await signedDesk(again(), { ways: ['google', 'facebook'] }), other = way === 'google' ? 'facebook' : 'google', good = await d[way].token(SAM, PHONE); for (const [says, token] of [[other, good], [way, await d.apple.token(SAM, PHONE)], [way, await d[other].token(SAM, PHONE)]]) assert.deepEqual(await d.through(says, PHONE, SAM, token), { is: 'refused' }, `${says} is shown somebody else's`); assert.deepEqual(await d.me(PHONE, 'in', good), { is: 'refused' }, 'and so is Apple'); assert.deepEqual(d.people(), []); assert.deepEqual([d.apple, d.google, d.facebook].map(one => one.asked.length), [0, 0, 0], 'and nobody had to be asked for that');
      // Overheard it's worth nothing: not to another phone, and not a second time.
      assert.deepEqual(await d.through(way, PAD, SAM, good), { is: 'refused' }); assert.equal((await d.through(way, PHONE, SAM, good)).is, 'in'); assert.deepEqual(d[way].asked.map(a => [a.url, a.redirect]), [[MAKERS[way].keys, 'manual']], 'its keys come from one place'); d.t += 1000; await d.me(PHONE, 'out'); assert.deepEqual(await d.through(way, PHONE, SAM, good), { is: 'refused' }, 'it counts once'); assert.deepEqual(d.people(), []);
      // Each has its own keys and its own address for them. So the keys of one are never taken for another's, and everybody is asked once, however many of them are.
      { const d = await signedDesk(again(), { ways: ['google', 'facebook'] }), WHERE = { apple: 'https://appleid.apple.com/auth/keys', google: 'https://www.googleapis.com/oauth2/v3/certs', facebook: 'https://www.facebook.com/.well-known/oauth/openid/jwks/' }; for (const pen of [PHONE, PAD]) for (const it of [way, other, 'apple']) { assert.equal((await d.through(it, pen)).is, 'in', it); d.t += 1000; } for (const [it, at] of Object.entries(WHERE)) assert.deepEqual(d[it].asked.map(a => a.url), [at], it); }
      // Whoever doesn't answer keeps nobody out who comes another way.
      { const d = await signedDesk(again(), { ways: [way] }); d[way].on = () => { throw new Error('no line'); }; assert.deepEqual(await d.through(way), { is: 'unsure' }); assert.deepEqual(d.log().map(l => [l.rule, l.input]), [['account-no-keys', JSON.stringify({ why: `${d[way].name} didn't answer` })]]); assert.equal((await d.join()).is, 'in'); }
    }
    // Google writes its own name in two ways.
    { const d = await signedDesk(again(), { ways: ['google'] }); assert.equal((await d.through('google', PHONE, SAM, await d.google.token(SAM, PHONE, { claims: { iss: 'accounts.google.com' } }))).is, 'in'); }
  },
  'only the ways that are set up are there, and an older phone and an older server get along with that': async (_, again) => {
    const WAYS = ['google', 'facebook', 'email'], all = Array.from({ length: 8 }, (_, n) => WAYS.filter((_, bit) => n >> bit & 1));
    for (const ways of all) {
      const d = await signedDesk(again(), { ways }), { ways: said } = d.desk.ways(); assert.deepEqual(said, { apple: true, ...(ways.includes('google') && { google: NUMBERS.google }), ...(ways.includes('facebook') && { facebook: NUMBERS.facebook }), ...(ways.includes('email') && { email: true }) });
      for (const way of WAYS.filter(way => !ways.includes(way))) assert.deepEqual(way === 'email' ? [await d.mail(), await d.types('123456')] : [await d.through(way)], way === 'email' ? [{ is: 'closed' }, { is: 'closed' }] : [{ is: 'closed' }], `${way} isn't there`); for (const way of ways) assert.equal((await d.through(way)).is, 'in', way); assert.equal((await d.join()).is, 'in', 'and Apple always is');
    }
    // A number that isn't one is none, and without a key of the owner's nobody signs in at all.
    for (const [google, facebook] of [['mine', 'mine'], [`${NUMBERS.google}.example`, '12345678901234567890123'], [`https://${NUMBERS.google}`, '123 456'], [undefined, null]]) assert.deepEqual(desk(again(), { accounts: { secret: SECRET, send: async () => {}, google, facebook } }).desk.ways(), { ways: { apple: true } }, String(google));
    { const d = desk(again(), { accounts: { send: async () => {}, ...NUMBERS, mail: async () => {} } }); assert.deepEqual(d.desk.ways(), { ways: {} }); assert.deepEqual(await d.desk.me(me(PHONE, 'how', d.t)), { is: 'closed' }); }
    // What isn't one of the ways, or isn't written the one way there is, says nothing.
    const d = await signedDesk(again(), { ways: WAYS }), at = iso(d.t), token = await d.google.token(SAM, PHONE), says = (more, beside) => d.desk.me({ v: 1, do: 'me', ...PHONE.sign(JSON.stringify(Object.fromEntries(Object.entries({ at, me: 'in', v: 1, ...more }).sort(([a], [b]) => a < b ? -1 : 1)))), ...beside });
    for (const [more, beside] of [[{ through: 'apple' }, { token }], [{ through: 'constructor' }, { token }], [{ through: ['google'] }, { token }], [{ me: ['in'] }, { token }], [{ me: 'how', through: 'google' }], [{ through: 'google' }], [{ through: 'google', to: POST }, { token }], [{ through: 'google' }, { token, code: 'made-up.0.code' }], [{ through: 'email', to: POST, code: '123456' }, { token }], [{ through: 'email', to: POST }], [{ through: 'email', code: '123456' }], [{ through: 'email', to: POST, code: 123456 }], [{ through: 'email', to: POST, code: '12345' }], [{ through: 'email', to: POST, code: '1234567' }], [{ through: 'email', to: POST, code: '12345\n' }], [{ me: 'mail', to: POST }], [{ me: 'mail', lang: 'en' }], [{ me: 'mail', to: POST, lang: 'fr' }], [{ me: 'mail', to: [POST], lang: 'en' }], [{ me: 'mail', to: POST, lang: 'en', subject: 'Hello' }], [{ me: 'mail', to: POST, lang: 'en' }, { token }]]) assert.equal(await says(more, beside), null, JSON.stringify([more, Object.keys(beside ?? {})]));
    assert.deepEqual([d.post, d.people()], [[], []]);
  },
  'a code by email lets somebody in: once, for ten minutes, on the phone that asked, and with five tries': async (_, again) => {
    const one = () => signedDesk(again(), { ways: ['email'] }), wrongTo = code => String((Number(code) + 1) % 1e6).padStart(6, '0'); let d = await one();
    assert.deepEqual(await d.mail(), { is: 'sent' }); assert.deepEqual(Object.keys(d.post[0]).sort(), ['code', 'lang', 'to']); assert.deepEqual([d.post[0].to, d.post[0].lang], [POST, 'en']); assert.match(d.last(), /^\d{6}$/); assert.deepEqual(d.people(), [], 'asking for one makes nobody');
    d.t += 1000; assert.deepEqual(await d.types(d.last()), { is: 'in', devices: 1, cents: 0 }); d.t += 1000; assert.deepEqual(await d.types(d.last()), { is: 'over' }, 'it was used'); assert.deepEqual(d.logged(), ['account-not-code']); assert.equal((await d.me(PHONE, 'how')).is, 'in', 'and whoever is in stays in');
    // The very same words again, on their way twice, only say how it stands. They send nothing twice either.
    d = await one(); { const asks = me(PHONE, 'mail', d.t, undefined, undefined, { to: POST, lang: 'es' }); assert.deepEqual(await Promise.all([d.desk.me(asks), d.desk.me(asks), d.desk.me(asks)]), Array(3).fill({ is: 'sent' })); assert.equal(d.post.length, 1); const types = me(PHONE, 'in', d.t, undefined, undefined, { through: 'email', to: POST, code: d.last() }); assert.equal((await d.desk.me(types)).is, 'in'); d.t += 1000; await d.me(PHONE, 'out'); assert.deepEqual(await d.desk.me(types), { is: 'out' }); }
    // Another phone, another address, and somebody who only signs with their own key.
    d = await one(); await d.mail(); const code = d.last(); assert.deepEqual(await d.types(code, PAD), { is: 'over' }, 'another phone never asked'); assert.deepEqual(await d.types(code, PHONE, OTHER), { is: 'wrong' }, "it's for one address"); assert.equal(await d.desk.me({ ...me(PHONE, 'in', d.t, undefined, undefined, { through: 'email', to: POST, code }), key: PAD.key }), null); assert.deepEqual(d.people(), []); assert.equal((await d.types(code)).is, 'in');
    // Five tries. The fifth may still be the right one, and the sixth isn't.
    d = await one(); await d.mail(); for (let n = 0; n < TRIES - 1; n++) { d.t += 1000; assert.deepEqual(await d.types(wrongTo(d.last())), { is: 'wrong' }); } d.t += 1000; assert.equal((await d.types(d.last())).is, 'in'); assert.equal(TRIES, 5);
    d = await one(); await d.mail(); for (let n = 0; n < TRIES; n++) { d.t += 1000; assert.deepEqual(await d.types(wrongTo(d.last())), { is: n < TRIES - 1 ? 'wrong' : 'over' }); } assert.deepEqual(await d.types(d.last()), { is: 'over' }, 'the sixth is one too many, and even the right one'); assert.deepEqual(d.rows('SELECT * FROM codes'), []); assert.deepEqual(d.people(), []); assert.deepEqual(d.logged(), Array(TRIES + 1).fill('account-not-code'));
    // Ten minutes, to the second, and then it's gone by itself.
    for (const [after, is] of [[GOOD - 1000, 'in'], [GOOD, 'over']]) { d = await one(); await d.mail(); d.t += after; assert.equal((await d.types(d.last())).is, is, String(after)); } assert.equal(GOOD, 10 * MINUTE); d = await one(); await d.mail(); const next = await d.desk.wake(); assert.ok(next <= d.t + GOOD, 'somebody looks when it has run out'); d.t += GOOD; await d.desk.wake(); assert.deepEqual(d.rows('SELECT * FROM codes'), []);
    // A new one takes the place of the last, and starting again in between forgets neither the code nor its tries.
    d = await one(); await d.mail(); const old = d.last(); d.t += MINUTE; do { await d.mail(); d.t += 30 * MINUTE; } while (d.last() === old && d.post.length < 3); d.t -= 30 * MINUTE; assert.deepEqual(await d.types(old), { is: 'wrong' }); d.desk = d.again(); for (let n = 0; n < TRIES - 2; n++) assert.deepEqual(await d.types(old), { is: 'wrong' }); assert.deepEqual(await d.types(old), { is: 'over' });
    // They're as good as chance: every place has every digit, and no two in a row are alike.
    { const codes = []; for (let n = 0; n < 400; n++) { const d = await one(); await d.mail(); codes.push(d.last()); if (n > 60 && new Set(codes).size === codes.length && [0, 1, 2, 3, 4, 5].every(at => new Set(codes.map(c => c[at])).size === 10)) break; } assert.ok(new Set(codes).size >= codes.length - 1); for (let at = 0; at < 6; at++) assert.equal(new Set(codes.map(c => c[at])).size, 10); }
    // Whoever is new counts among the thousand a day, too.
    d = await one(); await d.join(PAD, PRIYA); d.rows(`UPDATE came SET n = ${MOST.fresh}`); await d.mail(); assert.deepEqual(await d.types(d.last()), { is: 'enough' });
    // When it doesn't go out, nobody is told that it did, and what wasn't sent opens nothing.
    for (const [thrown, why] of [[Object.assign(new Error(`no to ${POST}`), { code: 'E_DAILY_LIMIT_EXCEEDED' }), 'E_DAILY_LIMIT_EXCEEDED'], [Object.assign(new Error('x'), { code: `no to ${POST}` }), 'it said nothing more'], [new TypeError(POST), 'it said nothing more']]) { let code; const d = await signedDesk(again(), { ways: ['email'], mail: async said => { code = said.code; throw thrown; } }); assert.deepEqual(await d.mail(), { is: 'unsure' }); assert.deepEqual(d.log().map(l => [l.what, l.rule, l.input]), [['A code by email', 'account-mail-failed', JSON.stringify({ why })]]); assert.deepEqual(await d.types(code), { is: 'over' }); assert.deepEqual(d.people(), []); }
  },
  "nobody can have somebody else written to all day": async (_, again) => {
    const pens = Array.from({ length: 8 }, (_, n) => createPen(`phone ${n}`)), one = () => signedDesk(again(), { ways: ['email'] }); let d = await one(); assert.deepEqual(MAILS, { hour: 3, day: 6, phone: 5, all: 500 });
    // Three an hour to one address and six a day, whichever phones ask, and however it's written.
    // Nobody has these: names there have six letters or more.
    const at = (who, where = 'gmail.com') => `${who}@${where}`, FORMS = [at('s.am'), at('sam'), at('S.Am+1'), at('sam+x+y', 'googlemail.com'), at('s.a.m')]; for (let n = 0; n < 3; n++) assert.deepEqual(await d.mail(pens[n], FORMS[n]), { is: 'sent' }); for (let n = 3; n < 8; n++) assert.deepEqual(await d.mail(pens[n], FORMS[n % 5]), { is: 'wait' }); assert.deepEqual(new Set(d.logged()), new Set(['account-mail-often'])); assert.equal((await d.mail(pens[3], OTHER)).is, 'sent', 'and everybody else gets theirs');
    d.t += HOUR - 1000; assert.equal((await d.mail(pens[4], FORMS[0])).is, 'wait'); d.t += MINUTE; for (let n = 0; n < 3; n++) assert.equal((await d.mail(pens[n], FORMS[n])).is, 'sent'); d.t += 2 * HOUR; assert.equal((await d.mail(pens[5], FORMS[0])).is, 'wait', 'six are a day'); d.t += DAY - 3 * HOUR - MINUTE; assert.equal((await d.mail(pens[5], FORMS[0])).is, 'wait'); d.t += 2 * MINUTE + 1000; assert.equal((await d.mail(pens[5], FORMS[0])).is, 'sent'); assert.equal(d.post.filter(p => p.to !== OTHER).length, 7);
    // Five an hour from one phone, whomever they go to.
    d = await one(); for (let n = 0; n < 5; n++) { d.t += 1000; assert.equal((await d.mail(PHONE, `somebody${n}@mail.example`)).is, 'sent'); } assert.deepEqual(await d.mail(PHONE, OTHER), { is: 'wait' }); assert.equal((await d.mail(PAD, OTHER)).is, 'sent'); d.t += HOUR + MINUTE; assert.equal((await d.mail(PHONE, POST)).is, 'sent');
    // And 500 a day for everybody. Those that didn't get there count as well.
    d = await one(); await d.mail(); d.rows(`UPDATE mailed SET n = ${MAILS.all - 1} WHERE whom = 'all'`); assert.equal((await d.mail(PAD, OTHER)).is, 'sent'); assert.deepEqual(await d.mail(THIRD, 'somebody@mail.example'), { is: 'wait' }); assert.deepEqual(d.logged(), ['account-mail-full']); assert.equal(d.post.length, 2); d.t += DAY + MINUTE; assert.equal((await d.mail(THIRD, 'somebody@mail.example')).is, 'sent');
    d = await signedDesk(again(), { ways: ['email'], mail: async () => { throw new Error('no line'); } }); assert.deepEqual([(await d.mail()).is, (await d.mail(PAD)).is, (await d.mail(THIRD)).is, (await d.mail(pens[0])).is], ['unsure', 'unsure', 'unsure', 'wait']);
    // Whether anybody ever signed in with an address, nobody can tell: whoever asks hears the same, down to the letter.
    d = await one(); await d.mail(); await d.types(d.last()); const heard = []; for (const to of [POST, OTHER]) { const d2 = await d.mail(THIRD, to); d.t += 1000; heard.push(JSON.stringify([d2, await d.types('000000', THIRD, to) , await d.types('000000', PAD, to)])); } if (d.post.every(p => p.code !== '000000')) assert.equal(heard[0], heard[1]);
    // What isn't an address, or is one with something hidden in it, gets no answer, and nobody is written to.
    d = await one(); for (const to of HOSTILE) { assert.equal(mailOf(to) === to, false, JSON.stringify(to)); assert.equal(await d.desk.me(me(PHONE, 'mail', d.t, undefined, undefined, { to, lang: 'en' })), null, JSON.stringify(to)); } assert.deepEqual([d.post, d.rows('SELECT * FROM mailed'), d.rows('SELECT * FROM codes')], [[], [], []]);
    for (const [said, to] of [[' Sam.Walker+walks@Mail.Example ', 'Sam.Walker+walks@mail.example'], ['sam@mail.example\n', POST], ['s@a-b.c0m.example', 's@a-b.c0m.example']]) assert.equal(mailOf(said), to); for (const to of FORMS) assert.equal(mailboxOf(to), at('sam')); assert.notEqual(mailboxOf('sam.walker@mail.example'), mailboxOf('samwalker@mail.example'), 'elsewhere a dot is part of the name'); assert.equal(mailboxOf('+1@mail.example'), '+1@mail.example');
  },
  'one person who comes in two ways is two people here, and leaves each the same way': async (_, again) => {
    const WAYS = ['apple', 'google', 'facebook', 'email']; const d = await signedDesk(again(), { ways: WAYS }), pens = WAYS.map(way => createPen(`with ${way}`)); for (const [n, way] of WAYS.entries()) assert.deepEqual(await d.through(way, pens[n], way === 'email' ? SAM : '1234567890'), { is: 'in', devices: 1, cents: 0 }, way); assert.equal(new Set(d.people().map(p => p.person)).size, 4, 'the same number at three of them is three people');
    for (const [n, way] of WAYS.entries()) { d.t += 1000; assert.equal((await d.me(pens[n], 'how')).devices, 1); assert.deepEqual(await d.me(pens[n], n % 2 ? 'gone' : 'out'), { is: 'out' }, way); assert.equal(d.people().length, 3 - n); }
    // The same way in with a second phone is the same person, and an address is the same one in capitals.
    for (const way of WAYS) { const d = await signedDesk(again(), { ways: WAYS }); await d.through(way, PHONE); assert.deepEqual(await d.through(way, PAD), { is: 'in', devices: 2, cents: 0 }, way); assert.equal(await d.buy(PHONE, 2500), true); assert.equal(await d.buy(PAD, 1500), true); assert.equal(await d.buy(PAD, 1), 'r3-own-week', `${way}: one week for both`); assert.deepEqual(await d.me(PAD, 'gone'), { is: 'out' }); assert.deepEqual([d.people(), await d.me(PHONE, 'how')], [[], { is: 'out' }]); }
    { const d = await signedDesk(again(), { ways: WAYS }); await d.through('email', PHONE); await d.mail(PAD, 'Sam@mail.example'); assert.deepEqual(await d.types(d.last(), PAD, 'Sam@mail.example'), { is: 'in', devices: 2, cents: 0 }); }
  },
  "nothing that's kept, answered or logged says whose address it was, or what the code is": async (storage, again) => {
    const d = await signedDesk(storage, { ways: ['google', 'facebook', 'email'] }), told = [], tokens = [], hear = async said => { told.push(await said); d.t += MINUTE; }; for (const way of ['google', 'facebook']) { const token = await d[way].token('110169484474386276334', PAD, { claims: { email: 'zebra@somewhere.example', name: 'Zebra Quist' } }); tokens.push(token); await hear(d.through(way, PAD, SAM, token)); await hear(d.through(way, PHONE, SAM, token)); }
    const dump = () => JSON.stringify([d.rows("SELECT name FROM sqlite_master WHERE type = 'table'").flatMap(({ name }) => d.rows(`SELECT * FROM ${name}`)), told, d.desk.read({ since: 0 })]).toLowerCase(), codes = []; await hear(d.mail(PHONE, 'Zebra.Quist+walks@mail.example')); codes.push(d.last()); await hear(d.mail(PAD, OTHER, 'es')); codes.push(d.last()); assert.equal(d.rows('SELECT * FROM codes').length, 2); const open = dump(); await hear(d.types(codes[0], PHONE, 'Zebra.Quist+walks@mail.example')); await hear(d.types('000001', PAD, OTHER)); await hear(d.types(codes[1], THIRD, OTHER)); for (let n = 0; n < 5; n++) await hear(d.mail(THIRD, OTHER)); await d.desk.wake(); assert.ok(told.some(t => t?.is === 'wait') && told.some(t => t?.is === 'over'));
    // Six digits come up in a print or a time by chance, so the codes are looked for as a word of their own.
    const secrets = ['zebra', 'quist', 'priya', 'mail.example', 'somewhere', '110169484474386276334', SECRET, PHONE.purse, PAD.purse, ...tokens.flatMap(t => t.split('.')).filter(s => s.length > 20)]; for (const all of [open, dump()]) { for (const s of secrets) for (const form of [s, Buffer.from(s).toString('base64url'), Buffer.from(s).toString('hex')]) assert.ok(!all.includes(form.toLowerCase()), s.slice(0, 60)); for (const code of codes) assert.doesNotMatch(all, new RegExp(`(?<![\\w-])${code}(?![\\w-])`)); }
    // Without the server's key nobody can try all the million codes against what's kept. A plain print of any of them would be in there.
    const [{ print }] = d.rows('SELECT print FROM codes'); for (const text of [codes[1], `${OTHER}${codes[1]}`, `code\n${OTHER}\n${codes[1]}`]) for (const key of [KEY, SECRET]) assert.notEqual(print, createHmac('sha256', Buffer.from(key, 'base64url')).update(text).digest('base64url'));
    d.t += DAY + MINUTE; await d.desk.wake(); assert.deepEqual([d.rows('SELECT * FROM codes'), d.rows('SELECT * FROM mailed')], [[], []], 'and a day later there is nothing of it left');
    // The same address and phone at a server with another key make other prints, so nobody without the key can look one up either.
    { const theirs = []; for (const secret of [KEY, SECRET]) { const s = again(); await createCodes({ storage: s, secret, mail: async () => {}, now: () => d.t }).send({ to: OTHER, purse: PAD.purse, lang: 'en' }); theirs.push(...s.sql.exec("SELECT whom FROM mailed WHERE whom <> 'all'").toArray().map(r => r.whom)); } assert.equal(theirs.length, 4); assert.equal(new Set(theirs).size, 4); }
  },
};
