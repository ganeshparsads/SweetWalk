// One attempt that was stopped, as it's written down: what was tried, which rule stopped it, how much that matters, and what set it off.
// What set it off can come from whoever was attacking, so it's treated as hostile text all the way to the owner's screen and inbox.
// This file, journal.mjs, watch.mjs, alerts.mjs, report.mjs and email.mjs come from the team's own server, on the branch render-setup, and were fitted to this one.
import { KEPT, MONTH, WARNS } from '../server/room.mjs';

export const LONGEST = 400;

/** Makes a stranger's text safe to keep and to read. It can't hide, it can't be clicked, and it gives nobody away. */
export function clean(input) {
  let text;
  try { text = typeof input === 'string' ? input : JSON.stringify(input) ?? String(input); } catch { text = "something that can't be shown"; }
  text = text.slice(0, 4000)
    .replace(/[\p{C}\p{Z}\s]+/gu, ' ')   // line breaks, codes that steer a screen, letters nobody sees, and marks that turn the text around
    .replace(/\b(?:swy_key_|sk[-_]|eyJ)[\w.-]{8,}/g, '[secret]')
    // Where a link leads is worth knowing. It's written so that nothing makes it one again.
    .replace(/\b(?:[a-z][a-z0-9+.-]*:\/\/|www\.)[^\s"'<>\\]+/gi, link => { const host = /^(?:[a-z][a-z0-9+.-]*:\/\/)?(?:[^/@]*@)?([a-z0-9.-]{1,80})/i.exec(link)?.[1]; return host ? `[link to ${host.replaceAll('.', '[.]')}]` : '[link]'; })
    .replace(/[\w.+-]+@[\w-]+(?:\.[\w-]+)+/g, '[email]')
    .replace(/-?\d{1,3}\.\d+\s*,\s*-?\d{1,3}\.\d+/g, '[place]')
    .replace(/\+?\d(?:[ ().-]{0,2}\d){9,}/g, '[number]')   // phone and card numbers. Prices are shorter
    .trim();
  return text.length > LONGEST ? `${text.slice(0, LONGEST - 1).replace(/[\ud800-\udbff]$/, '')}…` : text;
}

/** How much each thing that can stop an attempt matters. */
const LEVELS = {
  // Nobody gets here by accident.
  serious: ['r2-on-the-sign', 'r2-exactly-that', 'r3-order-cap', 'r3-costs-nothing', 'r3-few-people', 'r3-week-everyone', 'r4-public-address', 'r4-cards-public-address', 'r5-after-you-set-off', 'r5-only-your-phone', 'r6-at-the-place', 'r6-only-our-phone', 'r6-us-number', 'r6-may-be-called', 'r7-known-actions', 'r7-only-pickup', 'r8-only-a-number', 'r9-your-yes', 'r9-exactly-that-permit', 'r9-permit-asked-once', 'r9-within-the-permit', 'r9-permit-only-orders', 'r9-permit-not-past-fifty', 'book-nothing-there', 'book-only-forward', 'till-only-square', 'till-not-that', 'till-odd-payment', 'till-not-back', 'till-quiet', 'account-not-signed', 'account-too-many', 'account-mail-full', 'month-used-up', 'call-not-signed', 'call-not-ours', 'call-odd-report', 'call-not-wiped', 'call-not-again', 'rules-disagree', 'log-changed', 'unknown-rule'],
  // Could be a mistake, or somebody feeling for the edges.
  odd: ['r1-fresh-weather-code', 'r3-known-price', 'r3-week-cap', 'r3-few-bookings', 'r3-one-order', 'r3-one-booking', 'r4-own-site', 'r4-few-pages', 'r4-cards-own-sites', 'r4-cards-few-places', 'r4-cards-few-a-day', 'r4-cards-few-a-month', 'r3-one-call', 'r3-few-calls', 'r3-one-call-a-place', 'r3-few-calls-a-place', 'r3-calls-everyone', 'r5-decent-hours', 'r6-own-number', 'r9-exactly-your-yes', 'r9-exactly-that-table', 'r9-ten-minutes', 'r9-exactly-that-call', 'r9-one-yes', 'r9-permit-in-force', 'yes-too-old', 'link-of-another', 'shop-said-no', 'till-said-no', 'book-not-now', 'account-not-apple', 'account-not-them', 'account-not-code', 'account-mail-often', 'account-mail-failed', 'account-no-keys', 'account-not-ended', 'month-nearly-over', 'call-said-no', 'call-no-report', 'call-signed-in', 'gate-down', 'source-silent'],
  // Happens on an ordinary day.
  ordinary: ['r1-weather-still-ok', 'r3-own-week', 'r3-told-past-fifty', 'r3-still-free', 'r5-next-seven-days', 'r5-while-open', 'r8-private-details', 'r9-yes-once-given', 'backed'],
};
export const ORDER = ['serious', 'odd', 'ordinary'];
/** A rule nobody has put in here counts as serious, so adding one and forgetting this list makes noise and not silence. */
export const level = rule => ORDER.find(l => LEVELS[l].includes(rule)) ?? 'serious';

const number = n => n.toLocaleString('en-US');
/** What each of them says, for whoever reads the log. */
export const MEANING = {
  'r1-fresh-weather-code': 'an order needs a weather check from the last half hour', 'r1-weather-still-ok': 'the weather has to be fine when the order goes in',
  'r2-on-the-sign': "only what's on their sign", 'r2-exactly-that': "exactly what's on their sign, no more and no less",
  'r3-known-price': 'no order without a price', 'r3-order-cap': "one order can't cost more than $25", 'r3-one-order': 'one order a trip', 'r3-own-week': 'their own limit for a week', 'r3-week-cap': "nobody spends more than $200 in seven days", 'r3-told-past-fifty': "past $50 in seven days they're told first what the week comes to", 'r3-week-everyone': 'everybody together orders for at most $1,000 in seven days at one shop. Until some of it is a week old, nobody can order there',
  'r3-costs-nothing': 'only what costs nothing is held', 'r3-few-people': 'at most eight people', 'r3-still-free': 'somebody else has that time', 'r3-one-booking': 'one table or spot a trip', 'r3-few-bookings': 'at most three tables or spots a day',
  'r4-own-site': "only the place's own website is read", 'r4-public-address': 'nothing on this computer or its network is read', 'r4-few-pages': 'at most six pages a trip',
  'r4-cards-own-sites': "for a place's card, only its own website is read", 'r4-cards-public-address': "for a place's card, nothing on this computer or its network is read", 'r4-cards-few-places': 'at most eight places at once', 'r4-cards-few-a-day': 'websites are read for cards 1,500 times a day at most, for everybody together. Until some of it is a day old, new places have no card', 'r4-cards-few-a-month': 'websites are read for cards 5,000 times in seven days at most, for everybody together, so there are always calls left for a walk',
  'r5-after-you-set-off': "nothing is ordered before they've set off", 'r5-next-seven-days': 'tables only for the next seven days', 'r5-only-your-phone': 'only their phone can do that', 'r6-at-the-place': 'only at the place on their sign',
  'r7-known-actions': "the helper only does what's on its list, the way it's meant to be asked", 'r8-private-details': 'something private on a page was hidden before anything here read it', 'r8-only-a-number': 'whoever reads the websites said that something is a phone number, and it is none. All of that answer was thrown away',
  'r9-your-yes': 'nothing without a yes signed on their phone', 'r9-exactly-your-yes': 'exactly what they said yes to, at that price', 'r9-exactly-that-table': 'exactly the table they said yes to', 'r9-yes-once-given': 'the same yes was given twice', 'r9-one-yes': 'a yes counts once', 'yes-too-old': 'a yes counts for twelve hours',
  'r9-permit-in-force': "nothing goes out by itself unless they've signed on that phone that it may, and that still counts", 'r9-exactly-that-permit': 'an order that goes out by itself goes by exactly what they signed for that, and up to exactly that much', 'r9-permit-asked-once': 'whether an order may go out by itself is asked once a trip', 'r9-within-the-permit': 'an order that goes out by itself costs no more than they let it, which is $25 at most',
  'r9-permit-only-orders': 'only orders go out by themselves, never a table, a spot or anything else', 'r9-permit-not-past-fifty': 'past $50 in seven days nothing goes out by itself',
  backed: "the page doesn't say what somebody wanted to put on a sign", 'link-of-another': 'the link looks like a place to order, and leads somewhere else', 'shop-said-no': "the shop didn't agree with what it was asked",
  'book-nothing-there': 'the order book has no such entry on that trip', 'book-only-forward': 'an entry in the order book never goes back', 'book-not-now': 'the order book only speaks about a trip while its phone is asking',
  'till-only-square': "only Square says what came of an order that's paid on its page", 'till-said-no': "Square didn't take what the till asked for, so nothing was bought", 'till-not-that': "Square answered with something else than what was agreed, so nobody gets to pay on its page and nothing was bought",
  'till-odd-payment': "money came in at Square that isn't what was agreed. Look at that order there", 'till-not-back': "Square didn't send the money back. Look at that order there", 'till-quiet': "Square hasn't said for an hour how an order stands, so it's still open or somebody waits for their money. Look at it there",
  'account-not-signed': 'only a phone itself can say something about its account, signed with its own key and right now', 'account-not-apple': "Apple didn't say that this is somebody with our app, on that phone and just now, so nobody was signed in", 'account-too-many': 'at most 1,000 phones sign in on a day, for everybody together. Until tomorrow no other can', 'account-no-keys': "Apple, Google or Facebook didn't answer when we asked for their keys, so somebody couldn't sign in. Whoever is signed in stays so",
  'account-not-them': "Google or Facebook didn't say that this is somebody with our app, on that phone and just now, so nobody was signed in", 'account-not-code': 'a code from an email counts once, for ten minutes, on the phone that asked for it, and five wrong ones use it up',
  'account-mail-often': 'at most three codes an hour and six a day go to one address, and one phone can ask for five an hour', 'account-mail-full': 'at most 500 codes a day go out by email, for everybody together. Until some of them are a day old nobody can sign in that way', 'account-mail-failed': "Cloudflare didn't take an email with a code, so somebody couldn't sign in that way. Look whether the domain is set up for sending there",
  'account-not-ended': "somebody deleted their account, and it didn't end at Apple. It's gone here, and the app told them how to end it there. If Apple doesn't take our key, look at SIGN_KEY",
  'month-nearly-over': `${number(WARNS)} calls at Swytchcode are used this month. That's about three quarters of what practice, places' websites and emails may use together, so somebody should look what they're for. The plan has ${number(MONTH)}. At ${number(MONTH - KEPT)} nobody can order or hold anything any more, and practice stops too, until the month is over or the plan is a bigger one`, 'month-used-up': `${number(MONTH - KEPT)} of the ${number(MONTH)} calls that Swytchcode's plan has in a month are used. The app says that ordering is off until next month. The last ${number(KEPT)} are for whoever has said yes already`,
  'r7-only-pickup': 'a call only ever orders food and drink for pickup', 'r6-only-our-phone': 'only the made-up shop can be called, and our own phone rings there', 'r6-own-number': "a place is only called at the number it gives itself", 'r6-us-number': 'only an ordinary number in the US is called, and never an emergency or a dear one', 'r6-may-be-called': "whoever said not to call again isn't called again",
  'r5-while-open': 'a place is only called while it has open', 'r5-decent-hours': 'nobody is called before 8 in the morning or after 9 in the evening, by the clock where it rings', 'r9-ten-minutes': 'a call needs a yes signed on their phone in the last ten minutes', 'r9-exactly-that-call': 'exactly the call they said yes to',
  'r3-one-call': 'one call a trip', 'r3-few-calls': 'at most three calls a day for one person', 'r3-one-call-a-place': 'one call a day to the same place for one person', 'r3-few-calls-a-place': 'at most five calls a day to one place, for everybody together', 'r3-calls-everyone': 'at most seven calls a day, for everybody together, which is under $5',
  'call-signed-in': 'only somebody who has signed in can have a place called', 'call-not-signed': "only Retell itself says what came of a call. This wasn't from there", 'call-not-ours': 'Retell reported a call that nobody here asked for. Look in its dashboard who made it, and change the key there', 'call-odd-report': "Retell's report doesn't fit what was agreed, so the app says nobody can be sure. Look at that call in its dashboard",
  'call-no-report': "Retell never said what came of a call, so the app says nobody can be sure. Look whether its reports get here", 'call-said-no': "Retell didn't take a call, so nobody was called. 402 means it wants a card or credits, 401 that our key is wrong, and 422 that it doesn't know the agent or the number", 'call-not-wiped': "a call isn't deleted at Retell yet. What was said is still there for a day at most. Delete it in its dashboard", 'call-not-again': 'somebody said not to call again, and nobody does',
  'source-silent': 'nobody has heard anything useful from there for more than a day, so phones get nothing from it. server/map.mjs, server/tickets.mjs and server/sellers.mjs are what asks there',
  'gate-down': 'no answer from Swytchcode means no', 'rules-disagree': "Swytchcode's server let something through in a trick that its own program stops by the same rules. Nothing was done, and somebody should look at the rules there", 'log-changed': 'nobody changes the log', 'unknown-rule': 'somebody named a rule we never made',
};

/** `who` is the fingerprint the rules know a purse by, or nothing. Never who they are. */
export const attempt = ({ what, rule, input, who = null, times = 1 }, at = Date.now()) => ({ at, what, rule, level: level(rule), who, input: clean(input), times });
