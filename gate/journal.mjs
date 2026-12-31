// The log of attempts that were stopped. Lines are only ever added. Each carries a fingerprint of itself and of the one before, so changing one, or taking one out, shows.
// A flood fills nothing and hides nothing: after so many lines about one purse and one kind of attempt in an hour the rest are counted, and a kind nobody has seen that hour always gets a line of its own.
import { createHash } from 'node:crypto';

const HOUR = 3600_000, DAY = 24 * HOUR;
/** How long a line stays. */
export const STAYS = 30 * DAY;
/** Lines in an hour: for one purse and one kind, and for one kind whoever it was. And how many the whole log has room for. Once it's full, each kind gets one an hour with a number on it. */
export const EACH = 20, KIND = 200, MOST = 10_000;
export const START = '0'.repeat(64);

export const fingerprint = (before, { seq, at, what, rule, level, who, input, times }) => createHash('sha256').update(JSON.stringify([before, seq, at, what, rule, level, who, input, times])).digest('hex');
/** The first line that isn't as it was written, or null when all are. `from` is the line before the first of them. `last` is one that somebody kept elsewhere, so an end that's missing shows too, and so does a whole new log. */
export function changed(lines, { from = { seq: 0, print: START }, last } = {}) {
  let { print, seq } = from; if (last && last.seq === seq && last.print !== print) return seq;
  for (const line of lines) { if (line.seq !== ++seq || line.print !== fingerprint(print, line)) return seq; ({ print } = line); if (last?.seq === seq && last.print !== print) return seq; }
  return last && last.seq > seq ? seq + 1 : null;
}

const SCHEMA = [
  'CREATE TABLE IF NOT EXISTS attempts (seq INTEGER PRIMARY KEY, at INTEGER NOT NULL, what TEXT NOT NULL, rule TEXT NOT NULL, level TEXT NOT NULL, who TEXT, input TEXT NOT NULL CHECK (length(input) <= 400), times INTEGER NOT NULL CHECK (times > 0), print TEXT NOT NULL) STRICT',
  // The last line that was let go because its time was up. The oldest one left is joined to it.
  'CREATE TABLE IF NOT EXISTS gone (one INTEGER PRIMARY KEY CHECK (one = 1), seq INTEGER NOT NULL, print TEXT NOT NULL) STRICT', `INSERT OR IGNORE INTO gone VALUES (1, 0, '${START}')`,
  'CREATE TABLE IF NOT EXISTS lately (hour INTEGER NOT NULL, kind TEXT NOT NULL, who TEXT NOT NULL, lines INTEGER NOT NULL, more INTEGER NOT NULL, input TEXT NOT NULL, PRIMARY KEY (hour, kind, who)) STRICT',
  'CREATE TABLE IF NOT EXISTS emails (at INTEGER NOT NULL, through INTEGER NOT NULL, kinds TEXT NOT NULL) STRICT', 'CREATE TABLE IF NOT EXISTS mailing (one INTEGER PRIMARY KEY CHECK (one = 1), failures INTEGER NOT NULL, until INTEGER NOT NULL) STRICT',
  // Beside it and not in it, so that a version from before this was written down can go on using the other one.
  'CREATE TABLE IF NOT EXISTS unsent (one INTEGER PRIMARY KEY CHECK (one = 1), why TEXT NOT NULL CHECK (length(why) <= 20)) STRICT',
  "CREATE TRIGGER IF NOT EXISTS attempts_stay BEFORE UPDATE ON attempts BEGIN SELECT RAISE(ABORT, 'A line is never changed'); END",
  "CREATE TRIGGER IF NOT EXISTS attempts_last BEFORE DELETE ON attempts WHEN OLD.seq > (SELECT seq FROM gone) BEGIN SELECT RAISE(ABORT, 'A line only goes when its time is up'); END",
  "CREATE TRIGGER IF NOT EXISTS attempts_in_order BEFORE INSERT ON attempts WHEN NEW.seq <> (SELECT max(coalesce((SELECT max(seq) FROM attempts), 0), (SELECT seq FROM gone))) + 1 BEGIN SELECT RAISE(ABORT, 'One line after another'); END",
  "CREATE TRIGGER IF NOT EXISTS gone_joined BEFORE UPDATE ON gone WHEN NOT EXISTS (SELECT 1 FROM attempts WHERE seq = NEW.seq AND print = NEW.print) BEGIN SELECT RAISE(ABORT, 'It has to be a line that was there'); END",
];
const kindOf = l => JSON.stringify([l.what, l.rule]);

export function createJournal({ storage, now = Date.now }) {
  const all = (q, ...v) => storage.sql.exec(q, ...v).toArray(), one = (q, ...v) => all(q, ...v)[0], gone = () => ({ ...one('SELECT seq, print FROM gone') });
  for (const line of SCHEMA) all(line);
  const add = line => { const { seq, print } = one('SELECT seq, print FROM attempts ORDER BY seq DESC LIMIT 1') ?? gone(), next = { seq: seq + 1, ...line }; all('INSERT INTO attempts (seq, at, what, rule, level, who, input, times, print) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)', next.seq, line.at, line.what, line.rule, line.level, line.who, line.input, line.times, fingerprint(print, next)); };
  const size = () => (one('SELECT max(seq) AS seq FROM attempts').seq ?? gone().seq) - gone().seq;
  /** What was only counted becomes a line, with how many there were and the last thing they sent. */
  const counted = (at, before, levelOf) => { for (const { hour, kind, who, more, input } of all('SELECT * FROM lately WHERE hour < ? AND more > 0 ORDER BY hour, kind, who', before)) { const [what, rule] = JSON.parse(kind); add({ at, what, rule, level: levelOf(rule), who: who || null, input, times: more }); all('UPDATE lately SET more = 0 WHERE hour = ? AND kind = ? AND who = ?', hour, kind, who); } };

  return {
    /** Writes one down, or counts it. All of it or nothing. */
    write(line, levelOf) {
      storage.transactionSync(() => {
        const hour = Math.floor(line.at / HOUR), kind = kindOf(line), who = line.who ?? ''; counted(line.at, hour, levelOf); all('DELETE FROM lately WHERE hour < ?', hour);
        const theirs = one('SELECT lines FROM lately WHERE hour = ? AND kind = ? AND who = ?', hour, kind, who), { lines, people } = one('SELECT coalesce(sum(lines), 0) AS lines, count(*) AS people FROM lately WHERE hour = ? AND kind = ?', hour, kind), fits = (theirs?.lines ?? 0) < EACH && lines < (size() < MOST ? KIND : 1);
        if (fits) add(line);
        // Too many people to count one by one are counted together.
        all('INSERT INTO lately VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT (hour, kind, who) DO UPDATE SET lines = lines + excluded.lines, more = more + excluded.more, input = excluded.input', hour, kind, fits || theirs || people < KIND ? who : '', +fits, fits ? 0 : line.times, line.input);
      });
    },
    /** Writes down what was counted so far, for somebody who's about to read it. */
    count(levelOf) { storage.transactionSync(() => counted(now(), 9e15, levelOf)); },
    since: (seq, most = 1000) => all('SELECT * FROM attempts WHERE seq > ? ORDER BY seq LIMIT ?', seq, most).map(l => ({ ...l })), gone,
    /** Lines whose time is up go, oldest first, and the last of them leaves its fingerprint. What was only counted becomes a line when its hour is over. It says when there's something to do again. */
    tidy(levelOf) {
      const at = now(), hour = Math.floor(at / HOUR);
      storage.transactionSync(() => {
        counted(at, hour, levelOf); all('DELETE FROM lately WHERE hour < ?', hour); all('DELETE FROM emails WHERE at <= ? AND at < (SELECT max(at) FROM emails)', at - STAYS);
        const until = one('SELECT max(seq) AS seq FROM attempts WHERE seq < coalesce((SELECT min(seq) FROM attempts WHERE at > ?), 9e15)', at - STAYS).seq; if (!until) return;
        all('UPDATE gone SET (seq, print) = (SELECT seq, print FROM attempts WHERE seq = ?)', until); all('DELETE FROM attempts WHERE seq <= ?', until);
      });
      const oldest = one('SELECT min(at) AS at FROM attempts').at, next = [oldest && oldest + STAYS, one('SELECT 1 FROM lately WHERE more > 0') && (hour + 1) * HOUR].filter(Boolean); return next.length ? Math.min(...next) : null;
    },
    /** The first line that isn't as it was written, or null. A page at a time, so a long log doesn't have to fit in memory. */
    inspect(page = 1000) { for (let from = gone(); ;) { const lines = this.since(from.seq, page), bad = changed(lines, { from }); if (bad) return bad; if (lines.length < page) return null; from = lines.at(-1); } },
    /** Emails that have gone, oldest first: the last day's, and always the latest one. */
    emails: after => all('SELECT * FROM emails WHERE at > ? OR at = (SELECT max(at) FROM emails) ORDER BY at', after).map(e => ({ ...e, kinds: JSON.parse(e.kinds) })),
    emailed({ at, through, kinds }) { all('INSERT INTO emails VALUES (?, ?, ?)', at, through, JSON.stringify(kinds)); this.works(); },
    /** How often in a row an email didn't go, and until when there's no point in trying. */
    mailing: () => ({ failures: 0, until: 0, ...one('SELECT failures, until FROM mailing') }), failed(failures, until, why = 'other') { all('INSERT OR REPLACE INTO mailing VALUES (1, ?, ?)', failures, until); all('INSERT OR REPLACE INTO unsent VALUES (1, ?)', why); },
    /** Why the last one didn't, in one word of ours (unsent.mjs), and that sending works again. */
    unsent: () => one('SELECT why FROM unsent')?.why ?? null, works() { all('DELETE FROM mailing'); all('DELETE FROM unsent'); },
  };
}
