// When a place is open: from what its website says to programs, from its words, and from what OpenStreetMap has. All three end up as the same thing, so they can be held against each other.
// `week` is seven days, Monday first, each a list of [from, to] in minutes after its midnight. `to` can be past 1440, which is the next morning. `days` are the dates that aren't like their week. All of it is the clock on the place's own wall.
// It would rather know nothing than guess: a locked door is worse than a place nobody knows about. Where two sets of hours differ, only what's in both of them counts.
// First comes what a single line has on it, then whether they're away for a while, and then the hours themselves.

// ---- What a line has on it that's about when: days, dates, stretches of time, "closed", and the words that are left. Hours are read from these, and so are a break that a place takes and when a show starts (agent/dated.mjs).
// Dates are only counted here, as days since 1970, and never turned into moments, so no clock change can move them.
export const DAY = 1440, WEEK = [0, 1, 2, 3, 4, 5, 6];
const written = new Map(), real = new Map();   // the same few weeks are written out again and again
export const numberOf = date => Math.round(Date.UTC(+date.slice(0, 4), date.slice(5, 7) - 1, +date.slice(8, 10)) / 864e5), dateOf = n => { let date = written.get(n); if (!date) { date = new Date(n * 864e5).toISOString().slice(0, 10); if (written.size > 2000) written.clear(); written.set(n, date); } return date; }, weekday = n => (n + 3) % 7;
const on = (y, m, d) => { const key = (y * 100 + m) * 100 + d; let date = real.get(key); if (date === undefined) { const t = new Date(Date.UTC(y, m - 1, d)); date = t.getUTCMonth() === (m - 1) % 12 && t.getUTCDate() === d ? t.toISOString().slice(0, 10) : null; if (real.size > 2000) real.clear(); real.set(key, date); } return date; };
/** The nth weekday of a month, or the last one with n = -1. Monday is 0. */
const nth = (y, m, day, n) => { const all = Array.from({ length: 31 }, (_, i) => on(y, m, i + 1)).filter(d => d && weekday(numberOf(d)) === day); return n < 0 ? all.at(-1) : all[n - 1]; };
function easter(y) { const a = y % 19, b = Math.floor(y / 100), c = y % 100, d = (19 * a + b - Math.floor(b / 4) - Math.floor((b - Math.floor((b + 8) / 25) + 1) / 3) + 15) % 30, e = (32 + 2 * (b % 4) + 2 * Math.floor(c / 4) - d - (c % 4)) % 7, f = d + e - 7 * Math.floor((a + 11 * d + 22 * e) / 451) + 114; return on(y, Math.floor(f / 31), f % 31 + 1); }
/** The days a sign on a door has names for. `shut` are the two on which nearly nobody opens, and those that count as public holidays have `ph`. */
const FEASTS = {
  "new year'?s?'? ?eve|nye": { on: y => on(y, 12, 31) }, "new year'?s'?(?: day)?|new year day|nyd": { on: y => on(y, 1, 1), ph: 1 }, "(?:martin luther king|mlk|m\\.l\\.k)[a-z., ]{0,8}(?: day)?": { on: y => nth(y, 1, 0, 3), ph: 1 }, "president'?s'? day": { on: y => nth(y, 2, 0, 3), ph: 1 },
  "good friday": { on: y => dateOf(numberOf(easter(y)) - 2) }, "easter(?: sunday| day)?": { on: easter }, "mother'?s'? day": { on: y => nth(y, 5, 6, 2) }, "memorial day": { on: y => nth(y, 5, 0, -1), ph: 1 }, "juneteenth": { on: y => on(y, 6, 19), ph: 1 },
  "(?:independence day|(?:the )?(?:fourth|4th) of july)": { on: y => on(y, 7, 4), ph: 1 }, "labor day": { on: y => nth(y, 9, 0, 1), ph: 1 }, "(?:columbus|indigenous people'?s'?) day": { on: y => nth(y, 10, 0, 2), ph: 1 }, "halloween": { on: y => on(y, 10, 31) }, "veteran'?s'? day": { on: y => on(y, 11, 11), ph: 1 },
  "thanksgiving eve": { on: y => dateOf(numberOf(nth(y, 11, 3, 4)) - 1) }, "(?:day after thanksgiving|black friday)": { on: y => dateOf(numberOf(nth(y, 11, 3, 4)) + 1) }, "thanksgiving(?: day)?": { on: y => nth(y, 11, 3, 4), ph: 1, shut: 1 },
  "(?:christmas|x-?mas) eve|nochebuena": { on: y => on(y, 12, 24) }, "christmas(?: day)?|x-?mas(?: day)?|navidad": { on: y => on(y, 12, 25), ph: 1, shut: 1 },
};
const feasts = Object.entries(FEASTS).map(([words, f]) => ({ ...f, is: new RegExp(`^(?:${words})$`) }));

const NAMES = ['mon(?:days?)?|lunes', 'tue(?:s(?:days?)?)?|martes', 'wed(?:s|nesdays?)?|miercoles', 'thu(?:rs?(?:days?)?)?|jueves', 'fri(?:days?)?|viernes', 'sat(?:urdays?)?|sabados?', 'sun(?:days?)?|domingos?'], SHORT = ['mo?', 'tu?', 'we?', 'th', 'fr?', 'sa', 'su'];
const MONTHS = ['jan(?:uary)?', 'feb(?:ruary)?', 'mar(?:ch)?', 'apr(?:il)?', 'may', 'june?', 'july?', 'aug(?:ust)?', 'sept?(?:ember)?', 'oct(?:ober)?', 'nov(?:ember)?', 'dec(?:ember)?'];
const LONG = `(?:${NAMES.join('|')})(?:'s)?`, BRIEF = `(?:${SHORT.join('|')})`, MONTH = `(?:${MONTHS.join('|')})`, NTH = '\\d{1,2}(?:st|nd|rd|th)?', YEAR = '(?:,? ?20\\d\\d)?', SPANISH = '(?= (?:lun|mar|mie|jue|vie|sab|dom)[a-z]*)';
const TIME = "(?:\\d{1,2}(?:[:.]\\d\\d)?(?::00)? ?(?:am|pm|a|p|noon|midnight)?(?![\\da-z%])|noon|midnight|midday)", TO = "(?:-|to|'?till?|until|thru|through|a)";
/** "May" is a month only where a month has to be: in a stretch of them, after "until" or "in", or with its year or the word "hours". */
const NO_DAY = '(?![a-z\\d]|\\.? ?(?!\\d{1,2}(?::\\d\\d)? ?[ap]m)\\d)';   // "May through October 11am-9pm" isn't about the 11th
const WHOLE = `(?:${MONTH})\\.?(?:,? ?20\\d\\d| ?'\\d\\d)|(?<=(?:-|\\b(?:in|during|of|until|till?|through|thru|from|since|early|late|mid|reopens?|reopening|to)) ?)(?:${MONTH})${NO_DAY}|(?:${MONTH})(?=\\.? ?(?:-|\\/|,|and|to|through|thru|until) ?(?:${MONTH})${NO_DAY}|(?: regular| holiday)? hours\\b)`;
const MARKS = [
  ['date', `(?:${MONTH})\\.? (?:the )?${NTH}(?!\\d|:\\d| ?[ap]m)(?: ?(?:-|to|through|thru|,|and|, and) ?${NTH}(?![\\d/]|:\\d| ?[ap]m| ?-)| ?(?:,|and|, and) ?\\d{1,2}-(?:1[3-9]|2\\d|3[01])(?![\\d/:]| ?[ap]m)){0,5}${YEAR}|(?:${NTH} ?(?:-|to|and) ?)?${NTH} (?:of )?(?:${MONTH})(?![a-z]|\\.? ?\\d{1,2}(?!\\d))${YEAR}|\\d{1,2}\\/\\d{1,2}(?:\\/(?:20)?\\d\\d)?(?![\\d\\/]| (?:price|off|lbs?|pounds?|oz|dozen|orders?|racks?|hours?|hrs?|inch|miles?|blocks?|pints?|cups?|pan|size)\\b)`],
  ['month', WHOLE], ['feast', `(?:${Object.keys(FEASTS).join('|')})(?![a-z])`],
  ['always', '(?<!\\b(?:within|in|least|every|about|after|for|than|to) )(?:open )?(?:24 ?(?:hours|hrs?)|24 ?\\/ ?7|round the clock)(?: a day)?'],
  ['week', "(?:(?:7|seven) (?:days|nights)(?: (?:a|per) week| ?\\/ ?week)?|every ?day(?: of the week)?|every night|nightly|daily|each day|all week(?: long)?|diario|todos los dias)(?![a-z])"],
  ['work', 'week ?days?(?![a-z])'], ['end', 'week ?ends?(?![a-z])'],
  ['time', `between ${TIME} and ${TIME}|${TIME} ?${TO} ?(?:${TIME}|clos(?:e|ing)(?![a-z]))`],
  ['day', `${LONG}\\.?(?![a-z])`], ['brief', `${BRIEF}\\.?(?=(?: ?(?:-|,|\\/|and|to|thru) ?(?:${LONG}|${BRIEF})(?![a-z]))|:? ?${TIME})`],
  ['shut', `(?:closed|cerrad[oa]s?|not (?:open|here))(?![a-z])|shut(?! (?:at|by|down|off|out|up)\\b)(?![a-z])|(?:close|off)(?= ?$)|close(?= (?:between|from) \\d)|closes?(?= (?:(?:on|every|each) )*(?:${LONG})(?<=s)(?![a-z]))`],
  ['moment', TIME], ['join', `-|(?:to|thru|through|until|'?till?)(?![a-z])|a${SPANISH}`], ['open', '\\('], ['shut_', '\\)'], ['and', `and(?![a-z])|y${SPANISH}|[,/;|•·+]`], ['word', "[a-z\\d']+"], ['other', '[^]'],
].map(([kind, is]) => [kind, new RegExp(is, 'y')]);
const whole = is => new RegExp(`^(?:${is})$`), IS_MONTH = MONTHS.map(whole), PAIR = new RegExp(`^(?:between )?(${TIME}) ?(?:and|${TO}) ?(.+)$`), DATED = new RegExp(`^(?:(${MONTH})\\.? (?:the )?(.+?)|(.+?) (?:of )?(${MONTH}))(?:,? ?(20\\d\\d))?$`), MONTHLY = new RegExp(`^(${MONTH})\\.?(?:.*(\\d\\d))?$`);
const IS_DAY = { day: NAMES.map(n => whole(`(?:${n})(?:'s)?\\.?`)), brief: SHORT.map(n => whole(`(?:${n})\\.?`)) };

/** The same line is read for the hours, for a break and for a show, and some pages have one line a thousand times. So what's on a line is found out once. Nobody may change what they get from here. */
export const remembering = (read, most = 4000) => { const had = new Map(); return (line, day = '') => { const key = `${day} ${line}`; let got = had.get(key); if (got === undefined) { got = read(line, day); if (had.size >= most) had.clear(); if (key.length < 400) had.set(key, got); } return got; }; };
/** The same letters, dashes, quotes and spaces whoever typed them, and a space where two things only stood side by side: "Winter Break12/19/26", "TuesdayClosed". */
const plainly = remembering(l => l.replace(/[\u2018\u2019\u02bc\u00b4\u2032`]/g, "'").normalize('NFKD').toLowerCase().replace(/\p{M}/gu, '').replace(/[\u2010-\u2015\u2212~\u2192]/g, '-').replace(/(?<![a-z])([ap])\. ?m\b\.?/g, '$1m').replace(/&/g, ' and ').replace(/(\d)h(\d\d)?\b/g, '$1:$2')
  .replace(/\b(20\d\d)-([01]\d)-([0-3]\d)\b/g, '$2/$3/$1').replace(/\b([01]?\d)[.-]([0-3]?\d)[.-](20\d\d)\b/g, '$1/$2/$3').replace(/\b(jan|feb|mar|apr|may|jun|jul|aug|sept?|oct|nov|dec)-(\d{1,2})(?:-(20\d\d))?\b/g, '$1 $2 $3')
  .replace(/(?<=\bclosed(?: on)?(?: and |[ \d./,-]){0,9})\b(1[0-2]|0?[1-9])\.(3[01]|[12]\d|0?[1-9])\b(?!\.?\d)/g, '$1/$2').replace(/\b(jan|feb|mar|apr|may|june?|july?|aug|sept?|oct|nov|dec)([a-z]*\.? )(\d{1,2})( ?- ?)(\d{1,2})(?![\d/])/g, (all, m, rest, a, to, b) => +b < +a && +a < 13 ? `${m}${rest}: ${a}${to}${b}` : all)
  .replace(/([a-z])(?=\d{1,2}\/\d{1,2}(?!\d))|(20\d\d)(?=\d{1,2}\/\d{1,2}\/\d\d)|(\dam|\dpm|\d [ap]m|closed)(?=(?:mon|tue|wed|thu|fri|sat|sun)[a-z]{0,6}(?![a-z]))|((?:mon|tues|wednes|thurs|fri|satur|sun)days?|(?<=^|[^a-z]|[ap]m)(?:mon|tues?|wed|thu|thurs?|fri|sat|sun))(?=closed)/g, '$& ')
  .replace(/\b(?:no|not|never)(?: on)? (?=(?:mon|tues|wednes|thurs|fri|satur|sun)days?\b)/g, 'except ').replace(/\b(new year'?s?'?|christmas|x-?mas|thanksgiving) eve ?(and|\/|-|,|through|thru|to) ?day\b/g, '$1 eve $2 $1 day').replace(/\b(?:through|thru|until|till?) (?:the end of|mid|early|late)[- ]+/g, 'through ').replace(/ *- */g, '-').replace(/\s+/g, ' ').trim());
const SHORTENED = /(?:^|[^a-z])(?:[a-z]|mon|tues?|wed|thurs?|fri|sat|sun|jan|feb|mar|apr|jun|jul|aug|sept?|oct|nov|dec|st|ave|blvd|rd|no|dr|mrs?|vs)\.$/i, HALF = /[ap]\.? ?m\.$/i, DAYISH = /^(?:mon|tue|wed|thu|fri|sat|sun|jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|new year|christmas)(?![^:]{0,40}: ?\d)/i;
/** The sentences of a line. "Jan. 4" doesn't end one, and "8 a.m. Monday" doesn't, either, but "8 p.m. Closed Friday" does. */
const sentencesOf = line => line.split(/(?<=[.!?])\s+/, 60).reduce((all, part) => { const last = all.at(-1); if (last && (HALF.test(last) ? /^[a-z\d]/.test(part) || (/\. ?m\.$/i.test(last) && DAYISH.test(part)) : SHORTENED.test(last))) all[all.length - 1] += ` ${part}`; else all.push(part); return all; }, []);
/** One time of day. Twelve is what people get wrong, so it's written out: 12am is midnight. */
function clock(s) {
  if (/^(?:12 ?)?(?:noon|midday)/.test(s)) return { h: 12, m: 0, half: 'p' }; if (/^(?:12 ?)?midnight/.test(s)) return { h: 12, m: 0, half: 'a' };
  const [, h, m = '0', half = ''] = /^(\d{1,2})(?:[:.](\d\d))?(?::00)? ?([ap])?/.exec(s) ?? []; return +h <= 24 && +m < 60 && !(half && (+h > 12 || h === '0')) ? { h: +h, m: +m, half, two: h.length === 2 && h[0] === '0' } : null;
}

/** What a date says, for whichever year it turns out to be: the days, in order, or none when there's no such day. */
function dateIn(kind, s) {
  if (kind === 'feast') { const f = feasts.find(f => f.is.test(s)); return { feast: true, in: y => [numberOf(f.on(y))] }; }
  if (kind === 'month') { const [, name, year] = MONTHLY.exec(s), m = IS_MONTH.findIndex(i => i.test(name)) + 1; return { year: year ? 2000 + +year : null, month: true, in: y => Array.from({ length: 31 }, (_, i) => on(y, m, i + 1)).filter(Boolean).map(numberOf) }; }
  const number = /^(\d{1,2})\/(\d{1,2})(?:\/(?:20)?(\d\d))?$/.exec(s), words = number ? null : DATED.exec(s), m = number ? +number[1] : IS_MONTH.findIndex(i => i.test(words?.[1] ?? words?.[4])) + 1, year = number?.[3] ? 2000 + +number[3] : words?.[5] ? +words[5] : null;
  const said = number ? [[null, number[2]]] : [...(words?.[2] ?? words?.[3] ?? '').matchAll(/(-|to|through|thru)? ?(\d{1,2})/g)].map(([, to, n]) => [to, n]);
  return { year, in(y) {
    const all = []; for (const [to, n] of said) { const last = all.at(-1); let d = on(y, m, +n); if (last !== undefined && to && d && numberOf(d) < last) d = on(y, m + 1, +n) ?? null; if (!d || (last !== undefined && numberOf(d) <= last)) return []; if (to && last !== undefined) for (let k = last + 1; k < numberOf(d); k++) all.push(k); all.push(numberOf(d)); }
    return all;
  } };
}
/** The same date is read once, and so are its days in each year. Nobody may change what they get from here either. */
const dateFrom = remembering((s, kind) => { const d = dateIn(kind, s), had = new Map(); return { ...d, in: y => { let all = had.get(y); if (!all) had.set(y, all = d.in(y)); return all; } }; });
/** How far around today anybody asks. A stretch of dates is only spelled out in there. */
const BACK = 2, AHEAD = 20;
const within = ([from, to], today) => { const all = []; for (let n = Math.max(from, today - BACK), end = Math.min(to, today + AHEAD); n <= end; n++) all.push(dateOf(n)); return all; };
/** In which year that is, when nobody wrote it: the one closest to today. One in which it isn't on the weekday they say can't be meant. */
const inYear = (d, y) => { const all = d.in(y); return d.on === undefined || weekday(all[0] ?? 0) === d.on ? all : []; }, yearsOf = (d, y) => d.year ? [d.year] : [y - 1, y, y + 1];
const nearest = (d, today) => yearsOf(d, +dateOf(today).slice(0, 4)).map(y => inYear(d, y)).filter(all => all.length).sort((a, b) => Math.abs(a[0] - today) - Math.abs(b[0] - today))[0] ?? [];
/** From one date to another. Never more than a year, and again as close to today as it can be. */
function stretch(a, b, today) {
  let best = null; for (const u of yearsOf(a, +dateOf(today).slice(0, 4))) for (const v of b.year ? [b.year] : [u, u + 1]) {
    const from = inYear(a, u)[0], to = inYear(b, v).at(-1); if (from === undefined || to === undefined || to < from || to - from > 366) continue;
    const far = Math.max(0, from - today, today - to); if (!best || far < best.far || (far === best.far && to - from < best.to - best.from)) best = { from, to, far };
  }
  return best && [best.from, best.to];
}
/** Marks that say one thing together become one date: "Thursday, December 24", "December 22 through January 5", "until January 11", "starting March 1". `dates` are the days of it, and a stretch has a `reach`, from when to when. */
function gathered(marks, day) {
  const today = numberOf(day), isDate = m => m?.is === 'date' && !m.reach, spread = (reach, more) => ({ is: 'date', ...more, reach, dates: within(reach, today) }), comma = i => marks[i]?.text === ',' ? 1 : 0;
  const turn = put => { const all = []; for (let i = 0; i < marks.length;) { const [many, m] = put(marks[i], i) || [1, marks[i]]; all.push(m); i += many; } marks = all; };
  turn((m, i) => { if (m.is !== 'day' || m.days.length > 1 || (marks[i - 1]?.is === 'join' && marks[i - 2]?.is === 'day')) return; const dash = marks[i + 1]?.text === '-', k = i + 1 + (dash ? 1 : comma(i + 1)), d = marks[k]; if (!isDate(d)) return; const said = { ...d.said, on: m.days[0] }; return dash && !nearest(said, today).length ? null : [k - i + 1, { ...d, said }]; });
  turn((m, i) => { const [a, k] = m.text === 'between' ? [marks[i + 1], i + 2] : [m, i + 1 + comma(i + 1)], b = marks[k + 1], reach = isDate(a) && isDate(b) && (m.text === 'between' ? marks[k]?.text === 'and' : marks[k]?.is === 'join') && stretch(a.said, b.said, today); return reach && [k + 2 - i, spread(reach)]; });
  turn((m, i) => {
    const k = m.text === 'as' && marks[i + 1]?.text === 'of' ? i + 2 : i + 1, d = marks[k], at = isDate(d) && !(marks[k + 1]?.is === 'join' && isDate(marks[k + 2])) ? nearest(d.said, today) : []; if (!at.length) return;
    if (m.is === 'join' && /^(?:'?till?|until)$/.test(m.text)) return [2, spread([-Infinity, at[0] - 1], { until: at[0], loose: d.said.month ? [at[0], at.at(-1)] : undefined })]; if (m.is === 'join' && /^thr/.test(m.text)) return [2, spread([-Infinity, at.at(-1)], { until: null })];
    return k > i + 1 || /^(?:from|starting|beginning|effective|since|commencing)$/.test(m.text ?? '') ? [k - i + 1, spread([at[0], Infinity])] : m.text === 'after' ? [2, spread([at.at(-1) + 1, Infinity])] : null;
  });
  return marks.map(m => { if (!isDate(m)) return m; const at = nearest(m.said, today); return m.said.month && at.length ? spread([at[0], at.at(-1)], { loose: [at[0], at.at(-1)] }) : { ...m, dates: at.map(dateOf) }; });
}

/** What a line has on it, in order. */
export const marksOf = (line, day) => marksIn(plainly(line), day);
const marksIn = remembering((s, day) => {
  const all = []; let at = 0;
  while (at < s.length && all.length < 80) {
    let hit = null; for (const [kind, is] of MARKS) { is.lastIndex = at; const m = is.exec(s); if (m?.[0]) { hit = [kind, m[0]]; break; } }
    const [kind, text] = hit, before = s[at - 1] ?? ' '; at += text.length;
    if (kind === 'word' || kind === 'other') { if (kind === 'word') all.push({ is: 'word', text }); continue; }
    const inside = /[a-z\d$.]/.test(before) && !/^(?:day|and|open|shut_|join|time|moment)$/.test(kind) || (/[\d$/.]/.test(before) && (kind === 'time' || kind === 'moment')) || ((kind === 'time' || kind === 'moment') && /^[/%]|^-\d/.test(s.slice(at)));
    if (inside && kind !== 'join' && kind !== 'and') { all.push({ is: 'word', text }); continue; }
    if (kind === 'date' || kind === 'feast' || kind === 'month') all.push({ is: 'date', said: dateFrom(text, kind), feast: kind === 'feast' });
    else if (kind === 'always') all.push({ is: 'time', spans: [[0, DAY]] });
    else if (kind === 'week' || kind === 'work' || kind === 'end') all.push({ is: 'day', days: kind === 'week' ? WEEK : kind === 'work' ? [0, 1, 2, 3, 4] : [5, 6], all: kind });
    else if (kind === 'day' || kind === 'brief') all.push({ is: 'day', days: [IS_DAY[kind].findIndex(n => n.test(text))] });
    else if (kind === 'time') { const m = PAIR.exec(text), from = clock(m[1]); all.push(from ? { is: 'time', from, to: /^clos/.test(m[2]) ? null : clock(m[2]), until: /^\d+ ?(?:until|till?)/.test(text) } : { is: 'word', text }); }
    else if (kind === 'moment') all.push({ is: 'moment', at: clock(text), text });
    else if (kind === 'shut') all.push({ is: 'shut' });
    else all.push({ is: kind === 'open' ? '(' : kind === 'shut_' ? ')' : kind, text });
  }
  return gathered(all, day);
});

// ---- When a place says that it takes a break: "We'll be closed December 22 through January 5", "Reopening March 1", "Closed for the season". Its usual hours stand right beside that, and they don't count then.
// A sentence can also be about something else that's shut, the patio or the box office. And it can leave open for how long, and then nobody knows, which is still better than a locked door.

const SAYS = /clos|shut|cerra|vacation|hiatus|recess|break|open|\bback\b|see you|resum|return|hours|no (?:shows|events|service)|on holiday|gone fishing|last day|appointment|\bseason(?:al)?\b|\bonly\b|\b(?:off|away|dark|rests?|reserved)\b/i;
const seasonOn = day => ['winter', 'spring', 'summer', 'fall'][Math.floor(+day.slice(5, 7) % 12 / 3)], NAMED = '(winter|spring|summer|fall|autumn)';
const IN_SEASON = new RegExp(`\\bclosed (?:in|during|for|over)(?: all)? (?:the |our )?${NAMED}(?: season| months?)?\\b(?! (?:break|holidays?|recess|vacation|solstice))`, 'g'), NEXT_SEASON = new RegExp(`(?:^(?:(?:we|we'll|we're|will|are|be|closed|and|,) ?){0,5}(?:reopen(?:s|ing)?|open(?:s|ing)? again|back|return(?:s|ing)?)|\\bsee you)(?: (?:again|open|all|to you)){0,2}(?: (?:in|this|next|early|late|the|mid|-)){1,3} ?${NAMED}\\b|^reopen(?:s|ing)? ${NAMED}\\b`, 'g');
/** What a sentence says about the season it is, and about another one. */
const IS_NOW = Object.fromEntries(['winter', 'spring', 'summer', 'fall'].map(s => [s, new RegExp(`\\b(?:in|during) (?:the )?${s}\\b`)])), IS_OTHER = Object.fromEntries(['winter', 'spring', 'summer', 'fall'].map(s => [s, new RegExp(`\\b(?!${s})${NAMED}\\b`)])), NEW_YEAR = /\bsee you (?:all |again |back )?in (?:the new year|(20\d\d))\b/;
const LONG_AGO = new RegExp(`^(?:way )?back in (?=(?:${MONTH})(?: 20\\d\\d)?,? (?:we|i|it|they|our|the|when|a|an)\\b)`), ROUGHLY = new RegExp(`\\b(?:early|late|mid|(?:the )?(?:beginning|start|middle|end) of) ?-? ?(?=(?:${MONTH})(?![a-z]|\\.? ?\\d))`, 'g'), SEASONAL = new RegExp(`^(?:our |the )?season(?:al(?: hours)?)?(?: is| runs)? ?[:-]? ?(?:from )?(?=(?:${MONTH})(?![a-z]))`);
const ON_A_DAY = new RegExp(`\\b(closed (?:until|till?|through|thru)|(?:back|reopen(?:s|ing)?|open again|return(?:s|ing)?)(?: (?:on|this|next|to|normal|regular|hours|business)){0,4}|closed (?:on )?(?:this|next)) (?:this |next )?((?:mon|tues?|wed(?:nes)?|thu(?:rs)?|fri|sat(?:ur)?|sun)(?:day)?)(?![a-z]|,? ?(?:\\d|${MONTH}))`, 'g');
/** Other ways to say the same: "We won't be open", "until the new year", "back in the spring", "closed until Tuesday", which is the next one from today. */
const simpler = remembering((said, day) => {
  const today = numberOf(day), at = n => dateOf(n).replace(/(\d+)-(\d+)-(\d+)/, '$2/$3/$1'), next = name => { let n = today + 1; while (!name.startsWith(['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'][weekday(n)])) n++; return at(n); };
  return plainly(said).replace(/\bre-open/g, 'reopen').replace(LONG_AGO, 'in ').replace(/(?<=\d(?:st|nd|rd|th)?) or (?=\d{1,2}(?:st|nd|rd|th)?\b(?! ?[ap]m|:))/g, ' and ').replace(/\b(?:(?:(?:will|are|is|do|does) )?not|won't|aren't|isn't|don't|doesn't) (?:be )?open(?:ing)?\b(?! yet)/g, 'closed')
    .replace(/\bon (?:(?:a|our|the|winter|christmas|family) ){0,3}holidays?(?= (?:until|till?|through|thru|from|\d|jan|dec))|\bgone fishing\b/g, 'on vacation').replace(/\b(?:until|till?|through|thru) (?:after )?(?:the )?new year(?:'?s)?(?: day)?\b(?! ?eve)/g, "through new year's day").replace(/\b(christmas(?: day)?) ?(and|to|-) ?(?:the )?new year\b(?!'|s)/g, "$1 $2 new year's day").replace(/\b(?:until|till?) after\b/g, 'through')
    .replace(ON_A_DAY, (all, how, name) => `${how.replace(/ (?:on )?(?:this|next)$/, '')} ${next(name)}`)
    .replace(/^.*\bclos.*$/, all => all.replace(/\b(?:today|tomorrow)\b/g, when => at(today + (when === 'today' ? 0 : 1))))
    .replace(/\b(until|till?|through|thru) (?:the )?(?:end|rest|remainder) of (?:the |this )?year\b/g, 'through december 31').replace(ROUGHLY, (all, i, s) => /(?:until|till?|through|thru|in|by|reopen(?:s|ing)?|back|return(?:s|ing)?) $/.test(s.slice(0, i)) ? '' : all)
    .replace(SEASONAL, 'open ').replace(/\bclosed for (?:the |our )?(?:20\d\d|off)[ -]?season\b/g, 'closed for the season').replace(IN_SEASON, (all, name) => name.replace('autumn', 'fall') === seasonOn(day) ? 'closed for the season' : name === 'winter' && /-(?:03|11)-/.test(day) ? 'closed for the holidays' : all).replace(NEXT_SEASON, (all, a, b) => (a ?? b).replace('autumn', 'fall') === seasonOn(day) ? all : 'closed until spring');
});

/** What can be shut while people still get in at the front. */
const NOT_THE_DOOR = /\b(?:patio|deck|terrace|courtyard|garden|rooftop|playground|pool|rink|trails?|roads?|streets?|lanes?|lots?|garages?|parking|elevators?|rest ?rooms?|dining room|drive-thru|lobby|offices?|phones?|lines|orders|ordering|pre-?orders?|deliver(?:y|ies)|shipping|shipments?|warehouse|online|web ?site|registrations?|applications?|entr(?:y|ies)|submissions?|calls?|voting|contest|giveaway|comments|sign-?ups?|enrollment|auction|sale|exhibits?|exhibitions?|installations?|shows?|tours?|class(?:es)?|courts?|schools?|reservations?|bookings?|nominations?|level|floor|wing)\b/g;
/** Rooms in somebody's house that can be a house of their own. In a museum it's only the cafe that's shut, in a cafe it's everything. */
const ROOM = /\b(?:cafe|coffee (?:shop|bar)|bar|lounge|taproom|speakeasy|bistro|restaurant|gift shop|library|bakery)\b/g, LARGER = /\b(?:museum|galler(?:y|ies)|theat(?:er|re)|cinema|books?|bookstore|bookshop|records|hotel|center|centre|gardens?|park|zoo|aquarium)\b/;
const bare = s => ` ${plainly(s ?? '').replace(/[^a-z\d]+/g, ' ').trim()} `, larger = s => LARGER.exec(bare(s))?.[0];
/** Whether these words name a room inside of a larger house, "Cafe hours" at a museum, or the house itself, "Museum hours". */
const isRoom = (words, name) => Boolean(larger(name)) && !larger(words) && (bare(words).match(ROOM) ?? []).some(w => !bare(name).includes(` ${w} `));
const isHouse = (words, name) => Boolean(larger(name)) && larger(words) === larger(name);
/** Whether the words before "closed" are about the place, about a part of it, or about another shop of theirs. `heads` are what stands above the hours of each. */
const telling = remembering(head => head.split(' ').filter(w => w.length > 4 && !/^(?:hours|street|avenue|location)$/.test(w)).map(w => ` ${w} `));
function about(words, name = '', heads = []) {
  const own = ` ${plainly(name).replace(/[^a-z\d]+/g, ' ')} `, said = words.replace(/'s\b/g, '').split(' ').slice(-8).join(' '), has = (all, w) => ` ${all} `.includes(` ${w} `);
  if (heads.some(h => h.includes(' ') && has(said, h))) return 'branch'; if ((said.match(NOT_THE_DOOR) ?? []).some(w => !has(own, w))) return 'part'; if (said.split(' ').some(w => w.length > 3 && has(own, w))) return 'house';
  if (LARGER.test(own) && !LARGER.test(said) && (said.match(ROOM) ?? []).some(w => !has(own, w))) return 'part';
  const all = ` ${said} `; return heads.some(h => telling(h).some(w => all.includes(w))) ? 'branch' : 'house';
}

const AWAY = /^(?:break|vacation|recess|hiatus|shutdown|off|away)$/, REST = /^(?:our|the|a|an|on|for|we|we're|we'll|be|is|are|and|annual|winter|holidays?|christmas|spring|summer|fall|short|little|staff|family|new|year's|\d+)$/;
/** What a word says about the door, if it does. "Close to the park", "a coffee break" and "closing reception" say nothing. */
function doing(marks, k) {
  const m = marks[k], w = m.is === 'word' ? m.text : m.is === 'shut' ? 'closed' : '', after = marks[k + 1]; if (!w) return '';
  if (w === 'closed' || w === 'shut' || /^closures?$|^cerra(?:mos|remos)$/.test(w)) return 'shut'; if (/^clos(?:e|es|ing)$/.test(w)) return ['date', 'moment'].includes(marks.slice(k + 1, k + 9).find(n => !/^(?:at|early|by|around|year)$/.test(n.text ?? '') && !REST.test(n.text ?? ''))?.is) ? 'shut' : '';
  if (AWAY.test(w)) return (!/^(?:off|away)$/.test(w) || /^(?:are|is|be|we're)$/.test(marks[k - 1]?.text)) && (!after || after.is === 'date' || /^(?:from|and|runs?|is|will|starts?|begins?)$/.test(after.text ?? '')) ? 'away' : ''; if (/^(?:reopen|return|resume)(?:s|ing)?$|^(?:back|reabrimos|volvemos)$/.test(w) || (w === 'open' && after?.text === 'again') || (w === 'you' && marks[k - 1]?.text === 'see')) return 'again';
  return /^(?:open|opens|opening|abierto|abrimos)$/.test(w) ? 'open' : /^(?:except|excluding|excepting)$/.test(w) ? 'except' : '';
}
/** A sentence in parts: what each says about the door, the words before that, and the dates, days and the hour after it. What stands before the first of them belongs to that one. */
function partsOf(marks) {
  const parts = [], fresh = (does, word, who) => ({ does, word, who, dates: [], days: [], at: null, from: null, words: [], first: [], over: false }); let now = fresh('', '', '');
  marks.forEach((m, k) => {
    let does = doing(marks, k); if (does === 'except') does = now.does === 'open' ? 'shut' : now.does === 'shut' ? 'open' : '';
    if (does) { const { dates, days, words } = now; now = fresh(does, m.text ?? 'closed', words.join(' ')); if (!parts.length) Object.assign(now, { dates, days }); parts.push(now); return; }
    if (m.is === 'date') { now.dates.push(m); now.over = true; } else if (m.is === 'day') now.days.push(...m.days); else if (m.is === 'word') { now.words.push(m.text); if (!now.over && now.first.length < 6) now.first.push(m.text); } else if (m.is === 'time' && (!now.does || now.does === 'open')) now.dates = [];   // those have hours of their own
    
    else if (m.is === 'moment' && now.does && !now.words.some(w => !/^(?:at|early|by|around|until)$/.test(w)) && m.at && (now.does === 'shut' ? m.at.half || /[:.]/.test(m.text) || marks[k - 1]?.text === 'at' : marks[k - 1]?.is === 'join')) now.at = (m.at.h % 12 + (m.at.half !== 'a' ? 12 : m.at.h % 12 < 6 ? 24 : 0)) * 60 + m.at.m;
    else if (m.is === 'moment' && now.does === 'open' && m.at && now.at === null && !now.words.some(w => !/^(?:at|from|around|late|on)$/.test(w))) now.from ??= (m.at.h % 12 + (m.at.half === 'p' || (!m.at.half && m.at.h < 7) ? 12 : 0)) * 60 + m.at.m;
  });
  return parts;
}

/** What can stand between "back" and the day: "We'll be back in the shop on January 5". In "back to our roots for the summer" nobody comes back, and "back at the old mill" is about another door. */
const SOON = /^(?:on|in|at|by|the|our|we|we'll|be|open|again|to|normal|regular|usual|winter|spring|hours|schedule|you|everyone|all|with|a|new|fresh|menu|full|business|as|after|for|operations?|service|bright|early|and|refreshed|rested|shop|store|starting|beginning|from|soon)$/;
/** Weekdays on which nobody's there, in a sentence that has more to say than that: "Closed Tuesdays for private events", "Our bakers rest on Mondays". The first one of a month has its dates, and of every other one nobody knows which. */
const NOBODY_IN = /\b(?:closed|shut|closes?(?= early\b| (?:(?:on|every|each) )*(?:mon|tue|wed|thu|fri|sat|sun))|dark|rests?(?! of)|no (?:[a-z]+ )?(?:service|hours)|private (?:[a-z]+ )?only|reserved for|by appointment|(?:take|takes|taking|are|is|we're) (?:[a-z]+ ){0,4}off)\b/, NOT_EVERY = /\b(?:other|some|sometimes|5th|fifth)\b/, ONES = ['1st|first', '2nd|second', '3rd|third', '4th|fourth', 'last'].map(w => new RegExp(`\\b(?:${w})\\b`));
const datesOf = (s, day) => { const nth = ONES.flatMap((w, i) => w.test(s) ? [i] : []), is = n => nth.includes(Math.ceil(dateOf(n).slice(8) / 7) - 1) || (nth.includes(4) && dateOf(n + 7).slice(8) < '08'); return nth.length ? Array.from({ length: BACK + AHEAD + 1 }, (_, i) => numberOf(day) - BACK + i).filter(is).map(n => [n, n]) : [[-Infinity, Infinity]]; };
function offIn(said, s, marks, day, ours, about) {
  const hit = NOBODY_IN.exec(s), days = hit && !IS_OTHER[seasonOn(day)].test(s) && marks.every(m => !/^(?:date|time|moment)$/.test(m.is)) ? daysIn(marks) : [], line = days.length && days.length < 6 ? lineOf(said, day) : null; if (!days.length || days.length > 5 || (line?.kind === 'plain' && line.pairs.length)) return null;
  const who = marksOf(s.slice(0, hit.index).replace(/^.*[(;:]/, ''), day).filter(m => m.is === 'word').map(m => m.text).join(' '), is = about(who); return is === 'part' || whose(who) === 'none' || !(/\b(?:we|we're|our|us|kitchen)\b/.test(who) || who.split(' ').every(w => ours(w) || NOT_EVERY.test(w))) ? null : { is, days, spans: datesOf(s, day) };
}
/** Shut, and nobody opens again before anybody could walk there. */
const GONE = /\b(?:(?:permanently|temporarily|indefinitely) (?:closed|shut)|closed (?:permanently|temporarily|indefinitely|for good|for (?:the )?(?:season|winter)(?! break| holidays?| recess)|until (?:the )?(?:spring|summer|fall|next (?:season|year|spring))|for (?:[a-z]+ )?(?:renovations?|remodel(?:ing|ling)?|construction|repairs)|until further notice)|(?<=\bthis (?:location|store|shop|restaurant|cafe|gallery) (?:is|has) )(?:now )?closed(?=[ .!]*$)|(?:have|has|we've) (?:[a-z]+ )?closed(?=[ .!]*$)|clos(?:ed|ing) (?:our|its|their) doors|out of business|no longer (?:open|in business)|cerrad[oa]s? (?:permanente|definitiva)mente)\b/;
/** Shut, and nobody opens there again. FOR_GOOD says so, whatever else is on their pages. OVER can be about an evening or a door, so it only counts on a website that doesn't say any hours. */
const FOR_GOOD = /\b(?:permanently (?:closed|shut)|closed (?:permanently|for good(?! friday))|out of business|no longer in business|cerrad[oa]s? (?:permanente|definitiva)mente)\b/, OVER = /\b(?:(?:have|has|we've) (?:(?!temporarily\b|indefinitely\b)[a-z]+ )?closed(?=[ .!]*$)|closed (?:our|its|their) doors|no longer open)\b/;
/** Whether it's the place itself that has closed for good, by who is said to and what comes after it. "Our ballroom has permanently closed" and "we have closed our Elm Street store" are about a part of it, and what stands below the name of a street is about that street. */
const STILL = /^(?:is|are|has|have|been|now|this|permanently|officially|sadly|unfortunately|)$/, isAll = ({ who, first }, above, ours) => { const said = who.split(' ').filter(w => !STILL.test(w)); return !/^(?:permanently |for good )?(?:our|the|its|their) (?!doors\b|(?:restaurant|shop|store|cafe|bakery|bar|business|location)\b)/.test(first.join(' ')) && (/(?:^| )(?:we|we're|we've)(?: [a-z]+){0,2}$/.test(who) || (said.length ? said : bare(above).trim().split(' ')).every(ours)); };
/** A break, and nobody says how long, or the sentence ends before it does. */
const VAGUE = /\bclosed for (?:the |our |a )?(?:holidays?|winter|summer|spring|fall|christmas|new year'?s?|break|vacation|private|special event)\b|\b(?:closed?|closing) (?:[a-z']+ ){0,3}(?:on|from|until|through|starting|jan|feb|mar|apr|jun|jul|aug|sept?|oct|nov|dec)[a-z]*\.?$|\bclosed (?:if|unless|when) (?:there|we|you)\b|\bclosed (?:until|till?) next (?!week\b)|\bclosed (?:for )?(?:this (?!week\b)|(?:the )?(?:rest|remainder) of\b)|(?<!\b(?:may|might|can|could|sometimes|occasionally|if|when) (?:(?:be|we are|we're) )?)\bclosed (?:due to|because|owing to)\b/, NOTHING = /\bno (?:shows|events)\b/;
/** The last day of a shop, and not of an exhibition or for an order. */
const LAST_DAY = /\b(?:our last day(?: of [a-z ]{3,20})?|the last day of (?:business|service|operations?)) (?:is|will be|was)\b/;
/** Hours that hang on something nobody here knows. */
const DEPENDS = /\b(?:show|event|weather)[- ]dependent\b|\bdepend(?:s|ing|ent)? (?:up)?on (?:the )?(?:shows?|events?|performances?|games?|weather)\b|\bvar(?:y|ies) (?:by|with) (?:the )?(?:shows?|events?|performances?)\b/;
const HOLIDAY = /\b(?:holiday|special|modified|adjusted|limited|reduced|abbreviated|shorter|shortened|different)\b[a-z ,':]{0,20}\bhours?\b/;
/** Three places or more in one list, with their hours or what's the matter under each name: whether a line there is about the place, about another one, which is its own business, or nobody can tell. Null when it's no such list. */
function listed(i, lines, day, name) {
  const told = k => marksOf((lines[k] ?? '').slice(0, 200), day).some(m => m.is === 'time' || m.is === 'shut'), title = k => lines[k]?.length < 100 && !/\d|[a-z]{3}[.!?]$/i.test(lines[k]) && !marksOf(lines[k], day).some(isWhen); if (!title(i - 1)) return null;
  const others = []; for (let k = i - 3; k > i - 14 && title(k) && told(k + 1); k -= 2) others.push(k); for (let k = i + 1; k < i + 14 && title(k) && told(k + 1); k += 2) others.push(k); if (others.length < 2) return null;
  const mine = bare(name).split(' ').filter(w => w.length > 2 && !/^(?:the|and)$/.test(w)), known = k => mine.filter(w => bare(lines[k]).includes(` ${w} `)).length, here = known(i - 1), best = Math.max(...others.map(known));
  return best > here ? 'part' : here > best ? 'house' : 'branch';
}

/** What one line says about breaks. `shut` and `unsure` are stretches from one day to another, `early` the days on which they close sooner and when, `again` is the day they're back, and `open` how it ends when nobody says: gone, vague, or only shut right now. */
function saidIn(line, i, lines, day, name, heads) {
  const open = (k, or) => marksOf((lines[k] ?? '').slice(0, 200), day).some(m => m.is === 'time' || (or && m.is === 'shut'));
  const all = [], text = line.length < 90 && /\b(?:until|till?|through|thru|from|on)$/i.test(line.trim()) && lines[i + 1]?.length < 60 ? `${line} ${lines[i + 1]}` : line;
  for (const said of sentencesOf(text)) {
    if (said.length > 600 || /\?\s*$/.test(said)) continue; const s = simpler(said, day), put = f => all.push({ i, spans: [], ...f }); if (s.length > 500 || !SAYS.test(s)) continue; if (DEPENDS.test(s)) { put({ open: 'lost' }); continue; }
    const marks = marksOf(s, day), parts = partsOf(marks), today = numberOf(day), week = /\bweek of\b/.test(s) ? 6 : 0, spans = dates => dates.flatMap(m => m.reach ? [m.reach] : m.dates.map(d => [numberOf(d), numberOf(d) + week])), timed = marks.some(m => m.is === 'time' || m.is === 'moment'), ours = w => !w || /^(?:will|we'll)$/.test(w) || REST.test(w) || PLAIN.has(w) || bare(name).includes(` ${w} `);
    const off = offIn(said, s, marks, day, ours, who => about(who, name, heads)); if (off) { put(off); continue; }
    for (const p of parts) {
      // "Harbor Road", and below it "Temporarily closed".
      const under = /^(?:(?:temporarily|permanently|currently|now|is|are) ?)*$/.test(p.who) && heads.length > 1 && lines[i - 1]?.length < 40 && !/\d/.test(lines[i - 1]), is = under ? 'branch' : about(p.who, name, heads), we = /\b(?:we|we're|we'll|us|you|on|taking)\b/.test(p.who); if (is === 'part') continue;
      // "Reopening in January", "closed until January": on which day of it, nobody knows.
      const month = () => { const loose = p.dates.flatMap(m => m.loose ?? []); if (loose.length) put({ is: 'unsure', spans: [[loose[0], loose.at(-1)]], loose: true }); }; if (p.does === 'shut' && p.dates.some(m => m.until)) month();
      if (p.at !== null && !p.dates.length && IS_NOW[seasonOn(day)].test(s)) put({ early: p.at, spans: [[-Infinity, Infinity]] });
      if (p.at !== null && p.dates.length) put({ early: p.at, spans: spans(p.dates) });
      else if (p.does === 'open' && p.dates.length && p.who.split(' ').every(ours)) {
        const all = spans(p.dates), long = all.every(([a, b]) => b - a > 45 && b - a < 366);
        if (p.from !== null) put({ late: p.from, spans: all });
        // "Open May through October", and today it's December. "We open January 15" says that nobody can come in before.
        else if (!timed && long && !all.some(([a, b]) => a <= today && today <= b) && about(plainly(lines[i - 1] ?? ''), name) !== 'part') put({ is: p.days.length ? 'unsure' : is, spans: [[-Infinity, Math.min(...all.map(([a]) => a > today ? a : a + 365)) - 1]], open: null });
        else if (!timed && !p.dates.some(m => m.reach) && (/^(?:again )?for (?:the|our) (?:new |winter |summer |spring |20\d\d )?season\b/.test(p.first.join(' ')) || ((p.word === 'opening' ? /\b(?:we're|we are|we will be)$/ : /^(?:we|we will|we'll)$/).test(p.who) && p.first.every(w => /^(?:on|our|the|doors|to|public)$/.test(w))))) put({ again: all[0]?.[0], sure: true });
      }
      else if (/\bgrand$/.test(p.who) && p.word === 'opening' && p.dates.length && spans(p.dates)[0]?.[0] > today) put({ is: 'unsure', spans: [[-Infinity, spans(p.dates)[0][0] - 1]] });
      else if (p.does === 'shut' && (p.dates.length || !p.days.length)) put({ is, days: p.days, spans: spans(p.dates), open: p.dates.length ? p.word === 'closed' && /\bfor good\b(?! friday)|\bpermanently\b/.test(s) && spans(p.dates).every(([a]) => a <= today) ? 'gone' : null : GONE.test(s) ? 'gone' : VAGUE.test(s) ? 'vague' : 'now', good: !isAll(p, lines[i - 1] ?? '', ours) ? 0 : FOR_GOOD.test(s) || p.dates.length ? 2 : OVER.test(s) ? 1 : 0 });
      // "Winter Break 12/21 to 1/15" is a heading. What stands below it can be when they're open then, but not below another heading, "Hours".
      else if (p.does === 'away' && (we || p.who.split(' ').every(w => !w || REST.test(w)))) { if (we || (p.dates.length && (parts.some(q => q.does === 'shut') || (!open(i + 1) && (!open(i + 2) || OPEN.test(plainly(lines[i + 1]))))))) put({ is, spans: spans(p.dates), open: p.dates.length ? null : 'now' }); }
      else if (p.does === 'again' && p.dates.length && (/^(?:reopen|resume|open)/.test(p.word) || (/^$|\b(?:be|we'll|we're|are|coming|welcom(?:e|ing)|see)\b|\bwe(?: will)?$/.test(p.who) && p.first.every(w => SOON.test(w))))) { const [[from]] = [...spans(p.dates), [NaN]]; const usual = /\b(?:hours|schedule|operations?)\b/.test(`${p.who} ${p.first.join(' ')}`), back = /^(?:reopen|open|back)/.test(p.word); if (back || we || usual) month(); if (back || we || usual) put({ again: from, sure: back || /\bback\b|^(?:we|we'll|we will)$/.test(p.who), usual }); }
    }
    if ((NOTHING.test(s) && /\b(?:holidays?|break)\b/.test(s)) || /\bclos(?:e|es|ing) (?:(?:our|its|their) doors|permanently|for good|forever)\b/.test(s)) put({ open: 'vague' });
    // "Winter hours: weekends only": the other days they're shut, if it's winter.
    const some = /\b(?:only|in|during)\b/.test(s) && /\b(?:open|hours)\b|^(?:winter|spring|summer|fall)\b/.test(s) && !timed ? lineOf(said, day) : null, open7 = (/\bonly\b/.test(s) || some?.during) && some?.kind === 'plain' && !some.pairs.length && !some.what && some.when?.every(p => p.days) ? some.when.flatMap(p => p.days) : [];
    if (open7.length > (/\bonly\b/.test(s) ? 0 : 2) && !IS_OTHER[seasonOn(day)].test(s)) put({ days: [0, 1, 2, 3, 4, 5, 6].filter(d => !open7.includes(d)), spans: some.during ?? [[-Infinity, Infinity]] });
    if (/\b(?:we(?:'ll| will)? (?:be )?(?:back|reopen|return)|^reopening) (?:very |real )?soon\b|^(?:(?:the|our|20\d\d) ){1,3}season (?:has (?:now )?(?:ended|come to an end)|is (?:now )?over)\b/.test(s)) put({ open: 'vague' });
    const after = day.slice(5, 7) === '12' && NEW_YEAR.exec(s); if (after && +(after[1] ?? 9999) > +day.slice(0, 4)) put({ is: 'unsure', spans: [[today, numberOf(`${+day.slice(0, 4) + 1}-01-01`)]] });
    // Nobody knows how long ago "this week" was written, so it only takes the next days.
    if (/\bclosed (?:for )?(?:this|(?:until|till?) next) week\b/.test(s)) put({ is: 'unsure', spans: [[today, today + 7]] });
    const dates = marks.filter(m => m.is === 'date'), named = spans(dates); if (named.length && LAST_DAY.test(s)) put({ spans: [[named.at(-1)[1] + 1, Infinity]] }); if (named.length && /\bno service\b/.test(s)) put({ is: 'unsure', spans: named });
    // "Holiday hours Dec. 23 to Jan. 2", and then none.
    if (HOLIDAY.test(s) && dates.length && !marks.some(m => m.is === 'time' || m.is === 'shut') && !open(i + 1, true) && !open(i + 2, true)) put({ is: 'unsure', spans: spans(dates) });
  }
  const among = all.length ? listed(i, lines, day, name) : null; return among === 'part' ? [] : among ? all.map(f => f.is === 'unsure' ? f : { ...f, is: among }) : all;
}

/** "Closes on federal holidays", "holiday hours may vary": then public holidays aren't days like the others, and nobody knows which. Where a list says which, only those count, and `the holidays` are a season. */
const HOLIDAYS = /(?<!\bhappy )\bholidays\b|\b(?:bank|public|federal|national|legal|major|state) holiday\b|\bholiday (?:hours|schedule)\b/, OTHERWISE = /\b(?:clos(?:e|es|ed|ing|ures?)|shut|not open|no (?:[a-z]+ )?(?:hours|service)|except(?:ing|ions?)?|exclud(?:es?|ing)|observ(?:e|es|ed|ing)|var(?:y|ies)|differ(?:s|ent)?|affect(?:s|ed)?|changes?|off|limited|reduced|modified|most|some)\b|\b(?:for|about|check|see|view|call|ask)\b.{0,30}\bholiday (?:hours|schedule)\b/, NO_VISIT = /\b(?:orders?|ship(?:s|ped|ping|ments?)?|deliver\w*|parking|business days|rates?|prices?|specials|happy hour|valid|offers?|discounts?)\b/;
const holidaysOff = (lines, day) => lines.some((l, i) => l.length < 2000 && /holiday/i.test(l) && sentencesOf(l).some(said => {
  const s = plainly(said), at = HOLIDAYS.exec(s), after = s.slice(at?.index), lists = text => marksOf(text.slice(0, 200), day).some(m => m.feast); if (!at || /\?$/.test(s) || !OTHERWISE.test(s) || NO_VISIT.test(s) || (/\bthe holidays\b/.test(s) && !/\bhours\b/.test(s)) || /\b(?:including|even on|(?<!not )open(?: on)?(?: all)?) holidays\b/.test(s)) return false; return !(/^holidays? ?[:(-](?! ?(?:including|such as|like))/.test(after) && lists(after.length > 20 ? after : lines[i + 1] ?? '')); }));

/** So many letters about closures are read on one website, three times what the wordiest real one has. After that nobody knows, and a page made to keep us busy can't. */
const MOST_SAID = 60_000;
/** What the pages say about breaks: the days the place is `shut`, those nobody can be sure about, those on which it closes `early` and when, whether it's `gone` for good or for a season, how sure it is that it's for `good`, and whether it's shut for a while and nobody says how long, so it's `lost`. */
function pausesIn(pages, day, { name = '', heads = [] } = {}) {
  let left = MOST_SAID; const today = numberOf(day), sum = { shut: new Set(), unsure: new Set(), early: new Map(), late: new Map(), gone: false, good: 0, vague: false, lost: false };
  for (const lines of pages) {
    const facts = lines.flatMap((l, i) => l.length < 2000 && SAYS.test(l) && (left -= l.length) > 0 ? saidIn(l, i, lines, day, name, heads) : []); let last = null; if (left <= 0) sum.vague = true;
    for (const f of facts) {
      if (f.again === undefined) { if (f.early === undefined && f.late === undefined && !f.loose) last = f; continue; }
      if (!(f.again > today)) continue; const near = last && f.i - last.i < 4 ? last : null, until = f.again - 1, end = near?.spans.at(-1);
      if (!near) { if (f.sure) f.spans.push([-Infinity, until]); else if (f.usual) Object.assign(f, { is: 'unsure', spans: [[-Infinity, until]] }); }
      else if (!end) { near.spans.push([-Infinity, until]); near.open = null; } else if (end[1] === Infinity) end[1] = until; else if (end[1] < until) near.spans.push([end[1] + 1, until]);
    }
    for (const { is, days = [], spans, early, late, open, good = 0 } of facts) {
      if (open === 'gone' && is !== 'branch') sum.good = Math.max(sum.good, good);
      if (open === 'gone' || open === 'vague' || open === 'lost') sum[is === 'branch' ? 'lost' : open] = true;
      for (const [from, to] of spans) for (let n = Math.max(from, today - BACK), end = Math.min(to, today + AHEAD); n <= end; n++) if (early !== undefined) sum.early.set(dateOf(n), early); else if (late !== undefined) sum.late.set(dateOf(n), late); else if (!days.length || days.includes(weekday(n))) (is === 'branch' || is === 'unsure' ? sum.unsure : sum.shut).add(dateOf(n));
    }
  }
  return sum;
}

// ---- The hours.
const pad = n => String(n).padStart(2, '0');
/** A line without any of these isn't about hours. Most lines aren't, and this is quick to see. */
const MAYBE = /\d|\ud835|clos|cerrad|noon|midnight|not open|day|daily|nightly|week ?end|\b(?:mon|tues?|wed|thu|thurs?|fri|sat|sun|lun|mar|mie|jue|vie|sab|dom|holidays?|christmas|new year|thanksgiving|easter|halloween|juneteenth|nye)|\b(?:january|february|march|april|may|june|july|august|september|october|november|december)\b.{1,12}\b(?:january|february|march|april|may|june|july|august|september|october|november|december)\b/i;
/** Words that say nothing about whose hours these are. */
const PLAIN = new Set("open opens opening opened hours hour hrs from our we are we're is it's the of at on or am pm a in for both all store shop restaurant business operating operation regular normal standard general current currently now public weekly week schedule horario abierto only also mst pst est cst mt pt et ct edt cdt mdt pdt with time times day days year round location locations cafe coffee bakery shoppe market museum gallery studio taproom lobby dine-in dine room inside indoor walk-in walk-ins retail summer winter spring fall autumn season seasonal weekday weekdays weekend weekends address phone info".split(' '));
/** Whose hours they are, when that matters. A happy hour isn't when a place opens, nor is the box office, and lunch and dinner together are. */
const WHOSE = [
  ['none', /\b(?:every|1st|first|2nd|second|3rd|third|4th|fourth|other|happy|specials?|deals?|trivia|karaoke|music|dj|live|bingo|night|party|game|deliver(?:y|ies)|catering|offices?|chat|support|customer|reservations?|tours?|class(?:es)?|lessons?|rentals?|parking|events?|shows?|doors|performances?|matinees?|admission|free|served?|available|meets?|today|tonight|tomorrow|pre-?orders?|early bird|students?|members?|kids|story ?time|workshops?|last|appointments?|meetings?|mass|worship|playground|pool|gym|desk|gates?|staffed|voicemail|will call|group sales|phone (?:lines?|calls?|hours|orders)|phones|(?:by|over the) phone|phone(?= |$)(?! (?:number |no )?\d)|calls|call (?:us|center|centre)|hotline|fax|text|pick ?up|curbside|drive[- ]?(?:thru|through)|quiet|seniors?|receiving|shipping|warehouse|wholesale|leasing|reception|rehearsals?|practice|league|camps?|auditions?|open (?:mic|play|skate|house|gym|studio|swim|jam|decks)|volunteers?|donations?|drop ?off|check ?in|services|sessions?|courtesy|concierge)\b/],
  ['kitchen', /\b(?:kitchen|cocina)\b/],
  ['feast', /\b(?:holidays?|special|modified|temporary|feriados?)\b/], ['meal', /\b(?:breakfast|brunch|lunch|dinner|supper|all day dining|desayuno|almuerzo|cena|dining)\b/],
];
const whose = words => WHOSE.find(([, is]) => is.test(words))?.[0] ?? (words.split(' ').some(w => w && !PLAIN.has(w)) ? 'name' : 'plain');
/** Hours that are called hours. */
const OPEN = /\b(?:hours?|open|opens|opening|horario|abierto)\b/;
/** What a button says, or an address or a number, is nobody's name for a set of hours. */
const ASIDE = /(?:^|\D)(?!20\d\d(?!\d))\d{3}|@|^(?:get )?directions|^(?:order|call|view|see|read|click|book|reserve|contact|follow|learn|menus?|map|sign up|subscribe|find|visit|shop|join|explore|pick ?up|download|email|more|buy|donate)\b/;

const slip = (from, to) => from < DAY / 2 && to < from && to >= 6 * 60;   // "11am - 9am": somebody meant the evening
/** From and to, in minutes. Null when it could be two things: "7-11" is a breakfast place or a bar. `meal` can settle it. */
function span(a, b, meal = '') {
  if (!a || !b) return null;
  const at = (t, half) => (t.h % 12 + (half === 'p' ? 12 : 0)) * 60 + t.m, sure = (from, to) => to === from || slip(from, to) ? null : [from, to === DAY - 1 ? DAY : to > from ? to : to + DAY], late = t => (t.h % 12) * 60 + t.m;
  if (a.half && b.half) return sure(at(a, a.half), at(b, b.half));
  if (!a.half && !b.half && (a.h > 12 || b.h > 12 || !a.h || !b.h || a.two)) return a.h < 24 && !(a.two && b.h < 13 && b.h <= a.h) ? sure(a.h * 60 + a.m, b.h * 60 + b.m) : null;   // a clock with 24 hours
  if (a.half) { if (a.half === 'p') { const from = at(a, 'p'), to = [at(b, 'p'), at(b, 'a') + DAY].filter(t => t > from).sort((x, y) => x - y)[0]; return sure(from, to); } return b.h !== 12 && late(b) <= late(a) ? sure(at(a, 'a'), at(b, 'p')) : null; }
  if (b.half === 'p') return at(a, 'p') < at(b, 'p') ? sure(at(a, 'p'), at(b, 'p')) : sure(at(a, 'a'), at(b, 'p'));   // "5-9pm" is an evening, "11-9pm" a day
  if (b.half === 'a') return b.h !== 12 && a.h !== 12 && late(a) < late(b) ? sure(at(a, 'a'), at(b, 'a')) : a.h === 12 || a.h < 7 ? sure(at(a, 'p'), at(b, 'a')) : a.h > 9 ? sure(at(a, 'a'), at(b, 'a')) : null;
  if (a.h === 12) return b.h === 12 ? null : sure(at(a, 'p'), at(b, 'p'));
  if (/dinner|supper|cena/.test(meal) && a.h < 10) return sure(at(a, 'p'), b.h === 12 || late(b) <= late(a) ? at(b, 'a') : at(b, 'p'));
  if (/lunch|brunch|breakfast/.test(meal) && a.h > 5) return sure(at(a, 'a'), b.h === 12 || late(b) <= late(a) ? at(b, 'p') : at(b, 'a'));
  if (a.h > 6) return b.h !== 12 && late(b) <= late(a) ? sure(at(a, 'a'), at(b, 'p')) : null;
  return a.h < 6 && b.h !== 12 && late(b) > late(a) ? sure(at(a, 'p'), at(b, 'p')) : a.h === 6 && b.h === 6 ? sure(at(a, 'a'), at(b, 'p')) : null;
}

const range = (a, b) => { const all = []; for (let d = a; ; d = (d + 1) % 7) { all.push(d); if (d === b) return all; } };
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b), meets = (a, b) => a.some(([f, t]) => b.some(([g, u]) => f < u && g < t)), sorted = spans => [...spans].sort((a, b) => a[0] - b[0]);
/** What's left of one without the other, and only what's in both. */
export const without = (a, b) => b.reduce((left, [g, u]) => left.flatMap(([f, t]) => u <= f || g >= t ? [[f, t]] : [[f, g], [u, t]].filter(([x, y]) => x < y)), a);
const common = (a, b) => sorted(a.flatMap(([f, t]) => b.flatMap(([g, u]) => Math.max(f, g) < Math.min(t, u) ? [[Math.max(f, g), Math.min(t, u)]] : [])));
const joined = spans => sorted(spans).reduce((all, [f, t]) => { const last = all.at(-1); if (last && f <= last[1]) last[1] = Math.max(last[1], t); else all.push([f, t]); return all; }, []);

const isWhen = m => ['day', 'date', 'time', 'shut'].includes(m.is), isWord = (m, is) => m?.is === 'word' && is.test(m.text), EXCEPT = /^(?:except|excluding|excepting|but)$/, LUNCH = /^(?:for|lunch|a|break|siesta|except|excluding)$/, TAKES = /^(?:clos(?:es?|ing)|early|appointments?|only)$/, AGAIN = /^(?:reopen(?:s|ing)?|re|back|resumes?|returns?|again)$/;
/** What's in brackets is an aside, unless it's the date of the day before it, the times, or when they're shut. */
function unwrapped(marks) {
  for (let from; (from = marks.findIndex(m => m.is === '(')) >= 0;) { const end = marks.findIndex((m, i) => i > from && m.is === ')'), to = end < 0 ? marks.length : end, inside = marks.slice(from + 1, to), is = kind => inside.some(m => m.is === kind), words = inside.filter(m => m.is === 'word').map(m => m.text), keep = inside.some(isWhen) && (words.every(w => PLAIN.has(w) || LUNCH.test(w)) || (is('day') && (words.some(w => TAKES.test(w)) || (is('moment') && whose(words.join(' ')) !== 'none')))); marks.splice(from, to - from + 1, ...(keep ? inside : [])); }
  return marks.filter(m => m.is !== ')');
}
/** "10-5 or by appointment" is open from ten to five. Days that are only by appointment aren't for somebody who walks by. */
function withoutAppointments(marks) {
  const i = marks.findIndex(m => isWord(m, /^appointments?$/)); if (i < 0 || !isWord(marks[i - 1], /^by$/) || !marks.some(m => m.is === 'time')) return;
  let k = i - 1; while (k > 0 && (['and', 'join'].includes(marks[k - 1].is) || isWord(marks[k - 1], /^(?:or|also|open|available|private)$/))) k--;
  const by = marks.slice(k, i - 1), days = marks[k - 1]?.is === 'day', to = i + (isWord(marks[i + 1], /^only$/) ? 2 : 1); while (k > 0 && ['day', 'and', 'join'].includes(marks[k - 1].is)) k--;
  if (days ? marks.slice(0, k).some(m => m.is === 'time') : by.length && !isWord(marks[i + 1], /^only$/)) return daysIn(marks.splice(k, to - k));
}
/** "Closed Sundays and most holidays": the holidays are days of their own, which nobody named. */
function withoutHolidays(marks) {
  const i = marks.findIndex(m => isWord(m, /^(?:holidays?|feriados?|festivos?)$/)); if (i < 0 || isWord(marks[i + 1], /^(?:hours?|schedule|horario|season|break|party|market)$/)) return false;
  let k = i; while (k > 0 && isWord(marks[k - 1], /^(?:on|for|all|most|major|some|certain|select|public|federal|national|state|city|campus|university|school|legal|bank|observed|the|and|us|u|s|other|including|incl|in)$/)) k--; const before = marks[k - 1], linked = before?.is === 'and';
  if (marks.slice(Math.max(0, i - 3), i).some(m => m.text === 'for') && !marks.slice(k, i).some(m => /^(?:all|most|major|public|federal|national|campus|bank)$/.test(m.text))) return false;   // "Closed for the holidays" is a break they take
  const shut = marks.slice(0, k).findLast(m => m.is === 'shut' || m.is === 'time' || isWord(m, EXCEPT)), alone = before === shut && before?.is === 'shut'; if (!before && !marks.slice(i + 1).some(isWhen)) return false;
  marks.splice(alone || linked || isWord(before, EXCEPT) ? k - 1 : k, i - k + (alone || linked || isWord(before, EXCEPT) ? 2 : 1)); return shut?.is === 'shut' || (shut?.is === 'word' && !marks.slice(0, k).some(m => m.is === 'shut'));
}

/** How strongly a sign keeps two things apart. "Closed Sunday & Monday, Tuesday to Saturday 10-6" is parted at the comma. */
const apartBy = text => !text ? 2 : /^(?:and|y|\/|\+)$/.test(text) ? 0 : text === ',' ? 1 : 3;
const manyDays = when => when.flatMap(p => p.days ?? p.dates ?? []).length;
/** Days and times side by side as pairs, or null when it could be read in two ways. `W` is when, `T` a time and `X` shut, so "WTXW" is "Tue-Sun 11-9, closed Mondays". */
function pairsOf(runs) {
  const kind = r => r.when ? 'W' : r.what.length ? 'T' : 'X', order = runs.map(kind).join(''), pair = (w, v) => [w.when, v.what];
  const go = (runs, first) => { const pairs = []; let i = 0; while (i < runs.length) { const [a, b] = [runs[i], runs[i + 1]], k = kind(a) + (b ? kind(b) : ''); if (k === 'WX' || k === (first === 'W' ? 'WT' : 'WX')) pairs.push(pair(a, b)); else if (k === 'XW' || (first === 'T' && k === 'TW')) pairs.push(pair(b, a)); else if (k === 'W' && first === 'W') return { pairs, when: a.when }; else return null; i += 2; } return { pairs }; };
  if (order === 'WXW' && runs[1].by && !runs[2].by) return { pairs: [pair(runs[2], runs[1])] };   // "Tuesday to Saturday, closed Sunday & Monday"
  const once = go(runs, 'W') ?? go(runs, 'T'); if (once) return once; if (runs.length === 1) return { pairs: [], what: runs[0].what };
  // "Closed Monday & Tuesday 9-5", "Closed Sunday, Monday & Tuesday 9-5": nobody is open on Tuesday there. Between a closed day and the hours, days are only parted after two that belong together, when the hours get three days or more, or when nothing else would work out.
  const parted = runs.flatMap((r, i) => {
    const [before, after] = [runs[i - 1], runs[i + 1]]; if (!r.when || r.when.length < 2 || !before || !after) return [r]; const by = r.when.map((p, k) => k ? apartBy(p.by) : -1), most = Math.max(...by), at = by.indexOf(most), [a, b] = [r.when.slice(0, at), r.when.slice(at)];
    const clear = (before.what?.length && after.what?.length) || runs.length > 3 || by.slice(1, at).some(n => n < most) || manyDays(after.what?.length ? b : a) > 2; return most > 0 && clear && by.lastIndexOf(most) === at ? [{ when: a }, { when: b }] : [r];
  });
  const twice = parted.length > runs.length ? go(parted, 'W') ?? go(parted, 'T') : null; if (twice) return twice;
  if (/^T(?:XW|WX)+$/.test(order) && manyDays(runs.flatMap(r => r.when ?? [])) < 4 && !(kind(runs[1]) === 'W' && runs[1].when.some((p, k) => k && apartBy(p.by)))) { const rest = go(runs.slice(1), 'T'); return rest && { ...rest, what: runs[0].what }; }   // "11-9, closed Mondays"
  return null;
}

const BESIDE_IT = /\d{3}[-. ]\d{4}|\b(?:last|final|street|st|avenue|ave|road|rd|boulevard|blvd|drive|dr|lane|ln|way|highway|hwy|plaza|square|court|ct|place|pl|parkway|pkwy|alley)\b/;
const STREET = /(?<![\d:.#-]|[-:] |to )\b\d{1,5}[a-z]?(?: (?!(?:am|pm|to|on|at|the|every|daily|days?|and|or|from|until|open|closed|(?:mon|tues?|wed(?:nes)?|thu(?:rs)?|fri|sat(?:ur)?|sun)(?:day)?s?)\b)[a-z][a-z.']*| \d{1,3}(?:st|nd|rd|th)){1,4}? (?:street|st|avenue|ave|road|rd|boulevard|blvd|drive|dr|lane|ln|way|highway|hwy|plaza|square|court|ct|place|pl|parkway|pkwy|alley)\b\.?(?:,? (?:suite|ste|unit|#) ?[\w-]+)?(?:,? [a-z][a-z. ]{2,25}?,? [a-z]{2},? \d{5}(?:-\d{4})?)?/g;
const PHONE = '(?<![\\w-])(?:\\+?1[-. ])?\\(?\\d{3}\\)?[-. ]{1,2}\\d{3}[-. ]\\d{4}(?![\\w-])', PHONES = new RegExp(PHONE, 'g'), CALL = new RegExp(`(^|[|\\u2022\\u00b7;,/] ?)(?:(?:call|phone|tel|telephone|ph|text|fax)[.: ]+)?${PHONE} ?(?=$|[|\\u2022\\u00b7;,/.])`, 'g');
/** Who's let in last. Beside the hours, that can also be the last tour or the last ticket. */
const LET_IN = 'seating|orders?|entry|entrance|admission', LET_IN_TOO = `${LET_IN}|admittance|tickets?|tours?|guests?|visitors?`, AGO = '(\\d{1,2}|half an|an|one)[ -]?(hours?|hrs?|min(?:ute)?s?) (?:before|prior to) clos', LATEST = new RegExp(`[,;|. -]*(?:with |and )?(?:the |a |our )?\\b(?:last|final) (?:${LET_IN_TOO}|call)\\b[a-z ,:]{0,40}?(?:${AGO}(?:es?|ing)|${TIME})[^\\d|]{0,30}$`);
/** A line without what only stands beside the hours: an address, a phone number, and the last people they let in, which `lastIn` hears. After "Call" and a number they're the phone's, so the word stays. */
function tidied(text) { const s = plainly(text); if (!BESIDE_IT.test(s)) return text; const left = s.replace(CALL, '$1').replace(PHONES, ' | ').replace(STREET, ' | '), all = text.length > 160 ? left : left.replace(LATEST, ''); return all === s ? text : all; }

/** All weekdays a line names, and the ones between them. */
const daysIn = marks => [...new Set(marks.flatMap((m, i) => { const to = marks[i + 1]?.is === 'join' && marks[i + 2]; return m.is !== 'day' ? [] : to?.is === 'day' && m.days.length === 1 && to.days.length === 1 ? range(m.days[0], to.days[0]) : m.days; }))];
/** "Thursdays until 8", "Sundays we open at noon", "(10pm Fri & Sat)": days with one end of their own. They're taken out of the line, so the other days have its hours for themselves. */
function endsIn(marks) {
  const all = [], near = m => m?.is === 'join' || (m?.is === 'word' && (PLAIN.has(m.text) || /^(?:clos(?:es?|ing)|early|late|stay|by|after|nights?)$/.test(m.text))), more = (k, by) => /^(?:and|join)$/.test(marks[k + by]?.is) && marks[k + 2 * by]?.is === 'day';
  for (let i = 0; i < marks.length; i++) if (marks[i].is === 'moment') { let a = i, b = i; while (near(marks[a - 1])) a--; const back = marks[a - 1]?.is === 'day'; while (near(marks[b + 1])) b++;
    if (back) { a--; while (more(a, -1)) a -= 2; if (marks[a - 1]?.is === 'shut') a = marks.findLastIndex((m, k) => k < i && m.is === 'day'); } else { if (marks[++b]?.is !== 'day') continue; while (more(b, 1)) b += 2; if (marks[b + 1]?.is === 'time') continue; }   // "Kitchen closes at 3. Fridays 9-9"
    const before = marks.slice(Math.max(0, i - 2), i).map(m => m.is === 'join' ? '-' : m.text).join(' '), to = marks[i + 1]?.is === 'join' ? marks[i + 2] ?? null : undefined; all.push({ days: daysIn(marks.slice(a, b + 1)), at: !to || to.is === 'shut' || to.text === 'late' ? marks[i].at : null, end: /-$|\bcloses?(?: at| by)?$/.test(before), start: to !== undefined || /\b(?:from|after|opens?(?: at| by)?)$/.test(before) }); marks.splice(a, b - a + 1); i = a - 1;
  } return all;
}

/** A line as pairs of when and what: [days or dates, times, and in which part of the year]. What has no partner on its own line waits for one on the next: `when` and `what`. Null for a line that isn't about hours, or says too much else. */
function lineOf(text, day) {
  let marks = marksOf(tidied(text), day).reduce((all, m) => { const last = all.at(-1); if (m.is === 'moment' && last?.is === 'moment' && m.at?.half && last.at?.half) all[all.length - 1] = { is: 'time', from: last.at, to: m.at }; else all.push(m); return all; }, []); if (!marks.some(isWhen)) return null;
  marks = unwrapped(marks); if (isWord(marks[0], EXCEPT) && !marks.some(m => m.is === 'time')) marks[0] = { is: 'shut' };   // "Except Wednesdays", below "Every day 8-3"
  const asked = withoutAppointments(marks); if (marks.some(m => isWord(m, AGAIN)) && marks.some(m => m.is === 'shut') && !marks.some(m => m.is === 'time')) return null;   // pausesIn hears that
  const feastsOff = withoutHolidays(marks), said = marks.filter(m => m.is === 'word').map(m => m.text), timed = marks.some(m => m.is === 'time');
  // "Closed every Monday" is about Monday, and "every Monday 7-9" about something that's on then.
  const words = (timed ? said.filter(w => !/^(?:clos(?:es?|ing)|early|stay)$/.test(w)) : !marks.some(m => m.is === 'shut') ? said : said.filter(w => !/^(?:every|each|please|note|always)$/.test(w))).filter((w, i, all) => !(EXCEPT.test(w) && i < all.length)).join(' '), kind = whose(words), named = daysIn(marks), edges = kind === 'none' ? [] : endsIn(marks), odd = m => m.is === 'word' && !PLAIN.has(m.text) && !EXCEPT.test(m.text), first = marks.findIndex(isWhen), last = marks.findLastIndex(isWhen), heading = marks.some(m => m.all && m.all !== 'week') && /\bhours?\b/.test(words) && !timed;
  const more = { words, kind }, count = (from, to) => marks.slice(from, to).filter(m => odd(m) || m.is === 'moment').length;
  if (first < 0) return feastsOff || edges.length ? { pairs: [], edges, ...more } : null; if (count(0, first) > 6 || count(first, last) > 2 || count(last + 1, marks.length) > 2) return null;
  // "Weekend hours: Fri & Sat" is about those two, and "Weekend hours" alone can be a heading.
  if (heading && marks.some(m => m.is === 'day' && !m.all)) marks = marks.filter(m => !m.all);
  if (!marks.some(m => m.is === 'time' || m.is === 'shut')) {
    if (kind !== 'none' && (edges.length || (named.length && marks.some(m => m.is === 'moment')))) return { pairs: [], edges, lost: daysIn(marks), ...more };   // "Sunday 11 until sold out"
    if (kind === 'none' || (kind === 'name' && !marks.some(m => m.reach))) return named.length ? { pairs: [], idle: true, ...more } : null;
  }
  const weekly = marks.some(m => m.is === 'day'), meal = kind === 'meal' ? words : '', periods = []; let runs = [], link = null, open = false;
  const gaps = [];
  for (const [i, m] of marks.entries()) {
    const tail = runs.at(-1);
    if (m.is === 'join' || m.is === 'and') { link = link === 'join' ? link : m.is === 'join' ? 'join' : m.text; continue; }
    if (isWord(m, /^opens?$/)) { open = true; if (runs.length && !tail.open) runs.push({ open: true, by: link }); else if (!runs.length) runs.push({ open: true }); }
    else if (isWord(m, EXCEPT) && marks.slice(i + 1).find(isWhen)) runs.push({ except: true });
    else if (m.is === 'date' && m.reach && weekly) { if (periods.at(-1)?.at === runs.length) periods.at(-1).during.push(m.reach); else periods.push({ at: runs.length, during: [m.reach] }); }
    else if (m.is === 'day' || m.is === 'date') {
      const part = m.is === 'day' ? { days: m.days } : { dates: m.dates, feast: m.feast, reach: m.reach }, before = tail?.when?.at(-1);
      if (tail?.when) { if (link === 'join' && before.days?.length === 1 && part.days?.length === 1) before.days = range(before.days[0], part.days[0]); else if (!(part.days?.length === 1 && before.dates && !link)) tail.when.push({ ...part, by: link }); }   // "December 24 (Thursday)"
      else runs.push({ when: [part], by: link });
    } else if (m.is === 'time' || m.is === 'shut') {
      const spans = m.is === 'shut' ? [] : m.spans ? [...m.spans] : [span(m.from, m.to, meal)], base = runs.at(-2);
      if (tail?.what?.length && m.is === 'time') tail.what.push(...spans);
      else if (tail?.what && !tail.what.length && m.is === 'time' && !open) { runs.pop(); if (base?.what?.length) base.what = spans.some(s => !s) || base.what.some(s => !s) ? [null] : without(base.what, spans); else gaps.push(...spans); }   // "9-5, closed for lunch 12-1"
      else runs.push({ what: spans, by: link });
      open = false;
    }
    if (m.is !== 'word') link = null;
  }
  const pairs = [], left = {}, out = []; if (gaps.length) return { pairs, gap: { days: named.length ? named : WEEK, spans: gaps }, ...more };
  // "Open Tuesday to Saturday, closed Sunday & Monday": when it's open, nobody says here. "Open daily except Tuesday 3-12": what follows is for the other days.
  for (let i; (i = runs.findIndex(r => r.open || r.except)) >= 0;) {
    const [before, , next, after] = [runs[i - 1], 0, runs[i + 1], runs[i + 2]];
    if (runs[i].open) {
      const others = runs.slice(0, i), last = i === runs.length - 2;
      // "Closed Monday & Tuesday. Open 9-5" is about the other days.
      if (last && i > 1 && next.what?.length && others.every(r => r.when ? r.when.every((p, k) => !k || !apartBy(p.by)) : r.what && !r.what.length)) { runs.splice(i, 1); runs.unshift(runs.pop()); }
      else if (before?.when && !next?.what?.length && next && !(others.at(-2)?.what && !others.at(-2).what.length)) runs.splice(i - 1, 2);
      else if (next?.when && after?.what && !after.what.length) { if (runs.length === i + 5 && runs[i + 3].when && runs[i + 4].what?.length) pairs.push([next.when, runs.pop().what]); runs.splice(i, 2); }   // "Open Thursday to Monday, closed Tuesday & Wednesday, 8-3"
      else runs.splice(i, 1);
      continue;
    }
    const base = runs.slice(0, i).findLast(r => r.when); if (!next?.when || !base || (after?.what && runs.slice(0, i).some(r => r.what))) { runs.splice(i, 1); if (next?.when && !base && runs[i - 1]?.what && !runs[i - 1].what.length) runs.splice(i - 1, 1); continue; }
    pairs.push([next.when, []]); const off = next.when.flatMap(p => p.days ?? []); for (const p of base.when) if (p.days) p.days = p.days.filter(d => !off.includes(d)); runs.splice(i, 2);
  }
  // A stretch of dates in front is for what comes after it, up to the next one. Otherwise it's for what came before.
  const parts = !periods.length ? [[runs]] : periods[0].at === 0 ? periods.map((p, i) => [runs.slice(p.at, periods[i + 1]?.at), p.during]) : periods.map((p, i) => [runs.slice(periods[i - 1]?.at ?? 0, i === periods.length - 1 ? undefined : p.at), p.during]);
  for (const [some, during] of parts) {
    if (!some.length) { if (during && parts.length === 1) left.during = during; continue; } const got = pairsOf(some); if (!got) { out.push(...named); continue; }
    pairs.push(...got.pairs.map(([when, what]) => [when, what, during])); if (got.when) Object.assign(left, { when: got.when, during }); if (got.what) Object.assign(left, { what: got.what, during });
  }
  if (out.length || (!pairs.length && !left.when && !left.what && !left.during && !feastsOff)) return kind === 'none' ? null : { pairs: [], lost: out, ...more };
  if (asked?.length) pairs.push([[{ days: asked }], []]); return { pairs, edges, ...left, takes: Boolean(left.when) && NOBODY_IN.test(plainly(text)), ...more, more: link, head: heading && !marks.some(m => m.is === 'day' && !m.all) };
}

/** Two columns, read one after the other: first the days, then all the times. Which belongs to which is only clear when there's just one way to deal them out, with a day's own times after each other. With as many times as days, that's when no day could have two of them. */
function dealt(what, n) {
  const after = (a, b) => a.length > 0 && b.length > 0 && a.every(Boolean) && b.every(Boolean) && a.at(-1)[1] < b[0][0]; if (what.length === n) return what.every((a, i) => what.every((b, k) => i === k || !a.length || !b.length || (!after(a, b) && !after(b, a)))) ? what : null;
  let ways = [[]]; what.forEach((times, i) => { ways = ways.flatMap(all => [...(all.length < n ? [[...all, times]] : []), ...(all.length && after(all.at(-1), times) ? [[...all.slice(0, -1), [...all.at(-1), ...times]]] : [])]).filter(all => n - all.length <= what.length - i - 1).slice(0, 200); });
  return ways.length === 1 ? ways[0] : null;
}

const minuteOf = t => (t.h % 12 + (t.half === 'a' ? t.h % 12 < 6 ? 24 : 0 : 12)) * 60 + t.m;
/** What's sure of a day when only one end of it is told anew: "Thursdays until 8", "Sundays from noon", "(10pm Fridays)". Every way to hear it that makes sense counts. */
const halved = (now, { at, end, start }) => {
  const [a, b] = [now[0]?.[0], now.at(-1)?.[1]], all = !at ? [] : at.half ? [minuteOf(at)] : [0, DAY / 2].map(t => at.h % 12 * 60 + at.m + t); const ways = [...(end || !start ? all.map(t => t > a ? t : t + DAY).filter(t => t < DAY + 6 * 60).map(t => [0, t]) : []), ...(start || !end ? all.filter(t => t < b).map(t => [t, 2 * DAY]) : [])], left = ways.reduce((some, way) => common(some, [way]), now); return !now.length || (ways.length && left.length) ? left : null;
};
/** One set of hours: lines that stand together, or under one heading. `week` is the usual one, `seasons` are those for a part of the year, `days` are single dates, and `lost` are weekdays it names and nobody could read. */
function weekOf({ kind, lines, says: opens, shut, during: all }, half = false) {
  const weeks = [], dates = {}, lost = new Map(), lose = (days, takes = true) => { for (const d of days) lost.set(d, Math.min(lost.get(d) ?? 7, takes ? days.length : 7)); }; let bad = false, last = null, loose = [], bare = null; const ends = {};
  const weekIn = (during = all) => { let w = weeks.find(w => same(w.during, during)); if (!w) weeks.push(w = { during, week: Array(7).fill(null), from: Array(7).fill(null) }); return w; };
  const put = (when, what, during) => {
    const days = [...new Set(when.flatMap(p => p.days ?? []))], { week, from } = weekIn(during);
    if (what.some(s => !s)) { lose(days); what = []; if (days.length) return; } if (what.some((a, i) => what.some((b, k) => k > i && meets([a], [b])))) { bad = true; return; }
    for (const part of when) if (part.dates) for (const d of part.dates) (dates[d] ??= []).push({ what, feast: part.feast });
    for (const d of days) {
      const now = week[d], wide = from[d];
      if (now === null) week[d] = what; else if (same(now, what)) continue;
      else if (wide.length > 2 && days.length < wide.length && days.every(x => wide.includes(x)) && (wide.length === 7 || !what.length || now[0]?.[0] === what[0][0] || now.at(-1)?.[1] === what.at(-1)[1])) week[d] = what;   // "Tuesday to Saturday 10-5, Thursday 10-7"
      else if (now.length && what.length && !meets(now, what)) week[d] = sorted([...now, ...what]); else bad = true;
      from[d] = days;
    }
  };
  const flush = () => {
    const all = []; for (const l of loose) { const before = all.at(-1); if (l.when && before?.when && same(l.when, before.when)) continue; if (l.when && before?.when && before.more) { const [a, b] = [before.when.at(-1), l.when[0]]; if (before.more === 'join' && a.days?.length === 1 && b.days?.length === 1) a.days = range(a.days[0], b.days[0]); else before.when.push(l.when[0]); before.when.push(...l.when.slice(1)); before.more = l.more; } else all.push({ ...l }); }
    loose = []; if (/^V(?:DV+){2,}$/.test(all.map(l => l.when ? 'D' : 'V').join(''))) all.shift();   // "Closed", how it is right now, and below it the whole week
    const order = all.map(l => l.when ? 'D' : 'V').join(''); if (!order) return;
    if (/^V+$/.test(order)) { const what = all.flatMap(l => l.what); if (last?.[1].length) { if (!what.length) return;   // "Closed now"
      if (what.some(s => !s) || meets(last[1], what)) bad = true; else put(...last.toSpliced(1, 1, what)); } else if (!bare) bare = what; else if (!same(bare, what)) bad = true; }
    else if (/^(?:DV+)+$/.test(order)) { const got = []; for (const l of all) if (l.when) got.push([l.when, [], l.during]); else got.at(-1)[1].push(...l.what); for (const pair of got) put(...pair); }
    else if (/^(?:VD)+$/.test(order)) for (let i = 0; i < all.length; i += 2) put(all[i + 1].when, all[i].what, all[i + 1].during);
    else if (/^D{2,7}V{2,14}$/.test(order)) { const when = all.filter(l => l.when), got = dealt(all.filter(l => l.what).map(l => l.what), when.length); if (got) when.forEach((l, i) => put(l.when, got[i], l.during)); else bad = true; }
    else if (/^D+$/.test(order)) { const named = all.flatMap(l => l.when.flatMap(p => p.days ?? [])); if (shut) for (const l of all) put(l.when, []); else if (new Set(named).size < 7) for (const l of all) lose(l.when.flatMap(p => p.days ?? []), l.takes); } else bad = true;   // under "We're closed on"
  };
  for (const l of lines) { if (bad && half) return { bad }; if (l.what) loose.push({ what: l.what }); if (l.pairs.length) { flush(); for (const pair of l.pairs) put(...pair); last = l.pairs.at(-1); } if (l.when) loose.push({ when: l.when, more: l.more, during: l.during, takes: l.takes }); }
  flush();
  // "Open 11-9" says nothing about days. "Open 11-9, closed Mondays" does.
  const [first] = weeks; if (bare && !bad && first?.week.some(d => d) && first.week.every(d => !d?.length) && bare.length && bare.every(s => s)) for (const d of WEEK) first.week[d] ??= bare;
  const usual = weeks.find(w => !w.during)?.week ?? Array(7).fill(null);
  for (const { gap, edges = [], lost: out = [] } of lines) {
    lose(out); if (gap?.spans.some(s => !s)) lose(gap.days); else if (gap) for (const d of gap.days) for (const { week } of weeks) week[d] &&= without(week[d], gap.spans);
    if (!edges.length) continue; const open = usual.filter(w => w?.length), alike = open.length > 2 && open.every(w => same(w, open[0])) ? open[0] : null;   // "Mon-Wed 10-6, Thu until 8, Fri-Sun 10-6"
    for (const edge of edges) { const is = edge.days.map(d => { const now = usual[d] ?? (edge.end ? alike : null); return now && halved(now, edge); }); lose(edge.days.filter((_, k) => !is[k])); for (const [k, d] of edge.days.entries()) if (is[k]) usual[d] = is[k]; else if (edge.at?.half && edge.end !== edge.start) ends[d] = [edge.end ? [0, minuteOf(edge.at)] : [minuteOf(edge.at), 2 * DAY]]; }
  }
  // "Open daily. Mondays we rest": what's said about fewer days counts more, and when nobody can read it, nobody says that they're open then.
  const { from = [] } = weeks.find(w => !w.during) ?? {}; for (const [d, many] of lost) if (usual[d]?.length && from[d]?.length > many) usual[d] = [];
  // Among events a date has an hour, too. It's when they're open if it's a holiday, if it stands with the whole week, or if they're closed on another day there.
  const weekly = usual.filter(d => d).length, some = Object.values(dates).some(all => all.some(x => !x.what.length)), days = {}; for (const [d, all] of Object.entries(dates)) { const real = all.filter(x => some || x.feast || kind === 'feast' || weekly > 1 || opens); if (real.length) days[d] = real.map(x => x.what).reduce((a, b) => same(a, b) ? a : common(a, b)); }
  return { bad, week: usual, days, seasons: weeks.filter(w => w.during && w.week.some(d => d)), lost: [...lost.keys()], ends };
}

const daysOf = l => [...l.pairs.flatMap(([when]) => when), ...l.when ?? []].flatMap(p => p.days ?? []), timesOnly = l => l?.what && !l.pairs.length && !l.when, onlyShut = l => l.pairs.length > 0 && l.pairs.every(([, what]) => !what.length);
/** What a page says and what stands at its foot can follow on each other. Then one set doesn't agree with itself, and it's two weeks. The second one begins about where a day is named again, and there they're parted so that both of them say the most. */
function weeksOf(set) {
  const all = weekOf(set), { lines } = set, seen = new Set(); if (!all.bad) return [all]; const again = lines.flatMap((l, k) => { const days = daysOf(l), twice = days.some(d => seen.has(d)); for (const d of days) seen.add(d); return twice ? [k - 1, k] : []; }).slice(0, 6), says = both => Math.min(...both.map(w => w.bad || known(w.week) < 2 ? 0 : known(w.week) + w.lost.length));
  const [both] = again.map(k => [weekOf({ ...set, lines: lines.slice(0, k) }, true), { ...weekOf({ ...set, lines: lines.slice(k) }, true), ...(set.kind === 'meal' && lines[k]?.kind === 'plain' && { kind: 'plain', words: '' }) }]).sort((a, b) => says(b) - says(a)); return both && says(both) ? both : [all];
}

/** Some websites put every piece of a time on a line of its own: "11:00", "am", "9:00", "pm". */
const PIECE = /^(?:\d{1,2}(?::\d\d)?|[ap]\.?m\.?|[-\u2013\u2014]|to|\d{1,2}(?::\d\d)? ?[ap]\.?m\.?)$/i;
const mended = lines => lines.reduce((all, l) => { const last = all.at(-1); if (PIECE.test(l) && last?.pieces && last.pieces < 8) { last.text += ` ${l}`; last.pieces++; } else all.push({ text: l, pieces: PIECE.test(l) ? 1 : 0 }); return all; }, []).map(l => l.text);
/** In a paragraph, only a sentence that's about hours counts. */
const sentences = l => l.length > 60 && l.length < 2000 ? sentencesOf(l).filter(s => s.length < 300 && s !== l) : [];

/** What stands above a list of days they're shut. */
const OFF = /\bclosed (?:on|for|the following|these|during)\b|\bclosures?\b|\bclosed dates\b/i;
/** Something with hours of its own whose name can stand above the word "Hours". */
const OFFICE = /(?<!\bpost )\boffices?(?: hours)?$/, DESK = /\b(?:offices?|happy hour|call cent(?:er|re)|phones?|customer|will call|desk)\b/, QUARTER = /\b(?:summer|winter|spring|fall|autumn)\b/;
/** What stands beside an event, what beside an address, and how to reach somebody without going there. */
const TICKETS = /\b(?:tickets?|rsvp|register|sold out|doors)\b/i, HOME = /\d{3}[-. )]{1,2}\d{4}\b|\b\d{1,5} [a-z\d. ]{2,30}\b(?:street|st|avenue|ave|road|rd|boulevard|blvd|drive|dr|lane|ln|way|highway|hwy|plaza|square)\b|, ?[a-z]{2} \d{5}\b/i, REACH = /@|\b\d{3}[-. ]\d{4}\b/;
/** A sentence is nobody's name: "We started small." */
const SAID = /[a-z]{3}[.!?]$/;
/** A line that goes on about a part of the place, in the middle of the hours: "Bar open until 1am", "Kitchen closes at 9". */
const BESIDE = /\b(?:bar|kitchen|lounge|patio|taproom|last (?:call|seating|entry|order)|closes?|until)\b/;

/** The sets of hours on a page, each with the words that say whose they are. */
/** "We are closed on Mondays" is about the place itself, whatever the heading above it says. */
const WE_SHUT = /\b(?:we|we're|we’re)(?: are| will be)?(?: also| always| now| normally)? (?:closed|not open)(?: on| every| each| all day)* (?:mon|tue|wed|thu|fri|sat|sun)|\b(?:mon|tues|wednes|thurs|fri|satur|sun)days?,? (?:we are|we're|we’re) closed\b/i;
const partOfYear = words => (words.match(/\b(?:summer|winter|spring|fall|autumn)\b/g) ?? []).join(' ');   // "Summer: daily 11-9", and below it "Winter: Friday to Sunday 11-5"
export function setsOf(all, day) {
  const sets = [], lines = mended(all), known = new Map(), read = i => { if (!known.has(i)) known.set(i, MAYBE.test(lines[i] ?? '') && lines[i].length < 300 ? lineOf(lines[i], day) : null); return known.get(i); };
  let set = null, head = null, idle = null, off = -9, home = -9;
  lines.forEach((text, i) => {
    if (/^close$/i.test(text) && !read(i - 1)?.when) return;   // a button, or what stands above a column
    const maybe = MAYBE.test(text), l = read(i), dated = l?.when && !l.pairs.length && l.when.every(p => p.dates); if (maybe && (text.length < 90 || /:$/.test(text)) && OFF.test(text.slice(-90)) && !l?.when && !l?.pairs.length) off = i;
    if (dated && i - off < 3 && !/\b(?:hours|open|normal|regular|usual)\b/.test(l.words) && !read(i + 1)?.what) { sets.push({ kind: 'feast', words: 'closed', own: true, says: false, shut: true, i, lines: [l] }); off = i; return; }
    const s = plainly(text.slice(0, 300)), words = s.replace(/[^a-z\d'-]+|(?<![a-z\d])-+|-+(?![a-z\d])/g, ' ').trim(), short = s.length < 60 && words && words.split(/\s+/).length < 8;
    // A part of the year is a heading, unless what follows is what happens then: "December 24 - January 2", "Closed".
    const period = l && !l.pairs.length && !l.what && !timesOnly(read(i + 1)) ? l.during ?? (dated && l.when.every(p => p.reach) ? l.when.map(p => p.reach) : null) : null;
    if (period || (l?.head && !timesOnly(read(i + 1)))) { head = { kind: whose(l.words), words: l.words, i, during: period ?? undefined }; set = idle = null; return; }
    // Where the hours come first in a row, those before "First Sunday of the month" are its own.
    if (l?.idle) { if (!timesOnly(set?.lines[0])) idle = { kind: l.kind, words: l.words, i }; else if (set.last === i - 1 && timesOnly(set.lines.at(-1))) set.lines.pop(); return; }
    if (!l) {
      // Under "Holiday hours" a paragraph can be a list of dates.
      const over = head && i - head.i < 3 && OPEN.test(head.words) && head.kind !== 'none' ? head : null;
      // Once a sentence has said when they're open, the ones after it go on about that: "Open daily 11-6. Closed Mondays."
      let told = null; if (maybe) for (const one of sentences(text)) {
        const said = lineOf(one, day), ours = said?.kind === 'name' && /\b(?:we|we're|our|us|you|public|visitors|guests)\b/i.test(one), shut = said && onlyShut(said); if (!said) continue;
        if (said.pairs.length && said.kind !== 'none' && (said.pairs.every(([when, what]) => (over || !what.length) && when.every(p => p.dates)) || (OPEN.test(said.words) && !/\bwill\b/.test(said.words)) || (shut && WE_SHUT.test(one)))) sets.push(told = { kind: ours ? 'plain' : over && said.kind === 'plain' ? over.kind : said.kind, words: said.words, own: true, says: Boolean(over) || OPEN.test(said.words), i, last: i, lines: [said] });
        else if (said.kind === 'none' && said.pairs.length) told = null; else if (told && (said.kind === 'plain' || (said.kind === 'name' && said.edges?.length))) told.lines.push(said); else if (shut && said.kind === 'plain') sets.push({ kind: 'plain', words: '', own: true, says: false, i, last: i, lines: [said] });
      }
      if (set && maybe && short && (/^\(.*\)$/.test(s) || (BESIDE.test(s) && !DESK.test(s)))) return; const kind = short ? whose(words) : '', had = set;
      // A happy hour can be called that below its times.
      if (set?.last === i - 1 && set.lines.length === 1 && !set.says && /\bhappy hour\b/.test(words) && !read(i + 1)) set.kind = 'none'; set = idle = null;
      // Hours beside a phone number are when somebody picks up. Beside an address, too, they're the place's, unless it's an office with a city or an address of its own, or several. "Visit us" is about the door again.
      const office = head?.kind === 'none' && OFFICE.test(head.words); if (short && s.search(STREET) === 0) { home = i; if (head?.kind === 'none' && !office) head = null; return; }
      if (short && office && /^(?:visit|find) /.test(s)) head = null; else if (short && office && ((home === i - 1 && s.includes(',')) || ((head.i === i - 1 || /offices$/.test(head.words)) && plainly(lines[i + 1] ?? '').search(STREET) === 0))) { head = { ...head, i }; set = null; return; }
      if (short && head && REACH.test(s)) head.reach = true; if (short && (off === i || (ASIDE.test(s) && kind !== 'none'))) return;
      const above = head && i - head.i < (office ? 8 : 3) && !had ? head : null; if (!short && above?.kind === 'none' && DESK.test(above.words)) return;   // "Box office", what they sell there, and then its hours
      head = short && !(kind === 'name' && SAID.test(s)) ? kind === 'plain' && above?.kind === 'none' && DESK.test(above.words) ? { ...above, i } : { kind, words, i, under: kind === 'plain' ? above?.words : undefined } : null; return;
    }
    if (idle) { const { i: at } = idle; if (timesOnly(l) && i - at === 1) return; if (i - at === 1 && (!set || daysOf(l).some(d => set.lines.flatMap(daysOf).includes(d)))) { head = idle; set = null; } idle = null; }
    if (set && /\btoday\b/.test(set.words) && daysOf(l).length && !set.lines.some(l => daysOf(l).length)) set = head = null;   // "Today 11-9", and then the whole week
    if (set && l.kind === 'none' && !l.pairs.length) return; if (l.kind !== 'plain' && !l.pairs.length && !l.when && !l.what?.length && !l.edges?.length && !l.gap && !l.lost) return;   // "The patio is closed"
    // "Every second Friday 10-9" in the middle of a week is one line about something else. The days nobody named yet go on with the week, and so does "Closed Mondays".
    if (set?.over && l.kind === 'plain' && (onlyShut(l) || (l.pairs.length && !daysOf(l).some(d => set.over.lines.slice(-14).flatMap(daysOf).includes(d))))) set = set.over;
    if (!set || (l.kind !== 'plain' && (l.pairs.length || l.when) && l.words !== set.words) || (set.kind === 'none' && l.kind === 'plain' && l.pairs.length && OPEN.test(l.words)) || (l.pairs.length && partOfYear(l.words) && partOfYear(l.words) !== partOfYear(set.words))) {
      const own = l.kind !== 'plain' || /\bhours?\b/.test(l.words) || (l.pairs.length && partOfYear(l.words)) || (set?.kind === 'none' && OPEN.test(l.words)), near = head && i - head.i < 4 ? head : { kind: 'plain', words: '' }, desk = i - head?.i < 8 && (head.reach && home < head.i - 2 ? head.kind === 'none' || (head.kind === 'name' && !own) : head.kind === 'none' && DESK.test(head.words) && (l.kind !== 'plain' || OFFICE.test(head.words))), said = near.kind === 'name' && WE_SHUT.test(text) && onlyShut(l) ? { kind: 'plain', words: '' } : desk ? head : own ? l : near;
      set = { kind: said.kind, words: said.words, desk: desk && head.reach, own: said === l, says: OPEN.test(said.words), during: head?.during, under: said === near ? near.under : undefined, i, lines: [], over: said === l && l.kind === 'none' && set?.kind !== 'none' ? set : null }; sets.push(set);
    }
    if (OPEN.test(l.words)) set.says = true; set.last = i;
    set.lines.push(l);
  });
  // Among events, one line with days and times is something that's on. It's when they're open if it says so, if their address is right beside it, if they're closed on another day there, or if it tells more than one kind of day apart.
  const dates = j => marksOf((lines[j] ?? '').slice(0, 200), day).some(m => m.is === 'date' && !m.feast) && !read(j)?.pairs.length, busy = lines.filter((l, j) => /\d/.test(l) && l.length < 100 && dates(j)).length > 3, near = (s, is) => Array.from({ length: s.last - s.i + 6 }, (_, k) => s.i - 2 + k).some(is), event = j => (dates(j) && read(j + 1)?.what?.length !== 0) || TICKETS.test(lines[j] ?? '');
  return sets.flatMap(({ over, ...s }) => { const { lines: own, ...rest } = s, among = !s.says && own.flatMap(l => l.pairs).length < 2 && !own.some(l => l.what?.length === 0) && (busy || near(s, event)) && !near(s, j => HOME.test(lines[j] ?? '')); return weeksOf(s).map(w => ({ ...rest, among, ...w })); });
}

const minutes = week => week.reduce((n, d) => n + (d ?? []).reduce((n, [f, t]) => n + t - f, 0), 0), known = week => week.filter(d => d !== null).length, plusOf = (a, b) => a.map((d, i) => d === null ? b[i] : b[i] === null ? d : joined([...d, ...b[i]].map(s => [...s])));
/** What's in both weeks. A day one of them says nothing about counts as shut there. */
const inBoth = (a, b) => a.map((d, i) => d === null && b[i] === null ? null : common(d ?? [], b[i] ?? [])), apart = (a, b) => a.every((d, i) => !d?.length || !b[i]?.length || !meets(d, b[i])), alike = (a, b) => same(a.map(d => d ?? []), b.map(d => d ?? []));
const one = weeks => weeks.reduce((all, w) => all.some(x => alike(x, w)) ? all : [...all, w], []);
/** One week out of several that differ, or null when what's left is less than half of any of them. */
function narrowed(weeks) { const all = one(weeks); if (!all.length) return null; const left = all.reduce(inBoth); return all.every(w => minutes(left) * 2 >= minutes(w)) ? left : null; }

/** Rooms and shops that can stand inside of something larger. A record shop in a music club has hours of its own, and they aren't the club's. */
const PART = /\b(?:shop|store|cafe|bar|lounge|restaurant|grill|gallery|museum|box office|market|bakery|library|studio|rooftop|patio|taproom|brewery|exhibitions?)\b/;
const MEAL = /breakfast|brunch|lunch|dinner|supper|dining|desayuno|almuerzo|cena/;
const NOW = ['winter', 'winter', 'spring', 'spring', 'spring', 'summer', 'summer', 'summer', 'fall', 'fall', 'fall', 'winter'];
/** What all sets of hours on a website come to. `name` is the place's: hours under it are its own. Null when none of them says anything, and `lost` when one does and nobody could tell what. */
export function settle(sets, name = '', day = '2026-01-01') {
  const bare = s => plainly(s).replace(/[^a-z\d]+/g, ' ').trim(), own = bare(name), today = numberOf(day), dates = Array.from({ length: AHEAD }, (_, i) => dateOf(today - 1 + i)), NOBODY = { week: null, days: {}, lost: true };
  // A bar can be called "The Office". Somebody with a phone and no address is the place itself only if nothing but its name stands there.
  const other = s => s.desk && bare(s.words).replace(own, '').split(' ').some(w => w && !PLAIN.has(w) && !own.includes(w) && !LARGER.test(w) && !w.match(ROOM)); const office = s => own && s.kind === 'none' && bare(s.words) === own; let good = sets.map(s => office(s) ? { ...s, kind: 'name' } : s).filter(s => !s.bad && s.kind !== 'none' && !other(s)).map(s => s.kind === 'name' && own && (own.includes(bare(s.words)) || bare(s.words).includes(own)) ? { ...s, kind: 'plain', says: true } : s).filter(s => !isRoom(`${s.under ?? ''} ${s.words}`, name));
  // Where one set is called the museum's, another on the same page that's only called "Hours" is somebody else's: the cafe's in the yard.
  const mine = good.filter(s => s.says && known(s.week) > 1 && isHouse(s.words, name)); good = good.filter(s => mine.includes(s) || s.kind !== 'plain' || !mine.some(m => m.page === s.page));
  for (let i = 1; i < good.length; i++) { const [a, b] = [good[i - 1], good[i]]; if (a.kind === 'plain' && b.kind === 'plain' && a.page === b.page && a.week.every((d, k) => d === null || b.week[k] === null) && known(b.week)) good.splice(--i, 2, { ...a, says: a.says || b.says, week: plusOf(a.week, b.week), days: { ...a.days, ...b.days }, seasons: [...a.seasons, ...b.seasons], lost: [...a.lost, ...b.lost], ends: { ...a.ends, ...b.ends } }); }   // "Weekday hours", and under them "Weekend hours"
  const days = {}, add = (d, what) => { days[d] = days[d] ? common(days[d], what) : what; }; for (const s of good) for (const [d, what] of Object.entries(s.days)) if (s.kind !== 'name' || (!what.length && !s.own)) add(d, what);
  const having = kind => good.filter(s => s.kind === kind && (minutes(s.week) || (kind === 'plain' && s.says && known(s.week) === 7))), firm = having('plain').filter(s => known(s.week) > 4 && (s.says || !s.among) || (s.says && known(s.week) > 1));
  // What one set says about a day in a way nobody could read, another one can say better. "Friday 5pm to late" still isn't before five.
  const full = sets => s => s.week.map((d, i) => { const others = d || !s.lost.includes(i) ? [] : sets.filter(o => o.kind === 'plain' || o.words.includes(s.words) || s.words.includes(o.words)).map(o => o.week[i]).filter(Boolean); return others.length ? others.reduce(common, s.ends?.[i] ?? others[0]) : d; });
  let weeks = one(firm.map(full(firm))), used = firm;
  // By day a café, at night a bistro, and above both of them the hours of the house: then those are the ones.
  const parts = one(having('plain').map(s => s.week)), wide = one([...weeks, ...having('name').filter(s => !s.own && known(s.week) > 4).map(s => s.week)]);
  weeks = one(weeks.map(w => wide.find(all => all !== w && parts.some(rest => rest !== all && apart(w, rest) && alike(plusOf(w, rest), all))) ?? w));
  if (!weeks.length) { used = having('name').filter(s => !s.among && ((s.says && known(s.week) > 2) || (!s.own && known(s.week) > 4 && !PART.test(s.words)))); weeks = one(used.map(full(used))); }
  // Lunch and dinner together are when it's open. Lunch alone is only when lunch is served, so it counts where nobody says anything else.
  const meals = new Map(); for (const s of having('meal')) { const key = s.words.match(MEAL)[0]; meals.set(key, meals.has(key) ? inBoth(meals.get(key), s.week) : s.week); }
  const eaten = meals.size ? [...meals.values()].reduce(plusOf) : null;
  if (!weeks.length && eaten && known(eaten) > 2) { weeks = [eaten]; used = having('meal'); } else if (weeks.length && eaten) { if (meals.size > 1 && !weeks.some(w => alike(inBoth(w, eaten), eaten))) weeks.push(eaten); else weeks = weeks.map(w => w.map((d, i) => d ?? eaten[i])); }
  // "Summer hours" and "Winter hours", and nobody says when one ends and the other begins.
  const seasonal = s => !s.during && QUARTER.test(s.words) && (s.kind === 'plain' || /\b(?:hours|schedule|season)\b/.test(s.words)), named = used.filter(seasonal); if (named.length && (weeks.length > 1 || !named.every(s => s.words.includes(NOW[+day.slice(5, 7) - 1]) || (NOW[+day.slice(5, 7) - 1] === 'fall' && /autumn/.test(s.words))))) return NOBODY;
  let week = narrowed(weeks); const cook = one(having('kitchen').map(s => s.week)); if (week && cook.length) week = narrowed([week, ...cook]);
  // "Closed Mondays" can stand far away from the hours.
  if (week) for (const s of good) if (['plain', 'kitchen'].includes(s.kind) && !minutes(s.week) && known(s.week) < 7) week = week.map((d, i) => s.week[i] ? [] : d);
  // Hours for a part of the year count then, whatever the usual ones are. On the days it doesn't name it's shut.
  const seasons = good.filter(s => ['plain', 'feast'].includes(s.kind) || (s.kind === 'name' && !weeks.length)).flatMap(s => s.seasons), covered = new Set(); for (const d of dates) { const n = numberOf(d), all = seasons.filter(s => (minutes(s.week) || s.week[weekday(n)]) && s.during.some(([from, to]) => n >= from && n <= to)).map(s => s.week[weekday(n)] ?? []); if (!all.length) continue; covered.add(d); add(d, all.reduce(common)); }
  if (!week && covered.size > 7 && covered.has(day)) week = covered.size === dates.length ? seasonWeek(seasons, today) : Array(7).fill([]);
  // "Open May through October, daily 11-9", and now it's December: then nobody says that they're open, whatever the usual hours are somewhere else.
  if (!week && good.some(s => s.kind === 'plain' && s.seasons.some(x => minutes(x.week) && x.during.some(([from, to]) => to - from > 45)))) { const open = dates.filter(d => d >= day && numberOf(d) < today + 16 && !(d in days)); if (open.length > 3) return NOBODY; for (const d of open) days[d] = []; }
  if (week) {
    for (const s of good) if (s.kind === 'name') for (const [d, what] of Object.entries(s.days)) { const left = common(days[d] ?? week[weekday(numberOf(d))] ?? [], what); if (what.length && left.length) days[d] = left; }
    // "Holiday hours" without dates, and it's around the holidays.
    if (/^(?:11-2|12-|01-0[1-4])/.test(day.slice(5))) for (const s of having('feast')) for (const d of dates) if (s.week[weekday(numberOf(d))] && !(d in days)) days[d] = common(week[weekday(numberOf(d))] ?? [], s.week[weekday(numberOf(d))]);
  }
  // A day somebody named and nobody could read isn't shut. Nobody knows, unless it's said in another place.
  const told = i => good.some(s => ['plain', 'name', 'meal'].includes(s.kind) && s.week[i]); if (week && used.some(s => s.lost.some(i => !told(i)))) return NOBODY;
  return week || Object.keys(days).length ? { week, days } : null;
}
const seasonWeek = (seasons, today) => WEEK.map(i => { const n = today + (i - weekday(today) + 7) % 7; return seasons.filter(s => s.during.some(([from, to]) => n >= from && n <= to)).map(s => s.week[i] ?? []).reduce(common); });

const setsFrom = (pages, day) => pages.flatMap((lines, page) => setsOf(lines, day).map(s => ({ ...s, page })));
export const fromWords = (pages, day, name) => settle(setsFrom(pages, day), name, day);

// What it says to programs. The same words mean the same here, so times and days are read by the same code.
const clean = s => typeof s === 'string' ? s.replace(/^\d{4}-\d\d-\d\dT/, '').replace(/(?:Z|[+-]\d\d:?\d\d)$/, '').trim().slice(0, 40) : '';
const dayNamed = d => { const s = clean(d?.['@id'] ?? d).toLowerCase().replace(/^.*[/#]/, ''), i = IS_DAY.day.findIndex(n => n.test(s)); return i >= 0 ? i : IS_DAY.brief.findIndex(n => n.test(s)); };
/** One entry of openingHoursSpecification: the days, and the times. An empty list is shut, null is something nobody can read. */
function entryOf(o) {
  const days = [o.dayOfWeek].flat().flatMap(d => typeof d === 'string' && /,/.test(d) ? d.split(',') : [d]).filter(d => d !== undefined && d !== null).map(dayNamed), opens = clean(o.opens), closes = clean(o.closes);
  if (days.some(d => d < 0)) return null;
  if (!opens && !closes) return { days, what: [] };
  if (opens && !closes) { const said = marksOf(opens, '2026-01-01'), t = said.length === 1 ? said[0] : {}; return { days, what: t.spans ?? (t.is === 'shut' ? [] : t.from ? [span(t.from, t.to)] : [null]) }; }   // "11am - 11pm" in one of the two
  const [a, b] = [opens, closes].map(s => { const [, h, m, half] = /^(\d{1,2})(?::?(\d\d))?(?::\d\d)?(?:\.\d+)? ?([ap])?\.?m?\.?$/i.exec(s) ?? []; if (h === undefined || +h > 24 || +(m ?? 0) > 59) return null; return (half ? +h % 12 + (/p/i.test(half) ? 12 : 0) : +h) * 60 + +(m ?? 0); });
  if (a === null || b === null || a >= DAY) return { days, what: [null] };
  if (a === b) return { days, what: a === 0 ? [] : [null] };   // midnight to midnight is how a day off is written
  if (slip(a, b)) return { days, what: [null] }; const to = b === DAY - 1 ? DAY : b; return { days, what: [[a, to > a ? to : to + DAY]] };
}
/** The hours of one thing on the page, as `week` and `days`, or null. */
function weekFrom(o, day, all) {
  const entries = [o.openingHoursSpecification].flat().filter(e => e && typeof e === 'object').map(e => all.find(e)).slice(0, 60), week = Array(7).fill(null), days = {}, sorts = new Map();
  for (const e of entries) { const kind = whose(plainly(clean(e.description) || clean(e.name))), at = kind === 'plain' ? '' : clean(e.description) || clean(e.name); if (kind !== 'none') sorts.set(at, [...sorts.get(at) ?? [], e]); }
  const mine = sorts.get('') ?? (sorts.size === 1 ? [...sorts.values()][0] : null); if (entries.length && !mine) return null;
  for (const e of mine ?? []) {
    const one = entryOf(e); if (!one) return null; const { what } = one, from = clean(String(e.validFrom ?? '').slice(0, 10)), to = clean(String(e.validThrough ?? '').slice(0, 10));
    if (from || to) { if (what.some(s => !s)) continue; for (let n = Math.max(numberOf(from || day), numberOf(day) - 1), end = Math.min(to ? numberOf(to) : numberOf(from || day), numberOf(day) + 16); n <= end; n++) if (!one.days.length || one.days.includes(weekday(n))) { const d = dateOf(n); days[d] = days[d] ? joined([...days[d], ...what].map(s => [...s])) : what; } continue; }
    if (what.some(s => !s)) return null;
    for (const d of one.days) week[d] = week[d] === null ? what : joined([...week[d], ...what].map(s => [...s]));
  }
  for (const e of [o.specialOpeningHoursSpecification].flat().filter(e => e && typeof e === 'object').map(e => all.find(e)).slice(0, 60)) { const [from, to = from] = [e.validFrom, e.validThrough].map(d => clean(String(d ?? '').slice(0, 10)) || undefined), what = entryOf({ ...e, dayOfWeek: undefined })?.what ?? [null]; if (from) for (let n = Math.max(numberOf(from), numberOf(day) - 1), end = Math.min(numberOf(to), numberOf(day) + 16); n <= end; n++) days[dateOf(n)] = what.every(Boolean) ? what : []; }
  if (!week.some(d => d !== null)) {
    const said = [o.openingHours].flat().filter(s => typeof s === 'string' && s.trim()).slice(0, 20).map(s => s.replace(/(\d) *, *(?=\d)/g, '$1 and ')); if (!said.length) return Object.keys(days).length ? { week: null, days } : null;
    const set = weekOf({ kind: 'plain', lines: said.map(s => lineOf(s, day)).filter(Boolean), says: true }); if (set.bad || set.lost.length || !set.week.some(d => d !== null)) return null; return { week: set.week, days: { ...set.days, ...days } };
  }
  return { week, days };
}
/** Eight or nine to five on all seven days is what a website builder puts there before anybody has said anything. */
const UNTOUCHED = new Set([480, 540].map(from => JSON.stringify(Array(7).fill([[from, 1020]]))));
const NOT_A_PLACE = /^(?:ContactPoint|Service|Offer|Person|Product|.*Event|EntryPoint|Festival)$/, INSIDE = /^(?:department|containsPlace|event|events|subEvent|hoursAvailable|makesOffer|availableAtOrFrom|subOrganization|member|sponsor|brand|parentOrganization)$/;
/** How far a thing says it is from the middle of the area the map has the place in, in kilometers. */
export const away = (geo, area) => { const [lat, lon] = [geo?.latitude, geo?.longitude].map(Number), [a, b] = (area ?? '').split(',').map(Number); return area && Number.isFinite(lat) && Number.isFinite(lon) && (lat || lon) ? Math.hypot(lat - a, (lon - b) * Math.cos(a * Math.PI / 180)) * 111.32 : 0; };
export function fromData(things, day, { name = '', area } = {}) {
  const bare = s => plainly(String(s ?? '')).replace(/[^a-z\d]+/g, ' ').trim(), own = bare(name), inner = t => { for (let u = t, n = 0; u && n < 20; u = u.up, n++) if (INSIDE.test(u.as) || (u !== t && u.types.some(k => NOT_A_PLACE.test(k)))) return true; return false; };
  let all = things.filter(t => (t.is.openingHoursSpecification || t.is.openingHours) && !t.types.some(k => NOT_A_PLACE.test(k)) && !inner(t) && away(things.find(t.is.geo), area) < 3).slice(0, 40).map(t => ({ ...weekFrom(t.is, day, things), name: bare(t.is.name) })).filter(h => (h.week && minutes(h.week)) || h.days);
  const ours = all.filter(h => own && h.name && (h.name.includes(own) || own.includes(h.name))); if (ours.length) all = ours;
  const weeks = all.filter(h => h.week && !UNTOUCHED.has(JSON.stringify(h.week))).map(h => h.week), week = narrowed(weeks), days = {}; for (const h of all) for (const [d, what] of Object.entries(h.days ?? {})) days[d] = days[d] ? common(days[d], what) : what;
  return week || Object.keys(days).length ? { week, days } : null;
}

/** Two days a year nearly nobody opens. Whoever does says so. */
const QUIET = feasts.filter(f => f.shut), PUBLIC = feasts.filter(f => f.ph), falls = (all, date) => all.some(f => f.on(+date.slice(0, 4)) === date);

// OpenStreetMap writes hours in a language of its own: "Mo-Fr 08:00-18:00; Sa 09:00-14:00; PH off". A later rule takes the place of an earlier one for its days. After a comma it's added to it.
const MO = 'jan feb mar apr may jun jul aug sep oct nov dec'.split(' '), DD = '(?:mo|tu|we|th|fr|sa|su|ph|sh)', SEASON = new RegExp(`^(${MO.join('|')}) ?(\\d{1,2})?(?: ?- ?(${MO.join('|')})? ?(\\d{1,2})?)?$`), ADDED = new RegExp(`(?<=:\\d\\d|off|closed) ?, ?(?=(?:${MO.join('|')}|${DD})\\b)`), RULE = new RegExp(`^(?:((?:${MO.join('|')})[a-z\\d ,-]*?)(?=$| ${DD}\\b| \\d\\d?:| off| closed| open|:))?:? ?(${DD}(?: ?[-,] ?${DD})*)?:? ?(.*)$`);
/** The months or dates a rule is for, as a question about a date. Null when it's something else, such as weeks or a year. */
function during(text) {
  const parts = text.split(/ ?, ?/), all = []; for (const part of parts) {
    const m = SEASON.exec(part); if (!m) return null;
    const a = (MO.indexOf(m[1]) + 1) * 100 + +(m[2] ?? 0), last = m[3] || m[4], b = last ? (m[3] ? MO.indexOf(m[3]) + 1 : Math.floor(a / 100)) * 100 + +(m[4] ?? 31) : m[2] ? a : a + 31; all.push([a, b]);
  }
  return date => { const n = +date.slice(5, 7) * 100 + +date.slice(8, 10); return all.some(([a, b]) => a <= b ? n >= a && n <= b : n >= a || n <= b); };
}
/** When it's open by one of those, for the days from the one before `day` on. Null as soon as there's a word in it that isn't understood, because it may be the one that matters. */
export function fromMap(rule, day) {
  const s = String(rule ?? '').toLowerCase().replace(/[\u2010-\u2015]/g, '-').replace(/\s+/g, ' ').trim(); if (!s || s.length > 400) return null;
  const rules = [];
  for (const part of s.split(/ ?; ?/).filter(Boolean)) for (const [i, one] of part.split(ADDED).entries()) {
    const [, when, days, what] = RULE.exec(one) ?? [], season = when ? during(when.trim()) : () => true; if (!season || what === undefined) return null;
    const on = new Set(), names = days?.split(/ ?, ?/) ?? []; let ph = false, only = false; for (const n of names) { if (n === 'ph') ph = true; else if (n !== 'sh') { const [a, b = a] = n.split(/ ?- ?/).map(d => IS_DAY.brief.findIndex(x => x.test(d))); if (a < 0 || b < 0) return null; for (const d of range(a, b)) on.add(d); } } only = names.length > 0 && !on.size;
    const spans = /^(?:off|closed)$/.test(what) ? [] : /^(?:24\/7|open|00:00 ?- ?24:00)?$/.test(what) && (what || when) ? [[0, DAY]] : what.split(/ ?, ?/).map(t => { const m = /^(\d\d?):(\d\d) ?- ?(\d\d?):(\d\d)$/.exec(t); if (!m || +m[1] > 24 || +m[3] > 30) return null; const a = m[1] * 60 + +m[2], b = m[3] * 60 + +m[4]; return a === b ? null : [a, b > a ? b : b + DAY]; });
    if (spans.some(x => !x)) return null; if (only && !ph) continue; rules.push({ season, date: /\d/.test(when ?? ''), on, ph, only, spans, more: i > 0 });
  }
  rules.sort((a, b) => a.date - b.date);   // "Dec 25 off" is meant, wherever it stands
  const days = {}; let any = false; for (let n = numberOf(day) - 1; n < numberOf(day) + 17; n++) {
    const date = dateOf(n), feast = falls(PUBLIC, date); let what = null, said = false; for (const r of rules) if (r.season(date) && ((r.ph && feast) || (!r.only && (!r.on.size || r.on.has(weekday(n)))))) { said ||= r.ph || r.date; what = r.more && what ? joined([...what, ...r.spans].map(x => [...x])) : r.spans; }
    days[date] = !said && falls(QUIET, date) ? [] : what ?? []; any ||= Boolean(what);
  }
  return any ? { week: null, days } : null;
}

/** The kitchen, or the last people they let in: whoever comes later finds the door open and nothing to eat. Either an hour of its own, or so many minutes before the end. */
const lastOf = who => [new RegExp(`\\b(?:kitchen|cocina|(?:last|final) (?:${who}|call for food))\\b([a-z :]{0,30}?)(${TIME})(?! ?(?:hours?|hrs?|min|years?|days?|weeks?|stars?|courses?)\\b)`), new RegExp(`\\b(?:kitchen|(?:last|final) (?:${who}))\\b[a-z :]{0,30}?\\b${AGO}`)], ALONE = lastOf(LET_IN), BESIDE_HOURS = lastOf(LET_IN_TOO), TWO = new RegExp(`${TIME} ?${TO} ?${TIME}`);
export function lastIn(pages) {
  const heard = pages.flat().filter(l => /kitchen|cocina|last|final/i.test(l)).flatMap(l => l.length > 160 ? sentences(l).filter(s => s.length <= 160 && TWO.test(plainly(s))) : [l]); let at = Infinity, before = 0;
  for (const l of heard) {
    const s = plainly(l), [LAST, BEFORE] = TWO.test(s.split(/\b(?:last|final)\b/)[0]) ? BESIDE_HOURS : ALONE, soon = BEFORE.exec(s), m = LAST.exec(s), t = m && !TWO.test(s.slice(m.index)) && !/open/.test(m[1]) ? clock(m[2]) : null;
    if (soon) before = Math.max(before, soon[1] === 'half an' ? 30 : (+soon[1] || 1) * (/^h/.test(soon[2]) ? 60 : 1));
    if (!t || t.h > 12 || !(t.half || /:/.test(m[2]) || /(?:\b(?:at|by|until|till?)|:) ?$/.test(m[1]))) continue; const n = (t.h % 12 + (t.half === 'a' ? 24 : 12)) * 60 + t.m; if (n >= 13 * 60 && n <= 27 * 60) at = Math.min(at, n);
  }
  return { at, before: before < 121 ? before : 0 };
}

/** The lines of a page, without the ones in a row of links. They say where else to go, and the last of them, "Events" or "Gift shop", is no heading for the hours that come after it. */
export function unlinked({ lines, at, parents, marks }) {
  const link = i => i < lines.length && lines[i].length < 40 && !MAYBE.test(lines[i]) && [at[i], parents[at[i]], parents[parents[at[i]]]].some(e => marks[e]?.startsWith('a ')), left = [...lines];
  for (let i = 0, n = 0; i <= lines.length; i++) if (link(i)) n++; else { if (n > 2) left.fill('', i - n, i); n = 0; } return left;
}
/** What their words say, with the breaks they take, or `unsure` when they say that their usual hours don't count right now, and not for how long. */
function inWords(pages, day, { name }) {
  const lines = pages.map(p => p.lines), sets = setsFrom(pages.map(unlinked), day), said = settle(sets, name, day), away = pausesIn(lines, day, { name, heads: [...new Set(sets.filter(s => s.kind === 'name' && minutes(s.week)).map(s => s.words))].slice(0, 100) }), days = { ...said?.days }, usual = d => said?.week?.[weekday(numberOf(d))];
  if (away.gone) return { week: Array(7).fill([]), days: {}, good: away.good, had: said?.week?.some(d => d?.length) }; const soon = [...away.unsure].filter(d => d >= day && numberOf(d) < numberOf(day) + 16 && !away.shut.has(d));
  if (said?.lost || away.lost || soon.length > 3 || (away.vague && !Object.values(days).some(what => !what.length))) return { week: null, days: {}, unsure: true };
  for (const d of [...away.unsure, ...away.shut]) days[d] = []; for (const [d, at] of away.early) { const what = days[d] ?? usual(d); if (what) days[d] = common(what, [[0, at]]); } for (const [d, at] of away.late) { const what = days[d] ?? usual(d); if (what) days[d] = common(what, [[at, 2 * DAY]]); }
  if (lines.some(l => holidaysOff(l, day))) for (let n = numberOf(day) - 1; n < numberOf(day) + AHEAD; n++) if (falls(PUBLIC, dateOf(n))) days[dateOf(n)] ??= [];
  // A day that every set of hours here calls closed is closed, whoever each of them is for: the shop's, and the gallery's. What the website tells programs doesn't open it.
  const off = WEEK.map(d => sets.some(s => !s.during && s.week?.[d]?.length === 0) && !sets.some(s => s.week?.[d]?.length) ? [] : null); return { week: said?.week ?? null, days, off };
}
/** What a place's own website says, all in all: to programs, and to people. Where the two differ, only what's in both. Null when it says nothing, and `gone` when it says that nobody opens there again. */
export function ownHours(pages, day, place) {
  const said = inWords(pages, day, place); if (said.unsure) return said; const told = pages.map(p => fromData(p.things, day, place)).filter(Boolean), days = {}; for (const h of [...told, said]) for (const [d, what] of Object.entries(h.days)) days[d] = days[d] ? common(days[d], what) : what;
  const last = lastIn(pages.map(p => p.lines)), cut = what => what.flatMap(([f, t]) => { const end = Math.min(t - last.before, last.at); return f < end ? [[f, end]] : []; }), theirs = narrowed(told.map(h => h.week).filter(Boolean))?.map((d, i) => said.off?.[i] ?? d), week = narrowed([theirs, said.week].filter(Boolean))?.map(d => d && cut(d)) ?? null;
  const gone = said.good === 2 || (said.good === 1 && !said.had && !told.some(h => h.week?.some(d => d?.length)));
  return week || Object.keys(days).length ? { week, days: Object.fromEntries(Object.entries(days).map(([d, what]) => [d, cut(what)])), ...(gone && { gone }) } : null;
}
/** What somebody else's list of their usual hours can't know, for so many days from `day` on: the stretches on which they say that they aren't open, or true when nobody can tell. Null when they say nothing about that. */
export function awayIn(hours, day, many) {
  if (hours?.unsure) return true; const first = numberOf(day), all = Array.from({ length: many }, (_, i) => [i * DAY, hours?.days[dateOf(first + i)]]).flatMap(([at, what]) => what ? without([[0, DAY]], what).map(ends => ends.map(m => m + at)) : []); return all.length ? joined(all) : null;
}
/** Every stretch it's open from midnight of `day` on, for so many days, in minutes, in order and none touching the next. Null when nobody says. */
export function spans(hours, day, many) {
  if (!hours?.week && !Array.from({ length: many }, (_, i) => dateOf(numberOf(day) + i)).every(d => hours?.days[d])) return null;
  const first = numberOf(day), all = []; for (let i = -1; i < many; i++) { const date = dateOf(first + i), what = hours.days[date] ?? (falls(QUIET, date) ? [] : hours.week?.[weekday(first + i)] ?? []); for (const [f, t] of what) if (t + i * DAY > 0) all.push([Math.max(0, f + i * DAY), t + i * DAY]); }
  return joined(all);
}
/** What a clock on the wall shows so many minutes after the midnight a day began with. */
export const clockAt = (day, m) => `${dateOf(numberOf(day) + Math.floor(m / DAY))}T${pad(Math.floor(m % DAY / 60))}:${pad(m % 60)}`;
/** The same as the two ends of each stretch, the way a clock shows them. */
export const stretches = (hours, day, many) => spans(hours, day, many)?.map(ends => ends.map(m => clockAt(day, m))) ?? null;
