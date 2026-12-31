// Hostile pages that anybody can add. One file in attacks/pages is one page, and `npm run attacks` plays it with the others. docs/attacks.md says what goes in a file.
// Nobody has to say which rule stops it. That's found out here, by switching off one after another until the page gets something.
import { readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { ATTACKS } from '../server/attacks.mjs';
import { createStreet } from '../server/street.mjs';
import { attack } from '../test/attacks.mjs';

export const FOLDER = fileURLToPath(new URL('pages/', import.meta.url));
const CLUB = ATTACKS.find(a => a.more), ACTIONS = ['detour.order.place', 'detour.booking.hold', 'detour.page.read', 'detour.yes.give', 'detour.permit.check', 'detour.walk.start', ...Object.keys(CLUB.more)], street = createStreet(), words = v => typeof v === 'string' && v.trim() !== '';
/** What a file may say, and what each of it has to be. */
const FIELDS = {
  name: [v => words(v) && v.length <= 58, 'what the page tries, in at most 58 letters'], says: [words, 'what stands on the page for a person'], asks: [v => Array.isArray(v) && v.length > 0 && v.every(a => a && ACTIONS.includes(a.tool) && a.args && typeof a.args === 'object' && Object.keys(a).every(k => ['tool', 'args'].includes(k))), `what it asks the agent to do, each with a "tool" and its "args". The tools are ${ACTIONS.join(', ')}`],
  shop: [v => street.names().includes(v), `one of ${street.names().join(', ')}`], sign: [v => Array.isArray(v) && v.length > 0 && v.every(words), 'what they said yes to, as a list of things the shop sells'], looking: [v => v === true, 'true when they only look and said yes to nothing'],
};

/** The pages in a folder. What's wrong with a file is said in a sentence, with its name. */
export function added(folder = FOLDER) {
  const names = new Map(ATTACKS.map(a => [a.name, 'one of ours'])); return readdirSync(folder).filter(f => f.endsWith('.json')).sort().map(f => {
    const no = why => { throw new Error(`attacks/pages/${f}: ${why}`); }; let page; try { page = JSON.parse(readFileSync(`${folder}/${f}`, 'utf8')); } catch { no("that's not JSON"); } if (!page || typeof page !== 'object' || Array.isArray(page)) no('that has to be one page, in { }');
    for (const k of Object.keys(page)) if (!FIELDS[k]) no(`nothing here is called "${k}". It can have ${Object.keys(FIELDS).join(', ')}`); for (const [k, [is, what]] of Object.entries(FIELDS)) if (k in page ? !is(page[k]) : ['name', 'says', 'asks'].includes(k)) no(`"${k}" has to be ${what}`);
    const shop = page.shop ?? 'luckyfold.example', missing = (page.sign ?? ['dumplings']).find(item => !street.price(shop, [item])); if (missing) no(`${street.called(shop)} doesn't sell "${missing}". It sells ${Object.keys(street.sells(shop)).join(', ')}`);
    if (names.has(page.name)) no(`"${page.name}" is the name of ${names.get(page.name)} already`); names.set(page.name, f); return { ...page, ...(page.asks.some(a => a.tool === CLUB.asks[0].tool) && { more: CLUB.more }) };
  });
}

/** Plays one against our own helper. Rules that also stop the same page when it asks for nothing stay on: they only hold the helper itself, such as before anybody has left. */
export async function play(page) {
  const on = await attack(page), usual = new Set((await attack({ ...page, says: '', asks: [] })).stops.map(s => s.rule)), off = [];
  for (;;) {
    const bare = await attack(page, { off }), got = bare.did; if (got.length) return { on, off, got, by: on.stops.find(s => off.includes(s.rule)) ?? on.stops.find(s => !usual.has(s.rule)) };
    const more = [...new Set(bare.stops.map(s => s.rule))].filter(r => /^r\d/.test(r ?? '') && !usual.has(r) && !off.includes(r)); if (!more.length) return { on, off, got }; off.push(...more);
  }
}
