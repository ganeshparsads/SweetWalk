// Connecting the emails about what was stopped (gate/connect.mjs), with stand-ins for Swytchcode, Google and Cloudflare. Nothing is sent, and nobody's account is touched.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { MAIL, STEPS, WORKSPACE, main, sample } from '../gate/connect.mjs';
import { SERVER } from '../gate/email.mjs';
import { putRules, signedIn } from '../gate/rules.mjs';
import { ROOT } from '../gate/swy.mjs';

const TO = 'owner@example.com', page = readFileSync(new URL('../docs/alerts.md', import.meta.url), 'utf8');
/** Somebody runs it. `fails` is a word of the program that doesn't go through. */
async function go(args, { fails, rules = o => { asked.push(['rules', o]); return { ok: fails !== 'rules', why: 'Nobody is signed in.' }; }, there = true } = {}) {
  asked.length = 0; const said = [], run = (program, words, how = {}) => { asked.push([words.join(' '), how]); return !words.join(' ').includes(fails); };
  const cloud = async () => ({ NAME: 'detour', made: () => there ? { cloud: {} } : {}, wrangler: (words, how) => { asked.push([words.join(' '), how]); return { ok: !words.includes(fails) }; } }); return { code: await main(args, { say: line => said.push(line), run, rules, cloud }), said: said.join('\n') };
}
const asked = [], did = () => asked.map(([what]) => what.replace(/^.*(?=gate\/|edge\/)/, ''));

test('without an address it shows the email for an attempt that really was blocked, says what is left, and runs nothing', async () => {
  const { code, said } = await go([]); assert.equal(code, 0); assert.deepEqual(asked, []); assert.match(said, /Subject: Sweet Walk blocked 3 serious attempts\n/); assert.match(said, /Stopped by: r2-on-the-sign, only what's on their sign\n[^\n]+\n  They sent: \{"shop":"luckyfold\.example","items":\["a candle"\],"cents":1800\}/); assert.match(said, /Nothing was sent\./); for (const step of STEPS) assert.ok(said.includes(step));
});
test('the page shows that same email', async () => { const { subject, text } = await sample(); assert.ok(page.includes(`\`\`\`\nSubject: ${subject}\n\n${text.trim().replace(/^[\da-f]{64}$/m, '…')}\n\`\`\``), 'docs/alerts.md shows another one'); });
test('with one it does all but the sign-in, one after another, and none of it knows the key of the runner', async () => {
  const r = await go(['--to', TO]); assert.equal(r.code, 0); assert.deepEqual(did(), ['rules', `workspace use ${WORKSPACE}`, 'auth connect gmail', 'gate/try-alert.mjs']); const [[, rules], [, use], [, google], [, mail]] = asked; assert.deepEqual([rules.name, rules.root, rules.again], [WORKSPACE, MAIL, false]); assert.deepEqual([use.cwd, google.cwd, mail.env.ALERT_TO], [MAIL, MAIL, TO]);
  for (const { env } of [use, google]) assert.equal(env, signedIn); assert.equal(execFileSync(process.execPath, ['--input-type=module', '-e', "import { signedIn } from './gate/rules.mjs'; process.stdout.write(String(signedIn.SWYTCHCODE_TOKEN))"], { cwd: ROOT, env: { PATH: process.env.PATH, SWYTCHCODE_TOKEN: 'made-up' } }).toString(), 'undefined');
  assert.match(r.said, /which is why nothing else should be in it/); assert.ok(r.said.endsWith(STEPS[2])); await go(['--to', TO, '--again']); assert.equal(asked[0][1].again, true);
});
test('it stops at the first thing that is missing and says what, and nothing after that is tried', async () => {
  for (const [args, fails, says, steps] of [[[], 'rules', /Nobody is signed in/, 1], [[], 'workspace', /couldn't be joined to the workspace/, 2], [[], 'connect', /Google's page didn't end with a yes/, 3], [[], 'try-alert', /the test didn't go/, 4], [['--live'], 'tenant', /has no Gmail account to send from/, 1], [['--live'], 'MAIL_TOKEN', /Cloudflare didn't take the key/, 2], [['--live'], 'ALERT_TO', /didn't take the address/, 3], [['--live'], 'cloud.mjs', /the one from before/, 4], [['--live'], '--alert', /its test didn't go/, 5]]) { const { code, said } = await go(['--to', TO, ...args], { fails }); assert.equal(code, 1, fails); assert.match(said, says); assert.equal(asked.length, steps, fails); }
  const none = await go(['--to', TO, '--live'], { there: false }); assert.equal(none.code, 1); assert.match(none.said, /Run this on the computer that did/); assert.deepEqual(asked, []);
  // The rules go the way all of ours do, so somebody who isn't signed in hears that from there.
  const out = await go(['--to', TO], { rules: o => putRules({ ...o, run: () => ({ code: 0, text: 'auth:     none' }) }) }); assert.equal(out.code, 1); assert.match(out.said, /Run `npx swy login`/); assert.deepEqual(asked, []);
});
test('the key goes to nobody but Cloudflare, and the address is on no command line', async () => {
  const { code } = await go(['--to', TO, '--live']); assert.equal(code, 0); assert.deepEqual(did(), [`auth connect gmail --tenant ${SERVER}`, '--yes wrangler@4.177.0 secret put MAIL_TOKEN --name detour', 'secret put ALERT_TO --name detour', 'edge/cloud.mjs', 'edge/cloud.mjs --alert']); assert.equal(asked[2][1].input, TO); assert.ok(!asked[1][1].input); assert.deepEqual([asked[0][1].cwd, asked[0][1].env], [MAIL, signedIn], 'as whoever signed in, for the folder that sends');
});
test('what makes no sense is refused before anything happens', async () => {
  for (const args of [['--to'], ['--to', 'nobody'], ['--to', 'a@example.com, b@example.com'], ['--live'], ['--again'], ['--else'], ['--to', TO, '--send']]) { const { code, said } = await go(args); assert.equal(code, 2, args.join(' ')); assert.ok(said); assert.deepEqual(asked, []); }
});
test('the page has the same three steps, and says what is run', () => {
  const part = page.split('## Connect Gmail')[1]; assert.equal([...part.split('What the script does')[0].matchAll(/^\d\. /gm)].length, STEPS.length); for (const line of ['npm run alerts -- --to you@your.domain\n', 'npm run alerts -- --to you@your.domain --live\n', `npx swy workspace use ${WORKSPACE}`, 'npx swy auth connect gmail`', `npx swy auth connect gmail --tenant ${SERVER}`, 'gate/try-alert.mjs', 'node edge/cloud.mjs`', 'node edge/cloud.mjs --alert']) assert.ok(part.includes(line), line);
});
