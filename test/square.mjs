// A stand-in for Square on this computer, as far as the till needs it. Nothing is sent anywhere, and no key is needed. It's made from Square's own documentation for version 2026-12-16, and each rule names the page it's from.
// It refuses what Square would refuse. Where the pages don't say, it's the stricter of the two, and says "ours". Only the real test Square can tell whether that's right: node edge/till.mjs --try
import { randomBytes } from 'node:crypto';

/** Keys that nobody has. The documentation shows no way to tell a test key from a real one by looking at it. */
export const TEST = 'pretend-square-test-key', LIVE = 'pretend-square-live-key', PLACE = 'LPRETENDPLACE';
const HOSTS = { 'connect.squareupsandbox.com': 'test', 'connect.squareup.com': 'live' }, PAGES = { test: 'https://sandbox.square.link/u/', live: 'https://square.link/u/' };   // devtools/sandbox/overview, and the examples of create-payment-link
/** What each status of a payment means is in payments-api/take-payments and the reference of GetPayment. */
export const STATUSES = ['APPROVED', 'PENDING', 'COMPLETED', 'CANCELED', 'FAILED'];
const usd = amount => ({ amount, currency: 'USD' }), plain = v => v !== null && typeof v === 'object' && !Array.isArray(v), id = n => randomBytes(n).toString('hex').toUpperCase(), copy = v => JSON.parse(JSON.stringify(v));
class No extends Error { constructor(status, code, field) { super(code); this.status = status; this.body = { errors: [{ category: status === 401 ? 'AUTHENTICATION_ERROR' : status === 429 ? 'RATE_LIMIT_ERROR' : 'INVALID_REQUEST_ERROR', code, detail: `Pretend: ${code}`, ...(field && { field }) }] }; } }   // build-basics/general-considerations/handling-errors
const need = (o, field, fits = v => v !== undefined, code = 'INVALID_VALUE') => { const v = field.split('.').reduce((x, k) => x?.[k], o); if (v === undefined || v === '') throw new No(400, 'MISSING_REQUIRED_PARAMETER', field); if (!fits(v)) throw new No(400, code, field); return v; };
/** Ours: a field the reference doesn't have is refused, so nothing is sent that nobody looked up. */
const only = (o, names, where) => { for (const k of Object.keys(o ?? {})) if (!names.split(' ').includes(k)) throw new No(400, 'BAD_REQUEST', `${where}${k}`); };
const text = most => v => typeof v === 'string' && v.length <= most, isMoney = v => plain(v) && Number.isInteger(v.amount) && v.amount >= 0 && v.currency === 'USD', isTime = v => typeof v === 'string' && !Number.isNaN(Date.parse(v));

/** `send` goes in the place of fetch. `on` may stand between: it gets what was asked and a way to do it, and answers in its place, late, or never. */
export function square({ now = Date.now, keys = { test: TEST, live: LIVE } } = {}) {
  const books = Object.fromEntries(['test', 'live'].map(m => [m, { orders: new Map(), links: new Map(), payments: new Map(), refunds: new Map(), done: new Map() }])), seen = [], time = () => new Date(now()).toISOString();
  const it = { seen, books, on: null, /** How a payment by card goes, when it isn't simply completed. */ card: undefined, /** What the shop's own settings would put on top, if it were let. */ tax: 85, place: { id: PLACE, name: 'Lucky Fold', status: 'ACTIVE', currency: 'USD', country: 'US', capabilities: ['CREDIT_CARD_PROCESSING'] } };
  const find = (map, key) => map.get(decodeURIComponent(key)) ?? (() => { throw new No(404, 'NOT_FOUND'); })(), changed = o => { o.version++; o.updated_at = time(); return o; };
  /** Same key and same body is the same answer again. The same key with another body is an error (build-basics/common-api-patterns/idempotency). Ours: also when the first one was refused, because the page doesn't say. */
  const once = (b, path, body, most, work) => { const key = need(body, 'idempotency_key', text(most), 'VALUE_TOO_LONG'), had = b.done.get(key), said = JSON.stringify([path, body]); if (had && had.said !== said) throw new No(400, 'IDEMPOTENCY_KEY_REUSED', 'idempotency_key'); if (had?.answer) return copy(had.answer); b.done.set(key, { said }); const answer = copy(work()); b.done.set(key, { said, answer }); return copy(answer); };

  /** checkout-api/square-order-checkout, orders-api/fulfillments */
  function order(asked, money) {
    only(asked, 'location_id line_items fulfillments pricing_options', 'order.'); if (need(asked, 'location_id') !== it.place.id) throw new No(400, 'INVALID_VALUE', 'order.location_id');
    if (!Array.isArray(asked.line_items) || !asked.line_items.length) throw new No(400, 'MISSING_REQUIRED_PARAMETER', 'order.line_items');
    const line_items = asked.line_items.map(l => { only(l, 'name quantity base_price_money', 'order.line_items.'); need(l, 'name', text(512)); need(l, 'quantity', q => typeof q === 'string' && /^[1-9]\d{0,11}$/.test(q)); need(l, 'base_price_money', isMoney); const all = usd(l.base_price_money.amount * +l.quantity); return { uid: id(11), name: l.name, quantity: l.quantity, item_type: 'ITEM', base_price_money: l.base_price_money, variation_total_price_money: all, gross_sales_money: all, total_tax_money: usd(0), total_discount_money: usd(0), total_money: all }; });
    const fulfillments = (asked.fulfillments ?? []).map(f => {
      only(f, 'type state pickup_details', 'order.fulfillments.'); need(f, 'type', t => t === 'PICKUP'); need(f, 'state', t => t === 'PROPOSED'); const p = need(f, 'pickup_details', plain); only(p, 'schedule_type pickup_at prep_time_duration recipient', 'pickup_details.'); only(p.recipient, 'display_name', 'recipient.');
      need(p, 'recipient.display_name', text(255)); need(p, 'schedule_type', t => t === 'SCHEDULED'); need(p, 'pickup_at', isTime); need(p, 'prep_time_duration', d => /^PT\d+M$/.test(d)); return { uid: id(11), ...f };   // "The pickup_at and recipient.display_name fields are the only pickup_details fields required"
    });
    // orders-api/apply-taxes-and-discounts: a shop can have taxes that go on by themselves
    const tax = asked.pricing_options?.auto_apply_taxes === false ? 0 : it.tax, total = line_items.reduce((n, l) => n + l.total_money.amount, 0) + tax;
    return { id: id(14), location_id: asked.location_id, source: { name: 'Pretend' }, line_items, fulfillments, created_at: time(), updated_at: time(), state: 'DRAFT', version: 1, total_money: usd(total), total_tax_money: usd(tax), total_discount_money: usd(0), total_tip_money: usd(0), total_service_charge_money: usd(0), ...(asked.pricing_options && { pricing_options: asked.pricing_options }), money };
  }
  const shown = ({ money, ...o }) => copy(o);
  /** A payment and what it does to its order. Paying opens a draft, and an order with a pickup stays open (checkout-api/common-pitfalls). */
  function pay(money, o, { status = 'COMPLETED', amount = o.total_money.amount, tip = 0, currency = 'USD', location = o.location_id, order_id = o.id } = {}) {
    const p = { id: id(16), status, order_id, location_id: location, amount_money: { amount, currency }, ...(tip && { tip_money: usd(tip) }), total_money: { amount: amount + tip, currency }, source_type: 'CARD', refund_ids: [], created_at: time(), version_token: id(8) };
    books[money].payments.set(p.id, p); (o.tenders ??= []).push({ id: p.id, payment_id: p.id, location_id: location, type: 'CARD', amount_money: p.total_money }); if (o.state === 'DRAFT') o.state = 'OPEN'; changed(o); return p;
  }

  const ROUTES = [
    // reference: locations-api/retrieve-location, with "main" in place of an id
    ['GET', /^\/v2\/locations\/main$/, () => ({ location: it.place })],
    ['POST', /^\/v2\/online-checkout\/payment-links$/, (b, _, body, money) => once(b, 'links', body, 192, () => {
      only(body, 'idempotency_key order checkout_options', ''); only(body.checkout_options, 'allow_tipping ask_for_shipping_address enable_coupon enable_loyalty accepted_payment_methods', 'checkout_options.'); only(body.checkout_options?.accepted_payment_methods, 'apple_pay google_pay cash_app_pay afterpay_clearpay bank_account', 'accepted_payment_methods.');
      const o = order(need(body, 'order', plain), money), link = { id: id(8), version: 1, order_id: o.id, url: PAGES[money] + id(4), long_url: `https://checkout.square.site/${id(8)}`, created_at: time() }; b.orders.set(o.id, o); b.links.set(link.id, { ...link, options: body.checkout_options }); return { payment_link: link, related_resources: { orders: [shown(o)] } };
    })],
    // checkout-api/manage-checkouts: the order is cancelled with its link. After a payment it stays as it is
    ['DELETE', /^\/v2\/online-checkout\/payment-links\/([^/]+)$/, (b, link) => { const l = find(b.links, link), o = b.orders.get(l.order_id); b.links.delete(l.id); if ((o.tenders ?? []).some(t => ['COMPLETED', 'APPROVED', 'PENDING'].includes(b.payments.get(t.id).status))) return { id: l.id }; changed(o).state = 'CANCELED'; return { id: l.id, cancelled_order_id: o.id }; }],
    // orders-api/create-orders: "by default sets the state of the order it creates to OPEN"
    ['POST', /^\/v2\/orders$/, (b, _, body, money) => once(b, 'orders', body, 192, () => { only(body, 'idempotency_key order', ''); const o = Object.assign(order(need(body, 'order', plain), money), { state: 'OPEN' }); b.orders.set(o.id, o); return { order: shown(o) }; })],
    ['GET', /^\/v2\/orders\/([^/]+)$/, (b, key) => ({ order: shown(find(b.orders, key)) })],
    // orders-api/manage-orders/update-orders, orders-api/fulfillments#cancel-a-fulfillment
    ['PUT', /^\/v2\/orders\/([^/]+)$/, (b, key, body) => once(b, `order ${key}`, body, 192, () => {
      const o = find(b.orders, key), { version, state, fulfillments = [] } = need(body, 'order', plain); only(body.order, 'version state fulfillments', 'order.'); if (version === undefined) throw new No(400, 'MISSING_REQUIRED_PARAMETER', 'order.version'); if (version !== o.version) throw new No(409, 'VERSION_MISMATCH', 'order.version');
      if (state === 'CANCELED' && (o.tenders ?? []).some(t => b.payments.get(t.id).status === 'COMPLETED')) throw new No(400, 'BAD_REQUEST', 'order.state'); if (o.state === 'CANCELED') throw new No(400, 'BAD_REQUEST', 'order.state');
      if (state === 'CANCELED' && o.fulfillments.some(f => f.state !== 'CANCELED')) throw new No(400, 'BAD_REQUEST', 'order.state');   // "An order cannot be canceled if its fulfillments are not in a CANCELED state" (orders-api/fulfillments). Ours: before this request, because the page doesn't say
      for (const f of fulfillments) { only(f, 'uid state', 'order.fulfillments.'); const mine = o.fulfillments.find(x => x.uid === f.uid); if (!mine) throw new No(400, 'INVALID_VALUE', 'order.fulfillments.uid'); if (['COMPLETED', 'CANCELED', 'FAILED'].includes(mine.state)) throw new No(400, 'INVALID_VALUE', 'order.fulfillments.state'); mine.state = f.state; }
      if (state) o.state = state; return { order: shown(changed(o)) };
    })],
    ['GET', /^\/v2\/payments\/([^/]+)$/, (b, key) => ({ payment: copy(find(b.payments, key)) })],
    // devtools/sandbox/payments has the test cards. "Orders in the DRAFT state cannot be fulfilled or paid" (orders-api/create-orders)
    ['POST', /^\/v2\/payments$/, (b, _, body, money) => once(b, 'payments', body, 45, () => {
      only(body, 'source_id idempotency_key amount_money order_id location_id', ''); need(body, 'source_id'); need(body, 'amount_money', isMoney); if (money !== 'test' || !/^cnon:card-nonce-/.test(body.source_id)) throw new No(400, 'NOT_FOUND', 'source_id'); if (body.source_id !== 'cnon:card-nonce-ok') throw new No(400, 'GENERIC_DECLINE');
      const o = find(b.orders, need(body, 'order_id')); if (o.state !== 'OPEN') throw new No(400, 'BAD_REQUEST', 'order_id'); if (body.amount_money.amount !== o.total_money.amount) throw new No(400, 'BAD_REQUEST', 'amount_money'); return { payment: copy(pay(money, o, it.card)) };
    })],
    // payments-api/refund-payments
    ['POST', /^\/v2\/refunds$/, (b, _, body) => once(b, 'refunds', body, 45, () => {
      only(body, 'idempotency_key amount_money payment_id reason', ''); need(body, 'amount_money', isMoney); if (body.reason !== undefined && !text(192)(body.reason)) throw new No(400, 'VALUE_TOO_LONG', 'reason'); const p = find(b.payments, need(body, 'payment_id')), { amount } = body.amount_money;
      if (p.status !== 'COMPLETED') throw new No(400, 'PAYMENT_NOT_REFUNDABLE'); if (!amount || amount + (p.refunded_money?.amount ?? 0) > p.total_money.amount) throw new No(400, 'REFUND_AMOUNT_INVALID', 'amount_money');
      const r = { id: `${p.id}_${id(16)}`, status: it.refunds ?? 'PENDING', amount_money: usd(amount), payment_id: p.id, order_id: p.order_id, location_id: p.location_id, ...(body.reason && { reason: body.reason }), created_at: time() }; b.refunds.set(r.id, r); if (!['REJECTED', 'FAILED'].includes(r.status)) { p.refunded_money = usd(amount + (p.refunded_money?.amount ?? 0)); p.refund_ids.push(r.id); } return { refund: copy(r) };
    })],
    ['GET', /^\/v2\/refunds\/([^/]+)$/, (b, key) => ({ refund: copy(find(b.refunds, key)) })],
  ];
  it.send = async (url, { method = 'GET', headers = {}, body: raw, signal, redirect } = {}) => {
    const { host, pathname, protocol, search } = new URL(url), money = HOSTS[host], body = raw === undefined ? undefined : JSON.parse(raw), one = { host, money, method, path: pathname, key: headers.authorization, body, raw: raw ?? '', redirect }; seen.push(one);
    if (protocol !== 'https:' || !money || search) throw new Error(`Nobody may go to ${url}`);
    const work = () => { try {
      if (headers.authorization !== `Bearer ${keys[money]}`) throw new No(401, 'UNAUTHORIZED');   // build-basics/access-tokens: a key for the other one is no key
      if (headers['square-version'] !== '2026-12-16') throw new No(400, 'BAD_REQUEST', 'Square-Version'); if (headers['content-type'] !== 'application/json') throw new No(415, 'UNSUPPORTED_MEDIA_TYPE');
      const [, , go, key] = ROUTES.map(([m, path, go]) => [m === method, path.exec(pathname), go, path.exec(pathname)?.[1]]).find(([m, is]) => m && is) ?? []; if (!go) throw new No(404, 'NOT_FOUND'); return Response.json(go(books[money], key, body, money));
    } catch (e) { if (!(e instanceof No)) throw e; return Response.json(e.body, { status: e.status }); } };
    const answer = Promise.resolve(it.on ? it.on(one, work) : work()); return signal ? Promise.race([answer, new Promise((_, no) => signal.addEventListener('abort', () => no(signal.reason), { once: true }))]) : answer;
  };
  const all = (what, money = 'test') => [...books[money][what].values()];
  return Object.assign(it, {
    orders: money => all('orders', money), links: money => all('links', money), payments: money => all('payments', money), refunded: money => all('refunds', money), requests: (method, path) => seen.filter(s => (!method || s.method === method) && (!path || s.path.includes(path))),
    /** Somebody pays on the page behind a link. A page that was closed can't be paid on: "the buyer gets an error" (checkout-api/common-pitfalls). */
    pay(url, how, money = 'test') { const link = all('links', money).find(l => l.url === url); if (!link) return null; if (how?.tip && link.options?.allow_tipping === false && !how.force) throw new Error('There is no place for a tip on that page'); return pay(money, books[money].orders.get(link.order_id), how); },
    /** What the shop does on its own screen, and what Square finds out later. */
    pickup(state, o = all('orders')[0]) { o.fulfillments[0].state = state; changed(o); }, finish(status, r = all('refunds')[0]) { r.status = status; },
  });
}
/** Nothing comes back, though it was done. And: nobody was reached. */
export const lost = async (_, work) => { work(); throw new Error('the answer got lost'); }, down = async () => { throw new Error('out of reach'); };
