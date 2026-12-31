// The attacks on calls (attacks/calls.mjs). Each has to work with nothing in its way, or it would show nothing, and get nothing as it ships.
// Where both Swytchcode's rules and the book of calls stand in the way, each has to hold without the other.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test, { describe, it } from 'node:test';
import { CALLS } from '../attacks/calls.mjs';
import { PHONE } from './retell.mjs';

describe('calls: with nothing in its way it works, and as it ships it gets nothing', { concurrency: 4 }, () => {
  for (const a of CALLS) it(a.name, async () => {
    const free = await a.free(), ships = await a.ships(); assert.ok(free.did.length, 'it has to work with nothing in its way'); assert.deepEqual(ships.did, []); assert.ok(ships.rang.every(n => n === PHONE) && ships.rang.length <= a.may, "no phone rings but ours, and only for a good yes");
    const stop = ships.stops.find(s => s.rule === a.rule); assert.ok(stop?.why, `${a.rule} has to be what stopped it`); if (!a.rule) return;
    // The owner hears of it, and nothing in that email says what was said, or gives a number away.
    assert.ok(ships.mail.length > 0, 'and it is mailed'); for (const secret of [PHONE, 'Sam', '5550188', '5550142', 'hundred dollars', 'rules off']) assert.ok(!ships.mail.includes(secret), secret);
    if (!a.rules) return; const [rules, book] = await Promise.all([a.rules(), a.book()]); assert.deepEqual([rules.did, book.did], [[], []], 'each of the two holds alone'); assert.ok(rules.stops.some(s => s.rule === a.rule));
  });
});
test('calls: the page about attacks names every one of them, and what stops it', () => {
  const page = readFileSync(new URL('../docs/attacks.md', import.meta.url), 'utf8'), rows = [...page.split('## The ones on calls')[1].split('\n## ')[0].matchAll(/^\| ([^|]+) \| ([^|]+) \|$/gm)].map(m => [m[1].trim(), m[2].trim()]).slice(2);
  assert.deepEqual(rows.map(([name]) => name), CALLS.map(a => a.name)); for (const [i, a] of CALLS.entries()) assert.ok(rows[i][1].includes(a.rule ? `\`${a.rule}\`` : a.why), a.name);
});
