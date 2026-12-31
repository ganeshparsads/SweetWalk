// The rules made over for somebody else's agent still hold, going by Swytchcode's own tester. And made over for ours, they are ours.
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { swy } from '../gate/judge.mjs';
import { BIN, ROOT } from '../gate/swy.mjs';
import { ALONE, DIFFERS, FAMILIES, RULES } from '../policy-pack/families.mjs';
import { pack } from '../policy-pack/make.mjs';
import { few } from './project.mjs';

const read = file => JSON.parse(readFileSync(`${ROOT}${file}`, 'utf8')), agent = name => read(`policy-pack/${name}.json`), AGENTS = ['shop', 'travel', 'support'], OURS = read('.swytchcode/integrations/policies.json');

/** What Swytchcode says about each of these rules files, in a project with nothing else in it. */
async function validate(...all) {
  const cwd = mkdtempSync(join(tmpdir(), 'pack-')), said = [];
  try {
    mkdirSync(join(cwd, '.swytchcode/integrations'), { recursive: true }); writeFileSync(join(cwd, '.swytchcode/tooling.json'), JSON.stringify({ version: '2.28.5', mode: 'sandbox', editor: 'none', integrations: {}, tools: {} }));
    for (const rules of all) { writeFileSync(join(cwd, '.swytchcode/integrations/policies.json'), JSON.stringify(few(rules))); const { code, out, err } = await swy(cwd, ['policy', 'validate']); said.push({ code, said: out + err }); }
    return said;
  } finally { rmSync(cwd, { recursive: true, force: true }); }
}
/** What the page tells somebody to type in their own project, all but fetching Swytchcode, which is here already. A folder for temporary files is one of the system's to it, so it has to be told that this one is all right. */
async function typed(rules) {
  const dir = mkdtempSync(join(tmpdir(), 'pack-')), [cwd, home] = ['theirs', 'home'].map(d => join(dir, d)), [, lines] = /run this there[^]*?```\n([^]*?)```/.exec(readFileSync(`${ROOT}policy-pack/README.md`, 'utf8')), [fetches, ...rest] = lines.trim().split('\n');
  try { for (const d of [cwd, home]) mkdirSync(d); writeFileSync(join(cwd, 'policies.json'), JSON.stringify(rules)); assert.equal(fetches, `npm install --save-dev swytchcode@${read('package-lock.json').packages['node_modules/swytchcode'].version}`); return execFileSync('sh', ['-ec', rest.join('\n').replaceAll('npx swy', '"$SWY"').replace(' init ', ' init --allow-unsafe-location ')], { cwd, env: { PATH: process.env.PATH, HOME: home, SWY: BIN, SWYTCHCODE_NO_TELEMETRY: '1' }, stdio: ['ignore', 'pipe', 'pipe'] }).toString(); } finally { rmSync(dir, { recursive: true, force: true }); }
}
const examples = made => made.policies.reduce((n, p) => n + (p.tests?.length ?? 0), 0), passes = async (options, why = JSON.stringify(options)) => { const made = pack(options), [r] = await validate(made); assert.equal(r.code, 0, `${why}\n${r.said}`); assert.match(r.said, new RegExp(`valid \\(${made.policies.length} policies, ${examples(made)} test`)); return made; };

for (const name of AGENTS) test(`${name}: every rule's own examples pass, and nothing of ours is left in it`, async () => {
  const made = await passes(agent(name)), text = JSON.stringify(made); assert.ok(made.policies.length > 12);
  // A page's own words may have dumplings in them.
  assert.doesNotMatch(text.replace(/dumplings? \$9\.50[^"]*/gi, ''), /detour|weather|storm|dumpling|candle|purse|clearance|\bwalk|\btrip_id|\bsign\b|lucky ?fold|the phone\b|made-up|"cents"|total_cents|\btable\b|undefined|NaN/i);
  for (const p of made.policies) for (const wanted of p.action.type === 'REDACT' ? ['redact'] : ['allow', 'block']) assert.ok(p.tests.some(t => t.expect === wanted), `${p.id} has no example that ends with ${wanted}`);
});

for (const name of [...AGENTS, 'sweet-walk']) test(`${name}: a rule that stopped working is noticed, whichever it is`, async () => {
  const made = pack(agent(name)), broken = made.policies.filter(p => p.enabled !== false).map(p => { const copy = structuredClone(made); copy.policies.find(q => q.id === p.id).when = { field: '$tool', operator: '==', value: 'matches.nothing' }; return [p.id, copy]; });
  const said = await validate(...broken.map(([, copy]) => copy)); assert.deepEqual(broken.filter((_, i) => said[i].code === 0).map(([id]) => id), []); assert.ok(said.every(r => /policy test\(s\) failed/.test(r.said)));
});

test('with our names and amounts it says what the rules in the app say, on every one of their examples', async () => {
  const all = few(OURS).policies.filter(p => !ALONE.includes(p.id)).flatMap(p => p.tests).filter(t => ![t, ...t.before ?? []].some(x => x.tool.startsWith('detour.call.'))), [ours] = await validate(OURS); assert.equal(ours.code, 0); assert.ok(all.length > 170);
  const made = few(pack(agent('sweet-walk'))); assert.equal(made.policies.length, OURS.policies.length - ALONE.length); assert.ok(ALONE.every(id => OURS.policies.find(p => p.id === id)?.target.includes('detour.call.place')), 'and the ones that only we have are about calls'); const [word, more] = Object.keys(DIFFERS); assert.equal(more, undefined); assert.ok(DIFFERS[word].length > 80);
  // One at a time, so that each says for itself what came of it.
  const differ = async tests => { const files = tests.map(t => { const copy = structuredClone(made); for (const p of copy.policies) delete p.tests; copy.policies[0].tests = [t]; return copy; }); return (await validate(...files)).flatMap(({ code, said }, i) => { if (code !== 0) assert.match(said, /policy test\(s\) failed|could not be evaluated/, said); return code === 0 ? [] : [tests[i].name]; }); };
  const with_ = all.filter(t => JSON.stringify(t.args).includes(`"${word}"`)); assert.equal(with_.length, 8, 'and the number on the page');
  assert.deepEqual(await differ(all), with_.map(t => t.name), 'every difference comes from that one word'); assert.deepEqual(await differ(with_.map(t => JSON.parse(JSON.stringify(t).replaceAll(`"${word}"`, '"151.101.1.140"')))), [], 'and with an address in its place there is none');
});

test('how often pages may be looked up is said the way it is counted', () => {
  const made = pack(agent('sweet-walk')); for (const [id, ours] of [['r4-many-few-a-day', 'r4-cards-few-a-day'], ['r4-many-few-a-week', 'r4-cards-few-a-month']]) { const p = made.policies.find(p => p.id === id), { max } = OURS.policies.find(p => p.id === ours).when; assert.equal(p.when.max, max); for (const text of [p.description, p.action.message]) assert.ok(text.includes(`At most ${max.toLocaleString('en-US')} `), text); }
});

test('every family can be left out, and be the only one', async () => {
  const full = { ...agent('sweet-walk'), without: [], week: '100', choices: ['15', '25'] }, all = Object.keys(FAMILIES);
  const whole = await passes(full, 'all of them'); assert.equal(whole.policies.length, Object.keys(RULES).length);
  for (const f of all) {
    const without = f === 'pages' ? ['pages', 'many', 'private'] : f === 'yes' ? ['yes', 'advance'] : [f], made = await passes({ ...full, without }, `without ${f}`); assert.equal(made.policies.length < whole.policies.length, f !== 'cancel', f);   // that one has a rule together with yes and go
       const bare = m => JSON.stringify(m.policies.map(({ tests, ...p }) => p)); assert.notEqual(bare(made), bare(whole), f);
    if (f === 'told') assert.ok(bare(whole).includes('"told"') && !bare(made).includes('"told"'), 'nobody is asked for a field that they left out');
    if (f === 'advance') assert.ok(bare(whole).includes('"under"') && !bare(made).includes('"under"'), 'nor for this one');
    if (!FAMILIES[f].always) await passes({ ...full, with: f === 'many' || f === 'private' ? ['pages', f] : f === 'advance' ? ['yes', f] : f }, `only ${f}`);
  }
});

test('other amounts are in the rules, in the words and in the examples', async () => {
  for (const amounts of [{ each: '5', day: '6', ask: '1', week: '7', tell: '5.50', everyone: '7', choices: ['3', '4.50'], reads: '2' }, { each: '1999.99', day: '2500', ask: '20', week: '60000', tell: '30000', everyone: '900000', choices: '100,59999.99', reads: '250' }]) {
    const made = await passes({ ...agent('travel'), with: [...agent('travel').with, 'told', 'advance'], permit: 'limits.check', without: [], ...amounts }), of = id => made.policies.find(p => p.id === id), dollars = n => `$${n}`;
    assert.equal(of('r3-order-cap').action.message, `At most ${dollars(amounts.each)} an order`); assert.ok(of('r3-week-cap').description.includes(dollars(amounts.week))); assert.ok(of('m2-daily-cap').action.message.includes(dollars(amounts.day))); assert.ok(of('r3-week-everyone').description.includes(dollars(amounts.everyone)));
    const steps = [...String(amounts.choices).split(','), amounts.week].map(n => Math.round(n * 100)), [odd, less, more, ...lines] = of('r3-own-week').when.conditions; assert.deepEqual([less.value, more.value, ...lines.flatMap(c => [c.conditions[0].value, c.conditions[1].max])], [steps[0], steps.at(-1), ...steps.slice(0, -1).flatMap((max, i) => [steps[i + 1], max])]); assert.ok(steps.every(c => new RegExp(odd.conditions[0].value).test(c >= 1e6 ? c.toExponential().replace(/\+(\d)$/, '+0$1') : c)), 'and each of them can be said');
    assert.ok(of('r3-told-first').description.includes(dollars(amounts.tell))); assert.equal(of('r3-told-first').when.conditions[0].max, Math.round(amounts.tell * 100)); assert.equal(of('r4-few-pages').when.max, +amounts.reads); assert.ok(of('r9-within-the-permit').description.includes(`never more than ${dollars(amounts.each)}`)); assert.ok(JSON.stringify(of('r9-within-the-permit').when).includes(`"value":${Math.round(amounts.each * 100)}}`));
  }
});

test('what makes no sense is refused, with a reason', () => {
  const shop = agent('shop');
  for (const [bad, why] of [[{ each: '0' }, /dollars/], [{ each: '4' }, /\$5 or more/], [{ day: '100' }, /more than --each/], [{ ask: '100' }, /less than --each/], [{ week: '200' }, /more than --day/], [{ everyone: '399' }, /at least --week/], [{ who: 'amount' }, /name of its own/], [{ order: 'a b"' }, /name of its own/], [{ with: 'candles' }, /no family "candles"/], [{ yes: undefined }, /yes needs --yes/], [{ order: undefined }, /needs --order/], [{ with: ['private'] }, /needs --hide/], [{ hide: 'payments.charge' }, /--hide is for/], [{ with: 'many', many: 'a.b' }, /goes with pages/], [{ wiht: 'yes' }, /no --wiht/], [{ things: 'one' }, /three each/], [{ person: 'agent' }, /not agent/], [{ with: 'own', choices: '25,25' }, /go up/], [{ with: 'told', tell: '400' }, /less than --week/], [{ with: 'told', tell: '99' }, /at least --each/]]) assert.throws(() => pack({ ...shop, ...bad }), why, JSON.stringify(bad));
  const { status, stdout, stderr } = spawnSync(process.execPath, [`${ROOT}policy-pack/make.mjs`, '--for', `${ROOT}policy-pack/shop.json`, '--week', '10'], { encoding: 'utf8' }); assert.deepEqual([status, stdout], [1, '']); assert.match(stderr, /^--week must be more than --day/);
});

test('what the page tells somebody to type works in a project with nothing in it, and a rule that lets too much through is noticed there', async () => {
  const made = pack(agent('shop')), said = `policies.json is valid (${made.policies.length} policies, ${examples(made)} test(s) passed)`; assert.ok((await typed(made)).includes(said)); assert.ok(readFileSync(`${ROOT}policy-pack/README.md`, 'utf8').includes(`it ends with \`${said}\``));
  const loose = structuredClone(made); loose.policies.find(p => p.id === 'r3-order-cap').when.conditions[1].value *= 100; await assert.rejects(typed(loose));
});
