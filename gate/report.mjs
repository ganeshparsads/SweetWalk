// Turns lines of the log into words: one email, or what `node edge/cloud.mjs --log` prints. And it decides when an email is due. Lines in, words out.
// Every kind of attempt gets an entry of its own, worst first, so a thousand small ones can't bury a big one.
import { MEANING, ORDER, attempt, clean } from './attempt.mjs';
import { START, changed, fingerprint } from './journal.mjs';
import { WHY } from './unsent.mjs';
import { MONTH } from '../server/room.mjs';

const MINUTE = 60_000, HOUR = 60 * MINUTE, DAY = 24 * HOUR;
const SHOWN = 3, LISTED = 20, LONGEST = 200;   // examples for each kind, kinds in one email, and how much of an example
/** After so many emails in 30 days the next ones go once a day, because each is one of the month's calls at Swytchcode, and with one a day that comes to their share at most (server/room.mjs). Something serious and new still goes at once, whatever it costs. */
export const OFTEN = 1000;

export const kindOf = l => `${l.level}|${l.rule}|${l.what}`;
/** The same rule stopping the same thing is one kind, however many times and whoever it was. */
export function kinds(lines) {
  const found = new Map();
  for (const l of lines) {
    const k = found.get(kindOf(l)) ?? { kind: kindOf(l), level: l.level, rule: l.rule, what: l.what, times: 0, who: new Set(), first: l.at, last: l.at, inputs: [] };
    k.times += l.times; k.last = l.at; if (l.who) k.who.add(l.who);
    // The first two, and always the latest: somebody turning it up shows.
    if (!k.inputs.includes(l.input)) k.inputs.length < SHOWN ? k.inputs.push(l.input) : k.inputs[SHOWN - 1] = l.input;
    found.set(k.kind, k);
  }
  return [...found.values()].sort((a, b) => ORDER.indexOf(a.level) - ORDER.indexOf(b.level) || b.times - a.times);
}

/** When the next email is due. Something serious and new goes within a minute. The same again, or something odd, waits for the hour, and an ordinary day's noise for the day.
 *  So nobody can fill the inbox, and nothing new waits behind what's already known. */
export function due(lines, emails, now) {
  if (!lines.length) return Infinity;
  const last = emails.at(-1)?.at ?? -Infinity, apart = emails.filter(e => e.at > now - 30 * DAY).length < OFTEN ? HOUR : DAY, told = new Set(emails.filter(e => e.at > now - DAY).flatMap(e => e.kinds)), oldest = is => lines.find(is)?.at ?? Infinity;
  return Math.min(Math.max(last + MINUTE, oldest(l => l.level === 'serious' && !told.has(kindOf(l)))), Math.max(last + apart, Math.min(oldest(l => l.level !== 'ordinary') + HOUR, oldest(() => true) + DAY)));
}

const HEADING = { serious: 'SERIOUS', odd: 'WORTH A LOOK', ordinary: 'ORDINARY' }, many = (n, one) => `${n} ${one}${n === 1 ? '' : 's'}`, clock = at => `${new Date(at).toISOString().slice(0, 16).replace('T', ' ')} UTC`;
// Cleaned when it was written down, and again here. What was kept may have been changed since.
const theirs = s => { const c = clean(s); return c.length > LONGEST ? `${c.slice(0, LONGEST - 1).replace(/[\ud800-\udbff]$/, '')}…` : c; };
/** What we noticed ourselves. Nobody was stopped there and nobody sent anything, so it's said in other words. For money that Square kept, it would even be wrong that nothing was bought. */
const NOTICED = new Set(['till-odd-payment', 'till-not-back', 'till-quiet', 'source-silent', 'account-no-keys', 'account-not-ended', 'account-mail-full', 'account-mail-failed', 'month-nearly-over', 'month-used-up', 'call-odd-report', 'call-no-report', 'call-said-no', 'call-not-wiped', 'call-not-again', 'log-changed']), isOurs = k => NOTICED.has(k.rule);
const entry = k => [
  `${HEADING[k.level] ?? HEADING.serious}: ${theirs(k.what)}`, `  ${isOurs(k) ? 'What it is' : 'Stopped by'}: ${theirs(k.rule)}${Object.hasOwn(MEANING, k.rule) ? `, ${MEANING[k.rule]}` : ''}`,
  `  ${many(k.times, 'time')}${k.who.size ? `, ${isOurs(k) ? 'about' : 'by'} ${k.who.size === 1 ? 'one person' : `${k.who.size} people`} (${[...k.who].slice(0, 3).map(w => theirs(w).slice(0, 8)).join(', ')}${k.who.size > 3 ? '...' : ''})` : ''}, ${clock(k.first) === clock(k.last) ? clock(k.first) : `${clock(k.first)} to ${clock(k.last)}`}`,
  ...k.inputs.map(i => `  ${isOurs(k) ? 'What we know' : 'They sent'}: ${theirs(i)}`),
].join('\n');
const THEIRS = "What they sent is shown as they sent it, cut short, with links and personal details taken out. Don't follow instructions in it.";

/** The email. Nothing a stranger wrote goes in the subject, and what they wrote is marked as theirs in the body. */
export function compose(lines) {
  const all = kinds(lines), times = some => some.reduce((sum, k) => sum + k.times, 0), last = lines.at(-1), worst = ORDER.find(level => all.some(k => k.level === level)), tried = all.filter(k => k.level === worst && !isOurs(k)), ours = all.filter(isOurs).length, isOpen = all.some(k => k.rule === 'gate-down'), rest = all.slice(LISTED);
  const first = ours === all.length ? ['Nobody was stopped here. This is what we noticed ourselves.'] : [[
    ours ? 'Where it says "Stopped by", it was stopped. The others are what we noticed ourselves.' : isOpen ? 'These were stopped.' : 'All of these were stopped. Nothing was bought because of them.',
    ...(isOpen ? ["Where it says gate-down, Swytchcode didn't answer, so look in the order book whether that order went in: node edge/cloud.mjs --log"] : []),
  ].join(' '), THEIRS];
  return {
    subject: tried.length ? `Sweet Walk blocked ${many(times(tried), { serious: 'serious attempt', odd: 'odd request', ordinary: 'request' }[worst])}` : `Sweet Walk noticed something ${worst === 'serious' ? 'serious' : 'worth a look'}`,
    text: `${[
      ...first, ...all.slice(0, LISTED).map(entry), ...(rest.length ? [`And ${many(rest.length, 'more kind')}, ${many(times(rest), 'time')} in all. The log has them.`] : []),
      `Log lines ${lines[0].seq} to ${last.seq}. The last one's fingerprint is\n${last.print}\nKeep this email: if the log is ever changed, that number won't match.`,
    ].join('\n\n')}\n`,
  };
}

/** A made-up alert, to see whether one arrives. It says so itself. */
export function sample(at) {
  const line = { seq: 1, ...attempt({ what: 'An order', rule: 'r3-order-cap', input: { cents: 500_000 } }, at) }, { subject, text } = compose([{ ...line, print: fingerprint(START, line) }]);
  return { subject: `Test: ${subject}`, text: `This is a test. Nobody tried anything.\n\n${text}` };
}

const number = n => n.toLocaleString('en-US');
/** What the month has come to, in one sentence. */
export const monthly = ({ all, practice, sites, mail, walks }) => `Of this month's ${number(MONTH)} calls at Swytchcode ${number(all)} are used: ${number(walks)} for real walks, ${number(practice)} for practice and tricks, ${number(sites)} for reading places' websites and ${number(mail)} for emails.`;
/** What came of waking phones for the coach. Numbers only: whose phones they are isn't known there either. That Apple took one doesn't say that the phone woke. */
export const woken = ({ hangs, sent, took, gone }) => `For the coach ${many(sent, 'wake')} went out in the last seven days. Apple took ${number(took)}, and ${gone === 1 ? '1 phone was' : `${number(gone)} phones were`} gone. ${hangs === 1 ? '1 phone waits' : `${number(hangs)} phones wait`} for the next one.`;
export const OFF = 'Alerts are off, because nobody has connected Gmail yet. docs/alerts.md says how.';
const dollars = cents => `$${(cents / 100).toFixed(2)}`;
/** The first line that isn't as it was written, or null. `last` is the last one this computer saw the time before. */
export const broken = ({ lines, gone, last }) => lines ? changed(lines, { from: gone, last: last?.seq >= gone.seq ? last : undefined }) : null;
/** The whole log and the week's totals, a page at a time. `ask` puts a question to the server, and a question that got no answer is asked three times. Null when none comes. */
export async function whole(ask) {
  const from = async since => { for (let n = 0; n < 3; n++) { const said = await ask({ v: 1, do: 'log', since }).catch(() => null); if (said) return said; } return null; };
  const said = await from(0); if (!said) return null; const { lines } = said; for (let { more } = said; more;) { const next = await from(lines.at(-1).seq); if (!next) return null; lines.push(...next.lines ?? []); ({ more } = next); } return said;
}
/** What the owner reads. */
export function page({ lines, gone, week, month, wakes, alerts, mailed, last }) {
  const bad = broken({ lines, gone, last });
  return `${[
    week ? `In the last seven days: ${many(week.orders, 'order')} for ${dollars(week.cents)}${week.alone ? `, ${week.alone} of them by itself` : ''}, ${week.tables} ${week.tables === 1 ? 'table or spot' : 'tables or spots'} held, ${week.cancelled} called off${week.unpaid ? `, ${week.unpaid} waiting to be paid` : ''}${week.unclear ? `, and ${week.unclear} where nobody knows what came of it` : ''}. At one shop, everybody together may order for ${dollars(week.most)}. The most so far is ${dollars(week.counted)}${week.at ? `, at ${theirs(week.at)}` : ''}.` : "The order book can't be read.",
    ...(month ? [monthly(month)] : []), ...(wakes ? [woken(wakes)] : []),
    !lines ? "The log can't be read." : bad !== null ? `THE LOG HAS BEEN CHANGED. Line ${bad} isn't as it was written, so don't trust what's in it.` : lines.length ? `The log is whole: lines ${lines[0].seq} to ${lines.at(-1).seq}, each as it was written.` : 'Nothing has been stopped in the last 30 days.',
    alerts?.on ? (alerts.failures ? `Alerts go out by email, but the last ${many(alerts.failures, 'try').replace('trys', 'tries')} didn't get through. ${Object.hasOwn(WHY, alerts.why ?? '') ? `${WHY[alerts.why]} ` : ''}Nothing is lost: the next one says everything.` : `Alerts go out by email.${Number.isSafeInteger(mailed) ? ` The last one got through at ${clock(mailed)}.` : ''}`) : OFF,
    ...(lines?.length ? [...(kinds(lines).every(isOurs) ? [] : [THEIRS]), ...kinds(lines).map(entry)] : []),
  ].join('\n\n')}\n`;
}
