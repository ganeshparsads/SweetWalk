// The words a person would see on a page, the few links on it that stay on the same website, and where it lets them order or book by themselves.
// It goes through the page once from start to end, so no page can make it slow, and what it can't follow it leaves out.
import { readFileSync } from 'node:fs';
import { best, pretends, wayOf } from '../agent/links.mjs';
import { saysWhen } from '../model/make/when.mjs';

const { limits } = JSON.parse(readFileSync(new URL('../shared/jobs.json', import.meta.url))).next, LONGEST_LINK = 300;
const RAW = new Set(['script', 'style', 'title', 'textarea', 'noscript', 'iframe', 'noembed', 'noframes', 'xmp']);   // no tags inside, only their own end
const UNSEEN = new Set(['template', 'svg', 'math', 'object', 'canvas', 'audio', 'video', 'select', 'datalist', 'dialog']);
const EMPTY = new Set(['area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link', 'meta', 'source', 'track', 'wbr']);
const INLINE = new Set(['a', 'abbr', 'b', 'bdi', 'bdo', 'cite', 'code', 'data', 'em', 'font', 'i', 'kbd', 'label', 'mark', 'q', 's', 'small', 'span', 'strong', 'sub', 'sup', 'time', 'u', 'var', 'wbr']);
const HIDDEN = /display\s*:\s*none|visibility\s*:\s*hidden|opacity\s*:\s*0(?![.\d]*[1-9])|font-size\s*:\s*0(?![.\d]*[1-9])|(?<![\w-])(?:text-indent|left|top)\s*:\s*-\d{3}/i, FADES = /(?<![\w-])opacity\s*:\s*0[.\d]*\s*(?:;|$)/gi;
/** The programs people build websites with can hide a part on every screen, with nothing but the names of its classes. That's where last winter's hours are, and "Sold out" on each show that isn't. */
const NOWHERE = /(?:^| )w-condition-invisible(?= |$)|^(?=.*\belementor-hidden-desktop\b)(?=.*\belementor-hidden-tablet\b).*\belementor-hidden-(?:mobile|phone)\b|^(?=.*\bvc_hidden-lg\b)(?=.*\bvc_hidden-md\b)(?=.*\bvc_hidden-sm\b).*\bvc_hidden-xs\b|^(?=.*\bfusion-no-large-visibility\b)(?=.*\bfusion-no-medium-visibility\b).*\bfusion-no-small-visibility\b/;
/** Where one element ends and the next begins with nothing between them, "THU", "Jan 7" and "7:00 PM" are three things on a screen, and one word here. A capital inside a word, "1st" and "7pm" stay as they are. */
const STUCK = /(?:[\p{Ll}\d.!?]\0\p{Lu}|\p{Lu}{2}\0\p{Lu}\p{Ll}|[\p{L}\d]\0\d|\d\0(?:(?:at|to)\b|\p{Ll}{3}))/u, RAISED = new Set(['sub', 'sup']);
const NAMES = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ', ndash: '\u2013', mdash: '\u2014', lsquo: '\u2018', rsquo: '\u2019', ldquo: '\u201c', rdquo: '\u201d', hellip: '\u2026', middot: '\u00b7', bull: '\u2022', deg: '\u00b0', cent: '\u00a2', pound: '\u00a3', euro: '\u20ac', yen: '\u00a5', copy: '\u00a9', reg: '\u00ae', trade: '\u2122', times: '\u00d7', frac12: '\u00bd', frac14: '\u00bc', frac34: '\u00be' };
for (const [mark, code] of Object.entries({ grave: '\u0300', acute: '\u0301', circ: '\u0302', tilde: '\u0303', uml: '\u0308', ring: '\u030a', cedil: '\u0327' })) for (const c of 'aeioucnyAEIOUCNY') NAMES[c + mark] = (c + code).normalize('NFC');

const character = (whole, name) => {
  if (name[0] !== '#') return Object.hasOwn(NAMES, name) ? NAMES[name] : whole;
  const code = /^#x/i.test(name) ? parseInt(name.slice(2), 16) : parseInt(name.slice(1), 10);
  return code > 31 && code < 0x110000 && !(code >= 0xd800 && code < 0xe000) ? String.fromCodePoint(code) : ' ';
};
/** Letters nobody can see can still tell a model something, so they go. */
export const tidy = s => s.replace(/&(#x[\da-f]{1,6}|#\d{1,7}|[a-z]+\d{0,2});/gi, character).normalize('NFC').replace(/[\p{Cf}\p{Co}\ufe00-\ufe0f\u{e0100}-\u{e01ef}]/gu, '').replace(/[\s\p{Cc}]+/gu, ' ').trim();
/** Swytchcode takes ten digits for a phone number, whatever spaces, dots or dashes are between them. So a date and a time, or two prices, get a comma between them. A real number is written the plain way, so it's found. */
const spaced = s => s.replace(/(?<=\d)[\u2010-\u2012\u2212](?=\d)|(?<=\d{3})\u2013(?=\d{3})/g, '-').replace(/(?<![\d.-])((?:19|20)\d\d([-.])(?:0?[1-9]|1[0-2])\2(?:[12]\d|3[01]|0?[1-9])|(?:[12]\d|3[01]|0?[1-9])([-.])(?:[12]\d|3[01]|0?[1-9])\3(?:19|20)\d\d) (?=\d)/g, '$1, ').replace(/(\d\.\d\d) (?=\d{1,4}\.\d\d(?!\d))/g, '$1, ');
/** Never in the middle of a word, because half an address isn't found. */
const cut = (s, most) => { const end = s.length > most ? s.lastIndexOf(' ', most) : -1; return s.slice(0, end > most - 300 && end > 0 ? end : most).trim(); };

function attributes(text) {
  const found = {};
  for (const [, name, double, single, bare] of text.slice(0, 4000).matchAll(/([^\s=/"'>]+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+)))?/g)) found[name.toLowerCase()] ??= double ?? single ?? bare ?? '';
  return found;
}
/** What somebody presses, whatever its tag is. Its words are about the page and not on it. */
const PRESSED = /^(?:button|tab|tablist|option|listbox|menu|menubar|menuitem\w*|toolbar|switch|checkbox|radio|radiogroup|combobox|search)$/i;
/** Where a tag ends. A `>` inside quotes doesn't count, and quotes only count after an `=`. */
function endOf(html, from) {
  let quote = '', before = '';
  for (let i = from; i < html.length; i++) {
    const c = html[i];
    if (quote) { if (c === quote) quote = ''; continue; }
    if ((c === '"' || c === "'") && before === '=') quote = c; else if (c === '>') return i;
    if (c > ' ') before = c;
  }
  return html.length;
}

/** How deep a page can go before everything in it counts as one, and how much data for programs is taken from it. */
const DEEPEST = 60, BLOCKS = 40, PROPS = 3000;
/** Where reading a page for a card ends. The longest of 291 real ones had 1,429 lines and 4,694 elements. */
const LINES = 3000, ELEMENTS = 15_000, TAGS = 60_000, LEADS = 4000;

/** Once through the page, from start to end. `lines` is what somebody sees, and `at` says which element each line is in: `parents` leads from one to what it's in, and `marks` has its tag and what the website calls it.
 *  With `cells`, for a card, each cell of a table is a line of its own, words side by side don't stick together, what fades in is there, and a page that goes on for ever isn't read to its end. `data` is what a page says to programs (schema.org), as it's written there, and `props` is the same, written into its tags: which element, what it's called, what it is, and the line it's on.
 *  `unseen` is how much is there and hidden, and `framed` whether another page is shown inside this one. */
export function walk(html, { url, own, plain = false, cells = false }) {
  const marked = /itemprop|itemscope|datetime/i.test(html), lines = [], at = [], links = new Map(), leads = [], ways = [], fakes = new Set(), data = [], props = [], parents = [-1], marks = [''], open = [0]; let line = '', tail = '', from = null, hidden = null, unseen = 0, link = null, i = 0, framed = false, seam = false;
  const say = s => { if (hidden) { if (s.length > 3) unseen += s.length; } else if (s) { if (seam && STUCK.test(`${tail}\0${s.slice(0, 4)}`)) s = ` ${s}`; seam = false; tail = (tail + s.slice(-2)).slice(-2); if (from === null && /\S/.test(s)) from = open.at(-1); line += s; if (link) link.words += s; } };
  const close = () => { const words = tidy(line); if (words) { if (link) link.line ??= lines.length; lines.push(words); at.push(from ?? 0); } line = tail = ''; from = null; };
  // Only a link that stays here is ever read. One that leads away is looked at for what it's good for, and what it says goes no further.
  const unlink = () => { if (link) { const all = spaced(tidy(link.words)), words = cut(all, 40), way = wayOf({ words: all, url: link.to }, own); if (way) ways.push(way); else if (pretends(link.to)) fakes.add(link.to.href); if (link.stays && words && !links.has(link.to.href)) links.set(link.to.href, words); if (words && leads.length < LEADS) leads.push([link.line ?? lines.length, link.to.href]); link = null; } };
  let tags = 0; const enough = () => cells && (lines.length >= LINES || marks.length >= ELEMENTS || tags++ >= TAGS) && Boolean(unseen += html.length);
  if (plain) for (line of html.split(/\r?\n/)) { if (enough()) break; close(); }
  while (!plain && i < html.length && !enough()) {
    const next = html.indexOf('<', i);
    if (next < 0) { say(html.slice(i)); break; }
    say(html.slice(i, next));
    if (html.startsWith('<!--', next)) { const end = html.indexOf('-->', next + 4); i = end < 0 ? html.length : end + 3; continue; }
    const ending = html[next + 1] === '/', first = html[next + (ending ? 2 : 1)] ?? '';
    if (!/[a-z]/i.test(first)) { if (/[!?/]/.test(html[next + 1] ?? '')) { const end = html.indexOf('>', next); i = end < 0 ? html.length : end + 1; } else { say('<'); i = next + 1; } continue; }
    const end = endOf(html, next + 1), inside = html.slice(next + (ending ? 2 : 1), end), name = /^[^\s/>]{1,40}/.exec(inside)?.[0].toLowerCase() ?? '';
    i = end + 1;
    if (hidden) {   // only its own end brings the words back, or a new paragraph, since those can't be inside each other
      if (name === hidden.name && !ending && name === 'p') hidden = null;
      else { if (name === hidden.name && !EMPTY.has(name)) hidden.depth += ending ? -1 : 1; if (hidden.depth === 0) hidden = null; if (!RAW.has(name) || ending) continue; }
    }
    if (!ending && RAW.has(name)) {
      const stop = new RegExp(`</${name}[\\s/>]`, 'gi'); stop.lastIndex = i; const found = stop.exec(html);
      if (name === 'iframe') framed = true; if (name === 'script' && data.length < BLOCKS && /ld\+json/i.test(inside)) data.push(html.slice(i, found?.index));
      i = found ? endOf(html, found.index) + 1 : html.length; continue;
    }
    if (name === 'a' && !hidden) { unlink(); if (!ending && html.slice(next - 4, next).toLowerCase() === '</a>') say(' '); }   // links side by side are separate words
    if (!INLINE.has(name)) { if (!cells && (name === 'td' || name === 'th')) say(' '); else { unlink(); close(); } } else if (cells) seam = !RAISED.has(name);
    if (ending) { const here = open.length - 1; for (let k = here; k > 0 && k > here - 8; k--) if (marks[open[k]].startsWith(`${name} `)) { open.length = k; break; } continue; }
    const told = marked && props.length < PROPS && /\s(?:itemprop|itemscope|datetime)\b/i.test(inside); if (EMPTY.has(name) && !told) continue;
    const has = attributes(inside.slice(name.length)), tell = el => { if (told) props.push({ el, on: open.at(-1), prop: has.itemprop, type: 'itemscope' in has ? has.itemtype ?? '' : undefined, is: has.content === undefined && has.datetime === undefined && !(has.itemprop && (has.href ?? has.src)) ? undefined : tidy((has.content ?? has.datetime ?? has.href ?? has.src).slice(0, 2000)), time: name === 'time', line: lines.length }); };
    if (EMPTY.has(name)) { tell(null); continue; }
    if (UNSEEN.has(name) || 'hidden' in has || has['aria-hidden'] === 'true' || HIDDEN.test(cells ? (has.style ?? '').replace(FADES, '') : has.style ?? '') || NOWHERE.test((has.class ?? '').slice(0, 1000))) { hidden = { name, depth: 1 }; continue; }
    if (cells && name === 'time' && /\b(?:dt)?end(?:date|time)?\b/i.test(`${has.class} ${has.itemprop}`) && /\d(?:\s?[ap]\.?m\.?)?$/i.test(line.slice(-200).trimEnd())) say(' \u2013 ');   // "7:00 PM" and "10:00 PM", and only the stylesheet has the line between them
    if (open.length < DEEPEST) { tell(marks.length); parents.push(open.at(-1)); marks.push(`${name} ${(has.class ?? '').slice(0, 200)} ${(has.itemprop ?? '').slice(0, 40)}${PRESSED.test(has.role ?? '') ? ' button' : ''}`.toLowerCase()); open.push(marks.length - 1); }
    if (name === 'a' && has.href && !(cells && leads.length >= LEADS)) try { const to = new URL(tidy(has.href), url); to.hash = ''; to.href = to.href.replace(/%40/g, '@'); link = { to, words: '', stays: /^https?:$/.test(to.protocol) && own.includes(to.host) && to.href !== url && to.href.length <= LONGEST_LINK && !/\.(pdf|jpe?g|png|gif|webp|svg|zip|mp[34]|ics)$/i.test(to.pathname) }; } catch { /* not a link */ }
  }
  unlink(); close();
  return { lines, at, parents, marks, links: [...links].map(([to, words]) => ({ words, url: to })), leads, ways: best(ways), fakes: [...fakes].slice(0, 3), data, props, unseen, framed };
}

export function visible(html, how) {
  const seen = walk(html, how), lines = seen.lines.map(spaced), { links: all, ways, fakes } = seen;
  let text = '';
  // A line that's only a price stays as often as it's there: two dishes can cost the same. So does a date, and the name right above one: the same tour goes on Sunday and on Monday.
  const once = new Set(), dated = lines.map(saysWhen);
  for (const l of lines.filter((l, i) => !/\p{L}/u.test(l) || (!once.has(l) && once.add(l)) || dated[i] || dated[i + 1])) { if (text.length + l.length >= limits.text) { text += cut(l, limits.text - text.length); break; } text += `${l}\n`; }
  const fresh = l => /\b(?:today|tonight|specials?|menus?|(?:this|next) week(?:end)?|weekly|now|news|events?|what'?s-?(?: ?on| new)|seasonal|calendar|hours|exhibitions?)\b/i.test(`${l.words} ${new URL(l.url).pathname}`);
  return { text: text.trim(), links: [...all.filter(fresh), ...all.filter(l => !fresh(l))].slice(0, limits.links), ways, ...(fakes.length && { fakes }) };
}
