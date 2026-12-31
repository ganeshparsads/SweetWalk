// The boxes that friends leave each other letters in, and the bells beside them, which ring a phone when there's something new in a box. Cloudflare keeps both in an object of their own, and that object knows nothing: not who anybody is, not who is friends with whom, not what a letter or a knock says. shared/friends.json has all of it.
// The coach has bells here too, and they're of another kind: a phone hangs itself on one of its own, with the half hour of the day at which it would like to be woken. Once a day at that half hour its app is woken, without a word and without a sound. What it makes of that happens on the phone. Nothing here knows whose phone it is or what the coach thinks.
// It has nothing to do with the runner. It never asks for the runner's key, or anybody else's, and the helper never hears of friends. What it does have is our key for ringing phones at Apple (push.mjs), and nobody else gets that one.
// Nothing here writes a log. The finest time it knows about anybody is the day, and for a phone that's woken for the coach that half hour. How many were woken in the last seven days is counted, and that's a number and nothing else.
import { createHash, timingSafeEqual } from 'node:crypto';
import { lockedWith } from '../answers/answer.mjs';
import { OURS, WAKE, WHERE, createPush, payload } from './push.mjs';
import { nothing } from './worker.mjs';

const DAY = 86_400_000, V = 1;
/** Time for the coach's bells is counted in half hours, 48 to a day, from the same midnight as the days. Between two wakes of one phone there are at least 20 hours, whatever half hour it says meanwhile. One that's more than an hour late isn't sent any more. And so many go to Apple side by side, so many times before the next alarm: that's fewer than Cloudflare lets out of one. */
const HALF = DAY / 48, HALVES = 48, APART = 40, LATE = 2, ABREAST = 6, ROUNDS = 7;
/** The first time from then on that it's this half hour. */
const first = (half, from) => from + (half - from % HALVES + HALVES) % HALVES;
/** One size for every letter, so its length says nothing. A link's boxes last a week, and everybody else's 60 days after they were last written. A phone hangs on the coach's bell for 14 days after its app was last opened. */
export const SEALED = 12_316, LASTS = { link: 7, friends: 60, coach: 14 };
/** What goes to a phone when its bell is rung has one size as well. It's as big as that because Apple takes 4,096 bytes and no more. */
export const KNOCK = 1_052;
/** The most it reads at once, the most boxes there can be, and how many new ones in a day. A phone on a bell takes as much room as a box. What's there can always be written, however full it gets.
 *  Then how many phones there can be on one bell, how often that rings in a day, and how often all of them do. The last one is for our good name at Apple, because everybody who has the app has its key.
 *  `wakes` is how many phones can hang on a bell for the coach, and how many of those are woken in a day. It's a room of their own, so they never take any from friends. */
export const MOST = { read: 40, boxes: 200_000, fresh: 5_000, phones: 4, knocks: 12, rung: 5_000, wakes: 5_000 };

/** What our own object calls this one when the owner asks how many phones were woken for the coach. What comes from outside is always called detour. */
export const NUMBERS = 'numbers.internal';

const print = bytes => createHash('sha256').update(bytes).digest();
/** Both are as long as each other, so this takes the same time however close it was. */
const same = (kept, said) => timingSafeEqual(Buffer.from(kept), said);
/** The bytes somebody means, if there are exactly that many of them, written the one way there is. */
const exactly = (size, said) => { if (typeof said !== 'string' || said.length !== Math.ceil(size * 4 / 3)) return null; const bytes = Buffer.from(said, 'base64url'); return bytes.length === size && bytes.toString('base64url') === said ? bytes : null; };
/** What Apple calls a phone. It says itself that these can be of any length, so there's only room for a sensible one. It's kept as bytes, so whatever goes into an address at Apple later is letters and digits. */
const phoneIn = said => { const size = typeof said === 'string' ? Math.floor(said.length * 3 / 4) : 0; return size >= 32 && size <= 100 ? exactly(size, said) : null; };
const only = (ask, ...names) => Object.keys(ask).length === names.length + 2 && names.every(n => Object.hasOwn(ask, n));
/** How often a bell has rung on a day. All of its phones ring together, and one that was hung up later goes on from there. */
const rangOn = (day, phones) => Math.max(0, ...phones.map(it => it.day === day ? it.n : 0));

/** What was asked, in bytes, or null. Anything beside it could say who's asking, so nothing may be. */
export function meant(ask) {
  if (ask === null || typeof ask !== 'object' || ask.v !== V) return null;
  if (ask.do === 'read') {
    if (!only(ask, 'boxes') || !Array.isArray(ask.boxes) || !ask.boxes.length || ask.boxes.length > MOST.read) return null;
    const boxes = ask.boxes.map(at => exactly(16, at)); return boxes.every(Boolean) ? { do: ask.do, boxes } : null;
  }
  const at = exactly(16, ask.box), word = exactly(32, ask.word); if (!at || !word) return null;
  if (ask.do === 'empty') return only(ask, 'box', 'word') ? { do: ask.do, at, word } : null;
  if (ask.do === 'ring') return only(ask, 'box', 'word', 'about', 'knock') && exactly(16, ask.about) && exactly(KNOCK, ask.knock) ? { do: ask.do, at, word, about: ask.about, knock: ask.knock } : null;
  // Without a phone it's about all of them.
  const phone = phoneIn(ask.phone); if (ask.do === 'unbell') return only(ask, 'box', 'word') || phone && only(ask, 'box', 'word', 'phone') ? { do: ask.do, at, word, phone } : null;
  // With a half hour it's the coach's, and that one lasts 14 days.
  if (ask.do === 'bell' && Object.hasOwn(ask, 'half')) return only(ask, 'box', 'word', 'phone', 'apple', 'half', 'days') && phone && Object.keys(WHERE).includes(ask.apple) && Number.isInteger(ask.half) && ask.half >= 0 && ask.half < HALVES && ask.days === LASTS.coach ? { do: ask.do, at, word, phone, apple: ask.apple, half: ask.half, days: ask.days } : null;
  if (ask.do === 'bell') return only(ask, 'box', 'word', 'phone', 'apple', 'days') && phone && Object.keys(WHERE).includes(ask.apple) && ask.days === LASTS.friends ? { do: ask.do, at, word, phone, apple: ask.apple, days: ask.days } : null;
  const letter = ask.do === 'write' && only(ask, 'box', 'word', 'n', 'letter', 'days') ? exactly(SEALED, ask.letter) : null;
  return letter && Number.isSafeInteger(ask.n) && ask.n > 0 && [LASTS.link, LASTS.friends].includes(ask.days) ? { do: ask.do, at, word, n: ask.n, letter, days: ask.days } : null;
}

export class Boxes {
  #storage; #sql; #knows; #now; #most; #push; #tell;
  /** `now`, `most` and `send` are for tests. `tell` is for a computer that can't ring anybody: it hears how much would have gone to Apple, and nothing else. */
  constructor(ctx, env, { now = Date.now, most = MOST, send, tell } = {}) {
    this.#storage = ctx.storage; this.#sql = ctx.storage.sql; this.#knows = lockedWith(env.ANSWERS_KEY); this.#now = now; this.#most = most; this.#tell = tell;
    // They lie in the order of their addresses, which are random, so nobody can see which were made one after another. `was` is the print of the last letter, for one that comes a second time.
    this.#sql.exec('CREATE TABLE IF NOT EXISTS boxes (at BLOB PRIMARY KEY, word BLOB, n INTEGER, letter BLOB, was BLOB, once INTEGER, until INTEGER) WITHOUT ROWID');
    // How many there are in all, and how many were made on the last day somebody made one. Counting them each time would mean reading every one.
    this.#sql.exec('CREATE TABLE IF NOT EXISTS counts (name TEXT PRIMARY KEY, day INTEGER, n INTEGER)');
    // A bell is the phones that hang on it. `n` is how often it rang on that day, and the next night both are forgotten.
    this.#sql.exec('CREATE TABLE IF NOT EXISTS bells (at BLOB, phone BLOB, word BLOB, apple TEXT, day INTEGER, n INTEGER, until INTEGER, PRIMARY KEY (at, phone)) WITHOUT ROWID'); this.#sql.exec('CREATE INDEX IF NOT EXISTS phones ON bells (phone)');
    // The coach's bells, one phone on each. `next` is the half hour at which it's woken next, and `free` the first one at which it may be. One that Apple doesn't know any more leaves an empty bell until its days are over, and whoever hung it there hears no difference.
    this.#sql.exec('CREATE TABLE IF NOT EXISTS wakes (at BLOB PRIMARY KEY, word BLOB, phone BLOB, apple TEXT, next INTEGER, free INTEGER, until INTEGER) WITHOUT ROWID'); this.#sql.exec('CREATE INDEX IF NOT EXISTS turns ON wakes (next)'); this.#sql.exec('CREATE INDEX IF NOT EXISTS sleepers ON wakes (phone)');
    // How many were woken on a day, how many of those Apple took, and how many phones were gone. After a week that's forgotten.
    this.#sql.exec('CREATE TABLE IF NOT EXISTS woken (day INTEGER PRIMARY KEY, sent INTEGER, took INTEGER, gone INTEGER)');
    // Our pass for Apple. It outlives this object's sleep, because Apple turns away whoever makes a new one all the time. One that's over is thrown away the next night.
    this.#sql.exec('CREATE TABLE IF NOT EXISTS pass (text TEXT, until INTEGER)');
    const pass = { had: () => this.#sql.exec('SELECT * FROM pass').toArray()[0], drop: () => { this.#sql.exec('DELETE FROM pass'); }, keep: ({ text, until }) => { pass.drop(); this.#sql.exec('INSERT INTO pass VALUES (?, ?)', text, until); } };
    this.#push = createPush({ key: env.PUSH_KEY, id: env.PUSH_KEY_ID, team: env.APPLE_TEAM, pass, now, send });
  }
  get #today() { return Math.floor(this.#now() / DAY); }
  get #turn() { return Math.floor(this.#now() / HALF); }

  async fetch(request) {
    const { hostname } = new URL(request.url); if (hostname === NUMBERS) return Response.json(this.#counted());
    if (!this.#knows(request.headers.get('authorization'))) return nothing();
    let ask; try { ask = meant(await request.json()); } catch {} if (!ask) return nothing();
    const said = this.#storage.transactionSync(() => this.#does(ask, this.#today)); if (!said) return nothing();
    if (ask.do === 'write' || ask.do === 'bell') await this.#wakeUp();
    return Response.json(ask.do === 'ring' ? await this.#ring(ask, said) : said);
  }
  #does(ask, today) {
    if (ask.do === 'read') return { boxes: ask.boxes.map(at => { const box = this.#box(at, today); return box?.letter ? { n: box.n, letter: Buffer.from(box.letter).toString('base64url') } : null; }) };
    if (['bell', 'unbell', 'ring'].includes(ask.do)) {
      const [own] = this.#sql.exec('SELECT * FROM wakes WHERE at = ? AND until > ?', ask.at, today).toArray(); return own || ask.half !== undefined ? this.#coachs(ask, own, today) : this.#bell(ask, today);
    }
    const box = this.#box(ask.at, today); if (box && !same(box.word, print(ask.word))) return null;
    return ask.do === 'empty' ? this.#empty(ask, box) : this.#write(ask, box, today);
  }
  /** One whose day has come isn't there any more, whether or not it's been thrown away yet. */
  #box(at, today) { return this.#sql.exec('SELECT * FROM boxes WHERE at = ? AND until > ?', at, today).toArray()[0]; }

  #write({ at, word, n, letter, days }, box, today) {
    const until = today + days, was = print(letter);
    if (!box) {
      if (!this.#hasRoom(today)) return null;
      this.#sql.exec('INSERT OR REPLACE INTO boxes VALUES (?, ?, ?, ?, ?, ?, ?)', at, print(word), n, letter, was, +(days === LASTS.link), until);
      return { is: 'written' };
    }
    // The answer to the first one may have got lost, so the same letter again is as good as once.
    if (box.n === n && same(box.was, was)) return { is: 'written' };
    if (box.once || days === LASTS.link) return { is: 'taken' };
    if (n <= box.n) return { is: 'newer' };
    this.#sql.exec('UPDATE boxes SET n = ?, letter = ?, was = ?, until = ? WHERE at = ?', n, letter, was, until, at);
    return { is: 'written' };
  }
  /** What's left of a link's box is that it was used, until its week is over. Of any other nothing is left. */
  #empty({ at }, box) {
    if (box?.once) this.#sql.exec('UPDATE boxes SET letter = NULL WHERE at = ?', at);
    else if (box) { this.#sql.exec('DELETE FROM boxes WHERE at = ?', at); this.#less(1); }
    return { is: 'empty' };
  }
  #less(n) { this.#sql.exec("UPDATE counts SET n = n - ? WHERE name = 'all'", n); }
  #hasRoom(today) {
    const counts = Object.fromEntries(this.#sql.exec('SELECT name, day, n FROM counts').toArray().map(c => [c.name, c])), all = counts.all?.n ?? 0, fresh = counts.fresh?.day === today ? counts.fresh.n : 0;
    if (all >= this.#most.boxes || fresh >= this.#most.fresh) return false;
    for (const [name, n] of [['all', all + 1], ['fresh', fresh + 1]]) this.#sql.exec('INSERT OR REPLACE INTO counts VALUES (?, ?, ?)', name, today, n);
    return true;
  }

  /** Somebody hangs a phone on a bell, takes one down, or rings. It takes the bell's own word, like a box, and a bell that nobody's phone hangs on isn't there. */
  #bell(ask, today) {
    const { at, word, phone } = ask, there = this.#sql.exec('SELECT * FROM bells WHERE at = ? AND until > ? ORDER BY until', at, today).toArray(); if (there.length && !same(there[0].word, print(word))) return null;
    if (ask.do === 'ring') return there.length ? this.#mayRing(at, there, today) : null;
    if (ask.do === 'unbell') { for (const it of there) if (!phone || phone.equals(Buffer.from(it.phone))) this.#takeDown(it); return { is: 'down' }; }
    const isThere = there.some(it => phone.equals(Buffer.from(it.phone))), isFull = there.length >= this.#most.phones; if (!isThere && !isFull && !this.#hasRoom(today)) return null;
    // One phone too many takes the place of the one that was hung there longest ago.
    if (!isThere && isFull) this.#sql.exec('DELETE FROM bells WHERE at = ? AND phone = ?', at, there[0].phone);
    this.#sql.exec('INSERT OR REPLACE INTO bells VALUES (?, ?, ?, ?, ?, ?, ?)', at, phone, print(word), ask.apple, today, rangOn(today, there), today + ask.days);
    return { is: 'hung' };
  }
  #takeDown({ at, phone }) { this.#sql.exec('DELETE FROM bells WHERE at = ? AND phone = ?', at, phone); this.#less(1); }
  /** The phones to ring, or none once this bell has rung often enough for today. It's counted before anything goes out, so whatever comes of it counts. */
  #mayRing(at, phones, today) {
    const often = rangOn(today, phones), all = this.#sql.exec("SELECT n FROM counts WHERE name = 'rung' AND day = ?", today).toArray()[0]?.n ?? 0; if (often >= this.#most.knocks || all >= this.#most.rung) return [];
    this.#sql.exec('UPDATE bells SET day = ?, n = ? WHERE at = ?', today, often + 1, at); this.#sql.exec("INSERT OR REPLACE INTO counts VALUES ('rung', ?, ?)", today, all + 1);
    return phones;
  }
  /** `rung` when Apple took it for at least one of the phones. Everything else is silent, whatever the reason: whoever rings has left a letter first, and that's there either way. */
  async #ring({ about, knock }, phones) {
    if (!this.#push) { if (phones.length) this.#tell?.(payload(about, knock).length); return { is: 'silent' }; }
    const went = await Promise.all(phones.map(it => this.#push(it, about, knock))), gone = phones.filter((_, i) => went[i] === 'gone');
    for (const { phone } of gone) this.#lose(phone);
    return { is: went.includes('rung') ? 'rung' : 'silent' };
  }
  /** Apple doesn't know that phone any more, so it goes from every bell it hangs on. */
  #lose(phone) { this.#storage.transactionSync(() => { for (const it of this.#sql.exec('SELECT at, phone FROM bells WHERE phone = ?', phone).toArray()) this.#takeDown(it); this.#blank(phone); }); }
  #blank(phone) { this.#sql.exec("UPDATE wakes SET phone = x'', apple = NULL, next = NULL WHERE phone = ?", phone); }

  /** A phone hangs itself on its bell for the coach, says another half hour, or goes again. Nobody can ring one of these, and it never shares its address with a friend's. Whatever Apple thinks of the phone, the answer is the same. */
  #coachs({ do: what, at, word, phone, apple, half, days }, own, today) {
    if (own && !same(own.word, print(word))) return null;
    if (what === 'unbell') { this.#sql.exec('DELETE FROM wakes WHERE at = ?', at); return { is: 'down' }; }
    if (what !== 'bell' || half === undefined) return null;
    if (!own && (this.#sql.exec('SELECT 1 FROM bells WHERE at = ? LIMIT 1', at).toArray().length || this.#sql.exec('SELECT count(*) AS n FROM wakes').toArray()[0].n >= this.#most.wakes)) return null;
    // One that's new here waits 20 hours, however often it went and came back. So nobody is woken twice in a day, and nothing says when it was hung there.
    const isThere = own && phone.equals(Buffer.from(own.phone)), free = isThere ? own.free : first(half, this.#turn + APART);
    this.#sql.exec('DELETE FROM wakes WHERE phone = ? AND at <> ?', phone, at);
    this.#sql.exec('INSERT OR REPLACE INTO wakes VALUES (?, ?, ?, ?, ?, ?, ?)', at, print(word), phone, apple, first(half, Math.max(free, this.#turn + 1)), free, today + days);
    return { is: 'hung' };
  }
  /** The next few whose half hour has come, or null when there's nobody. Each is moved on to another day and counted before anything goes out, so an alarm that comes again wakes nobody twice. */
  #due() {
    const now = this.#turn; this.#skip(now - LATE); const due = this.#sql.exec('SELECT at, phone, apple, next FROM wakes WHERE next <= ? ORDER BY next LIMIT ?', now, ABREAST).toArray(); if (!due.length) return null;
    for (const { at, next } of due) this.#sql.exec('UPDATE wakes SET next = ?, free = ? WHERE at = ?', first(next % HALVES, now + APART), now + APART, at);
    const [{ sent } = { sent: 0 }] = this.#sql.exec('SELECT sent FROM woken WHERE day = ?', this.#today).toArray(), some = due.filter(it => OURS.includes(it.apple)).slice(0, Math.max(0, this.#most.wakes - sent)); if (this.#push) this.#count({ sent: some.length }); return some;
  }
  /** Whoever's half hour was before that is woken on another day. */
  #skip(before) { this.#sql.exec(`UPDATE wakes SET next = next + ${HALVES} * ((CAST(? AS INTEGER) - next) / ${HALVES} + 1) WHERE next < ?`, this.#turn, before); }
  #count({ sent = 0, took = 0, gone = 0 }) { this.#sql.exec('INSERT INTO woken VALUES (?, ?, ?, ?) ON CONFLICT (day) DO UPDATE SET sent = sent + excluded.sent, took = took + excluded.took, gone = gone + excluded.gone', this.#today, sent, took, gone); }
  /** Wakes the phones whose half hour it is. When Apple takes none of a few, nobody else is tried in that half hour: then it's about us, and not about the phones. */
  async #wake() {
    for (let n = 0; n < ROUNDS; n++) {
      const due = this.#storage.transactionSync(() => this.#due()); if (!due) return; if (!due.length) continue;
      if (!this.#push) { for (const _ of due) this.#tell?.(WAKE.length); continue; }
      const went = await Promise.all(due.map(it => this.#push(it))), gone = due.filter((_, i) => went[i] === 'gone'), unknown = due.filter((_, i) => went[i] === 'unknown');
      this.#storage.transactionSync(() => { this.#count({ took: went.filter(is => is === 'rung').length, gone: gone.length + unknown.length }); for (const { phone } of unknown) this.#blank(phone); }); for (const { phone } of gone) this.#lose(phone);
      if (went.every(is => is === 'no')) return this.#skip(this.#turn + 1);
    }
  }
  /** What the owner sees of it: numbers for the last seven days, and how many phones hang there now. */
  #counted() {
    const [{ hangs }] = this.#sql.exec("SELECT count(*) AS hangs FROM wakes WHERE until > ? AND next IS NOT NULL", this.#today).toArray(), [{ sent, took, gone }] = this.#sql.exec('SELECT coalesce(sum(sent), 0) AS sent, coalesce(sum(took), 0) AS took, coalesce(sum(gone), 0) AS gone FROM woken WHERE day > ?', this.#today - 7).toArray(); return { hangs, sent, took, gone };
  }

  /** At the start of the next day it looks what has had its time, for as long as there's a box. It's the same moment for all of them, so it says nothing about any. Before that it only wakes for a half hour at which a phone wants to be woken. There's one alarm for both, so it's set for whatever comes first and never put off. */
  async #wakeUp() {
    const [{ next }] = this.#sql.exec('SELECT min(next) AS next FROM wakes').toArray(), at = Math.min((this.#today + 1) * DAY, next === null ? Infinity : next * HALF), had = await this.#storage.getAlarm(); if (had === null || at < had) await this.#storage.setAlarm(at);
  }
  async alarm() {
    const left = this.#tidied() ? this.#left() : this.#tidy(); await this.#wake(); if (left) await this.#wakeUp();
  }
  /** Whether it has looked today. That's only written down when there are phones to wake, because without them it looks once a day anyway. */
  #tidied() { return this.#sql.exec('SELECT 1 FROM woken WHERE day = ?', this.#today).toArray().length > 0; }
  #left() { return this.#sql.exec('SELECT 1 FROM boxes UNION ALL SELECT 1 FROM bells UNION ALL SELECT 1 FROM wakes UNION ALL SELECT 1 FROM woken LIMIT 1').toArray().length; }
  #tidy() {
    return this.#storage.transactionSync(() => {
      this.#sql.exec('DELETE FROM boxes WHERE until <= ?', this.#today);
      this.#sql.exec('DELETE FROM bells WHERE until <= ?', this.#today); this.#sql.exec('UPDATE bells SET day = NULL, n = 0 WHERE day < ?', this.#today); this.#sql.exec('DELETE FROM pass WHERE until <= ?', this.#now()); this.#sql.exec("DELETE FROM counts WHERE name = 'rung' AND day < ?", this.#today);
      this.#sql.exec('DELETE FROM wakes WHERE until <= ?', this.#today); this.#sql.exec('DELETE FROM woken WHERE day <= ?', this.#today - 7); if (this.#sql.exec('SELECT 1 FROM wakes LIMIT 1').toArray().length) this.#count({});
      const { n } = this.#sql.exec('SELECT (SELECT count(*) FROM boxes) + (SELECT count(*) FROM bells) AS n').toArray()[0]; this.#sql.exec('INSERT OR REPLACE INTO counts VALUES (?, ?, ?)', 'all', this.#today, n); return n || this.#left();
    });
  }
}
