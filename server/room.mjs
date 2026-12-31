// How much of Swytchcode's plan is used, and by what. It has a number of calls a month for everybody, and somebody who plays all day mustn't leave a real walk without any. Only calls that nothing stopped count.
// It's kept with the order book, because a limit that starts again after every sleep is no limit. Of the days before only the sums stay. Which phone and which trip it was is a fingerprint, and it's gone a day later.
import { createHash, createHmac, randomBytes } from 'node:crypto';
import { network } from './address.mjs';

/** What Swytchcode's plan has in a month. Ours is the Business plan. This is the one place that says so, and whoever has a smaller one begins here (docs/runner.md, "With a free account"). */
export const MONTH = 1_000_000;
/** The most that practice and tricks together may use, in a day and in a month. */
export const MOST = { day: 3000, month: 40_000 };
/** What each step of a practice walk can use at most (test/room.test.mjs counts them): the look, a yes to an order, a yes to a table with holding it and giving it back, setting off with the order, and calling that off. A trick only needs what comes before it: a yes, a look at the weather, and setting off. */
export const COSTS = { look: 5, yes: 1, table: 3, off: 3, stop: 1 }, WALK = 10, TRICK = 3;
/** Tricks are as good without a call, and a walk can't go without, so tricks leave this much for walks. */
export const FOR_WALKS = { day: 120 * WALK, month: 1600 * WALK };
/** How often in a day one phone can walk and play, and how many tricks everybody together can. */
export const EACH = { walk: 25, trick: 100 }, TRICKS = 5000;
/** Whose the month's calls are. Practice, places' websites and emails each have a share, and all the rest is for real walks, which may also have what the others don't use.
 *  Websites have two rules of their own, which say no after 1,500 in a day and after 5,000 in seven days (r4-cards-few-a-day, and r4-cards-few-a-month, whose name is the one the app knows). The longest month is four weeks and three days, so that's four times 5,000 and three times 1,500 at most. Emails slow down after 1,000 (gate/report.mjs), and then it's one a day. */
const OTHERS = { practice: MOST.month, sites: 24_500, mail: 1031 };
/** What we allow ourselves besides real walks. */
export const ALLOWED = Object.values(OTHERS).reduce((sum, n) => sum + n, 0), SHARES = { ...OTHERS, walks: MONTH - ALLOWED };
/** Nobody's walk begins with the last of them, so whoever has said yes to something by then gets all the way: five more calls for an order and three for a table.
 *  And from how much on the owner should know. That's about three quarters of what we allow ourselves, and not of the plan: with a plan this big something could run wild for weeks before anybody heard of it. */
export const KEPT = 1000, WARNS = 50_000;
/** What the page for tricks in a browser (edge/try.mjs) gets at most: tricks for one visitor and for all of them in a day, and half of the calls that tricks may use. A visitor is a whole network, and in an office or at an event several people share one, so there are plenty. Without a call a trick costs next to nothing.
 *  It's counted by itself, so however many play there, phones have all of their own tricks and the other half of the calls. */
export const WEB = { each: 100, tricks: 5000, day: (MOST.day - FOR_WALKS.day) / 2, month: (MOST.month - FOR_WALKS.month) / 2 };
const print = s => createHash('sha256').update(`room ${s}`).digest('hex').slice(0, 24);

/** `free` is for a computer where no call goes out. Then only a phone's own limits count. */
export function createRoom({ storage, now = Date.now, free = false }) {
  const all = (q, ...v) => storage.sql.exec(q, ...v).toArray(), one = (q, ...v) => all(q, ...v)[0];
  for (const table of ['used_calls (day TEXT PRIMARY KEY, calls INTEGER)', 'guests (trip TEXT PRIMARY KEY, day TEXT, phone TEXT, kind TEXT, used INTEGER, held INTEGER, place TEXT, yes TEXT, gone INTEGER)', 'salts (day TEXT PRIMARY KEY, salt TEXT)', 'month_calls (month TEXT, use TEXT, calls INTEGER, PRIMARY KEY (month, use))']) all(`CREATE TABLE IF NOT EXISTS ${table}`);
  // Ten thousand can play in a day. Without these every ask would read all of their rows several times, and whoever keeps asking after they've had enough would slow everybody down.
  for (const index of ['guests_who ON guests (kind, phone)', 'guests_day ON guests (day)']) all(`CREATE INDEX IF NOT EXISTS ${index}`);
  /** What's over for good is added up and forgotten. */
  const today = () => {
    const is = new Date(now()).toISOString().slice(0, 10); all("INSERT INTO used_calls SELECT iif(kind = 'web', day || ' web', day), sum(max(used, held)) FROM guests WHERE day < ? GROUP BY 1 ON CONFLICT (day) DO UPDATE SET calls = calls + excluded.calls", is);
    all('DELETE FROM guests WHERE day < ?', is); all('DELETE FROM salts WHERE day < ?', is); for (const [table, when] of [['used_calls', 'day'], ['month_calls', 'month']]) all(`DELETE FROM ${table} WHERE ${when} < ?`, is.slice(0, 7)); return is;
  };
  /** By everybody together, or only by the page in a browser. */
  const used = (web = false) => { const is = today(), { n: day } = one(`SELECT coalesce(sum(max(used, held)), 0) AS n FROM guests${web ? " WHERE kind = 'web'" : ''}`); return { day, month: day + one(`SELECT coalesce(sum(calls), 0) AS n FROM used_calls WHERE day >= ?${web ? " AND day LIKE '% web'" : ''}`, is.slice(0, 7)).n }; };
  const fits = (n, left = { day: 0, month: 0 }) => { const u = used(); return free || (u.day + n + left.day <= MOST.day && u.month + n + left.month <= MOST.month && room.month().all + n <= MONTH - KEPT); };
  const count = (kind, phone) => (phone === undefined ? one('SELECT count(*) AS n FROM guests WHERE kind = ?', kind) : one('SELECT count(*) AS n FROM guests WHERE kind = ? AND phone = ?', kind, print(phone))).n, known = trip => one('SELECT * FROM guests WHERE trip = ?', print(trip));
  const come = (trip, phone, kind, held) => all('INSERT INTO guests VALUES (?, ?, ?, ?, 0, ?, ?, ?, 0)', print(trip), today(), print(phone), kind, held, '', '');

  const room = {
    used,
    /** What has had its time goes, and it says when the next will have: a day's guests at midnight, and a month's sums when the month is over. */
    tidy() { const is = today(), [y, m, d] = is.split('-').map(Number); return one('SELECT 1 FROM guests UNION SELECT 1 FROM salts') ? Date.UTC(y, m - 1, d + 1) : one('SELECT 1 FROM used_calls UNION SELECT 1 FROM month_calls') ? Date.UTC(y, m, 1) : null; },
    /** One more call that really went out: for a walk, for places' websites or for an email. What practice takes is counted below, before it begins. Only the sum is kept, and nothing about whose it was. */
    went(use) { if (!free) all('INSERT INTO month_calls VALUES (?, ?, 1) ON CONFLICT (month, use) DO UPDATE SET calls = calls + 1', today().slice(0, 7), use); },
    /** What this month has come to, for each use and in all. */
    month() {
      const is = today().slice(0, 7), each = { practice: used().month, sites: 0, mail: 0, walks: 0 }; for (const { use, calls } of all('SELECT use, calls FROM month_calls WHERE month = ?', is)) if (Object.hasOwn(each, use)) each[use] += calls;
      return { ...each, all: Object.values(each).reduce((sum, n) => sum + n, 0) };
    },
    /** Whether anybody's real walk can still begin this month. */
    begins: () => free || room.month().all < MONTH - KEPT,
    /** What the owner should hear about it, each once a month: that most of it is used, and that nobody can order any more. */
    passed() {
      const m = room.month(), is = today().slice(0, 7); if (free) return [];
      return [['month-nearly-over', m.all >= WARNS], ['month-used-up', !room.begins()]].filter(([rule, now]) => now && one('INSERT OR IGNORE INTO month_calls VALUES (?, ?, 0) RETURNING use', is, rule)).map(([rule]) => ({ rule, month: m }));
    },
    /** Whether this phone could go for a whole walk now. */
    walks: phone => { today(); return count('walk', phone) < EACH.walk && fits(WALK); },
    /** One ask of a practice walk. The first keeps room for all of it, and a yes that changes for what's still to come after that, so nobody is stopped halfway. False when there's no room to begin, or for one more yes. */
    step({ do: what, trip, place, yes }, phone) {
      today(); if (!known(trip)) { if (what !== 'go') return true; if (!room.walks(phone)) return false; come(trip, phone, 'walk', WALK); }
      const had = known(trip), where = place ? print(JSON.stringify(place)) : had.place, agreed = yes ? print(yes.say) : had.yes, gone = what === 'off' || had.gone;
      const more = { go: (where !== had.place ? COSTS.look : 0) + (agreed === had.yes ? 0 : /"to":"book"/.test(yes.say) ? COSTS.table : COSTS.yes + (gone ? COSTS.off : 0)), off: had.gone ? 0 : COSTS.off, stop: had.place ? COSTS.stop : 0 }[what] ?? 0, after = had.used + more;
      const needs = after + (gone ? 0 : COSTS.off) + COSTS.stop, held = Math.max(had.held, had.used); if (what === 'go' && needs > held && !fits(needs - held)) return false;
      // One that was called off gives back what's left, and starts again with a look.
      all('UPDATE guests SET used = ?, held = ?, place = ?, yes = ?, gone = ? WHERE trip = ?', after, what === 'stop' ? 0 : Math.max(had.held, needs), what === 'stop' ? '' : where, agreed, +gone, had.trip); return true;
    },
    /** Whether a trick can be played, and whether Swytchcode's server can be asked about it too. `kind` is `web` for one that's played in a browser. */
    trick(trip, phone, kind = 'trick') {
      today(); if (known(trip)) return { plays: true, live: false }; const web = kind === 'web'; if (count(kind, phone) >= (web ? WEB.each : EACH.trick) || count(kind) >= (web ? WEB.tricks : TRICKS)) return { plays: false, live: false };
      const theirs = web ? used(true) : null, live = !free && fits(TRICK, FOR_WALKS) && (!web || (theirs.day + TRICK <= WEB.day && theirs.month + TRICK <= WEB.month)); come(trip, phone, kind, live ? TRICK : 0); return { plays: true, live };
    },
    /** What kind of trip that was today: a walk, a trick, or one in a browser. */
    kind: trip => { today(); return known(trip)?.kind ?? null; },
    /** Somebody in a browser has no number of their own, so for a day they're where they come from, mixed with something random. That's thrown away at midnight, and then not even we could find out who it was by trying every address there is. The address itself is never written down.
     *  It's their network that counts (address.mjs), because at home everybody has more addresses than there are tricks. */
    visitor(address) {
      const is = today(); all('INSERT OR IGNORE INTO salts VALUES (?, ?)', is, randomBytes(32).toString('hex'));
      return createHmac('sha256', one('SELECT salt FROM salts WHERE day = ?', is).salt).update(network(address)).digest('hex');
    },
  };
  return room;
}
