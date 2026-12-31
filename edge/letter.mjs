// The one message Sweet Walk writes to somebody: the code they sign in with. Cloudflare delivers it, through a binding of the Worker that can only send from one address, at a domain of ours (open.mjs). This is the one place that sends any.
// Cloudflare has a list of what it sent, with whom to and the subject, and keeps it for 31 days. So the code is in the message and not in the subject. There's no link in it, no picture, and nothing that tells us whether somebody read it.
const SUBJECT = { en: 'Your code for Sweet Walk', es: 'Tu código de Sweet Walk' };
const TEXT = {
  en: code => `Your code is ${code}.\n\nIt's good for ten minutes, on the phone or iPad that asked for it.\n\nIf you didn't ask for it, ignore this message.\n`,
  es: code => `Tu código es ${code}.\n\nSirve durante diez minutos, en el iPhone o iPad que lo pidió.\n\nSi no lo pediste, ignora este mensaje.\n`,
};
/** Who it comes from, at a domain of ours. Whoever puts the Worker in place needs the same one (open.mjs). */
export const senderAt = own => `signin@${own}`;
/** The message, with nothing in its head that anybody typed but the address it goes to, and that one was checked (server/codes.mjs). */
export const letter = ({ to, code, lang, own }) => ({ from: { email: senderAt(own), name: 'Sweet Walk' }, to, subject: SUBJECT[lang], text: TEXT[lang](code) });
/** The way to send one, or null where there's none: without the binding, or without a domain of ours, nobody signs in with email (server/people.mjs). What goes wrong is thrown as Cloudflare says it. */
export const createLetters = ({ EMAIL: binding, OWN: own }) => binding && own ? async said => { await binding.send(letter({ ...said, own })); } : null;
