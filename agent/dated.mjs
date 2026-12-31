// Which day goes with what on a website. A show's name, its dates and what it's about are lines of their own there, some sites put the dates under
// the name and some above it, and read the wrong way round every show gets the dates of the one next to it. So this looks at how the page does it,
// the way menu.mjs does for prices, and when the page doesn't make it clear, nobody says a day.
import { onDay, saysWhen } from '../model/make/when.mjs';
import { DAY as MINUTES, marksOf, numberOf, remembering, weekday } from '../server/hours.mjs';
import { HIDDEN, LONGEST, isName } from './backed.mjs';

// ---- What a show is called. Beside its name on a website stand its day and its hour, who may come in, that there's a second show, or that few seats are left, and on a calendar there are things that are no show at all.

/** A date the way people write it. The groups are month, day, last day, year; day, month, year; and the ones in numbers. */
const MONTHS = 'jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?';
const ND = '(?:st|nd|rd|th)?';
const WRITTEN = `\\b(${MONTHS})\\b\\.?,?\\s*(\\d{1,2})${ND}(?!\\d|:\\d)(?:\\s*[-\\u2010-\\u2015&]\\s*(\\d{1,2})${ND}(?!\\d|:\\d))?(?:,?\\s*(20\\d\\d))?|\\b(\\d{1,2})${ND}\\s+(?:of\\s+)?(${MONTHS})\\b(?:,?\\s*(20\\d\\d))?|(?<![\\d/.])(1[0-2]|0?[1-9])[/.](3[01]|[12]\\d|0?[1-9])(?:[/.]((?:20)?\\d\\d))?(?![\\d/%])|\\b(20\\d\\d)-(\\d\\d)-(\\d\\d)\\b`;
/** A line over a list, and not something on it. */
const heads = (before, what, after, end) => new RegExp(`^(?:(?:our|the|${before}all|more|see|view|current|upcoming|past|previous|featured|special|today'?s|public|live|weekly|monthly|now|on|next|recent|other|and|&|at|this|week|month|today) )*(?:exhibitions?|exhibits|events?|shows?|calendar|programs?|programming|concerts?|performances?|what'?s on|what'?s happening|schedule|classes|happenings|films?|movies|on view|now showing|now playing|coming up|tonight|today|upcoming|current|past${what})(?: (?:calendar|schedule|&|and|events?|programs?|exhibitions?|season|archive${after}))*(?: at .{3,30})?${end}$`, 'i'), HEAD = heads('', '', '', ':?');   // a trip sorts its lines with this one, and the model's examples were made that way
const OVER = heads('about|latest|in|', "|news|season|highlights|spotlight|line-?up|agenda|announcements?|headliners?|next(?: up)?|up next|happening soon|(?:main ?)?stage|save the dates?|mark your calendars?|don['\u2019]?t miss(?: it| out)?|see you there|welcome|info(?:rmation)?", '|details|info(?:rmation)?', '[:!]?');   // for a card, a few more of them

const OFF = /\b(?:cancel(?:l?ed|lation)|postponed|called off)\b/i, SOLD = /\b(?:(?<!\b(?:almost|nearly|not|virtually|practically|not yet) )sold[ -]?out|no tickets left|join (?:the )?wait(?:ing)?[ -]?list)\b/i;
/** Whether a show's name, or a few lines about it, say that nobody can get in: 'off', 'sold' or nothing. A long line tells a story, and may be about another night. */
export const stateOf = (name, lines = []) => { const said = [name, ...lines.filter(l => l.length < 60)]; return said.some(l => OFF.test(l)) ? 'off' : said.some(l => SOLD.test(l)) ? 'sold' : null; };
/** What a park or a city has on its calendar because it has to. Somebody may well go there, but nobody sets off for a sweet walk to it. */
export const CIVIC = /\b(?:public (?:hearings?|notices?|comments?|meetings?|testimony)|(?:city|town|county|village) council|(?:council|committee|commission|commissioners|trustees|budget|advisory(?: board| group)?|staff|neighborhood association|homeowners association|hoa) (?:meeting|hearing|session)s?|work sessions?|requests? for (?:proposals?|bids?)|(?:road|street|trail|park|path|lane|bridge|sidewalk|restroom) closures?)\b/i;
/** What a website calls the box that a name stands in, for whoever can't see the page. */
const FIELD = /^(?:label|title|name|event(?: name| title)?|type|category|tag|topic)s?: ?(?=\S)/i;
/** What stands beside a date on many websites and is nothing to go to. */
const SIDE = /\b(?:admission|parking|tickets?|member(?:s only|ship)|camps?|registration|deadline|on sale|sale ends|submissions?|call for|volunteers?|board meeting|newsletters?|sign ?up|reservations?|rentals?|weddings?|polic(?:y|ies)|copyright|posted|updated|published|(?:season|festival|day|night|weekend) pass(?:es)?|gift cards?|subscri\w*|directions|accessibility|spots? left)\b|^(?:tba|tbd|to be (?:announced|determined|confirmed)|(?:more |details )?(?:coming|to come|soon)(?: soon)?)\b|^(?:home|menu|news|blog|contact(?: us)?|about(?: us)?|search|jobs|careers|donate|calendar|shop|store|phone|address|office|open|hours|dates?|time|month|week|details|location|venue|featured|popular|latest|new|all)$|^\d+ events?\b|\bevents(?: calendar)?$|^more (?:this|events|shows|info|from|about|gallery)\b|^what's (?:on|new|up|next|happening|going on)\b|^(?:click|choose|join us|come|scan|follow|enjoy|check out|see all|view all|load|filter|sort)\b|\$|@|^\W*\d[\d\W]*$/i;
const FEAST = /^(?:(?:happy|merry) )?(?:new year(?:'s(?: day| eve)?)?|(?:(?:winter|spring|summer|fall|holiday|christmas|annual|staff) )*(?:break|vacation|recess|holidays?)|christmas(?: day| eve)?|thanksgiving(?: day)?|labor day|memorial day|halloween|easter|juneteenth|independence day|4th of july|boxing day)\W*(?:20\d\d)?\W*$/i, SLUG = /^[\p{Ll}\d]+(?:-[\p{Ll}\d]+){2,}$/u;
/** What a calendar says about the door. It's no show, and it is what that day is about, so nothing else in its box is one either. */
const OPENING = /\b(?:(?:opening|business|store|shop|gallery|museum|holiday|office|regular|summer|winter|limited|reduced|special|modified|adjusted|extended|shortened|visiting) hours|closed|clos(?:es|ing) (?:early|at)|(?:early|late) (?:clos(?:e|ing|ure)|opening))\b|^open (?:late|early|as usual)\b/i;
/** What stands on a calendar when nobody else can come. Nothing's lost with it. */
export const PRIVATE = /^(?:private\b|closed\b|buy-?out\b|no (?:show|event)s?\b|(?:dark|off|reserved|rehearsals?|maintenance|inventory)\W*$)/i;
// What's written into a name and isn't part of it: that there's a second show, that few seats are left, who may come in, and once more the day and the hour. It's only a note when it stands by itself, between brackets, stars or dashes: "The Late Show Band" is a name.
const NOTES = '(?:(?:an? )?(?:second|2nd|third|3rd|extra|additional|late|early|new|another|more) )?(?:shows?|nights?|dates?|performances?|matinee|tickets?|seats?) (?:just |now )?(?:added|released)|(?:just|newly) (?:added|announced)|(?:\\d|two|three) (?:shows|sets|performances|seatings)|featured(?: (?:show|event|act|artist))?|(?:added|new|free|early|late|matinee|first|second|1st|2nd) (?:show|date|performance|seating)|(?:very )?(?:low|limited|few|last|final|only (?:a )?few|only \\d+|\\d+) (?:tickets?|seats?|spots?)(?: alert| warning| left| remaining| available)?|(?:a )?few left|(?:almost|nearly) (?:sold[ -]?out|gone|full)|selling (?:fast|out|quickly)|(?:tickets )?on sale(?: [^)\\]*|:!]{1,30})?|tickets (?:available|at the door|still available)|(?:buy|get|book) (?:your )?tickets?(?: now)?|(?:more info|learn more|read more|rsvp|register)(?: now)?|sold[ -]?out|cancell?ed|postponed|rescheduled(?: from [^)\\]*|]{1,30})?|free(?: (?:entry|event|admission|concert))?|no cover|tonight|today|\\d\\d ?(?:\\+|(?:and|&) (?:over|up))(?: only| show| event)?|all ages(?: show| welcome| event)?|ages \\d\\d? ?(?:\\+|(?:and|&) (?:over|up))';
const HOURS = '(?:(?:doors|show)(?: at)?:? )?(?:\\d{1,2}(?::\\d\\d)?\\s?(?:[ap]\\.?m\\.?)?\\s?(?:[-\\u2010-\\u2015&,/]|to|and)\\s?){0,3}\\d{1,2}(?::\\d\\d)?\\s?[ap]\\.?m\\b\\.?(?: (?:show|doors|start))?', WHENS = `(?:(?:mon|tues?|wed(?:nes)?|thu(?:rs?)?|fri|sat(?:ur)?|sun)(?:day)?\\b[.,]{0,2} ?)?(?:(?:${WRITTEN})(?:,? (?:at |@ ?)?${HOURS})?|${HOURS})`;
const BEFORE = new RegExp(`^[^\\p{L}\\p{N}]{0,4}(?:(?:${NOTES}|${WHENS}) ?(?:[!*)\\]|:.]{1,4}|[-\\u2013](?= )|$)|(?!(?:1/[234]|[23]/[34]) )${WHENS} |(?:sold[ -]?out|cancell?ed|postponed|rescheduled) )[^\\p{L}\\p{N}"'\\u201c\\u2018([]{0,4}`, 'iu'), BEHIND = new RegExp(`(?: ?[*([|!:]{1,4} ?| [-\\u2013@] ?|, | (?=\\d|${MONTHS}|\\p{L}{3,9},? (?:\\d|${MONTHS})))(?:${WHENS})[ !*)\\].]{0,5}$|(?: ?[*([|!:]{1,4} ?| [-\\u2013] ?)(?:${NOTES})[ !*)\\].]{0,5}$| (?:sold[ -]?out|cancell?ed|postponed|rescheduled|(?:second|2nd|third|3rd|extra|late|early) (?:show|night|date) added)[ !*.]{0,5}$`, 'iu'), AMONG = new RegExp(` ?(?:\\((?:${NOTES}|${WHENS})!?\\)|\\[(?:${NOTES}|${WHENS})!?\\]|\\*{1,3} ?(?:${NOTES}|${WHENS})!? ?\\*{1,3}) ?`, 'giu');
/** Who puts it on isn't who's on. A band or a person that presents something is. */
const PUTS_ON = /^.{2,40} (?:productions?|concerts|entertainment|promotions|events|records|radio|media|touring|agency|collective|society|foundation|group|llc|inc\.?|\d+(?:\.\d)? fm) presents:? (?=.{3})/i, MOVED = /\b(?:moved|relocated|rescheduled) (?:to|for)\b|\b(?:new venue|venue change|change of venue)\b/i;
// Every note has an hour, a date or one of these words in it. Most lines have none, and this is quick to see.
const NOTED = new RegExp(`\\d\\s?[ap]\\.?m|\\d[/.-]\\d|\\d ?(?:\\+|and|&)|\\b(?:${MONTHS})|show|night|date|performance|matinee|seat|sets|ticket|spot|added|announced|featured|left|gone|full|selling|sale|info|more|rsvp|register|sold|cancel|postponed|rescheduled|free|no cover|today|ages`, 'iu');
/** A line without the notes. Nothing's left of one that's only notes. */
const noteless = remembering(l => { let s = l.replace(/\p{Extended_Pictographic}/gu, '').replace(/\s*\u2014\s*/g, ' \u2013 ').replace(/\s+/g, ' ').trim(); const noted = NOTED.test(s); for (let was = '', k = 0; was !== s && k < 4; k++) { was = s; if (noted) s = s.replace(AMONG, ' ').replace(BEFORE, '').replace(BEHIND, ''); s = s.replace(/^\s*[[(][^\])]{1,14}[\])]\s*/, '').replace(/\s*\[[^\]]{0,14}\]\s*|\s*\((?:early|late|(?:mon|tues?|wed(?:nes)?|thu(?:rs?)?|fri|sat(?:ur)?|sun)(?:day)?)\)\s*/gi, ' ').replace(/^[\s,:;|\u2013*~\u2605\u2606\u2022-]+|[\s,:;|\u2013*~\u2605\u2606\u2022-]+$/g, ''); } return s; });
/** A name that's all in capitals, written like the others. */
const CAPITALS = /^(?:dj|mc|nye|nyc|usa|uk|tv|bbq|r&b|b2b|edm|lgbtq\+?|ii|iii|iv|vi|vii|viii|ix|ac\/dc|[a-z](?:\.[a-z])+\.?)$/i;
const calm = s => s.replace(/[\p{L}\p{N}&'\u2019/.+-]+/gu, w => { const l = w.toLowerCase(), many = /^(dj|mc)s$/.exec(l); return CAPITALS.test(w) ? w : many ? `${many[1].toUpperCase()}s` : l.replace(/(?<![\p{L}\p{N}'\u2019])\p{L}|(?<=^(?:o|d|l)['\u2019])\p{L}(?=\p{L}{2})|(?<=^mc)\p{L}(?=\p{L}{2})|(?<=\d)[dkx](?!\p{L})/gu, c => c.toUpperCase()); });
/** What a line about a day or an hour has in it. "Noon" is an hour, and "Midnight" and "The Hours" are what something can be called. */
const A_DAY = /^(?:sun|mon|tues?|wed(?:nes)?|thu(?:rs?)?|fri|sat(?:ur)?)(?:day)?s?$/, A_MONTH = new RegExp(`^(?:${MONTHS})$`), FILLER = /^(?:st|nd|rd|th|[ap]|m|[ap]m|h|hrs?|hours?|mins?|minutes?|noon|midnight|at|on|from|to|till?|until|thru|through|and|the|of|every|each|this|next|doors?|opens?|ends?|starts?|showtimes?|times?|dates?|days?|runtime|length|duration|[ecmp][sd]?t)$/;
const FULL = 'january february september october november december august'.split(' '), sorted = w => [...w].sort().join('');
/** A month with a letter too many, too few or in the wrong place: "Decmeber", "Febuary". */
const misspelled = w => w.length > 5 && FULL.some(m => m[0] === w[0] && (sorted(m) === sorted(w) || [[m, w], [w, m]].some(([long, short]) => long.length === short.length + 1 && [...long].some((_, i) => long.slice(0, i) + long.slice(i + 1) === short))));
/** Whether a line says when something is, and nothing else: a weekday, a date, an hour or how long it takes. That's never what a show is called. */
function isWhen(l) {
  const words = l.toLowerCase().replace(/\brun(?:ning)? time\b/, 'runtime').match(/\p{L}+|\d+/gu) ?? [], number = /\d/.test(l), day = w => A_DAY.test(w), month = w => A_MONTH.test(w) || (number && misspelled(w)); if (words.length > 14 || !words.every(w => /^\d+$/.test(w) || day(w) || month(w) || FILLER.test(w) || (number && /^shows?$/.test(w)))) return false;
  return words.some(w => day(w) || (number && month(w))) || /\d:\d\d|\d ?[ap]\.?m\b|\d ?(?:m|mins?|minutes?)\b|\bnoon\b|\b(?:runtime|running time|doors|shows?|show ?times?|starts?|opens?)(?: open)?:?(?: at)? \d/i.test(l);
}
/** A show's name as it goes on a card, without what else is written beside it, or null. Where it's too long for a card it ends where a part of it does. */
export function showName(l) {
  if (l.length > 200 || (/\p{Ll}{3}[.?]$/u.test(l) && l.split(' ').length > 5) || MOVED.test(l)) return null;
  let s = noteless(l.replace(FIELD, '')).replace(PUTS_ON, ''); if (!/\p{Ll}/u.test(s) && s.length > 12) s = calm(s);
  if (s.length > LONGEST.name) {
    const ends = [...s.matchAll(/ (?:with|w\/|feat\.?|featuring|presented by) |: | [\u2013|/-] |, | & |(?<=[\p{L}\d)]{3})\/(?=\p{L}{3})/giu)].map(m => m.index).filter(i => i > 5 && i <= LONGEST.name), words = s.split(' ').filter(w => /^\p{L}{4}/u.test(w)); if (!ends.length && words.filter(w => /^\p{Ll}/u.test(w)).length > words.length / 2) return null;
    s = s.slice(0, ends.at(-1) ?? s.lastIndexOf(' ', LONGEST.name)); if (s.split('(').length > s.split(')').length) s = s.slice(0, s.lastIndexOf('(')); s = s.replace(/(?:[\s,:;&/\u2013-]|\s(?:an?|and|at|by|feat|for|from|in|of|on|or|the|to|with))+$/i, '');
  }
  const said = s.replaceAll('\u2019', "'"); return s.length > 2 && /\p{L}{2}/u.test(s.replace(/\d\s*[ap]\.?m?\.?(?![\p{L}\d])/giu, ' ')) && !SLUG.test(s) && !SIDE.test(said) && !CIVIC.test(said) && !OPENING.test(said) && !OVER.test(said) && !FEAST.test(said) && !saysWhen(s) && !isWhen(l) && !isWhen(s) && isName(s) ? s : null;
}

// ---- When a show starts, by the lines about it. That hour stands beside others: when the doors open, when it ends, how long the kitchen is open, when tickets go on sale. And each of them is written in ten ways: "7-9 PM", "7 & 9:30", "Fri 8 PM, Sat 7 PM".
// So first it's told what's on a line, the way it is for opening hours (marksOf in server/hours.mjs), and then what each hour on it is for. Somebody walks there because of it, so an hour that could mean something else is none.

/** What stands with an hour that isn't when a show starts, what stands with the one when the doors open, and with the right one. "Dinner and a show, 7 PM" is a show. */
const NEVER = /\b(?:before|after|pre ?sales?|sales?|ends?|ending|over|closes?|closing|call|by|deadline|rsvp by|until)\b/, NOT_THE_SHOW = /\b(?:happy hour|box office|kitchen|parking|brunch|breakfast|dinner|lunch|supper|bar|vip|greet|soundcheck|sound check|early)\b/;
const DOORS = /\b(?:doors?|gates?|seat(?:s|ed|ing)|check ?in|arriv(?:e|al|als)|(?:gets?|lets?|comes?) in|admit(?:s|ted)?|lobby|entry|registration|opens?(?! (?:mic|mike|stage|jam|house|decks?|studios?|play|swim|skate|gym)))\b/, SHOW = /\b(?:shows?|show ?times?|starts?|starting|begins?|beginning|music|performances?|curtain|concert|on ?stage|kick ?off|tip ?off)\b/, TIME = /\btimes?\b/;
/** Words that say nothing more about an hour. A line with any others is a sentence, and an hour in one of those only counts when there's no other. */
const PLAIN = /^(?:at|from|to|the|a|an|on|in|of|it|is|and|sharp|promptly|[ecmp][sd]?t|central|eastern|pacific|mountain|doors?|opens?|shows?|show ?times?|times?|starts?|begins?|music|curtain|event|events|early|late|matinee|evening|afternoon|night|nightly|all|ages|over|only|free|adv|advance|dos|day|admission|cover|tickets?|buy|get|sold|out|more|info|details|rsvp|now|x\d*|\d+)$/;
/** A label on the line above its hour: "Doors" over "7:00 PM", or "Tue" over "6:30 PM". */
const LABEL = /^\W*(?:doors?(?: open)?|show(?: ?time)?|starts?|time|music|curtain|begins|(?:sun|mon|tue|wed|thu|fri|sat)[a-z]*)\b[\s:.,]*(?:at)?\W*$/i, ONLY = /^\W*(?:\d{1,2}(?::\d\d)?\s*(?:[ap]\.?m?\.?)?|noon|midnight)\W*$/i, DASH = /^\s*(?:[-\u2010-\u2015]|to|until|till?)\s*$/i;

const sure = c => c.half !== '' || c.h > 12, on = (c, pm) => c.h % 12 * 60 + c.m + (pm ? 720 : 0), at = c => c.h > 12 ? c.h * 60 + c.m : on(c, c.half === 'p');
/** From one hour to another, in minutes. "7-9 PM" is all in the evening, "10-5 PM" can't be, and of "7-10" nobody knows. */
function between(a, b) {
  if (!a || (b && !sure(a) && !sure(b)) || (!b && !sure(a))) return null; if (!b) return { from: at(a), to: null };
  const to = sure(b) ? at(b) : null, from = sure(a) ? at(a) : b.h > 12 ? a.h * 60 + a.m : on(a, b.half === 'p') < to ? on(a, b.half === 'p') : on(a, b.half !== 'p'); if (to !== null) return { from, to };
  const same = on(b, from >= 720); return { from, to: same > from ? same : on(b, from < 720) };
}

/** A line where the day of the month can't be taken for an hour: "January 8 \u2014 7 PM" isn't from eight to seven. And "1/8/27 7 PM - 1/8/27 10 PM" says one day twice. */
const DAYS = '\\b(?:jan|feb|mar|apr|may|june?|july?|aug|sept?|oct|nov|dec)[a-z]*\\.?\\s+\\d{1,2}(?:st|nd|rd|th)?', CLOCK = '\\d{1,2}(?::\\d\\d)?\\s?[ap]\\.?m\\b\\.?', TWICE = new RegExp(`(\\S.{2,22}?)(,?\\s(?:at\\s|@\\s?)?${CLOCK})\\s*(?:[-\\u2010-\\u2015]|to)\\s*\\1,?\\s(?:at\\s|@\\s?)?(?=${CLOCK})`, 'i'), NEXT = new RegExp(`(${DAYS})(?:\\s+[-\\u2010-\\u2015]\\s*|\\s*[\\u2013\\u2014]\\s*)(?=${CLOCK})|(${DAYS}),\\s*(?=\\d{1,2}(?::\\d\\d)?\\s*(?:to|[-\\u2010-\\u2015])\\s*${CLOCK})`, 'gi');
const apart = l => l.replace(TWICE, '$1$2 - ').replace(NEXT, '$1$2 at ').replace(/(?<=\d\s?[ap]\.?m\.?)\s*[-\u2010-\u2015]\s*(?=\d{1,2}\/\d)/gi, ' to ').replace(/(?<=\d\s?[ap]\.?m?\.?)\s*\/+\s*|\s*\/+\s*(?=\p{L})/giu, ' | ');
/** Every hour on a line: { from, to, what: 'show', 'doors', 'aside' or '', plain, on }. `on` has the days it's for, when the line names any. */
function hoursOn(line, day) {
  const marks = marksOf(apart(line), day), all = [], words = []; let said = [], head = [], last = null, ends = false, same = null;
  const time = m => m?.is === 'moment' && m.at && (m.at.half !== '' || /\d:\d\d/.test(m.text) && m.at.h > 12), date = m => m?.is === 'date' || m?.is === 'day';
  for (let i = 0; i < marks.length; i++) {
    const m = marks[i]; let one = null, more = 0;
    if (m.is === 'time' && m.from) { if (m.until && !said.every(w => PLAIN.test(w))) { said.push('0'); continue; } one = between(m.from, m.to); }   // "PG-13 until 10 PM"
    else if (time(m)) {   // "Jan 2, 10 PM - Jan 3, 3 AM"
      const k = marks[i + 1]?.is === 'join' && date(marks[i + 2]) ? i + 3 : 0, to = k && [marks[k], marks[k + 1]].findIndex(time); one = k && to >= 0 ? { ...between(m.at, marks[k + to].at), far: true } : { from: at(m.at), to: null }; if (one.far) more = k + to - i;
    } else if (m.is === 'moment' && m.at && m.at.h > 0 && m.at.h < 13) {   // "7 & 9:30 PM", or "Doors 7 / Show 8"
      let k = i + 1; while (marks[k]?.is === 'and' && marks[k + 1]?.is === 'moment' && !time(marks[k + 1]) && marks[k + 1].at) k += 2; const next = marks[k]?.is === 'and' && time(marks[k + 1]) && marks[k + 1].at, free = !said.length || PLAIN.test(said.at(-1));
      if (next && free && !DOORS.test(said.join(' '))) one = { from: between(m.at, next).from, to: null }; else if (DOORS.test(said.join(' ')) || SHOW.test(said.join(' '))) one = { from: null, to: null, bare: m.at };
    }
    if (one) {
      if (ends) { if (last && last.to === null) last.to = one.from; ends = false; said = []; continue; }
      // Words between two hours belong to the second one when the first already has some in front of it.
      let before = said; if (last && said.length && !last.before.length) { last.after = said; before = []; } if (!before.length) before = head.length ? head : same ?? [];
      last = { ...one, before, after: [], i }; all.push(last); said = []; head = []; same = null; i += more; continue;
    }
    if (m.is === 'word') { said.push(m.text); words.push(m.text); } else if (m.is === 'moment') said.push('0');
    else if (m.is === 'join' && m.text !== '-' && marks[i + 1]?.is === 'moment') ends = true;
    else if (m.is === 'and' || m.is === '(' || m.is === ')') {   // "Shows at 7 and 9:30 PM" are both, and in "Doors 7, 8 PM" the second one isn't
      same = last && !said.length && SHOW.test(last.before.join(' ')) && !DOORS.test(last.before.join(' ')) ? last.before : null; if (last && !last.after.length) last.after = said; else if (said.length) head = said; if (last && SHOW.test(said.join(' '))) last.shown = true; last = null; said = [];
    }
  }
  if (last && !last.after.length) last.after = said; if (all.length && SHOW.test(said.join(' '))) all.at(-1).shown = true;
  // "9 PM doors / show" is one hour for both. "Doors 7 / Show 8" is in the evening, because nobody opens the doors at seven in the morning for a show at eight.
  for (const t of all) { const s = `${t.before.join(' ')} . ${t.after.join(' ')}`; t.what = NEVER.test(s) ? 'aside' : t.shown || SHOW.test(s) ? 'show' : DOORS.test(s) ? 'doors' : NOT_THE_SHOW.test(s) ? 'aside' : TIME.test(s) ? 'show' : ''; if (t.what === 'show' && !t.shown && DOORS.test(s) && !/\bdoors?\b/.test(s)) t.what = 'doors'; }
  const bare = all.filter(t => t.bare), full = all.filter(t => !t.bare).map(t => t.from); for (const t of bare) if (t.bare.h < 12 && (full.length || bare.length > 1 && bare.some(b => b.what === 'doors') && bare.some(b => b.what === 'show'))) { const pm = on(t.bare, true); t.from = !full.length || full.some(f => Math.abs(f - pm) < 240) ? pm : null; }
  // "Fri 8 PM, Sat 7 PM & 9:30 PM", and "8 PM Fri & Sat" the other way round.
  const first = marks.find((m, i) => date(m) || all.some(t => t.i === i)), days = first && date(first); let own = [], row = [], was = null;
  marks.forEach((m, i) => {
    const t = all.find(t => t.i === i); if (t) { if (days) t.on = own; else { if (was === 'day') row = []; row.push(t); t.on = []; } was = 'time'; return; } if (!date(m) || (was === 'time' && marks[i - 1]?.is === 'join' && all.some(t => t.far))) return;
    const said = m.is === 'date' ? { dates: m.dates } : { days: marks[i - 1]?.is === 'join' && marks[i - 2]?.is === 'day' ? Array.from({ length: (m.days[0] - marks[i - 2].days[0] + 7) % 7 + 1 }, (_, k) => (marks[i - 2].days[0] + k) % 7) : m.days }; if (days) { if (was === 'time') own = []; own.push(said); } else for (const t of row) t.on.push(said); was = 'day';
  });
  // "7:00 PM 10:00 PM" is from and to, or it's two shows. The first one is right either way, and three in a row are all shows.
  const near = k => k > 0 && k < all.length && all[k].i === all[k - 1].i + 1 && all[k].to === null && all[k - 1].to === null && all[k].from > all[k - 1].from && all[k].from - all[k - 1].from <= 240, two = k => near(k) && !near(k - 1) && !near(k + 1);
  const plain = words.every(w => PLAIN.test(w)); return all.flatMap(({ from, to, what, on, far }, k) => from === null || two(k) ? [] : [{ from, to, what, plain, on: on ?? [], far, two: two(k + 1) }]);
}

/** The lines as people read them: a label with its hour, and "8 PM", "-", "10 PM" as one. */
const joined = lines => lines.reduce((all, l, i) => { const last = all.at(-1); if (last !== undefined && DASH.test(lines[i - 1] ?? '') && ONLY.test(l) && ONLY.test(lines[i - 2] ?? '')) all[all.length - 1] = `${lines[i - 2]} - ${l}`; else all.push(LABEL.test(lines[i - 1] ?? '') && /\d/.test(l) ? `${lines[i - 1]} ${l}` : l); return all; }, []);
/** When something starts, by the lines about it. `on(date, alone)` has the minutes from midnight for a day, and `alone` is whether that's its only one. `doors` is true when they say when those open, `late` when it goes on past midnight, or until another day.
 *  What's called the show counts more than an hour by itself, and that more than one in a sentence. Two of them close together are most likely the doors and the show, so then there's none. */
function startsIn(lines, day, kept = new Map()) {
  const all = joined(lines).filter(l => l.length <= 90 && /\d|\b(?:noon|midnight)\b/i.test(l)).flatMap(l => { let found = kept.get(l); if (!found) kept.set(l, found = hoursOn(l, day)); return found; }), of = is => all.filter(t => t.from >= 540 && t.from < MINUTES && is(t));
  const shown = of(t => t.what === 'show'), plain = of(t => t.what === '' && t.plain), told = of(t => t.what === '' && !t.plain), best = shown.length ? shown : plain.length ? plain : new Set(told.map(t => t.from)).size === 1 ? told : [];
  return {
    any: best.length > 0, doors: all.some(t => t.what === 'doors'), two: best.some(t => t.two), late: best.length > 0 && best.every(t => t.to !== null && (t.far || t.to <= 360)),
    on(date, alone = true) {
      const n = weekday(numberOf(date)), its = best.filter(t => !t.on.length || t.on.some(o => o.dates ? o.dates.includes(date) : o.days.includes(n))), at = [...new Set(its.map(t => t.from))].sort((a, b) => a - b);
      if (at.length > 4 || (at.length > 1 && !alone && its.some(t => !t.on.length)) || (best !== shown && at.some((m, i) => i && m - at[i - 1] < 91))) return [];
      return at.map(from => { const { to = null } = its.find(t => t.from === from && t.to !== null && !(t.far && t.to > 360)) ?? {}; return { at: from, ends: to }; });
    },
  };
}

// ---- Which day goes with which name.
const MONTH = /^(?:jan|feb|mar|apr|may|june?|july?|aug|sept?|oct|nov|dec)[a-z]*\.?$/i, WEEKDAY = /^(?:sun|mon|tue|wed|thu|fri|sat)[a-z]*\.?,?$/i, BARE = /^\d{1,2}(?:st|nd|rd|th)?$/;
/** A button, a time, a price or a room: it goes with what's above it. */
const SMALL = /^(?:learn more|read more|more(?: info(?:rmation)?| details)?|details|(?:buy |get |book )?tickets?|book(?: now)?|rsvp|register|view event|free|sold out|add to calendar|google calendar.*|ics|share|info|online|in person|all day)\W*$|^(?:[^\p{L}\d]*\d[^\p{L}]*[ap]\.?m)*[^\p{L}]*$|^(?:doors|time|where|location|price|cost)\b/iu;
const STREET = /^\d+ .*\b(?:st|ave|avenue|street|rd|road|blvd|boulevard|drive|dr|way|lane|floor)\b/i;
const is = (all, i, ...sorts) => sorts.includes(all[i]?.sort);
/** Where something is, by the last word: "Back Room", "Studio 2". It could be the name of a show too, so it's only taken for a room next to a date. */
const ROOM = /^(?:the )?(?:[\p{L}\d.&'\u2019-]+ ){0,3}(?:room|hall|stage|auditorium|studio|annex|wing|level|lobby|floor|gallery|galleries|atrium|lounge|patio|courtyard|building)(?: (?:\d+|[a-z]))?$/iu;
const sort = l => HEAD.test(l) ? 'head' : saysWhen(l) ? 'when' : SMALL.test(l) || STREET.test(l) ? 'small' : l.length > 90 || /[.?;]$|^\p{Ll}/u.test(l) || l.split(' ').length > (l.endsWith('!') ? 6 : 14) ? 'text' : /\p{L}{2}/u.test(l) ? 'name' : 'small';

/** A page as its lines, sorted, with the lines that say one date together: "Dec" over "26" is the 26th. */
export function pieces(text) {
  const all = text.split('\n').map(l => l.trim()).filter(Boolean), out = [];
  for (let i = 0; i < all.length; i++) {
    let n = 1; if (MONTH.test(all[i]) && BARE.test(all[i + 1] ?? '')) n = 2; else if (WEEKDAY.test(all[i]) && MONTH.test(all[i + 1] ?? '') && BARE.test(all[i + 2] ?? '')) n = 3; else if (BARE.test(all[i]) && MONTH.test(all[i + 1] ?? '') && !BARE.test(all[i + 2] ?? '')) n = 2;
    const said = all.slice(i, i + n).join('\n'), last = out.at(-1), sorted = n > 1 ? 'when' : sort(said); i += n - 1;
    // Two lines that both say when are one answer, unless they're one day each: those are a list with nothing in it.
    if (sorted === 'when' && last?.sort === 'when') { last.said += `\n${said}`; last.lines.push(said.replaceAll('\n', ' ')); } else out.push({ sort: sorted, said, lines: [said.replaceAll('\n', ' ')] });
  }
  // Name, date, room, about it. Or date, name, room, about it. Or name, about it, room, date.
  out.forEach((p, i) => { if (p.sort === 'name' && ROOM.test(p.said) && ((is(out, i - 1, 'when') && is(out, i - 2, 'name')) || (is(out, i - 1, 'name') && is(out, i - 2, 'when') && !is(out, i + 1, 'when')) || (is(out, i - 1, 'text', 'name') && is(out, i + 1, 'when')))) p.sort = 'small'; });
  return out;
}
const span = l => /\b(?:through|thru|until|to)\b|\d\s*[-\u2013\u2014]\s*(?:\p{L}+(?:,\s*|\s+|(?=\d)))*\d/iu.test(l.replace(/\d{1,2}(?::\d\d)?\s*(?:[ap]\.?m\.?\s*)?(?:-|\u2013|\u2014|to|until)\s*\d{1,2}(?::\d\d)?\s*[ap]\.?m/gi, ' '));
/** The words of a date on a page in one piece. Where one of its lines has a year, that's the one to go by. Two lines that each run from one day to another stay two. */
const words = said => { const lines = said.split('\n'), full = lines.filter(l => /\b20\d\d\b/.test(l)); return (full.length ? full : lines).join(lines.filter(span).length > 1 ? '\n' : ', '); };
/** What they say about a day. Two lines that each run from one day to another, and don't agree, belong to two things, and one of those has lost its name. */
export function saysOf(said, day, now) {
  const each = new Set(said.split('\n').filter(l => span(l) && saysWhen(l)).map(l => onDay(l, day, now).is)); return each.size > 1 && each.has('on') ? { is: 'unsure', first: null, last: null } : onDay(words(said).replaceAll('\n', ', '), day, now);
}

/** Back from a date to the name it's for: right above it, or above what's said about it. -1 when there's another date first, or none. */
function named(all, i) {
  let j = i - 1; for (let small = 0; is(all, j, 'small') && small < 2; small++) j--; for (let text = 0; is(all, j, 'text') && text < 3; text++) j--; for (let small = 0; j < i - 1 && is(all, j, 'small') && small < 1; small++) j--;
  if (!is(all, j, 'name')) return -1;
  // The same room above date after date isn't the name of what's on in it. And a name right under a heading may go on over two lines.
  const often = all.filter((p, k) => p.sort === 'when' && all[k - 1]?.said === all[j].said).length; if (often > 2 && is(all, j - 1, 'name')) return j - 1;
  return is(all, j - 1, 'name') && is(all, j - 2, 'head') && j === i - 1 ? j - 1 : j;
}
/** Whether this page puts the date after the name (true), before it (false), or doesn't make it clear (null).
 *  "Name, about it, date" over and over looks just like "date, name, about it". Only where the list starts and where it ends gives that away. */
export function after(all) {
  const at = all.flatMap((p, i) => p.sort === 'when' ? [i] : []); if (!at.length) return null;
  const [first, last] = [at[0], at.at(-1)], starts = !is(all, first - 1, 'name') && named(all, first) >= 0, ends = !is(all, last - 1, 'name') && is(all, last + 1, 'name') && is(all, last + 2, 'text'), under = at.filter(i => is(all, i - 1, 'name')).length > at.length * 0.6; let yes = 0, no = 0;
  if (starts && ends) return null;
  for (const i of at) {
    if (is(all, i - 1, 'name') && is(all, i + 1, 'text')) yes++;
    if (is(all, i - 1, 'name') && is(all, i - 2, 'head', 'small') && !is(all, i + 1, 'text')) yes++;
    if (is(all, i - 1, 'head') && is(all, i + 1, 'name')) no++;
    if (!under && is(all, i - 1, 'text', 'small') && is(all, i + 1, 'name') && at.length > 1) { if (starts) yes++; else no++; }
  }
  if (starts) yes++; if (ends) no++;
  // The same room above date after date, from the first one on.
  if (is(all, first - 2, 'name') && at.filter(i => all[i - 1]?.said === all[first - 1].said).length > 2) yes += 2;
  if (is(all, last - 1, 'name') && (last + 1 >= all.length || is(all, last + 1, 'head', 'small'))) yes++;
  if (yes && yes >= 2 * no) return true; if (no > 2 * yes) return false;
  // Nothing gives it away. A show that runs from one day to another has its dates under its name nearly everywhere.
  return yes + no === 0 && at.filter(i => all[i].lines.some(span)).length > at.length / 2 ? true : null;
}
const FAR = 5;
/** What goes together: for each date, the name it's for, and every line that's about it. */
function groups(all, way) {
  const at = all.flatMap((p, i) => p.sort === 'when' ? [i] : []), name = at.map(i => way ? named(all, i) : is(all, i + 1, 'name') ? i + 1 : -1), start = at.map((i, k) => way && name[k] >= 0 ? name[k] : i);
  return at.map((i, k) => { let to = Math.min(start[k + 1] ?? all.length, i + FAR + 1); for (let j = i + 1; j < to; j++) if (is(all, j, 'head')) to = j; return { when: i, from: start[k], to, name: name[k] }; });
}

const plain = s => s.toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
/** The words that say when a quote's thing is on, one entry for each place it's on their pages: none when there's no date for it there, one when it's clear, and two when it could be either. */
export const whenOf = (text, quote) => text.split(/\n{2,}/).flatMap(page => {
  const all = pieces(page), way = after(all), want = plain(quote), said = all.map(p => plain(p.said)); if (!want) return [];
  const same = said.flatMap((p, i) => p === want ? [i] : []), at = same.length ? same : said.flatMap((p, i) => p && (p.includes(want) || (want.startsWith(p) && said.slice(i, i + 12).join(' ').startsWith(want))) ? [i] : []);
  const sides = (way === null ? [true, false] : [way]).map(w => groups(all, w)), of = (g, i) => { const one = g.find(g => i >= g.from && i < g.to); return one ? words(all[one.when].lines.join('\n')) : null; };
  return at.map(i => [...new Set(sides.map(g => of(g, i)))].filter(Boolean));
});

/** A page without what's over, hasn't started or is for other days, as far as it's clear which lines those are. Nobody has to be asked about them, and there's more room for the rest. */
export function without(text, day, now = day) {
  const all = pieces(text), way = after(all); if (way === null) return text;
  const gone = new Set(); for (const g of groups(all, way)) if (g.name >= 0 && ['over', 'later', 'other'].includes(saysOf(all[g.when].lines.join('\n'), day, now).is)) { for (let i = g.from; i < g.to; i++) if (i <= g.when || i === g.name || (all[i].sort !== 'name' && all[i].sort !== 'head')) gone.add(i); else if (i > g.name) break; }
  return all.filter((_, i) => !gone.has(i)).map(p => p.said).join('\n');
}

/** Names that go with a date and aren't anything to go for. */
const DULL = /\b(?:hours?|admission|clos(?:ed|es|ing|ure)|open(?:s|ing)?|parking|tickets?|members?(?:hip)?|camps?|registration|deadline|sales?|shop|store|submit|submissions?|call for|volunteer\w*|meetings?|board|office|newsletter|sign ?up|reservations?|rentals?|private|weddings?|polic(?:y|ies)|copyright|posted|updated|published|blog|news|home|menu|contact|about|search|jobs|careers|donate|season (?:pass(?:es)?|tickets?|schedule)|holidays?|calendar|subscri\w*|address|phone|directions|accessibility|spots? left)\b|^(?:date|time|month|week)s?$|^\d+ events?\b|\$|@|^\W*\d[\d\W]*$/i;
const cap = s => s.replace(/^\p{Ll}/u, c => c.toUpperCase());
/** What's on, on `day`, as far as nobody could doubt it: a name with its own dates, and the day is one of them. Each has the page's words for the name and for when. */
export const onNow = (text, day, now = day) => { const found = []; for (const page of text.split(/\n{2,}/)) for (const f of here(page, day, now)) if (!found.some(g => plain(g.name) === plain(f.name))) found.push(f); return found; };
function here(text, day, now) {
  const all = pieces(text), way = after(all), found = [], keep = (quote, when, kind) => { const name = cap(quote.replace(/[\s,:;|(*\u2013\u2014-]+$/, '').replace(/^[\s,:;|)*\u2013\u2014-]+/, '')); if (/\p{L}{3}/u.test(name) && name.length > 5 && name.length <= 90 && !DULL.test(name) && !HEAD.test(name) && !name.includes(HIDDEN) && !(/\d|^every\b/i.test(name) && onDay(name, day).is) && !found.some(f => plain(f.name) === plain(name))) found.push({ name, quote, when, ...kind }); };
  // Its last day, or this one day, or every week on this weekday. Opening hours are every day, and say nothing about what's on.
  const worth = (said, r) => r.is === 'on' && said.split('\n').length < 4 && ((r.last !== null && /(?<!\d)\d{1,2}(?!\d)/.test(said)) || /\b(?:now|currently) (?:on|showing|playing)|on view\b/i.test(said) || /\b(?:every |each )?(?:sun|mon|tues|wednes|thurs|fri|satur)days\b/i.test(said) || /\bevery (?:sun|mon|tues|wednes|thurs|fri|satur)day\b/i.test(said));
  // One day and no hour near it is as likely the day somebody wrote it.
  const real = g => all[g.when].lines.some(span) || !/\d/.test(all[g.when].said) || all.slice(g.from, Math.min(g.to, g.when + 4)).some(p => /\d\s?[ap]\.?m\b|\d:\d\d/i.test(p.said));
  if (way !== null) for (const g of groups(all, way)) { const r = saysOf(all[g.when].lines.join('\n'), day, now); if (g.name >= 0 && worth(all[g.when].said, r) && real(g)) keep(all[g.name].said, words(all[g.when].lines.join('\n')).replaceAll('\n', ', '), { last: r.last }); }
  // The name and the dates on one line: "Weaving Time, October 3 to February 14".
  for (const p of all) if (p.sort === 'name') { const m = /^(.{6,60}?)(?:\s*[,|:(\u2013\u2014-]\s*|\s+)((?:on view |now )?(?:(?:through|until|thru|every)\s+)?(?:(?:mon|tues|wednes|thurs|fri|satur|sun)days?,?\s*)?(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?\s\d.*|(?:every )?(?:mon|tues|wednes|thurs|fri|satur|sun)days?\b.*)$/i.exec(p.said), r = m && saysWhen(m[2]) ? onDay(m[2], day, now) : null; if (r && worth(m[2], r) && (span(m[2]) || /[ap]\.?m\b|:\d\d/i.test(m[2]) || !/\d/.test(m[2]))) keep(m[1], m[2], { last: r.last }); }
  return found;
}

// All of what's on, for a card. A sign needs one thing that's surely on today; a card has every show of the next days, with its hour, and somebody walks there because of it. So this goes by how the page is built, as menu.mjs does:
// each show on it is made the same way, with its name, its date and its hour in one box. What goes together is told by the boxes, and what can't be told is left out and counted, so that nobody takes the list for all there is.
const FIRST = 'jan feb mar apr may jun jul aug sep oct nov dec'.split(' '), DAY = 864e5;
const DATES = new RegExp(WRITTEN, 'gi'), DATED = new RegExp(WRITTEN, 'i'), BESIDE = /(?<=\d\s?[ap]\.?m\.?)\s+(?=\d{1,2}(?::\d\d)?\s?[ap]\.?m\b)/gi;
const BUTTON = /\b(?:(?:buy|get|find|book|more|view|see|purchase|reserve|order|select|grab)\s+(?:your\s+|the\s+|all\s+)?(?:tickets?|info(?:rmation)?|details?|event|now|seats?|table|show)|tickets?|more|details?|info|rsvp(?: now)?|register|learn more|read more|sold[ -]?out|cancell?ed|postponed|rescheduled|join (?:the )?wait(?:ing)?[ -]?list|selling fast|few left|low tickets?|just announced|add to calendar|on sale(?: now)?|free|sign up(?: to perform)?|share|new date)\b/gi;
/** "January 7th 8th & 9th", "Jan 2, 9 and 16": each of those days has that month. Without "th" the last number could be an hour, unless nothing follows it, or the year, or the hour itself. */
const SEVERAL = new RegExp(`\\b(${MONTHS})\\b\\.? (\\d{1,2}(?:(?:st|nd|rd|th)(?:(?:[ ,&/]| and\\b)+\\d{1,2}(?:st|nd|rd|th))+|${ND}(?:(?:, ?| ?& ?| and )+\\d{1,2})+(?=\\W*$|,? 20\\d\\d\\b| (?:at|@) ?\\d)))(?!\\d)`, 'gi');
/** A line without what the button beside it says. "THUDec 31" is two things that only look apart on a screen. */
const bare = l => l.replace(SEVERAL, (all, month, list) => { const days = list.match(/\d+/g); return days.every((d, i) => !i || +d > +days[i - 1]) ? days.map(d => `${month} ${d}`).join(' & ') : all; }).replace(/(?<=\b(?:SUN|MON|TUE|WED|THU|FRI|SAT|[A-Za-z]{3,6}day))(?=(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\b)/g, ' ').replace(BUTTON, ' ').replace(/\s*@\s*(?=\d)/g, ' at ').replace(/(?<=\d\s+[a-z]{3,9}\.?)\s+(?=\d{1,2}(?::\d\d|\s?[ap]\.?m))/gi, ', ').replace(/\s+/g, ' ').replace(/^[\s|,\u00b7\u2022\u2013-]+|[\s|,\u00b7\u2022\u2013-]+$/g, '').replace(/^next(?: is| date)?\b\W*(?=\p{L}+\W+\d)/iu, '');
export const count = day => Date.parse(`${day}T00:00:00Z`) / DAY, dayOf = n => new Date(n * DAY).toISOString().slice(0, 10);

/** How far off each date in a line is, in days from `day`. Without a year it's the nearest. */
function far(l, day) {
  const now = count(day), year = Number(day.slice(0, 4)), month = s => FIRST.indexOf(s.slice(0, 3).toLowerCase()), off = (y, m, d) => { const all = (y ? [+y < 100 ? 2000 + +y : +y] : [year - 1, year, year + 1]).map(y => Date.UTC(y, m, d) / DAY - now); return all.reduce((a, b) => Math.abs(b) < Math.abs(a) ? b : a); };
  return [...l.matchAll(DATES)].flatMap(g => g[1] ? [g[2], g[3]].filter(Boolean).map(d => off(g[4], month(g[1]), +d)) : [g[6] ? off(g[7], month(g[6]), +g[5]) : g[8] ? off(g[10], +g[8] - 1, +g[9]) : off(g[11], +g[12] - 1, +g[13])]);
}
/** Whether a line has a date in it that's one of the `n` days from `day` on. */
export const onNear = (l, day, n) => l.length < 160 && far(l, day).some(x => x >= 0 && x < n);
/** The days a line names, of the `n` from `day` on. `long` is something that runs for weeks, and nobody says it's on every night. Null when it isn't sure which days it means. */
function daysIn(l, day, n) {
  // "THU-SAT Jan 7-9" says the same thing twice, and only the days that both of them mean are sure.
  let only = null; l = l.replace(STRETCH, (_, a, how, b) => { const [from, to] = [a, b].map(w => SEVEN.indexOf(w.slice(0, 2).toLowerCase())); only = [...SEVEN.keys()].filter(k => /[&,/]|and/i.test(how) ? k === from || k === to : (k - from + 7) % 7 <= (to - from + 7) % 7); return ''; });
  const off = far(l, day), all = []; if (!off.length) return null;
  for (let i = Math.max(0, Math.min(...off)); i <= Math.min(n - 1, Math.max(...off)); i++) { const d = dayOf(count(day) + i), r = onDay(l, d, day); if (r.is === 'unsure') return null; if (r.is !== 'on') continue; if (!r.first || !r.last || count(r.last) - count(r.first) > 3) return { all: [], long: true }; if (!only || only.includes(new Date(count(d) * DAY).getUTCDay())) all.push(d); }
  return { all, long: false };
}
const SEVEN = ['su', 'mo', 'tu', 'we', 'th', 'fr', 'sa'], STRETCH = /\b((?:sun|mon|tues?|wed(?:nes)?|thu(?:rs?)?|fri|sat(?:ur)?)(?:day)?)\b\.?\s*(-|\u2013|&|,|\/|\band\b|\bto\b|\bthru\b)\s*((?:sun|mon|tues?|wed(?:nes)?|thu(?:rs?)?|fri|sat(?:ur)?)(?:day)?)\b[.,]*\s+(?=\p{L}{3,9}\.? \d|\d)/iu;

const COMMON = new Set('the a an of at and in on bar club room hall theater theatre venue live music stage house lounge center centre cafe grill pub tavern'.split(' ')), telling = s => plain(s).split(' ').filter(w => !COMMON.has(w));
/** Whether two names can be one place's: the same telling words, or all of one's in the other. */
export const samePlace = (a, b) => { const x = telling(a), y = telling(b); return plain(a) === plain(b) || (x.length > 0 && y.length > 0 && (x.every(w => y.includes(w)) || y.every(w => x.includes(w)))); };
/** Rooms of one house. Any other name of a place on a calendar can be somewhere else. */
const INDOORS = /^(?:the )?(?:(?:main|side|back|front|upper|lower|big|small|little|green|red|blue|black|white|grand|studio|second|first|third|outdoor|inside|music|listening|show) ?(?:room|stage|hall|floor|bar|lounge|space|level)|studio \w|room \w{1,3}|stage \w|upstairs|downstairs|outside|patio|courtyard|rooftop|lobby)$/i;
/** The shows that are at this place, when a website says where each of them is. Two of its places that could both be meant are none, and so are only places somebody else has a name for. `root` is whether the map leads to the front page.
 *  `isAt` knows what a show's own data say: true for here, false for somewhere else, or null. With `tied` false the page speaks for several places, and then only what says that it's here counts. */
export function atPlace(rows, names, root, { isAt = () => null, tied = true } = {}) {
  const left = rows.filter(r => isAt(r) !== false), said = left.filter(r => isAt(r)), placed = all => [...new Set(all.map(r => r.where).filter(w => w && !INDOORS.test(w)))], all = placed(left), rest = tied ? left : placed(said).length < 2 ? said : []; if (!names.length || !all.length) return rest;
  const same = all.filter(w => names.some(p => plain(w) === plain(p))), mine = same.length ? same : all.filter(w => names.some(p => samePlace(w, p)));
  if (mine.length > 1) return []; if (mine.length) return left.filter(r => mine.includes(r.where) || (tied && INDOORS.test(r.where ?? ''))); return !tied || (root && all.length === 1) ? rest : [];
}

const TITLED = /(?:event|show|title|name|headline|artist|performer|summary)/, WHERE = /(?:venue|location|place(?!holder)|where|\bclub|member|marker|byline|categor|genre)/, OWN = /(?:event|show|concert|gig)[-_]?(?:title|name|headline)/, NOTE = /^(?:\d+ (?:more )?(?:dates?|shows?|events?|performances?|screenings?|times?|showtimes?)\W*$|all ages|\d\d\+|ages? \d|21 and|18 and|admission|\$|presented by|with\b|w\/|feat\b|featuring|special guest|just announced|selling fast|today|tonight|this week|tomorrow|next week|(?:dates?(?: (?:and|&) times?)?|doors?|shows?|showtimes?|time|venue|location|where|when|series|genre|price|cost)(?:\W*$|\s*[:|\u2013-]|\W+(?:\d|opens?\b|starts?\b|begins?\b|at\b|is\b))|free(?:\W*$|\W+(?:with|for|to|and|admission|entry|event|parking|tickets?|rsvp|show|concert)\b))|\bpresents?\W*$/i, WEEKLY = /\b(?:every|each) (?:week|sun|mon|tue|wed|thu|fri|sat|night)|\b(?:sun|mon|tues|wednes|thurs|fri|satur)days\b|\bweekly\b/i, PRESSED = /^(?:button|label|option|select|legend) | button$/;
const isDay = l => OPENING.test(l) || PRIVATE.test(l) || FEAST.test(l.replaceAll('\u2019', "'")), isTitle = mark => /^h[1-6] /.test(mark) || TITLED.test(mark);
/** What a website calls a line that goes with the name and isn't it. */
const UNTITLED = /sub-?_?(?:title|head|name|line)|(?:^|[-_ ])(?:tags?|tag-?line|supports?|supporting|openers?|guests?|teaser|excerpt|desc(?:ription)?|blurb|intro|presenters?|presented|sponsors?|promoters?|series|types?|labels?|badge|status|price|cost|ages?|doors?|rooms?|stage|author|byline|quote)(?=$|[-_ ])/;
/** The line under a name that says who somebody is. Next to it, the name is the other one. */
const WHO = /^\W*(?:from|as (?:seen|heard|featured)|(?:seen|heard|featured|appeared|known) (?:on|in|at|for|from)|(?:the )?(?:star|host|co-?host|creator|winner|author|writer|finalist|member|producer|director|founder|voice|one|best) of|(?:an? |the )?(?:(?:award|grammy|emmy|tony|oscar)[- ]\p{L}+|new york times)|starring|direct from|live from|hosted by|produced by|directed by|written by|performed by|a (?:night|evening) (?:of|with))\b/iu;
/** What sort of thing it is, and nothing else: "Rock", "Dance/Electronic", "Workshop, Virtual". */
const SORTS = 'live music|music|comedy|stand-?up|theat(?:er|re)|dance|films?|movies?|jazz|blues|rock|pop|folk|country|metal|punk|indie|soul|funk|r&b|hip[- ]?hop|rap|reggae|latin|electronic|edm|dj|classical|opera|ballet|bluegrass|americana|world|gospel|acoustic|alternative|singer[- ]songwriter|tribute|workshops?|class(?:es)?|lectures?|talks?|tours?|exhibitions?|exhibits?|performances?|concerts?|festivals?|family|kids|community|sports|education|arts?|literary|readings?|screenings?|special events?|public programs?|drop[- ]in|in[- ]person|virtual|online|beginner|intermediate|advanced|archives?|weekly|monthly|(?:every|each) (?:week|month)', SORT = new RegExp(`^\\W*(?:${SORTS})(?:\\s*[/,&|+\\u00b7\\u2022]\\s*(?:${SORTS}))*\\W*$`, 'i');
/** A line that says where one show is, down to the town: "Location: 5 Elm Street, Kite Hill, OR 97000". */
const ADDRESS = /^(?:location|where|venue|address|place|at): ?\S.*, ?[A-Z]{2}\b/i;
const TOWN = /^[\p{L}.' ()-]{2,40}, ?[A-Z]{2}(?: \d{5})?(?:, USA)?$/u, ONEDAY = /^\W*(?:mon|tues?|wed(?:nes)?|thu(?:rs?)?|fri|sat(?:ur)?|sun)(?:day)?s?\b\W*(?:closed\b|\d{1,2}(?::\d\d)?\s*(?:[ap]\.?m\.?)?\s*(?:[-\u2010-\u2015]|to)\s*\d)/i, INLINE = /^(?:a|b|strong|em|i|u|span|small|font|time|mark|label) +$/, PAIR = /^\W*(\d{1,2})\s?[/.]\s?(\d{1,2})\W*$/, EVE = /\bnew year'?s'? eve\b|\bnye\b/i;
/** Whether dates like "1/4" are dates. One of them is what a slider counts with, or a part of a pound. So it takes a few in a row, one after the other, and not all of them out of the same number. */
const isCalendar = all => { const off = all.map(d => d.off[0]), said = all.filter(d => d.pair).map(d => +d.text.split('/')[1]); return new Set(off).size > 2 && (new Set(said).size > 1 && said.some(n => n > 12) || said.length < all.length / 2) && off.filter((x, i) => i && x >= off[i - 1]).length >= (off.length - 1) * 0.7; };
/** The evenings a show has, of the days its dates run over. One that starts on the first of two days and ends in the early hours of the second is one evening, and New Year's Eve is only ever on the 31st. */
export const nightsOf = (days, name, first = 0, late = false) => { const eve = EVE.test(name.replaceAll('\u2019', "'")) && !/\bweekend\b/i.test(name); return days.filter(d => (!eve || d.slice(5) === '12-31') && (!late || count(d) === first)); };
/** Another day than the show's: the one its tickets go on sale, somebody has to sign up by, or it was written on. With `BY` at the end of the line before, the date is on a line of its own. A line that only says "On sale" can go with the show above it, too. */
const ASIDE = "(?:(?:register|rsvp|sign[ -]?up|enroll|apply|order|reply|book|buy|pay) (?:by|before|until)|registration(?: (?:opens?|closes?|ends?|deadline))?|deadline|due|posted|published|updated|written|expires?|valid|offer ends|early[ -]bird(?: \\p{L}+)?|last day to \\p{L}+|refunds?|(?:rescheduled|postponed|moved) from|originally(?: scheduled)?|previously)", SALE = '(?:(?:on[ -]?sale|pre-?sale|sales?(?: (?:starts?|begins?|ends?|opens?))|(?<!be )announced|available)(?: (?:now|starts?|begins?|ends?))?)', LINK = '(?:[^\\p{L}\\p{N}]{0,4}\\b(?:on|at|by|for|from|until|through|to|is|date|starting|beginning)\\b){0,2}[^\\p{L}\\p{N}]{0,4}';
const NOT_THEN = new RegExp(`\\b(?:${ASIDE}|${SALE})\\b${LINK}(?:(?:mon|tues?|wed(?:nes)?|thu(?:rs?)?|fri|sat(?:ur)?|sun)(?:day)?\\b[.,]{0,2} ?)?(?:${WRITTEN})`, 'iu'), BY = new RegExp(`\\b${ASIDE}\\b${LINK}$`, 'iu'), SOON = new RegExp(`\\b${SALE}\\b${LINK}$`, 'iu');
/** It was to be on that day, and is on another one now. */
const PUT_OFF = /\b(?:re-?scheduled|postponed|moved)\b(?: \p{L}+)? (?:to|until|till|for)\b/iu;
/** Whether a date says more than a badge does: a weekday, a year, an hour or several days. */
const EXACT = /\b(?:sun|mon|tues?|wed(?:nes)?|thu(?:rs?)?|fri|sat(?:ur)?)(?:day)?\b|\b20\d\d\b|\d(?::\d\d|\s?[ap]\.?m\b)/i, tells = d => d.off.length > 1 || EXACT.test(d.said), says = remembering((l, day) => onDay(l, day).is), elsewhere = (l, day) => l.length < 60 && says(l, day) === 'other' && saysWhen(bare(l));
/** Where something ends: "to Jan 3", "Ends: Friday, January 1", or a dash on the line before. "Sat, Dec 26 9:00 PM Sun, Dec 27 2:00 AM" is from one to the other. */
const TO = /^\W*(?:to|until|till?|through|thru|ends?|ending)\b/i, TO_LAST = /(?:^|\s)(?:[-\u2010-\u2015]|to|until|till?|ends?|ending|through)\W*$/i, TILL = new RegExp(`(?<=\\d\\s?[ap]\\.?m\\.?)\\s+(?=(?:(?:sun|mon|tues?|wed(?:nes)?|thu(?:rs?)?|fri|sat(?:ur)?)(?:day)?\\b[.,]?\\s+)?(?:${WRITTEN}),?\\s+(?:at\\s|@\\s?)?\\d{1,2}(?::\\d\\d)?\\s?[ap]\\.?m\\b)`, 'i');
/** Headings over what's been, over what's to come, and over a month or a year. */
const PAST = /^\W*(?:past|previous|recent|archived?|earlier)\b[^.!?]{0,30}$|\b(?:archives?|past (?:events?|shows?|performances?|exhibitions?|concerts?|seasons?))\W*$/i, COMING = /\b(?:upcoming|coming|next|current|today|tonight|this|now|future)\b/i, OF_TIME = new RegExp(`\\b(?:${MONTHS}|season|spring|summer|fall|autumn|winter|events?|shows?|concerts?|performances?|exhibitions?|calendar|schedule|programs?|series|past|previous|archives?|the|our|of|in|and|for|20\\d\\d|\\d\\d)\\b|\\P{L}`, 'giu');
/** What a website calls things that somebody can go to, in its words or in how it's built, and what stands over days when nobody opens: "We will be closed:". */
const EVENTFUL = /event|show|concert|performance|gig|calendar|\b(?:tickets?|tix)\b|rsvp|live music|exhibit|workshop|screening|what's on/i, SHUT = /\bclosed\b/i, SHUT_ON = /\b(?:closed|closures?|closing|holiday (?:hours|schedule))\b[^.!?]{0,40}(?::|\b(?:on|dates|days))\W*$|^\W*(?:we\b|holiday\b|the \p{L}+ (?:is|will be)\b)[^.!?]{0,40}\bclos(?:ed|ures?|ings?)\b[^.!?]{0,40}$/iu;
const akin = (a, b) => { if (a === b || a.includes('< ') || b.includes('< ')) return false; const [few, more] = [a, b].map(w => w.trim().split(/\s+/)).sort((x, y) => x.length - y.length); return few.length > 1 && few[0] === more[0] && few.every(x => more.includes(x)); };
const FARTHEST = 121, UP = 14, LINES = 4000, MOST = 600;
/** What's on in the words of a page, on the `n` days from `day`. `all` has a row for each show and day, `at` its hour in minutes. `lost` is how many dates weren't understood, `ahead` how far the page goes, `many` how many dates it has from then on, and `long` is true when something on it runs for weeks. */
export function showsIn({ lines, at, parents, marks, leads = [] }, day, n) {
  const N = Math.min(lines.length, LINES), lo = new Int32Array(marks.length).fill(-1), hi = new Int32Array(marks.length), dates = [], dated = new Array(N).fill(0), often = new Map(), all = [], unsure = [], to = new Map(leads), beside = new Map(); let long = false, lost = 0, ahead = 0, many = 0;
  for (let i = 0; i < N; i++) { for (let e = at[i], d = 0; e >= 0 && d < 64; e = parents[e], d++) { if (lo[e] < 0) lo[e] = i; hi[e] = i; } if (lines[i].length < 60) if (often.has(lines[i])) often.get(lines[i]).push(i); else often.set(lines[i], [i]); }
  // What a line is, by what it's alone in: a link in a heading is a heading, as in the row where it's no link, and one in a box for the venue is a venue. `mark` goes as far as the first thing with a name of its own, and `wraps` has all of them.
  const wraps = (i, end) => { const all = []; for (let e = at[i], k = 0; k < 5 && e >= 0 && (!k || (lo[e] === i && hi[e] === i)); e = parents[e], k++) { all.push(marks[e]); if (end && !INLINE.test(marks[e])) break; } return all; }, marked = new Map(), mark = i => { let s = marked.get(i); if (s === undefined) { const all = wraps(i, true), last = all.at(-1) ?? ''; marked.set(i, s = /^h[1-6] |^\S+ \S/.test(last) ? last : all.join('< ')); } return s; }, levelOf = i => Number(/(?:^|< )h([1-6]) /.exec(wraps(i).join('< '))?.[1] ?? 7);
  // Under "Past events" and under a year that's over nothing is still to come. A link to them isn't a heading.
  let past = 0, under = null; const heads = i => {
    const l = lines[i], old = PAST.test(l), dated = /\b20\d\d\b/.test(l) && !l.replace(OF_TIME, ''); if (l.length > 50 || (!old && !dated && !past)) return; const all = wraps(i).join('< '), level = Number(/(?:^|< )h([1-6]) /.exec(all)?.[1] ?? 7); if (/(?:^|< )(?:a|li|button|option|label) /.test(all)) return;
    if (old && level < 7) past = level; else if (past && level < 7 && (COMING.test(l) || level < past)) past = 0; if (dated) { const y = [...l.matchAll(/\b20(\d\d)(?:\s?[-\u2013/]\s?(?:20)?(\d\d)\b)?/g)].flatMap(m => [m[1], m[2]].filter(Boolean)).map(Number), m = new RegExp(`\\b(?:${MONTHS})\\b`, 'i').exec(l); under = { from: 2000 + Math.min(...y), to: 2000 + Math.max(...y), month: m ? FIRST.indexOf(m[0].slice(0, 3).toLowerCase()) : null }; } else if (COMING.test(l)) under = null;
  }, gone = text => past > 0 || (under !== null && !/\b20\d\d\b|\d[/.]\d\d?[/.]\d\d/.test(text) && far(text, day).some(x => { const d = new Date((count(day) + x) * DAY), y = d.getUTCFullYear(); return under.month === null ? y < under.from || y > under.to : d.getUTCMonth() === under.month && y !== under.to; }));
  let closing = -1; for (let i = 0; i < N && dates.length < MOST; i++) { let said = lines[i], end = i; if (said.length > 90) continue; said = said.replace(TILL, ' \u2013 '); heads(i); const a = lines[i + 1] ?? '', b = lines[i + 2] ?? '';
    if (MONTH.test(said) && BARE.test(a)) end = i + 1; else if (WEEKDAY.test(said) && MONTH.test(a) && BARE.test(b)) end = i + 2; else if (BARE.test(said) && MONTH.test(a)) end = i + 1; if (end > i) said = lines.slice(i, end + 1).join(' ');
    let text = /\d/.test(said) ? bare(said).replace(/(?<![\d/.])1\/2(?![\d/])/, '1/02') : ''; const pair = PAIR.exec(text); if (pair) text = `${+pair[1]}/${pair[2].padStart(2, '0')}`;
    if (!text || text.length > 70 || !DATED.test(text) || /\d\s?\/\s?\d+\s*(?:lbs?|oz|pcs?|in|x)\b/i.test(text) || !saysWhen(text.replace(/\bat(?=\s*\d)/, ' '))) continue; const last = i && lines[i - 1].length < 40 ? lines[i - 1] : ''; if (i && (closing === i - 1 || SHUT_ON.test(lines[i - 1]))) closing = end;
    const by = NOT_THEN.test(said) || BY.test(last), sale = SOON.test(last), over = gone(text), off = over ? [] : far(text, day); if (!by && !over) dates.push({ i, end, said, text, pair: pair !== null, off, mark: mark(i), sale, ends: TO.test(said) || TO_LAST.test(last), shut: closing === end || SHUT.test(said) }); for (let k = i; k <= end; k++) dated[k] = by || sale || off; i = end;
  }
  // Opening hours have dates too: "Thursday (12/31/26)" stands in a row of weekdays without any, and has nothing between them but hours.
  const open = new Uint8Array(N); for (let i = 0, from = 0, week = 0, gap = 0; i <= N; i++) {
    const l = i < N ? lines[i] : '', day = i < N && !dated[i] && l.length < 60 && ONEDAY.test(`${l} ${l.length < 13 ? lines[i + 1] : ''}`); if (day) week++; gap = day || dated[i] ? 0 : gap + 1;
    if (i === N || gap > 1 || (gap && l.length > 90) || (gap && /\p{L}{3}/u.test(l.replace(/\b(?:closed|open|noon|midnight|holiday|special|hours|until|late)\b/gi, '')))) { if (week > 2) open.fill(1, from, i); from = i + 1; week = 0; }
  }
  // A line that could be a name, so nothing that somebody presses or chooses from, and what kinds of them there are in a box.
  const kept = new Map(), can = new Map(), named = i => { let yes = can.get(i); if (yes === undefined) { const l = lines[i], b = dated[i] || l.length > 200 || !/\p{L}{2}/u.test(l) || NOTE.test(l) || SORT.test(l) || TOWN.test(l) || noteless(l).length < 2 || wraps(i).some(m => PRESSED.test(m)) ? '' : bare(l); can.set(i, yes = b.length > 1 && !saysWhen(b)); } return yes; };
  let sorted = null; const kindsOf = w => { if (!sorted) { sorted = new Map(); for (let i = 0; i < N; i++) if (named(i)) { const m = mark(i), same = sorted.get(m); if (same) same.push(i); else sorted.set(m, [i]); } } return sorted.get(w) ?? []; };
  const boxes = new Map(), inside = e => { let by = boxes.get(e); if (!by) { boxes.set(e, by = new Map()); for (let k = lo[e]; k <= hi[e]; k++) if (named(k)) { const w = mark(k), own = by.get(w); if (own) own.push(k); else by.set(w, [k]); } } return by; }, small = e => hi[e] - lo[e] < FARTHEST;
  const tally = at => { const sum = new Int32Array(N + 1); for (const i of at) sum[i + 1]++; for (let i = 0; i < N; i++) sum[i + 1] += sum[i]; return e => sum[hi[e] + 1] - sum[lo[e]]; }, groups = new Map();
  // "Jan 9" is on a badge, and beside it stands "Friday, January 9, 2026". Whoever names the year or the weekday knows for both of them which January it was.
  const first = d => dayOf(count(day) + d.off[0]), old = (d, k) => !EXACT.test(d.said) && dates.slice(Math.max(0, k - 2), k + 3).some(o => first(o).slice(5) === first(d).slice(5) && says(o.text, first(d)) === 'over'); for (const d of dates.filter((d, k) => !old(d, k))) if (groups.has(d.mark)) groups.get(d.mark).push(d); else groups.set(d.mark, [d]);
  for (let [kind, group] of groups) {
    // Where "On sale" stands over every date, or over some of them, those are the days when it starts. Over all but the first, it's what stands under each show.
    group = group.filter(d => !open[d.i]); const sales = group.filter(d => d.sale).length; if (sales && !(sales === group.length - 1 && !group[0].sale && sales > 1)) group = group.filter(d => !d.sale); if (group.some(d => d.pair) && !isCalendar(group)) group = group.filter(d => !d.pair); if (!group.length) continue;
    const off = group.flatMap(d => d.off); ahead = Math.max(ahead, ...off); if (!off.some(x => x > 0)) continue;   // news has dates too, and none of them is still to come
    const days = tally(group.map(d => d.i)), size = group.length, around = new Map(), same = i => {   // as many different dates as it stands next to
      const l = lines[i], own = size > 2 ? often.get(l) ?? [] : []; if (own.length < 3) return false; let yes = around.get(l); if (yes !== undefined) return yes;
      const its = new Set(); let k = 0; for (const j of own) { let e = at[j]; while (e > 0 && !days(e)) e = parents[e]; while (k < size - 1 && (Math.abs(group[k + 1].i - j) <= Math.abs(group[k].i - j) || (group[k].i < lo[e] && group[k + 1].i <= hi[e]))) k++; its.add(group[k].text); } around.set(l, yes = its.size >= Math.max(3, size * 0.4)); return yes;
    }; let ways = null;
    // Which kind of line has the names? A room or a city that's in every box doesn't, unless there's nothing else.
    for (const strict of [true, false]) {
      ways = new Map(); for (const d of group) { const had = new Set(); let near = null; for (let e = at[d.i], up = 0; e >= 0 && up < UP && small(e); e = parents[e], up++) for (const [w, every] of inside(e)) if (!had.has(w) && had.size < 40) { const own = strict ? every.filter(i => !same(i)) : every; if (!own.length) continue; had.add(w); near ??= e; if (!ways.has(w)) ways.set(w, []); ways.get(w).push({ d, own, e, near: e === near }); } }
      if ([...ways.values()].some(f => f.length >= size / 2)) break;
    }
    const share = (found, is) => found.filter(is).length / size, best = [...ways].filter(([w]) => !WHERE.test(w) || OWN.test(w)).map(([w, found]) => {
      const good = share(found, f => showName(lines[f.own[0]]) || (isTitle(w) && isDay(lines[f.own[0]]))), who = share(found, f => WHO.test(lines[f.own[0]])), each = [...new Map(found.map(f => [f.e, f.own])).values()], said = each.length * 2 > size ? each.map(own => own[0]) : each.flat(), kinds = new Set(said.map(i => lines[i])).size, all = wraps(found[0].own[0]).join('< '), level = Number(/(?:^|< )h([1-6]) /.exec(all)?.[1] ?? 0), varied = kinds < 2 && (size > 3 || (size > 1 && !level && !TITLED.test(all) && !/(?:^|< )a /.test(all))) ? 0 : kinds / said.length;
      return { w, found, good, varied, worth: good * 4 + share(found, f => days(f.e) === 1 && f.own.length === 1) * 2.5 + share(found, f => days(f.e) > 1 && f.own.length > 1) + share(found, f => f.near) + varied + (level ? 2.7 - level * 0.2 : 0) + (UNTITLED.test(w) ? -2 : TITLED.test(all) ? 2 : 0) + (/(?:^|< )a /.test(all) ? 1.5 : 0) + (/(?:^|< )(?:strong|b) /.test(all) ? 1 : 0) - who * 5, who };
    }).filter(x => x.good >= 0.5 && x.who < 0.5 && (x.varied > 0.3 || (x.varied > 0 && size < 3))).sort((a, b) => b.worth - a.worth)[0]; if (!best) { lost += size; continue; } many += off.filter(x => x >= 0).length;

    // "title" and "title featured" are the same kind in two rows of a list, as long as no row has both.
    for (const [w, found] of ways) if (akin(w, best.w)) { const its = found.filter(f => days(f.e) === 1 && f.own.length === 1), had = new Map(best.found.map(f => [f.d, f])); if (its.length && !its.some(f => had.has(f.d) && days(had.get(f.d).e) === 1)) best.found = [...best.found.filter(f => !its.some(i => i.d === f.d)), ...its].sort((a, b) => a.d.i - b.d.i); }
    // One date alone is most likely a holiday, or the day of some news, unless the page itself calls it an event.
    lost += group.filter(d => d.off.some(x => x >= 0 && x < n) && !best.found.some(f => f.d === d)).length; const { d: { i: only }, own: [first] } = best.found[0], last = best.found.at(-1), below = first > last.d.i; if (size === 1) { let said = mark(first); for (let e = at[only], up = 0; e >= 0 && up < 6 && small(e); e = parents[e], up++) said += marks[e]; if (!EVENTFUL.test(said)) { lost++; continue; } }
    // Where just one name is there, nothing shows how names go here. Then no other heading may stand in between, and what's below the date is only its name when it's under it, or when nothing else in the same box could be the name.
    const other = (a, b, level) => { for (let k = a + 1; k < b; k++) if (named(k) && level(levelOf(k))) return true; return false; }, its = levelOf(first); if (best.found.every(f => f.own.length < 2 && f.own[0] === first) && (other(below ? last.d.i : first, below ? first : only, l => l < 7) || (below && levelOf(last.d.i) >= its && (!last.near || other(lo[last.e] - 1, only, l => l >= its))))) { lost += best.found.length; continue; }
    const titles = isTitle(best.w), called = tally(titles ? kindsOf(best.w) : new Set(best.found.flatMap(f => f.own))), turns = new Map();
    // Where the name should be there's something that can't be one. The next name around it is somebody else's.
    const nameless = (d, top) => { if (titles) for (let e = at[d.i]; e !== top && e >= 0; e = parents[e]) for (let k = lo[e]; k <= hi[e]; k++) if (!dated[k] && mark(k) === best.w) return true; return false; };
    // Without boxes the names and the dates have to take turns, from the first to the last: a name and its days, or a day and what's on that day. When it could start with either, nobody knows which goes with which.
    // A heading of another kind in between has the date for itself, unless there's one with every name. Those dates get a second try, with other names. A line about another day counts as well, whether it's over or every week: Trivia below "Mondays" isn't on New Year's Eve, and neither is a show with a day in its own box.
    const later = new Set(), heading = k => !dated[k] && levelOf(k) < 7, taking = e => {
      const own = [...new Set(best.found.filter(f => f.e === e).flatMap(f => f.own))].filter(i => showName(lines[i]) || isDay(lines[i])), here = group.filter(x => x.i >= lo[e] && x.i <= hi[e]), odd = [], apart = []; for (let k = lo[e], p = 0; k <= hi[e]; k++) {
        while (here[p]?.i <= k) p++; let b = at[k]; while (b !== e && !called(b)) b = parents[b]; const [last, next] = [here[p - 1], here[p]].map(d => d?.off ?? []), week = last.length ? last : next;
        if (dated[k] ? dated[k].every?.(x => !last.includes(x)) : week.every(x => elsewhere(lines[k], dayOf(count(day) + (x % 7 + 7) % 7)))) (b === e ? odd : apart).push(b === e ? k : b);
      }
      const row = [...own.filter(i => !apart.some(b => lo[b] <= i && hi[b] >= i)).map(i => [i, 'n']), ...here.map(x => [x.i, x.off.some(n => n >= 0) ? 'd' : 'o', x]), ...odd.map(i => [i, 'o'])].sort((a, b) => a[0] - b[0]), said = row.map(r => r[1]).join(''), first = /^o*(?:n[do]+)+$/.test(said) ? true : /^o*(?:(?:dn+o*)+|(?:(?:d|o+)n+)+)$/.test(said) ? false : null, its = new Map(); let name = null;
      if (first !== null) row.forEach(([i, what, date], k) => { if (what === 'n') name = i; if (!date || (first && name === null)) return; let next = k + 1; while (row[next]?.[1] === 'n' && !first) next++; const end = (row[next]?.[0] ?? hi[e] + 1) - 1; its.set(i, first ? [[name, row[k - 1][0] === name ? name : i, end]] : several(i, row.slice(k + 1, next).map(r => r[0]), end)); });
      const parted = [...its].filter(([i, [[name]]]) => { for (let k = Math.min(i, name) + 1; k < Math.max(i, name); k++) if (heading(k)) return true; return false; }); if (parted.length < its.size * 0.8) for (const [i] of parted) { its.delete(i); later.add(i); } return its;
    };
    // A day with more than one show under it. Each has its hour in a box of its own, or right after its name every time, or right before it every time. When that isn't so, the first one is the show, and the others go with it.
    const timed = (a, b) => startsIn(lines.slice(a, b + 1).filter((_, k) => !dated[a + k]), day, kept).any, several = (i, mine, end) => {
      if (mine.length < 2) return [[mine[0], i, end]];
      const boxed = mine.map(k => { let a = k, b = k; for (let up = at[k], s = 0; s < 8 && up >= 0 && small(up) && called(up) <= 1 && (!days(up) || (days(up) === 1 && lo[up] <= i && hi[up] >= i)); up = parents[up], s++) { a = lo[up]; b = hi[up]; } return [k, a, b]; }); if (boxed.some(([, a, b]) => timed(a, b))) return boxed;
      let turn = ''; for (let k = i + 1; k <= end; k++) if (!dated[k]) if (mine.includes(k)) turn += 'n'; else if (!turn.endsWith('h') && timed(k, k)) turn += 'h';
      if (/^(?:nh)+$/.test(turn)) return mine.map((k, j) => [k, k, (mine[j + 1] ?? end + 1) - 1]); if (/^(?:hn)+$/.test(turn)) return mine.map((k, j) => [k, (mine[j - 1] ?? i) + 1, k]); lost += mine.length - 1; return [[mine[0], i, end]];
    };
    // Whose date it is: the lines that belong to each show on it, or null when that isn't clear.
    const whose = ({ d, own, e }) => {
      if (nameless(d, e)) return null; if (called(e) > 1) { if (!turns.has(e)) turns.set(e, taking(e)); return turns.get(e).get(d.i) ?? null; }
      let box = at[own[0]]; while (box > 0 && !days(box)) box = parents[box]; if (lo[box] > d.i || hi[box] < d.i) return null;   // that name has a day of its own, closer by
      let its = [own[0], lo[e], hi[e]]; for (let up = e, k = 0; k < 8 && up >= 0 && small(up) && called(up) <= 1 && !(days(e) === 1 && days(up) > 1); up = parents[up], k++) its = [own[0], lo[up], hi[up]]; return [its];
    };
    // A place with a few dates under it, and closed on one of them, has its opening hours there.
    const shut = new Set(best.found.filter(({ d }) => SHUT.test(d.said) || SHUT.test(lines[d.end + 1] ?? '')).flatMap(f => (whose(f) ?? []).map(s => s[0]))), rows = []; let sure = false;
    for (const f of best.found) {
      const { d, e } = f, shows = d.shut ? [] : whose(f); if (all.length + rows.length >= MOST) { lost++; break; } for (const [name] of shows ?? []) if (beside.has(name)) beside.get(name).push(d); else beside.set(name, [d]); const on = d.days ??= daysIn(d.text, day, n); if (!on) { lost++; continue; } if (on.long) long = true; if (!on.all.length) continue;
      if (!shows) { if (!later.has(d.i) || kind.endsWith('+')) lost++; continue; } for (const [name, from, till] of shows) {
        if (PRIVATE.test(lines[name])) continue; const clean = shut.has(name) ? null : showName(lines[name]); if (!clean) { lost++; continue; }
        // One show on several days has a row for each of them, and what's said in the row counts more than what's said around it. A line about another day says nothing about this one.
        let row = [d.i, d.end]; for (let up = at[d.i], k = 0; k < 8 && up >= 0 && days(up) === 1 && lo[up] >= from && hi[up] <= till; up = parents[up], k++) row = [lo[up], hi[up]];
        const its = far(d.text, day), said = (a, b) => { const some = []; for (let i = a; i <= b; i++) if (!dated[i] && (lines[i].length > 200 || !DATED.test(lines[i]) || far(lines[i], day).every(x => its.includes(x)))) some.push(marks[at[i]].startsWith('a ') ? lines[i].replace(BESIDE, ' | ') : lines[i]); return some; }, near = said(...row), around = said(from, till); if (near.some(l => /^closed\b|(?<!\b(?:\d+|an?|one|two|three|half) )\bhours\)?\W*$/i.test(l)) || lines.slice(from, till + 1).some(l => l.length < 90 && PUT_OFF.test(l) && DATED.test(l) && !far(l, day).some(x => its.includes(x)))) continue;
        // The day somebody posted it stands beside the name, too: "Dec 28", and below it "Join us on Saturday, January 2 at 7pm".
        let k = Math.max(name, d.end) + 1; const stop = () => k > till || dated[k] || heading(k), other = l => EXACT.test(l) && !NOT_THEN.test(l) && far(l, day).some(x => x >= 0) && !far(l, day).some(x => its.includes(x)); while (!stop() && !other(lines[k])) k++; if (!stop() && !tells(d)) { lost++; continue; }
        const starts = [[d.said], near, around].map(l => startsIn(l, day, kept)).find(s => s.any || s.doors), state = stateOf(lines[name], [...near, d.said]) ?? (days(e) === 1 || shows.length > 1 ? stateOf('', around) : null);
        if (starts?.two) lost++; let where = null; for (let i = from; i <= till && !where; i++) if (i !== name && !dated[i] && lines[i].length < 60 && !DATED.test(lines[i]) && /(?:venue|location|place(?!holder)|where|\bclub)/.test(mark(i)) && !OWN.test(mark(i))) where = lines[i]; const address = lines.slice(from, till + 1).find(l => l.length < 160 && ADDRESS.test(l));
        const nights = d.off.length > 1 ? nightsOf(on.all, lines[name], count(day) + Math.min(...d.off), starts?.late && !/&|\band\b/i.test(d.text)) : on.all;
        for (const d of nights) { const its = starts?.on(d, nights.length < 2) ?? []; for (const { at, ends } of its.length ? its : [{ at: null, ends: null }]) { sure ||= at !== null && (at >= 960 || ends === null); rows.push({ name: clean, day: d, at, ends, state, url: to.get(name) ?? null, where, ...(address && { address }), own: name, by: f.d }); } }
      }
    }
    // The soup of the day has a day and a name, too. So there's an hour in the evening, or the page says somewhere around them that these are things to go to.
    if (rows.length && !sure) { for (let e = at[only], up = 0; e >= 0 && up < UP && !sure; e = parents[e], up++) sure = EVENTFUL.test(marks[e]); for (let i = Math.max(0, group[0].i - 15); i <= Math.min(N - 1, group.at(-1).end + 5) && !sure; i++) sure = lines[i].length < 60 && EVENTFUL.test(lines[i]); }
    (sure ? all : unsure).push(...rows); if (later.size && !kind.endsWith('+')) groups.set(`${kind}+`, group.filter(d => later.has(d.i)));
    // A name in the same place without a day of its own is a show nobody can tell the day of.
    if (titles || /^td /.test(best.w)) { const its = new Set(best.found.flatMap(f => f.own)); lost += kindsOf(best.w).filter(i => i > group[0].i && i < group.at(-1).i && !its.has(i)).length; }
  }
  const known = new Set(all.map(r => r.name)); for (const r of unsure) if (known.has(r.name)) all.push(r); else lost++;
  // One thing has one day. Where a badge and the words beside the same name disagree, the one that says more is right. Or it's the one that isn't the same beside other names, and when neither is, nobody knows. "We play on January 8 and 9" stands beside every evening of a festival, and each of them has its own day as well. The day it ends on is none that it begins on.
  const varied = remembering(mark => { const its = [...beside.values()].flatMap(all => [...new Set(all.filter(d => d.mark === mark).map(d => d.off[0]))]); return new Set(its).size / its.length; }), right = ({ own, by, day: on }) => {
    const its = beside.get(own), first = Math.min(...its.flatMap(d => d.off)), end = its.filter(d => d.ends && d.off[0] > first); if (end.some(d => d === by || d.off.includes(count(on) - count(day)))) return false;
    const others = its.filter(d => d.mark !== by.mark && !d.ends), more = d => Math.round((varied(by.mark) - varied(d.mark)) * 2); if (others.some(d => tells(d) && more(d) < 0)) return false;
    const mine = its.filter(d => d.mark === by.mark).flatMap(d => d.off), against = others.filter(d => !d.off.some(x => mine.includes(x))); if (!against.length || tells(by)) return true; if (against.some(tells)) return false; const least = Math.min(...against.map(more)); if (!least) lost++; return least > 0; };
  return { all: all.filter(right).map(({ own, by, ...r }) => r), lost, long, ahead, many, weekly: lines.some(l => l.length < 90 && WEEKLY.test(l)) };
}
/** Whether two rows are one show, though one of them may have only half its name. */
export const sameShow = (x, y) => x.day === y.day && (` ${plain(x.name)} `.includes(` ${plain(y.name)} `) || ` ${plain(y.name)} `.includes(` ${plain(x.name)} `));
/** What a page says to programs (server/data.mjs) and what it says to people, as one list. The one with more in it leads, and the other fills in what it leaves out. Where the two name different hours for a show there's none, because somebody would come too late.
 *  `names`, `root` and `where` are for atPlace. `whole` is true when nothing that's on in those `n` days can be missing: it has more than a few dates and understood every one, it goes on after those days, nothing runs for weeks, comes back every week or is somewhere else, and neither of the two has something that the other doesn't. `gone` is what they know to be somewhere else. */
export function both(told, said, { names = [], root = true, n, where = {} }) {
  // A show that's called like the place has lost its name.
  const sums = [told, said], itself = new Set(names.map(plain)), named = sums.map(x => x.all.filter(r => !itself.has(plain(r.name)))), at = named.map(all => atPlace(all, names, root, where));
  // What one of the two knows to be somewhere else is somewhere else, and the other one may only have left it out.
  const has = (all, r) => all.some(o => sameShow(o, r) && (o.at === null || r.at === null || o.at === r.at)), here = at.map((all, i) => { const gone = named[1 - i].filter(r => !at[1 - i].includes(r)); return all.filter(r => !has(gone, r) || has(at[1 - i], r)); }), [a, b] = here.map(once), [base, other] = a.length && a.length >= b.length * 0.6 ? [a, b] : [b, a];
  const all = once(base.map(r => {
    const twins = other.filter(o => sameShow(o, r)), hours = [...new Set(twins.map(t => t.at).filter(at => at !== null))], t = twins.find(t => t.at === r.at) ?? (hours.length < 2 ? twins[0] : null), at = r.at === null ? (hours.length === 1 ? hours[0] : null) : hours.length && !hours.includes(r.at) ? null : r.at;
    return { ...r, at, ends: at === null ? null : (r.at === at ? r.ends : null) ?? twins.find(t => t.at === at)?.ends ?? null, state: r.state ?? t?.state ?? null, url: r.url ?? t?.url ?? null, ...((r.cents ?? t?.cents) !== undefined && { cents: r.cents ?? t.cents }) };
  }));
  const whole = sums.every((s, i) => !s.lost && !s.long && !s.weekly && here[i].length === s.all.length) && Math.max(...sums.map(s => s.ahead)) >= n && Math.max(...sums.map(s => s.many)) > 3 && !other.some(o => !base.some(r => sameShow(o, r))) && (where.tied !== false || all.length > 0);
  return { all, whole, gone: where.isAt ? named.flat().filter(r => where.isAt(r) === false) : [] };
}
/** Each show once, in order. One that's there twice, with and without its hour, or with half its name, is the one that says more. */
export function once(rows) {
  const each = new Map(); for (const r of rows) { const k = `${plain(r.name)}|${r.day}|${r.at}`, had = each.get(k); if (!had) each.set(k, { ...r }); else for (const f of ['state', 'ends', 'url', 'cents']) had[f] ??= r[f]; }
  const all = [...each.values()], short = r => plain(r.name), less = (r, o) => o !== r && o.day === r.day && (r.at === null ? o.at !== null && (short(o).includes(short(r)) || short(r).includes(short(o))) : o.at === r.at && short(o) !== short(r) && short(o).includes(short(r)));
  return all.filter(r => !all.some(o => less(r, o))).sort((a, b) => a.day.localeCompare(b.day) || (a.at ?? -1) - (b.at ?? -1));
}
