// What the friends' boxes have to get right, wherever they're kept. The same cases run on this computer's SQLite and in Cloudflare's own runtime (friends.test.mjs, workerd.test.mjs).
import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { Boxes, KNOCK, LASTS, MOST, SEALED, NUMBERS } from '../edge/friends.mjs';
import { createApple } from './bells.mjs';

/** It's far ahead, so that Cloudflare's own clock never gets there and rings by itself. */
export const KEY = 'A'.repeat(43), DAY = 86_400_000, HALF = DAY / 48, NOON = Date.parse('2099-12-27T12:00:00Z');
const some = size => randomBytes(size).toString('base64url');
/** The letter doesn't have to be sealed here: nothing on this side could tell. */
export const letter = () => some(SEALED), fresh = () => ({ box: some(16), word: some(32) });
/** What rings a bell, and what Apple calls a phone. */
export const knock = () => ({ about: some(16), knock: some(KNOCK) }), phone = (size = 32) => some(size);

/** The object, with a clock that only moves when it's told to, and a way to ask it something. `row` is what it keeps of a box. `env` is what else it's given besides the app's key. */
export function boxes(storage, { env, t = NOON, ...options } = {}) {
  const it = { t }, make = () => new Boxes({ storage }, { ANSWERS_KEY: KEY, ...env }, { now: () => it.t, ...options }), one = make();
  const post = (body, authorization = `Bearer ${KEY}`) => one.fetch(new Request('http://detour/friends', { method: 'POST', headers: { 'content-type': 'application/json', ...(authorization && { authorization }) }, body }));
  const ask = async say => { const r = await post(JSON.stringify({ v: 1, ...say })); return r.ok ? r.json() : r.status; };
  return Object.assign(it, {
    post, ask, ring: () => one.alarm(), again: () => boxes(storage, { env, t: it.t, ...options }),
    write: (at, n, said = letter(), days = LASTS.friends) => ask({ do: 'write', ...at, n, letter: said, days }).then(r => r.is ?? r), read: async (...all) => (await ask({ do: 'read', boxes: all.map(b => b.box) })).boxes, empty: at => ask({ do: 'empty', ...at }).then(r => r.is ?? r),
    hang: (at, phone, apple = 'live') => ask({ do: 'bell', ...at, phone, apple, days: LASTS.friends }).then(r => r.is ?? r), takeDown: (at, phone) => ask({ do: 'unbell', ...at, ...(phone && { phone }) }).then(r => r.is ?? r), knock: (at, what = knock()) => ask({ do: 'ring', ...at, ...what }).then(r => r.is ?? r),
    // The coach's bell of a phone, by the half hour of the day at which it's woken.
    sleep: (at, phone, half, apple = 'live') => ask({ do: 'bell', ...at, phone, apple, half, days: LASTS.coach }).then(r => r.is ?? r), wakes: () => storage.sql.exec('SELECT * FROM wakes ORDER BY next').toArray(), counted: async () => (await one.fetch(new Request(`http://${NUMBERS}/`))).json(),
    /** Time passes, and whenever the alarm is due it rings, as it does at Cloudflare. How often it rang comes back. */
    async pass(time) { const until = it.t + time; let rang = 0; for (let at; (at = await storage.getAlarm()) !== null && at <= until; rang++) { assert.ok(rang < 2000, 'an alarm that never comes to its end'); it.t = Math.max(it.t, at); await storage.deleteAlarm(); await one.alarm(); } it.t = until; return rang; },
    rows: () => storage.sql.exec('SELECT * FROM boxes').toArray(), bells: () => storage.sql.exec('SELECT * FROM bells').toArray(), count: name => storage.sql.exec('SELECT n FROM counts WHERE name = ?', name).toArray()[0]?.n,
  });
}
/** The same with Apple at the other end, whose clock is the same one. */
async function belled(storage, options) { let it; const apple = await createApple({ now: () => it.t }); it = boxes(storage, { env: apple.env, send: apple.send, ...options }); return { it, apple }; }

export const CASES = {
  async 'a letter comes back as it was left'(storage) {
    const it = boxes(storage), at = fresh(), other = fresh(), said = letter(); assert.equal(await it.write(at, 7, said), 'written');
    assert.deepEqual(await it.read(other, at, other), [null, { n: 7, letter: said }, null], 'in the order they were asked for');
  },
  async 'a box that was never there, one that was emptied and one whose day has come give the same answer, byte for byte'(storage) {
    const it = boxes(storage), never = fresh(), link = fresh(), friend = fresh(), old = fresh(), said = async at => (await it.post(JSON.stringify({ v: 1, do: 'read', boxes: [at.box] }))).text();
    await it.write(old, 1, letter(), LASTS.link); it.t += LASTS.link * DAY; await it.write(link, 1, letter(), LASTS.link); await it.write(friend, 1); await it.empty(link); await it.empty(friend);
    const nothing = await said(never); assert.equal(nothing, '{"boxes":[null]}'); for (const at of [link, friend, old]) assert.equal(await said(at), nothing); assert.equal(it.rows().length, 2, 'one is only waiting to be thrown away, and one is marked as used');
  },
  async "without the box's own word nothing is written and nothing is emptied"(storage) {
    const it = boxes(storage), at = fresh(), other = fresh(), said = letter(); await it.write(at, 1, said); await it.write(other, 1);
    const near = Buffer.from(at.word, 'base64url'); near[31] ^= 1; for (const word of [other.word, some(32), near.toString('base64url')]) { assert.equal(await it.write({ ...at, word }, 2), 404); assert.equal(await it.empty({ ...at, word }), 404); }
    assert.deepEqual(await it.read(at), [{ n: 1, letter: said }]); assert.equal(await it.empty(at), 'empty'); assert.deepEqual(await it.read(at), [null]);
    // Only the word's print is kept, so whoever gets the boxes can't write in them either.
    const kept = it.rows().map(r => Buffer.from(r.word).toString('base64url')); assert.ok(kept.every(word => word.length === 43 && word !== other.word));
  },
  async 'a higher number takes the place of a lower one, and nothing else does'(storage) {
    const it = boxes(storage), at = fresh(), first = letter(), second = letter(); await it.write(at, 5, first);
    assert.equal(await it.write(at, 5, second), 'newer', 'somebody was there first'); assert.equal(await it.write(at, 4, second), 'newer'); assert.deepEqual(await it.read(at), [{ n: 5, letter: first }]);
    assert.equal(await it.write(at, 6, second), 'written'); assert.equal(await it.write(at, 6, second), 'written', 'the same letter again, because the answer got lost'); assert.deepEqual(await it.read(at), [{ n: 6, letter: second }]); assert.equal(it.rows().length, 1);
  },
  async 'the box of a link is written once and never again, not even after it was emptied'(storage) {
    const it = boxes(storage), at = fresh(), first = letter(), week = LASTS.link; assert.equal(await it.write(at, 1, first, week), 'written');
    for (const [n, days] of [[1, week], [2, week], [99, LASTS.friends]]) assert.equal(await it.write(at, n, letter(), days), 'taken'); assert.deepEqual(await it.read(at), [{ n: 1, letter: first }]);
    assert.equal(await it.empty(at), 'empty'); assert.deepEqual(await it.read(at), [null]); assert.equal(await it.write(at, 2, letter(), week), 'taken'); assert.equal(await it.write(at, 1, first, week), 'written', 'the one that counted hears so, even that late'); assert.deepEqual(await it.read(at), [null]);
    const friends = fresh(); await it.write(friends, 1); assert.equal(await it.write(friends, 2, letter(), week), 'taken', 'and no box turns into the other kind');
  },
  async 'of two at the same instant one is first'(storage) {
    const it = boxes(storage), at = fresh(), both = [letter(), letter()], said = await Promise.all(both.map(l => it.write(at, 1, l, LASTS.link))); assert.deepEqual([...said].sort(), ['taken', 'written']);
    assert.deepEqual(await it.read(at), [{ n: 1, letter: both[said.indexOf('written')] }]);
  },
  async 'everything is thrown away: a link after a week, the rest 60 days after it was last written'(storage) {
    const it = boxes(storage), link = fresh(), quiet = fresh(), busy = fresh(); await it.write(link, 1, letter(), LASTS.link); await it.write(quiet, 1); await it.write(busy, 1);
    assert.equal(await storage.getAlarm(), Math.floor(NOON / DAY + 1) * DAY, 'it looks at the start of the next day, which says nothing about when');
    it.t += 6 * DAY; await it.ring(); assert.ok((await it.read(link))[0]); it.t += DAY; assert.deepEqual(await it.read(link), [null]); await it.ring(); assert.equal(it.rows().length, 2);
    it.t += 30 * DAY; await it.write(busy, 2); it.t += 23 * DAY; await it.ring(); assert.deepEqual((await it.read(quiet, busy)).map(Boolean), [false, true]); assert.equal(it.rows().length, 1); assert.equal(it.count('all'), 1);
    it.t += 37 * DAY; await it.ring(); assert.equal(it.rows().length, 0); assert.equal(it.count('all'), 0);
  },
  async 'there is an end to the boxes, and to the new ones in a day, and whoever has one can go on writing'(storage) {
    const it = boxes(storage, { most: { read: 40, boxes: 5, fresh: 3 } }), mine = fresh(), more = async () => it.write(fresh(), 1); await it.write(mine, 1); assert.deepEqual([await more(), await more(), await more()], ['written', 'written', 404]);
    assert.equal(await it.write(mine, 2), 'written'); it.t += DAY; assert.deepEqual([await more(), await more(), await more()], ['written', 'written', 404], 'five in all'); it.t += DAY; assert.equal(await more(), 404); assert.equal(await it.write(mine, 3), 'written');
    assert.equal(await it.empty(mine), 'empty'); assert.equal(await more(), 'written', 'an empty box makes room'); assert.equal(it.again().rows().length, 5);
  },
  async 'whoever rings a bell rings the phones on it, with what they brought and one sentence that is the same for all'(storage) {
    const { it, apple } = await belled(storage), at = fresh(), mine = apple.has(phone()), tablet = apple.has(phone(80)), what = knock(); assert.equal(await it.hang(at, mine), 'hung'); assert.equal(await it.hang(at, tablet), 'hung'); assert.equal(await it.knock(at, what), 'rung');
    const hex = said => Buffer.from(said, 'base64url').toString('hex'); assert.deepEqual(apple.rang.map(r => r.phone).sort(), [mine, tablet].map(hex).sort());
    for (const { headers, body } of apple.heard) {
      assert.deepEqual(JSON.parse(body), { aps: { alert: { 'loc-key': 'A friend asked you along' }, sound: 'default', 'mutable-content': 1 }, v: 1, ...what }); assert.ok(Buffer.byteLength(body) < 2048, 'half of what Apple takes');
      const { authorization, ...rest } = headers; assert.deepEqual(rest, { 'content-type': 'application/json', 'apns-topic': 'app.sweetwalk.ios', 'apns-push-type': 'alert', 'apns-priority': '10', 'apns-expiration': `${NOON / 1000 + 12 * 3600}`, 'apns-collapse-id': what.about }, 'and how long Apple keeps it says nothing about when two people meet');
    }
    // One of two is enough, and it's the same knock for Apple however often somebody meets.
    apple.loses(tablet); assert.equal(await it.knock(at), 'rung'); apple.loses(mine); assert.equal(await it.knock(at), 'silent');
  },
  async "another word, a bell that nobody hangs on and one that was taken down get the same as nonsense, and no phone rings"(storage) {
    const { it, apple } = await belled(storage), at = fresh(), other = fresh(), gone = fresh(), mine = apple.has(phone()); for (const bell of [at, other, gone]) await it.hang(bell, mine); assert.equal(await it.takeDown(gone), 'down');
    const near = Buffer.from(at.word, 'base64url'); near[31] ^= 1; const said = async bell => { const r = await it.post(JSON.stringify({ v: 1, do: 'ring', ...bell, ...knock() })); return [r.status, await r.text(), r.headers.get('content-type')]; };
    for (const bell of [{ ...at, word: other.word }, { ...at, word: near.toString('base64url') }, fresh(), gone]) assert.deepEqual(await said(bell), [404, '', null]); assert.equal(apple.heard.length, 0);
    // Nor can anybody without the word hang a phone of their own there, or take one down.
    for (const word of [other.word, some(32)]) { assert.equal(await it.hang({ ...at, word }, phone()), 404); assert.equal(await it.takeDown({ ...at, word }), 404); assert.equal(await it.takeDown({ ...at, word }, mine), 404); } assert.equal(it.bells().length, 2); assert.equal(await it.knock(at), 'rung');
    assert.ok(it.bells().every(b => Buffer.from(b.word).toString('base64url') !== at.word), "only the word's print is kept");
  },
  async 'one phone comes down by itself, all of them at once, and one that never hung there too'(storage) {
    const { it, apple } = await belled(storage), at = fresh(), [mine, tablet] = [phone(), phone()].map(p => apple.has(p)); await it.hang(at, mine); await it.hang(at, tablet); assert.equal(await it.takeDown(at, phone()), 'down'); assert.equal(it.bells().length, 2); assert.equal(await it.takeDown(at, mine), 'down'); assert.equal(await it.knock(at), 'rung'); assert.equal(apple.rang.length, 1);
    await it.hang(at, mine); assert.equal(await it.takeDown(at), 'down'); assert.equal(it.bells().length, 0); assert.equal(await it.takeDown(at), 'down'); assert.equal(it.count('all'), 0);
  },
  async 'a bell rings twelve times a day and no more, whatever is hung there meanwhile, and from the next day on again'(storage) {
    const { it, apple } = await belled(storage), at = fresh(), mine = apple.has(phone()); await it.hang(at, mine); for (let n = 0; n < 5; n++) assert.equal(await it.knock(at), 'rung'); await it.hang(at, mine); await it.hang(at, apple.has(phone())); await it.takeDown(at, mine); for (let n = 5; n < MOST.knocks; n++) assert.equal(await it.knock(at), 'rung', `${n}`);
    for (const again of [it, it.again()]) assert.equal(await again.knock(at), 'silent'); assert.equal(apple.heard.length, MOST.knocks, 'Apple never hears of the thirteenth'); const other = fresh(); await it.hang(other, mine); assert.equal(await it.knock(other), 'rung', 'and nobody else has less for it'); it.t += DAY; assert.equal(await it.knock(at), 'rung');
  },
  async 'all bells together have an end too, for a day'(storage) {
    const { it, apple } = await belled(storage, { most: { ...MOST, rung: 3 } }), bells = [fresh(), fresh()], mine = apple.has(phone()); for (const at of bells) await it.hang(at, mine); assert.deepEqual([await it.knock(bells[0]), await it.knock(bells[1]), await it.knock(bells[0]), await it.knock(bells[1])], ['rung', 'rung', 'rung', 'silent']); it.t += DAY; assert.equal(await it.knock(bells[1]), 'rung');
  },
  async 'four phones hang on a bell, and a fifth takes the place of the one that was hung there longest ago'(storage) {
    const { it, apple } = await belled(storage), at = fresh(), all = Array.from({ length: 5 }, () => apple.has(phone())); for (const one of all.slice(0, 4)) { assert.equal(await it.hang(at, one), 'hung'); it.t += DAY; } await it.hang(at, all[0]); it.t += DAY; assert.equal(await it.hang(at, all[4]), 'hung');
    assert.equal(it.bells().length, MOST.phones); assert.equal(it.count('all'), 4); await it.knock(at); assert.deepEqual(apple.rang.map(r => r.phone).sort(), [0, 2, 3, 4].map(i => Buffer.from(all[i], 'base64url').toString('hex')).sort(), 'the first one had been hung up again since');
  },
  async 'a phone that Apple calls gone is thrown away wherever it hangs, and nobody tries it again'(storage) {
    const { it, apple } = await belled(storage), bells = [fresh(), fresh(), fresh()], [mine, yours] = [phone(), phone()].map(p => apple.has(p)); for (const at of bells) await it.hang(at, mine); await it.hang(bells[1], yours); assert.equal(it.count('all'), 4); apple.loses(mine);
    assert.equal(await it.knock(bells[0]), 'silent'); assert.deepEqual(it.bells().map(b => Buffer.from(b.phone).toString('base64url')), [yours]); assert.equal(it.count('all'), 1); assert.deepEqual([await it.knock(bells[0]), await it.knock(bells[1]), await it.knock(bells[2])], [404, 'rung', 404]); assert.equal(apple.heard.length, 2);
  },
  async "a phone that Xcode put the app on isn't rung with our key, and nobody forgets it or says that it was told"(storage) {
    const { it, apple } = await belled(storage), at = fresh(), both = fresh(), [xcodes, mine] = [apple.has(phone(), 'test'), apple.has(phone())]; await it.hang(at, xcodes, 'test'); assert.equal(await it.knock(at), 'silent'); assert.equal(apple.heard.length, 0, 'Apple would refuse the key, and never hears of it');
    // Beside it one from TestFlight rings, each time with the same pass.
    await it.hang(both, xcodes, 'test'); await it.hang(both, mine); for (let n = 0; n < 3; n++) assert.equal(await it.knock(both), 'rung'); assert.deepEqual(apple.heard.map(h => [h.status, h.apple]), [[200, 'live'], [200, 'live'], [200, 'live']]); assert.equal(new Set(apple.heard.map(h => h.headers.authorization)).size, 1);
    // One that says it's from the wrong service is refused by Apple. It still has the app, so it stays where it hangs, and rings once it says the right one.
    const wrong = fresh(); await it.hang(wrong, xcodes); assert.equal(await it.knock(wrong), 'silent'); assert.equal(apple.heard.at(-1).status, 400); assert.equal(it.bells().length, 4); assert.equal(it.count('all'), 4); apple.has(xcodes); assert.equal(await it.knock(wrong), 'rung');
  },
  async 'without a key for Apple, or with one that is no good, it is silent and everything else works'(storage) {
    const good = await createApple({ now: () => NOON }), { PUSH_KEY, PUSH_KEY_ID, APPLE_TEAM } = good.env, at = fresh(), mine = good.has(phone()), said = letter(), told = []; let asked = 0; const send = async (...all) => { asked++; return good.send(...all); };
    for (const env of [{}, { PUSH_KEY }, { PUSH_KEY_ID, APPLE_TEAM }, { PUSH_KEY, PUSH_KEY_ID }, { ...good.env, PUSH_KEY: ' \n' }, { ...good.env, PUSH_KEY: 'not a key' }, { ...good.env, PUSH_KEY_ID: 'short' }, { ...good.env, APPLE_TEAM: 'abcde12345' }]) { const it = boxes(storage, { env, send, tell: size => told.push(size) }); assert.equal(await it.hang(at, mine), 'hung'); assert.equal(await it.knock(at), 'silent'); await it.write(at, 1, said); assert.equal((await it.read(at))[0].letter, said); }
    assert.equal(asked, 0); assert.equal(new Set(told).size, 1, 'a computer without a key says how much it would have been, and that is always the same'); assert.ok(told.length === 7 && told[0] > KNOCK && told[0] < 2048);
    // Somebody else's key gets as far as Apple. Then our pass is thrown away, and the next one is made with whatever key is there by then.
    const strange = await createApple({ now: () => NOON }), wrong = boxes(storage, { env: { ...good.env, PUSH_KEY: strange.env.PUSH_KEY }, send }); assert.equal(await wrong.knock(at), 'silent'); assert.equal(good.heard.at(-1).status, 403); assert.equal(await boxes(storage, { env: good.env, send }).knock(at), 'rung');
  },
  async 'Apple sees one pass for 40 minutes at least and for less than an hour, also when this sleeps in between or two ring at once'(storage) {
    const { it, apple } = await belled(storage, { most: { ...MOST, knocks: 1000 } }), at = fresh(), passes = () => new Set(apple.heard.map(h => h.headers.authorization)).size; await it.hang(at, apple.has(phone())); it.t += 9 * 60_000 + 59_000;
    assert.deepEqual(await Promise.all([it.knock(at), it.knock(at)]), ['rung', 'rung']); for (let n = 0; n < 40; n++) { it.t += 60_000; assert.equal(await (n % 2 ? it.again() : it).knock(at), 'rung', `${n}`); } assert.equal(passes(), 1);
    for (let n = 0; n < 300; n++) { it.t += 60_000; assert.equal(await it.knock(at), 'rung', `${n}`); } assert.ok(passes() >= 6 && passes() <= 9, `${passes()}`);
    // The time in it is right to within ten minutes and no better, and it's gone the next night.
    for (const { headers } of apple.heard) assert.equal(JSON.parse(Buffer.from(headers.authorization.split('.')[1], 'base64url')).iat % 600, 0); it.t += DAY; await it.ring(); assert.equal(storage.sql.exec('SELECT * FROM pass').toArray().length, 0);
  },
  async 'a phone hangs there for 60 days after it last said so, and by the next night nobody knows how often it rang'(storage) {
    const { it, apple } = await belled(storage), quiet = fresh(), busy = fresh(), mine = apple.has(phone()); await it.hang(quiet, mine); assert.equal(await storage.getAlarm(), Math.floor(NOON / DAY + 1) * DAY); await it.hang(busy, mine); await it.write(fresh(), 1); await it.knock(busy); assert.equal(it.count('all'), 3); assert.equal(it.count('rung'), 1);
    it.t += DAY; await it.ring(); assert.deepEqual(it.bells().map(b => [b.day, b.n]), [[null, 0], [null, 0]]); assert.equal(it.count('rung'), undefined); it.t += 29 * DAY; await it.hang(busy, mine); it.t += 30 * DAY; assert.equal(await it.knock(quiet), 404, 'on the day itself, before anybody has tidied up'); await it.ring(); assert.equal(it.bells().length, 1); assert.equal(it.count('all'), 1); assert.equal(await it.knock(busy), 'rung');
  },
  async 'phones take room like boxes, and whoever hangs there already can go on'(storage) {
    const { it } = await belled(storage, { most: { ...MOST, boxes: 4, fresh: 3 } }), at = fresh(), mine = phone(); await it.hang(at, mine); await it.write(fresh(), 1); assert.equal(await it.hang(fresh(), mine), 'hung'); assert.equal(await it.hang(fresh(), mine), 404); assert.equal(await it.hang(at, mine), 'hung'); it.t += DAY; assert.equal(await it.hang(at, phone()), 'hung'); assert.equal(await it.write(fresh(), 1), 404); assert.equal(await it.takeDown(at), 'down'); assert.equal(await it.write(fresh(), 1), 'written');
  },
  // The coach's bells. It's noon when each of these begins, which is half hour 24, and a phone that's new there is woken for the first time the day after.
  async 'the coach wakes a phone once a day at the half hour it said, and there is nothing in it'(storage) {
    const { it, apple } = await belled(storage), at = fresh(), mine = apple.has(phone()), when = []; assert.equal(await it.sleep(at, mine, 36), 'hung'); assert.equal(await storage.getAlarm(), Math.floor(NOON / DAY + 1) * DAY, 'the night comes first'); await it.pass(DAY); assert.equal(apple.heard.length, 0, 'not on the day it was hung there');
    for (let n = 0; n < 4 * 48; n++) { const had = apple.heard.length; await it.pass(HALF); if (apple.heard.length > had) when.push(it.t); } assert.deepEqual(when, [6, 30, 54, 78].map(h => NOON + DAY + h * 3600_000), 'at six in the evening, each day, and at no other time');
    // The whole request, and it's the same for everybody at that moment but for whose phone it is.
    const other = apple.has(phone(80)); await it.sleep(fresh(), other, 24); apple.heard.length = 0; await it.sleep(at, mine, 24); await it.pass(2 * DAY); assert.equal(apple.heard.length, 4); for (const { body, headers: { authorization, 'apns-expiration': until, ...rest } } of apple.heard) { assert.equal(body, '{"aps":{"content-available":1}}'); assert.deepEqual(rest, { 'content-type': 'application/json', 'apns-topic': 'app.sweetwalk.ios', 'apns-push-type': 'background', 'apns-priority': '5' }); assert.equal(until % 1800, 0); assert.match(authorization, /^bearer /); }
    assert.deepEqual(new Set(apple.heard.slice(0, 2).map(h => h.phone)), new Set([mine, other].map(p => Buffer.from(p, 'base64url').toString('hex')))); assert.equal(new Set(apple.heard.slice(0, 2).map(h => JSON.stringify(h.headers))).size, 1);
  },
  async "one alarm does for the night and for the half hours, and whatever comes first moves it"(storage) {
    // An hour after midnight the night's round is set already, for the next midnight. Ten in the evening is before that.
    const early = Math.floor(NOON / DAY) * DAY + 3600_000, { it, apple } = await belled(storage, { t: early }), mine = apple.has(phone()); await it.write(fresh(), 1); assert.equal(await storage.getAlarm(), early + 23 * 3600_000);
    assert.equal(await it.sleep(fresh(), mine, 44), 'hung'); assert.equal(await storage.getAlarm(), early + 21 * 3600_000); await it.pass(21 * 3600_000); assert.equal(apple.rang.length, 1); assert.equal(await storage.getAlarm(), early + 23 * 3600_000, 'and the night comes after it');
  },
  async 'an alarm that comes again wakes nobody twice, and one that comes much too late wakes nobody that day'(storage) {
    const { it, apple } = await belled(storage), at = fresh(), mine = apple.has(phone()); await it.sleep(at, mine, 36); await it.pass(30 * 3600_000); assert.equal(apple.rang.length, 1);
    for (const again of [it, it, it.again()]) await again.ring(); assert.equal(apple.rang.length, 1); it.t += HALF; await it.ring(); assert.equal(apple.rang.length, 1);
    // An hour late is still something, and later than that it isn't what they'd asked for. The day after it goes on.
    it.t = NOON + 2 * DAY + 7 * 3600_000 + HALF - 1; await it.ring(); assert.equal(apple.rang.length, 2); it.t = NOON + 3 * DAY + 7 * 3600_000 + HALF; await it.ring(); await it.ring(); assert.equal(apple.rang.length, 2); it.t = NOON + 4 * DAY + 6 * 3600_000; await it.ring(); assert.equal(apple.rang.length, 3);
    // Nobody was here for days, as at a computer that was off.
    it.t = NOON + 9 * DAY; await it.ring(); assert.equal(apple.rang.length, 3); assert.equal(it.wakes()[0].next * HALF, NOON + 9 * DAY + 6 * 3600_000);
  },
  async 'between two wakes of a phone there are 20 hours, whatever it says and wherever it hangs meanwhile'(storage) {
    const { it, apple } = await belled(storage), at = fresh(), mine = apple.has(phone()), soon = () => Math.floor(it.t / HALF + 1) % 48; await it.sleep(at, mine, 24); await it.pass(DAY); assert.equal(apple.rang.length, 1);
    // It asks for the very next half hour, again and again, for a day.
    for (const again of [() => it.sleep(at, mine, soon()), async () => { await it.takeDown(at); return it.sleep(at, mine, soon()); }, () => it.sleep(fresh(), mine, soon())]) { const from = it.t; apple.heard.length = 0; let last = null; const gaps = []; for (let n = 0; n < 96; n++) { const had = apple.rang.length; assert.equal(await again(), 'hung'); assert.equal(it.wakes().length, 1, 'one phone hangs in one place'); await it.pass(HALF); if (apple.rang.length > had) { assert.equal(apple.rang.length, had + 1); if (last !== null) gaps.push(it.t - last); last = it.t; } } assert.ok(gaps.every(gap => gap >= 20 * 3600_000), `${gaps}`); assert.ok(apple.rang.length <= 3 && it.t - from === 2 * DAY); }
    // Another half hour the next morning counts for that day.
    const own = fresh(), yours = apple.has(phone()); await it.sleep(own, yours, 40); await it.pass(DAY + 12 * 3600_000); apple.heard.length = 0; assert.equal(await it.sleep(own, yours, 36), 'hung'); const evening = Math.floor(it.t / DAY) * DAY + 18 * 3600_000; await it.pass((evening - it.t + DAY) % DAY); assert.deepEqual(apple.rang.map(r => r.phone).includes(Buffer.from(yours, 'base64url').toString('hex')), true);
  },
  async "the coach's bells have a room and a day's end of their own, and friends lose nothing by it"(storage) {
    const { it, apple } = await belled(storage, { most: { ...MOST, wakes: 2, rung: 3 } }), three = [1, 2, 3].map(() => apple.has(phone())), bells = three.map(fresh), friend = fresh(); await it.hang(friend, three[0]); const before = [it.count('all'), it.count('fresh')];
    assert.deepEqual([await it.sleep(bells[0], three[0], 2), await it.sleep(bells[1], three[1], 2), await it.sleep(bells[2], three[2], 2)], ['hung', 'hung', 404]); assert.equal(await it.sleep(bells[0], three[0], 2), 'hung', 'whoever hangs there can go on'); assert.deepEqual([it.count('all'), it.count('fresh')], before);
    await it.pass(37 * 3600_000); assert.equal(apple.rang.length, 2); for (const at of bells.slice(0, 2)) await it.takeDown(at);
    // Two more on the same day, and that was all for today. A friend can still ring as often as before.
    const more = [4, 5].map(() => apple.has(phone())); for (const one of more) assert.equal(await it.sleep(fresh(), one, 46), 'hung'); await it.pass(22 * 3600_000); assert.equal(apple.rang.length, 2); assert.equal(it.count('rung'), undefined); assert.deepEqual([await it.knock(friend), await it.knock(friend), await it.knock(friend), await it.knock(friend)], ['rung', 'rung', 'rung', 'silent']);
    apple.heard.length = 0; await it.pass(DAY); assert.equal(apple.rang.length, 2, 'the next day it is their turn');
  },
  async "nobody wakes or takes down a phone without the bell's word, and a friend's bell and the coach's never share a place"(storage) {
    const { it, apple } = await belled(storage), own = fresh(), friend = fresh(), mine = apple.has(phone()), yours = apple.has(phone()); await it.sleep(own, mine, 36); await it.hang(friend, yours);
    for (const word of [friend.word, some(32)]) { assert.equal(await it.sleep({ ...own, word }, yours, 1), 404); assert.equal(await it.takeDown({ ...own, word }), 404); assert.equal(await it.takeDown({ ...own, word }, mine), 404); } assert.ok(it.wakes().every(b => Buffer.from(b.word).toString('base64url') !== own.word), "only the word's print is kept");
    assert.equal(await it.knock(own), 404, 'nobody can ring it, not even with the word'); assert.equal(await it.hang(own, yours), 404); assert.equal(await it.sleep(friend, mine, 1), 404); assert.equal(await it.knock(friend), 'rung'); assert.equal(it.wakes().length, 1); assert.equal(apple.heard.length, 1);
    assert.equal(await it.takeDown(own), 'down'); assert.equal(await it.takeDown(own), 'down'); assert.equal(it.wakes().length, 0); await it.pass(3 * DAY); assert.equal(apple.heard.length, 1);
  },
  async 'a phone that Apple has lost goes at once, and nobody can tell from here whether there is one'(storage) {
    const { it, apple } = await belled(storage), friend = fresh(), all = [apple.has(phone()), apple.has(phone()), phone(), apple.has(phone(), 'test')], bells = all.map(fresh), said = async (at, one) => { const r = await it.post(JSON.stringify({ v: 1, do: 'bell', ...at, phone: one, apple: 'live', half: 36, days: LASTS.coach })); return [r.status, await r.text(), r.headers.get('content-type')]; };
    const before = await Promise.all(bells.map((at, i) => said(at, all[i]))); assert.equal(new Set(before.map(String)).size, 1); await it.hang(friend, all[1]); apple.loses(all[1]); await it.pass(30 * 3600_000); assert.deepEqual(apple.heard.map(h => h.status).sort(), [200, 400, 400, 410]);
    const left = it.wakes().map(w => Buffer.from(w.phone).toString('base64url')); assert.deepEqual(left.filter(Boolean), [all[0]], 'its name is nowhere any more'); assert.equal(it.bells().length, 0, "nor on a friend's bell"); await it.pass(DAY); assert.equal(apple.heard.length, 5, 'and nobody tries it again');
    // Whoever hung it there hears the same as for one that's there: with the word, and with another.
    for (const at of bells) assert.deepEqual(await said({ ...at, word: some(32) }, phone()), [404, '', null]); assert.deepEqual(await Promise.all(bells.map((at, i) => said(at, all[i]))), before); for (const at of bells) assert.equal(await it.takeDown(at), 'down'); assert.equal(it.wakes().length, 0);
  },
  async 'a phone that Xcode put the app on is never tried, and one that says it is from TestFlight is tried once'(storage) {
    const { it, apple } = await belled(storage), at = fresh(), one = apple.has(phone(), 'test'); await it.sleep(at, one, 36, 'test'); await it.pass(3 * DAY); assert.equal(apple.heard.length, 0); assert.deepEqual(await it.counted(), { hangs: 1, sent: 0, took: 0, gone: 0 });
  },
  async 'without a key for Apple nobody is woken, and everything else goes on'(storage) {
    const told = [], it = boxes(storage, { tell: size => told.push(size), send: () => assert.fail('nobody may ask Apple') }), at = fresh(), box = fresh(); assert.equal(await it.sleep(at, phone(), 36), 'hung'); await it.write(box, 1); await it.pass(3 * DAY - 1); assert.deepEqual(told, [31, 31], 'it hears how much it would have been'); assert.ok((await it.read(box))[0]); assert.deepEqual(await it.counted(), { hangs: 1, sent: 0, took: 0, gone: 0 }); assert.equal(await it.takeDown(at), 'down');
  },
  async 'a phone lapses 14 days after its app was last opened, and a week later nothing says that anybody was woken'(storage) {
    const { it, apple } = await belled(storage), at = fresh(), mine = apple.has(phone()); await it.sleep(at, mine, 36); await it.pass(5 * DAY); assert.equal(apple.rang.length, 4); assert.equal(await it.sleep(at, mine, 36), 'hung'); await it.pass(30 * DAY); assert.equal(apple.rang.length, 4 + 14, 'on the fourteenth day no more'); assert.equal(it.wakes().length, 0);
    assert.equal(storage.sql.exec('SELECT * FROM woken').toArray().length, 0); assert.deepEqual(await it.counted(), { hangs: 0, sent: 0, took: 0, gone: 0 }); assert.equal(await storage.getAlarm(), null, 'and it sleeps');
  },
  async 'however many want the same half hour, each is woken once, a few at a time'(storage) {
    const { it, apple } = await belled(storage), all = Array.from({ length: 50 }, () => apple.has(phone())); let now = 0, most = 0; const crowd = boxes(storage, { env: apple.env, send: async (...all) => { most = Math.max(most, ++now); await new Promise(ok => setTimeout(ok, 1)); try { return await apple.send(...all); } finally { now--; } } });
    for (const one of all) await crowd.sleep(fresh(), one, 36); it.t = NOON; await crowd.pass(30 * 3600_000 - 1); assert.equal(apple.heard.length, 0); it.t = crowd.t + 1; assert.equal(await crowd.pass(1), 2, 'fewer at once than Cloudflare lets out of one alarm'); assert.equal(new Set(apple.rang.map(r => r.phone)).size, 50); assert.equal(apple.heard.length, 50); assert.ok(most <= 6, `${most}`); assert.equal(new Set(apple.heard.map(h => h.headers.authorization)).size, 1);
    assert.deepEqual(await crowd.counted(), { hangs: 50, sent: 50, took: 50, gone: 0 });
  },
  async "when Apple takes none, nobody else is tried in that half hour, and the owner's numbers say so"(storage) {
    let isDown = true, tries = 0, it; const apple = await createApple({ now: () => it.t }); it = boxes(storage, { env: apple.env, send: async (...all) => { tries++; if (isDown) throw new Error('nobody is there'); return apple.send(...all); } }); for (let n = 0; n < 20; n++) await it.sleep(fresh(), apple.has(phone()), 36);
    await it.pass(30 * 3600_000); assert.equal(tries, 6); assert.deepEqual(await it.counted(), { hangs: 20, sent: 6, took: 0, gone: 0 }); isDown = false; await it.pass(DAY); assert.equal(tries, 26); assert.deepEqual(await it.counted(), { hangs: 20, sent: 26, took: 20, gone: 0 });
  },
  async 'without the key of the app it says nothing'(storage) {
    const it = boxes(storage), at = fresh(), body = JSON.stringify({ v: 1, do: 'read', boxes: [at.box] }); for (const key of [null, `Bearer ${'B'.repeat(43)}`, KEY]) { const r = await it.post(body, key); assert.equal(r.status, 404); assert.equal(await r.text(), ''); } assert.equal((await it.post(body)).status, 200);
  },
};
