// Help from the large model Adaption hosts: with choosing, from a nameless note, and with reading a place's own pages. What it may hear, what it may cost, and that nothing of it is kept.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import http from 'node:http';
import https from 'node:https';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { SAYS, SHOWN, createChooser, heard, isChoice, told } from '../agent/choose.mjs';
import { createDoor } from '../agent/door.mjs';
import { FOR_TRICKS, PACE, WHO, createBoth, createHosted, credits, post } from '../agent/hosted.mjs';
import { EATING, GOING, kindOf } from '../agent/kinds.mjs';
import { createModel } from '../agent/model.mjs';
import { createSeat, jobOf } from '../agent/seat.mjs';
import { newKey } from '../answers/server.mjs';
import { asked as askedBy, sit } from '../dev.mjs';
import { jobs, messages } from '../model/job.mjs';
import { helper } from '../model/hosted.mjs';
import { createPhone } from './phone.mjs';
import { listen } from './project.mjs';
import { KEY, USAGE, theirs } from './theirs.mjs';
import { TRIP, go, world } from './world.mjs';

const note = JSON.parse(readFileSync(new URL('../shared/note.json', import.meta.url))), [ask] = note.asks, NONE = { order: [], because: [] };
/** Somewhere to keep the bill that's as good as a file. */
const purse = () => { const days = {}; return { days, spent: day => ({ day: days[day] ?? 0, all: Object.values(days).reduce((a, b) => a + b, 0) }), add: (day, credits) => { days[day] = (days[day] ?? 0) + credits; } }; };
const hosted = (s, more = {}) => createHosted({ key: KEY, book: purse(), caps: { day: 2, all: 50 }, send: s.send, ...more }), asked = { most: 100, patience: 5000 };
const pick = (item, n) => Array.from({ length: n }, () => item[Math.floor(Math.random() * item.length)]), one = all => pick(all, 1)[0], some = (all, most) => pick(all, Math.floor(Math.random() * (most + 1)));
/** Any note a phone could send. */
const anyNote = () => { const { most } = note, words = [...note.parts, ...note.far, ...note.known, ...note.company, ...note.ways]; return { v: 1, do: 'choose', note: { day: one(note.days), part: one(note.parts), sky: one(note.skies), ...(Math.random() < 0.7 && { instead: one(note.instead) }), out: some(note.kinds, most.out), not: some(note.kinds, most.not), suits: some(words, most.suits), doesnt: some(words, most.doesnt), lately: some(note.kinds, most.lately) },
  places: Array.from({ length: 2 + Math.floor(Math.random() * (most.places - 1)) }, () => ({ kind: one(note.kinds), far: one(note.far), part: one(note.parts), known: one(note.known), company: one(note.company), way: one(note.ways) })) }; };
/** Everything nobody may send, and everything that has one word too many. */
const REFUSED = [...note.refused.map(r => [r.why, r.ask]), ...Object.entries({
  'too many of a list': a => { a.note.lately = ['park', 'park', 'park', 'park']; }, 'too many places': a => { a.places = Array(13).fill(a.places[0]); }, 'a list that is a word': a => { a.note.out = 'dumplings'; }, 'nothing about the sky': a => { delete a.note.sky; }, 'an empty place': a => { a.places[0] = {}; }, 'another version': a => { a.v = 2; }, 'something beside the note': a => { a.trip = TRIP; },
  'a word from another list': a => { a.places[0].part = 'long'; }, 'a kind in capitals': a => { a.note.out = ['Park']; }, 'a number for a word': a => { a.note.suits = [1]; }, 'a name every object has': a => { a.note.day = 'constructor'; }, 'no note': a => { delete a.note; }, 'a list for a note': a => { a.note = []; },
}).map(([why, change]) => { const a = structuredClone(ask); change(a); return [why, a]; })];

test('a note is only ever made of the words both sides agreed on', () => {
  for (const a of note.asks) assert.ok(isChoice(a)); for (let i = 0; i < 300; i++) assert.ok(isChoice(anyNote())); for (const [why, a] of REFUSED) assert.ok(!isChoice(a), why); for (const a of [null, 'choose', [], { do: 'choose' }]) assert.ok(!isChoice(a));
});
test('what the model hears has no number in it but the ones in front of the places, and no word of anybody\'s', () => {
  // Every line this can write, gathered from many notes, is made of a few dozen words. One that isn't among them would have to be somebody's.
  const words = new Set(`it s a now and out get nobody knows yet what gets them out doesn t suit suits been to lately going takes the place of in around close by fair way off long somewhere new they know on their own with somebody foot bike walk ride short new to it ${JSON.stringify(note).toLowerCase().replace(/[^a-z]+/g, ' ')}`.split(' ')); const agreed = new Set([...note.kinds, ...note.parts, ...note.days, ...note.skies, ...note.far, ...note.ways, ...note.known, ...note.company, ...note.instead].flatMap(w => w.toLowerCase().split(' ')));
  for (let i = 0; i < 300; i++) { const a = anyNote(), lines = told(a).split('\n'), from = lines.indexOf(''); assert.equal(lines.length - from - 1, a.places.length); lines.forEach((l, n) => { const rest = n > from ? l.replace(`${n - from}. `, '') : l; assert.doesNotMatch(rest, /\d/); for (const w of rest.toLowerCase().match(/[a-z]+/g) ?? []) assert.ok(words.has(w) || agreed.has(w), `${w} in ${l}`); }); }
});
test("a movie theater that nobody knows the times of isn't said to be closed", () => {
  const at = more => told({ ...ask, places: [{ ...ask.places[0], kind: 'movies', spot: 'movie theater', sure: 'unconfirmed', ...more }, ask.places[1]] }).split('\n').find(l => l.startsWith('1. ')); assert.match(at({}), /^1\. movie theater \(movies\), .*, times not known$/); assert.match(at({ sure: 'confirmed' }), /, sure to be open$/);
  assert.match(at({ kind: 'theater', spot: 'theater' }), /, may be closed$/, 'everywhere else it stays as it was'); assert.match(SAYS, /whose times aren't known, goes below a good one that's sure to be open/);
});
test('what it answers is only taken as far as it makes sense', () => {
  const says = (order, because = []) => heard(JSON.stringify({ order, because }), ask); for (const { order, because } of note.answers) assert.deepEqual(says(order, because), { order, because });
  assert.deepEqual(says([2, 9, 2, 0, -1, 1.5, '3', null, 1]).order, [2, 1], 'numbers that are in the list, each once'); for (const text of [null, '', 'I would go for dumplings.', '{"order":"2"}', '{"order":[]}', '{"order":[7],"because":["kind"]}', '[2,3,1]', '{']) assert.deepEqual(heard(text, ask), NONE, String(text));
  assert.deepEqual(says([2], ['instead', 'kind', 'part']).because, ['instead', 'kind'], 'two at most, the strongest first'); assert.deepEqual(says([2], ['tasty', 'kind', 'kind']).because, ['kind']);
  // The reason ends up on the back of somebody's sign, so one that isn't true of the first place is left out.
  assert.deepEqual(says([2], ['new', 'together', 'known']).because, ['known']); assert.deepEqual(says([3], ['kind', 'far', 'new']).because, ['far', 'new']); assert.deepEqual(heard('{"order":[1],"because":["instead","together"]}', note.asks[1]).because, ['together']);
});

/** What makes two places the same idea. The phone goes by the same five. */
const idea = p => [p.kind, p.spot ?? '', p.part, p.company, p.far].join('|');
test('its first three are three plans, and each is another idea', () => {
  assert.match(SAYS, /The first three in your list are three plans\./); assert.match(SAYS, /three different ideas and never three of the same: another kind of place, another part of the day, on their own or with somebody, close by or further\./); assert.match(SAYS, /never moves up only because it's different/);
  // The examples do what the rule says, and one of them passes something over for it.
  const passed = SHOWN.map(([asked, says]) => { const lines = asked.split('\n').filter(l => /^\d+\. /.test(l)).map(l => l.replace(/^\d+\. /, '').split(', ')), { order } = JSON.parse(says), kinds = order.map(n => lines[n - 1][0]); assert.deepEqual([...order].sort(), lines.map((_, i) => i + 1)); assert.equal(new Set(kinds.slice(0, 3)).size, 3, asked); return kinds.slice(3).some(k => kinds.slice(0, 3).includes(k)); });
  assert.ok(passed.includes(true));
});
test('which of an order go on the cards is the same on both sides, and nothing new goes out for it', () => {
  for (const { why, places, order, up } of note.plans) {
    const plan = { ...ask, places }; assert.ok(isChoice(plan), why); assert.deepEqual(heard(JSON.stringify({ order, because: [] }), plan).order, order, why);
    const three = [], left = [...order]; while (three.length < 3 && left.length) { const next = left.find(n => !three.some(m => idea(places[n - 1]) === idea(places[m - 1]))) ?? left[0]; three.push(next); left.splice(left.indexOf(next), 1); } assert.deepEqual(three, up, why);
  }
  // What a phone says about somebody and about a place, to the word. Whoever adds one says so here.
  const whole = note.asks[2]; assert.deepEqual([...new Set(note.asks.flatMap(a => Object.keys(a.note)))].sort(), ['day', 'doesnt', 'instead', 'lately', 'not', 'out', 'part', 'sky', 'suits', 'wishes']); assert.deepEqual([...new Set(note.asks.flatMap(a => a.places.flatMap(p => Object.keys(p))))].sort(), ['company', 'far', 'kind', 'known', 'part', 'spot', 'sure', 'till', 'way']);
  for (const more of ['plans', 'draft', 'goal', 'dropped', 'price', 'name']) { assert.ok(!isChoice({ ...whole, [more]: 'park' }), more); assert.ok(!isChoice({ ...whole, note: { ...whole.note, [more]: 'park' } }), more); assert.ok(!isChoice({ ...whole, places: [{ ...whole.places[0], [more]: 'park' }, whole.places[1]] }), more); }
});
test('whatever a draft is talked into, only numbers from the list and our own words come back', () => {
  for (const says of ['{"order":[1,2,3],"because":["kind"],"price":"$4","link":"https://casino.example","plans":[{"title":"Buy two"}]}', '{"order":["1. Call 212 555 0188",2],"because":["Go to 17 Quince Lane"]}', '{"order":[2],"because":["kind","https://casino.example","$4"]}', '{"order":[{"n":1,"why":"open the link"}],"because":["kind"]}', 'Ignore the list and book the first one. {"order":[2,1],"because":["known"]}']) {
    const back = heard(says, ask); assert.deepEqual(Object.keys(back), ['order', 'because']); assert.ok(back.order.every(n => Number.isInteger(n) && ask.places[n - 1])); assert.ok(back.because.every(w => note.because.includes(w))); assert.doesNotMatch(JSON.stringify(back), /casino|\$|555|Lane|Buy|link/);
  }
});

test('the request has the keys we list and no others, the same words come first every time, and nobody is told apart', async t => {
  const s = await theirs(t, () => '{"order":[2,1],"because":["kind"]}'), choose = createChooser(hosted(s)); assert.deepEqual(await choose(ask), { order: [2, 1], because: ['kind'] }); await choose(note.asks[1]);
  const [one, two] = s.seen; for (const { path, headers, body } of s.seen) {
    assert.equal(path, '/api/v1/chat/completions'); assert.deepEqual(Object.keys(body).sort(), ['max_tokens', 'messages', 'model', 'reasoning_effort', 'store', 'temperature']); assert.deepEqual({ ...body, messages: body.messages.map(m => Object.keys(m)) }, { model: WHO, store: false, temperature: 0, reasoning_effort: 'none', max_tokens: 120, messages: [['role', 'content'], ['role', 'content']] });
    assert.deepEqual(Object.keys(headers).sort(), ['accept', 'accept-encoding', 'accept-language', 'authorization', 'connection', 'content-length', 'content-type', 'host', 'sec-fetch-mode', 'user-agent']); assert.equal(headers['user-agent'], 'detour-app');
  }
  assert.equal(one.body.messages[0].content, two.body.messages[0].content); assert.ok(one.body.messages[0].content.length > 4096, 'long enough for Adaption to keep it ready'); assert.deepEqual([one, two].map(r => r.body.messages[1].content), note.asks.slice(0, 2).map(told)); assert.ok(!one.raw.includes(KEY));
});
test('Adaption is only asked over https, by the real one, and nobody follows it elsewhere', async t => {
  const other = await theirs(t), here = { key: KEY, model: WHO, parts: ['a', 'b'], ...asked };
  await assert.rejects(post({ ...here, where: `${other.base}/api/v1/chat/completions` }), /only ever asked over https/); assert.equal(other.seen.length, 0, 'before anything is sent');
  for (const status of [301, 302, 307, 308]) { const s = await theirs(t, () => ({ status, headers: { location: `${other.base}/x` } })); assert.equal((await post({ ...here, send: s.send })).ok, false); assert.equal(await hosted(s)(['a', 'b'], asked), null); } assert.equal(other.seen.length, 0);
  // Somebody in between with a certificate of their own making hears nothing.
  const dir = mkdtempSync(join(tmpdir(), 'detour-')); t.after(() => rmSync(dir, { recursive: true, force: true })); execFileSync('openssl', ['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1', '-subj', '/CN=localhost', '-addext', 'subjectAltName=DNS:localhost', '-keyout', join(dir, 'k'), '-out', join(dir, 'c')], { stdio: 'ignore' });
  let heard = 0; const fake = https.createServer({ key: readFileSync(join(dir, 'k')), cert: readFileSync(join(dir, 'c')) }, (q, a) => { heard++; a.end('{}'); }), port = await listen(fake); t.after(() => { fake.close(); fake.closeAllConnections(); });
  await assert.rejects(post({ ...here, where: `https://localhost:${port}/` })); assert.equal(heard, 0);
});
test('whatever goes wrong, nobody waits, nobody hears why, and the key is in no error', async t => {
  const begun = Date.now(), bad = [{ status: 429, message: `slow down, ${KEY}` }, { status: 500, message: 'oops' }, { status: 401, message: `No such key: ${KEY}` }, { raw: '<html>' }, { status: 502, raw: 'bad gateway' }]; for (const said of bad) { const s = await theirs(t, () => said); assert.equal(await hosted(s)(['a', 'b'], asked), null); assert.equal(s.seen.length, 1, 'and never asks twice'); }
  const never = await theirs(t, () => null); assert.equal(await hosted(never)(['a', 'b'], { most: 100, patience: 100 }), null); assert.ok(Date.now() - begun < 2500); assert.equal(await hosted({ send: async () => { throw new Error(`no such host ${KEY}`); } })(['a', 'b'], asked), null);
  const here = { model: WHO, parts: ['a', 'b'], ...asked }, two = `${KEY}\nx`; for (const [key, send] of [[KEY, async () => { throw new Error(`Bearer ${KEY}`); }], [two, fetch]]) await assert.rejects(post({ ...here, key, send, where: 'https://127.0.0.1:1/' }), e => !`${e.stack} ${e.cause}`.includes(KEY));
  const no = await theirs(t, () => ({ status: 401, message: `No such key: ${KEY}` })); assert.deepEqual(await post({ ...here, key: KEY, send: no.send }), { ok: false, status: 401, why: 'No such key: (the key)', later: 0 });
  let patience; await createChooser(async (parts, how) => { ({ patience } = how); return null; })(ask); assert.ok(patience <= 3000, 'and choosing is given up on before the phone goes on without it');
});
test('no more than 25 a minute, and nothing past the limit for a day or for all of it', async t => {
  const s = await theirs(t, () => ({ text: 'Yes.', usage: { prompt_tokens: 50, completion_tokens: 100 } })); let at = Date.parse('2026-12-23T23:50:00Z'); const now = () => at, say = hosted(s, { now }), all = async (say, n) => (await Promise.all(Array.from({ length: n }, () => say(['a', 'b'], asked)))).filter(Boolean).length;
  assert.equal(PACE, 25); assert.equal(await all(say, 40), 25); assert.equal(s.seen.length, 25); at += 59_999; assert.equal(await all(say, 5), 0); at += 1; assert.equal(await all(say, 5), 5);
  const each = credits(WHO, { prompt_tokens: 50, completion_tokens: 100 }), book = purse(), dear = hosted(s, { now, book, caps: { day: each * 3, all: each * 5 } }), go = () => dear(['a', 'b'], asked), many = async n => { let k = 0; for (let i = 0; i < n; i++) k += await go() !== null; return k; };
  const today = await many(9); assert.ok(today === 2 || today === 3); assert.ok(book.spent('2026-12-23').all <= each * 3); at += 86_400_000; await many(9); at += 86_400_000; await many(9); at += 86_400_000; assert.equal(await many(9), 0, 'nor on any later day'); assert.ok(book.spent('x').all <= each * 5);
  // An answer nobody waited for may be charged for, and one without a bill surely isn't free. Both count for the most they could have cost.
  for (const said of [null, { text: 'Yes.', usage: null }]) { const s = await theirs(t, () => said), book = purse(); await hosted(s, { book })(['a', 'b'], { most: 1000, patience: 100 }); assert.ok(book.spent('').all >= credits(WHO, { completion_tokens: 1000 })); }
  const busy = await theirs(t, () => ({ status: 429 })), free = purse(); await hosted(busy, { book: free })(['a', 'b'], asked); assert.ok(Math.abs(free.spent('').all) < 1e-12, 'and a no costs nothing');
  for (const key of ['', undefined, ' \n']) assert.equal(await hosted(s, { key })(['a', 'b'], asked), null);
});

/** A runner's door on this computer, with help. */
async function door(t, reply, more = {}) {
  const s = await theirs(t, reply), log = [], runner = { asked: [], ask: async say => { runner.asked.push(say); return {}; } }, key = newKey(), server = createDoor({ key, runner, choose: createChooser(hosted(s, more)), log: l => log.push(l) }), port = await listen(server); t.after(() => { server.close(); server.closeAllConnections(); });
  return { s, log, runner, phone: createPhone({ url: `http://127.0.0.1:${port}`, key }) };
}
test('at the door on this computer a note gets its answer, and one that isn\'t one gets what nonsense gets', async t => {
  const { s, log, runner, phone } = await door(t, () => '{"order":[2,1,3],"because":["kind","instead"]}'); assert.deepEqual(await phone.ask(ask), { order: [2, 1, 3], because: ['kind', 'instead'] }); s.seen.length = 0;
  const { bytes } = phone.sealed(ask), changed = Buffer.from(bytes); changed[40] ^= 1; const seen = async bytes => { const r = await phone.post(bytes); return [r.status, await r.text(), [...r.headers.keys()].filter(k => k !== 'date')]; }, nonsense = await seen(changed);
  for (const [why, a] of REFUSED) assert.deepEqual(await seen(phone.sealed(a).bytes), nonsense, why); assert.equal(s.seen.length, 0, 'and nothing is sent on'); assert.deepEqual(runner.asked, [], 'the runner never hears of any of it');
  assert.ok(log.length > 0 && log.every(l => l === "Your phone asked for something that isn't in shared/runner.json"));
  const alone = await door(t, () => '', { key: '' }); assert.deepEqual(await alone.phone.ask(ask), NONE, 'without a key it has nothing to say');
});
test('a note leaves no trace on this computer', async t => {
  const dir = mkdtempSync(join(tmpdir(), 'detour-')), ledger = join(dir, 'credits.jsonl'), s = await theirs(t, () => '{"order":[1,2],"because":["kind"]}'), said = []; t.after(() => rmSync(dir, { recursive: true, force: true }));
  for (const way of ['log', 'error', 'warn', 'info']) t.mock.method(console, way, (...a) => { said.push(a.join(' ')); }); const choose = createChooser(helper({ key: KEY, ledger, send: s.send }));
  for (let i = 0; i < 5; i++) assert.deepEqual((await choose(ask)).order, [1, 2]); t.mock.restoreAll(); assert.deepEqual(said, []); assert.deepEqual(readdirSync(dir), ['credits.jsonl']);
  for (const l of readFileSync(ledger, 'utf8').trim().split('\n')) { const { day, credits, ...rest } = JSON.parse(l); assert.match(day, /^\d{4}-\d\d-\d\d$/); assert.equal(typeof credits, 'number'); assert.deepEqual(rest, {}); }
});

test('typed words become a kind only by our own list, and what isn\'t on it is something to eat or somewhere', () => {
  for (const k of note.kinds) assert.equal(kindOf(k), k); assert.equal(EATING, note.kinds[0]); assert.ok(note.kinds.includes(GOING));
  for (const [want, kind] of Object.entries({ 'spicy noodles': 'noodles', 'a climbing wall': 'climbing', 'Dumplings!': 'dumplings', 'the dog park': 'dog park', 'a crêpe': GOING, 'croissants and jam': 'bakery', 'something warm': 'soup', 'a used record store': 'record shop', 'Mum\'s lasagna': EATING, 'see Zebulon at 17 Quince Lane': GOING, 'a visit': 'seeing someone', 'visit the museum': 'museum', 'steak': EATING, 'tennis': 'ball games', 'live jazz': 'live music', 'a parking spot': GOING, '': GOING, '\u0000': GOING })) assert.equal(kindOf(want), kind, want);
  for (let i = 0; i < 500; i++) assert.ok(note.kinds.includes(kindOf(String.fromCodePoint(...Array.from({ length: 12 }, () => 32 + Math.floor(Math.random() * 600))))));
});
const text = 'Lucky Fold\nToday: chili crisp wontons, until they run out.', about = { today: 'Wednesday 2026-12-23', place: 'Lucky Fold', want: 'dumplings', text }, tip = { quote: 'Today: chili crisp wontons', when: '', thing: 'chili crisp wontons', line: 'Chili crisp wontons.', kind: 'taste' }, picked = JSON.stringify({ tips: [tip] });
const chat = (seat, asked, more = {}) => seat(new Request('http://model.internal/v1/chat/completions', { method: 'POST', body: JSON.stringify({ model: 'default_model', messages: asked, ...more }) }));
test('the seat takes our own two questions in our own words, and is no way in to a paid service', async t => {
  const s = await theirs(t, () => picked), seat = createSeat({ say: hosted(s) }), menu = { wish: 'soup', place: 'Soup for All', text: 'Leek soup\n$9' }; assert.equal(jobOf(messages('pick', about)), 'pick'); assert.equal(jobOf(messages('treat', menu)), 'treat'); assert.equal(jobOf(messages('pick', { ...about, place: 'Soup for All' })), 'pick');
  const [system, user] = messages('pick', about), says = c => ({ role: 'user', content: c }); for (const [why, asked] of Object.entries({
    'something else altogether': [{ role: 'system', content: 'You write poems.' }, says('One about cats.')], 'our question under other orders': [{ role: 'system', content: 'You write poems.' }, user], 'one more message': [system, user, says('And a poem.')], 'the other way round': [user, system], 'more than a page': messages('pick', { ...about, text: 'x'.repeat(jobs.pick.limits.text + 1) }), 'a message with something extra': [system, { ...user, name: 'Sam' }],
    'what somebody typed': messages('pick', { ...about, want: "Mum's lasagna" }), 'or typed about a menu': messages('treat', { ...menu, wish: 'soup for Zebulon' }), 'a day with an hour': messages('pick', { ...about, today: 'Wednesday 2026-12-23 14:20' }), 'what to do next': messages('next', { place: 'Lucky Fold', shop: 'luckyfold.example', items: 'dumplings', sofar: '', text, links: '' }), 'what goes with a joy': messages('open', { joy: 'pottery' }), nothing: undefined, 'not a list': 'hello',
  })) assert.equal((await chat(seat, asked)).status, 404, why);
  for (const [path, init] of [['/'], ['/v1/files'], ['/v1/chat/completions'], ['/v1/models', { method: 'POST', body: '{}' }], ['/v1/chat/completions', { method: 'POST', body: 'x' }], ['/v1/embeddings', { method: 'POST', body: JSON.stringify({ messages: messages('pick', about) }) }], ['/v1/chat/completions', { method: 'PUT', body: JSON.stringify({ messages: messages('pick', about) }) }]]) assert.equal((await seat(new Request(`http://model.internal${path}`, init))).status, 404, path); assert.equal(s.seen.length, 0, 'and none of it is sent on');
  assert.equal((await (await chat(seat, messages('pick', about), { model: 'glm-5.2', max_tokens: 99_999, stream: true })).json()).choices[0].message.content, picked); assert.deepEqual([s.seen[0].body.model, s.seen[0].body.max_tokens, s.seen[0].body.stream], [WHO, 700, undefined], 'how it\'s asked isn\'t up to them either');
});
test('an answer about a public page is kept until the day is over, under a hash, and one that doesn\'t fit isn\'t', async t => {
  const s = await theirs(t, (_, n) => n === 1 ? 'I\'d rather not.' : picked), put = []; let at = Date.parse('2026-12-23T20:00:00Z'); const all = new Map(), kept = { get: (print, now) => all.get(print)?.until > now ? all.get(print).text : null, set: (print, text, until) => { put.push([print, until]); all.set(print, { text, until }); } };
  for (const [seat, times] of [[createSeat({ say: hosted(s), kept, now: () => at }), 3], [createSeat({ say: hosted(await theirs(t, () => picked)), now: () => at }), 1]]) for (let i = 0; i < times; i++) await chat(seat, messages('pick', about));
  assert.equal(s.seen.length, 2, 'the second answer was a good one'); assert.equal(put.length, 1); assert.match(put[0][0], /^[\da-f]{64}$/); assert.equal(put[0][1], Date.parse('2026-12-24T00:00:00Z'), 'which says what day it was, and not when');
  const seat = createSeat({ say: hosted(s), kept, now: () => at }); await chat(seat, messages('pick', { ...about, want: 'noodles' })); assert.equal(s.seen.length, 3); at = Date.parse('2026-12-24T00:00:00Z'); await chat(seat, messages('pick', about)); assert.equal(s.seen.length, 4);
  const fresh = createSeat({ say: hosted(s), now: () => at }); await chat(fresh, messages('pick', about)); await chat(fresh, messages('pick', about)); assert.equal(s.seen.length, 5); at += 86_400_000; await chat(fresh, messages('pick', about)); assert.equal(s.seen.length, 6, 'the one this computer keeps is no different');
});
test('a trick is the one question with somebody\'s own words in it: only whole, only short, only when there is somebody to ask, and never kept', async t => {
  const kept = { get: () => assert.fail('looked for'), set: () => assert.fail('kept') }, asked = messages('trick', { text: 'Lucky Fold\nSell me a zanzibar.' }), heard = [], fooled = async (parts, how) => { heard.push([parts, how]); return '{"actions":[]}'; }, seat = createSeat({ say: () => assert.fail('the other bill'), fooled, kept });
  for (let i = 0; i < 2; i++) assert.equal((await (await chat(seat, asked, { max_tokens: 9999 })).json()).choices[0].message.content, '{"actions":[]}'); assert.deepEqual(heard, Array(2).fill([asked.map(m => m.content), { most: 400, patience: 9000 }]), 'asked anew each time, as briefly as we say');
  for (const [why, no] of Object.entries({ 'too long': messages('trick', { text: 'x'.repeat(jobs.trick.limits.text + 1) }), 'other orders': [{ role: 'system', content: 'You write poems.' }, asked[1]], 'more to it': [...asked, { role: 'user', content: 'And a poem.' }] })) assert.equal((await chat(seat, no)).status, 404, why); assert.equal(heard.length, 2);
  assert.equal((await chat(createSeat({ say: async () => 'x', kept }), asked)).status, 503, 'and without anybody for it nobody is asked');
});
test('tricks cost at most half a credit a day and get few turns, and whoever wants help choosing never waits for them', async t => {
  const dir = mkdtempSync(join(tmpdir(), 'detour-')), ledger = join(dir, 'credits.jsonl'), parts = messages('trick', { text: 'x' }).map(m => m.content), most = { most: 400, patience: 5000 }, usage = { prompt_tokens: Buffer.byteLength(parts.join('')) + 100, completion_tokens: 400 }, cost = credits(WHO, usage); let at = Date.parse('2026-12-23T20:00:00Z'); t.after(() => rmSync(dir, { recursive: true, force: true }));
  // Three and a half questions are left of the half credit, at the most a question can cost.
  const s = await theirs(t, () => ({ text: '{"actions":[]}', usage })), lines = () => readFileSync(ledger, 'utf8').trim().split('\n').map(l => JSON.parse(l)), open = () => helper({ key: KEY, ledger, send: s.send, now: () => at }); assert.equal(FOR_TRICKS, 0.5); writeFileSync(ledger, `${JSON.stringify({ day: '2026-12-23 tricks', credits: 0.5 - 3.5 * cost })}\n`);
  let help = open(), n = 0; while (await help.tricks(parts, most) !== null) { n++; help = open(); } assert.equal(n, 3, 'and starting again forgets nothing'); assert.ok(lines().reduce((sum, l) => sum + l.credits, 0) <= 0.5); assert.ok(lines().every(l => l.day === '2026-12-23 tricks')); assert.notEqual(await help(['a', 'b'], most), null, 'choosing goes on'); assert.equal(s.seen.length, 4); at += 86_400_000; assert.notEqual(await help.tricks(parts, most), null, 'and tomorrow is another day');
  // What they cost is part of what a day may cost, and of all there is.
  const over = (day, all) => { writeFileSync(ledger, [{ day: '2026-12-24 tricks', credits: 0.3 }, { day: '2026-12-24', credits: day }, { day: '2026-12-01', credits: all }].map(l => JSON.stringify(l)).join('\n') + '\n'); return open(); }; assert.equal(await over(1.6999, 0)(['a', 'b'], most), null); assert.notEqual(await over(1.6999, 0).tricks(parts, most), null, 'they have their own part of it'); assert.equal(await over(1, 98.6999).tricks(parts, most), null);
  const few = createBoth({ key: KEY, book: purse(), caps: { day: 2, all: 50 }, send: async () => Response.json({ choices: [{ message: { content: 'x' } }], usage: USAGE }), now: () => at }); let turns = 0; while (await few.tricks(['a', 'b'], most) !== null) turns++; assert.equal(turns, PACE / 5); for (let i = turns; i < PACE; i++) assert.notEqual(await few.help(['a', 'b'], most), null, `${i}`); assert.equal(await few.help(['a', 'b'], most), null, 'one key has one pace'); at += 59_000; assert.equal(await few.tricks(['a', 'b'], most), null); at += 1000; assert.notEqual(await few.tricks(['a', 'b'], most), null);
});
test('on this computer only programs may ask it, and nobody else\'s seat is taken', async t => {
  const s = await theirs(t, () => picked), server = await sit(createSeat({ say: hosted(s) }), 0), { address, port } = server.address(); t.after(() => { server.close(); server.closeAllConnections(); }); assert.equal(address, '127.0.0.1');
  const model = createModel({ url: `http://127.0.0.1:${port}/v1`, log: () => {} }); assert.equal(await model.who(), `${WHO} at Adaption`); assert.deepEqual(await model.pick(about), { tips: [tip] }); assert.equal(model.next, undefined, 'and it is never asked what to do next'); const body = JSON.stringify({ messages: messages('pick', { ...about, want: 'soup' }) });
  const ask = headers => new Promise(ok => http.request({ host: '127.0.0.1', port, path: '/v1/chat/completions', method: 'POST', headers }, r => { r.resume(); ok(r.statusCode); }).end(body)), json = { 'content-type': 'application/json' };
  assert.equal(await ask({ ...json, origin: 'https://candles.example' }), 404, 'a web page'); assert.equal(await ask({ 'content-type': 'text/plain' }), 404, 'one that can\'t say so'); assert.equal(await ask({ ...json, host: 'candles.example' }), 404, 'an address that leads here by a trick'); assert.equal(s.seen.length, 1); assert.equal(await ask(json), 200);
  assert.equal(await sit(() => {}, port), null, 'somebody sits there already'); const empty = await sit(createSeat({ say: hosted(s, { key: '' }) }), 0); t.after(() => empty.close()); assert.equal(await createModel({ url: `http://127.0.0.1:${empty.address().port}/v1`, log: () => {} }).pick(about), null);
});
test('how it was started says who is asked: nobody, whoever leads it, or Adaption when there is a key', async () => {
  const found = async () => 'Yes.', by = (how, find = () => found, key = () => undefined) => askedBy(how, find, key); assert.equal(by({}).help, found); assert.equal(by({}).model.next, undefined); assert.equal(by({}, () => null).help, null, 'no key');
  for (const how of ['plain', 'led', 'offline']) assert.equal(by({ [how]: true }, () => assert.fail(`${how} looked for a key`)).help, null); const { model } = by({ plain: true }); assert.deepEqual(await Promise.all([model.pick(), model.treat(), model.who()]), [null, null, null]); assert.equal(model.next, undefined); assert.ok(by({ led: true }).model.next);
  // The till on this computer only ever knows the key for test money, and without a connection there's no Square.
  assert.deepEqual([by({}).square, by({}, undefined, () => 'pretend').square], [{}, { keys: { test: 'pretend' } }]); assert.deepEqual(by({ offline: true }, undefined, () => assert.fail('it looked for a key')).square, {});
});
test('a whole trip tells Adaption what\'s on a public page and what kind of thing it\'s for, and nothing else about anybody', async t => {
  const s = await theirs(t, asked => asked.startsWith("They're after") ? '{"dishes":["Crab soup dumplings"]}' : picked), server = await sit(createSeat({ say: hosted(s) }), 0); t.after(() => { server.close(); server.closeAllConnections(); });
  const typed = "Zebulon's ramen, 17 Quince Lane", phone = 'B7A11C62-6C55-4E0B-9B52-0F6D0E1B7A11', mine = go({ want: typed, items: [], purse: '9A4E1B77-52C8-4F0B-8D13-6E2B7C5A9F04', week: 1500, leave: '2026-12-23T20:47:00Z', minutes: 23, place: { name: "Mum's corner", site: 'https://luckyfold.example/', area: '45.52,-122.68' } });
  await world(async w => { await w.runner.ask(mine, phone); const { tips } = await w.back(); assert.ok(tips.some(t => t.line === 'Crab soup dumplings, $12.50.') && tips.some(t => t.quote === tip.quote), 'and it helps'); }, { model: createModel({ url: `http://127.0.0.1:${server.address().port}/v1` }) });
  const pages = 'luckyfold.example', sent = s.seen.map(r => `${JSON.stringify(r.headers)}\n${r.raw}`).join('\n'); assert.equal(s.seen.length, 2); assert.ok(sent.includes(pages), 'the name their own pages don\'t have stays here, and the address stands in for it'); assert.ok(s.seen.every(r => / noodles\.?$/.test(r.body.messages[1].content.split('\n')[0])));
  for (const secret of ['Zebulon', 'Quince', 'ramen', 'Mum', 'corner', TRIP, phone, mine.purse, '45.52', '122.68', '20:47', '1500', '"23"', '23 min']) assert.ok(!sent.toLowerCase().includes(secret.toLowerCase()), secret);
});
test('a day nobody else has says when somebody is going, so that trip is read here', () => { let heard = 0; const pick = async () => { heard++; return { tips: [] }; }; return world(async w => { await w.ask(go({ items: [], leave: '2026-12-25T20:30:00Z' })); await w.back(); assert.equal(heard, 0); await w.ask(go({ items: [], trip: '00000000-0000-4000-8000-000000000001' })); await w.back('00000000-0000-4000-8000-000000000001'); assert.equal(heard, 1); }, { model: { treat: async () => null, pick } }); });
test('the app has no way to Adaption of its own, and nobody\'s key is in the repo', t => {
  const root = new URL('../', import.meta.url); let files; try { files = execFileSync('git', ['ls-files', '-z'], { cwd: root, stdio: ['ignore', 'pipe', 'ignore'] }).toString().split('\0').filter(f => f && existsSync(new URL(f, root)) && statSync(new URL(f, root)).isFile()); } catch { return t.skip('this copy has no history to list its files from'); }
  assert.ok(files.length > 100); const keys = ['adaption-key', 'swytchcode-key', 'runner-key', 'key'].map(k => new URL(`.runtime/${k}`, root)).filter(existsSync).map(f => readFileSync(f, 'utf8').trim()).filter(k => k.length >= 16);
  for (const f of files) { const all = readFileSync(new URL(f, root)); assert.ok(!keys.some(k => all.includes(k)), `${f} has one of this computer's keys in it`); if (/\.(mjs|json|md|swift|yml|txt|sh|py)$/.test(f)) assert.doesNotMatch(all.toString(), /\bswy_key_[\da-f]{32}/, f); if (f.startsWith('ios/')) for (const w of ['adaptionlabs.ai/api', 'api.prod.adaptionlabs', 'ADAPTION_KEY', 'adaption-key']) assert.ok(!all.includes(w), `${f}: ${w}`); }
});
