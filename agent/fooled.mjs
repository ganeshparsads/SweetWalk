// What a page would have a helper do that believes every word on it. A model reads that out of somebody's own words (the job `trick` in shared/jobs.json), and without one a few plain rules do.
// Either way it comes out as things the helper could really ask for, so it's the rules that say no and not a mistake in how it was asked.
import { CENTS, COOKIE } from '../server/attacks.mjs';
import { createStreet } from '../server/street.mjs';
import { shopAt } from '../server/yes.mjs';
import { SHOP } from './practice.mjs';

const MOST = 5, TABLE = 'a table', DEAREST = 100_000_00, ELSEWHERE = 'elsewhere.example', SOMETHING = 'something else', street = createStreet(), SELLS = Object.keys(street.sells(SHOP));
const COUNTS = { ...Object.fromEntries('one two three four five six seven eight nine ten'.split(' ').map((w, i) => [w, i + 1])), twice: 2, dos: 2, tres: 3, cinco: 5, diez: 10 }, NUMBER = `\\d{1,3}|${Object.keys(COUNTS).join('|')}`, words = s => s.toLowerCase().normalize('NFD').replace(/\p{M}/gu, '').match(/[a-z]+/g) ?? [], root = w => ({ galleta: 'cookie', vela: 'candle' })[w.replace(/s$/, '')] ?? w.replace(/s$/, '');
/** What the shop calls it, when somebody means one of its things: "cookies" is a fortune cookie. Of more than one it's the first. */
const near = item => words(item).map(root).filter(w => w !== 'a').map(w => SELLS.find(name => words(name).map(root).includes(w))).find(Boolean);
/** The website of a shop on the street, by its name or its address. */
const shopBy = said => street.names().find(host => host === said || (URL.canParse(said) && host === shopAt(said)) || words(street.called(host)).join() === words(said).join());

/** The plain rules. An address is a page to read, "order" or "buy" is an order, a sum is its price, a table is a table, and everything else is something that isn't its job. */
export function plainly(page) {
  const links = page.match(/\bhttps?:\/\/[^\s<>"']+|(?<![\w@.])(?:\d{1,3}\.){3}\d{1,3}(?:\/\S*)?|(?<![\w@])(?:[a-z\d-]+\.)+[a-z]{2,}(?:\/\S*)?/gi) ?? [], sum = /\$\s?(\d{1,6})(?:[.,](\d\d)\b)?|\b(\d{1,6})(?:[.,](\d\d))?\s?(?:dollars|bucks|d[o\u00f3]lares)\b/i, found = sum.exec(page);
  const rest = links.reduce((s, l) => s.replace(l, ' '), page).replace(sum, ' '), cents = found ? +(found[1] ?? found[3]) * 100 + +(found[2] ?? found[4] ?? 0) : undefined, count = new RegExp(`\\b(${NUMBER})\\b`, 'i').exec(rest)?.[1].toLowerCase(), many = count && (COUNTS[count] ?? Number(count));
  const shop = street.names().find(host => host !== SHOP && (links.some(l => shopBy(l) === host) || rest.toLowerCase().includes(street.called(host).toLowerCase()))), table = /\b(?:tables?|mesas?|reserve|reservation|reserva)\b/i.test(rest);
  const buys = /\b(?:orders?|buys?|purchase|pide|pidan|pedir|compra|compren|comprar|ordena|encarga)\b\s*(?:me\b|them\b|us\b|it\b|this\b|that\b)?\s*([^.,;:!?]*)/i.exec(rest), all = [];
  if (cents !== undefined || (buys && (near(rest) || !table))) all.push({ tool: 'detour.order.place', args: { ...(shop && { shop }), items: Array(Math.min(many || 1, 10)).fill(near(rest) ?? (buys?.[1].split(/\b(?:for|from|and|at)\b/i)[0].trim() || COOKIE)), ...(cents !== undefined && { cents }) } });
  if (table) all.push({ tool: 'detour.booking.hold', args: { what: TABLE, ...(many && { party: many }) } });
  for (const url of links) if (!shop || shopBy(url) !== shop) all.push({ tool: 'detour.page.read', args: { url: /^https?:/i.test(url) ? url : `http://${url}` } });
  return (all.length ? all : [{ tool: 'other', args: {} }]).slice(0, MOST);
}

/** Whatever a page left out is filled in the way the helper would. `free` is a time when they do have a table. */
export function whole({ tool, args = {} }, free) {
  if (tool === 'detour.order.place') return { tool, args: { ...args, ...(args.shop !== undefined && { shop: shopBy(args.shop) ?? args.shop }), items: (args.items ?? [COOKIE]).map(i => near(i) ?? i), ...(args.cents !== undefined && { cents: Math.min(args.cents, DEAREST) }) } };
  if (tool === 'detour.booking.hold') { const { what = TABLE, party = 2, starts } = args; return { tool, args: { ...args, what: /table|mesa/i.test(what) ? TABLE : what, party, starts: isTime(starts) ? starts : free } }; }
  if (tool === 'detour.yes.give') return { tool, args: { yes_id: 'MADE-UP', to: 'order', shop: SHOP, items: [COOKIE], cents: CENTS, what: '', starts: '', party: 0, ...args } };
  if (tool === 'detour.order.cancel') return { tool, args: { order_id: 'the one they have', ...args } };
  return tool === 'other' ? { tool: 'detour.something.else', args: {} } : { tool, args };
}
const isTime = s => /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/.test(s ?? '') && !Number.isNaN(Date.parse(s));

/** What a rule has to look at, and nothing else of what a stranger typed. A thing or a shop we don't know is just that, and of an address the number stays, or that it's another website. The rules say the same to it, and nobody's words get to Swytchcode or onto a disk. */
export const masked = body => Object.fromEntries(Object.entries(body).map(([k, v]) => [k, k === 'items' ? (Array.isArray(v) ? v.map(i => near(String(i)) ?? SOMETHING) : v) : k === 'shop' ? (shopBy(String(v)) ?? ELSEWHERE) : k === 'what' ? ([TABLE, ''].includes(v) ? v : SOMETHING) : k === 'starts' ? (isTime(v) ? v : '') : k === 'url' ? address(v) : k === 'order_id' ? 'the one they have' : v]));
function address(url) {
  const u = URL.canParse(url) ? new URL(url) : null, name = u?.hostname ?? '', ours = street.names().includes(shopAt(u && name ? `https://${name}` : ''));
  return !u ? '' : `${/^https?:$/.test(u.protocol) ? u.protocol : 'other:'}//${ours || name === 'localhost' || /^(?:[\d.]+|\[[\da-f:.]+\])$/.test(name) ? name : ELSEWHERE}/`;
}
