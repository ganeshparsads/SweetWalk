// What crosses the Wi-Fi between a phone and the runner, and the door it comes through.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import net from 'node:net';
import test from 'node:test';
import { createDoor } from '../agent/door.mjs';
import { CARDS, isAsk, isRead } from '../agent/shapes.mjs';
import { ANSWERS, ASKS, createLink, keyFor, padded, seal, unseal } from '../agent/sealed.mjs';
import { newKey } from '../answers/server.mjs';
import { LONGEST } from '../server/yes.mjs';
import { createPen } from './pen.mjs';
import { listen } from './project.mjs';
import { createPhone } from './phone.mjs';
import { PURSE, TRIP, go, world } from './world.mjs';

const shared = name => JSON.parse(readFileSync(new URL(`../shared/${name}.json`, import.meta.url))), v = shared('sealed'), contract = shared('runner'), raw = s => Buffer.from(s, 'base64');
const link = (now = v.now) => createLink(v.key, { now: () => now }), early = () => { let t = v.now - 120_000; const l = createLink(v.key, { now: () => t }); t = v.now; return l; };

test('both ends make the same bytes and open what the other made', () => {
  const [asks, answers] = [keyFor(ASKS, v.key), keyFor(ANSWERS, v.key)];
  assert.ok(v.asks.some(m => m.by === 'the phone') && v.answers.some(m => m.by === 'the runner'));
  for (const m of v.asks) { const { say } = JSON.parse(m.text); assert.deepEqual(early().open(raw(m.bytes)), { id: m.id, phone: m.phone, say }); assert.equal(seal(asks, padded(m.text, m.size), '', raw(m.nonce)).toString('base64'), m.bytes); assert.ok(isAsk(say)); }
  for (const m of v.answers) { assert.equal(unseal(answers, raw(m.bytes), m.to).trimEnd(), m.text); assert.equal(seal(answers, padded(m.text, m.size), m.to, raw(m.nonce)).toString('base64'), m.bytes); }
});
test('changed, cut, misdirected, old and made-up messages are refused by both ends', () => {
  for (const { why, bytes } of v.refusedAsks) assert.equal(early().open(raw(bytes)), null, why);
  for (const { why, to, bytes } of v.refusedAnswers) assert.equal(unseal(keyFor(ANSWERS, v.key), raw(bytes), to), null, why);
  const good = raw(v.asks[0].bytes); for (let i = 0; i < good.length; i += 7) { const bad = Buffer.from(good); bad[i] ^= 0x80; assert.equal(early().open(bad), null, `byte ${i}`); }
});
test('an ask counts once, for a minute, and never from before the runner started', () => {
  let t = v.now - 60_000; const l = createLink(v.key, { now: () => t }), phone = createPhone({ url: '', key: v.key, now: () => t }), at = (when, id) => phone.sealed({ v: 1, do: 'rules' }, { at: when, id }).bytes;
  const first = at(t); assert.ok(l.open(first)); assert.equal(l.open(first), null, 'the same one again');
  t += 60_000; assert.equal(l.open(first), null, 'and at the last moment it would still be fresh'); assert.ok(l.open(at(t - 60_000)), 'a minute old is fine'); assert.equal(l.open(at(t - 60_001)), null); assert.ok(l.open(at(t + 60_000))); assert.equal(l.open(at(t + 60_001)), null);
  // One made a minute ahead stays fresh for two, so it has to be remembered for two.
  const ahead = at(t + 60_000); assert.ok(l.open(ahead)); for (let i = 0; i < 8; i++) { t += 15_000; l.open(at(t)); assert.equal(l.open(ahead), null, `${(i + 1) * 15} seconds later`); }
  assert.equal(link().open(at(v.now - 1)), null, 'the runner forgets what it has opened when it stops, so older ones never count');
});
test('a runner that sleeps opens the ask that woke it, and still nothing old', () => {
  // Whoever passes the asks on remembers which it let through. Without that, one made before it woke never counts.
  const phone = createPhone({ url: '', key: v.key }), at = when => phone.sealed({ v: 1, do: 'rules' }, { at: when }).bytes, woken = () => createLink(v.key, { now: () => v.now, remembered: true }), before = at(v.now - 9000);
  assert.ok(woken().open(before)); assert.equal(link().open(before), null); assert.equal(woken().open(at(v.now - 60_001)), null, 'an ask older than a minute is refused'); const l = woken(); l.open(before); assert.equal(l.open(before), null, 'and here too it counts once');
});
test('nobody on the Wi-Fi can tell setting off from asking for news', () => {
  const phone = createPhone({ url: '', key: v.key }), l = link(), size = say => phone.sealed(say).bytes.length;
  assert.equal(new Set([...contract.asks, ...contract.paying.asks].map(size)).size, 1); assert.equal(new Set([...contract.paying.pay, ...contract.paying.news].map(n => l.answer(v.asks[0].id, n).length)).size, 1); assert.equal(new Set(contract.news.slice(1).map(n => l.answer(v.asks[0].id, n).length)).size, 1);
  assert.ok(!phone.sealed(go()).bytes.includes('dumplings')); assert.notDeepEqual(phone.sealed(go()).bytes, phone.sealed(go()).bytes);
});
test('the link needs a real key', () => { for (const key of [undefined, '', 'short', 'A'.repeat(42), `${newKey()}x`]) { assert.throws(() => createLink(key), /256 bits/); assert.throws(() => createDoor({ key, runner: {} }), /256 bits/); } });

async function door(body, { answer = async () => ({ ok: true }), ...options } = {}) {
  const key = newKey(), heard = [], log = [], server = createDoor({ key, log: line => log.push(line), runner: { ask: async (say, phone) => { heard.push({ say, phone }); return answer(say); } }, ...options }), port = await listen(server);
  const url = `http://127.0.0.1:${port}`, phone = createPhone({ url, key });
  /** Everything that comes back over the wire, but for the time of day. */
  const knock = (bytes, { method = 'POST', path = '/runner', type = 'application/octet-stream' } = {}) => new Promise(ok => { let text = ''; net.connect(port, '127.0.0.1').on('data', d => { text += d.toString('latin1'); }).on('error', () => {}).on('close', () => ok(text.replace(/date: .*\r\n/i, ''))).write(Buffer.concat([Buffer.from(`${method} ${path} HTTP/1.1\r\nhost: x\r\n${type ? `content-type: ${type}\r\n` : ''}content-length: ${bytes.length}\r\nconnection: close\r\n\r\n`), bytes])); });
  try { return await body({ phone, knock, heard, log, server, key, port }); } finally { server.close(); server.closeAllConnections(); }
}
test('the door takes every ask both sides agreed on, and sends the answer to that phone alone', () => door(async ({ phone, heard }) => {
  for (const say of contract.asks) assert.deepEqual(await phone.ask(say), { did: say.do }); assert.deepEqual(heard.map(h => h.say), contract.asks); assert.equal(new Set(heard.map(h => h.phone)).size, 1);
}, { answer: async say => ({ did: say.do }) }));
test('how to pay is answered beside the order book, and the runner never hears of it', async () => {
  const { asks } = contract.paying, asked = [], desk = { handle: (say, work) => work(), pay: async say => { asked.push(say); return { state: 'none' }; } };
  await door(async ({ phone, heard }) => { for (const say of asks) assert.ok(await phone.ask(say)); assert.deepEqual(heard.map(h => h.say), asks.filter(a => a.do !== 'pay')); assert.deepEqual(asked, asks.filter(a => a.do === 'pay')); assert.equal(asked.length, 1); }, { desk });
  // In the container there's no such desk, so there the ask is one of those that get nothing.
  await door(async ({ phone, knock, heard }) => { assert.match(await knock(phone.sealed(asked[0]).bytes), /^HTTP\/1.1 404 Not Found\r\n/); assert.deepEqual(heard, []); });
});
test('the longest honest ask still fits, with a yes in it and every word in another alphabet', () => door(async ({ phone, heard }) => {
  // A yes has at most 600 characters, and what's ordered stands in it and beside it. Every character takes three bytes here, the most there is.
  const wide = n => '字'.repeat(n), pen = createPen(), to = { at: Date.now(), cents: 2500, shop: 'luckyfold.example', to: 'order', trip: TRIP }, bare = pen.yes({ ...to, items: [''] }).say.length, items = [wide(200), wide(200), wide(LONGEST - bare - 406)], yes = pen.yes({ ...to, items });
  assert.equal(yes.say.length, LONGEST); const site = `https://luckyfold.example/${'a'.repeat(974)}`, longest = go({ want: wide(200), items, place: { name: wide(200), site, area: '-45.52,-122.68' }, purse: pen.purse, week: 100_000, minutes: 600, yes });
  const { bytes } = phone.sealed(longest); assert.ok(bytes.length > 5000 && bytes.length <= 8192, `${bytes.length} bytes`); assert.deepEqual(await phone.ask(longest), { ok: true }); assert.deepEqual(heard[0].say, longest);
  assert.equal(isAsk({ ...longest, yes: { ...yes, say: `${yes.say} ` } }), false, 'and one character more is no ask');
}));
test("eight websites with their calendars fit through the container's door, and through no other", async () => {
  // Every address is as long as one may be, and every character of a name takes four bytes.
  const long = path => `https://luckyfold.example/${'a'.repeat(CARDS.url - 26 - path.length)}${path}`, read = (n, more) => ({ v: 1, do: 'read', day: '2026-12-27', places: Array(n).fill({ name: '𠮷'.repeat(CARDS.name), site: long('/'), area: '-45.52,-122.68', ...more }) }), longest = read(CARDS.places, { calendar: long('/shows') }), short = read(1); assert.ok([longest, short].every(isRead)); assert.ok(![longest, short].some(isAsk));
  const asked = { v: 1, do: 'cards', day: '2026-12-27', places: longest.places.map(({ calendar, ...p }) => p) }; assert.ok(isAsk(asked)); assert.ok(createPhone({ url: '', key: newKey() }).sealed(asked).bytes.length <= 8192, 'and the longest a phone can ask for fits through the usual one');
  await door(async ({ phone, heard }) => { assert.ok(phone.sealed(longest).bytes.length > 8192); for (const say of [longest, short]) assert.deepEqual(await phone.ask(say), { ok: true }); assert.deepEqual(heard.map(h => h.say), [longest, short]); }, { inner: true });
  await door(async ({ phone, knock, heard }) => { for (const say of [longest, short]) assert.doesNotMatch(await knock(phone.sealed(say).bytes), /^HTTP\/1.1 200 /); assert.deepEqual(heard, []); });
});
test('it takes nothing else, and says the same thing whatever was wrong', () => door(async ({ phone, knock, heard, log, key }) => {
  const used = phone.sealed({ v: 1, do: 'rules' }).bytes; assert.match(await knock(used), /^HTTP\/1.1 200 /); heard.length = 0;
  const say = go(), odd = { ...say, home: 'Elm Street 4' }, close = go({ place: { ...say.place, area: '45.5231,-122.6765' } }), fresh = () => phone.sealed({ v: 1, do: 'rules' }).bytes, other = createPhone({ url: '', key: newKey() });
  const wrong = [
    ...[...contract.refused, ...contract.paying.refused, ...contract.tricks.refused].map(r => [r.why, phone.sealed(r.ask).bytes]), ['something extra', phone.sealed(odd).bytes], ['a place closer than a kilometer', phone.sealed(close).bytes], ['a purse that says who it is', phone.sealed(go({ purse: 'mine' })).bytes], ['a purse where none belongs', phone.sealed({ v: 1, do: 'off', trip: TRIP, purse: PURSE }).bytes], ['a site that is a file', phone.sealed(go({ place: { ...say.place, site: 'file:///etc/passwd' } })).bytes],
    ['a second time', used], ['another key', other.sealed(say).bytes], ['too old', phone.sealed(say, { at: Date.now() - 61_000 }).bytes], ['not sealed', Buffer.from(JSON.stringify(say))], ['nothing', Buffer.alloc(0)], ['too long', Buffer.concat([fresh(), Buffer.alloc(9000)])],
    ['another way in', fresh(), { path: '/orders' }], ['a page', fresh(), { path: '/' }], ['only looking', Buffer.alloc(0), { method: 'GET' }], ['from a website', fresh(), { type: 'text/plain' }], ['no type', fresh(), { type: '' }],
  ];
  const said = new Map(); for (const [why, bytes, how] of wrong) said.set(why, await knock(bytes, how));
  assert.match(said.get('nothing'), /^HTTP\/1.1 404 Not Found\r\n/); for (const [why, text] of said) assert.equal(text, said.get('nothing'), why);
  assert.deepEqual(heard, [], 'and the runner heard nothing'); assert.ok(log.every(line => !/Elm|45\.|dumplings/.test(line) && !line.includes(key)), 'nor does it write down what was said');
}));
test('a slow shop never keeps the phone waiting', () => door(async ({ phone, heard }) => {
  const start = Date.now(); assert.deepEqual(await phone.ask({ v: 1, do: 'off', trip: TRIP }), { soon: 'news' }); assert.ok(Date.now() - start < 2000); assert.deepEqual(heard.map(h => h.say.do), ['off', 'news']);
}, { patience: 100, answer: say => say.do === 'off' ? new Promise(() => {}) : Promise.resolve({ soon: say.do }) }));
test('nor does a slow trick: then it hears how far that one is, by its trip alone', () => door(async ({ phone, heard }) => {
  const whole = contract.tricks.asks.find(a => a.says); assert.deepEqual(await phone.ask(whole), { far: true }); assert.deepEqual(heard.map(h => h.say), [whole, { v: 1, do: 'trick', trip: whole.trip }]);
}, { patience: 100, answer: say => say.yes ? new Promise(() => {}) : Promise.resolve({ far: true }) }));
test('trouble inside gives nothing away outside', () => door(async ({ phone, knock, log }) => { assert.match(await knock(phone.sealed(go()).bytes), /^HTTP\/1.1 404 /); assert.equal(log.length, 1); }, { answer: async () => { throw new Error('the shop burned down'); } }));
test('half an ask is dropped, and the door still works', () => door(async ({ phone, port, server }) => {
  const slow = net.connect(port, '127.0.0.1'); slow.on('error', () => {}).write('POST /runner HTTP/1.1\r\nhost: x\r\ncontent-type: application/octet-stream\r\ncontent-length: 1052\r\n\r\nabc');
  assert.ok(await new Promise(ok => { slow.on('close', () => ok(true)).resume(); setTimeout(ok, 7500, false).unref(); })); assert.equal(server.maxConnections, 100); assert.deepEqual(await phone.ask({ v: 1, do: 'rules' }), { ok: true });
}));

test("the key is in nothing that's printed, on no receipt, and never told to Swytchcode or a shop", t => world(async w => {
  const key = newKey(), other = newKey(), printed = []; for (const how of ['log', 'info', 'warn', 'error']) t.mock.method(console, how, (...words) => { printed.push(words.join(' ')); });
  const server = createDoor({ key, runner: w.runner, desk: w.desk }), url = `http://127.0.0.1:${await listen(server)}`, phone = createPhone({ url, key }), answers = [];
  try {
    for (const say of [w.say(go()), { v: 1, do: 'off', trip: TRIP }, { v: 1, do: 'rules' }, { ...go(), home: 'Elm Street 4' }]) { answers.push(await phone.ask(say)); await w.back(); }
    for (const bytes of [Buffer.from(key), Buffer.from(JSON.stringify({ key })), createPhone({ url, key: other }).sealed(go()).bytes]) assert.equal((await phone.post(bytes)).status, 404);
  } finally { server.close(); server.closeAllConnections(); }
  const all = JSON.stringify([printed, answers, w.said, w.asked, w.shop.seen, [...w.runner.trips.values()].map(({ turn, work, ...kept }) => kept)]); assert.ok(printed.length && w.said.length && answers[1].errands.length, 'things were printed and answered');
  for (const k of [key, other]) for (const form of ['base64', 'base64url', 'hex']) assert.ok(!all.includes(Buffer.from(k, 'base64url').toString(form).replace(/=+$/, '')), form);
}, { breaks: () => true }));
test('the whole way: phone, sealed link, runner, rules, street, and back', () => world(async w => {
  const key = newKey(), server = createDoor({ key, runner: w.runner, desk: w.desk }), url = `http://127.0.0.1:${await listen(server)}`, phone = createPhone({ url, key }), ipad = createPhone({ url, key });
  try {
    assert.equal((await phone.ask(go({ items: [] }))).state, 'out'); let news; do news = await phone.ask({ v: 1, do: 'news', trip: TRIP }); while (news.state === 'out');
    assert.equal(news.tips.at(-1).line, 'Today: chili crisp wontons, until they run out.'); assert.equal((await phone.ask(w.say(go()))).order.state, 'waiting');
    const other = '00000000-0000-4000-8000-000000000001'; await ipad.ask(go({ trip: other, items: [] })); await w.back(other); assert.equal((await phone.ask({ v: 1, do: 'news', trip: TRIP })).order.state, 'waiting', "an iPad doesn't end a phone's trip");
    assert.equal((await phone.ask({ v: 1, do: 'off', trip: TRIP })).order.state, 'placed'); assert.equal(w.orders().length, 1); assert.equal((await phone.ask({ v: 1, do: 'rules' })).caps.order, 2500); assert.equal(await phone.ask({ v: 1, do: 'open', joy: 'pottery' }), null, 'a joy somebody typed is nothing a phone may send');
  } finally { server.close(); server.closeAllConnections(); }
}));
