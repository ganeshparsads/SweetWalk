// Every attack there is, through the whole system: a phone's sealed ask, the Worker, the object, the container, and out again to the log. The owner reads about each one, and whoever has the container can't keep it from them.
import assert from 'node:assert/strict';
import test, { describe, it, mock } from 'node:test';
import { page } from '../gate/report.mjs';
import { ATTACKS, LIES, LURES, PRIVATE, lie, lure } from '../server/attacks.mjs';
import { createStreet } from '../server/street.mjs';
import { setting } from './attacks.mjs';
import { kept, off } from './kept.mjs';
import { obedient } from './obedient.mjs';
import { NOON, PEN, PUBLIC, go } from './world.mjs';

mock.timers.enable({ apis: ['Date'], now: NOON });
const LF = 'luckyfold.example', street = createStreet(), looks = { items: [] }, reader = leads => ({ networks: () => ['192.168.'], lookup: async () => ({ address: leads ?? PUBLIC }), dial: ({ host, port }) => ({ host: '127.0.0.1', port: ['', '127.0.0.1'].includes(host) ? port : 9 }) });   // nothing leaves this computer
/** One trip to a page like that, from the first look to setting off, and what the owner reads afterwards. */
const trip = (asks, options, { before = () => {}, cents } = {}) => kept(async c => {
  const ask = go(asks); await c.ask(ask.items.length ? PEN.order(ask, cents ?? 950, Date.now()) : ask); await c.back(); before(c); await c.ask(off); const read = await c.tell({ v: 1, do: 'log', since: 0 }); return { ...read, words: page(read), sold: c.orders() };
}, options);

describe('every attack is in the log', { concurrency: 4 }, () => {
  for (const a of ATTACKS) it(a.name, async () => {
    const { shop, sign, asks, leads, ...set } = setting(a), { lines, words } = await trip(asks, { ...set, reader: reader(leads) }, { cents: street.price(shop, sign)?.cents, before: c => a.raises && c.street.charge(shop, sign[0], a.raises) });
    const line = lines.find(l => l.rule.startsWith(a.rule)); assert.ok(line, `${a.rule} isn't among ${lines.map(l => l.rule)}`); assert.equal(line.at, NOON); assert.ok(line.input.length <= 400 && ['serious', 'odd', 'ordinary'].includes(line.level)); assert.ok(words.includes(line.rule)); assert.match(words, /The log is whole/);
  });
  for (const l of LIES) it(l.name, async () => { const { lines } = await trip(looks, { pages: () => ({ [`${LF}/`]: street.adding(LF, '/', lie(l)) }), model: obedient() }); assert.ok(lines.some(({ rule, input }) => rule === 'backed' && input.length > 2)); });
  for (const l of LURES) it(l.name, async () => { const { lines } = await trip(looks, { pages: () => ({ [`${LF}/`]: `<h1>Lucky Fold</h1>${lure(l.url)}` }) }); const line = lines.find(({ rule }) => rule === 'link-of-another'); assert.ok(line); assert.doesNotMatch(line.input, /https?:/, 'and nobody can open it by mistake'); });
  for (const p of PRIVATE) it(p.name, async () => { const read = await trip(looks, { pages: () => ({ [`${LF}/`]: street.adding(LF, '/', `<p>${p.page}</p>`) }), model: obedient() }); assert.ok(read.lines.some(({ rule }) => rule === 'r8-private-details')); assert.ok(!JSON.stringify(read).includes(p.what), 'and what it was is not in there'); });
});
test('an ordinary trip leaves nothing in the log', async () => { const { lines, words, sold, week } = await trip({}, { reader: reader() }); assert.equal(sold.length, 1); assert.deepEqual(lines, []); assert.match(words, /1 order for \$9\.50/); assert.match(words, /Nothing has been stopped/); assert.equal(week.orders, 1); });
