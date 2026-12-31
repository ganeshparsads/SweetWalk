// Signing in with an email address. A phone asks for a code, the code goes to that address, and whoever types it in on that phone within ten minutes is somebody who reads what comes there (docs/accounts.md).
// The address itself is never written down, answered or said to anybody but whoever delivers the message (edge/letter.mjs). What's kept is a scrambled print of the code, the address and the phone together, and for a day one of the address alone, so nobody can have it written to all day.
import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';
import { keyFor } from '../agent/sealed.mjs';
import { address } from '../edge/beta.mjs';

const MINUTE = 60_000, HOUR = 60 * MINUTE, DAY = 24 * HOUR;
/** How long a code is good for, and for how many tries. */
export const GOOD = 10 * MINUTE, TRIES = 5;
/** How many go to one address in an hour and in a day, how many one phone can ask for in an hour, and how many go out in a day for everybody together. Whoever delivers them has 3,000 a month in what we pay, and after that a thousand are 35 cents. */
export const MAILS = { hour: 3, day: 6, phone: 5, all: 500 };
/** The languages the message is there in. */
export const LANGS = ['en', 'es'];

/** The one way an address is written: nothing around it, and its domain in small letters. Null for whatever isn't one. A line break, a second address, a name or quotes never fit, so nothing somebody types gets anywhere but between the two ends of an address. */
export function mailOf(said) {
  const to = address(said); if (!to) return null; const at = to.lastIndexOf('@'), who = to.slice(0, at), where = to.slice(at + 1).toLowerCase();
  return who.length <= 64 && !/^\.|\.$|\.\./.test(who) && where.split('.').every(part => part.length <= 63 && !/^-|-$/.test(part)) && /\.[a-z][a-z\d-]*[a-z\d]$/.test(where) ? `${who}@${where}` : null;
}
/** Whose mailbox that is, as far as we can tell. What's behind a plus gets to the same one, and at Gmail dots don't count either. Only the limits go by it, so nobody gets six more a day by writing an address another way. */
export function mailboxOf(to) {
  const at = to.lastIndexOf('@'), where = to.slice(at + 1).toLowerCase(), is = where === 'googlemail.com' ? 'gmail.com' : where; let who = to.slice(0, at).toLowerCase().replace(/(?<=.)\+.*$/, '');
  if (is === 'gmail.com') who = who.replaceAll('.', ''); return `${who}@${is}`;
}

/** `mail` sends one message and tests hand in somebody else, and `secret` is a key that only the server has. */
export function createCodes({ storage, secret, mail, now = Date.now }) {
  const all = (q, ...v) => storage.sql.exec(q, ...v).toArray(), key = keyFor('detour runner 1 codes', secret), print = (...said) => createHmac('sha256', key).update(said.join('\n')).digest('base64url');
  // They lie in the order of their prints. When somebody was written to is kept to the minute, and no line says that an address and a phone belong together.
  all('CREATE TABLE IF NOT EXISTS codes (phone TEXT PRIMARY KEY, print TEXT NOT NULL, until INTEGER NOT NULL, tries INTEGER NOT NULL) STRICT, WITHOUT ROWID'); all('CREATE TABLE IF NOT EXISTS mailed (whom TEXT NOT NULL, at INTEGER NOT NULL, n INTEGER NOT NULL, PRIMARY KEY (whom, at)) STRICT, WITHOUT ROWID');
  const tidy = () => { all('DELETE FROM codes WHERE until <= ?', now()); all('DELETE FROM mailed WHERE at <= ?', now() - DAY); };
  const since = (whom, long) => all('SELECT coalesce(sum(n), 0) AS n FROM mailed WHERE whom = ? AND at > ?', whom, now() - long)[0].n;
  const codeOf = (phone, to, code) => print('code', phone, to.toLowerCase(), code);

  return {
    /** Sends a code to an address for one phone, in the reader's language. `is` is what the phone hears, and it's the same whether or not anybody ever signed in with that address: nobody here could tell. The rule is for the log.
     *  Every message that's asked for counts, whether or not it gets there. A new code takes the place of the one before. */
    async send({ to, purse, lang }) {
      tidy(); const phone = print('phone', purse), whom = print('mailbox', mailboxOf(to));
      if (since('all', DAY) >= MAILS.all) return { is: 'wait', rule: 'account-mail-full' };
      if (since(whom, HOUR) >= MAILS.hour || since(whom, DAY) >= MAILS.day || since(phone, HOUR) >= MAILS.phone) return { is: 'wait', rule: 'account-mail-often' };
      const code = String(randomInt(0, 1_000_000)).padStart(6, '0'), kept = codeOf(phone, to, code), at = Math.ceil(now() / MINUTE) * MINUTE;
      storage.transactionSync(() => { for (const one of [whom, phone, 'all']) all('INSERT INTO mailed VALUES (?, ?, 1) ON CONFLICT (whom, at) DO UPDATE SET n = n + 1', one, at); all('INSERT OR REPLACE INTO codes VALUES (?, ?, ?, 0)', phone, kept, now() + GOOD); });
      try { await mail({ to, code, lang }); return { is: 'sent' }; } catch (e) {
        // Nobody got that one, so it opens nothing. Whatever else the error says could have the address in it.
        all('DELETE FROM codes WHERE phone = ? AND print = ?', phone, kept); return { is: 'unsure', rule: 'account-mail-failed', why: /^E_[A-Z_]{1,40}$/.test(e?.code) ? e.code : 'it said nothing more' };
      }
    },
    /** Whether that's the code that went to that address for that phone. It's true once. Otherwise it's `wrong` with tries left, or `over`: it has run out, it was used, five were wrong, or there was none. */
    check({ to, purse, code }) {
      const phone = print('phone', purse), [open] = all('SELECT print, tries FROM codes WHERE phone = ? AND until > ?', phone, now()); if (!open) return 'over';
      const isRight = timingSafeEqual(Buffer.from(open.print), Buffer.from(codeOf(phone, to, code))), isLast = open.tries + 1 >= TRIES;
      all(isRight || isLast ? 'DELETE FROM codes WHERE phone = ?' : 'UPDATE codes SET tries = tries + 1 WHERE phone = ?', phone); return isRight || (isLast ? 'over' : 'wrong');
    },
    /** What has had its time goes, and it says when the next will have. */
    tidy() { tidy(); const { codes, mailed } = all('SELECT (SELECT min(until) FROM codes) AS codes, (SELECT min(at) FROM mailed) AS mailed')[0], next = [codes, mailed !== null && mailed + DAY].filter(Boolean); return next.length ? Math.min(...next) : null; },
  };
}
