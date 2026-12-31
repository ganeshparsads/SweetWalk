// The order book: every yes that's waiting to be acted on, and every order and table a shop was asked for because of one.
// An entry is written before the shop is asked, so whoever dies in between leaves a trace. Only a clear no from the shop frees the money again: no answer doesn't.
// It believes nobody. What opens an entry is a yes this book has seen signed by itself, and then exactly what that yes says. What the asker claims about it is only compared.
// A yes in advance is kept here too (permit.mjs). It opens nothing by itself: an order under it has a signed yes of its own, and it only goes in while the one in advance still counts.
// At Cloudflare it lives in the object of edge/inside.mjs and not in the container, because the container reads strangers' pages. On your computer it's beside the runner. Its storage, its clock and whom it tells are handed in.
import { check as checkPermit } from './permit.mjs';
import { EARLY, LASTS, check, isSquare, read, shopOf } from './yes.mjs';

const HOUR = 3600_000, DAY = 24 * HOUR, WEEK = 7 * DAY;
/** How long an entry stays after the last thing that happened to it. The week's limit looks back seven days. */
export const KEPT = 8 * DAY;
/** What a rule of Swytchcode's says and where it stops, by the name it has there. The book counts for itself, by the same numbers, and test/book.test.mjs holds the two together. */
export const LIMITS = { 'r3-order-cap': 2500, 'r3-week-cap': 20_000, 'r3-told-past-fifty': 5000, 'r3-week-everyone': 100_000, 'r3-few-bookings': 3, 'r3-few-people': 8 };
export const WHY = {
  'r9-your-yes': 'Not without your yes', 'r9-exactly-your-yes': 'Not what you said yes to', 'r9-one-yes': 'A yes counts once', 'yes-too-old': 'That yes is too old', 'r9-permit-in-force': "You haven't said it may order by itself", 'r9-within-the-permit': 'More than you let it order by itself',
  'r3-known-price': 'No order without a price', 'r3-order-cap': 'At most $25 an order', 'r3-own-week': 'More than you let it spend in a week', 'r3-week-cap': 'At most $200 in seven days', 'r3-told-past-fifty': "Past $50 in a week only if you've been told", 'r3-week-everyone': 'At most $1,000 in seven days at one shop, for everyone together', 'r3-one-order': 'One order a trip',
  'r3-costs-nothing': 'Only what costs nothing', 'r3-few-people': 'At most eight people', 'r3-one-booking': 'One table or spot a trip', 'r3-few-bookings': 'At most three tables or spots a day',
};
/** What an entry can become. Nothing ever goes back, except that a shop can say no to calling something off, and then it's still there. One that's unpaid is the shop's to sell once somebody has paid for it on Square's own page (till.mjs). */
export const NEXT = { placing: ['unpaid', 'placed', 'refused', 'unclear'], unpaid: ['placed', 'refused', 'unclear'], unclear: ['placed', 'refused'], placed: ['cancelling'], cancelling: ['cancelled', 'placed'], refused: [], cancelled: [] };
const KINDS = { order: 'r3-one-order', book: 'r3-one-booking' }, STATES = Object.keys(NEXT), either = all => all.map(s => `'${s}'`).join(', ');

const AGREED = "yes TEXT NOT NULL, trip TEXT NOT NULL, kind TEXT NOT NULL CHECK (kind IN ('order', 'book')), purse TEXT NOT NULL, shop TEXT NOT NULL, items TEXT NOT NULL, cents INTEGER NOT NULL, what TEXT NOT NULL, starts TEXT NOT NULL, party INTEGER NOT NULL, under TEXT NOT NULL DEFAULT ''";
/** What SQLite itself won't let anybody do, whatever the code above it says. `under` is the yes in advance that an order was made under, and empty when somebody tapped for it. `till` is what kind of money it's paid with, a cart at a real restaurant, and empty at a made-up shop. `carts` is whether the phone knows the page that a cart at a real restaurant has. */
const TABLES = {
  yeses: `(${AGREED}, week INTEGER NOT NULL, told INTEGER NOT NULL DEFAULT 0, minutes INTEGER NOT NULL DEFAULT 0, gone INTEGER NOT NULL DEFAULT 0, pays INTEGER NOT NULL DEFAULT 0, carts INTEGER NOT NULL DEFAULT 0, given INTEGER NOT NULL, off INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (trip, kind)) STRICT`,
  entries: `(${AGREED}, till TEXT NOT NULL DEFAULT '' CHECK (till IN ('', 'test', 'live', 'cart')), carts INTEGER NOT NULL DEFAULT 0, state TEXT NOT NULL CHECK (state IN (${either(STATES)})), id TEXT NOT NULL DEFAULT '', number TEXT NOT NULL DEFAULT '', ready TEXT NOT NULL DEFAULT '', opened INTEGER NOT NULL, changed INTEGER NOT NULL, PRIMARY KEY (yes), CHECK (cents BETWEEN 0 AND ${LIMITS['r3-order-cap']}), CHECK (under = '' OR kind = 'order')) STRICT`,
  // One a phone. What was turned off stays for as long as an old word from that phone could still count, so that can't turn it on again.
  permits: `(purse TEXT NOT NULL PRIMARY KEY, id TEXT NOT NULL, each INTEGER NOT NULL, given INTEGER NOT NULL, until INTEGER NOT NULL, off INTEGER NOT NULL DEFAULT 0) STRICT, WITHOUT ROWID`,
}, SCHEMA = [
  "CREATE UNIQUE INDEX IF NOT EXISTS one_a_trip ON entries (trip, kind) WHERE state <> 'refused'",
  'DROP TRIGGER IF EXISTS first', "CREATE TRIGGER first BEFORE INSERT ON entries WHEN NEW.state <> 'placing' BEGIN SELECT RAISE(ABORT, 'It starts before the shop is asked'); END",
  'DROP TRIGGER IF EXISTS forward', `CREATE TRIGGER forward BEFORE UPDATE OF state ON entries WHEN NEW.state <> OLD.state AND NOT (${STATES.filter(s => NEXT[s].length).map(s => `OLD.state = '${s}' AND NEW.state IN (${either(NEXT[s])})`).join(' OR ')}) BEGIN SELECT RAISE(ABORT, 'It only goes forward'); END`,
  'DROP TRIGGER IF EXISTS agreed', "CREATE TRIGGER agreed BEFORE UPDATE OF yes, trip, kind, purse, shop, items, cents, what, starts, party, under, till, carts, opened ON entries BEGIN SELECT RAISE(ABORT, 'What was agreed stays as it was'); END",
];

/** The week's limit a phone claims, as far as it counts: whole dollars, and no more than anybody may spend. Anything else is no limit they set, so nothing is ordered. */
export const limit = v => Number.isInteger(v) && v >= 0 && v % 100 === 0 && v <= LIMITS['r3-week-cap'] ? v : 0;
const word = v => typeof v === 'string' ? v : '', iso = at => `${new Date(at).toISOString().slice(0, 19)}Z`;
/** What somebody said yes to, as one text, so two of them are the same or they aren't. */
const exactly = ({ trip, shop, items = [], cents, what = '', starts = '', party = 0, under = '' }) => JSON.stringify([trip, shop, items, cents, what, starts, party, under]);
/** What of it may be shown to the owner. */
const about = ({ kind, shop, items, cents, what, starts, party, under }) => kind === 'book' ? { shop, what, starts, party } : { shop, items, cents, ...(under && { by_itself: true }) };
/** These shops are made up and take no real money, so there a yes in advance counts without an account. */
const isMadeUp = shop => /\.example$/.test(shop);

/** `purseOf` makes what the rules know a purse by. `tell` hears of everything that wasn't right. `tillAt` says what kind of money a shop is paid with, or nothing for one that just sells. `together` has every purse that shares a week with one, and that one too, and `isIn` says whether somebody has signed in on that phone (people.mjs). `phoned` is what the calls of some purses take out of their week (calls.mjs). */
export function createBook({ storage, purseOf, now = Date.now, tell = () => {}, tillAt = () => '', together = purse => [purse], isIn = () => false, phoned = () => 0 }) {
  const all = (q, ...v) => storage.sql.exec(q, ...v).toArray(), one = (q, ...v) => all(q, ...v)[0], agreed = (q, ...v) => { const r = one(q, ...v); return r && { ...r, items: JSON.parse(r.items) }; };
  /** A table that an older version made is made again the way it is now, with everything that's in it. So a book that's there already comes along by itself. */
  storage.transactionSync(() => {
    const columns = name => all(`PRAGMA table_info(${name})`).map(c => c.name);
    for (const [name, now] of Object.entries(TABLES)) {
      const had = one("SELECT sql FROM sqlite_master WHERE type = 'table' AND name = ?", name)?.sql; if (had?.slice(had.indexOf('(')) === now) continue;
      all(`CREATE TABLE fresh ${now}`); if (had) { const old = columns(name), both = columns('fresh').filter(c => old.includes(c)).join(', '); all(`INSERT INTO fresh (${both}) SELECT ${both} FROM ${name}`); all(`DROP TABLE ${name}`); } all(`ALTER TABLE fresh RENAME TO ${name}`);
    }
    for (const line of SCHEMA) all(line);
  });
  const no = (rule, { kind, purse = null, ...input }, { why = WHY[rule], ...more } = {}) => { tell({ what: kind === 'book' ? 'A table or a spot' : 'An order', rule, who: purse, input }); return { ok: false, rule, why, ...more }; };
  /** What shops were asked for since then and didn't say no to: what it comes to, and how often. */
  const since = (kind, from, q = '', ...v) => one(`SELECT coalesce(sum(cents), 0) AS cents, count(*) AS n FROM entries WHERE kind = ? AND state <> 'refused' AND opened > ? ${q}`, kind, from, ...v), by = purses => [`AND purse IN (${purses.map(() => '?').join(', ')})`, ...purses];
  const tidy = at => { all('DELETE FROM entries WHERE changed <= ?', at - KEPT); all('DELETE FROM yeses WHERE given <= ?', at - LASTS); all('DELETE FROM permits WHERE until <= ?', at); };
  /** The yes in advance that counts for this phone at this moment, or nothing: by its number, not turned off, not over, and somebody is signed in. */
  const inForce = (purse, id, shop) => isMadeUp(shop) || isIn(purse) ? one('SELECT id, each FROM permits WHERE purse = ? AND id = ? AND off = 0 AND until > ?', purse, word(id), now()) : null;
  /** What was signed under one and hasn't gone out yet doesn't any more. */
  const letGo = (purse, but = '') => all("UPDATE yeses SET off = 1 WHERE purse = ? AND under <> '' AND under <> ?", purse, but);

  const book = {
    /** What a phone says, before anybody else hears of it. A yes in it is checked here, and what it's to is kept until it's acted on or too old. One that was called off stays off, whoever says it again. */
    hear(say) {
      const at = now(); tidy(at);
      const pays = +(say?.pays === true), carts = +(say?.carts === true), minutes = Number.isInteger(say?.minutes) && say.minutes > 0 ? Math.min(say.minutes, 600) : 0;
      if (say?.do === 'stop') { all('UPDATE yeses SET off = 1 WHERE trip = ?', word(say.trip)); return; }
      // How long they'll walk, when they left, and whether their app can open Square's page. What it said last counts, but they leave once.
      if (say?.do === 'off') all('UPDATE yeses SET pays = ?, gone = iif(gone = 0, ?, gone) WHERE trip = ?', pays, at, word(say.trip)); else if (say?.do === 'go') all('UPDATE yeses SET minutes = ?, pays = ?, carts = ? WHERE trip = ?', minutes, pays, carts, word(say.trip));
      if (say?.do !== 'go' || !say.yes) return;
      const { ok, why, yes } = check(say.yes, { trip: say.trip, shop: shopOf(say.place), purse: say.purse, now: at }), purse = purseOf(word(say.purse));
      if (!ok) { no(Object.keys(WHY).find(rule => WHY[rule] === why) ?? 'r9-your-yes', { purse, why, ...(yes && { kind: yes.to, ...about({ ...yes, kind: yes.to }) }) }); return; }
      if (one('SELECT 1 FROM entries WHERE yes = ?', yes.yes_id)) return;   // sent again, because an answer got lost on the way
      const week = limit(say.week);
      all('UPDATE yeses SET week = ? WHERE yes = ?', week, yes.yes_id);
      all(`INSERT INTO yeses (yes, trip, kind, purse, shop, items, cents, what, starts, party, under, week, told, minutes, pays, carts, given) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT (trip, kind) DO UPDATE SET yes = excluded.yes, purse = excluded.purse, shop = excluded.shop, items = excluded.items, cents = excluded.cents, what = excluded.what, starts = excluded.starts, party = excluded.party, under = excluded.under, week = excluded.week, told = excluded.told, minutes = excluded.minutes, pays = excluded.pays, carts = excluded.carts, given = excluded.given, off = 0 WHERE excluded.yes <> yeses.yes AND excluded.given >= yeses.given`,
        yes.yes_id, yes.trip_id, yes.to, purse, yes.shop, JSON.stringify(yes.items), yes.cents, yes.what, yes.starts, yes.party, yes.under ?? '', week, yes.told ?? 0, minutes, pays, carts, Date.parse(read(say.yes.say).at));
    },
    /** A yes in advance as it was signed, or the word that turns it off (permit.mjs), and how it stands afterwards. A new one takes the old one's place, and only a later word counts for anything. Turned off, nothing goes out any more that was signed under it. Null is what nonsense gets. */
    permit(proof) {
      const at = now(), said = checkPermit(proof, at); tidy(at); if (!said) { no('r9-permit-in-force', {}, { why: "It isn't signed, or it isn't from right now" }); return null; }
      const purse = purseOf(said.purse), given = Date.parse(said.at);
      return storage.transactionSync(() => {
        if (said.off) all('INSERT INTO permits (purse, id, each, given, until, off) VALUES (?, ?, 0, ?, ?, 1) ON CONFLICT (purse) DO UPDATE SET given = excluded.given, until = excluded.until, off = 1 WHERE excluded.given >= permits.given', purse, said.off, given, at + 3 * EARLY);
        else all('INSERT INTO permits (purse, id, each, given, until) VALUES (?, ?, ?, ?, ?) ON CONFLICT (purse) DO UPDATE SET id = excluded.id, each = excluded.each, given = excluded.given, until = excluded.until, off = 0 WHERE excluded.given > permits.given', purse, said.yes, said.each, given, Date.parse(said.until));
        const on = one('SELECT id, each, until FROM permits WHERE purse = ? AND off = 0', purse); letGo(purse, on?.id); return { on: on ? { yes: on.id, each: on.each, until: iso(on.until) } : null };
      });
    },
    /** Somebody has signed out on these phones or deleted their account, so none of them orders by itself any more. */
    revoke(purses) { const at = Math.floor(now() / 1000) * 1000; storage.transactionSync(() => { for (const purse of purses) { all('UPDATE permits SET off = 1, until = min(until, ?), given = max(given, ?) WHERE purse = ?', at + 3 * EARLY, at, purse); letGo(purse); } }); },
    /** Under which yes in advance this trip's order is waiting to go out, if that one counts right now, and whose it is. */
    under(trip) { const y = one("SELECT purse, under, shop FROM yeses WHERE trip = ? AND kind = 'order' AND off = 0 AND under <> ''", word(trip)), permit = y && inForce(y.purse, y.under, y.shop); return permit ? { under: permit.id, up_to: permit.each, purse: y.purse } : null; },
    /** Writes down what a shop is about to be asked, if there's a yes to exactly that and it fits every limit. All in one step, so of any number at the same instant only as many get through as there's room for.
     *  Asked again for the same yes, it says how that one stands, and nothing is opened twice. */
    open(asked) {
      return storage.transactionSync(() => {
        const at = now(), id = word(asked.yes), had = agreed('SELECT * FROM entries WHERE yes = ?', id), yes = had ?? agreed('SELECT * FROM yeses WHERE yes = ? AND off = 0', id), input = { ...about(asked), kind: asked.kind }; tidy(at);
        if (had && ['placing', 'unpaid', 'unclear', 'placed'].includes(had.state) && had.kind === asked.kind && exactly(had) === exactly(asked)) return { ok: true, state: had.state, id: had.id, number: had.number, ready: had.ready, ...(had.till && { till: had.till }) };
        if (had) return no('r9-one-yes', { ...input, purse: had.purse });
        if (!yes) return no('r9-your-yes', input);
        const mine = { ...input, purse: yes.purse }, { kind, purse, trip, cents, party } = yes, till = kind === 'order' ? tillAt(yes.shop) : '', spent = (from, ...of) => since(kind, from, ...of);
        if (at - yes.given > LASTS) return no('yes-too-old', mine);
        if (kind !== asked.kind || exactly(yes) !== exactly(asked)) return no('r9-exactly-your-yes', mine);
        // One made under a yes in advance counts while that one does, and up to what it says. Turned off a moment ago is turned off.
        const { under } = yes, permit = under ? inForce(purse, under, yes.shop) : null; if (under && !permit) return no('r9-permit-in-force', mine); if (permit && cents > permit.each) return no('r9-within-the-permit', mine);
        if (one("SELECT 1 FROM entries WHERE trip = ? AND kind = ? AND state <> 'refused'", trip, kind)) return no(KINDS[kind], mine);
        if (kind === 'order') {
          if (till && !yes.pays) return no('r3-known-price', mine);   // an app that can't open Square's page would wait for ever. For that one there's no price there
          if (!till && isSquare(yes.shop)) return no('r3-known-price', mine);   // a real restaurant never just sells, and while nobody has switched it on there's no price there either
          const theirs = spent(at - WEEK, ...by(together(purse))).cents + phoned(together(purse)) + cents;
          if (cents > LIMITS['r3-order-cap']) return no('r3-order-cap', mine);
          if (theirs > LIMITS['r3-week-cap']) return no('r3-week-cap', mine);
          if (theirs > yes.week) return no('r3-own-week', mine);
          // Swytchcode has seen that they were told a sum. In here it's added up whether it was the right one: a phone that doesn't know of everything asks again with what it really comes to.
          if (theirs > LIMITS['r3-told-past-fifty'] && theirs > yes.told) return no('r3-told-past-fifty', mine);
          if (spent(at - WEEK, 'AND shop = ?', yes.shop).cents + cents > LIMITS['r3-week-everyone']) return no('r3-week-everyone', mine);
        } else {
          if (cents !== 0) return no('r3-costs-nothing', mine);
          if (party > LIMITS['r3-few-people']) return no('r3-few-people', mine);
          if (spent(at - DAY, ...by(together(purse))).n >= LIMITS['r3-few-bookings']) return no('r3-few-bookings', mine);
        }
        // When they'll be there, from their own phone. Somebody who'd be there by now is given that long again.
        const walk = yes.minutes * 60_000, there = (yes.gone || at) + walk, ready = kind === 'order' && walk ? iso(there > at ? there : at + walk) : '';
        all("INSERT INTO entries (yes, trip, kind, purse, shop, items, cents, what, starts, party, under, till, carts, state, ready, opened, changed) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'placing', ?, ?, ?)", id, trip, kind, purse, yes.shop, JSON.stringify(yes.items), cents, yes.what, yes.starts, party, under, till, yes.carts, ready, at, at);
        all('DELETE FROM yeses WHERE yes = ?', id); return { ok: true, state: 'placing', id: '', number: '', ready, ...(till && { till }) };
      });
    },
    /** What the shop answered. Named by the yes that opened it, or by the shop's own number for it, and always with its trip. The same answer twice is one answer.
     *  Of what's paid on Square's page only `square` can say anything, which is the till beside this book and never whoever sent `said`. */
    settle({ yes = '', trip, state, id = '', number = '' }, square = false) {
      return storage.transactionSync(() => {
        const e = yes ? agreed('SELECT * FROM entries WHERE yes = ? AND trip = ?', word(yes), word(trip)) : agreed("SELECT * FROM entries WHERE id = ? AND id <> '' AND trip = ?", word(id), word(trip)), input = e ? { ...about(e), kind: e.kind, purse: e.purse, from: e.state, to: state } : { to: state };
        if (!e) return no('book-nothing-there', input); if (!square && (e.till || state === 'unpaid')) return no('till-only-square', input);
        const { opened } = e, wrong = (id && e.id && id !== e.id) || (state !== e.state && !NEXT[e.state].includes(state)); if (wrong) return no('book-only-forward', input, { state: e.state, opened });
        if (state !== e.state) all('UPDATE entries SET state = ?, id = ?, number = ?, changed = ? WHERE yes = ?', state, e.id || word(id).slice(0, 100), e.number || (/^[a-z\d]{1,8}$/i.test(number) ? number : ''), now(), e.yes);
        return { ok: true, state, opened };
      });
    },
    /** How one trip stands: what was asked for on it, and which yeses are still waiting to be acted on. */
    trip(trip) {
      const entry = kind => agreed(`SELECT yes, till, state, items, cents, what, starts, party, under, id, number, ready, opened FROM entries WHERE trip = ? AND kind = ? ORDER BY state = 'refused', changed DESC LIMIT 1`, word(trip), kind) ?? null;
      return { order: entry('order'), book: entry('book'), yeses: all('SELECT kind FROM yeses WHERE trip = ? AND off = 0 AND given > ?', word(trip), now() - LASTS).map(y => y.kind) };
    },
    /** One entry, for the till. */
    entry: yes => agreed('SELECT * FROM entries WHERE yes = ?', yes) ?? null,
    /** Whose trip that is, by the fingerprint the rules know them by, or null. */
    who: trip => (one('SELECT purse FROM entries WHERE trip = ?', word(trip)) ?? one('SELECT purse FROM yeses WHERE trip = ?', word(trip)))?.purse ?? null,
    /** What these purses have ordered for in the last seven days, all of them together, as the limits count it, on the phone too. */
    spent: purses => since('order', now() - WEEK, ...by(purses)).cents + phoned(purses),
    /** The last seven days, for the owner, and the shop where the most was ordered. What nobody has heard back about is counted as spent, because it may be. */
    week() {
      const at = now(), rows = all('SELECT kind, state, count(*) AS n, sum(cents) AS cents FROM entries WHERE opened > ? GROUP BY kind, state', at - WEEK), sum = (kind, states, of) => rows.filter(r => r.kind === kind && states.includes(r.state)).reduce((n, r) => n + r[of], 0);
      const alone = one("SELECT count(*) AS n FROM entries WHERE under <> '' AND state IN ('placed', 'cancelling') AND opened > ?", at - WEEK).n;
      const full = one(`SELECT shop, sum(cents) AS spent FROM entries WHERE kind = 'order' AND state <> 'refused' AND opened > ? GROUP BY shop ORDER BY spent DESC, shop LIMIT 1`, at - WEEK);
      return { orders: sum('order', ['placed', 'cancelling'], 'n'), cents: sum('order', ['placed', 'cancelling'], 'cents'), alone, unpaid: sum('order', ['unpaid'], 'n'), tables: sum('book', ['placed', 'cancelling'], 'n'), cancelled: sum('order', ['cancelled'], 'n') + sum('book', ['cancelled'], 'n'), unclear: sum('order', ['placing', 'unclear'], 'n') + sum('book', ['placing', 'unclear'], 'n'), counted: full?.spent ?? 0, at: full?.shop ?? '', most: LIMITS['r3-week-everyone'] };
    },
    /** What has had its time goes, and it says when the next will have. */
    tidy() { tidy(now()); const { entries, yeses, permits } = one('SELECT (SELECT min(changed) FROM entries) AS entries, (SELECT min(given) FROM yeses) AS yeses, (SELECT min(until) FROM permits) AS permits'), next = [entries && entries + KEPT, yeses && yeses + LASTS, permits].filter(Boolean); return next.length ? Math.min(...next) : null; },
  };
  return book;
}
