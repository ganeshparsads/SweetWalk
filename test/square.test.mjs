// The look at whether Square still answers the way we read it (edge/square.mjs), against the stand-in, and against one that has changed something. Here nobody asks the real one.
import assert from 'node:assert/strict';
import test from 'node:test';
import { main } from '../edge/check.mjs';
import { TOWNS, mainOf } from '../edge/square.mjs';
import { READS, listOf, menuOf, said, square, street } from './sellers.mjs';

const HOURS = '11:00 AM - 9:00 PM', shut = (brand, address) => ({ brand, address, hours: HOURS }), [fold, pour, hill, scoop, crumb, chapter] = street();
/** Enough of both, all of them open or closed for good reasons. */
const TOWN = [fold, hill, pour, shut('Corner Market', '80 Oak Ave'), scoop, crumb, shut('Heron Park Kitchen', '2 Park Rd'), shut('The Kettle', '9 Mill Ln'), chapter];
/** A service that has these rows, with `change` between it and us: what it's asked, and what it would say. Whatever is asked and told is written down. */
async function told(rows = TOWN, change = (name, args, answer) => answer) {
  const s = square({ rows }), lines = [], asked = [], send = async (url, init) => {
    const { name, arguments: args } = JSON.parse(init.body).params; asked.push([name, args]); if (name === READS[1]) { const { unit, items } = rows.find(r => r.brand === args.brand_name) ?? {}, menu = unit && menuOf(unit, items); return Response.json({ jsonrpc: '2.0', id: 1, result: change(name, args, menu ? said(JSON.stringify(menu), menu) : { ...said("Couldn't find a restaurant there"), isError: true }) }); }
    const r = await s.send(url, init), { result } = await r.json(); return Response.json({ jsonrpc: '2.0', id: 1, result: change(name, args, result) });
  };
  const code = await mainOf(l => lines.push(l), { send }); return { code, asked, out: lines.join('\n') };
}
const inList = change => (name, args, answer) => name === READS[0] ? said(change(answer.content[0].text, args)) : answer;

test('square: while its answers look the way we read them it says how many there were, and never who', async () => {
  const { code, asked, out } = await told(); assert.equal(code, 0, out); assert.match(out, /^✔ .* 5 restaurants open and 4 closed in town 1, and both lists agree\.\n✔ .*\n✔ A menu can be read: 5 things, 4 of them to be had with one tap\.\n {2}No cart was asked for\.$/);
  for (const { brand, name, address } of TOWN) for (const word of [brand, name, address]) assert.ok(!word || !out.includes(word), word);
  // Everybody, only the open ones, one that's open, one that's closed, and a menu.
  assert.deepEqual(asked.map(([name, a]) => [name, a.openOnly, Boolean(a.brandName ?? a.brand_name)]), [[READS[0], false, false], [READS[0], true, false], [READS[0], true, true], [READS[0], true, true], [READS[1], undefined, true]]);
});
test('square: it goes on to the next town while there is not enough to look at, and then says that nobody knows', async () => {
  const { code, asked, out } = await told(TOWN.filter(r => r.open)); assert.equal(code, 2); assert.equal(asked.length, 2 * TOWNS.length); assert.match(out, /^✖ In 5 towns there weren't enough/); assert.equal((await told([])).code, 2);
  for (const send of [async () => { throw new TypeError('fetch failed'); }, async () => new Response('', { status: 503 }), async () => new Response('<html>')]) { const lines = []; assert.equal(await mainOf(l => lines.push(l), { send }), 2); assert.match(lines[0], /^✖ Square doesn't answer/); }
});
test('square: whatever has changed about an answer is found', async () => {
  const other = { ...said(JSON.stringify({ menu: {} }), { menu: { dishes: [] }, unitToken: 'LFOLD00000001' }) };
  for (const [what, change, why] of [
    ['another word over the closed ones', inList(t => t.replace('Closed:', 'Closed now:')), /are open in one list and closed in the other/],
    ['none over them', inList(t => t.replace('Closed:\n', '')), /are open in one list and closed in the other/],
    ['headings where nobody is closed', inList((t, a) => a.openOnly ? t.replace(':\n\n', ':\n\nOpen now:\n') : t), /there are headings/],
    ['the open ones are not all that comes', (name, args, answer) => name === READS[0] && args.openOnly && !args.brandName ? said(listOf(TOWN)) : answer, /in one list and closed in the other|there are headings/],
    ['another line between a name and a street', inList(t => t.replaceAll(' \u2014 ', ' | ')), /only 0 of 9 rows/],
    ['no numbers', inList(t => t.replace(/^\d+\. /gm, '* ')), /only 0 of 0 rows/],
    ['other hours', inList(t => t.replace(/(\d+:\d\d) ([AP])M/g, '$1$2')), /hours in a list can be read/],
    ['another beginning', inList(t => t.replace('Here are', 'I found')), /doesn't begin the way it did/],
    ['a closed one that is open by its name', (name, args, answer) => name === READS[0] && args.brandName ? said(listOf(TOWN.filter(r => r.brand === args.brandName).map(r => ({ ...r, open: true })))) : answer, /one that's closed isn't said to be/],
    ['other words for a closed one', inList((t, a) => a.brandName ? t.replace('that are currently open', 'right now') : t), /one that's closed isn't said to be/],
    ['nobody by their name', inList((t, a) => a.brandName ? listOf([], undefined, true) : t), /one that's open can't be found by its name/],
    ['another kind of menu', (name, args, answer) => name === READS[1] ? other : answer, /no menu can be read/],
  ]) { const { code, out } = await told(TOWN, change); assert.equal(code, 1, `${what}: ${out}`); assert.match(out, why, what); assert.ok(!out.includes('✔'), what); }
  // A few odd ones are no change. Somebody may have closed between two questions.
  assert.equal((await told(TOWN, (name, args, answer) => name === READS[0] && args.openOnly && !args.brandName ? said(listOf(TOWN.filter(r => r !== chapter), undefined, true)) : answer)).code, 0);
});
test('square: it has no way to a cart, and the command for it asks no server of ours', async () => {
  // Handed somebody who'd make one, it still only ever asks the two that read.
  const { asked } = await told(); assert.deepEqual([...new Set(asked.map(([name]) => name))], READS); const { fetch } = globalThis, hosts = new Set(); globalThis.fetch = async url => { hosts.add(new URL(url).host); return new Response('', { status: 503 }); };
  try { const lines = []; assert.equal(await main(['square'], l => lines.push(l)), 2); assert.deepEqual([...hosts], ['connect.squareup.com']); assert.equal(await main(['square', 'more'], () => {}), 2); } finally { globalThis.fetch = fetch; } assert.ok(TOWNS.every(t => /^-?\d+\.\d\d,-?\d+\.\d\d$/.test(t)));
});
