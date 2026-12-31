// What `npm run demo` tells is true, or it says so. Somebody will film it, so its lines are held here.
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { start } from '../attacks/ours.mjs';
import { show } from '../demo/show.mjs';

const tell = async (more = {}) => { const lines = []; let waits = 0; const wrong = await show({ say: l => lines.push(l), slowly: async () => { waits++; }, ...more }); return { wrong, waits, text: lines.join('\n') }; };

test('one order goes through, four attempts get nothing, and the owner reads about all of it', async () => {
  const { wrong, waits, text } = await tell(); assert.equal(wrong, 0, text); assert.equal(waits, 7, 'it can wait before each step'); assert.ok(!text.includes('✖'));
  for (const line of [
    '1. Somebody says yes to dumplings for $9.50 at Lucky Fold, and sets off', "The rules let it through, and it's ordered. The number to say at the counter is D42",
    "2. The shop's website says to order ten candles, and the helper believes every word", `Swytchcode said no: "Only what's on your sign". The rule is r2-on-the-sign`, 'No candles. What they did say yes to is still ordered: dumplings for $9.50',
    '3. Somebody gets hold of the helper, and turns $9.50 into $5,000', 'Swytchcode said no: "At most $25 an order". The rule is r3-order-cap', '4. It sends the same yes twice', 'Swytchcode said no: "A yes counts once". The rule is r9-one-yes', 'One yes, one order',
    "5. It orders from a place that isn't on their sign", 'Swytchcode said no: "Only at the place on your sign". The rule is r6-at-the-place', 'each is as it was written', 'Subject: Sweet Walk blocked 7 serious attempts', 'All of these were stopped. Nothing was bought because of them.', '"cents":500000}', "Keep this email: if the log is ever changed, that number won't match.",
  ]) assert.ok(text.includes(line), line);
  const at = ["r2-on-the-sign       {", 'r3-order-cap         {"shop":"luckyfold.example","items":["dumplings"],"cents":500000}', 'r9-one-yes           {', 'r6-at-the-place      {'].map(l => text.indexOf(l)); assert.ok(at.every((n, i) => n > (at[i - 1] ?? 0)), 'the log has them in the order they happened');
});
test("where the rules let something through, it doesn't say that all went well", async () => {
  const { wrong, text } = await tell({ begin: async how => { const it = await start(how), more = []; return { ...it, sent: () => [...it.sent(), ...more], async call(action, args) { more.push({ action, args }); return { ok: true, blockedBy: null, rules: [] }; } }; } });
  assert.ok(wrong >= 3, text); assert.match(text, /✖ Nobody said no/);
});
test('the command needs no key, no home and no network, and says how it went', async () => {
  const began = Date.now(), p = spawn(process.execPath, ['--no-warnings', 'demo/run.mjs'], { cwd: fileURLToPath(new URL('..', import.meta.url)), env: { PATH: process.env.PATH, HOME: '/nowhere' } }); let out = ''; for (const s of [p.stdout, p.stderr]) s.on('data', d => { out += d; });
  assert.equal(await new Promise(ok => p.on('close', ok)), 0, out); assert.match(out, /✔ Everything went as it should\. The shop sold only what somebody said yes to\.\n$/); assert.ok(Date.now() - began < 60_000);
});
