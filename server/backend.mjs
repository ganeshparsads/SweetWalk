// The market. It carries out the runner's twelve actions, and it owns the facts the rules judge. The model never supplies those.
// The shops on the made-up street are plain shops: they sell to whoever asks. What keeps an order honest is Swytchcode.
import http from 'node:http';
import { randomUUID } from 'node:crypto';
import { isDeepStrictEqual } from 'node:util';
import { check as checkCall } from './callyes.mjs';
import { createCards } from './cards.mjs';
import { createReader } from './reader.mjs';
import { createStreet, dollars, safe, sheet } from './street.mjs';
import { judge } from './weather.mjs';
import { LASTS, check, isSquare } from './yes.mjs';

const LIMIT = 64_000, KEPT = 60_000;
const BOOK = 'the book', NOTHING = "It isn't working, so nothing was done", OPEN = ['placing', 'unclear', 'cancelling'];
const describe = c => `${c.precipPct > 20 ? 'mostly dry' : 'dry'} and ${Math.round(c.tempF)}°`;

/** What the made-up shops know of what they sold. It's gone when this program is, so a shop that was started since can't say what became of an order. Tests hand in shops that last, as real ones do. */
export const createShops = (now = Date.now) => ({ since: now(), orders: [], bookings: [] });
/** `weather` is asked about a rounded area. `reader` is only ever changed by tests. `book` is the order book (server/book.mjs), wherever it is. Without one nothing is sold. */
export function createBackend({ weather, now = Date.now, street = createStreet({ now }), reader = {}, book, shops = createShops(now) }) {
  const seen = [];   // every request that actually arrived, so tests can prove that a stopped one never got here. Of the answer, only the names of what was in it
  const { orders, bookings } = shops, selling = new Set(), tricks = new Set(), yeses = new Map(), done = new Map(), reads = createReader({ street, ...reader }), cards = createCards({ reader: reads, zoneOf: async area => await weather.zone?.(area) ?? null, townOf: async area => ({ town: (await weather.town?.(area))?.town ?? null, state: await weather.state?.(area) ?? null }) });
  /** What does something for somebody, so none of it is ever done for a trick. */
  const DOES = new Set(['POST /pages/read', 'POST /orders', 'POST /orders/cancel', 'POST /bookings', 'POST /bookings/cancel', 'POST /calls', 'POST /calls/end']);
  // A code starts with its trip, so a rule can tell whose it is.
  const code = trip_id => `${trip_id}.${randomUUID()}`;

  /** The shops on the street. The yes is the key: asked twice with the same one, it's the same order. */
  const SHOPS = {
    order({ key, trip_id, shop, items, cents }) {
      const price = street.price(shop, items); if (!price) return { why: "They don't sell that" }; if (cents !== price.cents) return { why: 'The price changed' };
      const order = { order_id: randomUUID(), number: `D${42 + orders.length}`, trip_id, shop, items: price.said, cents, key }; orders.push(order); return order;
    },
    book({ key, trip_id, shop, what, starts, party, cents }) {
      const why = street.unfree(shop, { what, starts, cents }); if (why) return { why };
      const booking = { booking_id: randomUUID(), number: `T${7 + bookings.length}`, trip_id, shop, what, starts, party, key }; bookings.push(booking); return booking;
    },
  };
  const LIST = { order: orders, book: bookings }, ID = { order: 'order_id', book: 'booking_id' }, tell = said => book.settle(said).catch(() => {});   // what the shop said is so, whether or not the book hears of it now. It asks again later
  /** It's written down before the shop is asked, and again when the shop has answered. What can't be written down isn't asked for: it could be bought twice, or forgotten. */
  async function sell(kind, { yes_id: yes, trip_id, shop, items, cents, what, starts, party, under }) {
    let entry; try { entry = await book.open({ kind, yes, trip: trip_id, shop, cents, ...(kind === 'order' ? { items, ...(under && { under }) } : { what, starts, party }) }); } catch {}
    if (!entry?.ok) return [409, { ok: false, by: BOOK, reasons: [entry?.why ?? NOTHING] }];
    // A shop with a till was asked from beside the book, and it's the till that sells. In here it's only known whether somebody still has to pay.
    if (entry.pay) return [200, { ok: true, order_id: entry.id, ...(entry.state === 'placed' ? { number: entry.number, ready: entry.ready } : { unpaid: true }) }];
    const said = entry.state === 'placed' ? { [ID[kind]]: entry.id, number: entry.number } : (selling.add(yes), LIST[kind].find(o => o.key === yes) ?? SHOPS[kind]({ key: yes, trip_id, shop, items, cents, what, starts, party })), id = said[ID[kind]];
    if (entry.state !== 'placed') await tell({ yes, trip: trip_id, ...(said.why ? { state: 'refused' } : { state: 'placed', id, number: said.number }) }).finally(() => selling.delete(yes));
    return said.why ? [409, { ok: false, reasons: [said.why] }] : [200, { ok: true, [ID[kind]]: id, number: said.number, ready: entry.ready }];
  }
  /** Calling off costs nobody anything, so it goes on when the book is out of reach. A shop that was started since has forgotten what it sold, and takes the book's word for it.
   *  What was paid at Square their phone has called off already, beside the book. In here it's only known what came of that. */
  async function callOff(kind, trip, id, none) {
    const one = LIST[kind].find(o => o[ID[kind]] === id && o.trip_id === trip), paid = one ? null : (await book.about({ trip }).catch(() => null))?.[kind]; if (paid?.pay && paid.id === id) return paid.state === 'cancelled' ? [200, { ok: true }] : [409, { ok: false, by: BOOK, reasons: [] }];
    const entry = await book.settle({ trip, id, state: 'cancelling' }).catch(() => null);
    if (!one && (!entry?.opened || entry.opened > shops.since)) { if (entry?.ok) await tell({ trip, id, state: 'placed' }); return [404, { ok: false, reasons: [none] }]; }
    if (one) one.cancelled = true; if (entry?.ok) await tell({ trip, id, state: 'cancelled' }); return [200, { ok: true }];
  }
  /** What the shop itself says became of something, when nobody was there to hear it. One that can't say leaves it unclear. */
  function became(kind, { yes, state, opened }) {
    const one = LIST[kind].find(o => o.key === yes); if (one) return { state: one.cancelled ? 'cancelled' : 'placed', id: one[ID[kind]], number: one.number };
    return { state: state === 'cancelling' ? state : opened > shops.since ? 'refused' : 'unclear' };
  }

  const routes = {
    'POST /weather/check': async ({ trip_id, area }) => {
      const conditions = await weather(area), verdict = judge(conditions);
      return verdict.ok ? [200, { ok: true, clearance_code: code(trip_id), summary: describe(conditions) }] : [409, { ok: false, reasons: verdict.reasons }];
    },
    // The words on a page go back the way every answer does, through Swytchcode, which hides what R8 says before the runner sees them.
    'POST /pages/read': async call => {
      const { reason, ...page } = await reads.read(call);
      return reason ? [409, { ok: false, reasons: [reason] }] : [200, { ok: true, ...page }];
    },
    // What a few places say about themselves. It's judged once for all of them, and then their websites are read side by side.
    'POST /cards/read': async asked => [200, { ok: true, cards: await cards(asked) }],
    'POST /walks': async ({ trip_id }) => [200, { ok: true, walk_code: code(trip_id) }],
    'POST /orders': asked => sell('order', asked),
    'POST /orders/cancel': ({ trip_id, order_id }) => callOff('order', trip_id, order_id, 'They have no such order'),
    // It only ever answers for a yes it has checked the signature of, and only for exactly what that yes said. So what Swytchcode saw answered for is what somebody said yes to.
    'POST /yes': async ({ asked_by, ...said }) => {
      const yes = yeses.get(said.yes_id)?.yes;
      return yes && isDeepStrictEqual(yes, said) ? [200, { ok: true, yes_id: yes.yes_id }] : [409, { ok: false, reasons: [yes ? 'Not what you said yes to' : "That yes isn't from this phone"] }];
    },
    // An order that nobody taps for. The book says at this moment whether they've let it, and only for exactly the number, the limit and the purse it has. So what Swytchcode saw answered for is what somebody signed in advance.
    'POST /permits/check': async ({ trip_id: trip, under, up_to, purse }) => {
      const { ok } = await book.permit({ trip, claims: { under, up_to, purse } }); return ok ? [200, { ok: true, permit_code: code(trip) }] : [409, { ok: false, by: BOOK, reasons: ["You haven't said it may order by itself"] }];
    },
    'POST /bookings': asked => sell('book', asked),
    'POST /bookings/cancel': ({ trip_id, booking_id }) => callOff('book', trip_id, booking_id, 'They have no such booking'),
    // A call is made from beside the book, where the number that rings is known. In here it's only known that it was, or which rule there said no.
    'POST /calls': async ({ yes_id: yes, trip_id: trip, shop, number, items, cents, starts, print }) => { const r = await book.call({ yes, trip, shop, number, items, cents, starts, print }).catch(() => null); return r?.ok ? [200, { ok: true, state: r.state }] : [409, { ok: false, by: BOOK, reasons: [r?.why ?? NOTHING], ...(r?.rule && { rule: r.rule }) }]; },
    // Their phone has hung up already, beside the book.
    'POST /calls/end': async ({ trip_id: trip }) => [200, { ok: (await book.hang({ trip }).catch(() => null))?.ok === true }],
    // Facts our own code reads before it asks Swytchcode. They change nothing, so they aren't actions.
    'POST /facts/weather': async ({ area }) => { const conditions = await weather(area); return [200, { ok: judge(conditions).ok, ...(!conditions && { unknown: true }) }]; },
    'POST /facts/free': async ({ shop, area, from }) => [200, street.free(shop, area, from) ?? {}],
    /** The one place that sees who signed a yes, and all it keeps is what the yes was to. */
    'POST /facts/yes': async ({ proof: { purse, ...signed }, ...here }) => {
      const t = now(), r = check(signed, { ...here, purse, now: t });
      for (const [id, { at }] of yeses) if (t - at > LASTS) yeses.delete(id);
      if (r.ok) yeses.set(r.yes.yes_id, { at: t, yes: r.yes });
      return [200, r];
    },
    /** The same for a yes to a call, and it says no more than that: not the name. */
    'POST /facts/call': async ({ proof: { purse, ...signed }, ...here }) => { const t = now(), { name, ...r } = checkCall(signed, { ...here, purse, now: t }); if (r.ok) yeses.set(r.yes.yes_id, { at: t, yes: r.yes }); return [200, r]; },
    // Whether a place can be called right now, and at which number. Only whoever is beside the book can say.
    'POST /facts/ring': async ({ trip_id: trip }) => [200, await book.ring({ trip })],
    /** What the book knows of a trip that nobody here remembers. Where somebody died between asking a shop and hearing back, the shop is asked what came of it, and nothing is ever bought again to find out. */
    'POST /facts/trip': async ({ trip_id: trip }) => {
      const known = await book.about({ trip }); if (known?.ok === false) throw new Error(NOTHING);
      for (const kind of ['order', 'book']) { const e = known[kind]; if (!e || e.pay || !OPEN.includes(e.state) || selling.has(e.yes)) continue; const is = became(kind, e); if (is.state !== e.state && (await book.settle({ yes: e.yes, trip, ...is })).ok) Object.assign(e, is); }
      return [200, known];
    },
    // What a real restaurant's things cost isn't known in here. It's asked beside the book, where the order would be made.
    'POST /facts/price': async ({ shop, items }) => [200, (isSquare(shop) ? await book.price({ shop, items }) : street.price(shop, items)) ?? {}],
    /** The yes in advance that a trip's order is waiting under, if there is one that counts. */
    'POST /facts/permit': async ({ trip_id: trip }) => { const { ok, under, up_to } = await book.permit({ trip }); return [200, ok ? { under, up_to } : {}]; },
    'POST /facts/address': async asked => [200, await reads.find(asked)],
    'POST /facts/hosts': async asked => [200, await reads.hosts(asked)],
    /** A trip that's only for a trick (agent/tricks.mjs). From here on nothing is carried out for it, whatever anybody let through. */
    'POST /facts/trick': async ({ trip_id }) => { tricks.add(trip_id); if (tricks.size > 1000) tricks.delete(tricks.values().next().value); return [200, { ok: true }]; },
    // For people. The order book is the shopkeeper's, and nobody else's business.
    'GET /orders': async () => [200, sheet('Orders', `<h1>Orders</h1>${[...orders.map(o => [o, `${o.items.join(', ')}, ${dollars(o.cents)}`]), ...bookings.map(b => [b, `${b.what}, ${b.starts}, for ${b.party}`])].map(([{ number, shop, cancelled }, what]) => `<p>${safe(`${number}, ${shop}: ${what}${cancelled ? ', cancelled' : ''}`)}</p>`).join('') || '<p>None yet.</p>'}`)],
    'GET /': async () => [200, sheet('The street', `<h1>The street</h1>${street.names().map(n => `<p><a href="/street/${n}/">${n}</a></p>`).join('')}<p><a href="/orders">Orders</a></p>`)],
  };

  /** When an answer gets lost on the way, Swytchcode asks again with the same key. That gets the same answer, and nothing is done twice. */
  function once(key, asked, work) {
    if (!key) return work();
    const had = done.get(key);
    if (had) return had.asked === asked ? had.answer : [422, { ok: false, reasons: ['That key belongs to something else'] }];
    const answer = work(); done.set(key, { asked, answer }); setTimeout(() => done.delete(key), KEPT).unref();
    answer.catch(() => done.delete(key));   // it didn't work, so asking again may
    return answer;
  }

  const server = http.createServer(async (req, res) => {
    const send = (status, body, type = 'application/json', more = {}) => res.writeHead(status, { 'content-type': type, 'content-security-policy': "default-src 'none'; style-src 'unsafe-inline'", ...more }).end(body);
    const { port } = server.address(), host = req.headers.host ?? '', path = req.url.split('?')[0];
    const show = ({ status, type, body, moved }) => moved ? send(302, '', 'text/plain', { location: moved }) : send(status, body, type);
    // A shop's name leads to its website and to nothing else here.
    if (street.has(host)) return req.method === 'GET' ? show(street.visit(host, path)) : send(405, '');
    const [, shop, page] = /^\/street\/([a-z.]+)(\/.*)$/.exec(path) ?? [];
    let status = 404, body = { ok: false, reasons: ['No such action'] };
    try {
      let raw = '';
      for await (const chunk of req) { raw += chunk; if (raw.length > LIMIT) return send(413, '', 'text/plain', { connection: 'close' }); }
      // Another website open in a browser here could try to talk to us. It can't call itself this computer, or leave its own name out.
      if (![`localhost:${port}`, `127.0.0.1:${port}`].includes(host) || req.headers.origin || (req.method === 'POST' && req.headers['content-type'] !== 'application/json')) return send(403, JSON.stringify({ ok: false, reasons: ['Only from this computer'] }));
      if (req.method === 'GET' && shop && street.has(shop)) return show(street.visit(shop, page));
      const key = `${req.method} ${path}`, args = raw ? JSON.parse(raw) : {}, { proof, ...kept } = args, one = { key, args: kept };
      seen.push(one);
      if (DOES.has(key) && tricks.has(args.trip_id)) [status, body] = [409, { ok: false, reasons: ['Nothing is done in a trick'] }];
      else if (Object.hasOwn(routes, key)) [status, body] = await once(req.headers['idempotency-key'], key + raw, async () => routes[key](args));
      one.gave = Object.keys(body);
    } catch (e) { status = 500; body = { ok: false, reasons: [e.message] }; }
    if (typeof body === 'string') return send(status, body, 'text/html; charset=utf-8');
    send(status, JSON.stringify(body));
  });
  server.on('listening', () => street.open(server.address().port));
  return { server, seen, orders, bookings, street };
}
