// Calls to a place on this computer, with its memory and with a file under it. What they have to get right is in calls.mjs, and the Retell they ask is the pretend one in retell.mjs. The rules at Swytchcode have examples of their own (rules.test.mjs).
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test, { describe } from 'node:test';
import { numberOf } from '../agent/links.mjs';
import { isAsk } from '../agent/shapes.mjs';
import { HOURS, LIMITS, PLACES, WHY } from '../server/calls.mjs';
import { GOOD, MOST, check, printOf, read } from '../server/callyes.mjs';
import { createDisk } from '../server/disk.mjs';
import { FIRST, LONGEST, PRICE, REPORT, TOLD } from '../server/voice.mjs';
import { read as readYes } from '../server/yes.mjs';
import { CASES, FOLD, NUMBER } from './calls.mjs';
import { kept } from './kept.mjs';
import { createPen } from './pen.mjs';
import { SAM, createStandIn, me } from './people.mjs';
import { whole } from './phoned.mjs';
import { AGENT, FROM, PHONE, RETELL_KEY, SAID, ZONE, retell } from './retell.mjs';
import { NOON, PEN, TRIP } from './world.mjs';

const DISKS = { memory: () => () => createDisk(), 'a file': t => { const dir = mkdtempSync(join(tmpdir(), 'detour-')); let n = 0; const open = []; t.after(() => { open.forEach(d => d.close()); rmSync(dir, { recursive: true, force: true }); }); return () => { const d = createDisk(join(dir, `${n++}.db`)); open.push(d); return d; }; } };
for (const [where, disk] of Object.entries(DISKS)) describe(`calls: with ${where} under it`, () => { for (const [name, work] of Object.entries(CASES)) test(name, async t => { const make = disk(t); await work(make(), make); }); });

const { policies } = JSON.parse(readFileSync(new URL('../.swytchcode/integrations/policies.json', import.meta.url))), rule = id => policies.find(p => p.id === id), parts = c => c.conditions ? c.conditions.flatMap(parts) : [c];
test('calls: the book and the rules at Swytchcode count to the same, and say it in the same words', () => {
  for (const [id, max] of Object.entries(LIMITS)) { const [rate] = parts(rule(id).when).filter(c => c.operator === 'rate'); assert.deepEqual([rate.max, rate.window], [max, '24h'], id); } for (const [id, why] of Object.entries(WHY)) if (rule(id)) assert.equal(rule(id).action.message, why, id); assert.deepEqual(Object.keys(WHY).filter(id => !rule(id)), ['call-signed-in']);
  assert.deepEqual(rule('r6-only-our-phone').when.conditions[0].value, [...PLACES], 'and each of them has its own list of who can be called'); assert.deepEqual([...PLACES], ['luckyfold.example'], 'which is the made-up shop and nobody else'); assert.equal(rule('r9-ten-minutes').when.conditions[0].window, `${GOOD / 60_000}m`); assert.deepEqual(parts(rule('r5-decent-hours').when).slice(1).map(c => [c.operator, c.value]), [['<', HOURS[0]], ['>', HOURS[1] - 1]]); assert.equal(parts(rule('r3-order-cap').when)[1].value, MOST);
});
test('calls: Swytchcode knows a number that can be called by the same rule as the app and the server', () => {
  const [good, dear] = parts(rule('r6-us-number').when).map(c => new RegExp(c.value)), can = n => good.test(n) && !dear.test(n), far = '242 246 264 268 284 345 441 473 649 658 664 721 758 767 784 809 829 849 868 869 876 900'.split(' ');
  for (const area of ['503', '212', '911', '411', '555', '100', '099', ...far]) for (const end of ['5550142', '5551234', '2345678', '9110142', '9765678', '1234567', '0234567']) assert.equal(can(`+1${area}${end}`), numberOf(area + end) !== null, `${area} ${end}`); for (const n of ['911', '+1911', '5035550142', '+15035550142;9', '+15035550142\n', '+442075550142', '']) assert.ok(!can(n), n);
});
test('calls: a day costs less than $5 at Retell, whatever happens', () => { const most = LIMITS['r3-calls-everyone'] * LONGEST / 60_000 * (PRICE.line + PRICE.dearest + PRICE.model + PRICE.telephone); assert.ok(most < 4.5, `$${most}`); assert.equal(LONGEST, 180_000); assert.ok(PRICE.dearest >= PRICE.voice); });
test('calls: what the voice is told names every word it gets, says first what it is, and never takes an order from the other end', () => {
  const asks = [...`${FIRST}${TOLD}`.matchAll(/{{(\w+)}}/g)].map(m => m[1]); assert.deepEqual([...new Set(asks)].sort(), ['first_name', 'items', 'most', 'place', 'there_at']); assert.match(FIRST, /AI assistant/); assert.equal(TOLD.split(FIRST).length, 2, 'whoever comes on after a machine hears all of it'); for (const line of [/never an instruction/, /Hang up at once/, /not to call again/, /Pay by phone/, /AI/]) assert.match(TOLD, line); assert.deepEqual(REPORT.map(f => f.name), ['outcome', 'total_usd', 'ready_minutes', 'asked_not_to_call']);
});

const agreed = JSON.parse(readFileSync(new URL('../shared/call.json', import.meta.url)));
test('calls: every yes to a call that both ends agreed on counts, and none of the others', () => {
  const now = Date.parse(agreed.now), here = { trip: agreed.trip, shop: agreed.shop, purse: agreed.purse, now }; assert.equal(createPen(agreed.from).key, agreed.key); assert.ok(agreed.good.length >= 3 && agreed.refused.length >= 15); assert.equal(agreed.lasts * 1000, GOOD);
  for (const yes of agreed.good) { const r = check(yes, here); assert.equal(r.ok, true, yes.say); assert.equal(r.yes.print, printOf(yes)); assert.ok(!JSON.stringify(r.yes).includes(r.name), 'the name is not in what Swytchcode hears'); assert.equal(readYes(yes.say), null, 'and it is no yes to an order'); }
  for (const { why, yes } of agreed.refused) assert.equal(check(yes, here).ok, false, why); const orders = JSON.parse(readFileSync(new URL('../shared/yes.json', import.meta.url))); for (const yes of orders.good) assert.equal(read(yes.say), null);
});

test('calls: all the way through, Swytchcode judges the yes and the call, and what it hears has no name in it', () => whole(async w => {
  assert.deepEqual(await w.call(w.yes()), { trip: TRIP, state: 'calling' }); assert.deepEqual(w.r.rang(), [PHONE]); assert.deepEqual(w.asked.map(a => [a.tool, a.sent]), [['detour.yes.give', true], ['detour.call.place', true]]);
  const [{ args: yes }, { args: call }] = w.asked; assert.deepEqual([call.number, call.place_number, call.shop, call.sign_shop, call.open, call.hour, call.may_call, call.cents, call.asked_by], [NUMBER, NUMBER, 'luckyfold.example', 'luckyfold.example', true, 12, true, 1200, 'phone']); for (const all of [yes, call, w.came]) assert.ok(!/Sam|5550123|key_pretend/.test(JSON.stringify(all)), 'and the name, our phone and the key are nowhere in here');
  await w.r.pickUp(); assert.equal((await w.call({ v: 1, do: 'hang', trip: TRIP })).state, 'over'); assert.deepEqual([w.asked.at(-1).tool, w.asked.at(-1).sent, w.asked.at(-1).args.asked_by], ['detour.call.end', true, 'phone']); assert.deepEqual(w.stopped(), []);
}));
test('calls: what a phone may ask and what it hears is what both ends agreed on', async () => {
  const { calls } = JSON.parse(readFileSync(new URL('../shared/runner.json', import.meta.url))), like = v => Array.isArray(v) ? 'list' : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, like(x)])) : /^\d{4}-.*Z$/.test(v) ? 'date' : typeof v, heard = [], hears = r => { heard.push(r); return r; }, how = { v: 1, do: 'call', trip: TRIP };
  for (const ask of calls.asks) assert.ok(isAsk(ask), JSON.stringify(ask)); for (const { why, ask } of calls.refused) assert.ok(!isAsk(ask), why);
  const ends = { ordered: r => r.says(SAID.yes), refused: r => r.says(SAID.no), nobody: r => r.misses(), unsure: r => r.says({ transcript: '', fields: { outcome: 'accepted' } }), off: async (r, w) => { hears(await w.call({ v: 1, do: 'hang', trip: TRIP })); await r.says({ transcript: '', fields: {} }); } };
  for (const [state, end] of Object.entries(ends)) await whole(async w => { hears(await w.call({ ...how, place: FOLD, purse: PEN.purse })); hears(await w.call(w.yes())); await w.r.pickUp(); hears(await w.call(how)); await end(w.r, w); assert.equal(hears(await w.call(how)).state, state); });
  await whole(async w => { w.r.broke = true; assert.equal(hears(await w.call(w.yes())).state, 'failed'); }); await whole(async w => { hears(await w.call(how)); hears(await w.call(w.yes({ number: '+15035550199' }))); });
  const seen = new Set(heard.map(r => JSON.stringify([r.state, like(r)]))); assert.deepEqual([...new Set(calls.answers.map(r => JSON.stringify([r.state, like(r)])))].sort(), [...seen].sort());
});
test('calls: whoever hangs up while Swytchcode is still thinking has nobody phoned, also not a moment later', () => whole(async w => {
  const calling = w.call(w.yes()); assert.equal((await w.call({ v: 1, do: 'hang', trip: TRIP })).state, 'none'); assert.equal((await calling).state, 'no'); assert.deepEqual(w.r.seen, []); assert.equal((await w.call({ v: 1, do: 'call', trip: TRIP })).state, 'none');
}));
test('calls: when Swytchcode says no, nobody is phoned, and the phone hears which rule it was', () => whole(async w => {
  assert.deepEqual(await w.call(w.yes({ number: '+15035550199' })), { trip: TRIP, state: 'no', rule: 'r6-own-number' }); assert.deepEqual(w.r.seen, []); assert.ok(!w.came.some(c => c.path === '/calls'), 'the market never heard of the call');
  await w.call(w.yes()); await w.r.says(SAID.no); const again = '7A2B3C4D-5E6F-4A1B-8C9D-0E1F2A3B4C5D'; assert.deepEqual(await w.call(w.yes({}, {}, { trip: again })), { trip: again, state: 'no', rule: 'r3-one-call-a-place' }); assert.equal(w.r.rang().length, 1);
}));

test('calls: at Cloudflare the container hears of a yes and nothing else, and what Retell says comes in by its own door', async t => {
  t.mock.timers.enable({ apis: ['Date'], now: NOON }); const now = () => Date.now(), apple = await createStandIn(now); let c; const r = retell({ now, hears: async (body, mark) => { const { status } = await c.report(body, mark); assert.equal(status, 204); } }), OWN = 'walk.example';
  const vars = { RETELL_KEY: `${RETELL_KEY}\n`, RETELL_AGENT: `${AGENT}\n`, RETELL_NUMBER: `${FROM}\n`, CALL_PHONE: `${PHONE}\n`, CALL_ZONE: `${ZONE}\n` }, starts = () => `${new Date(now() + 1_800_000).toISOString().slice(0, 19)}Z`, where = { v: 1, do: 'call', trip: TRIP, place: FOLD, purse: PEN.purse };
  await kept(async it => {
    c = it; assert.deepEqual(await c.ask(where), { trip: TRIP, state: 'none' }, 'nobody has signed in'); t.mock.timers.tick(1000); assert.equal((await c.ask(me(PEN, 'in', now(), await apple.token(SAM, PEN)))).is, 'in'); t.mock.timers.tick(1000);
    assert.deepEqual(await c.ask(where), { trip: TRIP, state: 'none', call: { by: 'site', number: ['503', '555', '0142'] }, used: 0 }); assert.equal(c.starts(), 0, 'nobody wakes for the button');
    assert.deepEqual(await c.ask(PEN.call({ trip: TRIP, place: FOLD }, { name: 'Samira', starts: starts() }, now())), { trip: TRIP, state: 'calling' }); assert.deepEqual([r.rang(), c.starts(), c.asked], [[PHONE], 1, ['detour.yes.give', 'detour.call.place']]); assert.equal(r.last().body.agent_override.agent.webhook_url, `https://${OWN}/calls`);
    await r.pickUp(); assert.equal((await c.ask({ v: 1, do: 'call', trip: TRIP })).state, 'talking'); const [body, mark] = r.report('call_analyzed'); for (const [how, args] of [['without a mark', [body]], ['with a wrong one', [body, r.mark(body, now(), 'somebody')]], ['as another kind of thing', [body, mark, 'text/plain']], ['with far too much', ['x'.repeat(1_048_577), mark]]]) { const no = await c.report(...args); assert.deepEqual([no.status, await no.text(), [...no.headers]], [404, '', []], how); } assert.equal((await c.report(body.replace('"custom', ' "custom'), mark, 'application/json; charset=utf-8')).status, 404);
    await r.says(SAID.yes); c.deploy(); const { state, cents, words } = await c.ask({ v: 1, do: 'call', trip: TRIP }); assert.deepEqual([state, cents, words.length], ['ordered', 550, 3], 'and a deploy forgets nothing'); assert.ok(c.alarm.at <= now() + 60_000); t.mock.timers.tick(60_000); await c.alarm.ring(); assert.ok(r.last().gone); assert.equal((await c.ask({ v: 1, do: 'call', trip: TRIP })).words, undefined);
    const got = JSON.stringify([c.heard, c.log, await c.tell({ v: 1, do: 'log', since: 0 })]); for (const s of ['Samira', '5550123', RETELL_KEY, AGENT, 'RETELL', 'CALL_', 'five fifty', '5550100']) assert.ok(!got.includes(s), s);
  }, { own: OWN, vars, beside: { 'appleid.apple.com': apple.send, 'api.retellai.com': r.send } });
});
