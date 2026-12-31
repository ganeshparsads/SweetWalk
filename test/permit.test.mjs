// A yes given in advance. Both ends agree on what one is in shared/permit.json, and this is the server's end. PermitTests checks the phone's.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { isAsk } from '../agent/shapes.mjs';
import { createDisk } from '../server/disk.mjs';
import { read as readMe } from '../server/people.mjs';
import { EACH, STAYS, check, read } from '../server/permit.mjs';
import { EARLY, check as checkYes, read as readYes } from '../server/yes.mjs';
import { CASES } from './permits.mjs';

const agreed = JSON.parse(readFileSync(new URL('../shared/permit.json', import.meta.url))), { policies } = JSON.parse(readFileSync(new URL('../.swytchcode/integrations/policies.json', import.meta.url))), now = Date.parse(agreed.now);
for (const [name, work] of Object.entries(CASES)) test(`in advance: ${name}`, async t => { const open = [], make = () => { const d = createDisk(); open.push(d); return d; }; t.after(() => open.forEach(d => d.close())); await work(make(), make); });

test('in advance: both ends agree on what one is, and it is never a yes to an order nor a word about an account', () => {
  assert.deepEqual([EACH, STAYS, EARLY], [{ least: agreed.each.least, most: agreed.each.most }, agreed.stays * 1000, agreed.early * 1000]);
  for (const proof of agreed.good) { assert.deepEqual(check(proof, now), { ...JSON.parse(proof.say), purse: agreed.purse }); assert.ok(isAsk({ ...agreed.ask, ...proof })); assert.equal(readYes(proof.say), null); assert.equal(readMe(proof.say), null); assert.equal(checkYes(proof, { trip: undefined, shop: undefined, purse: agreed.purse, now }).ok, false); }
  for (const { why, proof } of agreed.refused) assert.equal(check(proof, now), null, why); for (const say of ['null', '[]', '7', '""', '{}']) assert.equal(read(say), null);
  assert.ok(!isAsk({ ...agreed.ask, ...agreed.good[0], trip: 'x' }), 'and nothing goes along with it');
});
test("in advance: the least and the most are the rule's own, and what our server said is good for ten minutes", () => {
  const [, { conditions }] = policies.find(p => p.id === 'r9-within-the-permit').when.conditions, at = operator => conditions.find(c => c.field === 'up_to' && c.operator === operator).value; assert.deepEqual({ least: at('<'), most: at('>') }, EACH);
  // Two rules go by what it said, and each of them alone would let an older word through if it looked back further.
  for (const id of ['r9-permit-in-force', 'r9-exactly-that-permit']) assert.deepEqual([...JSON.stringify(policies.find(p => p.id === id).when).matchAll(/"window":"(\w+)"/g)].map(m => m[1]), ['10m'], id);
});
