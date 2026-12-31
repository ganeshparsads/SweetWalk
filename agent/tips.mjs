// What may go on the back of a sign from a place's own website. backed.mjs decides which lines, the same way the phone does.
// A model only finds things and copies words. Whether something is on, on the day you get there, is worked out here.
import { HIDDEN, LONGEST, half, objection, tidy } from './backed.mjs';
import { CIVIC, onNow, saysOf, whenOf } from './dated.mjs';
import { onDay } from '../model/make/when.mjs';

export { HIDDEN };

const WHY = { length: 'Too long for a sign', form: 'Not a plain sentence', contact: 'A way to reach someone', asks: 'It wanted something from you', quote: "Their page doesn't say that", when: "Their page doesn't say when", number: "A number that isn't on their page", name: "A name that isn't on their page", words: "Not what their page says", over: "It's over", later: "It isn't on yet", other: "It isn't on that day", unsure: "Their page doesn't say when", hidden: 'Something private was in it' };

export const iso = at => new Date(at).toISOString().replace(/\.\d{3}Z$/, 'Z');
const lastMinute = at => { const d = new Date(at); d.setHours(23, 59, 59, 0); return d.getTime(); };
/** The day it is, as 2026-12-23. A night isn't over at midnight, so until four it's still the day before. */
export const dayOf = at => new Date(at - 4 * 3600_000).toLocaleDateString('sv-SE');

/** Words as a line on a sign: a capital first, no phrase left hanging, and a full stop. */
const end = t => {
  // One step at a time, because a page may end a line with as many dashes as it likes. A "Drop-In" keeps its "In".
  let s = t; for (let was; was !== s;) { was = s; s = s.replace(/[\s,;:.&(\u2013-]+$/, '').replace(/\s(?:and|or|but|with|the|an?|of|in|for|from|at|on|to|by|where|that|who|which|is|are)$/i, ''); }
  return `${s.replace(/^\p{Ll}/u, c => c.toUpperCase())}${/[!?]$/.test(s) ? '' : '.'}`;
};
/** A sign's line made of nothing but the quote's own words: all of it when it fits, otherwise as much from the start as makes a whole phrase with the thing in it, or from the thing on. Null when that leaves nothing to say. */
export function lineOf(quote, thing = '') {
  const s = quote.split('\n').map(l => l.trim()).filter(Boolean).join(': ').replace(/\s*\u2014\s*/g, ', ').replace(/\s+/g, ' '), has = t => t.toLowerCase().includes(thing.toLowerCase()); if (end(s).length <= LONGEST.line) return end(s);
  // A comma ends a phrase. When there's none far enough along, what comes before a "who" or an "and" stands by itself, and only then do we stop at a "from".
  const cut = t => { const all = t.slice(0, LONGEST.line - 1), at = marks => Math.max(...marks.map(m => all.lastIndexOf(m))), strong = at(['. ', '; ', ', ', ': ', ' (', ' \u2013 ', ' - ']), next = at([' and ', ' where ', ' that ', ' who ', ' which ', ' while ', ' when ', ' because ']), weak = at([' with ', ' by ', ' in ', ' for ', ' from ', ' at ', ' on ']), stop = [strong, next, weak].find(n => n > 24 && has(all.slice(0, n))); return stop ? end(all.slice(0, stop)) : null; };
  const found = s.toLowerCase().indexOf(thing.toLowerCase()), i = found - (/\b(?:the|an?) $/i.exec(s.slice(0, Math.max(0, found)))?.[0].length ?? 0), from = i > 0 && s.length - i > 24 ? s.slice(i) : s; return cut(s) ?? (end(from).length <= LONGEST.line ? end(from) : cut(from));
}
/** How it goes on a sign when its last day is known: "Weaving Time, until February 14." The month is written the way their page has it. */
function until(line, when, last, arrive) {
  const [, m, d] = last?.split('-').map(Number) ?? [], month = m && new RegExp(`\\b(${['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'][m - 1]}[a-z]*)`, 'i').exec(when)?.[1]; if (!month || /\d/.test(line)) return line;
  const said = `${line.replace(/[.]$/, '')}${/[!?]$/.test(line) ? ' Until' : ', until'} ${month[0].toUpperCase()}${month.slice(1).toLowerCase()} ${d}.`; return last > dayOf(arrive) && said.length <= LONGEST.line ? said : line;
}

/** Whether what a quote is about is on, on the day you get there: `why` is null if it is, or if the page says nothing about it, and otherwise what's wrong. `near` also looks at the lines around it. */
function off({ quote, when, text, asOf, arrive, near }) {
  const day = dayOf(arrive), now = dayOf(asOf), bad = r => ['', 'on'].includes(r.is) ? null : r.is, own = near ? whenOf(text, quote) : [], alike = (a, b) => tidy(a).includes(tidy(b)) || tidy(b).includes(tidy(a));
  if (when) {
    // The page has another day for this one, or it isn't clear whose day that is.
    if (!tidy(quote).includes(tidy(when)) && own.some(w => w.length) && !own.some(w => w.length === 1 && alike(w[0], when))) return { why: 'when' };
    const r = saysOf(when, day, now); return { why: bad(r), last: r.last };
  }
  // A model that leaves it out doesn't get past what the page says. A year long gone is a story, not a date to be there.
  const inside = onDay(quote.replaceAll('\n', ' '), day, now); if (['later', 'other', 'over'].includes(inside.is) && !/\b(?:1\d\d\d|20[01]\d)\b/.test(quote)) return { why: inside.is };
  const clear = own.find(w => w.length === 1), said = (clear ?? own[0] ?? []).map(w => [w, saysOf(w, day, now)]), not = said.find(([, r]) => bad(r)); if (not) return { why: bad(not[1]) };
  return { why: null, when: clear && said[0][1].is === 'on' ? clear[0].replaceAll('\n', ', ') : '', last: said[0]?.[1].last };
}

/** Sorts what a model picked into tips the phone can show and reasons why the others can't. Nothing lasts past the day you get there. `drop` hears of each line that can't, for the owner's log. */
export function sift(picked, { text, place, asOf, arrive, check = objection, near = true, drop = () => {} }) {
  const tips = [], left = [], not = (why, line) => { left.push(why); drop(why, line); };
  for (const { kind, thing, line, quote, when: words = '' } of picked) {
    if ([line, thing, quote, words].some(s => s.includes(HIDDEN))) { not(WHY.hidden, ''); continue; }
    // "Wednesday" under "Wednesday, October 21" is that day. When you get there on it, the page has said so, and half a date isn't needed.
    const whole = half(text, quote, words), is = whole && saysOf(whole, dayOf(arrive), dayOf(asOf)).is, said = is === 'on' ? '' : words; if (whole && WHY[is]) { not(WHY[is], line); continue; }
    const look = when => l => check({ line: l, thing, quote, when, text, place });
    // A line that's too long, or on two lines, is made again out of their own words. One that says something else isn't.
    let mine = line, why = look(said)(line); if (['length', 'form'].includes(why)) { const again = lineOf(quote, thing); if (again && !look(said)(again)) { mine = again; why = null; } }
    if (!why && !look(said)(end(mine))) mine = end(mine);
    const day = why ? {} : off({ quote, when: said, text, asOf, arrive, near }); why ??= day.why ?? null;
    if (why) { not(WHY[why], line); continue; }
    const when = said || (day.when && !look(day.when)(mine) ? day.when : ''), dated = when ? until(mine, when, day.last, arrive) : mine; if (dated !== mine && !look(when)(dated)) mine = dated;
    tips.push({ kind, thing, line: mine, source: 'theirs', asOf: iso(asOf), until: iso(lastMinute(arrive)), quote, ...(when && { when }) });
  }
  return { tips, left };
}

/** What a show is called for short: what's before the colon, or as many whole words as fit. */
export const thingOf = name => short(name.split(/: | \| | [-\u2013\u2014] /)[0], LONGEST.thing);
const short = (s, most) => s.length <= most ? s : s.slice(0, s.lastIndexOf(' ', most)).replace(/[\s,;:&-]+$/, '').replace(/ (with|and|of|in|the|a|from|to|for|on|at|by)$/i, '');
/** Without a model: a line that announces something for today, such as "Tonight: poetry." or "Today's soup: ginger.", word for word, and then the names that have their own dates, when the day you get there is one of them. */
export function plainly(text, { asOf = Date.now(), arrive = asOf } = {}) {
  const day = dayOf(arrive), now = dayOf(asOf);
  if (day === now) for (const l of text.split('\n')) {
    const [line, rest] = /^(?:today|tonight|this (?:week|weekend|morning|afternoon|evening))(?:['\u2019]s [\w ]{2,20})?:\s*(\S.*?)(?:[.!?](?=\s|$)|$)/i.exec(l) ?? [], thing = rest?.replace(/^(?:an?|the) /i, '').split(/[,.;](?:\s|$)/)[0].trim();
    if (thing && line.length <= LONGEST.line && thing.length <= LONGEST.thing && !line.includes(HIDDEN) && !CIVIC.test(line)) return [{ kind: 'on', thing, line, quote: line }];
  }
  return onNow(text, day, now).slice(0, 3).map(({ name, quote, when }) => { const [first] = name.split(/: | \| | [-\u2013\u2014] /), said = name.length <= 54 || first.length < 4 ? short(name, 54) : short(first, 54); return { kind: 'on', thing: thingOf(name), line: `${said.replace(/[.]$/, '')}${/[!?]$/.test(said) ? '' : '.'}`, quote, when }; });
}
