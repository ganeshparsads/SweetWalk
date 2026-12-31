// The till: a real order at a shop that sells through Square, paid by the person themselves on Square's own page. So no card ever comes near us, and nothing is bought until Square itself says that it's paid.
// It has the shop's key, so it sits beside the order book and never in the container (desk.mjs). What it asks for comes from an entry in the book, which means from a yes that was signed on a phone, and from nobody's word.
// Whatever it's about to ask is written down first, and what came of it right after. So it can stop anywhere, and whoever takes it up again finds the same order: every request that makes something carries a key made from the yes.
// The fields are the ones in Square's reference for VERSION. test/square.mjs is that reference as a program, with the page's name at each rule.
import { createHmac } from 'node:crypto';
import { keyFor } from '../agent/sealed.mjs';
import { CART, cartShown, createCarts } from './carts.mjs';
import { isCheckout } from './sellers.mjs';

const MINUTE = 60_000, QUIET = 6, ON = 'on', REST = 'rest', LATER = 'later';
export const VERSION = '2026-12-16', TILLS = 'detour runner 1 tills';
/** The most one order may cost, whatever the book says, how long somebody has to pay, and how often Square is looked at while a phone keeps asking. */
export const MOST = 2500, WAITS = 10 * MINUTE, EVERY = 2000;
/** Test money and real money each have a place of their own at Square, and pages of their own. Both are fixed here, so a key can't go to the other one's. */
export const SQUARE = { test: { at: 'https://connect.squareupsandbox.com', pages: 'sandbox.square.link' }, live: { at: 'https://connect.squareup.com', pages: 'square.link' } };
/** Square's own card for trying things out (devtools/sandbox/payments). It's a word that means something in the test system and nothing anywhere else. An order that nobody tapped for is paid with it, because there's no page for anybody to be sent to.
 *  Real money has no such word, no such steps and no way to the address: at a real till somebody pays on Square's page, or nobody does. */
const CARD = 'cnon:card-nonce-ok', PAYMENTS = '/v2/payments', SANDBOX = 'connect.squareupsandbox.com';
/** Whether an entry is paid that way: only with test money, and only under a yes in advance. */
const byCard = e => e.till === 'test' && Boolean(e.under);
/** The shops with a till of ours, by the address of their website. It's a made-up one, so that a whole trip can be walked with the real Square behind it. At real restaurants Square lets us make a cart without a key, and tells us less (carts.mjs). */
export const SHOPS = new Set(['luckyfold.example']);

/** Where the page to pay on may be, and nowhere else. */
export function isPage(link, till) {
  if (typeof link !== 'string' || link.length > 200 || !URL.canParse(link)) return false;
  const { protocol, host, username, password, pathname } = new URL(link); return protocol === 'https:' && host === SQUARE[till]?.pages && !username && !password && pathname.length > 1 && !/[\s\\]/.test(link);
}
const usd = amount => ({ amount, currency: 'USD' }), is = (m, cents) => m?.amount === cents && m.currency === 'USD', none = m => m === undefined || m === null || m.amount === 0, iso = at => `${new Date(at).toISOString().slice(0, 19)}Z`;
/** A yes has one price for all of it. So several things are one line, and the same thing several times is that many of it. */
function lines({ items, cents }) { const n = new Set(items).size === 1 && cents % items.length === 0 ? items.length : 1; return [{ name: n > 1 ? items[0] : items.join(', '), quantity: String(n), base_price_money: usd(cents / n) }]; }
/** Whether what Square made is what was asked for: these things, at this place, for this much, and nothing on top. */
function fits(order, e, { place, order_id }) {
  const asked = lines(e), made = order?.line_items; if (order?.id !== order_id || order.location_id !== place || made?.length !== asked.length) return false;
  return is(order.total_money, e.cents) && ['tax', 'tip', 'discount', 'service_charge'].every(what => none(order[`total_${what}_money`])) && made.every((l, i) => l.name === asked[i].name && l.quantity === asked[i].quantity) && made.reduce((n, l) => n + (l.total_money?.currency === 'USD' ? l.total_money.amount : NaN), 0) === e.cents;
}

/** `keys` are the shop's, for test money and for real money. Real money also takes `live`, which is a switch of its own. `counter` knows the real restaurants and has a switch of its own, too (counter.mjs). `book` is the order book beside it, `key` makes what names a sale at Square, and `tell` hears what the owner should know. */
export function createTill({ storage, book, key, tell = () => {}, now = Date.now, keys = {}, live = false, counter = null, send = (url, init) => fetch(url, init), patience = { answer: 4000, square: 10_000 } }) {
  const all = (q, ...v) => storage.sql.exec(q, ...v).toArray(), one = (q, ...v) => all(q, ...v)[0], turns = new Map(), looked = new Map(); let secret;
  // `why` is empty while all is well. Otherwise it's what it's being closed for, and afterwards what it was closed for.
  all("CREATE TABLE IF NOT EXISTS sales (yes TEXT PRIMARY KEY, number TEXT NOT NULL, place TEXT NOT NULL DEFAULT '', link_id TEXT NOT NULL DEFAULT '', link TEXT NOT NULL DEFAULT '', order_id TEXT NOT NULL DEFAULT '', payment TEXT NOT NULL DEFAULT '', refund TEXT NOT NULL DEFAULT '', told INTEGER NOT NULL DEFAULT 0, why TEXT NOT NULL DEFAULT '', until INTEGER NOT NULL, next INTEGER NOT NULL, tries INTEGER NOT NULL DEFAULT 0) STRICT");
  /** What a sale is called at Square. The same yes always gives the same, and without our key nobody can tell whose it was. */
  const tag = (what, yes) => createHmac('sha256', secret ??= keyFor(TILLS, key)).update(`${what} ${yes}`).digest('base64url');
  const write = (yes, change) => { if (Object.keys(change).length) all(`UPDATE sales SET ${Object.keys(change).map(k => `${k} = ?`).join(', ')} WHERE yes = ?`, ...Object.values(change), yes); };
  /** What's known of the sale an entry is for. It has until ten minutes after it was opened, and never longer than until they'd be there. */
  function sale(e) {
    const had = one('SELECT * FROM sales WHERE yes = ?', e.yes); if (had) return had;
    const until = Math.min(e.opened + WAITS, e.ready ? Date.parse(e.ready) : Infinity); all('INSERT INTO sales (yes, number, until, next) VALUES (?, ?, ?, ?)', e.yes, String(1000 + createHmac('sha256', tag('number', e.yes)).digest().readUInt32BE() % 9000), until, until); return sale(e);
  }
  const warn = (e, rule, said) => tell({ what: 'An order that is paid at Square', rule, who: e.purse, input: { shop: e.shop, cents: e.cents, ...(said && { said }) } });

  /** One request. `said` is what Square answered, and `no` that it surely did nothing. With neither, nobody can tell what came of it. `locked` is a no to our key, which says nothing about what went before. */
  async function ask(till, method, path, body) {
    const mine = till === 'live' && !live ? '' : keys[till]; if (!mine) return {};
    const to = SQUARE[till].at + path; if (method === 'POST' && path === PAYMENTS && new URL(to).host !== SANDBOX) throw new Error('Nothing here pays with real money');
    let r, said; try { r = await send(to, { method, redirect: 'manual', signal: AbortSignal.timeout(patience.square), headers: { authorization: `Bearer ${mine}`, 'square-version': VERSION, 'content-type': 'application/json' }, ...(body && { body: JSON.stringify(body) }) }); said = await r.json(); } catch { return {}; }
    if (r.status === 200) return said !== null && typeof said === 'object' ? { said } : {};
    const code = said?.errors?.[0]?.code; return r.status >= 400 && r.status < 500 && ![408, 429].includes(r.status) && /^[A-Z\d_]{1,60}$/.test(code ?? '') ? { no: code, locked: [401, 403].includes(r.status) } : {};
  }
  const at = (what, id) => `/v2/${what}/${encodeURIComponent(id)}`, LINKS = 'online-checkout/payment-links';
  /** How it stands at Square. `paid` is one payment that's completed, for this order, at this place, over exactly this much. `odd` is money that went in and isn't that. `busy` is somebody paying right now, `free` a closed order that nobody paid, and `open` one that still can be. */
  async function look(e, s) {
    const { said } = await ask(e.till, 'GET', at('orders', s.order_id)), order = said?.order, paid = []; if (order?.id !== s.order_id || order.location_id !== s.place) return {};
    for (const t of order.tenders ?? []) { const { said } = await ask(e.till, 'GET', at('payments', t.payment_id ?? t.id)); if (!said?.payment?.status) return {}; paid.push(said.payment); }
    const alive = paid.filter(p => !['CANCELED', 'FAILED'].includes(p.status)), [p] = alive, exact = alive.length === 1 && p.order_id === s.order_id && p.location_id === s.place && is(p.amount_money, e.cents) && is(p.total_money, e.cents) && none(p.tip_money);
    return { order, payment: p?.id, now: alive.some(p => p.status === 'COMPLETED') ? exact ? 'paid' : 'odd' : alive.length ? 'busy' : order.state === 'CANCELED' ? 'free' : 'open' };
  }
  /** The entry in the book and what's known of the sale change together, or not at all. */
  const settle = (e, state, change = {}) => { storage.transactionSync(() => { if (!book.settle({ yes: e.yes, trip: e.trip, state, ...(state === 'placed' && { id: e.yes, number: sale(e).number }) }, true).ok) throw new Error("The order book doesn't agree"); write(e.yes, change); }); return ON; };
  /** Why it's being closed is read again each time, because they may have called it off since. */
  const why = e => sale(e).why, over = (e, rule, said) => { if (rule) warn(e, rule, said); return settle(e, 'refused', { link: '', why: why(e) || 'no' }); };
  const paid = (e, payment) => settle(e, 'placed', { payment, link: '', why: why(e) === 'stop' ? 'stop' : '' }), odd = e => { warn(e, 'till-odd-payment'); return settle(e, 'unclear', { link: '' }); };
  const late = (e, s) => { if (!s.why && now() >= s.until) write(e.yes, { why: 'late' }); };

  /** What's next for an entry, by how it stands in the book. */
  const STEPS = {
    async placing(e, s) {
      if (!Number.isSafeInteger(e.cents) || e.cents < 1 || e.cents > MOST) return over(e, 'till-said-no', 'NOT_THAT_MUCH');
      late(e, s); if (byCard(e) && s.place) return payByCard(e, s); if (s.link_id) { if (why(e)) return close(e, s); settle(e, 'unpaid'); return REST; }
      // Without a place Square was never asked for anything, so there's nothing to close.
      if (!s.place) {
        if (why(e)) return over(e); const { said, no } = await ask(e.till, 'GET', '/v2/locations/main'), here = said?.location; if (no) return over(e, 'till-said-no', no); if (!here?.id) return LATER;
        if (here.status !== 'ACTIVE' || here.currency !== 'USD') return over(e, 'till-said-no', 'NOT_IN_DOLLARS'); write(e.yes, { place: here.id }); return ON;
      }
      // If an answer got lost before, this one is the same again. So a page nobody ever heard of is found, and closed when it's too late for it.
      const { said, no } = await ask(e.till, 'POST', `/v2/${LINKS}`, asked(e, s)), page = said?.payment_link; if (no) return over(e, 'till-said-no', no); if (!page?.id || !page.order_id) return LATER;
      const made = { link_id: page.id, order_id: page.order_id }, order = said.related_resources?.orders?.find(o => o.id === page.order_id) ?? (await ask(e.till, 'GET', at('orders', page.order_id))).said?.order; if (!order) return LATER;
      if (fits(order, e, { ...s, ...made }) && isPage(page.url, e.till)) write(e.yes, { ...made, link: new URL(page.url).href }); else { warn(e, 'till-not-that'); write(e.yes, { ...made, why: 'wrong' }); } return ON;
    },
    async unpaid(e, s) {
      late(e, s); if (why(e)) return close(e, s); const { now: is, payment } = await look(e, s);
      return is === 'paid' ? paid(e, payment) : is === 'odd' ? odd(e) : is === 'free' ? over(e) : is ? REST : LATER;   // a closed one is the shop's doing
    },
    /** Called off after it was paid. Square lets nobody cancel a paid order. The money goes back, and then the pickup is called off. Once it's ready it's too late. */
    async placed(e, s) {
      if (s.why !== 'stop') return REST; const { now: is, order } = await look(e, s); if (is !== 'paid') return LATER;
      if (order.state === 'COMPLETED' || order.fulfillments?.some(f => ['PREPARED', 'COMPLETED'].includes(f.state))) { write(e.yes, { why: 'kept' }); return REST; } return settle(e, 'cancelling');
    },
    async cancelling(e, s) {
      const { said, no, locked } = await ask(e.till, 'POST', '/v2/refunds', { idempotency_key: tag('back', e.yes), payment_id: s.payment, amount_money: usd(e.cents), reason: 'Called off' }), r = said?.refund; if (locked || !no && !r) return LATER;
      if (r && is(r.amount_money, e.cents) && ['PENDING', 'COMPLETED'].includes(r.status)) return settle(e, 'cancelled', { refund: r.id });
      if (r && !['REJECTED', 'FAILED'].includes(r.status)) return LATER;
      // It said no. Either the shop has given all of it back already, or it's still theirs.
      const { payment } = (await ask(e.till, 'GET', at('payments', s.payment))).said ?? {}; if (!payment) return LATER; if (is(payment.refunded_money, e.cents)) return settle(e, 'cancelled'); warn(e, 'till-not-back', no ?? r.status); return settle(e, 'placed', { why: 'kept' });
    },
    /** The shop hears that nobody's coming, so nobody makes it. And Square can still say no to sending the money back, days later. */
    async cancelled(e, s) {
      if (!s.told) {
        const { order } = await look(e, s), pickup = order?.fulfillments?.find(f => ['PROPOSED', 'RESERVED', 'PREPARED'].includes(f.state)); if (!order) return LATER;
        const { said } = pickup ? await ask(e.till, 'PUT', at('orders', s.order_id), { idempotency_key: tag(`pickup ${order.version}`, e.yes), order: { version: order.version, fulfillments: [{ uid: pickup.uid, state: 'CANCELED' }] } }) : { said: true }; if (!said) return LATER;   // the shop changed something in between, so it's read again first
        write(e.yes, { told: 1 }); return ON;
      }
      if (!s.refund) return REST; const { said } = await ask(e.till, 'GET', at('refunds', s.refund)), { status } = said?.refund ?? {}; if (!['COMPLETED', 'REJECTED', 'FAILED'].includes(status)) return LATER;
      if (status !== 'COMPLETED') { warn(e, 'till-not-back', status); write(e.yes, { why: 'owed' }); } write(e.yes, { refund: '' }); return REST;
    },
  };
  /** One that nobody tapped for, at the test till: the same order, for the same amount, paid with Square's test card. Every request goes to the test system by name, whatever the entry says.
   *  Square is looked at before each step, so a payment whose answer got lost is found, and it's only bought once Square itself calls that payment completed and says so of the order too. */
  async function payByCard(e, s) {
    const test = (method, path, body) => ask('test', method, path, body);
    if (!s.order_id) {
      const { said, no } = await test('POST', '/v2/orders', { idempotency_key: tag('order', e.yes), order: asked(e, s).order }), order = said?.order; if (no) return over(e, 'till-said-no', no); if (!order?.id) return LATER;
      if (!fits(order, e, { ...s, order_id: order.id })) { warn(e, 'till-not-that'); write(e.yes, { order_id: order.id, why: 'wrong' }); } else write(e.yes, { order_id: order.id }); return ON;
    }
    const { now: is, payment, order } = await look(e, s); if (is === 'odd' || is === 'paid' && why(e) === 'wrong') return odd(e); if (is === 'paid') return paid(e, payment); if (is === 'free') return over(e); if (is !== 'open') return LATER;
    if (why(e)) {   // "An order cannot be canceled if its fulfillments are not in a CANCELED state" (orders-api/fulfillments), so the pickup goes first
      const change = async (was, to) => was && (await test('PUT', at('orders', s.order_id), { idempotency_key: tag(`off ${was.version}`, e.yes), order: { version: was.version, ...to } })).said?.order, pickup = order.fulfillments?.find(f => f.state !== 'CANCELED');
      return (await change(pickup ? await change(order, { fulfillments: [{ uid: pickup.uid, state: 'CANCELED' }] }) : order, { state: 'CANCELED' }))?.state === 'CANCELED' ? over(e) : LATER;
    }
    const { no } = await test('POST', PAYMENTS, { source_id: CARD, idempotency_key: tag('card', e.yes), amount_money: usd(e.cents), order_id: s.order_id, location_id: s.place }); if (no) { warn(e, 'till-said-no', no); write(e.yes, { why: 'no' }); return ON; }
    const after = await look(e, s); return after.now === 'paid' ? paid(e, after.payment) : LATER;   // what the payment itself said isn't enough
  }
  const CARTS = counter ? createCarts({ counter, on: ON, rest: REST, later: LATER, write, settle, over, why, late }) : {};
  /** What Square is asked for: the things and the price of the entry, to be picked up when they'd be there. Nobody's name goes along. What the shop calls out is ours, with a number that means nothing to anybody else. */
  const asked = (e, { place, number }) => ({
    idempotency_key: tag('page', e.yes),
    order: {
      location_id: place, line_items: lines(e), pricing_options: { auto_apply_taxes: false, auto_apply_discounts: false },
      fulfillments: [{ type: 'PICKUP', state: 'PROPOSED', pickup_details: { schedule_type: 'SCHEDULED', pickup_at: e.ready || iso(e.opened + WAITS), prep_time_duration: `PT${Math.max(1, Math.ceil((Date.parse(e.ready || iso(e.opened + WAITS)) - e.opened) / MINUTE))}M`, recipient: { display_name: `Sweet Walk ${number}` } } }],
    },
    // Nothing that could change the amount, and nothing that takes days to be paid.
    checkout_options: { allow_tipping: false, ask_for_shipping_address: false, enable_coupon: false, enable_loyalty: false, accepted_payment_methods: { afterpay_clearpay: false, bank_account: false, cash_app_pay: false } },
  });
  /** Closes the page, and then looks once more: somebody may have paid in that very moment. */
  async function close(e, s) {
    const { said, no, locked } = await ask(e.till, 'DELETE', at(LINKS, s.link_id)); if (locked || !said && !no) return LATER; const { now: is, payment } = await look(e, s);
    return is === 'free' ? over(e) : is === 'odd' || is === 'paid' && why(e) === 'wrong' ? odd(e) : is === 'paid' ? paid(e, payment) : LATER;
  }

  /** Takes a sale as far as it goes right now. False when Square didn't say what it has to know. Then it's taken up again in 1, 2, 4 minutes, up to an hour, and after about an hour of it the owner hears. */
  async function go(yes) {
    for (;;) {
      const e = book.entry(yes); if (!e?.till) return true; const s = sale(e), r = await ((e.till === CART ? CARTS : STEPS)[e.state]?.(e, s) ?? REST); if (r === ON) { write(yes, { tries: 0 }); continue; }
      const open = ['placing', 'unpaid'].includes(e.state) && !why(e), again = now() + Math.min(60, 2 ** s.tries) * MINUTE; if (r === LATER && s.tries === QUIET && !(e.state === 'cancelled' && s.told)) warn(e, 'till-quiet'); write(yes, r === REST ? { tries: 0, next: open ? s.until : 0 } : { tries: s.tries + 1, next: open ? Math.min(again, Math.max(s.until, now() + 1000)) : again }); return r === REST;
    }
  }
  /** One thing at a time for each sale, however many ask. */
  const turn = yes => { const mine = (turns.get(yes) ?? Promise.resolve()).then(() => go(yes)).catch(() => false); turns.set(yes, mine); mine.then(() => { if (turns.get(yes) === mine) turns.delete(yes); }); return mine; };
  /** Whoever asks isn't kept waiting for a slow Square. The work goes on. */
  const soon = async work => { let timer; try { return await Promise.race([work, new Promise(ok => { timer = setTimeout(ok, patience.answer); })]); } finally { clearTimeout(timer); } };

  /** What it's called for the phone. Each is true by itself, and only `paid` and `kept` say that anything was bought. */
  function shown(e, sure) {
    const s = sale(e); if (e.till === CART) { const state = cartShown(e, s), open = state === 'unpaid' && isCheckout(s.link); if (open && !s.told) write(e.yes, { told: 1 }); return { state, cents: e.cents, ...(open && { until: iso(s.until), link: s.link }) }; }
    const state = {
      placing: s.why ? 'unsure' : 'asking', unpaid: s.why || !sure ? 'unsure' : 'unpaid', placed: { '': 'paid', kept: 'kept' }[s.why] ?? 'unsure', cancelling: 'unsure', unclear: 'unsure',
      cancelled: s.why === 'owed' ? 'owed' : 'back', refused: { late: 'late', stop: 'off' }[s.why] ?? 'refused',
    }[e.state];
    return { state, cents: e.cents, ...(byCard(e) && ['asking', 'paid'].includes(state) && { test: true }), ...(e.state === 'unpaid' && !s.why && isPage(s.link, e.till) && { until: iso(s.until), link: s.link }), ...(['paid', 'kept'].includes(state) && { number: s.number, ready: e.ready }) };
  }
  const due = () => one('SELECT min(next) AS next FROM sales WHERE next > 0').next ?? null;
  return {
    /** What kind of money a shop is paid with, or that it's a cart at a real restaurant, or nothing where there's no till, no key for it, or nobody has switched it on. */
    at: shop => SHOPS.has(shop) ? live && keys.live ? 'live' : keys.test ? 'test' : '' : counter?.takes(shop) ? CART : '',
    /** An entry was opened, so Square is asked for its page. All that whoever opened it gets to hear is a word. */
    async open(yes) { await soon(turn(yes)); const { state, id, number, ready } = this.seen(book.entry(yes)); return state === 'refused' ? { ok: false } : { ok: true, state, id, number, ready, pay: true }; },
    /** An entry the way the container gets to see it. It never hears of a page, and what isn't sure yet isn't sure. */
    seen({ till, ...e }) {
      if (!till) return e; const { why } = sale(e), busy = e.state === 'cancelling' || e.state === 'placed' && why === 'stop' || ['placing', 'unpaid'].includes(e.state) && why;
      return { ...e, id: e.yes, state: busy ? 'unclear' : e.state === 'placing' ? 'unpaid' : e.state, pay: true };
    },
    /** Their phone has called the trip off, and that's all it takes. */
    async stop(trip) {
      const { order: e } = book.trip(trip); if (!e?.till) return;
      if (['placing', 'unpaid', 'placed'].includes(e.state) && sale(e).why !== 'wrong') write(e.yes, { why: 'stop', next: now() + MINUTE }); await soon(turn(e.yes));
    },
    /** What a phone hears about paying for its own trip. While something is still open, Square is looked at first, and not again within two seconds. */
    async how(trip) {
      const { order: e } = book.trip(trip); if (!e?.till) return { trip, state: 'none', cents: 0 };
      const { why } = sale(e), last = looked.get(e.yes), open = ['placing', 'unpaid', 'cancelling'].includes(e.state) || e.state === 'placed' && why === 'stop'; if (!open) looked.delete(e.yes);
      if (open && !(last && now() - last.at < EVERY)) looked.set(e.yes, { at: now(), sure: soon(turn(e.yes)) }); const sure = !open || await looked.get(e.yes).sure;
      return { trip, ...shown(book.trip(trip).order, sure) };
    },
    due,
    /** What's due is taken up again, whether or not anybody asks: a page nobody paid on in time, and whatever Square didn't answer. A sale goes when its entry does. */
    async wake() {
      looked.clear(); all('DELETE FROM sales WHERE yes NOT IN (SELECT yes FROM entries)');
      await Promise.all(all('SELECT yes FROM sales WHERE next BETWEEN 1 AND ?', now()).map(({ yes }) => { write(yes, { next: now() + MINUTE }); return turn(yes); })); return due();
    },
  };
}
