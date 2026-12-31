// Reads when something is on from one real sentence, so the right answer to a question is known and not guessed.
// It is strict: a sentence it isn't sure about gives null, and nobody is asked about it.
const NAMES = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const DAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const M = '(?:January|February|March|April|May|June|July|August|September|October|November|December|Jan|Feb|Mar|Apr|Jun|Jul|Aug|Sept|Sep|Oct|Nov|Dec)\\b\\.?';
const H = "(?:Memorial Day|Labor Day|Thanksgiving|Christmas|New Year's(?: Day| Eve)?|Halloween)(?: weekend)?";
const PART = '(?:\\b(?:[Ee]arly|[Mm]id|[Ll]ate|(?:the )?(?:beginning|start|middle|end) of)[- ]?)';
const NUM = '(?:\\s\\d{1,2}(?:st|nd|rd|th)?\\b)';
const TO = '\\s*(?:through|thru|until|till|to|and|–|\u2014|-)\\s*(?:the )?';
const RANGE = new RegExp(`(${PART})?(${M}|${H})(${NUM})?${TO}(${PART})?(${M}|${H})(${NUM})?`);
const NTH = new RegExp(`\\b([Ff]irst|[Ss]econd|[Tt]hird|[Ff]ourth|[Ll]ast)\\s+(?:full )?(${DAYS.join('|')}|weekend)\\s+(?:in|of)\\s+(?:every |each )?(${M})`);
const ONE = new RegExp(`(${PART})?(${M})(${NUM})?`);
const SEASON = /\b(?:in|during|every|each|throughout)\s+(?:the\s+)?(summer|winter|fall|autumn)(?:\s+months)?\b|\b([Ss]ummer|[Ww]inter) only\b/;
const anyMonth = new RegExp(`\\b${M}`, 'g'), anyHoliday = new RegExp(H, 'g');
const REFUSE = /\b(1[5-9]|20)\d\d\b|\b(clos(ed|es|ing|ure)|except|excluding|open(ed|ing)|reopen\w*|dedicated|found(ed|ing)|established|built|complet(ed|ion)|born|died|burn\w*|renovat\w*|since|former\w*|used to|was|were|had|no longer|cancel\w*|var(y|ies)|other than|unless|not|never|n't|battle|visited|biennial|every other|every two|alternate|year[- ]round|all year|rest of (the )?year|cold|Bastille|Easter|Mardi Gras|Independence Day|4th of July|Fourth of July|Hanukkah|Day of the Dead|Patrick's|Valentine|day after|weekend of|week of|beginning in|starting in|other times|by appointment|throughout the year|off-season|popular|busy|busier|crowd\w*|cuts? back|peak|traffic|hot|temperatures?|needs?|tickets?|permits?|required|reservations?|recommend\w*|longer hours|extended|only accept\w*|1st|2nd|3rd|4th|5th)\b|n't\b/i;
const EVENT = /\b(held|annual\w*|every|each|takes? place|runs?|offer(s|ed)?|available|season\w*|festival|fair|features?|market|concerts?|during|hosts?|hosted|celebrat\w*|bloom\w*|parade|performances?|shows?|tours?|open|movies|music|rink|skating|lights?|game|games|races?)\b/i;

const month = s => NAMES.findIndex(n => n.startsWith(s.replace('.', '').slice(0, 3)));
const at = (y, m, d) => new Date(Date.UTC(y, m, d));
export const add = (date, days) => new Date(date.getTime() + days * 864e5);
/** The nth (1 to 4, or 5 for the last) weekday of a month. */
export function nth(y, m, day, n) {
  const first = at(y, m, 1), d = 1 + (day - first.getUTCDay() + 7) % 7;
  return n < 5 ? at(y, m, d + 7 * (n - 1)) : at(y, m, d + 28 < 1 + at(y, m + 1, 0).getUTCDate() ? d + 28 : d + 21);
}
const holiday = (name, y) => /Memorial/.test(name) ? nth(y, 4, 1, 5) : /Labor/.test(name) ? nth(y, 8, 1, 1) : /Thanksgiving/.test(name) ? nth(y, 10, 4, 4) : /Christmas/.test(name) ? at(y, 11, 25) : /Eve/.test(name) ? at(y, 11, 31) : /New Year/.test(name) ? at(y + 1, 0, 1) : at(y, 9, 31);
const edge = (part, name, num, y, end) => {
  if (!NAMES.some(n => n.startsWith(name.slice(0, 3))) || /Day|Eve|giving|mas|ween/.test(name)) return holiday(name, y);
  const m = month(name), last = at(y, m + 1, 0).getUTCDate();
  if (num) return at(y, m, parseInt(num.trim(), 10));
  if (/early|beginning|start/i.test(part ?? '')) return at(y, m, end ? 10 : 1);
  if (/mid/i.test(part ?? '')) return at(y, m, end ? 20 : 11);
  if (/late|end/i.test(part ?? '')) return at(y, m, end ? last : 21);
  return at(y, m, end ? last : 1);
};
const weekdays = s => new Set([...s.matchAll(/\b(Sun|Mon|Tue|Wed|Thu|Fri|Sat)(?:days?|s(?:days?)?|nesdays?|rs?(?:days?)?|urdays?)?\b/g)].map(m => DAYS.findIndex(d => d.startsWith(m[1]))));

/** The days a sentence says something is on: `on(year)` gives the first and last of them, `days` the weekdays if it names any. */
export function season(sentence, { hours = false } = {}) {
  const s = sentence.replace(/\s+/g, ' ').trim();
  if (REFUSE.test(s) || (!hours && !EVENT.test(s)) || (hours && s.includes(';'))) return null;
  const months = s.match(anyMonth) ?? [], holidays = s.match(anyHoliday) ?? [], days = weekdays(s);
  if (/\b(Mon|Tue|Wed|Thu|Fri|Sat|Sun)\w*\s*(?:-|–|\u2014|to|through)\s*(Mon|Tue|Wed|Thu|Fri|Sat|Sun)/.test(s)) days.clear();
  const only = (n, h = 0) => months.length === n && holidays.length === h;
  if (/\b(first|second|third|fourth|last)\s+(or|and|&)\s+/i.test(s)) return null;
  let m;
  if ((m = NTH.exec(s))) {
    if (!only(1)) return null;
    const n = ['first', 'second', 'third', 'fourth', 'last'].indexOf(m[1].toLowerCase()) + 1, weekend = m[2] === 'weekend', day = weekend ? 6 : DAYS.indexOf(m[2]);
    // "The first weekend" is anybody's guess when the month starts on a Sunday, so those years have no answer.
    return { says: m[0], days: null, on: y => { const d = nth(y, month(m[3]), day, n), unsure = weekend && n < 5 && at(y, month(m[3]), 1).getUTCDay() === 0; return unsure ? [d, add(d, -1)] : [d, weekend ? add(d, 1) : d]; } };
  }
  if (/\b([Ff]irst|[Ss]econd|[Tt]hird|[Ff]ourth|[Ll]ast)\b/.test(s)) return null;
  if ((m = RANGE.exec(s))) {
    const isMonth = x => !/Day|Eve|giving|mas|ween/.test(x), used = [m[2], m[5]].filter(isMonth).length;
    if (!only(used, 2 - used) || (/\band\b/.test(m[0]) && !(used === 2 && (month(m[5]) - month(m[2]) + 12) % 12 === 1))) return null;
    return { says: m[0], days: days.size ? days : null, on: y => { const a = edge(m[1], m[2], m[3], y, false); let b = edge(m[4], m[5], m[6], y, true); if (b < a) b = edge(m[4], m[5], m[6], y + 1, true); return [a, b]; } };
  }
  if ((m = ONE.exec(s))) {
    if (!only(1) || (m[2].startsWith('May') && !/\b(in|each|every|during|mid|late|early|of) ?-?May\b|^May(?: \d|[,:.]|$)/i.test(s))) return null;
    return { says: m[0].trim(), days: days.size ? days : null, on: y => m[3] ? [edge('', m[2], m[3], y, false), edge('', m[2], m[3], y, true)] : [edge(m[1], m[2], null, y, false), edge(m[1], m[2], null, y, true)] };
  }
  if (only(0) && (m = SEASON.exec(s)) && (s.match(/\b(summer|winter|spring|fall|autumn)\b/gi) ?? []).length === 1) {
    const [a, b] = { summer: [5, 7], winter: [11, 13], fall: [8, 10], autumn: [8, 10] }[(m[1] ?? m[2]).toLowerCase()];
    return { says: m[0], days: days.size ? days : null, on: y => [at(y, a, 1), at(y, b + 1, 0)] };
  }
  return null;
}

const REGULAR = /\b(live|music|trivia|karaoke|open mic|jazz|blues|bluegrass|market|tours?|specials?|happy hour|danc\w+|salsa|bingo|comedy|concerts?|shows?|DJs?|bands?|jam|storytelling|films?|movies?|fish fry|fish fries|brunch|sing-?along|poetry|lessons?|classes|swing|tango|drumming|farmers?'?s?|games? night|half[- ]price|buffet)\b/i;
/** The weekdays a sentence says something is on, when it's on every week and says so once. */
export function weekly(sentence) {
  const s = sentence.replace(/\s+/g, ' ').trim(), days = weekdays(s), full = s.match(new RegExp(`\\b(?:${DAYS.join('|')})s?\\b`, 'g')) ?? [];
  if (!full.length || full.length > 2 || full.length !== [...s.matchAll(/\b(Sun|Mon|Tue|Wed|Thu|Fri|Sat)[a-z]*\b/g)].length || days.size !== full.length) return null;
  if (REFUSE.test(s) || !REGULAR.test(s) || /\b(only|day has|M|Mo|Tu|W|We|Th|F|Fr|Sa|Su)\b\s?[-–]|\bonly\b/.test(s) || (s.match(anyMonth) ?? []).length || (s.match(anyHoliday) ?? []).length) return null;
  if (/\b(summer|winter|spring|fall|autumn|first|second|third|fourth|last|most|some|weekends?|weekdays?|weeknights?|daily|nightly|every (day|night)|seven|occasional\w*|usually|often|sometimes|other)\b/i.test(s)) return null;
  if (full.length === 2 && !new RegExp(`(?:${DAYS.join('|')})s?(?: nights?| evenings?| mornings?| afternoons?)?\\s*(?:and|&|or)\\s*(?:on )?(?:${DAYS.join('|')})`).test(s)) return null;
  return days;
}

/** A day well inside, or well outside, what a sentence says. `random` is a number from 0 to 1, so the same question always gets the same day. */
export function dayFor(when, inside, year, random) {
  const [a, b] = when.on(year), long = Math.round((b - a) / 864e5);
  const pool = [];
  if (inside) { const trim = long > 40 ? Math.round(long / 4) : long > 12 ? 4 : 0; for (let d = add(a, trim); d <= add(b, -trim); d = add(d, 1)) if (!when.days || when.days.has(d.getUTCDay())) pool.push(d); }
  else for (let d = add(b, 45); d <= add(when.on(year + 1)[0], -45); d = add(d, 1)) if (!when.days || when.days.has(d.getUTCDay())) pool.push(d);
  return pool.length ? pool[Math.floor(random * pool.length)] : null;
}
export const iso = d => d.toISOString().slice(0, 10);
/** "Wednesday 2026-12-23", the way the runner says it. */
export const today = d => `${DAYS[d.getUTCDay()]} ${iso(d)}`;

// What a website says about when something's on. Unlike the sentences above, these are written with years, in pieces, and in a hurry: "Oct 3 - Feb 14", "Fri 12/26 8pm".
const LOWER = NAMES.map(n => n.slice(0, 3).toLowerCase()), SHORT = DAYS.map(d => d.slice(0, 3).toLowerCase()), mo = '(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\\b\\.?', dn = '(0?[1-9]|[12]\\d|3[01])(?:st|nd|rd|th)?(?![\\d/]|:\\d)', yr = "(?:,?\\s*(?:'(\\d\\d)|((?:19|20)\\d\\d))(?!\\d))";
const wd = '(sun|mon|tue|wed|thu|fri|sat)(?:s|days?|sdays?|nesdays?|rs|rsdays?|urdays?)?\\b\\.?', its = '(sun|mon|tue|wed|thu|fri|sat)(?:day|(?<=tue)s(?:day)?|nesday|rs(?:day)?|r|urday)?\\b\\.?';   // "Fridays, Dec 4" is every Friday from then on, "Friday, Dec 4" is one
/** The pieces of a date line, the longest form first. Whatever isn't one of these is only a word. */
const PIECE = new RegExp([
  `(?<iso>(20\\d\\d)-(\\d\\d)-(\\d\\d))`, `(?<slash>(?<![\\d/.])(?:${its},?\\s*)?(?:(1[0-2]|0?[1-9])/(3[01]|[12]\\d|0?[1-9])(?:/((?:20)?\\d\\d))?|(1[0-2]|0?[1-9])\\.(3[01]|[12]\\d|0?[1-9])\\.((?:20)?\\d\\d))(?![\\d/%]))`,
  `(?<day>(?:${its},?\\s*)?\\b${mo}\\s*${dn}(?:\\s*-\\s*${dn}(?!\\s*(?:${mo.replace('(', '(?:')})))?${yr}?)`, `(?<turned>(?:${its},?\\s*)?\\b${dn}\\s+(?:of\\s+)?${mo}${yr}?)`, `(?<month>\\b${mo}${yr}?)`,
  `(?<feast>\\b(memorial day|labor day|thanksgiving|christmas eve|christmas(?: day)?|new year'?s eve|new year'?s(?: day)?|halloween)\\b)`, `(?<part>\\b(summer|winter|spring|fall|autumn)\\b(?:\\s*((?:19|20)\\d\\d)(?:\\s*[-/]\\s*(?:20)?\\d\\d)?)?)`,
  `(?<nth>\\b(first|1st|second|2nd|third|3rd|fourth|4th|last)\\s+${wd})`, `(?<week>\\b${wd})`, `(?<more>(?<=(?:,|&|\\band)\\s*)${dn}(?=\\s*(?:,|&|and\\b|$|-)))`,
  `(?<now>\\b(?:today|tonight|now (?:on|showing|playing|open)|on now|on view now|currently|ongoing|permanent|daily|nightly|every (?:day|night)|year[- ]round|always)\\b)`, `(?<soon>\\b(?:coming soon|upcoming|this (?:weekend|week|month)|next (?:week|month|year|weekend)|tomorrow|yesterday)\\b)`,
].join('|'), 'g');
const WEEKDAY = new RegExp(`^${wd}`), HOURS = /(?<!\b(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.? )\b\d{1,2}(?::\d\d)?\s*(?:(?:[ap]\.?m\b\.?)?\s*(?:-|to|until|till)\s*\d{1,2}(?::\d\d)?\s*)?(?:[ap]\.?m\b\.?|o'clock|noon\b)|\b\d{1,2}:\d\d(?:\s*-\s*\d{1,2}:\d\d)?|\b(?:at|doors|from) \d{1,2}(?![\d/]|\s*(?:-|th|st|nd|rd))\b/g;
const PAST = /\b(?:cancell?ed|opened|posted|published|updated|postponed|closed|except|sold out|past|previous(?:ly)?|every other|alternate|was|were|ended|archives?d?|not|no longer|since|established|founded|born|built|copyright)\b|\u00a9/, ENDS_ON = /\b(?:through|thru|until|till|til|closes|closing|ends|ending|by)\s*(?:on\s*)?$/, STARTS_ON = /\b(?:from|opens|opening|begins|beginning|starts|starting|coming|after)\s*(?:on\s*)?$/, JOINED = /^[\s,]*(?:-|to|through|thru|until|till|and running (?:through|until)|ends?:?)\s*(?:on\s*|the\s*)?$/;
const flat = s => s.toLowerCase().replace(/[\u2010-\u2015]/g, '-').replace(/[\u2018\u2019]/g, "'").replace(/\s+/g, ' ').trim(), number = s => LOWER.indexOf(s.slice(0, 3)), full = y => y === undefined ? null : Number(y) < 100 ? 2000 + Number(y) : Number(y);
const DAY = 864e5, SEASONAL = { summer: [5, 7], winter: [11, 1], spring: [2, 4], fall: [8, 10], autumn: [8, 10] };

/** The dates in a few words, as spans: {y, from: y => first day, to: y => last day, wd, i, end}. */
function pieces(words) {
  const s = flat(words).replace(/[$\u20ac\u00a3]\s?\d[\d,.]*/g, m => ' '.repeat(m.length)).replace(HOURS, m => ' '.repeat(m.length)), found = [];
  for (const m of s.matchAll(PIECE)) {
    const g = m.groups, at_ = { i: m.index, end: m.index + m[0].length, said: m[0] }, day = WEEKDAY.exec(m[0])?.[1], v = m.slice(1).filter((x, i) => x !== undefined && i > 0), same = (y, mth, a, b = a) => found.push({ ...at_, kind: 'date', y, wd: day ? SHORT.indexOf(day) : null, from: Y => at(Y, mth, a), to: Y => at(Y, mth, b) });
    if (g.iso) { const [y, a, b] = g.iso.split('-').map(Number); same(y, a - 1, b); }
    else if (g.slash) { if (g.slash === '1/2') continue; const [a, b, y] = g.slash.replace(WEEKDAY, '').replace(/^[,\s]+/, '').split(/[/.]/); same(full(y), Number(a) - 1, Number(b)); }
    else if (g.day) { const r = new RegExp(`${mo}\\s*${dn}(?:\\s*-\\s*${dn})?${yr}?$`).exec(m[0]); if (r) same(full(r[4] ?? r[5]), number(r[1]), Number(r[2]), Number(r[3] ?? r[2])); }
    else if (g.turned) { const r = new RegExp(`${dn}\\s+(?:of\\s+)?${mo}${yr}?$`).exec(m[0]); if (r) same(full(r[3] ?? r[4]), number(r[2]), Number(r[1])); }
    else if (g.month) { const r = new RegExp(`${mo}${yr}?$`).exec(m[0]), n = number(r[1]); if (r[1] !== 'may' || r[2] || r[3] || /^may\W*$|\b(in|of|through|until|to|-|late|early|mid)\s*-?\s*$/.test(s.slice(0, m.index) || (s === 'may' ? 'in ' : ''))) found.push({ ...at_, kind: 'month', y: full(r[2] ?? r[3]), wd: null, from: Y => at(Y, n, 1), to: Y => at(Y, n + 1, 0) }); }
    else if (g.feast) { const name = m[0].replace(/\b\w/g, c => c.toUpperCase()).replace(/'?s\b/i, x => x.toLowerCase()), on = Y => /^new year/.test(m[0]) && !/eve/.test(m[0]) ? at(Y, 0, 1) : holiday(name.replace('Years', "Year's"), Y); found.push({ ...at_, kind: 'date', y: null, wd: null, from: on, to: on }); }
    else if (g.part) { const [a, b] = SEASONAL[/summer|winter|spring|fall|autumn/.exec(m[0])[0]]; found.push({ ...at_, kind: 'month', y: /\d{4}/.test(m[0]) ? Number(/\d{4}/.exec(m[0])[0]) : null, wd: null, from: Y => at(Y, a, 1), to: Y => at(b < a ? Y + 1 : Y, b + 1, 0) }); }
    else if (g.nth) { const n = { fir: 1, '1st': 1, sec: 2, '2nd': 2, thi: 3, '3rd': 3, fou: 4, '4th': 4, las: 5 }[m[0].slice(0, 3)], d = SHORT.indexOf(new RegExp(`\\s${wd}`).exec(m[0])[1]); found.push({ ...at_, kind: 'nth', n, d }); }
    else if (g.week) found.push({ ...at_, kind: 'week', d: SHORT.indexOf(day) });
    else if (g.more) { const last = found.at(-1); if (last?.kind === 'date') { const a = Number(/\d+/.exec(m[0])[0]), of = last.from; found.push({ ...at_, kind: 'date', y: last.y, wd: null, from: Y => at(Y, of(Y).getUTCMonth(), a), to: Y => at(Y, of(Y).getUTCMonth(), a) }); } }
    else found.push({ ...at_, kind: g.now ? 'now' : 'soon' });
  }
  return { s, found };
}

/** Whether something these words are about is on, on `day`: 'on', 'over', 'later', 'other' (it's for other days), 'unsure', or '' when they say nothing about days. `first` and `last` are the days it runs between, as far as they say.
 *  `now` is the day the words were read, because that's the day "today" is about. Days are written 2026-12-23. */
export function onDay(words, day, now = day) {
  const T = new Date(`${day}T00:00:00Z`), N = new Date(`${now}T00:00:00Z`), { s, found } = pieces(words), says = (is, first = null, last = null) => ({ is, first: first && iso(first), last: last && iso(last) });
  const no = !found.length ? (/\b(?:cancell?ed|postponed|sold out)\b/.test(s) ? 'unsure' : '') : PAST.test(s) ? 'unsure' : null; if (no !== null) return says(no);
  const dates = found.filter(f => f.kind === 'date' || f.kind === 'month'), week = found.filter(f => f.kind === 'week'), year = T.getUTCFullYear();
  // On which weekdays, if they name any. "Friday - Sunday" is three of them.
  const days = new Set(); week.forEach((w, i) => { const before = week[i - 1]; days.add(w.d); if (before && JOINED.test(s.slice(before.end, w.i))) for (let d = before.d; d !== w.d; d = (d + 1) % 7) days.add(d); });
  const spans = []; let i = 0;
  while (i < dates.length) {
    const a = dates[i], b = dates[i + 1], before = s.slice(i ? dates[i - 1].end : 0, a.i), between = b && s.slice(a.end, b.i);
    // Two whole dates with nothing but their hours between them are a start and an end.
    if (b && (JOINED.test(between) || (/^[\s|]*$/.test(between) && a.y && b.y))) { spans.push([a, b]); i += 2; } else { spans.push(ENDS_ON.test(before) ? [null, a] : STARTS_ON.test(before) ? [a, null] : [a, a]); i++; }
  }
  const fits = (p, Y) => p.wd === null || [p.from(Y), p.to(Y)].some(d => d.getUTCDay() === p.wd);
  // Without a year, it's the one that has today in it, or else the nearest. A weekday can tell too: Friday the 26th isn't every year.
  const read = spans.map(([a, b]) => {
    const years = a?.y ?? b?.y, all = (years ? [years] : [year - 1, year, year + 1]).flatMap(Y => {
      if (!a) return fits(b, Y) ? [[null, b.to(Y)]] : []; if (!b) return fits(a, Y) ? [[a.from(Y), null]] : [];
      const one = a === b, from = a.y ?? (b.y && a.from(b.y) > b.to(b.y) ? b.y - 1 : b.y ?? Y), till = b.y ?? (b.to(from) < a.from(from) ? from + 1 : from); return fits(a, from) && (one || fits(b, till)) ? [[a.from(from), one ? a.to(from) : b.to(till)]] : [];
    }), far = ([x, y]) => (!x || x <= T) && (!y || y >= T) ? (x && y ? 0 : Math.abs((x ?? y) - T)) : Math.min(...[x, y].filter(Boolean).map(d => Math.abs(d - T))); return all.sort((x, y) => far(x) - far(y))[0] ?? null;
  });
  // A month with a number behind it that we couldn't read is a day we don't know, and not the whole month.
  if (read.includes(null) || dates.some(f => f.kind === 'month' && /^[\s,:-]*\d/.test(s.slice(f.end, dates.find(d => d.i > f.i)?.i)))) return says('unsure');
  if (read.length) {
    const on = read.find(([a, b]) => (!a || a <= T) && (!b || b >= T)); if (on) return days.size && !days.has(T.getUTCDay()) ? says('other') : says('on', on[0], on[1]);
    return says(read.some(([a]) => a && a > T) ? 'later' : 'over');
  }
  const nths = found.filter(f => f.kind === 'nth');
  if (nths.length) return says(nths.some(f => nth(year, T.getUTCMonth(), f.d, f.n).getTime() === T.getTime()) ? 'on' : 'other');
  if (days.size) return days.has(T.getUTCDay()) ? says('on') : says('other');
  if (found.some(f => f.kind === 'now')) return /\b(?:today|tonight)\b/.test(s) && +T !== +N ? says('over') : says('on');
  const soon = found.map(f => f.said), ahead = (T - N) / DAY, weekday = N.getUTCDay();
  if (soon.includes('this week')) return says(ahead <= (7 - weekday) % 7 ? 'on' : 'over');
  if (soon.includes('this month')) return says(T.getUTCMonth() === N.getUTCMonth() ? 'on' : 'over');
  if (soon.includes('this weekend')) return says([0, 5, 6].includes(T.getUTCDay()) && ahead < 7 ? 'on' : 'later');
  return says(soon.includes('yesterday') ? 'over' : soon.includes('tomorrow') ? (ahead === 1 ? 'on' : 'later') : 'later');
}
/** Whether a line does little else than say when: "October 3, 2026 - February 14, 2027", "Fri 12/26, 8pm", "Through January 3". */
export function saysWhen(line) {
  if (line.length > 200) return false;   // no page can make this slow
  const { s, found } = pieces(line.replace(/(\d) \| .*$/, '$1')); if (!found.length || line.length > 90) return false;
  let rest = s; for (const f of [...found].reverse()) rest = rest.slice(0, f.i) + rest.slice(f.end);
  return rest.replace(/\b(?:through|thru|until|till|til|from|to|on view|on|opens|opening|begins|starts|starting|closes|closing|ends|and|at|every|dates?|when|doors|show|exhibition|et|est|pt|ct|pst|cst|mst|noon|midnight|the)\b|\d{1,2}(?:th|st|nd|rd)\b/g, '').replace(/[^\p{L}\p{N}]/gu, '').length <= 2;
}
