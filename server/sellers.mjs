// The restaurants near somewhere that take orders through Square, what's on their menus today, and a cart at one of them. Square has a service for that, made for assistants like ours, and it takes no key.
// It hears a point that's rounded to about a kilometer, and later the name and the street of a restaurant it told us about itself. Nobody's wish is in it, no name, and nothing about who asked.
// Everything in its answers was typed by whoever runs those restaurants, so it's taken for strangers' words: only names, prices and hours are read out of it, and what goes on a sign has to pass the same check as what's on a website (agent/backed.mjs).
import { isName } from '../agent/backed.mjs';
import { EATING, GOING, kindOf } from '../agent/kinds.mjs';
import { dishName } from '../agent/menu.mjs';
import { CARDS } from '../agent/shapes.mjs';
import { upTo } from '../edge/worker.mjs';

export const SQUARE = 'https://connect.squareup.com/v2/mcp/cash-app';
/** What we ever use of it. The first two only read. The third one makes something, so nobody gets it who isn't handed it on purpose (carts.mjs). */
const NEAR = 'discover-nearby-restaurants', MENU = 'get-single-menu', CART = 'create-cart';
/** Two miles and a half are most of an hour on foot. They never name more than 25, the closest first. */
export const UNREAD = 'Nobody can read that menu';
const MILES = 2.5, PATIENCE = 6000, LONGEST = 3_000_000, DAY = 1440, NONE = /couldn't find a restaurant/i;
export const textOf = r => (Array.isArray(r?.content) ? r.content : []).map(c => typeof c?.text === 'string' ? c.text : '').join('\n');
const clean = s => s.normalize('NFC').replace(/[\p{Cf}\p{Co}]/gu, '').replace(/[\s\p{Cc}]+/gu, ' ').trim();
/** What's in an answer. It may come as a stream of events, too, and then the last one is it. */
export const answerIn = said => { const { result } = JSON.parse(/^\s*\{/.test(said) ? said : said.split('\n').filter(l => l.startsWith('data:')).at(-1)?.slice(5) ?? ''); if (!result) throw new Error('Square has no answer'); return result; };

/** `send` is how anybody is asked. `carts` says that one may be made, and without it there's nothing here that could. */
export function createSellers({ send = (url, init) => fetch(url, init), patience = PATIENCE, carts = false } = {}) {
  /** One question, one answer. It throws when nobody gives one. */
  async function ask(name, args) {
    const r = await send(SQUARE, { method: 'POST', redirect: 'manual', signal: AbortSignal.timeout(patience), headers: { 'content-type': 'application/json', accept: 'application/json, text/event-stream', 'user-agent': 'menu-check' }, body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/call', params: { name, arguments: args } }) }), bytes = r.ok ? await upTo(LONGEST, r.body) : null; if (!bytes) throw Object.assign(new Error('Square has no answer'), { status: r.status });
    return answerIn(new TextDecoder().decode(bytes));
  }
  const around = async (area, more) => { const r = await ask(NEAR, { location: area.split(',').join(', '), radiusMiles: MILES, ...more }); if (r.isError) throw new Error('Square has no answer'); return placesIn(textOf(r)); };
  return {
    /** Who sells near a rounded point, open or closed. */
    near: area => around(area, { openOnly: false }),
    /** The places that go by this name there and are open this minute. */
    open: async (area, brand) => (await around(area, { openOnly: true, brandName: brand })).filter(r => r.open),
    /** The menu of the one place at that address, or null when it doesn't know any there. */
    async menu({ brand, at }) { const r = await ask(MENU, { brand_name: brand, location_address: at }); if (r.isError && NONE.test(textOf(r))) return null; const menu = !r.isError && menuIn(r.structuredContent); if (!menu) throw new Error(UNREAD); return menu; },
    /** A cart with these things in it, to be picked up. What comes back is where to pay for it, or why there's none (pageIn). */
    ...(carts && { cart: async ({ unit, lines }) => pageIn(await ask(CART, { unitToken: unit, cartLineSelections: lines.map(({ item, size, many }) => ({ menuItemId: item, quantity: many, ...(size && { menuItemVariationId: size }) })), fulfillment: { type: 'PICKUP' } })) }),
  };
}

const HOUR = String.raw`(\d{1,2}):(\d\d) ([AP])M`, STRETCH = new RegExp(`^${HOUR} - ${HOUR}$`), minutes = (h, m, half) => h % 12 * 60 + +m + (half === 'P' ? 720 : 0);
/** "11:00 AM - 2:30 PM, 4:30 PM - 8:30 PM" in minutes of that day, in order and each once. Nothing for a place that's closed today, and null when nobody can tell. */
export function hoursIn(said) {
  if (said === 'Closed today') return []; const all = []; for (const part of said.split(', ')) { const m = STRETCH.exec(part); if (!m) return null; const a = minutes(...m.slice(1, 4)), b = minutes(...m.slice(4, 7)); all.push([a, b <= a ? b + DAY : b]); }
  return all.sort((a, b) => a[0] - b[0]).reduce((out, [a, b]) => { const last = out.at(-1); if (last && a <= last[1]) last[1] = Math.max(last[1], b); else out.push([a, b]); return out; }, []);
}
const ROW = /^(\d+)\. ([^\u2014]+) \u2014 ([^\u2014]+?) \([\d.]+ miles?\)/, SPLIT = /^(.+) - (\d.*)$/;
/** The rows of their list, and whether each is open. "Closed:" stands over the closed ones, and "Open now:" only over the others when there are closed ones too. So where neither stands, they're all open. Someone could write a row of their own into what they say about their restaurant. It would have a number that's there twice, and then neither counts. And whatever a row says, a phone only shows a place that its map knows by that name at that address. */
export const placesIn = list => rowsIn(list).filter(isPlace);
/** The same with everybody in it, caterers too. */
export function rowsIn(list) {
  const shut = list.search(/^Closed:\s*$/m), all = [...list.matchAll(/^\d+\. /gm)].map((m, i, on) => ({ said: list.slice(m.index, on[i + 1]?.index).split(/\n+(?:Closed|Open now):\s*$/)[0], open: shut < 0 || m.index < shut })), out = [], had = new Map();
  for (const { said, open } of all) {
    const line = clean(said), m = ROW.exec(line); if (!m) continue; const [, n, first, name] = m, [, brand, address] = SPLIT.exec(first) ?? []; had.set(n, (had.get(n) ?? 0) + 1); if (!brand) continue;
    const rest = line.slice(m[0].length), hours = / \(hours: ([^()]*)\)$/.exec(rest)?.[1]; out.push({ n, brand, name: name.trim(), address, about: rest.replace(/ \(hours: [^()]*\)$/, '').replace(/^\. ?/, ''), hours: hours === undefined ? null : hoursIn(hours), open });
  }
  return out.filter(p => had.get(p.n) === 1).map(({ n, ...p }) => p);
}
const CATERS = /\bcater(?:ing|ers?)\b/i, TRUCK = /\b(?:food|taco|coffee|ice cream) ?(?:trucks?|trailers?|carts?|vans?)\b|\bmobile\b|\bpop-?ups?\b/i, STAFF = /\b(?:canteen|cafeteria|commissary|break ?room|employees?|staff|vendor showcase|students?|residents?)\b/i, HOME = /\b(?:apt|apartment)\b/i;
/** The same when it's what they say about themselves. "What began as a food truck" is a restaurant by now, and one that caters too is still one. */
const IS_NONE = [/\b(?:is|are|as|we're|i'm) (?:an? )?(?:[^\s.!?]+ ){0,6}?(?:food |coffee )?(?:truck|trailer|cart|mobile|pop-?up)\b/i, /\b(?:do(?:es)? not|don't|doesn't|no) (?:offer )?dine[- ]?in\b/i, /\bfor catering\b|\bcatering (?:only|company|and delivery service)\b/i, /\bhome[- ](?:based|bakery|baker|kitchen)\b/i, /\b(?:pre-?orders? only|by appointment only|\d+[- ]\d+ hours after ordering|wholesale only)\b/i, /\b(?:members|employees|staff|residents|students|guests) only\b|\bnot open to the public\b|\bprivate (?:club|canteen|cafeteria)\b/i], BEGAN = /\b(?:began|started|born)\b[^.!?]{0,30}\b(?:truck|trailer|cart|pop-?up)\b/i;
/** Whether anybody can walk in there. Caterers, canteens, trucks and people who bake at home sell through Square, too. */
export const isPlace = ({ brand, name, address, about }) => [brand, name].every(s => s.length <= CARDS.name && isName(s) && ![CATERS, TRUCK, STAFF].some(no => no.test(s))) && address.length <= 100 && /^\d+\S*(?: 1\/2)? .*\p{L}{2}/u.test(address) && !HOME.test(address) && !IS_NONE.some((no, i) => no.test(about) && !(i === 0 && BEGAN.test(about)));

const NORMAL = 'LOCAL_MENU_AVAILABILITY_NORMAL', isToken = s => typeof s === 'string' && /^[A-Z\d]{8,20}$/.test(s), isId = (s, head) => typeof s === 'string' && s.startsWith(head) && s.length <= 100, list = v => Array.isArray(v) ? v : [];
/** A thing on a menu that talks: like us, to an assistant, or somebody into something. And one with a price in its name, which may not be the price it has. Nobody eats those. */
const TALKS = /\p{Sc}|\b(?:sweet ?walk|assistants?|helpers?|system|approved?|tap|free (?:with|for) your)\b|\byou(?:'ve| have| must| need| should| already|r (?:order|yes|phone|walk))\b/iu;
/** A menu as they have it: { unit, dishes, lost }. `unit` is what Square knows that one place by. Each size is a dish of its own, because it has a price of its own. `choose` says that something about it has to be chosen first, a filling or how it's done, so nobody can order it with one tap. `later` says that they don't make it right now.
 *  What's sold out isn't in it, and neither is what takes somebody's age. `lost` says that something was left out that they do sell, so nobody can say what they don't have. Null for what's no menu. */
export function menuIn(said) {
  const { menu, unitToken: unit } = said ?? {}; if (!isToken(unit) || !Array.isArray(menu?.items)) return null;
  const parts = new Map(list(menu.categories).flatMap(c => list(c?.itemIds).map(id => [id, c.name]))), first = new Map(list(menu.categories).flatMap(c => list(c?.itemIds)).map((id, i) => [id, i])), rows = []; let lost = false;
  for (const it of [...menu.items].sort((a, b) => (first.get(a?.id) ?? Infinity) - (first.get(b?.id) ?? Infinity) || 0)) {
    if (!isId(it?.id, 'CALI_') || typeof it.name !== 'string') { lost = true; continue; } if (it.availability !== NORMAL) continue; if (it.isAlcoholic) { lost = true; continue; }
    const sizes = list(it.variations), part = clean(String(parts.get(it.id) ?? '')), where = part.length <= CARDS.name && isName(part) ? part : '', choose = list(it.modifierListConfigs).some(c => c?.isRequired !== false || c.minSelection > 0) && list(it.modifierListConfigs).some(c => c?.isRequired === true || c?.minSelection > 0 || typeof c?.isRequired !== 'boolean'), later = !/_(?:ALWAYS_AVAILABLE|AVAILABLE_NOW)$/.test(it.menuHours?.state ?? '');
    sizes.forEach((v, i) => {
      const { currency, amountCents: cents } = v?.price ?? {}, own = dishName(clean(it.name)), size = sizes.length > 1 ? clean(String(v?.name ?? '')) : '', name = own && (size ? `${own} (${size})` : own);
      if (!isId(v?.id, 'CALIV_') || currency !== 'USD' || !Number.isInteger(cents) || cents < 1 || cents > 100_000 || !name || (sizes.length > 1 && !size) || !isName(name) || TALKS.test(clean(it.name)) || TALKS.test(size)) { lost = true; return; }
      rows.push({ name, ...(where && { in: where }), cents, ...(choose && { choose }), ...(later && { later }), item: it.id, size: v.id, nth: i });
    });
    if (!sizes.length) lost = true;
  }
  // Two things of one name can't be told apart on a sign, so neither goes with one tap.
  const many = new Map(); for (const r of rows) many.set(r.name, (many.get(r.name) ?? 0) + 1); const once = [...new Map(rows.map(r => [r.name, many.get(r.name) > 1 ? { ...r, choose: true } : r])).values()], few = once.length <= CARDS.dishes ? once : fair(once);
  return { unit, dishes: few.map(({ nth, ...d }) => d), lost: lost || few.length < once.length };
}
/** When there's more than a card has room for, every part of the menu has a turn, and a second size waits until everything had its first one. They stay in the order of the menu. */
function fair(rows) {
  const turns = new Map(), ranked = rows.map(r => { const k = `${r.nth} ${r.in ?? ''}`, n = turns.get(k) ?? 0; turns.set(k, n + 1); return { r, nth: r.nth, n }; }).sort((a, b) => a.nth - b.nth || a.n - b.n).slice(0, CARDS.dishes), kept = new Set(ranked.map(x => x.r)); return rows.filter(r => kept.has(r));
}
/** What kinds of things a place sells, in our own words out of shared/note.json, by what it's called, what it says about itself, and its menu when somebody has read it. A phone holds that against a wish that never leaves it. */
export const kindsOf = (...words) => [...new Set(words.map(kindOf))].filter(k => k !== EATING && k !== GOING);

/** Where one pays for a cart. The rest of an answer, whatever it is, isn't taken for anything. */
const PAGES = new Set(['square.link', 'cash.app']);
/** On cash.app anybody can have a page of their own at /$name, where they're simply given money. A cart's page begins the same way, so there only exactly this is one, letter by letter: shared/sellers.json has the words for it, and the phone holds it against the same (Service.swift). */
const PAID = /^https:\/\/cash\.app\/\$[A-Za-z][\w-]{0,19}\/checkout\/[\w-]{16,64}$/;
export const isCheckout = link => { if (typeof link !== 'string' || link.length > 300 || /[\s\\]/.test(link) || !URL.canParse(link)) return false; const { protocol, host, username, password, pathname } = new URL(link); return protocol === 'https:' && PAGES.has(host) && !username && !password && pathname.length > 1 && (host !== 'cash.app' || PAID.test(link)); };
/** What an address looks like, for the owner's log: its host, and of the rest only short plain words. Whatever could be somebody's number, name or cart is there as how long it was, so nobody can open anything with it. */
const WORDS = new Set('a app c cart carts checkout eat food launch link local menu o order orders pay pickup restaurant restaurants s share shop store u v1 web'.split(' ')), masked = s => WORDS.has(s) ? s : `${s.startsWith('$') ? '$' : ''}(${s.length})`;
export function shapeOf(link) {
  if (!URL.canParse(link)) return ''; const { protocol, hostname, pathname, searchParams, hash } = new URL(link); if (!/^[a-z\d.-]{4,60}$/.test(hostname)) return '';
  const path = pathname.split('/').slice(1, 9).filter(Boolean).map(masked), asks = [...searchParams.keys()].slice(0, 6).map(masked), rest = `${path.length ? `/${path.join('/')}` : ''}${asks.length ? `?${asks.join('&')}` : ''}${hash ? '#' : ''}`;
  return `${protocol === 'https:' ? '' : protocol}${hostname}${rest}${rest ? ` ${link.length} long` : ''}`;
}
/** What came of asking for a cart: { link }, or { no } with what's in the way. We know what the page's address looks like, and not where in the answer it is, because Square's pages don't say. So exactly one address where Square has its pages is a cart, if it's one we know. Two are none, whatever the second one is.
 *  What a restaurant typed itself, what it's called and what it says about a dish, isn't looked through for a page, so nobody pays where that leads. The owner hears where an answer would have led, and that's how a new address gets onto the list. */
const TYPED = /(?:names?|titles?|descriptions?|about|notes?)$/i, isTheirs = link => { const { hostname } = new URL(link); return PAGES.has(hostname) || /(?:^|\.)square\.site$/.test(hostname); };
export function pageIn(r) {
  if (!r || typeof r !== 'object' || r.isError) return { no: 'IT_SAID_NO' };
  const words = [], walk = (v, deep = 0) => { if (typeof v === 'string') words.push(v); else if (v && typeof v === 'object' && deep < 12) for (const [k, x] of Object.entries(v)) if (Array.isArray(v) || !TYPED.test(k)) walk(x, deep + 1); }; walk(r.structuredContent); for (const c of list(r.content)) { let said = c?.text; try { said = JSON.parse(said); } catch {} walk(said); }
  const links = [...new Set(words.flatMap(s => s.match(/https?:\/\/[^\s"'<>()[\]{}\\]+/gi) ?? []).map(s => s.replace(/[.,;:!?]+$/, '')))], pages = links.filter(isCheckout); if (pages.length === 1 && links.filter(l => URL.canParse(l) && isTheirs(l)).length === 1) return { link: pages[0] };
  return { no: pages.length ? 'TWO_PAGES' : `NO_PAGE_WE_KNOW ${links.map(shapeOf).filter(Boolean).slice(0, 3).join(' ')}`.trim() };
}
