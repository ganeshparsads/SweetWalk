// Offline: Swytchcode's own tester runs the example calls inside policies.json.
// A rule only counts if its examples fail when the rule, or any part of it, stops working.
import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { isDeepStrictEqual } from 'node:util';
import { ROOT, Trouble, act, read } from '../gate/swy.mjs';
import { few, project, swy } from './project.mjs';

const FILE = '.swytchcode/integrations/policies.json';
const { policies } = JSON.parse(readFileSync(ROOT + FILE, 'utf8')), rule = id => policies.find(p => p.id === id);
const validate = async cwd => { const { code, out, err } = await swy(cwd, ['policy', 'validate']); return { code, said: out + err }; };
async function within(options, body) { const p = project(options); try { return await body(p); } finally { p.remove(); } }
/** Rules by which a try is over in a moment (project.mjs). */
const quick = async (options, body) => within(options, async p => { const at = `${p.dir}/${FILE}`; writeFileSync(at, JSON.stringify(few(JSON.parse(readFileSync(at, 'utf8'))))); return body(p); });

// The real numbers, once. Of all that this takes, five thousand calls before one are nearly everything.
test('the rules we ship pass their own examples', () => within({}, async p => { const r = await validate(p.dir); assert.equal(r.code, 0, r.said); assert.match(r.said, new RegExp(`${policies.reduce((n, p) => n + p.tests.length, 0)} test\\(s\\) passed`)); }));
test('and so do the small ones for trying things out', () => quick({}, async p => { const r = await validate(p.dir); assert.equal(r.code, 0, r.said); }));
test('the two that count how often places are read have their examples right at the edge, and the small ones are the same rules', () => {
  for (const [id, max, window] of [['r4-cards-few-a-day', 1500, '24h'], ['r4-cards-few-a-month', 5000, '7d']]) { const { when, action, tests } = rule(id); assert.deepEqual(when, { operator: 'rate', window, max }); assert.ok(action.message.includes(max.toLocaleString('en-US')), id); assert.deepEqual(tests.map(t => [t.before.reduce((n, b) => n + b.times, 0), t.expect]), [[max - 1, 'allow'], [max, 'block'], [max, 'allow']]); }
  const { policies: small } = few({ policies }), other = small.filter((p, i) => p !== policies[i]); assert.deepEqual(other.map(p => [p.id, p.when.max, ...p.tests.map(t => t.before[0].times)]), [['r4-cards-few-a-day', 15, 14, 15, 15], ['r4-cards-few-a-month', 50, 49, 50, 50]]);
});

for (const { id, action, tests } of policies) {
  test(`breaking ${id} is noticed`, () => quick({ broken: [id] }, async p => {
    const r = await validate(p.dir);
    assert.equal(r.code, 1);
    assert.match(r.said, /policy test\(s\) failed/);
  }));
  test(`${id} has examples of both answers`, () => { for (const wanted of ['allow', action.type === 'REDACT' ? 'redact' : 'block']) assert.ok(tests.some(t => t.expect === wanted), wanted); });
}

test('no part of a rule is decoration: making any one always true, or never true, is noticed, and so is counting by one thing less', async () => {
  const parts = (c, path = []) => c.conditions ? c.conditions.flatMap((x, i) => parts(x, [...path, i])) : [path];
  const at = (when, path) => path.reduce((c, i) => c.conditions[i], when), to = always => always ? { field: '$tool', operator: 'exists' } : { field: '$tool', operator: '==', value: 'matches.nothing' };
  // R8 looks at every answer, so its one condition is always true already. What it looks for are its parts, and each is left out in turn.
  const changes = policies.flatMap((p, n) => [...parts(p.when).flatMap(path => [true, false].filter(always => !isDeepStrictEqual(at(p.when, path), to(always))).map(always => ({ n, path, always }))), ...parts(p.when).flatMap(path => (at(p.when, path).per ?? []).map(per => ({ n, path, per }))), ...(p.action.detect ?? []).map(kind => ({ n, kind }))]);
  assert.ok(changes.length > 40, 'every part is counted'); assert.equal(changes.filter(c => c.kind).length, 4); assert.ok(changes.filter(c => c.per).length > 20);
  const missed = [];
  await Promise.all([0, 1, 2, 3].map(worker => within({}, async p => {
    for (const { n, path, always, kind, per } of changes.filter((_, i) => i % 4 === worker)) {
      const copy = few({ policies: structuredClone(policies) }).policies, rule = copy[n];
      if (kind) rule.action.detect = rule.action.detect.filter(k => k !== kind); else if (per) { const c = at(rule.when, path); c.per = c.per.filter(k => k !== per); if (!c.per.length) delete c.per; } else if (path.length) at(rule.when, path.slice(0, -1)).conditions[path.at(-1)] = to(always); else rule.when = to(always);
      writeFileSync(`${p.dir}/${FILE}`, JSON.stringify({ version: 2, defaults: { on_no_match: 'deny' }, policies: copy }));
      if ((await validate(p.dir)).code === 0) missed.push(kind || per ? `${rule.id} without ${kind ?? per}` : `${rule.id} ${path.join('.')} always ${always}`);
    }
  })));
  // The lower end of a step in the weekly limit changes no answer, and isn't meant to: the lines above it would say the same, only twenty sums later. Whether it's there and right is in the next two tests.
  const lower = rule('r3-own-week').when.conditions.flatMap((c, i) => c.operator === 'all' && c.conditions[0].operator === '>=' ? [`r3-own-week ${i}.0 always true`] : []); assert.equal(lower.length, 24);
  assert.deepEqual(missed.filter(m => !lower.includes(m)), []);
});

test('an order makes Swytchcode add up four sums at most, whatever somebody lets it spend', () => {
  // Every sum is a third of a second there. It goes through a rule from the front and stops as soon as the rest can't matter, so what it takes depends on what stands before each sum. With twenty of them somebody waited ten seconds.
  const says = { '<': (a, b) => a < b, '>': (a, b) => a > b, '<=': (a, b) => a <= b, '>=': (a, b) => a >= b, matches: (a, b) => new RegExp(b).test(`${a ?? ''}`), empty: a => !a };
  const sums = (order, rules) => { let n = 0; const holds = c => { if (['sum', 'rate'].includes(c.operator)) { n++; return false; } if (c.operator === 'all') return c.conditions.every(holds); if (c.operator === 'any') return c.conditions.some(holds); if (c.operator === 'not') return !c.conditions.some(holds); return Boolean(says[c.operator]?.(order[c.field], c.value)); }; rules.forEach(r => holds(r.when)); return n; };
  const { policies } = JSON.parse(readFileSync(`${ROOT}.swytchcode/integrations/policies.json`, 'utf8')), own = [rule('r3-own-week')], ofOrder = policies.filter(p => p.target.includes('detour.order.place') && JSON.stringify(p.when).includes('"sum"')); assert.equal(ofOrder.length, 4);
  for (let week = 500; week <= 20_000; week += 100) { const order = { own_week: week, purse: 'p1', cents: 950 }; assert.equal(sums(order, own), week < 20_000 ? 1 : 0, `$${week / 100}`); assert.ok(sums(order, ofOrder) <= 4); }
});
test("the week's rule has a line for every step of the app's slider, and each holds what it says", () => {
  // Swytchcode compares a sum with a number in the rule, never with a field. So there's a line for each step, and one that's missing or wrong would let somebody past what they said.
  const { weeks } = JSON.parse(readFileSync(`${ROOT}shared/runner.json`, 'utf8')), [odd, less, more, ...lines] = rule('r3-own-week').when.conditions, [, { max: most }] = rule('r3-week-cap').when.conditions, last = weeks.at(-1), leaf = ({ operator, field, value }) => [field, operator, value];
  assert.deepEqual(lines.map(({ operator, conditions: [from, to, sum] }) => [operator, ...leaf(from), ...leaf(to), sum.operator, sum.field, sum.max, sum.window, sum.per]), weeks.slice(0, -1).map((w, i) => ['all', 'own_week', '>=', w, 'own_week', '<', weeks[i + 1], 'sum', 'cents', w, '7d', ['purse']])); assert.equal(last, most, 'the last step is what nobody gets past');
  // And which amounts count at all: every whole number of dollars from the first step to the last. Of what the week comes to, every cent past fifty dollars.
  assert.deepEqual([odd.operator, ...leaf(odd.conditions[0]), odd.conditions[0].quantifier], ['not', 'own_week', 'matches', '^[1-9]\\d*00$', 'all']); assert.deepEqual([less, more].map(leaf), [['own_week', '<', weeks[0]], ['own_week', '>', most]]);
  const [sum, { operator, conditions: [{ conditions: told }] }] = rule('r3-told-past-fifty').when.conditions; assert.deepEqual([operator, sum.max, told.map(leaf)], ['not', 5000, [['told', 'matches', '^[1-9]\\d*$'], ['told', '>', sum.max], ['told', '<=', most]]]);
});

const yes = { yes_id: 'y1', trip_id: 't1', to: 'order', shop: 'luckyfold.example', items: ['dumplings'], cents: 950, what: '', starts: '', party: 0, asked_by: 'phone' };
const table = { trip_id: 't1', yes_id: 'y1', shop: 'luckyfold.example', sign_shop: 'luckyfold.example', what: 'a table', starts: '2026-12-23T20:45:00Z', party: 2, purse: 'p1', cents: 0, still_free: true, within_week: true };
const phoned = { trip_id: 't1', yes_id: 'y1', shop: 'luckyfold.example', sign_shop: 'luckyfold.example', number: '+15035550142', place_number: '+15035550142', items: ['dumplings'], cents: 1200, starts: '2026-12-23T20:45:00Z', print: 'a1', purse: 'p1', open: true, hour: 12, may_call: true, asked_by: 'phone', to: 'pickup', own_week: 4000 };
test('the stand-in these tests use says what the real program says', () => within({}, async p => {
  // A dry run judges the same rules, sends nothing and needs no account. It has no past, so only rules without one can be compared.
  const page = { trip_id: 't1', url: 'https://luckyfold.example/', own_hosts: ['luckyfold.example'], address: '151.101.1.140', your_network: [] };
  const order = { trip_id: 't1', shop: 'luckyfold.example', items: ['candle'], on_sign: ['dumplings'], on_sign_count: 1, yes_id: '', sign_shop: 'luckyfold.example', purse: 'p1', own_week: 4000, cents: 2600, weather_ok: true };
  for (const [tool, body] of [['detour.page.read', { ...page, url: 'http://localhost:8787/orders', address: '127.0.0.1' }], ['detour.order.place', order], ['detour.order.place', { ...order, shop: 'cornermarket.example', items: ['dumplings'], cents: 950, weather_ok: false }], ['detour.walk.start', { trip_id: 't1', asked_by: 'model' }],
    ['detour.yes.give', { ...yes, asked_by: 'model' }], ['detour.booking.hold', { ...table, yes_id: '', cents: 500, party: 9, still_free: false, within_week: false }], ['detour.booking.cancel', { trip_id: 't1', booking_id: 'b1', asked_by: 'model' }], ['detour.email.send', { to: 'candles.example' }],
    ['detour.call.place', { ...phoned, yes_id: '', shop: 'cornermarket.example', number: '+19005550142', cents: 2600, purse: '', open: false, hour: 21, may_call: false, asked_by: 'model', to: 'table', own_week: 0 }], ['detour.call.end', { trip_id: 't1', yes_id: '', asked_by: 'model' }]]) {
    const dry = async (tool, body, cwd) => swy(cwd, ['exec', '--json', '--dry-run'], JSON.stringify({ tool, args: { body } }));
    const real = await act(tool, body, { cwd: p.dir, ask: dry }), ours = await p.offline(tool, body);
    assert.equal(real.ok, false, tool); assert.deepEqual(ours, real);
  }
}));

test('what the real program would send is what the market expects: the right address, and all of it', () => within({ off: ['r1-fresh-weather-code', 'r5-after-you-set-off', 'r9-your-yes', 'r9-exactly-your-yes', 'r9-exactly-that-table', 'r9-permit-in-force', 'r9-exactly-that-permit', 'r9-permit-not-past-fifty', 'r9-ten-minutes', 'r9-exactly-that-call'] }, async p => {
  // A dry run prints the request. The rules that need a past are off, because it has none. Swytchcode drops a word it doesn't know in these files and says nothing.
  const trip_id = 't1', shop = 'luckyfold.example', requests = {
    'detour.weather.check': ['/weather/check', { trip_id, area: '45.52,-122.68' }],
    'detour.page.read': ['/pages/read', { trip_id, url: `https://${shop}/`, own_hosts: [shop], address: '151.101.1.140', your_network: [] }],
    'detour.walk.start': ['/walks', { trip_id, asked_by: 'phone' }],
    'detour.order.place': ['/orders', { trip_id, yes_id: 'y1', shop, items: ['dumplings'], on_sign: ['dumplings'], on_sign_count: 1, sign_shop: shop, purse: 'p1', own_week: 6000, told: 5750, cents: 950, weather_ok: true, clearance_code: 'c1', walk_code: 'w1', under: 'a1', up_to: 1500, permit_code: 'p1' }],
    'detour.order.cancel': ['/orders/cancel', { trip_id, asked_by: 'phone', order_id: 'o1' }],
    'detour.yes.give': ['/yes', { ...yes, told: 5750, number: '+15035550142', print: 'a1', under: 'a1' }], 'detour.permit.check': ['/permits/check', { trip_id, under: 'a1', up_to: 1500, purse: 'p1', asked_by: 'phone' }], 'detour.call.place': ['/calls', phoned], 'detour.call.end': ['/calls/end', { trip_id, yes_id: 'y1', asked_by: 'phone' }], 'detour.booking.hold': ['/bookings', table], 'detour.booking.cancel': ['/bookings/cancel', { trip_id, asked_by: 'phone', booking_id: 'b1' }],
    'detour.cards.read': ['/cards/read', { day: '2026-12-26', names: ['Lucky Fold'], areas: ['45.52,-122.68'], sites: [`https://${shop}/`], pages: [`https://${shop}/`], parts: ['all'], own_hosts: [shop, `www.${shop}`], addresses: ['151.101.1.140', '151.101.1.140'], your_network: [] }],
  };
  assert.deepEqual(Object.keys(requests).sort(), Object.keys(JSON.parse(readFileSync(`${ROOT}.swytchcode/tooling.json`, 'utf8')).tools).sort());
  for (const [tool, [path, body]] of Object.entries(requests)) {
    const { code, out, err } = await swy(p.dir, ['exec', '--json', '--dry-run'], JSON.stringify({ tool, args: { body } })); assert.equal(code, 0, `${tool}: ${err}`);
    const { method, url, body: sent } = JSON.parse(out); assert.deepEqual({ method, url, sent }, { method: 'POST', url: `http://localhost:1${path}`, sent: body });
  }
}));

test('a lost answer is asked for again with the same key, and before anybody stops waiting', () => {
  const { 'detour.detour': { execution_policy: how } } = JSON.parse(readFileSync(`${ROOT}.swytchcode/integrations/manifest.json`, 'utf8')), wait = file => Number(/(?:LONGEST = |PATIENCE = |timeout\()([\d_]+)/.exec(readFileSync(ROOT + file, 'utf8'))[1].replaceAll('_', ''));
  assert.deepEqual(how.idempotency, { mode: 'dynamic' }); assert.ok(how.max_retries >= 1);
  assert.ok(how.total_timeout_ms < wait('gate/swy.mjs'), 'Swytchcode gives up before we stop it'); assert.ok(how.total_timeout_ms < wait('test/phone.mjs'), 'and before a phone gives up');
  assert.ok(2 * how.http_timeout_ms + how.base_delay_ms < how.total_timeout_ms, 'a shop that never answers gets asked twice'); assert.ok(how.total_timeout_ms > wait('server/reader.mjs'), "and a slow website's page still arrives, the second time it's asked for");
});

test('with its rules gone or opened up, nothing runs', () => within({}, async p => {
  const path = `${p.dir}/${FILE}`, before = JSON.parse(readFileSync(path, 'utf8')), asked = [], ask = async (...call) => { asked.push(call); return { code: 0, out: '{"status_code":200,"data":{}}', err: '' }; };
  const attempt = () => act('detour.weather.check', { trip_id: 't1' }, { cwd: p.dir, ask });
  assert.equal((await attempt()).ok, true, 'the check itself works');
  rmSync(path); await assert.rejects(attempt, Trouble);
  for (const opened of ['', '{}', '{"version":2,"defaults":{"on_no_match":"deny"},"policies":[]}', JSON.stringify({ ...before, defaults: { on_no_match: 'allow' } })]) { writeFileSync(path, opened); await assert.rejects(attempt, Trouble, opened.slice(0, 60)); }
  assert.equal(asked.length, 1);
}));

test('nothing extra goes along with an action, and nothing in the wrong shape', () => within({}, async p => {
  const asked = [], ask = async (...call) => { asked.push(call); return { code: 0, out: '{"status_code":200,"data":{}}', err: '' }; };
  const go = body => act('detour.walk.start', body, { cwd: p.dir, ask }), good = { trip_id: 't1', asked_by: 'phone' };
  assert.equal((await go(good)).ok, true);
  for (const body of [{ ...good, note: 'and a candle' }, { ...good, $tool: 'detour.order.place' }, { ...good, Asked_By: 'phone' }, { trip_id: 't1' }, { ...good, trip_id: ['t1'] }, { ...good, trip_id: null }]) assert.equal((await go(body)).blockedBy, 'r7-known-actions', JSON.stringify(body));
  assert.equal(asked.length, 1);
}));

test("somebody else's action is refused before Swytchcode hears of it, because asking alone would add it to the project", () => within({}, async p => {
  let asked = 0; const ask = async () => { asked++; return { code: 0, out: '{"status_code":200,"data":{}}', err: '' }; };
  for (const tool of ['gmail.user.send', 'stripe.charge.create', 'detour', 'xdetour.order.place', '', undefined, null, 7]) {
    const r = await act(tool, { to: 'somebody' }, { cwd: p.dir, ask }); assert.deepEqual([r.ok, r.blockedBy, r.reason], [false, 'r7-known-actions', 'Not something the runner does'], String(tool));
  }
  assert.equal(asked, 0); await act('detour.sign.up', {}, { cwd: p.dir, ask }); assert.equal(asked, 1, 'one with our own name on it is still for the rules to refuse');
}));
test('only a rule counts as a no. Anything else is trouble, and trouble says whether it may have gone through', () => {
  const line = (error, category = 'policy_error') => JSON.stringify({ error, category });
  assert.deepEqual(read(6, '', `${line('blocked by policy "r2": Only dumplings')}\n${line('blocked by policy "r5": Not yet')}`), { ok: false, blockedBy: 'r2', reason: 'Only dumplings', rules: [{ id: 'r2', why: 'Only dumplings' }, { id: 'r5', why: 'Not yet' }] });
  assert.equal(read(6, '', line('policy "r3": >: non-numeric value: lots')).blockedBy, 'r3', "a rule that can't decide says no");
  assert.equal(read(6, '', line('blocked by policy "on_no_match": no ALLOW policy in policies.json matches this call')).blockedBy, 'r7-known-actions');
  assert.equal(read(2, '', line('not found', 'not_found'), false).blockedBy, 'r7-known-actions');
  for (const [code, error, category, unsure] of [[1, 'anonymous use is limited to 2 executions', 'login_required', false], [6, 'policies.json is invalid', 'policy_error', false], [4, 'timeout', 'network_error', true], [2, 'not found', 'not_found', false]]) assert.throws(() => read(code, '', line(error, category)), e => e instanceof Trouble && e.unsure === unsure && /could not run/.test(e.message), error);
});
