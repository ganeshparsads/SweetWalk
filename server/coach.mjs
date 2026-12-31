// What the coach remembers of somebody, for whoever has switched it on: what they've said about themselves, each time they went or passed, and what it suggested. agent/coach.mjs makes something of it.
// A phone proves who it is with its own key, the one that signs its yeses. So there's no way to say or ask anything for another phone, and no number here that somebody could guess. Phones of one person share what's here, as they share a week (people.mjs).
// There's never a name, a place, an hour or what somebody typed. It's a kind of place, a part of the day and how far. All of it goes when they say so, when they delete their account, and by itself after half a year without a word.
import { MOST, countOf, isNow, isProfile, isStroll } from '../agent/coach.mjs';
import { only } from '../agent/choose.mjs';
import { EARLY, LETTER, isTime, purseFrom, signer } from './yes.mjs';

const DAY = 86_400_000;
/** The longest text a phone signs for this. Twelve walks and everything about somebody fit in. */
export const LONGEST = LETTER;
/** After so many days without a word everything about somebody goes. */
export const LASTS = 180;
/** The most that's kept for one phone, what one can say and ask in a day, and how many new ones can come along in a day. */
export const LIMITS = { strolls: 1000, heard: 200, asked: 12, fresh: 1000, nudges: 60 };

/** The one way to write it down: keys in order at every depth, and nothing between them. */
export const write = v => Array.isArray(v) ? `[${v.map(write).join(',')}]` : v !== null && typeof v === 'object' ? `{${Object.keys(v).sort().map(k => `${JSON.stringify(k)}:${write(v[k])}`).join(',')}}` : JSON.stringify(v);
const HEAR = { v: v => v === 1, at: isTime, coach: w => w === 'hear', now: isNow, profile: isProfile, strolls: v => Array.isArray(v) && v.length <= MOST.strolls && v.every(isStroll) && new Set(v.map(s => s.id)).size === v.length }, GONE = { v: v => v === 1, at: isTime, coach: w => w === 'gone' };
/** What a signed text says, or null when it isn't one of these. No yes and nothing about an account says `coach`, so nobody can take one for the other. */
export function read(say) {
  let said; try { said = JSON.parse(say); } catch { return null; }
  if (!only(said, said?.coach === 'gone' ? GONE : HEAR, ['profile']) || write(said) !== say) return null;
  // Nobody has been anywhere tomorrow.
  return said.coach === 'gone' || said.strolls.every(s => { const ago = countOf(said.now.day) - countOf(s.day); return ago >= 0 && ago <= MOST.back; }) ? said : null;
}

/** `think` is the coach, `purseOf` makes what's kept of a phone's number, and `together` says which of those are the same person's. The number itself is never written down. */
export function createKeeper({ storage, think, purseOf = purse => purse, together = purse => [purse], now = Date.now }) {
  const all = (q, ...v) => storage.sql.exec(q, ...v).toArray(), one = (q, ...v) => all(q, ...v)[0], today = () => Math.floor(now() / DAY), marks = its => its.map(() => '?').join(', ');
  all('CREATE TABLE IF NOT EXISTS coached (purse TEXT PRIMARY KEY, profile TEXT, since INTEGER NOT NULL, seen INTEGER NOT NULL, heard INTEGER NOT NULL, asked INTEGER NOT NULL) STRICT, WITHOUT ROWID');
  all('CREATE TABLE IF NOT EXISTS strolls (purse TEXT NOT NULL, id TEXT NOT NULL, day INTEGER NOT NULL, said TEXT NOT NULL, PRIMARY KEY (purse, id)) STRICT, WITHOUT ROWID');
  all('CREATE TABLE IF NOT EXISTS nudges (purse TEXT NOT NULL, day INTEGER NOT NULL, kind TEXT NOT NULL, minutes INTEGER NOT NULL, PRIMARY KEY (purse, day)) STRICT, WITHOUT ROWID');
  const TABLES = ['strolls', 'nudges', 'coached'], drop = purses => { if (purses.length) storage.transactionSync(() => { for (const table of TABLES) all(`DELETE FROM ${table} WHERE purse IN (${marks(purses)})`, ...purses); }); };
  /** Who has just had everything forgotten, for as long as something they signed before that could still come in. */
  const gone = new Map();
  function tidy() {
    drop(all('SELECT purse FROM coached WHERE seen <= ? LIMIT 50', today() - LASTS).map(r => r.purse));
    all('DELETE FROM strolls WHERE day < ?', today() - MOST.back); all('DELETE FROM nudges WHERE day <= ?', today() - LIMITS.nudges); for (const [purse, until] of gone) if (until < now() - 2 * EARLY) gone.delete(purse);
  }
  /** Puts away what a phone says. The same walk said again takes the place of the first, because by then they may have said whether it was worth it. False when there's no room for anybody new today. */
  function keep(purse, { profile, strolls }) {
    const was = one('SELECT seen, heard, asked FROM coached WHERE purse = ?', purse), isToday = was?.seen === today(), heard = isToday ? was.heard : 0, some = strolls.slice(0, Math.max(0, LIMITS.heard - heard));
    if (!was && one('SELECT count(*) AS n FROM coached WHERE since = ?', today()).n >= LIMITS.fresh) return false;
    all('INSERT INTO coached VALUES (?, ?, ?, ?, ?, 0) ON CONFLICT (purse) DO UPDATE SET profile = coalesce(excluded.profile, profile), seen = excluded.seen, heard = excluded.heard, asked = ?', purse, profile ? write(profile) : null, today(), today(), heard + some.length, isToday ? was.asked : 0);
    for (const { id, day, ...said } of some) all('INSERT OR REPLACE INTO strolls VALUES (?, ?, ?, ?)', purse, id, countOf(day), write(said));
    if (some.length) all('DELETE FROM strolls WHERE purse = ? AND id NOT IN (SELECT id FROM strolls WHERE purse = ? ORDER BY day DESC, id LIMIT ?)', purse, purse, LIMITS.strolls);
    return true;
  }
  /** All that's known about somebody, from all of their phones. What this phone says about them goes before what another one did. */
  function known(purse, day) {
    const its = together(purse), dayOf = n => new Date(n * DAY).toISOString().slice(0, 10), profile = one(`SELECT profile FROM coached WHERE purse IN (${marks(its)}) AND profile IS NOT NULL ORDER BY purse = ? DESC, seen DESC, purse`, ...its, purse)?.profile;
    const strolls = all(`SELECT id, day, said FROM strolls WHERE purse IN (${marks(its)}) ORDER BY day DESC, id LIMIT ?`, ...its, LIMITS.strolls).reverse().map(({ id, day, said }) => ({ id, day: dayOf(day), ...JSON.parse(said) }));
    const nudges = all(`SELECT day, kind, minutes FROM nudges WHERE purse IN (${marks(its)}) AND day < ? ORDER BY day DESC LIMIT 7`, ...its, day).reverse().map(n => ({ ...n, went: strolls.some(s => s.did === 'went' && s.kind === n.kind && [0, 1].includes(countOf(s.day) - n.day)) }));
    return { profile: profile ? JSON.parse(profile) : null, strolls, nudges };
  }
  const forget = (purse, at = now()) => { const its = together(purse); drop(its); for (const p of its) gone.set(p, at); };

  return {
    /** What a phone says, signed with its own key. It hears what to go for, or that it's all forgotten. Null is what nonsense gets. */
    async ask({ say, key, sig }) {
      const pub = signer({ say, key, sig }, LONGEST), said = pub && read(say); if (!said || Math.abs(now() - Date.parse(said.at)) > EARLY) return null; tidy();
      const purse = purseOf(purseFrom(pub)); if (said.coach === 'gone') { forget(purse, Date.parse(said.at)); return { is: 'gone' }; }
      // Its clock may be a day off from ours, wherever it is. Not more.
      if (Math.abs(countOf(said.now.day) - today()) > 1) return null;
      // Something they'd signed before they had it all forgotten doesn't bring anything back.
      if ((gone.get(purse) ?? -Infinity) >= Date.parse(said.at)) return { is: 'gone' };
      if (!storage.transactionSync(() => keep(purse, said))) return { is: 'enough' };
      const mayAsk = one('SELECT asked FROM coached WHERE purse = ?', purse).asked < LIMITS.asked; if (mayAsk) all('UPDATE coached SET asked = asked + 1 WHERE purse = ?', purse);
      const day = countOf(said.now.day), plan = await think({ ...known(purse, day), now: said.now }, mayAsk);
      // It may have been forgotten while the model was thinking. Then nothing is written about them any more.
      if (one('SELECT purse FROM coached WHERE purse = ?', purse)) all('INSERT OR REPLACE INTO nudges VALUES (?, ?, ?, ?)', purse, day, plan.next.kind, plan.next.minutes);
      return plan;
    },
    /** Everything about somebody, on all their phones. Whoever deletes their account asks for that too (people.mjs). */
    forget: purse => forget(purse),
    /** What has had its time goes, and it says when the next will have. */
    tidy() {
      tidy(); const { seen, day, nudge } = one('SELECT (SELECT min(seen) FROM coached) AS seen, (SELECT min(day) FROM strolls) AS day, (SELECT min(day) FROM nudges) AS nudge');
      const next = [seen !== null && seen + LASTS, day !== null && day + MOST.back + 1, nudge !== null && nudge + LIMITS.nudges].filter(Boolean); return next.length ? Math.max(Math.min(...next), today() + 1) * DAY : null;
    },
  };
}
