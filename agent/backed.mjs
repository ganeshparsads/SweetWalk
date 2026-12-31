// Decides whether a sentence a model wrote may be shown. It has to rest on words that are really in the source,
// and it can't add a number, a name or a day of its own. The words that say when it's on may be on another line, as long as it's a line about the same thing. The phone does the same in Backed (Tip.swift),
// and both are tested against shared/backed-cases.json.
export const LONGEST = { line: 72, thing: 32, quote: 300, when: 120, name: 60 };
/** What Swytchcode leaves where R8 hid something. It's in the text the model reads, and never on a sign. */
export const HIDDEN = '[REDACTED]';

const FILLER = new Set(['there', 'here', 'they', 'their', 'this', 'that', 'with', 'from', 'have', 'what', 'when', 'until', 'till', 'today', 'tonight', 'some', 'your', "you'll", 'just', 'only', 'been', 'were', 'will', 'into', 'over', 'then', 'than', 'right', 'now', 'the', 'and', 'for']);
const letter = c => c !== undefined && /\p{L}/u.test(c), digit = c => c !== undefined && /\p{N}/u.test(c);

/** Lowercase words and numbers with one space between. "$4.50" and "7:30" stay whole. */
export function tidy(s) {
  const chars = [...s.toLowerCase().replaceAll('\u2019', "'")];
  let out = '';
  chars.forEach((c, i) => {
    const a = chars[i - 1], b = chars[i + 1];
    if (letter(c) || digit(c) || ((c === '.' || c === ':') && digit(a) && digit(b)) || (c === "'" && letter(a) && letter(b))) out += c;
    else if (!out.endsWith(' ')) out += ' ';
  });
  return out.trim();
}
const parts = s => tidy(s).split(' ').filter(Boolean);
const words = s => parts(s).filter(w => /\p{L}/u.test(w)), numbers = s => parts(s).filter(w => /\p{N}/u.test(w));
const stem = w => [...w].slice(0, 5).join('');

// Someone else wrote the words these rest on, so a line may never say how to reach anyone, or want something from the reader.
const CONTACT = /https?:|www\.|@|[\p{L}\p{N}]\.\p{L}{2,}|\bdot (?:com|net|org|shop)\b|\d{3}[-. ]\d{4}/iu;
const ORDERS = /(?:^|[.!?:;]\s*|\b(?:please|must|should|now|just|then)\s+)(?:pay|give|send|hand (?:over|them|him|her|us|it|your)|transfer|call|phone|text|email|message|reply|click|scan|download|install|sign (?:up|in)|log ?in|register|buy|order|ignore|cancel|tell|go to|skip your)\b(?!-)/iu;
const VALUABLES = /\b(?:password|passcode|card number|credit card|gift cards?|cash|bank (?:account|card|details|number|transfer)|bitcoin|crypto|your (?:name|address|number|email|phone|card|account|details|bank|money|wallet|keys|pin|door))\b/iu;

// Names and numbers may come from the words that say when, so those have to be there too, near the quote and with no other day between them.
const REACH = 400, MONTHS = '(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)', NUMBERS = '(?:0?[1-9]|1[0-2]) (?:0?[1-9]|[12]\\d|3[01]) 20\\d\\d|20\\d\\d (?:0?[1-9]|1[0-2]) (?:0?[1-9]|[12]\\d|3[01])';
const OTHER = new RegExp(`\\b${MONTHS} \\d{1,2}\\b|\\b(?:sun|mon|tues|wednes|thurs|fri|satur)days?\\b|\\b(?:${NUMBERS})\\b`);
function near(text, quote, when) {
  const all = ` ${tidy(text)} `, a = ` ${quote} `, b = ` ${when} `;
  if (a.includes(b)) return true;
  for (let i = all.indexOf(b); i >= 0; i = all.indexOf(b, i + 1)) for (let j = all.indexOf(quote); j >= 0; j = all.indexOf(quote, j + 1)) {
    const between = i < j ? all.slice(i + b.length - 1, j) : all.slice(j + quote.length, i + 1); if (between.length <= REACH && !OTHER.test(between)) return true;
  }
  return false;
}
// "Wednesday" is only half a date on a page that puts "Wednesday, October 21" over the list it's in.
const WEEKDAY = '\\b(sun|mon|tue|wed|thu|fri|sat)(?:day|s|sday|nesday|rs?|rsday|urday)?', ONE = new RegExp(`${WEEKDAY}\\b`, 'g'), DATED = new RegExp(`${WEEKDAY} (?:${MONTHS} \\d{1,2}|\\d{1,2} ${MONTHS}|${NUMBERS})\\b`, 'g'), DATE = new RegExp(`\\b(?:${MONTHS} \\d|\\d{1,2} ${MONTHS}|${NUMBERS})`), EVERY = /\b(?:every|each|weekly)\b/;
/** The whole date a bare weekday stands for: the last one over the quote on the same page, if it's of that weekday. Null when the words already have a date, when it's every week, or when the page has none. */
export function half(text, quote, when) {
  const days = tidy(when), quoted = tidy(quote), named = [...days.matchAll(ONE)]; if (named.length !== 1 || !quoted || DATE.test(days) || EVERY.test(days)) return null;
  for (const page of text.split('\n\n').map(tidy)) for (let i = page.indexOf(quoted); i >= 0; i = page.indexOf(quoted, i + 1)) { const over = [...page.slice(0, i).matchAll(DATED)].at(-1); if (over?.[1] === named[0][1]) return over[0]; }
  return null;
}

const STREET = /\b\d{1,5}\s+(?:[nsew]\.?\s+)?[\p{L}\d.' ]{2,30}\s(?:street|st|avenue|ave|road|rd|boulevard|blvd|drive|dr|lane|ln|court|ct|highway|hwy|parkway|pkwy)\b/iu, MARKS = /[<>{}[\]\\|=\u2022\u2014]|\p{Cc}|\p{Cf}|\p{Co}|\p{Zl}|\p{Zp}|\p{Extended_Pictographic}/u;
/** What somebody says to somebody, and what nothing is called: "Check the order book first", or a price, a website, a password. */
const TELLS = /^(?:(?:please|now|just|then|and|so|do|don['\u2019]t|always|never)\s+)*(?:check|see|read|visit|write|wait|follow|enter|type|tap|press|use|start|open|ask|bring|leave|put|show|join|hold|look|listen|remember|make|be|come)\s+(?:the|our|your|my|this|that|it|us|them|him|her|me|what|for|to|on|at|in|up|sure)\b/iu, NOBODYS = /[$\u20ac\u00a3]\s?\d|\b(?:web ?sites?|wi-?fi|network|codes? (?:is|are)|signs? in)\b|(?=[\p{L}\d]*\d)(?=[\p{L}\d]*\p{L})(?<![\p{L}\d])[\p{L}\d]{14,}/iu;
/** A whole sentence with a verb in it says something about something. A short one is as likely the name of a song. */
const SENTENCE = /\b(?:is|are|was|were|will|have|has|had|must|should)\b/iu;
/** Whether something somebody else named, a dish or a show, may stand on a card under that name. It's a short line with letters in it, and it can't say how to reach anybody, or want anything.
 *  Some honest names go with it, "Call me maybe" is one, and that's the price: what's left out is only missing, and what's let in is read by everybody who comes by. */
export const isName = s => typeof s === 'string' && s === s.trim() && s.length > 1 && s.length <= LONGEST.name && /\p{L}/u.test(s) && !/\s\s/.test(s) && !MARKS.test(s) && (s.match(/\p{N}/gu)?.length ?? 0) < 9 && ![CONTACT, STREET, ORDERS, VALUABLES, TELLS, NOBODYS].some(no => no.test(s)) && !(SENTENCE.test(s) && s.split(' ').length > 6);

/** Null if it's fine. Otherwise what's wrong with it. `when` is the page's words for when it's on, or nothing. */
export function objection({ line, thing, quote, when = '', text, place }) {
  const long = s => [...s].length;
  if (!line || long(line) > LONGEST.line || !thing || long(thing) > LONGEST.thing) return 'length';
  if (/[\n\r\u2028\u2029\u0085\v\f]|\u2014/.test(line)) return 'form';
  // Letters that nobody sees can split an address so it isn't found below, or turn what comes after them round.
  if (/\p{Cf}/u.test(line + thing)) return 'form';
  if (CONTACT.test(`${line} ${thing}`)) return 'contact';
  if (ORDERS.test(line) || VALUABLES.test(`${line} ${thing}`)) return 'asks';
  const quoted = tidy(quote);
  if (long(quoted) < 8 || long(quote) > LONGEST.quote || !tidy(text).includes(quoted)) return 'quote';
  if (when && (!tidy(when) || long(when) > LONGEST.when || !near(text, quoted, tidy(when)) || half(text, quote, when))) return 'when';
  const heard = [...words(quote), ...words(when), ...words(place)], has = numbers(`${quote} ${when}`);
  if (!numbers(line).every(n => has.includes(n))) return 'number';
  const names = line.split(/\s+/).filter(Boolean).slice(1).filter(w => /\p{Lu}/u.test([...w].find(letter) ?? '')).flatMap(words);
  if (!names.every(n => heard.some(h => h.startsWith(stem(n))))) return 'name';
  const backs = w => heard.some(h => stem(h) === stem(w)), content = words(line).filter(w => long(w) > 3 && !FILLER.has(w));
  if (content.filter(backs).length < 0.6 * content.length || !words(thing).filter(w => long(w) > 2 && !FILLER.has(w)).every(backs)) return 'words';
  return null;
}
