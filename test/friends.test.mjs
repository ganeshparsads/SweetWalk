// Friends: what the server keeps, what goes to it, and that two people who have never met can work out the same boxes from shared/friends.json. The phone's end is tested against the same file, and against this very server (LettersTests).
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test, { describe } from 'node:test';
import vm from 'node:vm';
import { deflateRawSync } from 'node:zlib';
import { newKey } from '../answers/server.mjs';
import { Boxes, KNOCK, LASTS, MOST, SEALED, meant } from '../edge/friends.mjs';
import { leads } from '../edge/image.mjs';
import { createDisk } from '../server/disk.mjs';
import { createFriends } from '../server/friends.mjs';
import { payload } from '../edge/push.mjs';
import { createApple } from './bells.mjs';
import { CASES, DAY, NOON } from './boxes.mjs';
import { cloud } from './cloud.mjs';
import * as friend from './friend.mjs';
import { listen } from './project.mjs';

const agreed = JSON.parse(readFileSync(new URL('../shared/friends.json', import.meta.url))), { bytes, text } = friend, X = agreed.examples, link = bytes(X.link.secret), json = 'application/json';
const [sam, maya, once] = ['sam', 'maya', 'once'].map(who => friend.pair(bytes(X[who].secret)));

describe('friends: with this computer under the boxes', () => {
  const storage = () => { const disk = createDisk(), alarm = { at: null }; return { ...disk, getAlarm: async () => alarm.at, setAlarm: async at => { alarm.at = at; }, deleteAlarm: async () => { alarm.at = null; } }; };
  for (const [name, work] of Object.entries(CASES)) test(name, () => work(storage()));
});

// MARK: What both ends agree on

test('keys, addresses, words and letters come out as the file says', () => {
  for (const [who, name] of [[sam, 'sam'], [maya, 'maya'], [once, 'once']]) assert.equal(text(who.open), X[name].open);
  for (const name of ['sam', 'maya']) assert.equal(text(bytes(friend.print(bytes(X[name].open))).subarray(0, 16)), X[name].print);
  assert.equal(text(sam.agree(maya.open)), X.agreed); assert.equal(text(maya.agree(sam.open)), X.agreed); assert.equal(text(sam.agree(sam.open)), X.own); assert.equal(friend.nameOf(link), X.link.name);
  assert.equal(text(friend.between(bytes(X.agreed), link, sam.open, maya.open)), X.shared);
  const secrets = { own: X.own, hello: X.link.secret, answer: X.link.secret, 'maker to guest': X.shared, 'guest to maker': X.shared }; assert.deepEqual(Object.keys(X.boxes), Object.keys(secrets));
  for (const [what, b] of Object.entries(X.boxes)) {
    const box = friend.box(bytes(secrets[what]), what); assert.equal(box.at, b.at); assert.equal(box.word, b.word);
    const key = what === 'answer' ? friend.forMaker(sam.agree(once.open), link, once.open, sam.open) : box.key; assert.equal(text(key), b.key, what);
    const letter = what === 'answer' ? friend.answered(b.at, link, sam.open, b.text, once, bytes(b.nonce)) : friend.sealed(box, b.n, b.text, bytes(b.nonce)); assert.equal(letter.length, agreed.sealed); assert.equal(friend.print(letter), b.print, what);
    assert.deepEqual(what === 'answer' ? friend.answerIn(b.at, link, sam, letter) : friend.opened(box, b.n, letter), JSON.parse(b.text)); assert.deepEqual([JSON.parse(b.text).v, JSON.parse(b.text).n], [1, b.n]);
  }
  assert.equal(friend.LETTER, agreed.letter); assert.deepEqual({ sealed: SEALED, days: LASTS, most: MOST }, { sealed: agreed.sealed, days: agreed.days, most: agreed.most });
});
const knockOf = b => friend.knocked({ key: bytes(b.key) }, JSON.parse(b.text).id, b.text, bytes(b.nonce));
test('bells, knocks and an invitation with its answer come out as the file says', () => {
  const shared = bytes(X.shared), ways = ['maker to guest', 'guest to maker']; assert.deepEqual(Object.keys(X.bells), ways.map(way => `${way}, bell`)); assert.deepEqual(Object.keys(X.later).slice(1), ways); assert.deepEqual({ text: friend.KNOCK, sealed: KNOCK }, agreed.knock);
  for (const way of ways) {
    const b = X.bells[`${way}, bell`], bell = friend.bell(shared, way), { about, knock } = knockOf(b), said = JSON.parse(b.text); assert.deepEqual([bell.at, bell.word, text(bell.key)], [b.at, b.word, b.key]); assert.equal(about, b.about); assert.equal(knock.length, KNOCK); assert.equal(friend.print(knock), b.print); assert.deepEqual(friend.knockIn(bell, { about, knock }), said);
    // It opens with this bell's key, for what it's about, and in no other way.
    const other = friend.bell(shared, ways.find(w => w !== way)), changed = Buffer.from(knock); changed[40] ^= 1; for (const [key, what] of [[other, { about, knock }], [bell, { about: other.at, knock }], [bell, { about, knock: changed }], [friend.box(shared, way), { about, knock }]]) assert.equal(friend.knockIn(key, what), null);
    const box = friend.box(shared, way), l = X.later[way], letter = friend.sealed(box, l.n, l.text, bytes(l.nonce)); assert.equal(friend.print(letter), l.print); assert.deepEqual(friend.opened(box, l.n, letter), JSON.parse(l.text)); assert.ok(l.n > X.boxes[way].n);
  }
  // What a friend is told, field by field, and nothing else (I3). The knock has no position, and no name either.
  const { along: [asked], ...rest } = JSON.parse(X.later['maker to guest'].text), { answers: [answer] } = JSON.parse(X.later['guest to maker'].text), [knock, back] = ways.map(way => JSON.parse(X.bells[`${way}, bell`].text));
  assert.deepEqual(Object.keys(asked).sort(), ['at', 'for', 'id', 'meet', 'place', 'zone']); assert.deepEqual(Object.keys(rest).sort(), ['asked', 'n', 'name', 'picture', 'sweet', 'v', 'walks']); assert.deepEqual(Object.keys(answer).sort(), ['at', 'id', 'in', 'meet']); assert.deepEqual([answer.id, answer.meet, answer.at], [asked.id, asked.meet, asked.at]);
  // What somebody said counts for that place and nearly that time, and for nothing else.
  for (const [change, still] of [[{}, true], [{ meet: asked.meet + 600 }, true], [{ meet: asked.meet - 601 }, null], [{ at: '45.52341,-122.68120' }, null], [{ id: X.bells['guest to maker, bell'].at }, null]]) assert.equal(friend.saidTo({ ...asked, ...change }, [answer]), still);
  const { at, ...said } = asked; for (const [one, is] of [[knock, 'asks'], [back, 'in']]) assert.deepEqual(one, { v: 1, n: 1, is, ...said }); assert.match(at, /^-?\d{1,2}\.\d{5},-?\d{1,3}\.\d{5}$/);
});
/** A letter where the file has only its name, and a knock too. */
const LETTERS = { ...Object.fromEntries(Object.entries(X.boxes).map(([what, b]) => [`<${what}>`, text(what === 'answer' ? friend.answered(b.at, link, sam.open, b.text, once, bytes(b.nonce)) : friend.sealed({ at: b.at, key: bytes(b.key) }, b.n, b.text, bytes(b.nonce)))])), ...Object.fromEntries(Object.entries(X.bells).map(([what, b]) => [`<${what}>`, text(knockOf(b).knock)])) };
const filled = said => JSON.parse(JSON.stringify(said), (_, v) => LETTERS[v] ?? v);

/** The very front and the very object, on this computer. `sent` is what went on from the front, and `knock` is somebody at the door. */
async function served(work, options = {}) {
  const key = newKey(), it = createFriends({ key, ...options }), sent = [], { getByName } = it.env.CLOUD_FRIENDS; it.env.CLOUD_FRIENDS.getByName = name => ({ fetch: (url, init) => { sent.push({ name, url, ...init }); return getByName(name).fetch(url, init); } });
  const url = `http://127.0.0.1:${await listen(it.server)}`, knock = (body, { path = '/friends', method = 'POST', headers = {} } = {}) => fetch(url + path, { method, headers: { ...(method === 'POST' && { 'content-type': json, authorization: `Bearer ${key}` }), ...headers }, ...(method === 'POST' && { body: typeof body === 'string' ? body : JSON.stringify(body) }) });
  try { return await work({ ...it, url, key, sent, knock, person: (name, picture, more) => friend.createFriend({ url, key, name, picture, ...more }) }); } finally { it.server.close(); it.server.closeAllConnections(); it.disk.close(); }
}
/** The same with Apple at the other end, and a phone there for the one in the file. */
async function rings(work, options) { const apple = await createApple(options), { PUSH_KEY: key, PUSH_KEY_ID: id, APPLE_TEAM: team } = apple.env; apple.has(X.phone); return served(it => work({ ...it, apple }), { ...options, push: { key, id }, team, send: apple.send }); }
test('the door takes the asks in the file, answers the way it says, and refuses the rest without a word', () => rings(async ({ knock, sent, apple }) => {
  const [read, hello, write, empty, bell, ring, takeDown, takeAll, sleep, wakeNoMore] = agreed.door.asks, say = async ask => { const r = await knock(filled(ask)); assert.equal(r.status, 200, JSON.stringify(ask)); assert.equal(r.headers.get('content-type'), json); assert.equal(r.headers.get('cache-control'), 'no-store'); return r.json(); };
  const { answers } = agreed.door, [written, newer, taken] = answers.write, answer = { ...hello, box: X.boxes.answer.at, word: X.boxes.answer.word, letter: '<answer>' };
  assert.deepEqual(await say(answer), written); assert.deepEqual(await say(read), filled(answers.read)); assert.deepEqual(await say(hello), written); assert.deepEqual(await say(write), written); assert.deepEqual(await say({ ...write, n: write.n - 1 }), newer); assert.deepEqual(await say({ ...hello, letter: '<own>' }), taken);
  const [rung, silent] = answers.ring; assert.deepEqual(await say(bell), answers.bell); assert.deepEqual(await say(ring), rung); apple.loses(bell.phone); assert.deepEqual(await say(ring), silent); assert.equal((await knock(filled(ring))).status, 404); await say(bell); for (const ask of [takeDown, takeDown, takeAll]) assert.deepEqual(await say(ask), answers.unbell); assert.equal((await knock(filled(ring))).status, 404);
  for (const _ of [1, 2]) { assert.deepEqual(await say(sleep), answers.bell); assert.deepEqual(await say(sleep), answers.bell); assert.deepEqual(await say(wakeNoMore), answers.unbell); }
  assert.deepEqual(await say(empty), answers.empty); assert.deepEqual((await say(read)).boxes[0], null); assert.deepEqual(await say({ ...read, boxes: Array(agreed.most.read).fill(read.boxes[0]) }), { boxes: Array(agreed.most.read).fill(null) });
  const refused = [...agreed.door.refused, { why: 'more boxes than anybody has', ask: { ...read, boxes: Array(agreed.most.read + 1).fill(read.boxes[0]) } }];
  for (const { why, ask } of refused) { assert.equal(meant(filled(ask)), null, why); const r = await knock(filled(ask)); assert.equal(r.status, 404, why); assert.equal(await r.text(), ''); assert.equal(r.headers.get('content-type'), null); }
  for (const body of ['', '{', '"read"', '[]', 'x'.repeat(16_641)]) assert.equal((await knock(body)).status, 404); assert.ok(sent.every(s => Object.keys(s.headers).join() === 'content-type,authorization'));
}));
test('only the front leads there, and it passes on nothing about who knocks', () => served(async ({ knock, sent, env }) => {
  const [ask] = agreed.door.asks, about = { 'x-forwarded-for': '203.0.113.7', cookie: 'a=b', 'user-agent': 'SweetWalk/1' }; assert.equal((await knock(ask, { headers: about })).status, 200);
  assert.deepEqual(sent.map(({ name, url, headers }) => [name, url, Object.keys(headers)]), [['the one', 'http://detour/friends', ['content-type', 'authorization']]]); assert.ok(!JSON.stringify(sent).includes('203.0.113.7'));
  for (const how of [{ method: 'GET' }, { method: 'PUT' }, { path: '/friends/' }, { path: '/friends?x=1' }, { path: '/boxes' }, { headers: { 'content-type': 'text/plain' } }, { headers: { authorization: 'Bearer nobody' } }]) { const r = await knock(ask, how); assert.equal(r.status, 404, JSON.stringify(how)); assert.equal(await r.text(), ''); }
  env.KNOCKS.limit = async () => ({ success: false }); const before = sent.length; assert.equal((await knock(ask)).status, 404); assert.equal(sent.length, before, 'too many knocks from one place stop at the front');
}));

// MARK: Two people

test('two who have never met are friends with one link and one yes', () => served(async ({ person, url }) => {
  const sam = person('Sam', 3), maya = person('Maya', 2), link = await sam.link(); assert.match(link, /#[\w-]{43}$/); assert.equal(link.slice(0, -43), `${url}/friend#`, 'and nothing else is in it');
  assert.deepEqual([(await maya.open(link)).name, maya.friends.length, (await sam.look()).length], ['Sam', 0, 0], 'looking at it tells nobody'); const his = await maya.yes(link); assert.equal(his.name, 'Sam'); const [hers] = await sam.look(); assert.deepEqual([hers.name, hers.picture], ['Maya', 2]);
  await sam.show('food', '2026-12-25'); await sam.show('food', '2026-12-25'); await maya.look(); assert.deepEqual(his.walks, ['2026-12-25 food']);
  await maya.sweet(his, his.walks[0]); await maya.along(his); await sam.look(); assert.deepEqual([hers.sweet, hers.asked], [['2026-12-25 food'], friend.dayOf(Date.now())]); await maya.sweet(his, his.walks[0], false); await sam.look(); assert.deepEqual(hers.sweet, []);
  await sam.remove(hers); await maya.look(); assert.deepEqual([his.name, his.walks], ['Sam', []], "nobody says that it's over, and nothing is there");
}));
test('one link makes one friend, also of two at the same instant, and whoever finds it later learns nothing', () => served(async ({ person, disk }) => {
  const sam = person('Sam', 3), all = ['Maya', 'Priya'].map((name, i) => person(name, i)), link = await sam.link(), secret = friend.secretIn(link), said = await Promise.all(all.map(p => p.yes(link))); assert.equal(said.filter(Boolean).length, 1); assert.equal((await sam.look()).length, 1);
  assert.equal(sam.friends[0].name, all[said.findIndex(Boolean)].friends[0] && ['Maya', 'Priya'][said.findIndex(Boolean)]); assert.equal(await person('Jo', 4).open(link), null); assert.equal(await person('Jo', 4).yes(link), null);
  // While the yes is still lying there, somebody with the link has its address and its word, and still can't open it.
  const next = await sam.link(), at = friend.box(friend.secretIn(next), 'answer'); await all[0].yes(next); const row = disk.sql.exec('SELECT letter FROM boxes WHERE at = ?', bytes(at.at)).toArray()[0], letter = Buffer.from(row.letter); assert.equal(friend.opened(at, 1, letter), null); assert.equal(friend.opened(at, 1, letter.subarray(32)), null); assert.equal(friend.answerIn(at.at, friend.secretIn(next), person('Jo', 4).mine, letter), null); assert.notEqual(text(secret), text(friend.secretIn(next)));
}));
test("a link that nobody uses is dead after a week, and a server that was emptied fills again", async () => { let t = NOON; await served(async ({ person, disk, ring }) => {
  const now = () => t, sam = person('Sam', 3, { now }), maya = person('Maya', 2, { now }), old = await sam.link(), link = await sam.link(); await maya.yes(link); await sam.look(); await sam.show('food'); t += 7 * DAY; await ring(); assert.equal(await maya.open(old), null); assert.equal(await maya.yes(old), null);
  disk.sql.exec('DELETE FROM boxes'); await maya.look(); assert.deepEqual(maya.friends[0].walks, []); await sam.show('green'); await maya.look(); assert.equal(maya.friends[0].walks.length, 2);
}, { now: () => t }); });

// MARK: Asking somebody along

/** Two friends, each with a phone on their bell. `his` is how Maya sees Sam, and `hers` is how Sam sees Maya. */
async function friends({ person, url, key, apple }, more = {}) {
  const [sam, maya] = [['Sam Exampleson', 3], ['Maya of Nowhere', 6]].map(([name, picture]) => person(name, picture, { url, key, ...more })), his = await maya.yes(await sam.link()), [hers] = await sam.look(), phones = [1, 2].map(n => apple.has(Buffer.alloc(32, n).toString('base64url'))); await sam.hang(hers, phones[0]); await maya.hang(his, phones[1]); return { sam, maya, his, hers, phones };
}
const PLAN = { for: 'dumplings', place: 'Lucky Fold', at: '45.52340,-122.68120', zone: 'America/Los_Angeles' };
/** What a phone could make of the knocks it got, with the key to its bell. */
const opened = (apple, phone, bell) => apple.rang.filter(r => r.phone === Buffer.from(phone, 'base64url').toString('hex')).map(({ about, knock }) => friend.knockIn(bell, { about, knock: bytes(knock) }));

test('somebody asks a friend along, hears back, moves it and calls it off, and each time the right phone rings', async () => { let t = Date.parse('2026-12-27T19:23:45Z'); const now = () => t; await rings(async it => {
  const { sam, maya, his, hers, phones: [sams, mayas] } = await friends(it, { now }), meet = t / 1000 + 86_400; assert.equal(await sam.along(hers, { ...PLAN, meet }), true); await maya.look(); const [asked] = his.along; assert.deepEqual(asked, { id: hers.said.along[0].id, ...PLAN, meet }); assert.equal(his.asked, friend.dayOf(t), 'an older app sees the day, as before');
  assert.equal(friend.saidTo(asked, hers.answers), null); assert.equal(await maya.answer(his, true), true); await sam.look(); assert.equal(friend.saidTo(hers.said.along[0], hers.answers), true);
  // A few minutes don't matter, unless they add up. Then the yes from before doesn't count any more.
  assert.equal(await sam.move(hers, meet + 8 * 60), undefined); assert.equal(friend.saidTo(hers.said.along[0], hers.answers), true); assert.equal(await sam.move(hers, meet + 16 * 60), true); assert.equal(friend.saidTo(hers.said.along[0], hers.answers), null); await maya.look(); assert.equal(his.along[0].meet, meet + 16 * 60); await maya.answer(his, false); await sam.look(); assert.equal(friend.saidTo(hers.said.along[0], hers.answers), false);
  assert.equal(await sam.off(hers), true); await maya.look(); assert.equal(his.along[0].off, true); const { id } = asked, said = (is, meet) => ({ v: 1, n: 1, is, id, for: PLAN.for, place: PLAN.place, meet, zone: PLAN.zone });
  assert.deepEqual(opened(it.apple, mayas, his.myBell), [said('asks', meet), said('moved', meet + 16 * 60), said('off', meet + 16 * 60)]); assert.deepEqual(opened(it.apple, sams, hers.myBell), [said('in', meet), said('cant', meet + 16 * 60)]); assert.deepEqual(opened(it.apple, sams, his.myBell), [null, null], "nobody else's key opens them");
  // Once the time has passed it's in no letter any more, and nobody is asked about it.
  t += 2 * DAY; await maya.look(); assert.deepEqual(his.along, []); await sam.along(hers, { ...PLAN, meet: t / 1000 + 3600 }); await maya.answer(his, true, (await maya.look())[0].along[0].id); assert.equal(hers.said.along.length, 1); assert.equal(his.said.answers.length, 1);
  // Letting go takes both bells down, so nobody can ring either of them.
  await sam.remove(hers); const before = it.apple.heard.length; assert.equal(await maya.along(his, { ...PLAN, meet: t / 1000 + 3600 }), null); assert.equal(await sam.ring(hers, 'asks', { id, ...PLAN, meet }), null); assert.equal(it.apple.heard.length, before); assert.equal(it.disk.sql.exec('SELECT * FROM bells').toArray().length, 0);
}, { now }); });

test('neither the server nor Apple ever gets a word of who asks whom, to what, where or when', async () => { let t = Date.parse('2026-12-27T19:23:45Z'); const now = () => t; await rings(async it => {
  const asked = [], send = (to, init) => { asked.push(JSON.stringify([to, init])); return fetch(to, init); }, { sam, maya, his, hers, phones } = await friends(it, { now, send }), meet = t / 1000 + 60_000, { apple, disk, sent } = it;
  await sam.along(hers, { ...PLAN, meet }); await maya.look(); await maya.answer(his, true); await sam.move(hers, meet + 2400); await maya.look(); await maya.answer(his, false); await sam.off(hers); await maya.along(his, { ...PLAN, for: 'a walk to nowhere in particular, for as long as it takes', place: 'Second Chapter', meet: meet + 90 });
  const tables = disk.db.prepare("SELECT name FROM sqlite_master WHERE type = 'table'").all().map(({ name }) => name), rows = tables.flatMap(name => disk.db.prepare(`SELECT * FROM ${name}`).all().flatMap(r => Object.values(r).map(v => v instanceof Uint8Array ? Buffer.from(v).toString('latin1') : String(v)))), heard = apple.heard.map(h => JSON.stringify(h)), seen = [...asked, ...sent.map(s => JSON.stringify([s.url, s.headers, `${s.body && Buffer.from(s.body)}`])), ...heard];
  // Once as it is, and once with the wrapping off everything that has one.
  const everything = [...rows, ...seen, ...seen.flatMap(a => [...a.matchAll(/[\w-]{16,}/g)].map(([m]) => bytes(m).toString('latin1')))].join('\n'), ids = [...hers.said.along, ...his.said.along].map(a => a.id), minute = s => new Date(s * 1000).toISOString().slice(11, 16);
  const words = ['dumplings', 'nowhere in', 'Lucky', 'Fold', 'Second Chapter', '45.52', '122.68', 'Los_Angeles', 'Exampleson', 'of Nowhere', ...ids, ...ids.map(id => bytes(id).toString('latin1')), ...[meet, meet + 2400, meet + 90].flatMap(m => [`${m}`, minute(m), Buffer.from(m.toString(16), 'hex').toString('latin1')]), ...['asks', 'moved', 'off', 'in', 'cant', 'for', 'place', 'meet', 'zone', 'along', 'answers', 'id', 'is', 'name'].map(w => `"${w}"`)];
  assert.ok(apple.rang.length === 6 && words.length > 30); for (const word of words) assert.ok(!everything.includes(word), word);
  // Every knock is as big as every other, and what goes along is the same but for the moment it was sent, our pass, and which knocks take each other's place.
  assert.equal(new Set(apple.heard.map(h => h.body.length)).size, 1); assert.equal(new Set(asked.filter(a => a.includes('\\"ring\\"')).map(a => a.length)).size, 1); assert.equal(new Set(apple.heard.map(({ headers: { authorization, 'apns-collapse-id': about, ...rest } }) => JSON.stringify(rest))).size, 1);
  // Asked, moved and called off belong together. The answer to them has another mark, so nobody can tell from it whose phones belong together.
  const marks = phones.map(p => [...new Set(apple.rang.filter(r => r.phone === bytes(p).toString('hex')).map(r => r.about))]); assert.deepEqual(marks.map(m => m.length), [2, 1]); assert.equal(new Set(marks.flat()).size, 3);
  // What stays of a bell: where it is, the print of its word, a phone, which of Apple's services that's from, the day, how often it rang on it, and its last day.
  assert.deepEqual(disk.db.prepare('PRAGMA table_info(bells)').all().map(c => c.name), ['at', 'phone', 'word', 'apple', 'day', 'n', 'until']); const today = Math.floor(t / DAY), bells = disk.db.prepare('SELECT * FROM bells').all();
  assert.deepEqual(bells.map(b => [text(b.phone), b.apple, b.day, b.n, b.until]).sort(), [[phones[0], 'live', today, 3, today + 60], [phones[1], 'live', today, 3, today + 60]].sort()); for (const [bell, word] of [[his.myBell, his.myBell.word], [hers.myBell, hers.myBell.word]]) assert.equal(text(bells.find(b => text(b.at) === bell.at).word), friend.print(bytes(word)));
  assert.deepEqual(tables.sort(), ['bells', 'boxes', 'counts', 'pass', 'wakes', 'woken']); for (const name of ['wakes', 'woken']) assert.equal(disk.db.prepare(`SELECT count(*) AS n FROM ${name}`).get().n, 0, 'and nothing of friends is among what the coach has'); assert.equal(disk.db.prepare('SELECT until FROM pass').get().until % 600_000, 0, 'our pass for Apple is right to within ten minutes, and is about nobody');
}, { now }); });

test("of a phone that's woken for the coach it keeps what Apple calls it, a random bell, its half hour, until when, and from when it may be woken again", async () => {
  // Every statement is written down, with all that goes into it.
  let t = NOON; const apple = await createApple({ now: () => t }), disk = createDisk(), wrote = [], alarms = [], said = { exec(q, ...v) { wrote.push([q, ...v]); return disk.sql.exec(q, ...v); } }, key = 'A'.repeat(43), [phone, box, word] = [apple.has(Buffer.alloc(32, 7).toString('base64url')), Buffer.alloc(16, 8).toString('base64url'), Buffer.alloc(32, 9).toString('base64url')];
  const boxes = new Boxes({ storage: { ...disk, sql: said, getAlarm: async () => null, setAlarm: async at => { alarms.push(at); } } }, { ANSWERS_KEY: key, ...apple.env }, { now: () => t, send: apple.send }), ask = (say, more) => boxes.fetch(new Request('http://detour/friends', { method: 'POST', headers: { authorization: `Bearer ${key}`, ...more }, body: JSON.stringify({ v: 1, box, word, ...say }) }));
  // Three minutes and some past the hour, so whatever is finer than the half hour shows. Who's asking says who they are, too, and nobody listens.
  t += 187_654; const hangs = { do: 'bell', phone, apple: 'live', half: 33, days: LASTS.coach }; assert.equal((await ask(hangs, { cookie: 'who=somebody', 'user-agent': 'SweetWalk/1', 'x-forwarded-for': '203.0.113.7' })).status, 200); t += 2 * DAY + 187_654; await boxes.alarm(); await ask(hangs); t = Math.floor(t / DAY) * DAY + 33.2 * DAY / 48; await boxes.alarm(); assert.equal(apple.rang.length, 1);
  const kept = disk.db.prepare('SELECT * FROM wakes').all(), today = Math.floor(t / DAY); assert.equal(kept.length, 1); const [{ next, free, until, ...rest }] = kept; assert.deepEqual(Object.keys(kept[0]), ['at', 'word', 'phone', 'apple', 'next', 'free', 'until']); assert.deepEqual([text(rest.at), text(rest.word), text(rest.phone), rest.apple], [box, friend.print(bytes(word)), phone, 'live']); assert.deepEqual([next, free, until], [today * 48 + 33 + 48, today * 48 + 33 + 40, today + 14]);
  // Beside our own pass for Apple nothing else is ever written, looked for or counted: no account, no signature, no kind of walk, and no time that's finer than the half hour.
  const pass = disk.db.prepare('SELECT * FROM pass').get(), known = [box, phone, friend.print(bytes(word))]; for (const [q, ...values] of wrote) for (const v of values) assert.ok(v instanceof Uint8Array ? known.includes(text(v)) : typeof v === 'number' ? v < 3_000_000 || /pass/.test(q) : ['live', 'all'].includes(v) || v === pass.text, `${q}: ${v}`);
  assert.deepEqual([...new Set(wrote.flatMap(([q]) => /^(?:INSERT(?: OR REPLACE)? INTO|UPDATE|DELETE FROM) (\w+)/.exec(q)?.[1] ?? []))].sort(), ['bells', 'boxes', 'counts', 'pass', 'wakes', 'woken']); assert.ok(alarms.every(at => at % (DAY / 48) === 0)); assert.deepEqual(disk.db.prepare('SELECT * FROM woken').all().map(r => Object.values(r)).at(-1), [today, 1, 1, 0]);
  for (const more of [{ who: 'somebody' }, { purse: 'somebody' }, { by: 'somebody' }, { kind: 'dumplings' }]) assert.equal((await ask({ ...hangs, ...more })).status, 404);
});
test("a phone's name for Apple is in no answer, no log and no error, whatever goes wrong", async t => {
  const said = [], wrote = [], heard = what => (...all) => { said.push([what, ...all].map(a => a?.stack ?? String(a)).join(' ')); return true; }; for (const name of ['log', 'info', 'warn', 'error', 'debug', 'trace']) t.mock.method(console, name, heard(name)); for (const out of [process.stdout, process.stderr]) { const write = out.write.bind(out); t.mock.method(out, 'write', (chunk, ...rest) => { wrote.push(Buffer.from(chunk).toString('latin1')); return write(chunk, ...rest); }); }
  const apple = await createApple(), phone = Buffer.alloc(32, 7).toString('base64url'), forms = [phone, bytes(phone).toString('hex'), bytes(phone).toString('base64'), bytes(phone).toString('latin1')]; let how = 'fine'; const broken = { fine: apple.send, thrown: async url => { throw new Error(`${url} isn't there`); }, odd: async url => new Response(`<b>${url}</b>`, { status: 500 }), away: async url => new Response(null, { status: 307, headers: { location: `https://nobody.example/${url}` } }), unknown: async url => Response.json({ reason: 'Unregistered', url }, { status: 410 }) };
  const answers = []; await served(async ({ knock }) => {
    const [, , , , bell, ring, , takeAll] = agreed.door.asks, ask = async say => { const r = await knock(filled(say)); answers.push(JSON.stringify([r.status, [...r.headers], await r.text()])); return answers.at(-1); }; await ask({ ...bell, phone });
    for (how of ['fine', 'thrown', 'odd', 'away', 'unknown']) { if (how === 'fine') apple.has(phone); assert.match(await ask(ring), how === 'fine' ? /rung/ : /silent/, how); } assert.match(await ask(ring), /404/); await ask({ ...bell, phone }); await ask({ ...bell, phone, days: 1 }); await ask({ ...takeAll, word: X.boxes.own.word }); await ask(takeAll);
  }, { push: { key: apple.env.PUSH_KEY, id: apple.env.PUSH_KEY_ID }, team: apple.env.APPLE_TEAM, send: (...all) => broken[how](...all) });
  // A computer without a key says how much it would have been, and not for whom.
  const told = []; await served(async ({ knock }) => { const [, , , , bell, ring] = agreed.door.asks; await knock(filled({ ...bell, phone })); await knock(filled(ring)); }, { tell: size => told.push(size) }); assert.deepEqual(told, [payload('A'.repeat(22), 'B'.repeat(1403)).length]);
  assert.ok(answers.length > 9); for (const form of forms) assert.ok(![...wrote, ...answers].some(line => line.includes(form)), form); assert.deepEqual(said, [], 'and nothing is ever logged at all');
});

// MARK: What a week of it leaves behind

test('after a week of two friends there is nothing on the server, and there was nothing on the way, that says who they are, when they walk or what for', async () => { let t = Date.parse('2026-12-21T17:23:45Z'); await served(async ({ key, disk, alarm, sent, ring, url }) => {
  const asked = [], send = (to, init) => { asked.push(JSON.stringify([to, init])); return fetch(to, init); }, now = () => t, [sam, maya] = [['Sam Exampleson', 3], ['Maya of Nowhere', 6]].map(([name, picture]) => friend.createFriend({ url, key, name, picture, now, send }));
  const link = await sam.link(); await maya.yes(link); await sam.look(); const [hers] = sam.friends, [his] = maya.friends, days = [];
  for (const kind of [...friend.KINDS, 'food']) { days.push(friend.dayOf(t)); await sam.show(kind); if (kind !== 'games') await maya.show(kind); t += 3_600_000; await maya.look(); await maya.sweet(his, his.walks.at(-1)); await sam.look(); if (kind === 'shows') await sam.along(hers); t += DAY - 3_600_000; await ring(); }
  await sam.link(); await sam.call('Sam of the Hill'); const rows = disk.db.prepare('SELECT * FROM boxes').all(), kept = rows.flatMap(r => Object.values(r)).filter(v => v instanceof Uint8Array).map(v => Buffer.from(v)); assert.equal(rows.length, 3, 'two boxes between them, and the first letter of a link that is still out');
  // Every table, every column, and every byte that went by. Letters are looked at as they are and with their wrapping off.
  const everything = [...disk.db.prepare("SELECT name FROM sqlite_master WHERE type = 'table'").all().flatMap(({ name }) => disk.db.prepare(`SELECT * FROM ${name}`).all().flatMap(r => Object.values(r).map(v => v instanceof Uint8Array ? Buffer.from(v).toString('latin1') : String(v)))), ...asked, ...asked.flatMap(a => [...a.matchAll(/[\w-]{43,}/g)].map(([m]) => bytes(m).toString('latin1'))), ...sent.map(s => JSON.stringify([s.url, s.headers]))].join('\n');
  // Short words turn up in noise by themselves, so these are longer, or have something beside them that isn't in base64.
  const persons = [sam, maya].flatMap(p => [text(p.mine.open), p.mine.open.toString('latin1'), p.mine.open.toString('hex')]), words = ['Exampleson', 'Nowhere', 'the Hill', ...['name', 'picture', 'walks', 'sweet', 'asked', 'key'].map(w => `"${w}"`), ...days, ...friend.KINDS.map(k => ` ${k}`), ...friend.KINDS.map(k => `"${k}`), link.split('#')[1], ...persons];
  for (const word of words) assert.ok(!everything.includes(word), word);
  // A sealed letter looks like noise. One that didn't would get shorter here, by its spaces alone.
  for (const letter of kept.filter(b => b.length > 32)) { assert.equal(letter.length, SEALED, 'one size for all of them'); assert.ok(deflateRawSync(letter).length >= letter.length); }
  // No two boxes have anything in common, and nothing says which was made after which.
  assert.equal(new Set(kept.map(b => b.toString('hex'))).size, kept.length); assert.match(disk.db.prepare("SELECT sql FROM sqlite_master WHERE name = 'boxes'").get().sql, /WITHOUT ROWID$/);
  // Whole days, and how often one letter took the place of another.
  const today = Math.floor(t / DAY); for (const { n, until } of rows) { assert.ok(until > today && until <= today + 60); assert.ok(n === 1 || n % 1e6 < 100, `${n}`); } assert.equal(alarm.at % DAY, 0); assert.deepEqual(disk.db.prepare('SELECT * FROM counts').all().map(({ name, day }) => [name, day <= today]), [['all', true], ['fresh', true]]);
}, { now: () => t }); });

// MARK: The page behind a link

test('the page says what this is, asks for nothing, loads nothing and gives the secret to nobody but the app', () => served(async ({ knock }) => {
  const get = async headers => { const r = await knock(null, { path: '/friend', method: 'GET', headers }); assert.equal(r.status, 200); return { html: await r.text(), headers: r.headers }; };
  for (const [lang, title] of [['en-US,en;q=0.9', 'Be friends on Sweet Walk?'], ['es-MX,es;q=0.9', '¿Somos amigos en Sweet Walk?'], ['de"><script>alert(1)</script>', 'Be friends on Sweet Walk?'], ['', 'Be friends on Sweet Walk?']]) {
    const { html, headers } = await get({ 'accept-language': lang }), policy = headers.get('content-security-policy'); assert.ok(html.includes(`<title>${title}</title>`)); assert.ok(!html.includes('alert(1)'));
    assert.match(policy, /^default-src 'none'; script-src 'sha256-[\w+/]{43}='; style-src 'sha256-[\w+/]{43}='; base-uri 'none'; form-action 'none'; frame-ancestors 'none'$/); assert.deepEqual(['referrer-policy', 'x-content-type-options', 'cache-control', 'cross-origin-opener-policy'].map(h => headers.get(h)), ['no-referrer', 'nosniff', 'no-store', 'same-origin']); assert.equal(headers.get('set-cookie'), null);
    // Our own scheme is the only place to go to, and nothing on the page could take anything anywhere else.
    assert.deepEqual([...html.matchAll(/[\w.:]*\/\/[^'"\s]*/g)].map(([m]) => m), ['sweetwalk://friend']); assert.equal(html.match(/<script/g).length, 1); assert.equal(html.match(/<style/g).length, 1);
    for (const word of ['src=', 'url(', '@import', '<link', '<img', '<form', '<input', '<iframe', 'fetch', 'sendbeacon', 'xmlhttprequest', 'websocket', 'storage', 'cookie', 'innerhtml', 'postmessage']) assert.ok(!html.toLowerCase().includes(word), `${word} is on the page`); assert.doesNotMatch(html, /\son\w+\s*=/);
  }
}));
test('its one script puts a whole secret into the button and shows nothing of any other', () => served(async ({ knock }) => {
  const html = await (await knock(null, { path: '/friend', method: 'GET' })).text(), [, script] = html.match(/<script>([^]*)<\/script>/), secret = `#${X.link.secret}`;
  // Where the button leads and what's hidden is all it may change, so no word of a link ever turns up on the page.
  const only = it => new Proxy(it, { set(of, name, to) { assert.ok(['hidden', 'href'].includes(name), `it sets ${String(name)}`); of[name] = to; return true; } });
  function opened(hash) { const button = only({ hidden: true, setAttribute(name, to) { this[name] = to; }, removeAttribute(name) { delete this[name]; } }), part = only({ hidden: true }), heard = {}, location = { hash }; vm.runInNewContext(script, { location, document: { getElementById: id => ({ open: button, part })[id] }, addEventListener: (what, then) => { heard[what] = then; } }); return { button, part, turn: to => { location.hash = to; heard.hashchange(); } }; }
  const good = opened(secret); assert.deepEqual([good.button.hidden, good.button.href, good.part.hidden], [false, `sweetwalk://friend${secret}`, true]); good.turn('#else'); assert.deepEqual([good.button.hidden, good.button.href, good.part.hidden], [true, undefined, false]);
  for (const bad of ['', '#', '#short', `${secret}x`, `${secret}?a`, '#javascript:alert(1)', `#${'<'.repeat(43)}`, `#${'%'.repeat(43)}`]) { const { button, part } = opened(bad); assert.deepEqual([button.hidden, button.href, part.hidden], [true, undefined, false], bad); }
}));
test("Apple's file names the app by the number that's a setting, and without one there's no such file", async () => {
  const path = '/.well-known/apple-app-site-association', file = ({ knock }) => knock(null, { path, method: 'GET' });
  await served(async it => { const r = await file(it); assert.equal(r.status, 200); assert.equal(r.headers.get('content-type'), json); assert.deepEqual(await r.json(), { applinks: { details: [{ appIDs: ['ABCDE12345.app.sweetwalk.ios'], components: [{ '/': '/friend', '#': '?*' }] }] } }); }, { team: ' ABCDE12345\n' });
  for (const team of [undefined, '', 'abcde12345', 'ABCDE1234', '*']) await served(async it => assert.equal((await file(it)).status, 404), { team });
});
test('without boxes for friends there is no page and no file either', async () => {
  const { default: front } = await import('../edge/worker.mjs'), env = { KNOCKS: { limit: async () => ({ success: true }) }, APPLE_TEAM: 'ABCDE12345' };
  for (const path of ['/friend', '/.well-known/apple-app-site-association', '/friends']) { const r = await front.fetch(new Request(`https://detour.example${path}`), env); assert.equal(r.status, 404); assert.equal(await r.text(), ''); }
});

// MARK: Nothing to do with the runner

test("the friends' object asks for the app's key, its own for Apple and its own storage, and for nothing of anybody else's", async () => {
  const strict = (of, name) => new Proxy(of, { get: (it, k) => { if (!Object.hasOwn(it, k)) throw new Error(`It asked for ${name}.${String(k)}`); return it[k]; } });
  // Three more are for ringing phones at Apple, and any of them may be missing.
  const apple = await createApple(), env = strict({ ANSWERS_KEY: 'A'.repeat(43), ...apple.env }, 'env'), storage = { ...createDisk(), getAlarm: async () => null, setAlarm: async () => {} }, boxes = new Boxes(strict({ storage: strict(storage, 'storage') }, 'ctx'), env, { send: apple.send });
  const ask = say => boxes.fetch(new Request('http://detour/friends', { method: 'POST', headers: { authorization: `Bearer ${env.ANSWERS_KEY}` }, body: JSON.stringify(filled(say)) })); for (const say of agreed.door.asks) assert.equal((await ask(say)).status, 200); await boxes.alarm();
  // Without the app's key it isn't there at all. It doesn't make do with another one.
  assert.throws(() => new Boxes({ storage: { ...storage, ...createDisk() } }, { RUNNER_KEY: 'B'.repeat(43), OWNER_KEY: 'C'.repeat(43) }), /key/);
  // And it's made of nothing of the runner's, the helper's or the shops'. The one thing from the server only takes an address apart.
  assert.deepEqual(leads('edge/friends.mjs').filter(file => !/^(edge|answers)\//.test(file)), ['server/address.mjs']); assert.deepEqual(leads('edge/friends.mjs').filter(file => /inside|start|desk|till|post|journal|market/.test(file)), []);
});
test("the runner never hears of friends: not in its container, not in its object, and what's asked at one door never gets to the other", async () => {
  for (const from of ['edge/start.mjs', 'edge/post.mjs']) for (const file of leads(from)) assert.ok(!/friend/.test(file), file); const { default: front } = await import('../edge/inside.mjs'), key = newKey(), runnerKey = newKey();
  const it = cloud({ env: { RUNNER_KEY: runnerKey, ANSWERS_KEY: key, OWNER_KEY: newKey() }, serve: async () => { throw new Error('nobody should wake'); } }), env = { AT: 'cloud', ...it.space, KNOCKS: { limit: async () => ({ success: true }) } }, headers = { 'content-type': json, authorization: `Bearer ${key}` };
  for (const AT of ['cloud', 'home']) assert.equal((await front.fetch(new Request('https://detour.example/friends', { method: 'POST', headers, body: JSON.stringify(agreed.door.asks[0]) }), { ...env, AT })).status, 200, 'and it stays at Cloudflare, whoever answers the rest'); assert.deepEqual([...it.names.keys()], ['friends the one']);
  assert.equal((await front.fetch(new Request('https://detour.example/friends', { method: 'POST', headers: { ...headers, authorization: `Bearer ${runnerKey}` }, body: JSON.stringify(agreed.door.asks[0]) }), env)).status, 404, "the runner's key opens nothing here");
  assert.deepEqual(it.rows('friends', "SELECT name FROM sqlite_master WHERE type = 'table'").map(r => r.name).sort(), ['bells', 'boxes', 'counts', 'pass', 'wakes', 'woken']);
});
