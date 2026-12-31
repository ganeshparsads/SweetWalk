// Apple's two addresses that ring phones, made up, so a knock can be tried without Apple, without anybody's key and without a phone. It's as strict as Apple says it is: about the pass, about how often somebody makes a new one, and about what has to go along.
// It works on this computer and in Cloudflare's own runtime.
const HOSTS = { 'api.push.apple.com': 'live', 'api.sandbox.push.apple.com': 'test' }, MINUTE = 60_000, ours = { name: 'ECDSA', namedCurve: 'P-256' };
export const TEAM = 'ABCDE12345', KEY_ID = 'KEY1234567';
const hex = phone => Buffer.from(phone, 'base64url').toString('hex'), read = part => JSON.parse(Buffer.from(part, 'base64url'));

/** A key the way Apple gives one out, new every time. */
export async function newPushKey() {
  const { privateKey, publicKey } = await crypto.subtle.generateKey(ours, true, ['sign', 'verify']), der = Buffer.from(await crypto.subtle.exportKey('pkcs8', privateKey)).toString('base64'), edge = word => `-----${word} PRIVATE KEY-----`;
  return { publicKey, key: `${edge('BEGIN')}\n${der.match(/.{1,64}/g).join('\n')}\n${edge('END')}\n` };
}

export const createApple = async options => appleWith(await newPushKey(), options);
/** The key is like ours: good for the real service, and refused at the one for trying things out. `phones` are the ones that have the app, and which of the two addresses knows them. `heard` is everything that ever arrived, whether or not it was taken. */
export function appleWith({ key, publicKey }, { now = Date.now } = {}) {
  const phones = new Map(), heard = []; let last = null;
  /** Null when the pass is fine, and otherwise what Apple says about it. */
  async function wrong(authorization) {
    const [, pass] = /^bearer (\S+)$/.exec(authorization ?? '') ?? []; if (!pass) return [403, 'MissingProviderToken'];
    const [head, said, signed] = pass.split('.'), { alg, kid } = read(head), { iss, iat } = read(said), age = now() / 1000 - iat;
    if (alg !== 'ES256' || kid !== KEY_ID || iss !== TEAM || !await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, publicKey, Buffer.from(signed, 'base64url'), Buffer.from(`${head}.${said}`))) return [403, 'InvalidProviderToken'];
    if (age > 3600) return [403, 'ExpiredProviderToken']; if (age < 0) return [403, 'InvalidProviderToken'];
    if (last && last.pass !== pass && now() - last.at < 20 * MINUTE) return [429, 'TooManyProviderTokenUpdates'];
    if (last?.pass !== pass) last = { pass, at: now() }; return null;
  }
  const it = {
    phones, heard, env: { PUSH_KEY: key, PUSH_KEY_ID: ` ${KEY_ID}\n`, APPLE_TEAM: TEAM },
    /** A phone gets the app, by what Apple calls it. */
    has: (phone, apple = 'live') => { phones.set(hex(phone), apple); return phone; },
    /** And loses it again. */
    loses: phone => phones.set(hex(phone), 'gone'),
    async send(url, { method, headers, body, redirect }) {
      const { hostname, pathname, search } = new URL(url), at = HOSTS[hostname], [, phone] = /^\/3\/device\/([\da-f]+)$/.exec(pathname) ?? [], said = (status, reason) => { heard.push({ status, apple: at, phone, headers, body }); return new Response(reason ? JSON.stringify({ reason }) : null, { status }); };
      if (!at || search || method !== 'POST' || redirect !== 'manual') throw new Error(`Apple isn't at ${hostname}, or isn't asked like that`); if (!phone) return said(400, 'BadDeviceToken');
      const no = await wrong(headers.authorization); if (no) return said(...no); if (at !== 'live') return said(403, 'BadEnvironmentKeyInToken');
      if (headers['apns-topic'] !== 'app.sweetwalk.ios') return said(400, 'TopicDisallowed'); const isWake = headers['apns-push-type'] === 'background'; if (!isWake && headers['apns-push-type'] !== 'alert') return said(400, 'InvalidPushType'); if (isWake && headers['apns-priority'] !== '5') return said(400, 'BadPriority'); if (!/^\d+$/.test(headers['apns-expiration'])) return said(400, 'BadExpirationDate'); if (Buffer.byteLength(headers['apns-collapse-id'] ?? '') > 64) return said(400, 'BadCollapseId');
      // With a wake Apple wants nothing in there but this. It takes other things too, and then it may never bring them.
      if (isWake && body !== '{"aps":{"content-available":1}}') return said(400, 'MoreThanAWake');
      if (Buffer.byteLength(body) > 4096) return said(413, 'PayloadTooLarge'); if (phones.get(phone) === 'gone') return said(410, 'Unregistered');
      return phones.get(phone) === at ? said(200) : said(400, 'BadDeviceToken');
    },
    /** What the phones got, in order. */
    get rang() { return heard.filter(h => h.status === 200).map(h => ({ phone: h.phone, ...JSON.parse(h.body) })); },
  };
  return it;
}
