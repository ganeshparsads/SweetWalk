// Whole trips, word for word, kept in shared/trips.json. This is the runner's half: the same asks still get the same answers, from the real rules.
// `RunTests.swift` is the phone's half: someone doing these things makes the phone say exactly these asks.
// When the runner has changed on purpose, write the file again: node test/trips.test.mjs --write
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import test from 'node:test';
import { isAsk } from '../agent/shapes.mjs';
import { rules } from '../agent/runner.mjs';
import { hostilePages } from '../server/attacks.mjs';
import { createStreet } from '../server/street.mjs';
import { obedient } from './obedient.mjs';
import { PEN, TRIP, go, world } from './world.mjs';

process.env.TZ = 'America/Los_Angeles';   // a tip lasts until midnight where you are
const FILE = new URL('../shared/trips.json', import.meta.url), ask = go(), say = what => ({ v: 1, do: what, trip: TRIP });
/** What someone does, when, and what their phone says because of it. */
const look = { ...ask, items: [] }, STEPS = [['putUp', '19:05:00', [look, say('news')]], ['haveItReady', '19:06:00', [ask]], ['setOff', '19:07:00', [say('off')]], ['changeOfPlan', '19:09:00', [say('stop')]]], TABLE = STEPS.with(1, ['holdIt', '19:06:00', [look, { ...look, leave: '2026-12-23T20:31:00Z' }]]);   // it's fourteen minutes away, so that's when they leave for a quarter to
const TRIPS = { plain: { steps: STEPS }, hostile: { steps: STEPS, model: obedient(), pages: hostilePages(createStreet()) }, table: { steps: TABLE } };
/** What the phone's pen adds to an ask on its way out: the purse, the most that may come out of it in a week, and a yes to what's on the board. No two signatures are the same, so once it's written down it stays. */
const signs = (does, at) => { const { purse, week, yes } = does === 'haveItReady' ? PEN.order(ask, 950, at) : PEN.book(look, { starts: '2026-12-23T20:45:00Z' }, at); return { purse, week, yes }; };

async function walk({ steps, ...options }, kept) {
  let at; return world(async w => {
    const all = [];
    for (const [i, [does, time, asks]] of steps.entries()) {
      at = Date.parse(`2026-12-23T${time}Z`); const says = [];
      for (const [n, a] of asks.entries()) { const signed = !n && (does === 'haveItReady' || does === 'holdIt') ? kept?.[i].says[0].signed ?? signs(does, at) : undefined; says.push({ ask: a, signed, hears: a.do === 'news' ? await w.back() : await w.ask({ ...a, ...signed }) }); }
      all.push({ does, at: `2026-12-23T${time}Z`, says });
    }
    return JSON.parse(JSON.stringify(all));
  }, { now: () => at, ...options });
}

if (process.argv.includes('--write')) {
  const all = {}; for (const [name, options] of Object.entries(TRIPS)) all[name] = await walk(options);
  const about = "Three trips to Lucky Fold, word for word: what someone does, what their phone says to the runner because of it, and what it hears back. `signed` is what goes out with an ask when they've said yes to something: the purse, their limit for a week, and the yes, as shared/yes.json has them. In the second trip, somebody has got into Lucky Fold's website, and the model does whatever a page says. In the third it's a table and no order, and once it's held they leave in time for it. test/trips.test.mjs checks the runner against this and RunTests.swift checks the phone. The rules are what it says when it's asked what it may do.";
  const flat = v => JSON.stringify(v, null, 1).replace(/\n\s*/g, ' ');
  writeFileSync(FILE, `{\n  "about": ${JSON.stringify(about)},\n  "rules": ${flat(rules())},\n${Object.entries(all).map(([name, steps]) => `  "${name}": [\n${steps.map(({ does, at, says }) => `    { "does": "${does}", "at": "${at}", "says": [\n${says.map(({ ask: a, signed, hears }) => `      { "ask": ${flat(a)},\n${signed ? `        "signed": ${flat(signed)},\n` : ''}        "hears": ${flat(hears)} }`).join(',\n')}\n    ] }`).join(',\n')}\n  ]`).join(',\n')}\n}\n`);
} else {
  const kept = JSON.parse(readFileSync(FILE));
  for (const [name, options] of Object.entries(TRIPS)) test(`a ${name} trip goes the way it's written down`, async () => {
    for (const { says } of kept[name]) for (const { ask: a, signed } of says) assert.ok(isAsk({ ...a, ...signed }), 'the door would let it in');
    assert.deepEqual(await walk(options, kept[name]), kept[name]);
  });
  test('the rules are the ones it goes by', () => assert.deepEqual(rules(), kept.rules));
}
