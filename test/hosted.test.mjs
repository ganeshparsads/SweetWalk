// The key for Adaption on this computer, and the bill for what's asked with it. The help somebody waits for is in help.test.mjs. Nothing is sent anywhere, and no key is needed.
import assert from 'node:assert/strict';
import { chmodSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { credits } from '../agent/hosted.mjs';
import { bill, helper, records, spent } from '../model/hosted.mjs';
import { keyFrom } from '../model/key.mjs';
import { KEY, theirs } from './theirs.mjs';

const folder = t => { const at = mkdtempSync(join(tmpdir(), 'hosted-')); t.after(() => rmSync(at, { recursive: true, force: true })); return at; };
/** Adaption, and a file for what it costs. */
const set = async t => ({ ...await theirs(t, () => 'Yes.'), ledger: join(folder(t), 'credits.jsonl') });

test('the key is read from a file only its owner can read, and never repeated', t => {
  const file = join(folder(t), 'adaption-key'), put = (text, mode) => { writeFileSync(file, text); chmodSync(file, mode); };
  assert.equal(keyFrom(file, {}), undefined, 'no key is no error, because everything works without it');
  put(`${KEY}\n`, 0o600); assert.equal(keyFrom(file, {}), KEY); assert.equal(keyFrom(file, { ADAPTION_API_KEY: 'another-key-567890' }), 'another-key-567890');
  for (const mode of [0o640, 0o604, 0o644]) { put(KEY, mode); assert.throws(() => keyFrom(file, {}), e => /chmod 600/.test(e.message) && !e.message.includes(KEY)); }
  // Whatever was on the clipboard last may be in there instead, and it could be private.
  for (const wrong of ['', 'a letter to a friend', `${KEY}\n${KEY}`, 'short', `${KEY}\u0000`]) { put(wrong, 0o600); assert.throws(() => keyFrom(file, {}), e => /doesn't hold a key/.test(e.message) && (!wrong || !e.message.includes(wrong))); }
});
test('the key is never written into a log', () => {
  assert.doesNotMatch(['model/hosted.mjs', 'model/key.mjs', 'agent/hosted.mjs'].map(f => readFileSync(new URL(`../${f}`, import.meta.url), 'utf8')).join('\n'), /console\.\w+\([^)]*\bkey\b/);
});
test('the runner on this computer adds to the same bill, with a limit for each day', async t => {
  const s = await set(t), each = credits('deepseek-v4.1-flash-1017', { prompt_tokens: 1000, completion_tokens: 100 }); let at = Date.parse('2026-12-23T20:00:00Z');
  const say = helper({ key: KEY, ledger: s.ledger, send: s.send, now: () => at, caps: { day: 0.0009, all: 0.0022 } }), go = () => say(['Say yes.', 'Now?'], { most: 100, patience: 5000 });
  assert.deepEqual([await go(), await go(), await go()], ['Yes.', 'Yes.', null], 'the third would be more than a day may cost'); assert.equal(spent(s.ledger).toFixed(6), (2 * each).toFixed(6)); assert.deepEqual([...new Set(records(s.ledger).flatMap(Object.keys))], ['day', 'credits']);
  at += 86_400_000; assert.equal(bill(s.ledger).spent('2026-12-24').day, 0); assert.deepEqual([await go(), await go(), await go()], ['Yes.', 'Yes.', null], 'and the fifth more than all of it may'); at += 86_400_000; await go(); assert.equal(await go(), null);
  assert.equal(helper({ key: '', ledger: s.ledger, send: s.send }), null, 'and no key, no help');
});
