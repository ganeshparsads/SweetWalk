// Has Apple ring a phone, or wake its app for the coach. It's the only file that talks to Apple about that, and every knock looks the same from there: one sentence for everybody, a sealed text of one size, and 16 bytes that say which knocks take each other's place. A wake says even less: nothing at all.
// Without a key of ours nothing is sent, and everything else goes on. Nothing is written down here and no error gets out, because a phone would be in it.
import { APP, TEAM } from './page.mjs';

/** Apple keeps two kinds of phones apart: those that got the app from TestFlight or the App Store, and those that Xcode put it on. */
export const WHERE = { live: 'https://api.push.apple.com', test: 'https://api.sandbox.push.apple.com' };
/** The ones our key is good for. Apple gave it out for its real service alone, and refuses it at the other one. So a phone from there is never tried: every refusal would cost us the pass that all the others are rung with. */
export const OURS = ['live'];
/** All that a phone shows until it has opened the knock, and for good if it can't. The app has it in every language it speaks. */
export const SAYS = 'A friend asked you along';
/** How long Apple keeps a knock for a phone that's off, in seconds. It's the same for all of them, because a time of its own would tell Apple and us when two people meet. */
export const WAITS = 12 * 3600;
/** A pass is good for an hour at Apple, and somebody who brings a new one twice in 20 minutes is turned away. So one is used for 40 to 50 minutes. The time in it is only right to within ten, and that's all it gives away about when a bell rang. */
const STEP = 600_000, STAYS = 5 * STEP;
/** What Apple says about a phone that doesn't have the app any more. "BadDeviceToken" isn't one of these: it also says that about a phone its other service knows, and that one still has the app. */
const GONE = ['DeviceTokenNotForTopic', 'ExpiredToken', 'Unregistered'];

/** All that a wake is. Nothing shows, nothing sounds, and nothing in it is about anybody: the phone wakes the app for some seconds, and what comes of that the app decides there. */
export const WAKE = JSON.stringify({ aps: { 'content-available': 1 } });
/** Apple keeps one for two hours. After that the half hour it was for is over, and what the phone has set by itself stays. */
const PASSES = 2 * 3600;

export const payload = (about, knock) => JSON.stringify({ aps: { alert: { 'loc-key': SAYS }, sound: 'default', 'mutable-content': 1 }, v: 1, about, knock });

const said = part => Buffer.from(JSON.stringify(part)).toString('base64url');
/** What Apple lets us in with: a few words of ours, signed with a key it gave us. It takes one for ringing phones and one for ending a sign-in (server/apple.mjs), each with a key for nothing else. */
export async function passFor(own, kid, words) {
  const text = `${said({ alg: 'ES256', kid })}.${said(words)}`, key = await crypto.subtle.importKey('pkcs8', Buffer.from(own.replace(/-----[^-]*-----|\s/g, ''), 'base64'), { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign']);
  return `${text}.${Buffer.from(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, Buffer.from(text))).toString('base64url')}`;
}

/** A way to ring one phone, or null when there's no key for it. `pass` is where the pass for Apple is kept, and `send` is for tests. What comes back is `rung`, `gone` for a phone nobody needs to try again, `unknown` when Apple can't make anything of its name, or `no`. */
export function createPush({ key, id, team, pass, now = Date.now, send = (...all) => fetch(...all) }) {
  const [own, kid, iss] = [key, id, team].map(said => (said ?? '').trim()); if (!own || !TEAM.test(kid) || !TEAM.test(iss)) return null;
  let making = null;
  async function make() {
    const at = Math.floor(now() / STEP) * STEP, made = { text: await passFor(own, kid, { iss, iat: at / 1000 }), until: at + STAYS }; pass.keep(made); return made;
  }
  /** Two who ring at the same moment go in with the same one. */
  const mine = async () => { const had = pass.had(); return (had && had.until > now() ? had : await (making ??= make().finally(() => { making = null; }))).text; };
  /** With a knock it rings, and without one it wakes the app. A wake has to say that it can wait, which is 5, or Apple turns it away. */
  return async function push({ phone, apple }, about, knock) {
    if (!OURS.includes(apple)) return 'no';
    try {
      const headers = { authorization: `bearer ${await mine()}`, 'content-type': 'application/json', 'apns-topic': APP, ...(knock ? { 'apns-push-type': 'alert', 'apns-priority': '10', 'apns-expiration': `${Math.floor(now() / 1000) + WAITS}`, 'apns-collapse-id': about } : { 'apns-push-type': 'background', 'apns-priority': '5', 'apns-expiration': `${Math.floor(now() / 1000) + PASSES}` }) };
      const r = await send(`${WHERE[apple]}/3/device/${Buffer.from(phone).toString('hex')}`, { method: 'POST', redirect: 'manual', signal: AbortSignal.timeout(6000), headers, body: knock ? payload(about, knock) : WAKE }); if (r.status === 200) return 'rung';
      if (r.status === 403) pass.drop();   // it doesn't know our pass, or not any more
      const { reason } = await r.json().catch(() => ({})); return r.status === 410 || GONE.includes(reason) ? 'gone' : reason === 'BadDeviceToken' ? 'unknown' : 'no';
    } catch { return 'no'; }
  };
}
