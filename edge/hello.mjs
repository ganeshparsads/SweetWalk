// What happens to a letter to our own address, such as hello@ at a domain of ours. It goes on to our mailbox first, always. Then whoever wrote it gets one answer with the way into the beta, so nobody waits for us to have time.
// Cloudflare hands the letter over (inside.mjs) and only lets an answer go to an address that has proven it's the sender's. So nobody can have somebody else written to from here.
import { createHmac } from 'node:crypto';
import { keyFor } from '../agent/sealed.mjs';
import { mailOf, mailboxOf } from '../server/codes.mjs';
import { HELLO } from './beta.mjs';
import { betaAt } from './front.mjs';

const APPLES = 'https://apps.apple.com/app/testflight/id899247664', SUBJECT = 'Try Sweet Walk early · Prueba Sweet Walk';
/** Both languages, because nothing in a letter says for sure which one somebody reads. */
const text = link => `Thanks for writing. We've got your message.

To try Sweet Walk early, with iOS 27 or later:

1. Get TestFlight, Apple's app for trying apps early: ${APPLES}
2. Open this link on your iPhone or iPad: ${link}
3. Tap Accept, then Install.

If something doesn't work, answer this message.


Gracias por escribirnos. Tenemos tu mensaje.

Para probar Sweet Walk antes de tiempo, con iOS 27 o posterior:

1. Descarga TestFlight, la app de Apple para probar apps: ${APPLES}
2. Abre este enlace en tu iPhone o iPad: ${link}
3. Toca Aceptar y luego Instalar.

Si algo no funciona, responde a este mensaje.
`;
/** A machine's own mailboxes. What goes there comes back, or is read by nobody. */
const MACHINE = /^(mailer-daemon|postmaster|abuse|bounces?|(no|do-?not)[-_.]?reply|notifications?)([-+_.=].*)?$/i;
/** Whether a person wrote it, as far as its head says. A newsletter, an answer from somebody's vacation and a letter that came back get none, or two programs would write to each other all night. */
export const isPerson = ({ from, to, headers }) => {
  const at = mailOf(from), has = name => (headers.get(name) ?? '').trim().toLowerCase(), where = s => s.slice(s.lastIndexOf('@') + 1).toLowerCase();
  return at !== null && !MACHINE.test(at.slice(0, at.lastIndexOf('@'))) && where(at) !== where(to) && ['', 'no'].includes(has('auto-submitted')) && !['list-id', 'list-unsubscribe', 'x-auto-response-suppress', 'x-autoreply', 'x-autorespond'].some(has) && !/bulk|junk|list|auto/.test(has('precedence'));
};

/** A letter has come. If our mailbox can't be reached this throws, and then Cloudflare tells the sender's server to try again later, so none is lost. Whatever goes wrong with the answer is no reason for that: the letter is with us by then. */
export async function hello(message, env) {
  const to = (env.HELLO_TO ?? '').trim(); if (!to) throw new Error('There is no mailbox yet that letters go to'); await message.forward(to);
  const link = betaAt(env); if (!link || !env.CLOUD_BETA || !isPerson(message)) return;
  // One answer in 30 days for everybody who writes. What's kept for that is a scrambled print, and only the server has the key to make one.
  const print = createHmac('sha256', keyFor('detour beta 1 hello', env.OWNER_KEY)).update(mailboxOf(mailOf(message.from))).digest('base64url'), ask = say => env.CLOUD_BETA.getByName('the one').fetch(`http://${HELLO}/`, { method: 'POST', body: JSON.stringify(say) }).then(r => r.json());
  try {
    if (!(await ask({ print })).first) return;
    await message.reply({ from: { email: message.to, name: 'Sweet Walk' }, subject: SUBJECT, text: text(link), headers: { 'Auto-Submitted': 'auto-replied', 'X-Auto-Response-Suppress': 'All' } });
  } catch { await ask({ print, forget: true }).catch(() => {}); }
}
