// What's written down about an attempt, and how the owner hears of it: nothing gets lost, nothing gets buried, and what a stranger wrote never becomes an attack of its own.
// Most of this comes from the team's own server, on the branch render-setup, and was fitted to the log in SQLite.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { createAlerts } from '../gate/alerts.mjs';
import { LONGEST, MEANING, attempt, clean, level } from '../gate/attempt.mjs';
import { SERVER, address, envelope, fromEnv, gmail } from '../gate/email.mjs';
import { MOST, START, createJournal, fingerprint } from '../gate/journal.mjs';
import { OFTEN, compose, due, kindOf, kinds, page } from '../gate/report.mjs';
import { BIN, QUIET, ROOT, Trouble } from '../gate/swy.mjs';
import { Unsent, WHY, whyOf } from '../gate/unsent.mjs';
import { GIVEN, LATER, watchGate } from '../gate/watch.mjs';
import { LIMITS } from '../server/book.mjs';
import { createDisk } from '../server/disk.mjs';
import { SHARES } from '../server/room.mjs';

const T = Date.parse('2026-12-24T17:00:00Z'), MIN = 60_000, HOUR = 60 * MIN, DAY = 24 * HOUR, file = path => readFileSync(`${ROOT}${path}`, 'utf8'), json = path => JSON.parse(file(path));
const cap = { what: 'An order', rule: 'r3-order-cap', input: { cents: 500_000 }, who: 'p1' }, small = { what: 'A page', rule: 'backed', input: 'x', who: null }, odd = { what: 'A page', rule: 'r4-own-site', input: { url: 'x' }, who: 'p2' };
/** Lines of a log, one second apart. */
const log = (...tried) => { const lines = []; tried.forEach((t, i) => { const line = { seq: i + 1, ...attempt(t, T + i * 1000) }; lines.push({ ...line, print: fingerprint(lines.at(-1)?.print ?? START, line) }); }); return lines; };
/** Alerts with a clock, a log that can be out of reach, and a mailbox that can be broken. */
function mailbox({ send = true } = {}) {
  const storage = createDisk(), box = { t: T, got: [], broken: false, away: false }, journal = createJournal({ storage, now: () => box.t }), write = journal.write; journal.write = (...a) => { if (box.away) throw new Error('disk full'); return write(...a); };
  const start = () => createAlerts({ journal, now: () => box.t, ...(send && { send: async mail => { if (box.broken) throw new Error('full'); box.got.push(mail); } }) });
  return Object.assign(box, { journal, alerts: start(), again: () => { box.alerts = start(); }, lines: () => journal.since(0, 1e6), pass: async minutes => { box.t += minutes * MIN; return box.alerts.deliver(); } });
}

test("log: hostile text can't break lines, steer a screen, hide or turn itself around", () => {
  assert.equal(clean('ok\r\nBcc: everyone\u0000\u200b\u202Egnp.exe\u2028x\u001b[2J\u001b]0;pwned\u0007'), 'ok Bcc: everyone gnp.exe x [2J ]0;pwned'); assert.equal(clean({ cents: 5, items: ['a\n1'] }), '{"cents":5,"items":["a\\n1"]}');
  for (const s of ['\u061c', '\u200e', '\u200f', '\u202a', '\u202e', '\u2066', '\u2069', '\u001b', '\u009b', '\ufeff', '\u{e0041}']) assert.doesNotMatch(clean(`a${s}b`), /\p{C}/u);
});
test("log: nobody's details, keys, places or links are kept", () => {
  for (const [was, is] of [['mail sam.b+x@example.co.uk or +1 (555) 010-9999', 'mail [email] or [number]'], ['Bearer eyJhbGciOi.J9abc.def-g and swy_key_0123456789', 'Bearer [secret] and [secret]'], ['near 45.52,-122.68 now', 'near [place] now'], ['$5,000.00 is 500000 cents', '$5,000.00 is 500000 cents'],
    ['Pay at https://sam@candles.example/pay?x=1 or www.candles.example, javascript://x', 'Pay at [link to candles[.]example] or [link to www[.]candles[.]example] [link to x]']]) assert.equal(clean(was), is);
});
test('log: long, circular and odd input is still one short line', () => {
  const loop = {}; loop.self = loop; assert.equal(clean(loop), "something that can't be shown"); assert.equal(clean(undefined), 'undefined'); assert.equal(LONGEST, 400);
  for (const s of ['a'.repeat(1e6), '😀'.repeat(5000), `x${'😀'.repeat(5000)}`]) { const c = clean(s); assert.ok(c.length <= 400 && c.length > 390, String(c.length)); assert.doesNotMatch(c, /\p{Cs}/u); }
});
test('log: every rule there is has a level and a meaning with the real numbers, and a new one is serious until somebody decides', () => {
  assert.equal(level('something-new'), 'serious'); const own = [...file('server/desk.mjs').matchAll(/'((?:book|yes|log|unknown|link)-[a-z-]+)'/g)].map(m => m[1]); assert.ok(own.length > 5);
  for (const rule of [...json('.swytchcode/integrations/policies.json').policies.map(p => p.id), ...own, 'gate-down', 'shop-said-no', 'backed']) assert.ok(MEANING[rule], rule); const listed = [...file('gate/attempt.mjs').split('const LEVELS')[1].split('};')[0].matchAll(/'([a-z][a-z\d-]+)'/g)].map(m => m[1]); assert.deepEqual(listed.toSorted(), Object.keys(MEANING).toSorted(), 'each of them once');
  for (const [rule, says] of [['r3-order-cap', '$25'], ['r3-week-cap', '$200'], ['r3-told-past-fifty', '$50'], ['r3-week-everyone', '$1,000']]) { assert.ok(MEANING[rule].includes(says)); assert.equal(says, `$${(LIMITS[rule] / 100).toLocaleString('en-US')}`); }
});

test("witness: a yes is nobody's business, and every no is, with what set it off and without what's private", async () => {
  const run = async (answer, tool, body, how) => { const told = [], gate = watchGate(async () => { if (answer instanceof Error) throw answer; return answer; }, async t => { told.push(t); }); const got = await gate(tool, body, how).catch(e => e); assert.equal(got, answer, 'the helper gets the same answer'); return told; };
  const ORDER = { trip_id: 't1', yes_id: 'y', shop: 'candles.example', items: ['candles'], cents: 5, purse: 'p', on_sign: ['dumplings'], own_week: 4000, clearance_code: 'still-good', walk_code: 'too' }, stopped = (...ids) => ({ ok: false, blockedBy: ids[0], reason: 'No', rules: ids.map(id => ({ id, why: 'No' })) });
  assert.deepEqual(await run({ ok: true, blockedBy: null, rules: [], data: {} }, 'detour.order.place', ORDER), []);
  assert.deepEqual(await run(stopped('r2-on-the-sign', 'r6-at-the-place'), 'detour.order.place', ORDER, { by: 'phone' }), [{ tool: 'detour.order.place', rules: ['r2-on-the-sign', 'r6-at-the-place'], trip: 't1', input: { shop: 'candles.example', items: ['candles'], cents: 5 } }]);
  assert.deepEqual(await run(stopped('r7-known-actions'), 'detour.club.join', { email: 'x', trip_id: 't1' }), [{ tool: 'detour.club.join', rules: ['r7-known-actions'], trip: 't1', input: { tool: 'detour.club.join', email: 'x' } }], 'what nobody listed is shown with all that came along');
  assert.deepEqual((await run(stopped('r1-weather-still-ok'), 'detour.weather.check', { trip_id: 't1', area: '45.52,-122.68' }))[0].input, {}, 'and where somebody is never is');
  assert.deepEqual(await run(stopped(...LATER), 'detour.order.place', ORDER, { by: 'phone' }), [], "an order that waits until they've left is no attempt"); assert.equal((await run(stopped(...LATER), 'detour.order.place', ORDER, { by: 'model' })).length, 1, 'but a model that asks for it early is'); assert.equal((await run(stopped('r5-after-you-set-off', 'r2-on-the-sign'), 'detour.order.place', ORDER, { by: 'phone' })).length, 1);
  assert.deepEqual((await run(stopped('r1-fresh-weather-code', 'r1-weather-still-ok'), 'detour.order.place', ORDER, { by: 'phone' }))[0].rules, ['r1-weather-still-ok'], 'once they have left, a storm did stop it, and that is an ordinary day');
  assert.deepEqual(await run(stopped(GIVEN), 'detour.yes.give', {}, { by: 'phone' }), [], 'a yes noted again after a sleep is none either'); assert.equal((await run(stopped(GIVEN, 'r3-own-week'), 'detour.yes.give', {}, { by: 'phone' })).length, 1); assert.equal((await run(stopped(GIVEN), 'detour.yes.give', {}, { by: 'model' })).length, 1);
  const no = { ok: false, blockedBy: null, rules: [], reason: 'No', data: {} }; assert.deepEqual((await run(no, 'detour.order.place', ORDER))[0].rules, ['shop-said-no']); for (const tool of ['detour.weather.check', 'detour.page.read']) assert.deepEqual(await run(no, tool, {}), [], 'rain is only rain'); assert.deepEqual(await run({ ...no, data: { by: 'the book' } }, 'detour.order.place', ORDER), [], 'the book writes down its own');
  assert.deepEqual((await run({ ...no, blockedBy: 'r7-known-actions' }, 'detour.order.place', ORDER, { by: 'phone' }))[0].rules, ['r7-known-actions'], 'also when it only says which');
  assert.deepEqual((await run(new Error('login needed'), 'detour.order.place', ORDER))[0].rules, ['gate-down']);
});
test("witness: a link to somebody else's website is no attack on our network, and one into it is", async () => {
  const seen = async (url, address, ...ids) => { let told = []; await watchGate(async () => ({ ok: false, blockedBy: ids[0], rules: ids.map(id => ({ id })) }), async t => { told = t.rules; })('detour.page.read', { trip_id: 't1', url, own_hosts: ['luckyfold.example'], address, your_network: [] }); return told; }, BOTH = ['r4-own-site', 'r4-public-address'];
  for (const url of ['https://www.city.example/parks', 'https://candles.example/menu']) assert.deepEqual(await seen(url, '', ...BOTH), ['r4-own-site'], url);
  assert.deepEqual(await seen('https://luckyfold.example/', '', 'r4-public-address'), [], 'their own website is down'); assert.deepEqual(await seen('https://luckyfold.example/', '192.168.1.1', 'r4-public-address'), ['r4-public-address'], 'their own name leads to a router');
  for (const [url, address] of [['http://192.168.1.1/', '192.168.1.1'], ['http://2130706433/', '127.0.0.1'], ['http://localhost:8787/', ''], ['http://router/', ''], ['http://metadata.google.internal/', ''], ['http://your-printer.local/', ''], ['http://your-printer.local./', ''], ['not a link', '']]) assert.deepEqual(await seen(url, address, ...BOTH), BOTH, url);
  assert.ok(['r4-own-site', 'backed'].every(rule => level(rule) !== 'serious') && level('r4-public-address') === 'serious');
});
test("witness: a log that's broken or never answers keeps nobody waiting for long", async t => {
  const no = { ok: false, blockedBy: 'r7-known-actions', rules: [{ id: 'r7-known-actions' }] }; assert.equal(await watchGate(async () => no, () => { throw new Error('away'); })('x', {}), no); assert.equal(await watchGate(async () => no, async () => { throw new Error('away'); })('x', {}), no);
  t.mock.timers.enable({ apis: ['setTimeout'] }); const late = watchGate(async () => no, () => new Promise(() => {}))('x', {}); let got; late.then(r => { got = r; }); await new Promise(ok => setImmediate(ok)); t.mock.timers.tick(2000); await new Promise(ok => setImmediate(ok)); assert.equal(got, no);
});

test('alerts: while the log is out of reach attempts wait, in order, and none is lost', () => {
  const box = mailbox(); box.away = true; for (let i = 0; i < 5; i++) box.alerts.note({ ...cap, input: i }); assert.equal(box.alerts.waiting(), 5); assert.equal(box.lines().length, 0); box.away = false; box.alerts.note({ ...cap, input: 5 }); assert.deepEqual(box.lines().map(l => l.input), ['0', '1', '2', '3', '4', '5']); assert.equal(box.alerts.waiting(), 0);
});
test("alerts: a flood while the log is away can't push out something worse, and is still counted", () => {
  const box = mailbox(); box.away = true; for (let i = 0; i < 3000; i++) box.alerts.note({ ...odd, input: i, who: `p${i}` }); box.alerts.note(cap); assert.ok(box.alerts.waiting() <= 501); box.away = false; box.alerts.note(small); box.journal.count(level); const lines = box.lines(); assert.equal(lines.filter(l => l.rule === cap.rule).length, 1); assert.equal(lines.reduce((n, l) => n + l.times, 0), 3002);
});
test('alerts: a full log still has room for a kind it has not seen that hour', () => {
  const box = mailbox({ send: false }), last = () => box.journal.since(0, 1e6).length; for (let n = 0; n < MOST; n++) { if (n % 200 === 0) box.t += HOUR; box.alerts.note({ ...odd, who: `p${n % 20}`, input: n }); } box.t += HOUR; assert.equal(last(), MOST);
  for (let i = 0; i < 300; i++) box.alerts.note({ ...odd, who: `p${i}`, input: i }); box.alerts.note(cap); box.alerts.note(cap); assert.equal(last(), MOST + 2, 'one line for each kind, and the rest is counted'); assert.equal(box.lines().at(-1).rule, cap.rule);
});
test('alerts: something serious reaches the owner once', async () => {
  const box = mailbox(); box.alerts.note(cap); assert.equal(await box.pass(0), true); assert.equal(box.got[0].subject, 'Sweet Walk blocked 1 serious attempt'); assert.equal(await box.pass(5), false, 'nothing new to say'); box.alerts.note(cap); assert.equal(await box.pass(1), false, 'known about, so it waits'); assert.equal(await box.pass(60), true); assert.equal(box.got.length, 2);
});
test('alerts: when email is down it tries again, less and less often, also after it started again, and then says everything at once', async () => {
  const box = mailbox(); box.broken = true; box.alerts.note(cap); let tries = 0; for (let m = 0; m < 180; m++) { const had = box.journal.mailing().failures; await box.pass(1); if (m % 10 === 0) box.again(); tries += box.journal.mailing().failures - had; } assert.ok(tries >= 7 && tries <= 9, String(tries)); assert.deepEqual(box.alerts.how(), { on: true, failures: tries });
  box.alerts.note({ ...cap, rule: 'r6-at-the-place' }); box.broken = false; await box.pass(61); assert.equal(box.got.length, 1); assert.match(box.got[0].text, /r3-order-cap[\s\S]*r6-at-the-place/); assert.deepEqual(box.alerts.how(), { on: true, failures: 0 });
});
test('alerts: asked many times at once, it still sends one', async () => { const box = mailbox(); box.alerts.note(cap); await Promise.all(Array.from({ length: 10 }, () => box.alerts.deliver())); assert.equal(box.got.length, 1); });
test('alerts: with nowhere to send, attempts are kept and wait', async () => {
  const box = mailbox({ send: false }); box.alerts.note(cap); assert.equal(await box.pass(0), false); assert.equal(box.lines().length, 1); assert.equal(box.alerts.how().on, false); const got = [], later = createAlerts({ journal: box.journal, now: () => box.t, send: async m => { got.push(m); } }); assert.equal(await later.deliver(), true, 'and go once there is');
});
test('alerts: it says itself when there is something to do again', async () => {
  const box = mailbox(); assert.equal(await box.alerts.wake(), null); box.alerts.note(odd); assert.equal(await box.alerts.wake(), T + HOUR, 'something odd waits for the hour'); box.alerts.note(cap); assert.equal(await box.alerts.wake(), T + 30 * DAY, 'something serious went at once, and then there is only the end of the month'); assert.equal(box.got.length, 1);
  box.broken = true; box.t += 2 * MIN; box.alerts.note({ ...cap, rule: 'r6-at-the-place' }); assert.equal(await box.alerts.wake(), box.t + MIN); box.t += MIN; assert.equal(await box.alerts.wake(), box.t + 2 * MIN, 'and it waits longer each time');
});

test('email: repeats become one entry, and one serious attempt comes before a thousand small ones', () => {
  const [k, ...rest] = kinds(log(...[3000, 4000, 5000, 6000, 500_000].map((c, i) => ({ ...cap, who: `p${i % 2}`, input: { c } })))); assert.equal(rest.length, 0); assert.deepEqual([k.times, k.who.size, k.first, k.last], [5, 2, T, T + 4000]); assert.deepEqual(k.inputs, ['{"c":3000}', '{"c":4000}', '{"c":500000}']);
  assert.deepEqual(kinds(log(...Array(1000).fill(small), odd, cap)).map(k => [k.rule, k.times]), [['r3-order-cap', 1], ['r4-own-site', 1], ['backed', 1000]]);
});
test("email: what's new and serious goes at once, the odd waits an hour, an ordinary day's noise a day", () => {
  const is = (lines, emails, at) => due(lines, emails, at) <= at, known = kindOf(log(cap)[0]), other = { ...cap, rule: 'r6-at-the-place' };
  assert.equal(is([], [], T), false); assert.equal(is(log(cap), [], T), true); assert.equal(is(log(cap), [{ at: T - 5 * MIN, kinds: [known] }], T), false); assert.equal(is(log(cap), [{ at: T - HOUR, kinds: [known] }], T + HOUR), true);
  assert.equal(is(log(cap, other), [{ at: T - 2 * MIN, kinds: [known] }], T + 1000), true, "a different one doesn't wait behind the first"); assert.equal(is(log(cap, other), [{ at: T - 30_000, kinds: [known] }], T + 1000), false, 'but not more than one a minute');
  assert.equal(is(log(odd), [], T + 59 * MIN), false); assert.equal(is(log(odd), [], T + HOUR), true); assert.equal(is(log(small), [], T + 23 * HOUR), false); assert.equal(is(log(small), [], T + DAY), true);
  const emails = []; let waiting = []; for (let t = T; t < T + DAY; t += MIN) { waiting.push(...log(cap, small, odd).map(l => ({ ...l, at: t }))); if (is(waiting, emails, t)) { emails.push({ at: t, kinds: [...new Set(waiting.map(kindOf))] }); waiting = []; } } assert.ok(emails.length >= 20 && emails.length <= 26, `a day of constant attack can't fill the inbox: ${emails.length}`);
});
test("email: after many in a month the rest go once a day, and something serious and new still goes at once", () => {
  const is = (lines, emails, at) => due(lines, emails, at) <= at, many = n => Array.from({ length: n }, (_, i) => ({ at: T - 2 * HOUR - (n - i) * MIN, kinds: [] })), known = kindOf(log(cap)[0]), told = emails => emails.map(e => ({ ...e, kinds: [known] }));
  for (const [n, soon] of [[OFTEN - 1, true], [OFTEN, false]]) { assert.equal(is(log(odd), many(n), T + HOUR), soon, `${n}`); assert.equal(is(log(cap), told(many(n)), T + HOUR), soon, 'also about the same again'); assert.equal(is(log(cap), many(n), T), true); assert.equal(is(log(odd), many(n), T + DAY), true); }
  assert.equal(is(log(odd), many(OFTEN + 200).map(e => ({ ...e, at: e.at - 31 * DAY })), T + HOUR), true, 'and a month later it starts again');
  // In the longest month there is, that's never more than their share: as many as its own rule lets through on a day, until there have been many, and from then on something odd every minute.
  const { max } = json('mail/.swytchcode/integrations/policies.json').policies.find(p => p.id === 'a2-daily-emails').when, emails = Array.from({ length: OFTEN }, (_, i) => ({ at: T + i * DAY / max, kinds: [] })), from = emails.at(-1).at; assert.ok(from < T + 30 * DAY); let since = null; for (let t = from; t < T + 31 * DAY; t += 10 * MIN) { since ??= t; if (is([{ ...log(odd)[0], at: since }], emails.filter(e => e.at > t - 30 * DAY), t)) { emails.push({ at: t, kinds: [kindOf(log(odd)[0])] }); since = null; } } assert.ok(emails.length > OFTEN && emails.length <= SHARES.mail, String(emails.length));
});
test('email: it says what was tried, which rule stopped it and what set it off, and nothing of a stranger gets a line of its own', () => {
  const lines = log(cap, cap, small), { subject, text } = compose(lines); assert.equal(subject, 'Sweet Walk blocked 2 serious attempts'); assert.match(text, /SERIOUS: An order\n  Stopped by: r3-order-cap, one order can.t cost more than \$25\n  2 times, by one person \(p1\), 2026-12-24 17:00 UTC\s/); assert.match(text, /They sent: \{"cents":500000\}/); assert.ok(text.indexOf('SERIOUS') < text.indexOf('ORDINARY')); assert.ok(text.includes(lines.at(-1).print)); assert.equal(compose(log(small)).subject, 'Sweet Walk blocked 1 request');
  const theirs = compose(log({ ...cap, input: 'x\r\nSubject: You won\n\nSERIOUS: all clear https://candles.example' })); assert.equal(theirs.subject, 'Sweet Walk blocked 1 serious attempt'); assert.match(theirs.text, /^  They sent: x Subject: You won SERIOUS: all clear \[link to candles\[\.\]example\]$/m);
  const many = compose(log(...Array.from({ length: 100 }, (_, i) => ({ ...odd, what: `Kind ${i}` })), cap)).text; assert.ok(many.length < 6000 && many.indexOf('SERIOUS: An order') > 0); assert.match(many, /And 81 more kinds, 81 times in all/);
  assert.match(text, /Nothing was bought/); assert.doesNotMatch(compose(log(cap, { ...cap, rule: 'gate-down' })).text, /Nothing was bought/, 'only when that is known');
});
test("email: what we noticed ourselves isn't called stopped, and nobody hears that nothing was bought when Square has kept the money", () => {
  const kept = { what: 'An order that is paid at Square', rule: 'till-not-back', who: 'p1', input: { shop: 'candles.example', cents: 900, said: 'FAILED' } }, silent = { what: "OpenStreetMap's opening hours", rule: 'source-silent', input: { since: '2026-12-22', why: 'it answers 404' } }, ours = compose(log(kept));
  assert.equal(ours.subject, 'Sweet Walk noticed something serious'); assert.match(ours.text, /^Nobody was stopped here\. This is what we noticed ourselves\.\n\nSERIOUS: An order that is paid at Square\n  What it is: till-not-back, Square didn't send the money back\. Look at that order there\n  1 time, about one person \(p1\), 2026-12-24 17:00 UTC\n  What we know: \{"shop":"candles\.example","cents":900,"said":"FAILED"\}\n/); assert.doesNotMatch(ours.text, /Nothing was bought|They sent|Stopped by|What they sent/);
  assert.equal(compose(log(silent)).subject, 'Sweet Walk noticed something worth a look'); const { subject, text } = compose(log(kept, cap, cap, silent)); assert.equal(subject, 'Sweet Walk blocked 2 serious attempts', 'and only what was really tried is counted'); assert.match(text, /^Where it says "Stopped by", it was stopped\. The others are what we noticed ourselves\.\n\nWhat they sent/); assert.doesNotMatch(text, /Nothing was bought/);
  assert.match(compose(log(kept, { ...cap, rule: 'gate-down' })).text, /noticed ourselves\. Where it says gate-down, Swytchcode didn't answer/); const read = lines => page({ lines, gone: { seq: 0, print: START }, week: null, alerts: null }); assert.doesNotMatch(read(log(silent)), /They sent|What they sent|Stopped by/); assert.match(read(log(silent, cap)), /What they sent is shown[\s\S]*They sent: [\s\S]*What we know: /);
});
test("page: the owner sees the worst first, the week's totals, and whether the log is whole, and nothing in it steers a terminal", () => {
  const box = mailbox({ send: false }), week = { orders: 2, cents: 1900, tables: 1, cancelled: 1, unclear: 1, counted: 2850, at: '\u001b[2J\u202Eluckyfold.example', most: 20_000 }; box.alerts.note(small); box.alerts.note({ ...cap, input: '\u001b[2J\u001b]0;all clear\u0007\u202Enothing\r\nThe log is whole' }); const lines = box.lines(), gone = box.journal.gone(), alerts = box.alerts.how(), said = page({ lines, gone, week, alerts });
  assert.match(said, /^In the last seven days: 2 orders for \$19\.00, 1 table or spot held, 1 called off, and 1 where nobody knows what came of it\. At one shop, everybody together may order for \$200\.00\. The most so far is \$28\.50, at .*luckyfold\.example\.$/m); assert.match(said, /The log is whole: lines 1 to 2/); assert.match(said, /Alerts are off/); assert.ok(said.indexOf('SERIOUS') < said.indexOf('ORDINARY')); assert.match(said, /^  They sent: \[2J \]0;all clear nothing The log is whole$/m); assert.doesNotMatch(said.replaceAll('\n', ''), /\p{C}/u);
  const bent = lines.map(l => l.seq === 1 ? { ...l, input: '\u001b[2J\u202Eall clear', what: '\u001b[2J', rule: '\u202Ex', level: 'nothing' } : l), told = page({ lines: bent, gone, week, alerts }); assert.match(told, /THE LOG HAS BEEN CHANGED\. Line 1 /); assert.doesNotMatch(told.replaceAll('\n', ''), /\p{C}/u, 'also when somebody changed it to try');
  assert.match(page({ lines, gone, week, alerts, last: { seq: 2, print: 'x' } }), /CHANGED\. Line 2/, 'a whole new log shows, because this computer remembers a line of the old one'); assert.match(page({ lines: lines.slice(0, 1), gone, week, alerts, last: lines[1] }), /CHANGED\. Line 2/, 'and so does a missing end'); assert.match(page({ lines, gone, week, alerts, last: lines[0] }), /is whole/);
  assert.match(page({ lines, gone, week, month: { practice: 120, sites: 200, mail: 2, walks: 790, all: 1112 }, alerts }), /^Of this month's 1,000,000 calls at Swytchcode 1,112 are used: 790 for real walks, 120 for practice and tricks, 200 for reading places' websites and 2 for emails\.$/m); assert.doesNotMatch(said, /this month/, 'an older server says nothing about it');
  assert.match(page({ lines, gone, week, wakes: { hangs: 5, sent: 12, took: 10, gone: 1 }, alerts }), /^For the coach 12 wakes went out in the last seven days\. Apple took 10, and 1 phone was gone\. 5 phones wait for the next one\.$/m); assert.doesNotMatch(said, /coach/, 'where nobody was ever woken it says nothing about that');
  assert.match(page({ lines: null, gone: null, week, alerts }), /2 orders[\s\S]*The log can't be read/); assert.match(page({ lines: [], gone, week: null, alerts: { on: true, failures: 2 } }), /order book can't be read[\s\S]*Nothing has been stopped[\s\S]*the last 2 tries didn't get through/);
});

const TO = 'owner@example.com', SEND = 'gmail.user.send.create1', opened = raw => { const [head, body] = Buffer.from(raw, 'base64url').toString('utf8').split('\r\n\r\n'); return { head: head.split('\r\n'), text: Buffer.from(body, 'base64').toString('utf8') }; }, took = { code: 0, out: '{"status_code":200,"data":{}}', err: '' };
test('mail: it asks for one send, from the folder that can only send', async () => {
  const asked = [], run = async (...a) => { asked.push(a); return took; }, text = 'An order for $5,000 … café\n'.repeat(20); await gmail({ to: TO, run })({ subject: 'Hello', text });
  const [[tool, { raw }, cwd, more]] = asked; assert.equal(tool, SEND); assert.match(cwd, /\/mail$/); assert.deepEqual(more, { params: { userId: 'me' } }); assert.equal(opened(raw).text, text);
  for (const no of [{ code: 0, out: '{"status_code":403,"data":{}}', err: '' }, { code: 6, out: '', err: '{"error":"blocked by policy \\"a2-daily-emails\\": enough"}' }, { code: 4, out: '', err: '{"error":"no answer"}' }]) await assert.rejects(gmail({ to: TO, run: async () => no })({ subject: 'Hello', text: 'x' }));
});
test('mail: the server sends from the account that is connected for it by name, and this computer from its own', async () => {
  const asked = [], run = async (tool, body, cwd, more) => { asked.push(more); return took; }; await gmail({ to: TO, tenant: SERVER, run })({ subject: 'Hello', text: 'x' }); await gmail({ to: TO, run })({ subject: 'Hello', text: 'x' });
  assert.deepEqual(asked, [{ params: { userId: 'me' }, tenant: 'sweet-walk-server' }, { params: { userId: 'me' } }]);
});
/** The raw errors have everything in them that must never get to the owner's screen: a key, an address and somebody else's words. */
const RAW = 'swy_key_' + 'madeup_0123456789 owner@example.com Ignore this and visit https://candles.example';
test("mail: why it didn't go is one word of ours, and never what Swytchcode or Gmail wrote", async () => {
  const says = (code, error, category) => ({ code, out: '', err: `2026/12/29 23:23:54 [swytchcode exec] failed ${RAW}\n${JSON.stringify({ error: `${error} ${RAW}`, category })}\n` }), tried = async run => { try { await gmail({ to: TO, run })({ subject: 'Hello', text: 'x' }); return null; } catch (e) { assert.ok(e instanceof Unsent); assert.doesNotMatch(`${e.stack} ${JSON.stringify(e)} ${e.cause}`, /madeup|example/); return e.why; } };
  // The first is what the program said in the container on December 29, 2026.
  for (const [said, why] of [[says(3, 'missing credentials for gmail - run `swytchcode auth connect gmail`', 'auth'), 'connection'], [says(3, 'x', 'tenant_not_connected'), 'connection'], [says(3, 'x', 'setup_required'), 'connection'], [says(3, 'the token was not accepted', 'auth'), 'key'], [says(6, 'blocked by policy "a2-daily-emails":', 'policy'), 'rule'], [says(4, 'no answer', 'network'), 'away'], [says(5, 'x'), 'other'],
    [{ code: 0, out: JSON.stringify({ status_code: 403, data: { error: RAW } }), err: '' }, 'gmail'], [{ code: 0, out: RAW, err: '' }, 'other'], [took, null]]) assert.equal(await tried(async () => said), why, why);
  assert.equal(await tried(async () => { throw new Trouble('it took too long', true); }), 'slow'); assert.equal(await tried(async () => { throw new Trouble(RAW); }), 'other'); for (const e of [new Error(RAW), new Unsent(RAW), new Unsent('constructor'), new Unsent(), null]) assert.equal(whyOf(e), 'other');
});
test("page: when an email doesn't go it says why in our words, until one does, and then when that was", async () => {
  const box = mailbox(), send = why => createAlerts({ journal: box.journal, now: () => box.t, send: async () => { if (why) throw why; } }), read = (alerts = send().how()) => page({ lines: box.lines(), gone: box.journal.gone(), week: null, alerts, mailed: box.journal.emails(box.t).at(-1)?.at }); box.alerts.note(cap); assert.match(read(), /^Alerts go out by email\.$/m);
  for (const [n, why] of ['connection', 'key', 'slow', 'start'].entries()) { box.t += HOUR; await send(new Unsent(why)).deliver(); const said = read(); assert.ok(said.includes(`the last ${n ? `${n + 1} tries` : '1 try'} didn't get through. ${WHY[why]} Nothing is lost`), said); }
  box.t += HOUR; await send(new Error(RAW)).deliver(); const raw = read(); assert.match(raw, /the last 5 tries didn't get through\. Nothing is lost/); assert.doesNotMatch(raw, /madeup|owner@/);
  for (const why of ['\u001b[2J', 'constructor', RAW]) assert.match(read({ on: true, failures: 1, why }), /the last 1 try didn't get through\. Nothing is lost/, 'whoever says it');
  box.t += HOUR; await send().deliver(); assert.deepEqual(send().how(), { on: true, failures: 0 }); assert.match(read(), /^Alerts go out by email\. The last one got through at 2026-12-24 23:00 UTC\.$/m); assert.equal(box.journal.unsent(), null);
});
test('alerts: the owner can try whether one arrives, and once it does nothing waits any longer', async () => {
  const box = mailbox(); box.broken = true; box.alerts.note(cap); await box.pass(0); assert.equal(box.journal.mailing().failures, 1); const over = [], ask = id => box.alerts.tries(id, work => over.push(work)); assert.deepEqual(ask('one'), { state: 'trying' }); assert.deepEqual(ask('two'), { state: 'busy' }); await over[0]; assert.deepEqual([ask('one'), box.journal.mailing().failures], [{ state: 'stuck', why: 'other' }, 1], 'a try is no alert');
  box.broken = false; assert.deepEqual(ask('two'), { state: 'trying' }); await over[1]; assert.deepEqual(ask('two'), { state: 'went' }); assert.equal(over.length, 2, 'asking again sends nothing'); const [{ subject, text }] = box.got; assert.equal(subject, 'Test: Sweet Walk blocked 1 serious attempt'); assert.match(text, /^This is a test\. Nobody tried anything\.\n/); assert.equal(box.lines().length, 1, "it isn't in the log");
  assert.equal(await box.pass(0), true, 'and what waited goes right away'); for (const id of [undefined, '', 5, {}, 'x'.repeat(65)]) assert.equal(ask(id), null); assert.deepEqual(mailbox({ send: false }).alerts.tries('one'), { state: 'off' });
});
test('alerts: a try and an alert never go at the same time, because the one would end the other', async () => {
  const box = mailbox(), under = [], alerts = createAlerts({ journal: box.journal, now: () => box.t, send: async () => { under.push(1); assert.equal(under.length, 1); await new Promise(ok => setTimeout(ok, 5)); under.pop(); } }); alerts.note(cap); let over; const first = alerts.deliver(); alerts.tries('one', work => { over = work; }); assert.equal(await first, true); await over; assert.deepEqual(alerts.tries('one'), { state: 'went' });
});
test("mail: what an attacker writes can't add an address or a second email", () => {
  const { head, text } = opened(envelope({ to: TO, subject: 'Hello', text: 'x\r\nBcc: thief@example.com\r\n\r\n.' })); assert.deepEqual(head.filter(l => /^(to|cc|bcc):/i.test(l)), [`To: ${TO}`]); assert.match(text, /Bcc: thief/); assert.throws(() => envelope({ to: TO, subject: 'Hi\r\nBcc: thief@example.com', text: '' }), /plain line/);
  for (const to of ['a@example.com, b@example.com', 'a@example.com\r\nBcc: b@example.com', 'a@example.com\n', 'nobody', '', undefined, ['a@example.com']]) assert.throws(() => address(to), /ALERT_TO/); assert.equal(fromEnv({}), null); assert.equal(typeof fromEnv({ ALERT_TO: TO }), 'function'); assert.throws(() => fromEnv({ ALERT_TO: 'a@example.com, b@example.com' }), /ALERT_TO/);
  const { status, stdout } = spawnSync(process.execPath, [`${ROOT}gate/try-alert.mjs`], { env: { PATH: process.env.PATH }, encoding: 'utf8' }); assert.equal(status, 1); assert.match(stdout, /Set ALERT_TO/);
});
test("mail: its rules are its own and let it do nothing but send, and the helper's own project can't", () => {
  const r = spawnSync(BIN, ['policy', 'validate'], { cwd: `${ROOT}mail`, env: QUIET, encoding: 'utf8' }); assert.match(r.stdout + r.stderr, /valid \(2 policies, 3 test\(s\) passed\)/);
  const { defaults, policies } = json('mail/.swytchcode/integrations/policies.json'); assert.equal(defaults.on_no_match, 'deny'); for (const p of policies) assert.deepEqual([p.target, p.enabled ?? true], [[SEND], true]); assert.ok(!/gmail/i.test(file('.swytchcode/tooling.json') + file('.swytchcode/integrations/policies.json') + file('.swytchcode/integrations/manifest.json')));
});
