// What a menu really says about a dish. A price goes on a sign only when this code finds which one is that dish's, so a model can't get one wrong.
// Restaurants write a dish three ways: name, price, description. Or name, description, price. Or the price first, and then the price below a dish is the next one's.
// When a page doesn't make clear which it is, there's no price. Held to what restaurants publish for machines about the same pages.
import { remembering } from '../server/hours.mjs';
import { isName } from './backed.mjs';

const MONEY = /(?:[$€£]\s?)?\d{1,3}(?:[.,]\d{1,2})?/, ALONE = new RegExp(`^[^\\p{L}\\p{N}$€£]*(${MONEY.source})(?:\\s?\\+)?[^\\p{L}\\p{N}]*$`, 'u'), ANY = /[$€£]\s?\d|(?<![\p{L}\d.])\d{1,3}(?:[.,]\d{1,2})?(?=\s*\+?$)/gu;
const ENDS = new RegExp(`^(.*[^\\d$€£.,/|-])[\\s.\\u2026|:\\u2013-]*[\\s.\\u2026|:\\u2013](${MONEY.source})\\s?\\+?$`, 'u');
const SIGNED = /[$€£]\s?\d{1,3}(?:[.,]\d{1,2})?(?![\d,])/g;
const CODES = /^\W*(?:(?:v|vg|vt|gf|df|n|nf|ve|s|gfo|vgo|veg|vegan|vegetarian|spicy|gluten[- ]free|dairy[- ]free|nut[- ]free|tree nut|contains nuts|new|popular|add to cart|order|order now)\W*)+$/i;
export const letters = s => s.toLowerCase().normalize('NFD').replace(/\p{M}/gu, '').replace(/[\u2019']/g, '').replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
/** "$9.50" is 950 cents. */
export const cents = s => { const n = /\d{1,3}(?:[.,]\d{1,2})?/.exec(String(s ?? ''))?.[0]; return n ? Math.round(Number(n.replace(',', '.')) * 100) : null; };
const alone = l => l === undefined ? null : ALONE.exec(l)?.[1] ?? null;
/** A line that tells about a dish, not one that names it. */
const tells = l => l !== undefined && alone(l) === null && (/[,;]|[.!]$|\b(with|served|topped|choice of|includes)\b/i.test(l) || l.length > 48), names = l => l !== undefined && alone(l) === null && /\p{L}{2}/u.test(l) && !tells(l) && !ENDS.test(l);
/** Each line as a price, a name or a description. A small letter after a line with a capital starts a description, however short it is. */
const sorts = lines => {
  const all = lines.map((l, i) => alone(l) !== null ? 'price' : tells(l) || (/^\p{Ll}/u.test(l) && /^[^\p{L}]*\p{Lu}/u.test(lines[i - 1] ?? '')) ? 'tells' : names(l) ? 'names' : 'other');
  // Where dishes are in capitals, a short line that isn't tells about one.
  const loud = l => !/\p{Ll}/u.test(l), own = all.flatMap((s, i) => s === 'names' ? [i] : []), caps = own.filter(i => loud(lines[i])).length; return caps > 4 && caps > own.length / 2 ? all.map((s, i) => s === 'names' && !loud(lines[i]) ? 'tells' : s) : all;
};

/** A dish that says everything on its one line, as [name, price]: "Butter Chicken: creamy, with butter - $16", or "Shortcake - $8 (fresh berries)". Only with one
 *  price on the line, and with its sign, because "2 pieces" isn't one. */
function packed(l) {
  const signs = l.match(SIGNED) ?? []; if (!signs.length || (l.match(ANY) ?? []).length !== 1 || /^(add|extra)\b/i.test(l) || /\b(from|over|under|up to|starting at|add)\W*[$€£]/i.test(l)) return null;
  const at = l.indexOf(signs[0]), name = l.slice(0, at).split(/:\s|\s[-\u2013\u2014|\u2022\u00b7]\s|\s?[([]/)[0].replace(/[\s.\u2026:|\u2013\u2014-]+$/, '').trim(), rest = l.slice(at + signs[0].length);
  // Something has to come between the price and what's said after it. "Dinner for $40 and wine" isn't a dish called "Dinner for".
  return name.length > 2 && name.length <= 60 && /^\p{L}/u.test(name) && (!/\p{L}/u.test(rest) || /^\s*[([.,:|\u2013\u2014-]/.test(rest)) ? [name, signs[0]] : null;
}

/** Whether this page puts a dish's price above its name (true), below it (false), or doesn't make it clear (null). What gives it away is where the headings are, between two prices. */
export function above(lines) {
  const all = sorts(lines), at = all.flatMap((s, i) => s === 'price' ? [i] : []), names = s => s === 'names', tells = s => s === 'tells'; let yes = 0, no = 0;
  if (at.length < 3) return null;
  at.forEach((i, k) => {
    const gap = all.slice(k ? at[k - 1] + 1 : Math.max(0, i - 3), i), [one, two] = gap, last = gap.at(-1), next = all[i + 1], after = all[i + 2];
    if (names(last) && tells(next)) no++;                                            // name, price, description
    if (k && gap.length > 2 && names(one) && names(two) && tells(last)) no += 2;       // price, heading, name, description, price
    if (k && gap.length > 2 && names(one) && tells(two) && names(last) && names(next)) yes += 2;   // price, name, description, heading, price
    if (!k && tells(last) && names(gap.at(-2)) && names(next)) no += 2;
    if (!k && names(last) && names(next) && tells(after)) yes += 2;
  });
  // It takes two signs of it, because a price read the wrong way round is wrong for every dish on the page.
  return yes > 3 && no <= yes / 5 ? true : no > 1 && yes <= no / 5 ? false : null;
}

/** The price of the dish on line `j`, and the last line it takes to say so. */
function priceAt(lines, j, way) {
  const next = lines[j + 1], money = alone(next);
  if (way === true) return alone(lines[j - 1]) !== null && alone(lines[j - 2]) === null ? [alone(lines[j - 1]), j - 1] : null;
  // Right under the name, and nothing right above it: that's this dish's, in any order.
  if (money !== null) return (way === false || alone(lines[j - 1]) === null) && alone(lines[j + 2]) === null ? [money, j + 1] : null;
  if (way === false && tells(next) && !ENDS.test(next)) for (const k of [j + 2, j + 3]) { if (alone(lines[k]) !== null) return alone(lines[k + 1]) === null ? [alone(lines[k]), k] : null; if (!tells(lines[k])) return null; }
  return null;
}

/** A dish by its name as the menu has it, with its price when there's no doubt about it, and the menu's own words for both. Null when it isn't on the menu. */
export function onMenu(text, dish) {
  const all = text.split('\n').map(l => l.trim()), at = all.flatMap((l, i) => l && !CODES.test(l) && !/^\+/.test(l) ? [i] : []), lines = at.map(i => all[i]), want = letters(dish);   // "+ fries $4" is an extra, not the dish
  // The page's own words, with whatever stood between them, and never too few to be sure of.
  const quote = (from, to) => { let a = at[from], b = at[to]; const said = () => all.slice(a, b + 1).filter(Boolean).join('\n'); while (letters(said()).length < 8 && b < all.length - 1) b++; while (letters(said()).length < 8 && a > 0) a--; return said(); };
  if (want.length < 3) return null;
  const whole = lines.flatMap((l, i) => { return [ENDS.exec(l)?.[1] ?? l, packed(l)?.[0] ?? ''].map(letters).some(h => h === want || (h.startsWith(want) && CODES.test(h.slice(want.length)))) ? [i] : []; }), way = above(lines), found = [];
  for (const j of whole) {
    const own = ENDS.exec(lines[j]), one = packed(lines[j]), p = one ? [one[1], j] : own ? ((lines[j].match(ANY) ?? []).length < 2 ? [own[2], j] : null) : priceAt(lines, j, way);
    if (p) found.push({ line: lines[j], price: p[0], quote: quote(Math.min(j, p[1]), Math.max(j, p[1])) });
  }
  // The same dish twice, for two prices, is lunch and dinner. Nobody can say which.
  if (found.length && found.every(f => cents(f.price) === cents(found[0].price))) return found[0];
  const j = whole[0] ?? lines.findIndex(l => ` ${letters(l)} `.includes(` ${want} `));
  return j < 0 ? null : { line: lines[j], price: null, quote: quote(j, j) };
}

/** The dishes a menu names on a line together with their price. */
export const dishesOn = text => [...new Set(text.split('\n').map(l => l.trim()).flatMap(l => { const n = packed(l)?.[0] ?? ENDS.exec(l)?.[1]?.trim(); return n && n.length < 60 && onMenu(text, n)?.price ? [n] : []; }))];
/** How many prices a page has on it. A handful makes it a menu. */
export const priced = text => text.split('\n').filter(l => { const s = l.trim(); return alone(s) !== null || (/\s[-\u2013\u2014|]\s?[$€£]/.test(s) && packed(s) !== null) || (ENDS.test(s) && !/\b(to|till|until|at|from|open|suite|floor|since|route|no)\.? \d+$/i.test(s)); }).length;
/** Where the menu is, of the pages somebody links to: one that's called that first, and never the gift cards or the catering. */
export const toMenu = links => {
  const says = l => `${l.words} ${new URL(l.url).pathname}`.replaceAll(/[-_/]/g, ' '), good = links.filter(l => /\b(menus?|food|eat|dinner|lunch|brunch|breakfast|drinks)\b/i.test(says(l)) && !/\b(gift|cater\w*|events?|private|careers?|jobs|delivery|allerg\w+|kids|wine list)\b/i.test(says(l)));
  return good.find(l => /\bmenus?\b/i.test(says(l))) ?? good[0] ?? null;
};
const cased = s => /\p{Ll}/u.test(s) ? s : s.toLowerCase().replace(/\p{L}/u, c => c.toUpperCase()), within = (s, most) => s.length <= most ? s : s.slice(0, s.lastIndexOf(' ', most)).replace(/[\s,;:&-]+$/, '').replace(/ (with|and|of|in|the|a)$/i, '');
/** A treat as it goes on a sign: its name, what it costs, and the menu's words for both. Null when it isn't on the menu. `money` is for a page that writes "9.50" and nothing else. */
export function onSign(text, dish, money = '') {
  const m = onMenu(text, dish); if (!m) return null;
  const whole = (packed(m.line)?.[0] ?? ENDS.exec(m.line)?.[1] ?? m.line).trim(), name = cased((letters(whole) === letters(dish) ? whole : dish).replaceAll('\u2014', ', ').trim()), thing = within(name.split(/ with | \(|, | \| | \/ /)[0], 32);
  const price = m.price?.replace(/\s/g, ''), cost = price ? `, ${/^\d/.test(price) ? (/[$\u20ac\u00a3](?=\s?\d)/.exec(text)?.[0] ?? money) : ''}${price}` : '';
  return { kind: 'taste', thing, line: `${name.length + cost.length < 72 ? name : thing}${cost}.`, quote: m.quote };
}

// Whether it's food at all. Admission, a class and a mug in the gift shop have prices too, and a calendar is full of numbers, so a page is only a menu when what's next to its prices is something to eat or drink.
const EDIBLE = /\b(?:soups?|broth|chowder|bisque|salads?|slaw|sandwich(?:es)?|burgers?|cheeseburgers?|hot ?dogs?|paninis?|wraps?|subs?|blt|club|reuben|noodles?|ramen|udon|pho|lo mein|pad thai|pastas?|spaghetti|ravioli|lasagna|fettuccine|linguine|penne|rigatoni|mac|alfredo|marinara|pesto|pizzas?|calzones?|pepperoni|tacos?|burritos?|quesadillas?|enchiladas?|nachos|tamales?|fajitas?|carnitas|asada|al pastor|guacamole|salsa|queso|chips|fries|tots|rings|wings?|tenders|nuggets|chicken|beef|pork|lamb|duck|turkey|ham|bacon|sausages?|chorizo|brisket|ribs?|steaks?|sirloin|ribeye|meatballs?|meatloaf|fish|salmon|tuna|cod|tilapia|catfish|trout|shrimp|prawns?|crabs?|lobster|oysters?|clams?|mussels?|scallops?|calamari|squid|octopus|sushi|sashimi|nigiri|tempura|teriyaki|rolls?|dumplings?|gyoza|wontons?|bao|curry|curries|masala|tikka|korma|vindaloo|naan|paneer|samosas?|biryani|dal|rice|risotto|beans?|lentils?|hummus|falafel|gyros?|kebabs?|kabobs?|shawarma|pita|tofu|tempeh|eggs?|omelets?|omelettes?|benedict|pancakes?|waffles?|french toast|granola|oatmeal|yogurt|parfait|toast|bagels?|biscuits?|gravy|croissants?|scones?|muffins?|donuts?|doughnuts?|buns?|bread|baguette|focaccia|cheese|cheddar|mozzarella|feta|brie|goat cheese|cream|butter|sauce|aioli|garlic|onions?|tomato(?:es)?|potato(?:es)?|mushrooms?|spinach|kale|lettuce|avocado|peppers?|corn|carrots?|broccoli|vegetables?|veggies?|fruit|berr(?:y|ies)|strawberr(?:y|ies)|blueberr(?:y|ies)|apples?|lemon|lime|mango|banana|coconut|peanuts?|almonds?|pecans?|walnuts?|honey|maple|cakes?|cheesecake|pies?|tarts?|cobbler|brownies?|cookies?|pudding|custard|tiramisu|flan|churros?|ice cream|gelato|sorbet|sundaes?|milkshakes?|shakes?|chocolate|vanilla|caramel|candy|popcorn|pretzels?|coffee|espresso|lattes?|cappuccinos?|americano|mocha|macchiato|cold brew|tea|chai|matcha|juices?|lemonade|sodas?|cola|smoothies?|kombucha|beers?|ales?|ipa|lagers?|pilsner|stout|porter|ciders?|wines?|chardonnay|merlot|pinot|cabernet|sauvignon|prosecco|champagne|mimosas?|sangria|margaritas?|martinis?|mojitos?|cocktails?|whiskey|bourbon|vodka|gin|rum|tequila|mezcal|appetizers?|entr[eé]es?|desserts?|sides|platters?|bowls?|grilled|fried|roasted|baked|braised|smoked|saut[eé]ed|crispy|marinated|served)\b/i;
const TICKETS = /\b(?:admission|adults?|seniors?|child(?:ren)?|youth|students?|military|members?(?:hip)?|non-?members?|tickets?|passes|per (?:person|child|month|week|hour|session|class)|registration|fee|rentals?|deposit|guests?|vip|session|class(?:es)?|lessons?|workshops?|donat\w+|shipping)\b/i;
/** Whether a page's prices are for food and drink. Each price counts for what's within two lines of it: a dish has its description there, and a ticket says who it's for. */
export const isMenu = text => {
  const all = text.split('\n').map(l => l.trim()).filter(Boolean); let food = 0, other = 0;
  all.forEach((l, i) => { if (!priced(l)) return; const by = all.slice(Math.max(0, i - 2), i + 3).join(' '); if (EDIBLE.test(by)) food++; if (TICKETS.test(/\p{L}{3}/u.test(l) ? l : `${all[i - 1]} ${l}`)) other++; });
  return food >= 4 && food > 2 * other && food * 4 >= priced(text);
};
const OUTING = /\b(?:museums?|galler(?:y|ies)|art|arts|paintings?|sculptures?|murals?|exhibits?|exhibitions?|gardens?|parks?|plants?|flowers?|trees?|birds?|zoo|aquarium|animals?|cats?|dogs?|music|bands?|concerts?|jazz|blues|opera|orchestra|symphony|dance|dancing|ballet|theat(?:er|re)|plays?|shows?|movies?|films?|cinema|comedy|improv|books?|bookshops?|bookstores?|library|poetry|reading|chess|games?|arcade|bowling|climb(?:ing)?|bouldering|skat(?:e|ing)|swim(?:ming)?|yoga|gym|sports?|tennis|golf|soccer|basketball|baseball|hik(?:e|es|ing)|walks?|views?|sunset|stars|planetarium|science|histor(?:y|ic)|architecture|church|pottery|ceramics|knitting|sewing|crafts?|painting|drawing|photograph(?:y|s)|class|classes|workshops?|records?|vinyl|antiques?|thrift|clothes|shoes|toys|plant shop|flower shop|festival|fair|tours?)\b/i;
const HUNGRY = /\b(?:eat|drink|dinner|lunch|brunch|breakfast|supper|snack|hungry|thirsty|parched|hot|cold|warm|steaming|sweet|salty|spicy)\b/i;
/** Whether their words name something to eat or drink, or how they'd like it. */
export const namesFood = want => EDIBLE.test(want) || HUNGRY.test(want);
/** Whether somebody is out for something to eat or drink. The phone doesn't say, so it's told from their words: a museum isn't, whatever its café sells. */
export const isFood = want => want !== 'a visit' && (!OUTING.test(want) || namesFood(want));

// ---- The whole menu, for a place's card. A phone wants to know whether somewhere has tacos, and no dish is ever called that: it's "Al pastor", under a heading "Tacos". So here it's every dish, with the part of
// the menu it's in, and lines alone don't say what belongs together. It goes by how the page is built instead (`walk` in server/visible.mjs): a price belongs to what's in the same box.
const AMOUNT = '\\d{1,3}(?:[.,]\\d{1,2})?|[.,]\\d\\d', UNIT = '(?![\\d%/:]|\\.\\d|[ -]?(?:oz|pcs?|pieces?|inch(?:es)?|in|ct|count|lbs?|ml|g|min|minutes|people|slices?|k?cal(?:ories)?|st|nd|rd|th|am|pm|years?|yrs?|days?|hours?|hrs?|locations?|items?)\\b|["\\u201d])';
const COST = new RegExp(`[$€£]\\s?(${AMOUNT})(?![\\d,])|(?<![\\p{L}\\d.,/$#-])(${AMOUNT})${UNIT}`, 'giu'), FLOOR = /\b(?:from|starting|up to|under|over|add|extra|sale|was|save|off)\b|\+\s?[$€£]?\s?\d|^\s*\+|\d\s?\+/i;
// How much of something there is, or how it comes. By itself none of that is a dish: "One", "Large", "12 oz", "By the glass", "Cup or bowl".
const MUCH = /(?:\d+(?:[./\u2044]\d+)?|[\u00bd\u00bc\u00be\u2153]|\b(?:one|two|three|four|five|six|half|quarter))\)?[\s-]?(?:(?:oz|ounces?|pcs?|pieces?|count|ct|lbs?|pounds?|ml|cl|liters?|litres?|inch(?:es)?|in|scoops?|slices?|gallons?|pints?|quarts?|dozen|pack|cuts?|people|persons?)\b|["\u201d\u2033])|\(\d{1,2}\)|\b(?:serves|feeds)\s+\d+(?:\s?[\u2013-]\s?\d+)?/gi;
const HOW = /\b(?:one|two|three|four|five|six|ten|twelve|small|medium|large|regular|reg|sm|med|lg|mini|personal|individual|family|jumbo|junior|jr|tall|grande|venti|extra|xs|s|m|l|x|xl|xxl|half|full|whole|quarter|rack|pan|tray|portion|servings?|cup|bowl|glass|bottle|btl|gls|can|draft|draught|pint|quart|gallon|pitcher|carafe|growler|liter|litre|single|double|triple|scoop|slice|pie|piece|pcs?|dozen|each|ea|per|person|side|order|entree|plate|platter|sandwich|wrap|basket|combo|snack|pound|lb|oz|inch|hot|iced|decaf|kids?|child|children|adults?|seniors?|students?|(?:non-?)?members?|or|and|a|an|the|by|of|for|only|now|usd|price|make it|market|size)\b/gi;
const BY_WEIGHT = /\d\s?(?:\/|per|an?)\s?(?:lb|pound|oz|ounce|kg|kilo)s?\b/i;   // what a pound of it costs isn't what somebody pays for one
const sized = l => l.length < 40 && !/[\p{L}\d]/u.test(l.replace(MUCH, ' ').replace(HOW, ' ')) && /[\p{L}\u201d"\u2033]/u.test(l.replace(/\b(?:or|and|an?|the|by|of|for|only|now)\b/gi, ' '));
/** What a line that's only about money says, in cents: every amount on it, and none for a price that only starts there. Null for a line with more to say. */
export function costs(l) {
  if (/^\W*(?:mp|mkt|market(?: price)?)\W*$/i.test(l)) return []; if (l.length > 120 || !/\d/.test(l)) return null; const amounts = s => [...s.matchAll(COST)].map(m => Math.round(Number((m[1] ?? m[2]).replace(',', '.')) * 100)), only = s => !s.replace(COST, ' ').replace(FLOOR, ' ').replace(HOW, ' ').replace(/[^\p{L}\d]+/gu, '');
  const s = l.replace(MUCH, ' '), all = amounts(s); if (all.length && l.length <= 60 && only(s)) return FLOOR.test(l) || BY_WEIGHT.test(l) ? [] : [...new Set(all)];
  // "Small $5 | Medium $8 | Tray for ten $35": two of them are sizes, so all of it is.
  const each = s.split(/[|;/\u2022\u00b7]|,\s/).filter(part => /\p{L}/u.test(part) && amounts(part).length === 1 && only(part)); return each.length > 1 ? [...new Set(all)] : null;
}
// A dish and its price on one line: with the money's sign, or behind a row of dots or a bar. A number after nothing but a space is a page, a suite or a bus more often than a price.
const SIZE = '(?<=[\\s.|:-])\\(?(?:\\d{1,2}(?:\\s?(?:pcs?|pieces?|oz|ct|count|inch|in|["\\u201d]))?|small|medium|large|sm|med|lg|s|m|l|xl|half|full|whole|cup|bowl|glass|bottle|single|double|slice)\\)?[\\s:-]+', signed = size => new RegExp(`^([^$€£]{2,90}?)[\\s.\\u2026\\u00b7_|:\\u2013\\u2014-]*(?<![\\d.,+]|\\+ )(${size}[$€£]\\s?(?:${AMOUNT}).*)$`, 'iu');
const TAIL = signed(''), SIZED = signed(SIZE), BARE = new RegExp(`^(.{2,90}?)\\s?(?:\\.{3,}|\\u2026+|(?:\\s\\.){3,}|(?<!\\d)\\s[\\u2013\\u2014-]|\\s?\\|)\\s*((?:${AMOUNT})(?:\\s?/\\s?(?:${AMOUNT}))*)$`, 'u');
// "Pinot noir 9 | 34" has two prices, and "3 / $9" is for three. Behind "Combo" and "Dinner for" a number is part of the name.
const ADDS = /^\W*(?:add|extra|sub|make|upgrade)\b/i, LEFT_OVER = /^(.*\p{L}\S*)(?:\s+\d{1,3}(?:[.,]\d{1,2})?(?:\s*\/)?)+\s*$/u, COUNTS = /\b(?:combo|specials?|set|option|menu|meal|box|platter|plate|roll|course|number|no\.?|nr\.?|lunch|dinner|bento|party|for|serves|pack)\s+#?\d+\W*$/i;
// "50¢" is half a dollar, and read like any other number it would be fifty of them. What's added behind a price, "Coffee 4 (add oat milk 50¢)", is what something more would cost, and never the coffee.
const COINS = /(?<![\d.,$€£])(\d{1,2})\s?(?:¢|cents?\b)/giu, MORE_FOR = /\s*\(\s*(?:(?:add|extra|plus|sub)\b|\+)[^()]*\)|(?<=\p{L}\W{0,3}\d[\d.,]{0,5})[\s,;|\u2013\u2014-]+(?:add|extra|plus|sub)\b.*$/giu;
const inDollars = l => /\d/.test(l) && l.length < 300 ? l.replace(COINS, (_, n) => `$0.${n.padStart(2, '0')}`).replace(MORE_FOR, '') : l;
// "PORK DUMPLINGS (5) 12", "Calzone 15." and "Cornbread \u2022 14". Many menus leave the money's sign out, and one line alone can't say whether its number is a price, so it takes several of them (`numbered`).
const ENDING = new RegExp(`^(?=.*?\\p{L}{2}.*\\d)(.+?)(?=[\\s,|/\\u00b7\\u2022])(?<!\\b(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?|(?:mon|tues?|wednes|thurs?|fri|satur|sun)(?:day)?s?)\\.?)[\\s,|/\\u00b7\\u2022]+((?:${AMOUNT})(?:\\s?[/|]\\s?(?:${AMOUNT}))*)\\.?\\W*$`, 'iu');
function onOne(l) {
  if (l.length > 160) return null; const asks = /^(.{2,90}?)[\s.\u2026|:\u2013\u2014-]+(?:MP|M\/P|MKT|(?:[Mm]arket|MARKET|[Mm]kt\.?) (?:[Pp]rice|PRICE))\W*$/u.exec(l); if (asks && /\p{L}{2}/u.test(asks[1])) return [asks[1], []]; const m = (l.match(/[$€£]/g)?.length > 1 ? SIZED.exec(l) : null) ?? TAIL.exec(l) ?? BARE.exec(l); if (!m || !/\p{L}{2}/u.test(m[1]) || /\([^)]*$/.test(m[1])) return null;
  // Another price in brackets is another size. One after a comma is what something more would cost.
  const said = m[2].replace(/\s*\([^()]*(?:\p{L}{3}|[$€£])[^()]*\)/gu, ' ').replace(/\((\d{1,2})\)/g, ' '), all = costs(said.trim()) ?? costs(said.split(/,(?!\d{3})|[;(]| [\u2013\u2014-] /)[0].trim()), name = m[1].replace(/\s+(?:starting at|starts at|from|as low as)\W*$/i, '');
  const two = /[|/]/.test(l.slice(m[1].trimEnd().length - 1, l.length - m[2].length)) && !COUNTS.test(m[1]) && LEFT_OVER.exec(m[1]); if (two) return [two[1], []];
  return all && [name, name === m[1] && !/\([^()]*[$€£][^()]*\)/.test(m[2]) ? all : []];
}
// What a page says about itself: what somebody presses there, and since when it's like this, "(Updated 12/23)".
const BUTTON = /^\W*(?:(?:last|recently|menus?|lists?|prices|page)\W+)*(?:updated|revised)\b|^\W*(?:(?:add to (?:cart|bag|order|wishlist)|order(?: now| online| here)?|(?:buy|shop) now|(?:read|learn|show) more|sold out|(?:in|out of) stock|notify me|customize|image|view|details|more|quick view|(?:select|choose) options)\W*)+$/i, EXTRA = /^\W*(?:add|additional|any|each|sub(?:stitute)?|extra|with|choose|choice|pick|make (?:it|any|them|yours)|upgrade|plus|includes?|served|optional|your choice|ask|today|get|enjoy|available|notes?)\b|\badd[- ]?ons?\b|\b(?:for|just|only|at|with|from|to|of|and|or|is|are|the|suite|ste|page|starting|price|total|price per|add|extra)$/i;
// A part of the menu is no dish either, whatever it costs, and nor is what a shop's software writes beside one.
const NOT_FOOD = /^\W*(?:open(?![- ]?face)|closed|from|back to|suite|reservations?)\b|(?:mon|tues|wednes|thurs|fri|satur|sun)days?\W*(?:$|[:\u2013\u2014-] )|\bpdf\b|\+\s?[$€£]?\d{1,2}(?:\.\d\d)?\W*$|^\W*(?:mon|tues?|wednes|thurs?|fri|satur|sun(?!-dried))(?:day)?s?\b|^\W*(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\W*(?:\d{1,2}(?:st|nd|rd|th)?\W*)?$|^(?:our )?(?:menus?|food|home|cart|checkout|total|subtotal|tax|tip|gift cards?|delivery|pickup|hours|price|item|description|quantity|search|filter|sort|quick links|locations?)\W*$|^(?:toppings|dressings|sauces|sides|drinks|desserts|beverages|appetizers|starters|entrees|mains|extras|kids(?: menu)?|breakfast|brunch|lunch|dinner|supper|happy hour|specials)$|^all \w+s$|(?:&|\band) (?:more|others?|extras)$|^(?:make|build|create) (?:your own|it)$|\breviews?\b|^\d+\.\d\d\b|\bcatering\b|\d\s?% off\b|^(?:qty|page|photos? by|tax)\b|\btrucks?(?: visits?| rentals?| bookings?)?$|\b(?:t-?shirts?|hoodies?|sweatshirts?|tote bags?|(?<!\bpot[\s-])stickers?|gift (?:cards?|certificates?)|corkage(?: fee)?|(?:service|delivery|cutting) (?:fee|charge))\W*$/i, ADDRESS = /^\W*\d+ .*\b(?:st|ave|avenue|street|rd|road|blvd|boulevard|drive|dr|way|lane|hwy)\b/i;
// The name of nothing, neither of a dish nor of a part: somebody's account or address, the cookies of a website, what they'd like to be given, and who cooks there, unless it's "Chef salad".
const NOTHING = /^\W*[@#]\p{L}|@\w+\.|\b(?:www\.|https?:)|\.(?:com|net|org)\b|\b(?:necessary|performance|function\w+|targeting|advertising|analytic\w*|marketing|media|party|tracking|essential|preference|statistic\w*) cookies\b|\bcookies? (?:policy|settings|preferences|notice|consent|list)\b/iu, GIVEN = /\b(?:donat\w+|wish ?lists?|(?:items?|most|still|always|urgently|currently) (?:needed|wanted)|needs? list|food (?:drive|bank|shelf|pantry)|potluck|non-?perishables?)\b/i,
  STAFF = /^\W*(?:(?:executive|head|sous|pastry|guest) )*(?:chef|baker|owner|proprietor|founder|manager|bartender)s?\b(?!['\u2019]| special)/i, nothing = l => NOTHING.test(l) || GIVEN.test(l) || (STAFF.test(l) && !EDIBLE.test(l));
const CALORIES = /[\s,|(\u2013\u2014-]+\d{2,4}(?:\s?[\u2013/-]\s?\d{2,4})?\s?(?:k?cals?|calories)\.?\)?$/i;
// "V, GF" behind a name says who can eat it, "6.5% ABV" how strong it is, and a period in "St. Louis ribs" ends no sentence.
const STRONG = /(?:[\s,|/(\u2013\u2014-]+(?:abv:?\s*)?\d{1,2}(?:\.\d+)?\s?%(?:\s?(?:abv|alc[a-z./ ]*))?\)?|[\s,|/(\u2013\u2014-]+\d{1,3}\s?ibu\)?)+$/i, DIET = /[\s,/|&+\u00b7\u2022-]+(?:VGN?|VGO|VE|V|GF[AO]?|DFO?|NF)(?:[\s,/|&+\u00b7\u2022-]+(?:VGN?|VGO|VE|V|GF[AO]?|DFO?|NF|N|S|D|E|P|H))*\W*$/u, SHORT = /\b(?:st|pt|mt|ft|dr|mrs?|ms|jr|sr|vs|approx|oz|lbs?|pcs?)\./gi;
/** What somebody calls something on a menu, as it goes on a card: without its number, its marks and its capitals. Null when it isn't a name. */
const partName = remembering(l => {
  if (l.length > 160 || ADDRESS.test(l) || nothing(l) || /\b(?:is|are|was|were|will|comes?|added to|available|subject to|may (?:be|change|vary))\b|^["\u201c](?:\S+ ){2,}\S+["\u201d](?:$| ?[\u2013\u2014-])|^\p{Lu}\p{Ll}+ \p{Lu}\.$/iu.test(l) || (/[\p{L}\d]{2}[.!]\W*$/u.test(l) && l.split(' ').length > 5)) return null; let s = l.replace(/\p{Extended_Pictographic}/gu, '').replace(/^\s*(?:[([][^()[\]]{1,20}[)\]]\s*)+(?=\S)/u, '').replace(/^[^\p{L}\d"\u201c]+/u, '').replace(/^(?:[Nn][Ee][Ww]!+|NEW[:\u2013\u2014-]?(?=\s+\p{Lu}\p{Ll}))[\s:\u2013\u2014-]*/u, '').replace(/^(?:#?\d{1,3}[.)]?|\p{Lu}{1,2}-?\d{1,3}[.):])\s+(?=\p{Lu})/u, '');
  for (let was; was !== s;) { was = s; s = s.replace(STRONG, '').replace(CALORIES, '').replace(/[\s*:;,.|/\u00b7\u2022\u2026\u2013\u2014_~\u2122\u00ae-]+$/u, '').replace(/\s*[$€£]\s?\d{1,3}(?:\.\d\d)?$/u, '').replace(/\s*[([][^()[\]]{0,40}[)\]]$/u, '').replace(DIET, '').replace(/\s+(?:gf|vg|vgo|gfo|df|nf|new!*)$/i, '').replace(/(?<=\p{Lu}.*)\s+(?:gluten|nuts?|dairy|eggs?|soy|shellfish|vegan|vegetarian|spicy)$/u, ''); }
  s = cased(s.replace(/\s+/g, ' ').replace(/\s*\u2014\s*/g, ', ')).replace(/^\p{Ll}/u, c => c.toUpperCase()).replace(/\b(?:blt|bbq|pb&j)\b/gi, w => w.toUpperCase());
  return s.length > 2 && /\p{Script=Latin}{3}/u.test(s) && !/[.!?]\s\p{Lu}/u.test(s.replace(SHORT, '')) && !CODES.test(s) && !BUTTON.test(s) && isName(s) ? s : null;
});
// What follows a name on its line: "Corn chowder \u2013 sweet corn, chives", "Miso soup *has soy in it", and all the sizes it comes in. One word more, "Pork bun \u2013 steamed", is which one it is. A mark that some menus put behind it says who can't eat it.
const NOTE = /(?<!\s\p{L})(?:\s[\u2013\u2014-]|:)\s+(?=\p{Ll}{2}\S*\s+\S).*$|\s\*\s?\p{L}.*$/u, MARKS = /(?![\u2122\u00ae])[\p{So}\u00a4\u2020\u2021\u00a7]/gu, ALL_SIZES = new RegExp(`(?:[\\s,/|&-]*(?:${MUCH.source})){2,}\\W*$`, 'iu');
/** The same for a dish, which "Drinks", "Two", "Add bacon" and "Suite 210" aren't. */
export const dishName = l => { const s = partName(l.replace(MARKS, ' ').replace(NOTE, '').replace(ALL_SIZES, '')); return s === null || noDish(l) || noDish(s) || VAGUE.test(s) ? null : s; };
// What stands on a picture or above a name to praise it. Under a heading's look the same words name a part.
const BADGE = /^\W*(?:new|sale|hot|popular|featured|signature|seasonal|recommended|trending|spicy|vegan|vegetarian|veggie|gluten[- ]free|dairy[- ]free|contains nuts|limited(?: time)?(?: only)?|best ?sellers?|(?:chef|staff|house|customer|crowd|fan|our)(?:['\u2019]?s)? (?:pick|choice|special|favou?rite)s?|favou?rites?|most (?:popular|ordered|liked)|must[- ]try|#\s?\d+ most liked)\W*$/i;
const DATED = /\b(?:jan|feb|mar|apr|may|june?|july?|aug|sept?|oct|nov|dec)[a-z]*\.? \d|\b(?:every|mon|tues|wednes|thurs|fri|satur|sun)day\b.*\d|\d\s?[ap]\.?m\b/i, noDish = s => sized(s) || EXTRA.test(s) || NOT_FOOD.test(s) || DATED.test(s);
const NAMED = /(?:food|dish|menu|item|product|meal|price-list)[\w-]*(?:title|name|label|heading)|^h[2-6] |^(?:strong|b|dt) |^a /, SIDELINE = /^\W*(?:add|add[- ]?ons?|additions?|extras?|toppings?|upgrades?|make it an? \w+|choose|choices?|pick|options|substitutions?|modifiers?|dressings?|(?:build|create|make|design) your own|step \d|bases?|proteins?|ingredients?|sauces?|crusts?)\b|\b(?:ingredients|choices|options|add[- ]?ons?|toppings)\W*$/i;
// What a menu calls its parts. Where several of the names on a page are that, they're its headings.
const PARTS = /^\W*(?:our |the |fresh |hot |cold |side )*(?:soups?|salads|sandwiches|subs|wraps|burgers|pizzas|pastas?|appetizers|starters|sides?|side orders|desserts?|sweets|drinks|beverages|breakfast|brunch|lunch|dinner|specials|entr[e\u00e9]es|mains|tacos|burritos|quesadillas|platters|combos|toppings|sauces|dressings|extras|(?:kids|family) (?:menu|meals))\W*$/i;
// "NOODLES - Served with a soup" is a part that's called "Noodles".
const REMARK = /(?<=^[^\p{Ll}]{3,40})\s[-\u2013\u2014]\s+\p{Lu}?\p{Ll}.*$/u;
// "Kids 9 each" is a part that's called "Kids".
const EACH = /[\s:,|\u2013\u2014-]+[$€£]?\s?\d{1,3}(?:[.,]\d{1,2})?\s?(?:each|ea|apiece|pp|per (?:person|guest))\W*$/i;
// How an element is called whose number isn't money.
const COUNTED = /(?:^|[ _-])(?:icons?|ratings?|reviews?|stars?|calories|kcal|count|qty|quantity|page|step|number|num|index|abv|ibu)(?![a-z])/i;
const flat = all => [...new Set(all.flat())], LINES = 4000, ALL = /\beach\b|\ball\b|\bany\b|\bper (?:person|guest)\b/i;

// ---- Which part of a menu each dish is in, told by how the page is built: a heading looks unlike the dishes and stands over some of them. Where nobody could say which heading that is, there's none, because a side salad
// without a part is no mistake, and one under "Something sweet" is.
const HEADS = /^(?:h[1-6]|summary|caption|legend) |[ _-](?:heading|section|category|headline|group|accordion-(?:button|header|toggle))|title/, ASIDE = /desc|sub-?(?:title|head|text)|note|intro|(?<!^)caption|kicker|eyebrow|tagline|blurb/, MARKED = /^(?:strong|b|th|u) /;
const VAGUE = /^\W*(?:our |the |full |main |food |see |view )*(?:menus?|food|home|welcome|order(?: online| now)?|online ordering|about(?: us)?|our (?:story|farm|team|history)|items?|products?|all|shop|specials? menu)\W*$/i;
const BROUGHT = /^(?!.*(?:&|\band\b|[,/+|]).*\bcater)(?=.*\bcatering\b)|^\W*(?:party|catering) (?:trays?|platters?|packages?)\b/i, BESIDES = /^(?:\W*(?:(?!main )[\w'\u2019-]+ ){0,3}(?:blog|news|reviews|testimonials|gallery|photos|careers|jobs|team|events?|classes|workshops|tours|merch(?:andise)?|gift cards?|cookbooks?|subscriptions?|community|partners|farms|suppliers|awards|rewards|(?<!\w )recipes|private (?:parties|dining))\W*(?:&|\band\b|$))+$/i;   // to somebody's house, so it isn't on the menu. "Menu & catering" is over both. And what else a website is about, right below its heading
// The place's own name on its menu: as it is, its first two words, or with what kind of house it is. "Kettle Corn" at The Kettle is something else.
const HOUSE = /^(?:restaurants?|cafe|kitchen|bistro|lounge|bakery|roaste(?:rs?|ry)|pub|tavern|eatery|diner|deli|pizzeria|trattoria|taqueria|creamery|brewery|brewing|taproom|steakhouse|house|shop|store|company|co|inc|llc|room|grill|market|stand|cart|truck|hall)$/;
const itself = (line, name, priced) => { const words = s => letters(s).split(' ').filter(w => w && !/^(?:the|and|of|at|welcome|to)$/.test(w)), its = words(line), own = words(name); return own.length > 0 && its.length > 0 && ((its.some(w => HOUSE.test(w)) && its.some(w => own.includes(w)) && (its.every(w => own.includes(w) || HOUSE.test(w)) || (own.length > 1 && HOUSE.test(its.at(-1)) && own.every(w => its.includes(w))))) || (!priced && (its.length > 1 || own.length < 2) && its.every((w, k) => w === own[k]))); };
const COLUMN = /^\W*(?:items?|names?|dish|description|price|prices|cost|size|qty|quantity|calories)\W*$/i, TITLED = /^(?:\p{Lu}[\p{L}'\u2019-]*(?:, | & | and | or |\s|$))+$/u;
const ASKS = /^\W*(?:try|meet|explore|discover|shop|see|view|find|visit|join|follow|sign|book|reserv\w+|order|browse|welcome|download|call|now|made|voted|winner|proudly|private|how|why|what|when|where|who|open(?![- ]?face)|closed|hours)\b/i;
const PART = /\b(?:menus?|dish(?:es)?|specials?|kids|breakfast|brunch|lunch|dinner|appetizers?|starters?|plates|mains?|entr[e\u00e9]es?|sides?|sweets?|desserts?|drinks?|beverages?|signatures?|favou?rites|classics?|snacks?|bites|treats|bowls|greens|handhelds?|share\w*|pastr(?:y|ies)|plats?)\b/i, BOTH = /^[^,]*\p{L}{3}s (?:&|and|\+) (?:\p{L}+ )*\p{L}{3,}s\W*$/iu;   // "Baked goods & candies"
const tally = all => all.reduce((n, x) => n.set(x, (n.get(x) ?? 0) + 1), new Map()), level = s => +(/^h([1-6]) /.exec(s)?.[1] ?? 9), looksLikeHead = s => HEADS.test(s) && !ASIDE.test(s);

/** The line that names the part each dish is in, or null, for dishes that are in the order of the page. `sig` says how a line looks, `end` how far a heading there can reach, and `row` which row of a table it's in. `words` are the lines that say
 *  something, `inside` those that belong to a dish. `costs` tells whether a line has a price that isn't only for something extra, `can` whether its words could be a heading, `food` whether they name something to eat, and `side` whether what's under them is only what goes on top. */
function partsOf(dishes, { lines, words, price, costs, inside, sig, end, row, can, food, side, plain, same }) {
  const is = new Set(dishes.map(d => d.i)), times = tally(dishes.map(d => sig(d.i))), often = i => times.get(sig(i)) > 2, last = dishes.at(-1)?.i ?? 0, next = new Int32Array(last + 1), could = [], rows = new Map(), before = new Map(), marked = plain && dishes.some(d => MARKED.test(sig(d.i)));
  for (let i = last, to = -1; i >= 0; i--) { next[i] = to; if (is.has(i)) to = i; }
  for (let i = 0, was = -1; i < last; i++) {
    if (is.has(i)) was = i; if (is.has(i) || !words[i] || inside.has(i)) continue;
    if (!often(i) && (looksLikeHead(sig(i)) || (!marked && MARKED.test(sig(i)))) && !COLUMN.test(lines[i])) { could.push(i); rows.set(sig(i), [...rows.get(sig(i)) ?? [], i]); before.set(i, was); } was = i;
  }
  // The one title over a page with other headings on it, "The whole menu", is for no part of it.
  const title = i => level(sig(i)) < 2 && rows.size > 1 && rows.get(sig(i)).length < 2 && /\bmenus?\b/i.test(lines[i]);
  const says = i => can(i) && !ASKS.test(lines[i]) && (looksLikeHead(sig(i)) || !/[.,;]/.test(lines[i]) || TITLED.test(lines[i])), share = (all, more = () => false) => all.filter(i => PART.test(lines[i]) || more(lines[i])).length / all.length;
  // Two kinds that always come together are a heading and what's said about it: "Buns" and "Two to a plate", or "Soups" and then, much bigger, "Warm up with us". It's the bigger one, unless it's the other that says what's there.
  const said = new Set(), named = new Map(), small = new Set(), taken = new Set(), unclear = new Set(), about = i => sig(i).split(' ', 3).join(' '); for (const [s, all] of rows) {   // the first words of how it looks, because the one over each part often has a colour of its own
    const pairs = all.map(i => [before.get(i), i]).filter(([b]) => b >= 0 && !is.has(b) && sig(b) !== s && can(b) && !VAGUE.test(lines[b])), [[look, n] = []] = [...tally(pairs.map(([b]) => about(b)))].sort((a, b) => b[1] - a[1]); if (all.length < 2 || !(n >= all.length * 0.75)) continue;
    const both = pairs.filter(([b]) => about(b) === look), heads = both.some(([b]) => rows.has(sig(b))), under = heads && level(look) <= level(s), [big, less] = under ? [0, 1] : [1, 0], says = share(both.map(p => p[less]));
    if (under) said.add(s); else if (heads) for (const [b] of both) said.add(sig(b)); if (!(says >= 0.5 && says > share(both.map(p => p[big]), food))) continue;
    if (!under) small.add(look); for (const p of all.map(i => [before.get(i), i])) if (p[0] >= 0 && !is.has(p[0]) && about(p[0]) === look) { taken.add(p[less]); if (can(p[less])) named.set(p[big], p[less]); else unclear.add(p[big]); }
  }
  // Where the small ones say what's there, one without a big one says it as well.
  const alone = []; if (small.size) for (let i = 0; i < last; i++) if (words[i] && !is.has(i) && !inside.has(i) && !taken.has(i) && small.has(about(i))) alone.push(i);
  // The same heading again in another writing, such as "Dumplings" and "\u997a\u5b50", is one heading.
  const latin = i => /\p{Script=Latin}/u.test(lines[i]), twice = (i, k, all) => !latin(i) && ((k > 0 && latin(all[k - 1]) && next[all[k - 1]] > i) || (k + 1 < all.length && latin(all[k + 1]) && next[i] > all[k + 1]));
  const heads = [...could.filter(i => !said.has(sig(i))), ...alone].sort((a, b) => a - b).filter((i, k, all) => !twice(i, k, all)), none = new Set(), columns = new Set(), over = new Map();
  // Three of a kind right after one another are what somebody can choose from, or stand over columns. So are two in one row of a table. What's directly over them all still holds. Where only one of them could be a heading, it is, and the others tell about it.
  for (let a = 0; a < heads.length;) {
    let z = a; while (z + 1 < heads.length && sig(heads[z + 1]) === sig(heads[a]) && !words.slice(heads[z] + 1, heads[z + 1]).some((w, k) => w && !said.has(sig(heads[z] + 1 + k)))) z++;
    const all = heads.slice(a, z + 1), able = all.filter(can), up = heads[a - 1]; if (all.length > 1 && able.length === 1) { for (const i of all) if (i !== able[0]) columns.add(i); }
    else if (z - a > 1 || (z > a && row(heads[a]) >= 0 && row(heads[a]) === row(heads[z]))) for (const i of all) { none.add(i); if (a > 0 && next[up] > heads[z] && !none.has(up) && !words.slice(up + 1, heads[a]).some((w, k) => w && times.has(sig(up + 1 + k)))) columns.add(i); }
    a = z + 1;
  }
  // The first dish comes soon after its heading. After "Our breads" come the breads, and then something else.
  const soon = i => { let n = 0; for (let j = i + 1; j < next[i] && n < 6; j++) if (words[j] && !rows.has(sig(j))) n++; return n < 6; };
  // What comes after a heading looks like a dish, whether or not somebody could read it as one.
  const after = i => { let j = i + 1; while (j <= last && !words[j] && !is.has(j)) j++; return j <= last && times.has(sig(j)); };
  for (const [s, all] of rows) { const led = all.filter((i, k) => says(i) && next[i] > 0 && next[i] < (all[k + 1] ?? Infinity)).length, looks = all.filter((i, k) => says(i) && ((next[i] > 0 && next[i] < (all[k + 1] ?? Infinity)) || after(i))).length; if (led) over.set(s, all.length < 4 || looks * 3 >= all.length); }
  for (const i of alone) if (!over.has(sig(i))) over.set(sig(i), true);
  const open = [], out = new Map(), above = i => { let j = i - 1; while (j >= 0 && !words[j]) j--; return j; }; let k = 0, like = null, line = 0;
  for (const d of dishes) {
    for (; k < heads.length && heads[k] < d.i; k++) {
      // One that isn't clear still ends the reach of those before it: what comes after "Plus..." isn't in the part above that. Only one in a box of its own, such as "Extras", leaves the others as they are.
      const i = heads[k], to = end(i), up = open.at(-1); if (!over.has(sig(i)) || next[i] > to || columns.has(i)) continue;
      // One that looks like no other, says nothing about food and stands right below one of several, such as "Trivia night" below "Sandwiches", isn't a part. Further down nobody could say.
      const odd = up && rows.get(sig(up.i))?.length > 2 && rows.get(sig(i))?.length < 2 && !PART.test(lines[i]) && !food(lines[i]) && !side(lines[i]); if (odd && next[up.i] === next[i]) continue;
      while (open.length && (sig(open.at(-1).i) === sig(i) || (open.at(-1).to <= to && level(sig(open.at(-1).i)) >= level(sig(i))))) open.pop(); open.push({ i, to, fine: !odd && says(i) && !title(i) && !none.has(i) && !unclear.has(i) && (side(lines[i]) || (over.get(sig(i)) && soon(i))) }); like = null;
    }
    // A line that looks like a dish, costs nothing, and has other-looking ones after it, says what those are, and "Sandwiches" does whatever they look like. Several in a row stand over columns.
    for (; line < d.i; line++) if (!plain && !is.has(line) && words[line] && !inside.has(line) && often(line) && !same(line) && can(line) && (price[line + 1] === null || PARTS.test(lines[line])) && !/[,;]/.test(lines[line]) && !(open.at(-1)?.i > line)) { const j = above(line); like = (j >= 0 && !is.has(j) && sig(j) === sig(line)) || (sig(line) === sig(d.i) && lines.slice(line, d.i).some((_, k) => costs(line + k))) ? null : line; }
    if (like !== null && sig(like) === sig(d.i) && !PARTS.test(lines[like])) like = null; while (open.length && open.at(-1).to < d.i) open.pop();
    const top = open.at(-1); out.set(d, open.some(o => BROUGHT.test(lines[o.i])) || BESIDES.test(lines[top?.i] ?? '') ? -1 : like ?? (top?.fine && level(sig(top.i)) <= level(sig(d.i)) && sig(top.i) !== sig(d.i) ? named.get(top.i) ?? top.i : null));
  }
  return out;
}

// ---- The page itself.
/** The dishes somebody sees on a page, in order: [{ i, name, in, all }] with the line, the part of the menu, and every price it may have. `lost` is how many prices found no dish, and `plain` says that nothing on the page has one.
 *  `called` is whether this is the page their own website calls the menu. Only there, a list without prices is a menu. */
function seen({ lines: written, at: where, parents, marks }, { called, name: place }) {
  const lines = written.map(inDollars);
  const n = Math.min(lines.length, LINES), lo = new Int32Array(marks.length).fill(-1), hi = new Int32Array(marks.length), price = [], one = [], text = [], found = new Map(), placed = new Set(), inside = new Set();
  for (let i = 0; i < n; i++) for (let e = where[i], d = 0; e >= 0 && d < 64; e = parents[e], d++) { if (lo[e] < 0) lo[e] = i; hi[e] = i; }
  // A heading is one however its words are marked: <h3><strong>Soups</strong></h3> looks like an h3.
  const at = Array.from(where.slice(0, n)).map((e, i) => { for (let up = e, d = 0; up > 0 && d < 4 && lo[up] === hi[up]; up = parents[up], d++) if (/^h[1-6]\b/.test(marks[up] ?? '')) return up; return e; }), sig = i => marks[at[i]] ?? '', linked = i => /^a /.test(marks[where[i]] ?? '');
  for (let i = 0; i < n; i++) {
    // A line with prices in the middle says what something costs, and not which: "add chicken for $4".
    // A bare number in an icon's letters is an arrow or a star.
    const l = lines[i], head = /^\W*kids?\b/i.test(l) && looksLikeHead(sig(i)), all = head || (/^\W*\d+\W*$/.test(l) && !/[$€£]/.test(l) && /\bicons?\b/.test(marks[where[i]] ?? '')) ? null : costs(l), said = all ? null : onOne(l);
    // "Add shrimp", and right below it in the same box "to any salad | $5": the second half of a sentence is no name, and its price is for the first.
    const goesOn = said && i > 0 && where[i] === where[i - 1] && text[i - 1] && !one[i - 1] && /^\W*(?:on (?:top|the side|any|your)|to|and|or|of|for|per|from|in|into|by|at|as)\b/i.test(l), own = goesOn ? null : said; one.push(own); price.push(all ?? (goesOn ? said[1] : !own && /[$€£]\s?\d/.test(l) ? [] : null)); text.push(price[i] === null && l.length < 2000 && !CODES.test(l) && !BUTTON.test(l) && /\p{L}{2}/u.test(l));
  }
  // Such numbers are prices when nothing else beside them is, and when they don't go up one by one. Where most are over a hundred, they're calories.
  const numbered = []; for (let i = 0; i < n; i++) { const m = text[i] && !one[i] && lines[i].length < 90 && /\d\W*$/.test(lines[i]) && !COUNTS.test(lines[i]) ? ENDING.exec(lines[i]) : null; if (m) numbered.push([i, m[1], m[2].split(/[/|]/).map(a => Math.round(Number(a.trim().replace(',', '.')) * 100))]); }
  if (numbered.length > 2 && numbered.length > price.filter((p, i) => p?.length || one[i]?.[1].length).length && !numbered.every(([, , [a]], k) => a === 100 * (k + 1))) { const heavy = numbered.filter(([, , [a]]) => a >= 10000).length * 2 > numbered.length; for (const [i, name, all] of numbered) { const two = LEFT_OVER.exec(name); one[i] = [two?.[1] ?? name, two || heavy || all.some(a => a >= 10000) ? [] : all]; } }
  // A number by itself can be a dish's place in the list, or how many stars it has: such numbers go up one by one, or none of them is over five and others are the prices.
  const bare = new Map(); for (let i = 0; i < n; i++) if (price[i]?.length === 1 && /^\W*\d+(?:\.\d+)?\W*$/.test(lines[i]) && !/[$€£]/.test(lines[i])) { const s = marks[where[i]] ?? ''; if (bare.has(s)) bare.get(s).push(i); else bare.set(s, [i]); }
  const priced = price.filter(p => p?.length).length; for (const [s, all] of bare) {
    const up = all.filter((i, k) => k && price[i][0] === price[all[k - 1]][0] + 100).length, stars = all.length * 2 <= priced && all.every(i => price[i][0] <= 500) && all.filter(i => /\d\.\d\W*$/.test(lines[i])).length * 2 > all.length;
    if (COUNTED.test(s) || stars || (all.length > 3 && up >= (all.length - 1) * 0.7)) for (const i of all) price[i] = null;
  }
  const put = (i, name, all) => { const had = found.get(i); found.set(i, { i, name, all: had ? flat([had.all, all]) : all }); }, sums = is => { const s = new Int32Array(n + 1), between = (a, b) => s[b] - s[a]; for (let i = 0; i < n; i++) s[i + 1] = s[i] + (is(i) ? 1 : 0); return Object.assign(e => between(lo[e], hi[e] + 1), { between }); };
  /** The smallest box around a line in which `has` counts more than `few`. */
  const around = (i, has, few = 0, far = 9) => { let e = at[i]; for (let up = 0; e > 0 && up < far && has(e) <= few; up++) e = parents[e]; return e; };
  // "Harvest bowl", and under it "Squash, kale $13": the price is behind what's said about the dish, and the line above that is its name. It's the other way round where the lines with a price sound like names.
  const money = sums(i => (one[i] && !EXTRA.test(one[i][0])) || price[i]?.length), looksOf = new Map(), about = l => tells(l) || /,|^\p{Ll}/u.test(l), share = (all, is) => all.filter(is).length / all.length;
  for (let i = 0; i < n; i++) if (text[i] && !one[i] && lines[i].length < 60) { const s = sig(i); if (looksOf.has(s)) looksOf.get(s).push(i); else looksOf.set(s, [i]); }
  for (const all of looksOf.values()) {
    const its = all.map((k, j) => { const to = Math.min(all[j + 1] ?? n, k + 4), i = [k + 1, k + 2, k + 3].find(i => i < to && (one[i] || price[i])); return i && !price[i]?.length && !ADDS.test(lines[i]) && money.between(k, to) < 2 ? [k, i] : null; }), some = its.filter(Boolean), among = all.filter(k => k >= some[0]?.[0] && k <= some.at(-1)[0]);
    if (some.length < 3 || some.length < among.length * 0.6 || share(among, k => PARTS.test(lines[k])) >= 0.2 || share(some, ([, i]) => about(one[i]?.[0] ?? lines[i])) < Math.max(0.5, share(some, ([k]) => about(lines[k])) + 0.3)) continue;
    for (const [, i] of some) if (one[i]) { price[i] = one[i][1]; one[i] = null; text[i] = false; }
  }
  for (let i = 0; i < n; i++) if (one[i]) put(i, ...one[i]);
  // "Large" is no name. The price beside it is for what's around them both.
  const sizes = new Set(), row = sums(i => text[i] || price[i] || one[i]), beside = i => { const e = around(i, row, 1); return hi[e] - lo[e] < 3 && lo[e] < i; };
  for (let i = 0; i < n; i++) if (text[i] && sized(lines[i]) && !/\b(?:kids?|adults?)\b/i.test(lines[i]) && (price[i + 1] || (price[i - 1] && beside(i)))) sizes.add(i); for (const i of sizes) text[i] = false; const bySize = i => /\p{L}/u.test(lines[i]) || sizes.has(i - 1);
  // A price on a line of its own belongs to what's in the smallest box around it that has any words.
  const words = sums(i => text[i]), ones = sums(i => one[i] && !noDish(partName(one[i][0]) ?? '')), boxes = new Map(), single = [], many = [], loose = [], held = [], kinds = new Map();
  for (let i = 0; i < n; i++) if (price[i]) { const e = around(i, words); if (boxes.has(e)) boxes.get(e).push(i); else boxes.set(e, [i]); }
  // Several prices in one box are for one dish when its words come first, and for several where lines of one look go on after a price.
  for (const [e, prices] of boxes) {
    const from = lo[e], to = hi[e], words = []; for (let k = from; k <= Math.min(to, from + 400); k++) if (text[k]) words.push(k); if (!words.length) continue; const looks = tally(words.map(sig)), list = words.some(k => k > prices[0] && k < prices.at(-1) && looks.get(sig(k)) > 1);
    (to - from < 40 && !ones(e) && (prices.length < 2 || (looks.get(sig(words[0])) < 2 && !list) || (prices[0] > words.at(-1) && prices.every(bySize))) ? single : many).push({ e, to, prices, words });
  }
  /** The box some elements further out, and how a dish is built: how far out its box is, and what that looks like. */
  const climb = (e, up) => { for (; up > 0 && e > 0; up--) e = parents[e]; return e; }, steps = (e, box) => { let up = 0; while (e > 0 && e !== box && up < 9) { e = parents[e]; up++; } return e === box ? up : -1; };
  // What several boxes start with, and then goes on differently, is a label on each of them: "Starters", or "New!". The name comes after it. But where most of them start with words of their own and go on with what's in it, that's how names look, and there "Veggie" is one, and so is "Chicken" in every part.
  const first = new Map(); for (const { words: [k, next] } of single) { const s = sig(k), all = first.get(s) ?? { names: new Set(), many: 0, told: 0 }; first.set(s, all); all.many++; if (!BADGE.test(lines[k]) && !PARTS.test(lines[k])) all.names.add(lines[k]); if (next === undefined || about(lines[next])) all.told++; } const named = k => { const { names, many, told } = first.get(sig(k)) ?? {}; return names?.size * 2 > many && told * 2 > many; };
  const after = new Map(); for (const { words } of single) if (words.length > 1) { const l = lines[words[0]]; if (!after.has(l)) after.set(l, new Set()); after.get(l).add(lines[words[1]]); }
  const labels = new Set(single.filter(({ words }) => after.get(lines[words[0]])?.size > 2 && sig(words[0]) !== sig(words[1])).map(({ words }) => sig(words[0])));
  for (const { words } of single) while (words.length > 1 && (sig(words[0]) === sig(words[1]) || !named(words[0])) && (BADGE.test(lines[words[0]]) || after.get(lines[words[0]])?.size > 2 || (labels.has(sig(words[0])) && sig(words[0]) !== sig(words[1])))) { const k = words.shift(); if (BADGE.test(lines[k])) text[k] = false; }
  const usual = tally(single.map(b => sig(b.words[0]))), own = (k, name, all, { e, to }) => { put(k, name, all); const up = steps(at[k], e); if (up >= 0) kinds.set(`${up} ${marks[e]}`, [up, marks[e]]); held.push([k, e, to]); };
  // The name is the first thing in the box. When that's a heading instead, it's the last line above the price that looks like the other names.
  for (const b of single) {
    const { words, prices } = b, k = usual.get(sig(words[0])) > 2 ? words[0] : words.filter(k => usual.get(sig(k)) > 2 && k < prices[0]).at(-1) ?? words[0], all = flat(prices.map(p => price[p]));
    if (words.filter(x => sig(x) === sig(k) && lines[x].length < 40 && !/[,;.]/.test(lines[x])).length > 2 || (words.length > 3 && prices.some(p => ALL.test(lines[p])))) continue;   // three names and one price is a dinner, or a mess
    if (!all.length) { loose.push([k, b]); continue; }
    for (const p of prices) placed.add(p); own(k, lines[k].slice(0, 200).replace(/[\s.]+\$?\s?(\d{1,3}(?:\.\d\d?)?)$/, (whole, n) => all.includes(Math.round(n * 100)) ? '' : whole), all, b);
  }
  // What's said about it has prices in the middle, such as "slice $4, whole $24". One of those is a sentence about something else, and many are how this menu does it.
  const said = tally(loose.map(([k]) => sig(k))); for (const [k, b] of loose) if (usual.get(sig(k)) > 2 || (k < b.prices[0] && said.get(sig(k)) > 3)) own(k, lines[k], [], b);
  // Many in one box are only clear when names and prices take turns from the first to the last. Descriptions do that just as well, so there mustn't be others, about as many, that look and sound more like names.
  const like = own => (NAMED.test(sig(own[0])) || looksLikeHead(sig(own[0])) ? 0.5 : 0) - own.filter(k => tells(lines[k])).length / own.length;
  // "View Full Menu", "Gift Cards" and the place's own name can look just like the dishes. They have no price, and they mustn't take the others' with them.
  const website = l => itself(l, place) || (!EDIBLE.test(l) && (nothing(l) || VAGUE.test(l) || ASKS.test(l) || BESIDES.test(l) || ADDRESS.test(l) || DATED.test(l) || /^\W*(?:contact|newsletter|press|reservations|delivery|pick ?up|catering|locations?|directions|parking|faqs?|cart|account)\W*$|, ?[a-z]{2} \d{5}\b|\u00a9|\ball rights reserved\b/i.test(l)));
  // Any other name after the last price goes when every dish has its words between its name and its price, and that one has none. Otherwise it could be the last dish of a menu with the prices above, and then each price would move by one.
  const dishy = (own, prices) => {
    const all = own.filter((k, j) => !website(lines[k]) || prices.some(p => p > k && p < (own[j + 1] ?? Infinity))), tail = all.findIndex(k => k > prices.at(-1)), its = all.slice(0, Math.max(0, tail)), told = k => text[k + 1] && sig(k + 1) !== sig(k), start = its.findLastIndex(k => k < prices[0]);
    return its.length > 2 && start >= 0 && its.slice(start).every(told) && !told(all[tail]) ? its : all;
  };
  const turns = ({ words, prices }, sure) => {
    const by = new Map(); for (const k of words) by.set(sig(k), [...by.get(sig(k)) ?? [], k]); const all = [...by.values()].map(own => dishy(own, prices)).filter(own => own.length > 1).map(own => [own, like(own)]);
    const looks = all.filter(([own, name]) => !all.some(([o, better]) => o.length >= own.length * 0.6 && better > name + 0.15 && o.filter(k => k > own[0] && k < prices.at(-1)).length + 1 >= own.length * 0.6)).map(([own]) => own).sort((a, b) => b.length - a.length || level(sig(b[0])) - level(sig(a[0]))).slice(0, 8).map(own => { const row = [...own.map(k => [k, 'n']), ...prices.map(k => [k, 'p'])].sort((a, b) => a[0] - b[0]); return { row, turns: row.map(r => r[1]).join('') }; });
    // One without a price doesn't move the others: a list that ends with a price has every price below its name.
    const most = l => { const n = l.turns.match(/n/g).length, own = l.turns.match(/np/g)?.length ?? 0; return own > (sure ? 0 : 3) && own >= n * 0.6 && (!sure || sure(l.row)); };
    const [best] = [[/^(?:np)+$/, 1], [/^(?:pn){3,}$/, -1], [/^n[np]*p$/, 1, most]].flatMap(([way, step, fits = () => true]) => looks.filter(l => way.test(l.turns) && !/p{6}/.test(l.turns) && fits(l)).map(l => [l.row, step])); if (!best) return false; const [row, step] = best;
    row.forEach(([i, what], x) => { if (what !== 'n') return; const all = []; for (let y = x + step; row[y]?.[1] === 'p' && !apart(i, row[y][0]); y += step) { all.push(price[row[y][0]]); placed.add(row[y][0]); } if (all.length) put(i, lines[i], flat(all)); });
    return true;
  };
  const apart = (a, b) => { for (let i = Math.min(a, b) + 1; i < Math.max(a, b); i++) if (text[i] && looksLikeHead(sig(i)) && sig(i) !== sig(a) && level(sig(i)) <= level(sig(a))) return true; return false; };
  const under = i => about(lines[i]) && (one[i - 1] || found.has(i - 1)), left = many.filter(box => !turns(box)), known = tally([...found.keys()].map(sig)); for (const box of left) turns(box, row => row.every(([i, what]) => what !== 'n' || known.get(sig(i)) > 2)) || (box.words.length < 5 && box.prices[0] > box.words[0] && usual.get(sig(box.words[0])) > 2 && !ones(box.e) && own(box.words[0], lines[box.words[0]], flat(box.prices.map(p => { placed.add(p); return price[p]; })), box));
  // A size with its price, in a list without boxes, is for the last line above it that looks like the dishes.
  const names = tally([...found.keys()].map(sig)); for (let i = 1; i < n; i++) if (price[i]?.length && !placed.has(i) && bySize(i)) {
    let k = i - 1; for (let far = 0; k >= 0 && far < 4 && !(text[k] && !under(k) && (names.get(sig(k)) > 2 || looksLikeHead(sig(k)))); k--) if (text[k]) far++; if (k >= 0 && text[k] && names.get(sig(k)) > 2 && !PARTS.test(lines[k])) { put(k, one[k]?.[0] ?? lines[k], price[i]); placed.add(i); }
  }
  const every = sums(i => found.has(i)); for (const [k, e, to] of held) if (every(e) === 1) for (let i = k + 1; i <= to; i++) inside.add(i);
  // "Buns $9", where nothing else with a price looks like that, is a heading with a price for all that's under it. The same line again, as a label on each card, is nothing else.
  let lost = 0; const looked = tally([...new Map([...found.keys()].map(i => [`${sig(i)}\n${lines[i]}`, sig(i)])).values()]); for (const { i, name, all } of [...found.values()]) if (noDish(partName(name) ?? '') || (PARTS.test(partName(name) ?? '') && (all.length !== 1 || looked.get(sig(i)) < 2))) { found.delete(i); if (all.length && !ADDS.test(name)) lost++; }
  // A heading can have a price beside it, for all that's under it: "Kids, 9 each". It looks like the other headings, and other-looking dishes come after it.
  const rows = new Map(), over = new Set(); for (let i = n - 1, to = -1; i >= 0; i--) { if ((!text[i] && !found.has(i)) || lines[i].length > 59) continue; const s = sig(i), kind = rows.get(s) ?? { next: n, all: 0, over: 0, free: 0 }; kind.all++; if (to > 0 && to < kind.next && level(s) <= level(sig(to))) { over.add(i); kind.over++; if (!found.has(i)) kind.free++; } kind.next = i; rows.set(s, kind); if (found.has(i)) to = i; }
  for (const { i, all } of [...found.values()]) { const kind = rows.get(sig(i)); if (over.has(i) && ((kind?.free && (all.length ? kind.free : kind.over) * 2 >= kind.all) || (ALL.test(`${lines[i]} ${price[i + 1] ? lines[i + 1] : ''}`) && looksLikeHead(sig(i))))) found.delete(i); else if (!over.has(i) && all.length && looksLikeHead(sig(i)) && kind?.free * 2 >= kind?.all) { found.delete(i); lost++; } }   // and one that nothing with a price comes after is a heading just as much
  // Lines that look just like the dishes: where most of those have a price, one without is the heading over the next few. Where most have none, one that's built like them is a dish.
  const most = [...tally([...found.keys()].map(sig))].sort((a, b) => b[1] - a[1])[0]?.[0] ?? '', looks = new Map(), size = found.size, all = sums(() => true); let others = sums(i => found.has(i));
  for (let i = 0; i < n; i++) if (found.has(i) || text[i]) { const s = sig(i), l = looks.get(s) ?? { found: 0, all: 0 }; if (found.has(i) && !one[i]) l.found++; if (lines[i].length < 60) l.all++; looks.set(s, l); }
  const dish = s => { const l = looks.get(s); return l?.found > 2 && l.found >= size / 5 && l.found < l.all * 0.7 && s.trim().length > 4 && level(s) >= level(most); }, fed = i => EDIBLE.test(`${lines[i]} ${(lines[i + 1] ?? '').slice(0, 200)}`), places = [...found.keys()].sort((a, b) => a - b);
  // Where most have a price, one without is just as often a remark, "Our soups", or a course of something else. It's left out, and the menu isn't whole.
  const soFar = tally([...found.keys()].map(sig)), twin = i => [...kinds.values()].some(([up, mark]) => { const e = climb(at[i], up); return marks[e] === mark && !others(e) && !/^tr\b/.test(mark); }), only = (e, i) => { let n = 0; for (let k = lo[e]; k <= hi[e] && n < 2; k++) if (text[k] && sig(k) === sig(i)) n++; return n < 2; };
  for (let i = places[0]; i <= places.at(-1); i++) if (!found.has(i) && text[i] && lines[i].length < 60 && fed(i) && !noDish(partName(lines[i]) ?? '')) {
    const s = sig(i), e = around(i, all, 1), its = !others(e); if (!dish(s)) { if (soFar.get(s) > 2 && ((its && only(e, i)) || (!about(lines[i]) && [i - 1, i + 1].some(k => one[k] && found.has(k) && sig(k) === s)))) lost++; continue; }
    if (twin(i) || (its && [...kinds.values()].some(([, mark]) => mark === marks[e]))) put(i, lines[i], []); else lost++;
  }
  const plain = called && found.size < 4 && price.filter(p => p?.length).length < 4; if (plain) {   // names that are all marked the same way, most of them with something to eat in them or right below
    for (const { i, all } of [...found.values()]) if (!all.length) found.delete(i); inside.clear(); const by = new Map(); for (let i = 0; i < n; i++) if (text[i] && lines[i].length < 60) { const s = sig(i); if (by.has(s)) by.get(s).push(i); else by.set(s, [i]); }
    // After a name comes what's in it, and after a heading come other names.
    const bare = sums(i => text[i] && lines[i].length < 46 && !/[.!?:,;]/.test(lines[i])), over = all => all.slice(1).reduce((n, i, k) => n + Math.min(4, bare.between(all[k] + 1, i)), 0) >= 2 * (all.length - 1);
    // What's below a dish says what's in it. "Baked goods", and below that "From our own oven", is a heading with a remark. So is a name with nothing below it, where the others all have something and it's in another kind of box or is called like a part.
    const next = new Int32Array(n + 1).fill(-1); for (let i = n - 1; i >= 0; i--) next[i] = text[i + 1] ? i + 1 : next[i + 1]; const says = i => next[i] > 0 && sig(next[i]) !== sig(i) && !looksLikeHead(sig(next[i])), box = i => marks[parents[at[i]]], eaten = i => EDIBLE.test(lines[i].split(/:\s|\s[\u2013\u2014-]\s/)[0]);
    const heads = sums(i => text[i] && looksLikeHead(sig(i))), part = (i, k, all) => (PARTS.test(lines[i]) || BOTH.test(lines[i])) && k + 1 < all.length && !heads.between(i + 1, all[k + 1]);
    const real = list => { const all = list.filter((i, k) => !part(i, k, list) && !ASKS.test(lines[i]) && !/\bmenus?\b/i.test(lines[i])), its = all.filter(says), [[mark, most] = []] = [...tally(its.map(box))].sort((a, b) => b[1] - a[1]);
      // The rooms of a hotel, the stalls of a hall and what a bakery stands for are built the same way. On a menu most names are food, or what's below them is a list. Where it speaks to somebody, it takes whole names: "Veggie Pizza", not "Honey".
      const mostly = its.length * 2 >= all.length, of = is => mostly ? share(its, i => is(lines[next[i]])) : 0, talks = of(l => /\b(?:we|our|us|you|your|is|are|was|has|have|be|can|will)\b/i.test(l)) >= 0.5; if (mostly && of(l => EDIBLE.test(l)) < 0.5) return [];
      const names = all.filter(i => /\p{Script=Latin}/u.test(lines[i])); if (share(names, i => eaten(i) && (!talks || /\w \w/.test(lines[i]))) < (names.length > 14 ? 0.35 : 0.5) && (talks || of(l => l.split(',').length > 2) < 0.5)) return []; if (share(names, i => HOUSE.test(letters(lines[i]).split(' ').at(-1))) > 0.15) return []; return its.length < 3 ? all : all.filter(i => says(i) ? !DATED.test(lines[next[i]]) : (all.length - its.length) * 6 > all.length && !(most >= its.length * 0.8 && box(i) !== mark)); };
    const [best] = [...by].filter(([s, all]) => all.length > 3 && NAMED.test(s) && !over(all) && all.filter(i => PARTS.test(lines[i])).length < Math.max(2, all.length / 5)).map(([, all]) => real(all)).filter(all => all.length > 3).map(all => [all.filter(fed), all.length, all.filter(linked).length * 2 > all.length]).filter(([some, all, links]) => links ? some.length > 11 : some.length > 3 && some.length >= all * 0.6).sort((a, b) => b[0].length - a[0].length); for (const i of best?.[0] ?? []) if (!found.has(i)) put(i, lines[i], []);
    if (!best) {   // or plain lists of them, one under the other
      const runs = [[]]; for (let i = 0; i < n; i++) { const fits = text[i] && lines[i].length < 46 && !/[.!?:,]$|\d{3}/.test(lines[i]) && !ASKS.test(lines[i]) && !linked(i), run = runs.at(-1); if (fits && (!run.length || sig(run[0]) === sig(i))) run.push(i); else runs.push(fits ? [i] : []); }
      // Commas are in what's said about a dish, so a list with many of them isn't one of names.
      const good = runs.filter(run => run.length > 3 && run.filter(eaten).length >= run.length * 0.6 && run.filter(i => /,|^\p{Ll}/u.test(lines[i])).length < run.length / 4).flatMap(run => run.filter((i, k) => !part(i, k, run))); if (good.length > 7) for (const i of good) if (!found.has(i)) put(i, lines[i], []);
    }
    const first = Math.min(...found.keys()); let top = first - 1; while (top > first - 9 && top > 0 && !looksLikeHead(sig(top))) top--; if (lines.slice(Math.max(0, top), first).some(l => GIVEN.test(l))) found.clear();
  }
  const dishes = [...found.values()].sort((a, b) => a.i - b.i), times = tally(dishes.map(d => sig(d.i))), often = i => times.get(sig(i)) > 2, out = [], shelf = plain && dishes.every(d => linked(d.i)); lost += price.filter((p, i) => p?.length && !placed.has(i)).length;
  const can = i => lines[i].length <= 48 && !/[.?]$|\d{3}/.test(lines[i]) && !nothing(lines[i]) && !itself(lines[i], place) && (level(sig(i)) < 9 || !lines[i].endsWith('!')) && (SIDELINE.test(lines[i]) || !EXTRA.test(lines[i]));
  // One that looks like the dishes, and is no words and no price either, is a dish that nobody could read.
  for (let i = 0; i < n; i++) if (often(i) && !found.has(i) && !text[i] && !price[i]?.length && !CODES.test(lines[i]) && !BUTTON.test(lines[i])) lost++;
  const alike = dishes.some(d => often(d.i)); others = sums(i => found.has(i) && (!alike || often(i))); const tableRow = i => { let e = at[i]; for (let up = 0; up < 4 && e > 0 && !/^tr\b/.test(marks[e] ?? ''); up++) e = parents[e]; return /^tr\b/.test(marks[e] ?? '') ? e : -1; };
  // A heading reaches to the end of the smallest box that has dishes in it. One with a list of its own beside it, of what goes into them, is only over that.
  const wordy = sums(i => text[i]), end = i => { const e = around(i, wordy, 1, 64); return !others(e) && wordy.between(i + 1, hi[e] + 1) > 3 ? hi[e] : hi[around(i, others, 0, 64)]; };
  const parts = partsOf(dishes, { lines, words: text, price, costs: i => Boolean(price[i]?.length || one[i]?.[1].length) && !ADDS.test(lines[i]), inside, sig, can, end, plain, row: tableRow, same: i => dish(sig(i)), food: l => EDIBLE.test(l), side: l => SIDELINE.test(l) });
  for (const d of dishes) {
    const top = parts.get(d); if (top === -1 || (top !== null && SIDELINE.test(lines[top])) || itself(d.name, place, d.all.length)) continue;
    const name = dishName(d.name), part = top !== null && !VAGUE.test(lines[top]) ? partName((one[top]?.[0] ?? lines[top]).replace(EACH, '').replace(REMARK, '')) : null; if (name) out.push({ i: d.i, name, in: part === name ? null : part, all: d.all }); else if (d.all.length) lost++;
  }
  const near = d => `${d.name} ${d.in ?? ''} ${(lines[d.i + 1] ?? '').slice(0, 200)} ${(lines[d.i + 2] ?? '').slice(0, 200)}`, fine = out.length >= few(out, called) && !(shelf && !out.some(d => d.in)) && out.filter(d => EDIBLE.test(near(d))).length >= out.length * 0.4 && out.filter(d => TICKETS.test(d.name)).length <= out.length * 0.2;
  return fine ? { all: out, lost, plain } : { all: [], lost, plain };
}
const few = (all, called) => called && all.every(d => d.all.length) ? 3 : 4;   // on the page they call a menu three are enough, if each has its price
const isDish = t => t.types.includes('MenuItem');
/** The dishes a page tells programs about (schema.org), the same way. */
function told(things) {
  const up = (o, type) => { for (let t = o.up, n = 0; t && n < 9; t = t.up, n++) if (t.types.includes(type)) return t.is; return null; }, amount = p => /^\s*[$€£]?\s?\d{1,3}(?:[.,]\d{1,2})?\s*$/.test(String(p ?? '')) ? [cents(p)] : [];
  return things.filter(isDish).slice(0, 1000).flatMap(t => {
    const name = typeof t.is.name === 'string' ? dishName(t.is.name) : null, over = [up(t, 'MenuSection')?.name].find(s => typeof s === 'string' && s.length < 160) ?? '', part = over && !VAGUE.test(over) && !ASKS.test(over) ? partName(over) : null, offers = [t.is.offers].flat().filter(o => o && typeof o === 'object'); if (!name || BROUGHT.test(over) || BESIDES.test(over)) return [];
    return [{ name, in: part === name ? null : part, all: flat(offers.map(o => amount(o.price ?? o.priceSpecification?.price))) }];
  });
}
const MEALS = /\b(?:lunch|dinner|brunch|breakfast|supper|happy hour|late night|kids|all day|weekend|weekday|specials?)\b/i, MORE = /\b(?:menus?|dinner|lunch|brunch|breakfast|supper|drinks?|wines?|beers?|cocktails?|desserts?|food|happy[ -]?hour|carte)\b/i;
/** For each word the dish that's most simply that: "Coffee" before "Iced coffee", and that before "Coffee cake". */
function plainest(list, asked) {
  const names = list.map(d => ` ${letters(d.name)} `), best = new Set();
  for (const word of asked) {
    const w = letters(word).replace(/s$/, ''), ends = [` ${w} `, ` ${w}s `, ` ${w}es `], fits = names.map((n, i) => [n, i]).filter(([n]) => ends.some(e => n.includes(e))), far = n => (ends.includes(n) ? 0 : ends.some(e => n.endsWith(e)) ? 10 : 20) + n.split(' ').length;
    const [it] = fits.sort(([a, i], [b, j]) => far(a) - far(b) || i - j); if (it) best.add(list[it[1]]);
  }
  return best;
}
/** The menu on a page, for a card: { all: [{ name, in, cents }], whole }, or null when there isn't one. The same dish for two prices has none, because nobody can say which it is. Where the page also has it for programs, both have to say the same.
 *  `asked` are the words people go out for. Where a menu is longer than `most`, the plainest dish for each of them stays: a coffee, and not only the ten coffees with a name of their own.
 *  `whole` is only said when nothing was left over: no price without a dish, nothing hidden, no other page or file with more of it. `name` is the place's own, which is often the heading over all of it. Nothing at Ramen House is ramen because of that. */
export function menuOn(page, { called = false, most = 60, url = '', name = '', asked = [] } = {}) {
  const { all, lost, plain } = seen(page, { called, name }), data = told(page.things ?? []), by = new Map(), names = new Map(); if (all.length + data.length < few(all, called)) return null;
  for (const d of [...all, ...data]) if (d.in && letters(d.in) === letters(name)) d.in = null;
  const add = (d, key) => { const had = by.get(key); if (had) had.all = flat([had.all, d.all]); else { by.set(key, { ...d }); names.set(letters(d.name), [...names.get(letters(d.name)) ?? [], by.get(key)]); } };
  for (const d of all) add(d, `${letters(d.name)}|${d.in && !MEALS.test(d.in) ? letters(d.in) : ''}`);
  for (const d of data) {
    const same = names.get(letters(d.name)); if (!same) { add(d, `${letters(d.name)}|`); continue; } const costs = data.length < 400 ? flat(data.filter(o => letters(o.name) === letters(d.name)).map(o => o.all)) : [];
    for (const s of same) { if (!s.in && d.in) s.in = d.in; if (!s.all.length) s.all = costs; else if (costs.length && !s.all.every(c => costs.includes(c))) s.all = []; }
  }
  // Somewhere else on the page it's named again without its price, for a set menu or a highlight.
  const list = [...by.values()].filter(d => d.all.length || !names.get(letters(d.name)).some(o => o !== d && o.all.length)), parts = new Map(); if (list.length < few(list, called)) return null;
  // More than there's room for: one of every part, so that no part is missing, then what people ask for, and then a few more of every part.
  const turn = d => { const k = d.in ?? '', n = parts.get(k) ?? 0; parts.set(k, n + 1); return n; }, first = list.length > most ? plainest(list, asked) : new Set(), rank = (d, n) => n && first.has(d) ? 0.5 : n;
  const room = list.map((d, i) => [rank(d, turn(d)), i, d]).sort((a, b) => a[0] - b[0] || a[1] - b[1]).slice(0, most).sort((a, b) => a[1] - b[1]).map(([, , d]) => d);
  const bare = u => u.replace(/^https?:\/\/(?:www\.)?|[?#].*$|\/$/g, ''), other = u => bare(u) !== bare(url), host = u => bare(u).split('/')[0], says = s => s.length < 60 && MORE.test(s);
  const more = page.links.some(l => other(l.url) && says(l.words)) || page.leads.some(([i, to]) => other(to) && (/\.pdf(?:$|\?)/i.test(to) || MORE.test(to.replace(/^https?:\/\/[^/]*/, '').replace(/[-_/]/g, ' ')) || (host(to) !== host(url) && says(page.lines[i] ?? ''))));
  const whole = !plain && !lost && data.length === (page.things ?? []).filter(isDish).length && !more && !page.unseen && !page.framed && page.lines.length < LINES && all.length > 5 && list.length <= most;
  return { all: room.map(d => ({ name: d.name, ...(d.in && { in: d.in }), ...(d.all.length === 1 && d.all[0] > 0 && d.all[0] < 20000 && { cents: d.all[0] }) })), ...(whole && { whole }) };
}
