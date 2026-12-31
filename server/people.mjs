// Which phones belong to one person, so all of them share one week (docs/accounts.md). Nobody has to sign in. A phone that hasn't is on its own, and nobody here knows whose it is.
// There's no password, no session and nothing to steal on the way. A phone has a key already, which signs every yes, and signing in ties that key to a person: through Apple, Google or Facebook, who say who that is (signed.mjs), or with a code that came by email (codes.mjs). From then on the key says who's asking.
// Two ways in are two people here, even when it's the same one. Nobody here could tell, and nothing joins them.
// What's kept is a line for each phone: the print of its purse, a scrambled number for its person, and two days. The order book keeps which purse an order came from, and never whose that is. So when a phone goes, or all of them do, their lines go, and nothing is left of who belonged to whom.
import { createHash, createHmac } from 'node:crypto';
import { keyFor } from '../agent/sealed.mjs';
import { LANGS, createCodes, mailOf } from './codes.mjs';
import { AHEAD, MAKERS, OLD } from './signed.mjs';
import { EARLY, isTime, purseFrom, signer, write } from './yes.mjs';

const PEOPLE = 'detour runner 1 people', DAY = 86_400_000, isMail = to => typeof to === 'string' && mailOf(to) === to;
/** What a signed text can want, and what else has to be in it. `mail` asks for a code. */
const WANTS = { in: {}, out: {}, gone: {}, how: {}, mail: { to: isMail, lang: lang => LANGS.includes(lang) } };
/** Whoever comes in says through whom. Apple is the one that nobody has to name, because it was there first. */
const THROUGH = { google: {}, facebook: {}, email: { to: isMail, code: code => typeof code === 'string' && /^\d{6}$/.test(code) } };
/** The most phones one person has, and how many can come along in a day, for everybody together. */
export const MOST = { devices: 10, fresh: 1000 };
/** After so many days without a word from it, a phone isn't anybody's any more. */
export const LASTS = 180;
/** What the log says was tried. */
const WHAT = { in: 'Signing in', out: 'Signing out', gone: 'Deleting an account', how: 'A look at an account', mail: 'A code by email' };

/** What a signed text wants, or null when it isn't one of these. There's one way to write it. It says nothing of a trip, a shop or a price, so nobody can take it for a yes, and no yes says `me`. */
export function read(say) {
  let said; try { said = JSON.parse(say); } catch { return null; }
  const { me, through } = said ?? {}, more = typeof me !== 'string' || !Object.hasOwn(WANTS, me) ? null : me !== 'in' || through === undefined ? WANTS[me] : typeof through === 'string' && Object.hasOwn(THROUGH, through) ? { through: () => true, ...THROUGH[through] } : null;
  return more && isTime(said.at) && said.v === 1 && Object.keys(said).length === 3 + Object.keys(more).length && Object.entries(more).every(([name, fits]) => fits(said[name])) && write(said) === say ? said : null;
}

/** `secret` is a key that only the server has. `makers` has, for each of Apple, Google and Facebook that's set up here, `who`, which finds out whom a token is about (signed.mjs), and `app`, our number there, which isn't a secret. `mail` sends a code (codes.mjs). Whatever isn't there is no way in, and without any of them nobody can sign in. Everything else is as it was.
 *  `end` ends it at Apple for whoever deletes their account, or is null where nobody can (apple.mjs). A phone hears from `ends` that it can, and only then does it ask Apple for a code.
 *  `forget` has everything else forgotten that's kept about a purse and everybody who shares with it, before nobody knows any more who that is (coach.mjs).
 *  `leaves` hears which phones don't belong to whom they did any more, so that what somebody let them do by themselves is over (permit.mjs).
 *  `purseOf` makes what the rules know a purse by, `spent` is what the order book has counted for some of them in the last seven days, and `tell` is the owner's log. */
export function createPeople({ storage, secret, makers = {}, mail = null, end = null, purseOf, spent, now = Date.now, tell = () => {}, forget = () => {}, leaves = () => {} }) {
  const all = (q, ...v) => storage.sql.exec(q, ...v).toArray(), one = (q, ...v) => all(q, ...v)[0], today = () => Math.floor(now() / DAY), print = s => createHash('sha256').update(s).digest('base64url');
  // They lie in the order of their prints, so nobody can see which came one after another. How many came along today is counted by itself, because somebody could come and go all day.
  all('CREATE TABLE IF NOT EXISTS people (purse TEXT PRIMARY KEY, person TEXT NOT NULL, since INTEGER NOT NULL, seen INTEGER NOT NULL) STRICT, WITHOUT ROWID'); all('CREATE TABLE IF NOT EXISTS came (day INTEGER PRIMARY KEY, n INTEGER NOT NULL) STRICT');
  const tidy = () => { all('DELETE FROM people WHERE seen <= ?', today() - LASTS); all('DELETE FROM came WHERE day < ?', today()); };
  const personOf = purse => one('SELECT person FROM people WHERE purse = ? AND seen > ?', purse, today() - LASTS)?.person ?? null;
  /** Every purse whose orders count in the same week as this one's: those of the same person right now, and always its own. */
  const together = purse => [...new Set([purse, ...all('SELECT purse FROM people WHERE person = ? AND seen > ?', personOf(purse), today() - LASTS).map(p => p.purse)])];
  /** What has been done, for as long as the same words would count again. Whoever says them a second time only hears how it stands. It isn't written down, because it would say to the second when somebody signed in. So a start in those minutes forgets it, and then the same phone's words do the same thing twice. */
  const done = new Map(), did = (what, long) => { for (const [old, until] of done) if (until < now()) done.delete(old); done.set(print(what), now() + long); }, isDone = what => (done.get(print(what)) ?? 0) >= now();

  function how(purse) {
    if (!personOf(purse)) return { is: 'out' }; all('UPDATE people SET seen = ? WHERE purse = ?', today(), purse);
    const theirs = together(purse); return { is: 'in', devices: theirs.length, cents: spent(theirs), ...(end && { ends: true }) };
  }
  const codes = secret && mail ? createCodes({ storage, secret, mail, now }) : null, isOpen = through => Boolean(secret && (through === 'email' ? codes : Object.hasOwn(makers, through)));
  /** The number that's kept for somebody, made from the one they have at Apple, or from whatever else says who they are, with a key that only the server has. Each way in has a word of its own, so the same number at two of them makes two that have nothing in common. */
  const scrambled = (number, through = 'apple') => createHmac('sha256', keyFor(through === 'apple' ? PEOPLE : `${PEOPLE} ${through}`, secret)).update(number).digest('base64url');
  /** Whom that is about, or what the phone hears instead. */
  async function known({ through, to, code }, token, purse, pub, no) {
    if (through === 'email') { const is = codes.check({ to, purse, code }); return is === true ? { number: to.toLowerCase() } : { told: no('account-not-code', is, is === 'wrong' ? "it isn't the code" : 'no code is good there any more') }; }
    const { name } = MAKERS[through], { who: number, why, silent } = isDone(token) ? { why: 'it was used before' } : await makers[through].who(token, pub);
    return number ? { number } : { told: silent ? no('account-no-keys', 'unsure', `${name} didn't answer`) : no(through === 'apple' ? 'account-not-apple' : 'account-not-them', 'refused', why) };
  }
  /** Ties a purse to a person, and unties it from whoever it was with before. The one of theirs that nobody has heard from for longest makes room. */
  function join(purse, person, no) {
    if (personOf(purse) === person) return how(purse); leaves([purse]);
    if ((one('SELECT n FROM came WHERE day = ?', today())?.n ?? 0) >= MOST.fresh) return no('account-too-many', 'enough');
    all('INSERT INTO came VALUES (?, 1) ON CONFLICT (day) DO UPDATE SET n = n + 1', today()); all('INSERT OR REPLACE INTO people VALUES (?, ?, ?, ?)', purse, person, today(), today());
    all('DELETE FROM people WHERE person = ? AND purse NOT IN (SELECT purse FROM people WHERE person = ? ORDER BY purse = ? DESC, seen DESC, since DESC, purse LIMIT ?)', person, person, purse, MOST.devices);
    return how(purse);
  }

  return {
    together,
    /** Which ways in there are, for whoever asks before they show any. A phone needs our numbers at Google and Facebook to ask there. */
    ways: () => ({ ways: { ...(isOpen('apple') && { apple: true }), ...Object.fromEntries(['google', 'facebook'].filter(isOpen).map(name => [name, makers[name].app])), ...(isOpen('email') && { email: true }) } }),
    /** Whether somebody has signed in on that phone. */
    isIn: purse => personOf(purse) !== null,
    /** What the rules know whoever spends from a purse by. It's the same for all phones of one person, and it isn't the number that's kept here. */
    as: purse => { const person = personOf(purse); return person ? purseOf(person) : purse; },
    /** What a phone says about its own account, signed with its own key. There's no way to say it for another one, and none to ask about one. Null is what nonsense gets.
     *  What was refused is in the owner's log with the reason, and without the token. */
    async ask({ say, key, sig, token, code }) {
      tidy(); const pub = signer({ say, key, sig }), said = pub && read(say), purse = pub && purseOf(purseFrom(pub)), no = (rule, is, why) => { tell({ what: WHAT[said?.me] ?? 'Something about an account', rule, who: purse, input: why ? { why } : {} }); return is && { is }; };
      const through = said?.through ?? 'apple'; if (!said || (said.me === 'in' && through !== 'email') !== (token !== undefined) || (code !== undefined && said.me !== 'gone')) return no('account-not-signed', null, pub ? "it isn't anything a phone says" : "it isn't signed with that key");
      if (Math.abs(now() - Date.parse(said.at)) > EARLY) return no('account-not-signed', null, "it isn't from right now");
      const isClosed = !['apple', 'google', 'facebook', 'email'].some(isOpen);
      // A phone asks how it stands before it asks Apple for anything, so it hears right then that it would be for nothing.
      if (said.me === 'how' && isClosed && !personOf(purse)) return { is: 'closed' };
      // Said twice, it's still one message. That it was said is noted before anybody writes to anybody, so two at the same moment are one, too.
      if (said.me === 'mail') { if (!codes) return { is: 'closed' }; if (isDone(purse + say)) return { is: 'sent' }; did(purse + say, 2 * EARLY); const { is, rule, why } = await codes.send({ to: said.to, purse, lang: said.lang }); return rule ? no(rule, is, why) : { is }; }
      if (said.me === 'how' || isDone(purse + say)) return how(purse);
      if (said.me !== 'in') {
        const theirs = personOf(purse); if (said.me === 'gone') forget(purse); leaves(said.me === 'gone' ? together(purse) : [purse]); all(said.me === 'out' ? 'DELETE FROM people WHERE purse = ?' : 'DELETE FROM people WHERE person = (SELECT person FROM people WHERE purse = ?)', purse); did(purse + say, 2 * EARLY);
        // Here it's gone by now, whatever Apple says. The code was made for whoever has just seen Apple's sheet, and it only counts for the account that goes.
        const told = how(purse); if (!code || !end || !theirs) return told;
        const { ended = false, why } = await end(code, number => scrambled(number) === theirs); if (!ended) no('account-not-ended', null, why); return { ...told, ended };
      }
      if (!isOpen(through)) return { is: 'closed' };
      const { number, told: instead } = await known({ ...said, through }, token, purse, pub, no); if (!number) return instead;
      const told = storage.transactionSync(() => join(purse, scrambled(number, through), no));
      if (told.is === 'in') for (const what of [purse + say, token].filter(Boolean)) did(what, OLD + AHEAD); return told;
    },
    /** What has had its time goes, and it says when the next will have. */
    tidy() { tidy(); const { people, came } = one('SELECT (SELECT min(seen) FROM people) AS people, (SELECT min(day) FROM came) AS came'), next = [people !== null && (people + LASTS) * DAY, came !== null && (came + 1) * DAY, codes?.tidy()].filter(Boolean); return next.length ? Math.min(...next) : null; },
  };
}
