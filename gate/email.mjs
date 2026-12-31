// Sends an alert to the owner through Swytchcode's Gmail. It uses the project in mail/, which can send and do nothing else, and which the helper's own rules know nothing about.
import { ROOT, Trouble, exec } from './swy.mjs';
import { Unsent } from './unsent.mjs';

const SEND = 'gmail.user.send.create1', ADDRESS = /^[A-Za-z0-9._%+-]{1,64}@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$/;

/** One plain address. A second one, or a line break that starts a new header, isn't an address. */
export function address(to) {
  if (typeof to !== 'string' || !ADDRESS.test(to) || to.length > 254) throw new Error('ALERT_TO must be one email address');
  return to;
}
/** The message as Gmail wants it. The words are encoded, so nothing in them can become a header or a second part. */
export function envelope({ to, subject, text }) {
  if (!/^[ -~]{1,150}$/.test(subject)) throw new Error('The subject must be one plain line');
  return Buffer.from([`To: ${address(to)}`, `Subject: ${subject}`, 'MIME-Version: 1.0', 'Content-Type: text/plain; charset=utf-8', 'Content-Transfer-Encoding: base64', '', Buffer.from(text).toString('base64').replace(/.{76}/g, '$&\r\n')].join('\r\n')).toString('base64url');
}
/** Swytchcode keeps an account you connect on the computer you did it on. One that's connected for somebody by name is kept at Swytchcode, and whoever has a key to the workspace can send with it. The server isn't your computer, so it sends as this somebody. */
export const SERVER = 'sweet-walk-server';
/** Something createAlerts can send with. It throws when the email didn't go, so the alert waits and is tried again. With a `tenant` it sends from the account that's connected for that name, and without one from the account on this computer. */
export function gmail({ to, tenant, cwd = `${ROOT}mail`, run = exec }) {
  address(to);   // a mistake here should show at once, and not when the first alert goes
  return async ({ subject, text }) => {
    const raw = envelope({ to, subject, text }); let said;
    try { said = await run(SEND, { raw }, cwd, { params: { userId: 'me' }, ...(tenant && { tenant }) }); } catch (e) { throw new Unsent(e instanceof Trouble && e.unsure ? 'slow' : 'other'); }
    const why = failure(said); if (why) throw new Unsent(why);
  };
}
/** Why it didn't go, in one of our own words (unsent.mjs), or null when it did. What Swytchcode's program wrote goes no further than this. */
function failure({ code, out, err }) {
  if (code === 0) { try { const { status_code: said } = JSON.parse(out); return said >= 200 && said < 300 ? null : 'gmail'; } catch { return 'other'; } }
  // It says the same number for no account and for a key it doesn't take.
  if (code === 3) return /missing credentials|"(?:tenant_not_connected|setup_required)"/.test(err) ? 'connection' : 'key';
  return { 4: 'away', 6: 'rule' }[code] ?? 'other';
}
/** The sender these settings ask for, or null. */
export const fromEnv = ({ ALERT_TO }) => ALERT_TO ? gmail({ to: ALERT_TO }) : null;
