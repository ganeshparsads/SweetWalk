// Notices when somebody we ask for things has had nothing for anybody for days. Trouble is mostly over by itself, so nobody hears of an hour of it.
// Only days are kept, so nobody can tell from it when somebody asked.
import { dayOf } from '../agent/dated.mjs';
import { Unreadable } from './parquet.mjs';

const DAY = 864e5;
/** Why somebody has nothing for us, in our own words. What anybody else says about it could have the address in it that was asked, and with that the key. */
export const whyOf = e => e instanceof Unreadable ? e.message : e instanceof SyntaxError ? 'nobody can read what it says' : Number.isInteger(e?.status) ? `it answers ${e.status}` : 'nobody answers';

/** `whose` says what each source is called for the owner, who hears of one that has been silent since the day before yesterday, once a day. What comes back is called with a source after every question, and with why when it had nothing. */
export function createSilence({ storage, whose, tell = () => {}, now = Date.now }) {
  const all = (q, ...v) => storage.sql.exec(q, ...v).toArray(); all('CREATE TABLE IF NOT EXISTS silent (part TEXT PRIMARY KEY, since INTEGER NOT NULL, told INTEGER NOT NULL) WITHOUT ROWID');
  return function heard(part, why) {
    if (!why) return void all('DELETE FROM silent WHERE part = ?', part); const t = Math.floor(now() / DAY); all('INSERT OR IGNORE INTO silent VALUES (?, ?, 0)', part, t);
    const [{ since, told }] = all('SELECT since, told FROM silent WHERE part = ?', part); if (t - since < 2 || told === t) return;
    all('UPDATE silent SET told = ? WHERE part = ?', t, part); tell({ what: whose[part], rule: 'source-silent', input: { since: dayOf(since), why } });
  };
}
