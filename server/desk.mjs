// The one place that has the order book, the till and the log. Whoever wants something of them asks here, and everybody is taken for a stranger: the container at Cloudflare too, because it reads strangers' pages.
// The same code works in the object at Cloudflare, on your computer and in tests. It gets its storage, its clock and its way to send an email handed in.
import { MEANING, level } from '../gate/attempt.mjs';
import { createAlerts } from '../gate/alerts.mjs';
import { createJournal } from '../gate/journal.mjs';
import { monthly } from '../gate/report.mjs';
import { SHOP, board } from '../agent/practice.mjs';
import { createCoach } from '../agent/coach.mjs';
import { held, orderedAs } from '../agent/receipt.mjs';
import { FRESH, createPurse } from '../agent/sealed.mjs';
import { APP } from '../edge/page.mjs';
import { createEnder } from './apple.mjs';
import { WHY as SAYS, createBook } from './book.mjs';
import { WHY as NOT, createCalls } from './calls.mjs';
import { createKeeper } from './coach.mjs';
import { createPeople } from './people.mjs';
import { MAKERS, createChecker } from './signed.mjs';
import { createRoom } from './room.mjs';
import { SHOPS, createTill } from './till.mjs';
import { check, read, shopOf } from './yes.mjs';

const WHAT = { 'detour.weather.check': 'A look at the weather', 'detour.page.read': 'A page', 'detour.walk.start': 'Setting off', 'detour.yes.give': 'A yes', 'detour.permit.check': 'A yes in advance', 'detour.order.place': 'An order', 'detour.order.cancel': 'Calling off an order', 'detour.booking.hold': 'A table or a spot', 'detour.booking.cancel': 'Giving back a table or a spot', 'detour.cards.read': 'What places say about themselves', 'detour.call.place': 'A call', 'detour.call.end': 'Hanging up', sign: 'A line for a sign', link: 'A link for a phone', page: 'Something private on a page' };
/** Only the book, the till, the accounts, the shelf and the log themselves can say these. Anybody else who does is making something up. */
const OURS = new Set(['book-nothing-there', 'book-only-forward', 'book-not-now', 'till-only-square', 'till-said-no', 'till-not-that', 'till-odd-payment', 'till-not-back', 'till-quiet', 'source-silent', 'log-changed', 'account-not-signed', 'account-not-apple', 'account-not-them', 'account-not-code', 'account-mail-often', 'account-mail-full', 'account-mail-failed', 'account-too-many', 'account-no-keys', 'account-not-ended', 'call-not-signed', 'call-not-ours', 'call-odd-report', 'call-no-report', 'call-said-no', 'call-not-wiped', 'call-not-again', 'call-signed-in', 'month-nearly-over', 'month-used-up', 'yes-too-old', 'unknown-rule']);
/** How many of the month's calls one walk can take with everything on it: six pages, the weather each time it's looked at, an order, the look whether it may be made by itself, a table, and calling both off. Having them phoned in place of the order takes fewer. Whoever says that it was more is making it up. */
const ATMOST = 21;
/** Why nothing is ordered or held any more once the month's calls are used up. The phone has it in its own language, and the owner hears of it by the same rule's name. */
export const NO_ORDERS = 'Ordering is off until next month', NO_TABLES = 'Booking is off until next month';
const LONGEST = 8192, PAGE = 200, DAY = 864e5, plain = v => v !== null && typeof v === 'object' && !Array.isArray(v);

/** Everybody who can say who somebody is, as far as they're set up. Apple goes by the app's own name, and the others by a number they gave us. */
const makersFor = ({ storage, now, accounts: { send, google, facebook } }) => Object.fromEntries(Object.entries({ apple: APP, google, facebook }).filter(([name, app]) => send && typeof app === 'string' && (MAKERS[name].app?.test(app) ?? true)).map(([name, app]) => [name, { app, who: createChecker({ storage, maker: name, app, send, now }) }]));

/** `square` is what the till needs: the shop's keys, and whether real money is switched on (till.mjs). Without a key every shop is a made-up one. `counter` knows the real restaurants that sell through Square (counter.mjs), and without one there are none. `free` says that no call goes out to Swytchcode here, so practice uses none up (room.mjs).
 *  `help` asks the large model, and here that's only for the coach (coach.mjs). Without it the coach goes by its own rules.
 *  `retell` is what a call to a place needs (calls.mjs). Without all of it nobody is phoned.
 *  `accounts` is what signing in needs: `secret`, a key that neither an app nor the container has, and `send`, the way to Apple. Without them nobody can sign in, and nothing else is different (people.mjs). `google` and `facebook` are our numbers there, and what doesn't look like one is none. `mail` sends a code to an address (edge/letter.mjs). Each of them that's there is one more way in. With `sign`, a key of ours that Apple knows, it also ends at Apple when somebody deletes their account. */
export function createDesk({ storage, key, now = Date.now, send = null, square = {}, accounts = {}, counter = null, help = null, free = false, retell = {} }) {
  let purse; const purseOf = p => (purse ??= createPurse(key))(p), journal = createJournal({ storage, now }), alerts = createAlerts({ journal, send: send && (async said => { await send(said); get(() => room.went('mail')); }), now }), people = createPeople({ storage, now, purseOf, tell: alerts.note, forget: purse => coach.forget(purse), leaves: purses => book.revoke(purses), secret: accounts.secret, makers: makersFor({ storage, now, accounts }), mail: accounts.mail, end: accounts.send && createEnder({ now, send: accounts.send, sign: accounts.sign }), spent: purses => book.spent(purses) }),
    book = createBook({ storage, now, tell: alerts.note, purseOf, together: people.together, isIn: people.isIn, phoned: purses => calls.spent(purses), tillAt: shop => till.at(shop) }), till = createTill({ storage, book, key, now, tell: alerts.note, counter, ...square }), room = createRoom({ storage, now, free }), asking = new Map(), roomy = new Set(), begun = new Map(), walking = new Map(), coach = createKeeper({ storage, now, purseOf, together: people.together, think: createCoach(help) }),
    calls = createCalls({ storage, key, now, purseOf, together: people.together, isIn: people.isIn, ordered: trip => isOrdered(trip), used: book.spent, tell: alerts.note, retell, ...(retell.send && { send: retell.send }) });
  /** All the container can ask for. There's no way in here to read anybody else's entries, to change one or to see the log. */
  const WAYS = {
    // A shop with a till is asked right here, by the entry and not by whoever wanted it opened.
    open: asked => { if (asked.kind === 'order' && calls.holds(asked.trip)) return { ok: false, ...noted('r3-one-order', asked) }; const { till: money, ...entry } = book.open(asked); return money ? till.open(asked.yes) : entry; }, settle: asked => book.settle(asked),
    // What something costs at a real restaurant. That's on its menu for everybody to read, so it doesn't matter who asks.
    price: async asked => await counter?.price(asked) ?? {},
    // Only about a trip whose phone is asking right now. `as` is what the rules know whoever that is by. It says whose week an order counts in, and not why. `week` is what that week comes to so far.
    about: ({ trip }) => asking.has(trip) ? { ...seen(book.trip(trip)), ...as(book.who(trip)), ...(roomy.delete(trip) && { live: true }) } : notNow(),
    // What the rules have to know about a call, the call itself, and that it's over. Only while the phone that gave the yes is asking.
    ring: ({ trip }) => asking.has(trip) ? { ...calls.facts(trip), ...(calls.who(trip) && { as: people.as(calls.who(trip)) }) } : notNow(), call: asked => asking.has(asked.trip) ? calls.place(asked) : notNow(), hang: ({ trip }) => ({ ok: asking.has(trip) && calls.isOff(trip) }),
    // Whether the order that's waiting on this trip may go out by itself, and up to how much. Only about a trip whose phone is asking right now, and only when its yes names a yes in advance that counts at this moment. It has no answer about any other, and there's no way in here to give one. Whoever `claims` one that isn't so is in the log.
    permit({ trip, claims }) {
      const is = asking.has(trip) ? book.under(trip) : null, said = is && { under: is.under, up_to: is.up_to, purse: people.as(is.purse) }, isSo = said && (claims === undefined || Object.keys(said).every(k => claims?.[k] === said[k]));
      if (claims !== undefined && !isSo) alerts.note({ what: 'A yes in advance', who: book.who(trip), rule: 'r9-permit-in-force', input: { up_to: claims?.up_to } }); return isSo ? { ok: true, under: said.under, up_to: said.up_to } : { ok: false };
    },
    note({ tool, rules, trip, input }) {
      const what = typeof tool === 'string' && Object.hasOwn(WHAT, tool) ? WHAT[tool] : 'Something nobody listed', who = book.who(trip) ?? calls.who(trip);
      for (const rule of new Set((Array.isArray(rules) ? rules : [null]).slice(0, 8))) alerts.note({ what, who, rule: typeof rule === 'string' && Object.hasOwn(MEANING, rule) && !OURS.has(rule) ? rule : 'unknown-rule', input });
      return { ok: true };
    },
    // A call that went through on somebody's walk, so it's one of the month's. Only about a trip that a phone has asked about, and never more than one can take. Practice is counted before it begins.
    spent({ trip }) { const one = walking.get(trip); if (!one || one.calls >= ATMOST || get(() => room.kind(trip))) return { ok: false }; one.calls++; get(() => room.went('walks')); return { ok: true }; },
  };
  const notNow = () => { alerts.note({ what: 'A question to the order book', rule: 'book-not-now', input: {} }); return { ok: false }; }, noted = (rule, { trip, shop, items, cents }) => { alerts.note({ what: 'An order', rule, who: calls.who(trip), input: { shop, items, cents } }); return { rule, why: SAYS[rule] }; };
  /** What came of a trip, and which shops are paid on Square's page. The container has to know that, so it doesn't offer anything to an app that can't open one. */
  const seen = ({ order, book: table, yeses }) => { const plain = e => { if (!e) return e; const { till: money, ...rest } = e; return money ? till.seen(e) : rest; }; return { order: plain(order), book: plain(table), yeses, tills: [...SHOPS].filter(till.at) }; };
  const as = purse => purse && { as: people.as(purse), week: book.spent(people.together(purse)) };
  /** Practice goes to a shop on the made-up street, and nobody's real walk does. */
  const isPractice = ({ place }) => /\.example$/.test(shopOf(place)), told = (trip, state) => ({ trip, state, page: '', had: [], tried: [], live: false });
  const isOrdered = trip => { const { order } = book.trip(trip); return Boolean(order) && order.state !== 'refused'; };
  /** Whether something on that trip has been agreed to already. Whoever has said yes goes all the way, however little of the month is left. */
  const isAgreed = trip => { const { order, book: table, yeses } = book.trip(trip); return yeses.length > 0 || [order, table].some(e => e && e.state !== 'refused'); };
  const desk = {
    /** What a phone asks, while it's being answered. The book hears it first, just as it was sealed on the phone. A full disk keeps nobody from being answered: then the yes isn't in the book, and nothing is bought. */
    async handle(say, work) {
      try { book.hear(say); } catch {}
      if (say.do === 'stop') await till.stop(say.trip).catch(() => {});   // what's paid at Square is called off by the phone's own word, and the container only hears what came of it
      if (say.do === 'stop') await calls.hang(say.trip).catch(() => {});
      const { trip } = say; for (const [old, { at }] of walking) if (now() - at >= DAY) walking.delete(old); if (trip) walking.set(trip, { calls: 0, ...walking.get(trip), at: now() });
      asking.set(trip, (asking.get(trip) ?? 0) + 1); try { return await work(); } finally { const n = asking.get(trip) - 1; if (n) asking.set(trip, n); else asking.delete(trip); }
    },
    /** What a phone hears right away, before anybody is woken: that nobody can pay in practice now, that it's enough for today, or that the month's calls are used up. Null for everything else. For practice what can't be counted isn't there, and a real walk goes on then. */
    turnsAway(say, phone) {
      const { do: what, trip } = say; if (what === 'practice') return till.at(SHOP) !== 'test' ? board('closed') : get(() => room.walks(phone)) ? null : board('enough');
      if (what === 'trick') { if (!say.yes) return null; const { plays, live } = get(() => room.trick(trip, phone)) ?? {}; if (live) roomy.add(trip); return plays ? null : told(trip, 'enough'); }
      if (what === 'go' && !isPractice(say) && get(() => !room.begins() && !isAgreed(trip))) return paused(say, now());
      // Setting off and calling off are only counted. There's always room for them.
      if (what === 'off' || what === 'stop') get(() => room.step(say, phone)); return what !== 'go' || !isPractice(say) || get(() => room.step(say, phone)) ? null : { trip, state: 'back', errands: [], tips: [], order: { state: 'none', items: [], cents: 0 } };
    },
    /** Somebody plays a trick in a browser, at `address` (edge/try.mjs). They're counted by themselves, and `work` takes the ask to the runner without a word about who it is. Nobody is woken for a trick that never began.
     *  The runner forgets a trick after a while, and then the same ask would play it again without being counted. So it starts one for as long as a sealed ask is good, which is time enough to be sent again, and from then on it only asks how far that one is. */
    async visits(say, address, work) {
      const { trip, yes, purse } = say, at = now(), kind = get(() => room.kind(trip)); for (const [old, came] of begun) if (at - came >= FRESH) begun.delete(old);
      if (kind ? kind !== 'web' : !yes || !check(yes, { trip, shop: SHOP, purse, now: at }).ok) return told(trip, 'none');
      if (!kind) { const { plays, live } = get(() => room.trick(trip, room.visitor(address), 'web')) ?? {}; if (!plays) return told(trip, 'enough'); begun.set(trip, at); if (live) roomy.add(trip); }
      const ask = yes && !begun.has(trip) ? { v: say.v, do: say.do, trip } : say; return desk.handle(ask, () => work(ask));
    },
    /** Has a few places' websites read, as long as the month has calls for that. All of them are one call, and it's counted here and not by whoever reads them. */
    async reads(work) { if (get(() => room.begins()) === false) return { ok: false, limit: true }; const said = await work(); if (said?.ok === true) get(() => room.went('sites')); return said; },
    /** What the shelf has to say to whoever runs this (shelf.mjs). The container can't get in here. */
    note: alerts.note,
    /** What a phone hears about paying for its trip. The container never hears that it was asked. */
    pay: ({ trip }) => till.how(trip),
    /** What a phone says about a call to the place it's going to: that it's a yes to one, that it wants it over, or how it stands. What it hears comes from the book of calls and never from the container, which could say that something was ordered. Of what that says, only which rule said no counts. */
    async call(say, work) {
      const { trip } = say, start = say.do === 'call' && say.yes; if (!start && say.do !== 'hang') { const is = calls.how(say); return is.state === 'none' && asking.has(trip) && calls.asked(trip) ? { trip, state: 'calling' } : is; } if (!calls.on) return { trip, state: say.do === 'hang' ? 'none' : 'no' };
      if (!start) { await calls.hang(trip); return calls.how({ trip }); }
      calls.hear(say); const said = await desk.handle(say, work).catch(() => null), is = calls.how({ trip }); if (is.state === 'none') calls.drop(trip); return is.state !== 'none' ? is : { trip, state: 'no', ...(typeof said?.rule === 'string' && Object.hasOwn(NOT, said.rule) && { rule: said.rule }) };
    },
    /** A report from Retell. True when it was one. */
    report: (text, mark) => calls.report(text, mark),
    /** What a phone hears about its account. The container never hears that there are any. */
    me: said => people.ask(said),
    /** Which ways in there are here. */
    ways: () => people.ways(),
    /** What a phone says to its coach, and what it hears back. The container never hears of that either. */
    coach: said => coach.ask(said),
    /** What a phone says about ordering by itself, signed with its own key, and how that stands afterwards (permit.mjs). The container never hears of it: whoever has taken that over can't turn it on, and can't hear who has. */
    permit: said => book.permit(said),
    /** When the till or a call has something to do next, to the second. */
    due: () => { const all = [get(() => till.due()), get(() => calls.due())].filter(Boolean); return all.length ? Math.min(...all) : null; },
    /** One question from the container, as text, and the answer. Null is all that nonsense gets. */
    ask(way, text) {
      if (!Object.hasOwn(WAYS, way) || typeof text !== 'string' || text.length > LONGEST) return null;
      let asked; try { asked = JSON.parse(text); } catch { return null; } return plain(asked) ? WAYS[way](asked) : null;
    },
    /** What the owner gets to read: the log from a line on, and the week's totals. Whatever can't be read is missing, and the rest comes anyway. */
    read({ since = 0 }) {
      get(() => journal.count(level)); const from = Number.isSafeInteger(since) ? since : 0, gone = get(() => journal.gone()), lines = get(() => journal.since(from, PAGE)), mailed = get(() => journal.emails(now()).at(-1)?.at);
      return { v: 1, lines, gone, more: lines?.length === PAGE, week: get(() => book.week()), month: free ? null : get(() => room.month()), alerts: alerts.how(), ...(mailed && { mailed }) };
    },
    /** The owner tries whether an email from here arrives (gate/alerts.mjs). */
    tries: alerts.tries,
    /** What has had its time goes, and an alert that's due goes out. It says when there's something to do again, or null. */
    async wake() {
      for (const { rule, month } of get(() => room.passed()) ?? []) alerts.note({ what: "This month's calls at Swytchcode", rule, input: monthly(month) });
      const next = [get(() => book.tidy()), get(() => room.tidy()), get(() => people.tidy()), get(() => coach.tidy()), await till.wake().catch(() => null), await calls.wake().catch(() => null), await alerts.wake().catch(() => null)].filter(n => n !== null); return next.length ? Math.min(...next) : null;
    },
  };
  return desk;
}
/** What a phone hears when the month's calls are used up: what it asked for, and why not, the way the runner says it. What the yes says is only read here and handed back to whoever sent it. */
function paused({ trip, yes }, at) {
  const { to, items, cents, what, starts, party, under } = (yes && read(yes.say)) || {}, line = (did, why) => [{ at: `${new Date(at).toISOString().slice(0, 19)}Z`, did, ok: false, rule: 'month-used-up', why }], none = { state: 'none', items: [], cents: 0 }, back = { trip, state: 'back', tips: [] };
  if (to === 'order') return { ...back, errands: line(orderedAs({ items, cents, alone: Boolean(under) }), NO_ORDERS), order: { state: 'refused', items, cents } };
  return to === 'book' ? { ...back, errands: line(`Hold ${held({ what, party })}`, NO_TABLES), order: none, booking: { state: 'refused', what, starts, party, times: [] } } : { ...back, errands: line('Ask Swytchcode', NO_ORDERS), order: none };
}
/** One thing that's broken isn't everything. */
const get = work => { try { return work(); } catch { return null; } };
