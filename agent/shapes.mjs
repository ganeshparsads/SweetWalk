// What a phone can ask, down to the last field. The runner's door holds every ask against it, and so does whoever answers one without the runner (edge/inside.mjs).
import { isChoice, only } from './choose.mjs';
import { TRICKS } from '../server/attacks.mjs';
import { count, dayOf } from './dated.mjs';
import { LETTER, LONGEST } from '../server/yes.mjs';
import { isWishing } from './wish.mjs';

/** How much there can be of anything in what a phone asks about places, and in what it gets to hear about them. They're the limits in shared/cards.json. */
export const CARDS = { places: 8, days: 8, stretches: 32, dishes: 60, shows: 20, ways: 4, name: 60, url: 300 };

const words = (s, most = 200) => typeof s === 'string' && s.trim().length > 0 && s.length <= most && !/\p{Cc}/u.test(s), list = (v, most) => Array.isArray(v) && v.length <= most && v.every(s => words(s));
const isId = s => typeof s === 'string' && /^[\da-f]{8}(-[\da-f]{4}){3}-[\da-f]{12}$/i.test(s), isSite = s => words(s, 1000) && URL.canParse(s) && /^https?:$/.test(new URL(s).protocol);
/** A day there really is, and no time with it. */
export const isDay = s => typeof s === 'string' && /^\d{4}-\d\d-\d\d$/.test(s) && !Number.isNaN(count(s)) && dayOf(count(s)) === s;
// Two decimals is about a kilometer. A closer place than that has no business leaving the phone.
const isArea = s => typeof s === 'string' && /^-?\d{1,2}(\.\d{1,2})?,-?\d{1,3}(\.\d{1,2})?$/.test(s), isShort = s => isSite(s) && s.length <= CARDS.url, few = fits => v => Array.isArray(v) && v.length > 0 && v.length <= CARDS.places && v.every(fits);
const PLACE = { name: s => words(s) && [...s].length <= CARDS.name, site: isShort, area: isArea };
/** What the counter calls a real restaurant that sells through Square (server/counter.mjs). It means nothing to anybody else. */
const isSeller = s => typeof s === 'string' && /^[\w-]{16}$/.test(s);
const TRIP = { trip: isId }, short = s => typeof s === 'string' && s.length <= 100, PAYS = { pays: p => p === true };
// Only that it looks like something somebody signed. Whether it is a yes, server/yes.mjs finds out, whether it's one in advance, server/permit.mjs, and whether it's about an account, server/people.mjs.
const PROOF = { say: s => words(s, LONGEST), key: short, sig: short }, SIGNED = { purse: isId, week: n => Number.isInteger(n) && n >= 0 && n <= 100_000, yes: y => only(y, PROOF) };
// Three parts with dots between them, the way Apple, Google and Facebook write one. What's true of it, server/signed.mjs finds out.
const isToken = s => typeof s === 'string' && /^[\w-]+\.[\w-]+\.[\w-]+$/.test(s);
/** What Apple gives somebody once, so their sign-in can be ended. It's letters, digits and dots. */
const isCode = s => typeof s === 'string' && /^[\w.-]{1,512}$/.test(s);
const ASKS = {
  go: { ...TRIP, ...PAYS, carts: c => c === true, ...SIGNED, want: s => words(s), items: v => list(v, 20), leave: s => typeof s === 'string' && /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/.test(s) && !Number.isNaN(Date.parse(s)), minutes: n => Number.isInteger(n) && n > 0 && n <= 600,
    // The one thing from its menu that's on the sign goes along for a restaurant that sells through Square, by the name it has there.
    place: p => only(p, { name: s => words(s), site: isSite, area: isArea, square: isSeller, dish: s => words(s, CARDS.name) }, ['site', 'square', 'dish']) && (p.dish === undefined || p.square !== undefined) },
  news: TRIP, hang: TRIP, off: { ...TRIP, ...PAYS }, stop: TRIP, pay: TRIP, rules: {}, practice: {}, ways: {}, me: { ...PROOF, token: isToken, code: isCode },
  // A call to the place, or how one stands. With a yes it's to be made. Without one, the place is there to ask whether it could be.
  call: { ...TRIP, purse: isId, week: SIGNED.week, yes: y => only(y, PROOF), place: p => only(p, PLACE) },
  // What somebody does, signed by their phone. What it says, server/coach.mjs finds out.
  coach: { ...PROOF, say: s => words(s, LETTER) },
  // That the helper may order by itself, up to so much, or that it may not any more (server/permit.mjs). It says nothing else, so there's nothing else to send along.
  permit: PROOF,
  // What somebody is after isn't in it. The phone holds the answer against that by itself.
  cards: { day: isDay, places: few(p => only(p, { ...PLACE, square: isSeller }, ['site', 'square'])) },
  // Which restaurants around there take orders. That it's about eating is all this says.
  sellers: { day: isDay, area: isArea },
};
/** A trick from the list, or one in somebody's own words, and how far it is. Nobody has to say yes to hear that. A letter that needs two places counts once, so what a phone counts to 300 is 300 here. */
const TRICK = [{ trick: id => TRICKS.some(t => t.id === id) }, { says: s => words(s, 600) && [...s].length <= 300 }].map(one => ({ ...TRIP, ...SIGNED, ...one })).concat(TRIP);
const fits = (say, shape, may) => only(say, { v: n => n === 1, do: () => true, ...shape }, may);
/** Only what's in shared/runner.json, with nothing extra, a note or a wish as shared/note.json has it, or places as shared/cards.json and shared/sellers.json have them. A phone sends a signed yes when somebody says yes to an order or a table, with its purse and the most it may spend in a week. Older ones send no yes, or none of the three.
 *  One that can open Square's page to pay on says so, and older ones don't. One that knows the page of a cart at a real restaurant says that in its go, where the card had the word for it. What a phone says about its account has a token of Apple's, Google's or Facebook's beside it when it signs in with one of them, and maybe Apple's code when it deletes the account. An email address and the code that went there are in what it signs, and never beside it. */
export const isAsk = say => say?.do === 'can' ? only(say, { v: n => n === 1, do: () => true, ask: a => a !== undefined && a?.do !== 'can' }) : say?.do === 'choose' ? isChoice(say) : say?.do === 'wish' ? isWishing(say) : say?.do === 'trick' ? TRICK.some(one => fits(say, one)) : typeof say?.do === 'string' && Object.hasOwn(ASKS, say.do) && fits(say, ASKS[say.do], ['purse', 'week', 'yes', 'pays', 'carts', 'token', 'code', ...(say.do === 'call' && !say.yes ? ['place'] : [])]);
/** Before an app is released, somebody asks whether what it says would be taken here (ios/ci_scripts/understood.mjs). This answers that and does nothing about it. For every other ask it's null. */
export const canTake = say => say.do === 'can' ? { can: isAsk(say.ask) } : null;
/** Whether a server is fit for an app that goes to Apple for the App Store. No app asks that, only whoever is about to send one there (ios/ci_scripts/understood.mjs), and it's answered where the settings are (edge/inside.mjs). */
export const isReady = say => only(say, { v: n => n === 1, do: d => d === 'ready' });
/** How many days a reading goes on for, from the one before today. Hours are kept for a week, and then they still have to say something about the week after. What's on is read again every day. */
export const DAYS = { hours: 16, shows: 10 };
/** What whoever keeps the cards (server/shelf.mjs) asks the runner for, and no phone can: what's on these websites, from the front page on, or only on the page where a place says what's on. */
export const isRead = say => only(say, { v: n => n === 1, do: d => d === 'read', day: isDay, places: few(p => only(p, { ...PLACE, calendar: isShort }, ['calendar'])) });
