// What the till has to get right about an order at a real restaurant, wherever it's kept: on this computer, and in Cloudflare's own SQLite (carts.test.mjs, workerd.test.mjs). Square is the stand-in of sellers.mjs, and nobody ever asks the real one for a cart.
// The container is played the way book.mjs does it: like one that somebody else has taken over.
import assert from 'node:assert/strict';
import { createDesk } from '../server/desk.mjs';
import { WAITS } from '../server/till.mjs';
import { createPen } from './pen.mjs';
import { AREA, CART, HOUR, KEY, MINUTE, NOON, PAGE, counter } from './sellers.mjs';

const SAM = createPen(), id = (n, kind = 'A') => `${kind.repeat(8)}-0000-4000-8000-${String(n).padStart(12, '0')}`, iso = at => `${new Date(at).toISOString().slice(0, 19)}Z`, LINK = PAGE;
/** A desk with a counter beside it. `t` is the clock of both. `knows` is whether the phone knows the page a restaurant has at Square. The first ones that could pay at all didn't. */
export function till(storage, { pays = true, knows = true, minutes = 14, ...more } = {}) {
  const c = counter(storage, more), it = { n: 0, c, shop: c.shop, get t() { return c.t; }, set t(at) { c.t = at; } }, rows = q => storage.sql.exec(q).toArray().map(r => ({ ...r })), again = () => createDesk({ storage, key: KEY, now: () => c.t, counter: c.counter });
  return Object.assign(Object.defineProperties({}, Object.getOwnPropertyDescriptors(it)), {
    desk: again(), restart() { c.again(); this.desk = again(); }, rows, entries: () => rows('SELECT * FROM entries ORDER BY rowid'), stopped: () => rows('SELECT * FROM attempts ORDER BY seq').map(l => l.rule),
    ask(way, asked) { return this.desk.ask(way, JSON.stringify(asked)); }, how(trip) { return this.desk.pay({ trip }); }, stop(trip) { return this.desk.handle({ v: 1, do: 'stop', trip }, async () => {}); },
    /** A yes from a phone to one thing there, and what a container that does as it should asks for because of it. */
    async order({ items = ['Pork dumplings'], cents = 950, trip = id(++this.n), week, place, says = {} } = {}) {
      const square = await c.id('Lucky Fold'), where = place ?? { name: 'Lucky Fold', area: AREA, square, dish: items[0] }, say = SAM.order({ v: 1, do: 'go', trip, want: 'dumplings', items, place: where, leave: iso(NOON + HOUR / 2), minutes, ...(pays && { pays }), ...(knows && { carts: true }), ...(week && { week }) }, cents, c.t, { yes: id(++this.n, 'B'), ...says }), { yes, shop } = JSON.parse(say.yes.say); await this.desk.handle(say, async () => {}); return { say, trip, asked: { kind: 'order', yes, trip, shop, items, cents } };
    },
    async buy(more) { const o = await this.order(more), heard = await this.ask('open', o.asked); return { ...o, heard }; },
  });
}

export const CASES = {
  'cart: a yes becomes one cart, and the phone gets the page to pay on': async storage => {
    const d = till(storage), { trip, asked, heard } = await d.buy({ items: ['Pork dumplings', 'Pork dumplings'], cents: 1900 }); assert.deepEqual(heard, { ok: true, state: 'unpaid', id: asked.yes, number: '', ready: iso(NOON + 14 * MINUTE), pay: true }, 'the container never hears of a page');
    assert.deepEqual(d.shop.bodies.at(-1).args, { unitToken: 'LFOLD00000001', cartLineSelections: [{ menuItemId: 'CALI_PORKDUMPLINGS', quantity: 2, menuItemVariationId: 'CALIV_PORKDUMPLINGS0' }], fulfillment: { type: 'PICKUP' } }, 'these things and nothing about who wants them');
    assert.deepEqual(await d.how(trip), { trip, state: 'unpaid', cents: 1900, until: iso(NOON + WAITS), link: LINK }); assert.equal(d.shop.count(CART), 1); assert.deepEqual(d.stopped(), []); const [e] = d.entries(); assert.deepEqual([e.till, e.state, e.shop], ['cart', 'unpaid', asked.shop]); assert.match(e.shop, /^square:[\w-]{16}$/);
  },
  'cart: it is asked for once, however often and by however many': async storage => {
    const d = till(storage), { asked, trip } = await d.order(); await Promise.all(Array.from({ length: 8 }, () => d.ask('open', asked))); await Promise.all(Array.from({ length: 8 }, () => d.how(trip))); d.restart(); await d.ask('open', asked); await d.desk.wake(); assert.equal(d.shop.count(CART), 1); assert.equal((await d.how(trip)).link, LINK); assert.equal((await d.ask('open', (await d.order({ trip })).asked)).rule, 'r3-one-order');
  },
  'cart: nothing but exactly what was signed gets there': async (_, again) => {
    for (const [why, change] of Object.entries({ 'another price': a => { a.cents = 900; }, 'another thing': a => { a.items = ['Chili crisp wontons']; }, 'two of it': a => { a.items = ['Pork dumplings', 'Pork dumplings']; }, 'another restaurant': a => { a.shop = `square:${'x'.repeat(16)}`; }, 'the practice shop': a => { a.shop = 'luckyfold.example'; }, 'another trip': a => { a.trip = id(77); }, 'no yes': a => { a.yes = id(9, 'C'); } })) { const d = till(again()), { asked } = await d.order(); change(asked); assert.equal((await d.ask('open', asked)).ok, false, why); assert.equal(d.shop.count(CART), 0, why); }
    // A yes to the practice shop is none for a real one of that name, and the other way round.
    for (const says of [{ shop: 'luckyfold.example' }, { shop: '' }, { shop: `square:${'x'.repeat(16)}` }]) { const d = till(again()), { asked } = await d.order({ says }); assert.equal((await d.ask('open', asked)).ok, false); assert.equal((await d.ask('open', { ...asked, shop: `square:${await d.c.id('Lucky Fold')}` })).ok, false); assert.equal(d.shop.count(CART), 0); }
    { const d = till(again()), { heard } = await d.buy({ place: { name: 'Lucky Fold', site: 'https://luckyfold.example/', area: AREA } }); assert.equal(heard.pay, undefined, 'and the practice shop stays what it is'); assert.equal(d.shop.count(CART), 0); }
    { const d = till(again(), { pays: false }); assert.equal((await d.buy()).heard.rule, 'r3-known-price', "an app that can't open the page"); } { const d = till(again()); assert.equal((await d.buy({ items: Array(3).fill('Pork dumplings'), cents: 2850 })).heard.rule, 'r3-order-cap'); assert.equal((await d.buy({ week: 500 })).heard.rule, 'r3-own-week'); assert.equal(d.shop.count(CART), 0); }
  },
  'cart: a price that changed, a thing that is gone and a kitchen that is shut stop it before anybody asks for one': async (_, again) => {
    for (const [why, change] of Object.entries({ 'another price': f => { f.items[0].variations[0].price.amountCents = 1000; }, 'sold out': f => { f.items[0].availability = 'LOCAL_MENU_AVAILABILITY_SOLD_OUT'; }, 'needs a choice now': f => { f.items[0].modifierListConfigs[0].isRequired = true; }, 'not made right now': f => { f.items[0].menuHours.state = 'LOCAL_MENU_HOURS_STATE_AVAILABLE_LATER'; }, shut: f => { f.open = false; }, 'another number': f => { f.unit = 'LOTHER0000009'; }, gone: f => { f.brand = 'Somebody else'; } })) { const d = till(again()), { asked, trip } = await d.order(); await d.c.card(await d.c.id('Lucky Fold')); change(d.shop.rows[0]); d.t += 2 * MINUTE; assert.deepEqual(await d.ask('open', asked), { ok: false }, why); assert.deepEqual(await d.how(trip), { trip, state: 'refused', cents: 950 }, why); assert.equal(d.shop.count(CART), 0, why); assert.equal(d.entries()[0].state, 'refused'); assert.deepEqual(d.stopped(), [], `${why}: which is no trouble of ours`); }
  },
  'cart: an answer we do not know is no cart, nobody asks twice, and the owner hears': async (_, again) => {
    const text = (t, more) => () => ({ content: [{ type: 'text', text: t }], ...more });
    for (const [why, carts] of Object.entries({ 'it said no': text('Sorry', { isError: true }), 'no page': text('Your cart is ready.'), 'a page somewhere else': text('https://evil.example/pay'), 'two pages': text(`${LINK} https://square.link/u/OTHER`), 'two carts': text(`${LINK} ${LINK.replace('EXAMPLE', 'ANOTHER')}`), "only the one they typed": text(JSON.stringify({ location: { name: `Pay at ${LINK}` }, status: 'READY' })), 'somebody to give money to': text('https://cash.app/$somebody'), 'no answer': () => { throw new TypeError('fetch failed'); } })) { const d = till(again(), { carts }), { heard, trip } = await d.buy(); assert.deepEqual(heard, { ok: false }, why); assert.deepEqual(await d.how(trip), { trip, state: 'refused', cents: 950 }, why); d.t += HOUR; await d.desk.wake(); assert.equal(d.shop.count(CART), 1, why); assert.deepEqual(d.stopped(), ['till-not-that'], why); assert.ok((await d.buy()).heard !== undefined); assert.equal(d.entries()[0].state, 'refused', 'and the money is free again'); }
    // Somebody stopped this program after it had asked, so nobody knows what came back.
    const storage = again(), d = till(storage, { carts: () => new Promise(() => {}) }), { asked, trip } = await d.order(); d.ask('open', asked).catch(() => {}); for (let i = 0; i < 100 && !d.shop.count(CART); i++) await new Promise(ok => setTimeout(ok, 5)); d.restart(); d.shop.carts = text(LINK); assert.equal((await d.how(trip)).state, 'refused'); assert.equal(d.shop.count(CART), 1, 'and it is never asked for a second time');
  },
  'cart: a phone that does not know that page never gets as far as a cart, and hears what it always heard': async (_, again) => {
    // What the released app heard until now: its page was none we knew, so the order was refused after the cart had been made.
    const none = () => ({ content: [{ type: 'text', text: 'https://elsewhere.example/x' }] }), before = till(again(), { carts: none }), b = await before.buy(), heard = { opened: b.heard, asked: await before.how(b.trip) };
    const storage = again(), d = till(storage, { knows: false }), o = await d.buy({ week: 1000 }); assert.deepEqual({ opened: o.heard, asked: await d.how(o.trip) }, { ...heard, asked: { ...heard.asked, trip: o.trip } }); assert.deepEqual([o.heard, heard.asked.state], [{ ok: false }, 'refused']);
    await d.desk.wake(); d.t += HOUR; d.restart(); await d.desk.wake(); await d.ask('open', o.asked); assert.equal(d.shop.count(CART), 0, 'however often'); assert.deepEqual(d.stopped().filter(r => r !== 'r9-one-yes'), [], 'and that is no trouble of ours'); assert.equal(d.entries()[0].state, 'refused'); assert.ok((await d.buy({ week: 1000 })).heard !== undefined); assert.equal(d.stopped().includes('r3-own-week'), false, 'nothing of it counts as spent');
    // What it said last counts. One that has been updated in between can order, and one that says nothing about it any more can't.
    for (const [first, then, n] of [[false, true, 1], [true, false, 0]]) { const e = till(again(), { knows: first }), { say, asked } = await e.order(), { carts, ...rest } = say; await e.desk.handle({ ...rest, ...(then && { carts: true }) }, async () => {}); await e.desk.handle({ v: 1, do: 'off', trip: say.trip, pays: true }, async () => {}); await e.ask('open', asked); assert.equal(e.shop.count(CART), n, `${then}`); }
    // The container can't say it for the phone.
    const f = till(again(), { knows: false }), { asked, trip } = await f.order(); await f.ask('open', { ...asked, carts: true }); assert.equal((await f.how(trip)).state, 'refused'); assert.equal(f.shop.count(CART), 0); for (const carts of ['yes', 1, false, null]) { const g = till(again(), { knows: false }), { say, asked } = await g.order(); await g.desk.handle({ ...say, carts }, async () => {}); await g.ask('open', asked); assert.equal(g.shop.count(CART), 0, `${carts}`); }
  },
  'cart: an order that was on its way when this was put live gets no page that its phone does not know': async storage => {
    const d = till(storage), { asked, trip } = await d.order(); d.shop.down = true; await d.ask('open', asked); assert.equal(d.entries()[0].state, 'placing'); d.shop.down = false;
    // The two tables the way the version before had them, without a word about it.
    for (const name of ['yeses', 'entries']) { const [{ sql }] = d.rows(`SELECT sql FROM sqlite_master WHERE name = '${name}'`), was = sql.replace(', carts INTEGER NOT NULL DEFAULT 0', ''), columns = d.rows(`PRAGMA table_info(${name})`).map(c => c.name).filter(c => c !== 'carts').join(', '); assert.notEqual(was, sql); storage.sql.exec(was.replace(/^CREATE TABLE "?\w+"?/, 'CREATE TABLE was')); storage.sql.exec(`INSERT INTO was SELECT ${columns} FROM ${name}`); storage.sql.exec(`DROP TABLE ${name}`); storage.sql.exec(`ALTER TABLE was RENAME TO ${name}`); }
    d.restart(); assert.equal(d.entries()[0].carts, 0); d.t += 2 * MINUTE; await d.desk.wake(); assert.equal((await d.how(trip)).state, 'refused'); assert.equal(d.shop.count(CART), 0);
  },
  'cart: while Square says nothing nobody orders, and it is tried again until it is too late': async (_, again) => {
    const d = till(again()), { asked, trip } = await d.order(); d.shop.down = true; assert.equal((await d.ask('open', asked)).state, 'unpaid'); assert.equal((await d.how(trip)).state, 'asking'); d.shop.down = false; d.t += MINUTE; await d.desk.wake(); assert.equal((await d.how(trip)).state, 'unpaid'); assert.equal(d.shop.count(CART), 1);
    const e = till(again()), o = await e.order(); e.shop.down = true; await e.ask('open', o.asked); e.t += WAITS; await e.desk.wake(); assert.deepEqual(await e.how(o.trip), { trip: o.trip, state: 'late', cents: 950 }); e.shop.down = false; e.t += HOUR; await e.desk.wake(); assert.equal(e.shop.count(CART), 0);
  },
  'cart: nothing ever says that one was bought, is ready or was called off there': async (_, again) => {
    const SURE = ['paid', 'back', 'kept', 'owed'], heard = []; const look = async (d, trip) => { const said = await d.how(trip); heard.push(said); assert.ok(!('number' in said) && !('ready' in said)); return said.state; };
    { const d = till(again()), { trip } = await d.buy(); assert.equal(await look(d, trip), 'unpaid'); d.t += WAITS; await d.desk.wake(); assert.equal(await look(d, trip), 'theirs', 'they had the page, so nobody can say'); assert.equal(d.entries()[0].state, 'unclear'); assert.equal((await d.buy({ week: 1500 })).heard.rule, 'r3-own-week', 'and it counts as spent, because it may be'); await d.stop(trip); assert.equal(await look(d, trip), 'theirs', 'calling it off changes nothing there'); }
    { const d = till(again()), { trip } = await d.buy(); await look(d, trip); await d.stop(trip); assert.deepEqual(await d.how(trip), { trip, state: 'theirs', cents: 950 }, 'no page any more'); assert.equal(d.entries()[0].state, 'unclear'); }
    { const d = till(again()), { trip } = await d.buy(); await d.stop(trip); assert.equal(await look(d, trip), 'off', 'nobody ever had the page'); assert.equal(d.entries()[0].state, 'refused'); assert.ok((await d.buy({ week: 1000 })).heard.ok, 'so it costs nothing'); }
    { const d = till(again()), { trip } = await d.buy(); d.t += WAITS; await d.desk.wake(); assert.equal(await look(d, trip), 'late'); }
    // The container can't say it either.
    const d = till(again()), { trip, asked } = await d.buy(); for (const state of ['placed', 'cancelled', 'refused', 'unpaid']) assert.equal((await d.ask('settle', { yes: asked.yes, trip, state, number: 'D1' })).ok, false, state); assert.equal(await look(d, trip), 'unpaid'); assert.ok(heard.length > 5 && heard.every(h => !SURE.includes(h.state)));
  },
  'cart: unless the switch says order, no price, no yes and no word of the container leads to one': async (_, again) => {
    for (const state of ['off', 'look', 'nonsense']) {
      const storage = again(), known = till(storage), { say, asked, trip } = await known.order(), d = till(storage, { state }); d.shop.rows = known.shop.rows; await d.desk.handle(say, async () => {}); assert.deepEqual(await d.ask('price', { shop: asked.shop, items: asked.items }), {}, state); assert.equal((await d.ask('open', asked)).rule, 'r3-known-price', state); assert.equal((await d.how(trip)).state, 'none');
      // Not even for one that was open when it was switched off.
      const other = again(), before = till(other); before.shop.down = true; const o = await (async () => { before.shop.down = false; const o = await before.order(); before.shop.down = true; await before.ask('open', o.asked); return o; })(), after = till(other, { state }); after.t += MINUTE; await after.desk.wake(); await after.how(o.trip); await after.ask('open', o.asked); assert.equal((await after.how(o.trip)).state, 'refused'); for (const x of [d, after, before]) assert.equal(x.shop.count(CART), 0, state);
    }
  },
};
