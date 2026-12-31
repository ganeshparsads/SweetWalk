// The offline tester stands in for Swytchcode in every other test. Here it has to decide what the real one decided.
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { test } from 'node:test';
import { differences, keep, stillAsked, unheard } from './heard.mjs';
import { CALLS, NEW, SCENES } from './scenes.mjs';

const file = new URL('fixtures/heard.json', import.meta.url), kept = existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : null;
const names = Object.keys(SCENES);

test('everything a trip asks is heard, and one decision the other way is noticed, or one thing not hidden', async () => {
  let calls; const kinds = {};
  for (const name of names.toReversed()) {
    const heard = []; await SCENES[name](false, heard); calls = keep(heard); kinds[name.split(',')[0]] = calls;
    assert.ok(calls.some(c => c.code === 0) && calls.some(c => c.code === 6), 'some went out and some were stopped');
    assert.deepEqual(await differences(calls), []);
  }
  const all = Object.values(kinds).flat(); assert.equal(all.filter(c => c.code === 0).length, CALLS, "what the trips take of the month's calls"); assert.deepEqual(unheard(all), [], 'every action is in one of them'); assert.ok(all.every(stillAsked));
  calls = kinds['all of it at once']; const last = calls.findLastIndex(c => c.tool === 'detour.order.place' && c.code === 0), other = structuredClone(calls);
  Object.assign(other[last], { code: 6, errors: [{ error: 'blocked by policy "r3-week-cap": Enough for this week', category: 'policy_error' }] });
  assert.deepEqual(await differences(other), [`${last + 1}. detour.order.place: really stopped by r3-week-cap, offline goes out`]);
  const page = calls.findIndex(c => c.sent), open = structuredClone(calls); assert.ok(page >= 0, 'something was hidden'); open[page].data = open[page].sent;
  assert.deepEqual(await differences(open), [`${page + 1}. detour.page.read: something else is seen offline`]);
});

test('of an answer, only the decision and what the shop said are kept', () => {
  const [ok, no] = keep([
    { tool: 't', body: { a: 1 }, at: 1000, code: 0, out: JSON.stringify({ status_code: 200, data: { fine: true }, account: 'someone@example.com', request_id: 'abc-123' }), err: 'Signed in as someone@example.com' },
    { tool: 't', body: { a: 2 }, at: 1500, code: 6, out: 'token abc-123', err: `Signed in as someone@example.com\n${JSON.stringify({ error: 'blocked by policy "r2": Only dumplings', category: 'policy_error', token: 'abc-123' })}` },
  ]);
  assert.deepEqual(ok, { tool: 't', body: { a: 1 }, at: 0, code: 0, status_code: 200, data: { fine: true }, also: ['account', 'request_id'] });
  assert.deepEqual(no, { tool: 't', body: { a: 2 }, at: 500, code: 6, errors: [{ error: 'blocked by policy "r2": Only dumplings', category: 'policy_error' }], also: ['token'] });
});

for (const name of names) test(`what really happened: ${name}`, { skip: (!kept || name === NEW.name && !kept.trips[name]) && 'nobody has run npm run test:live yet, or not since this one is there' }, async () => {
  const calls = kept.trips[name]; assert.ok(calls?.length, 'this trip was run for real'); const same = calls.filter(stillAsked); assert.ok(same.length > 4);
  assert.deepEqual(await differences(same), []);
  const text = JSON.stringify(calls); assert.ok(!text.includes(homedir()) && !/[\w.+-]+@(?![\w.-]+\.example\b)[\w-]+\.\w+/.test(text), 'nothing about whoever ran it');
});
/** Our own rules decide about these and the real Swytchcode hasn't been asked yet. Once it has, this has to be empty again. */
const NOT_YET = ['detour.permit.check'];
// Not a failure: it takes somebody who is signed in. Until then the rules about a yes have only been held to Swytchcode's own tester here.
test('the real Swytchcode has been heard deciding about every action', { skip: !kept && 'nobody has run npm run test:live yet' }, () => assert.deepEqual(unheard(Object.values(kept.trips).flat()).sort(), [...NOT_YET, ...kept.trips[NEW.name] ? [] : NEW.tools].sort(), 'npm run test:live hears them'));
