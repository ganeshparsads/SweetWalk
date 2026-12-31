// What a yes in advance may do and what it may not, wherever the book is kept: on this computer, and in Cloudflare's own SQLite (permit.test.mjs, workerd.test.mjs).
import assert from 'node:assert/strict';
import { DAY, HOUR, MINUTE } from './book.mjs';
import { createPen } from './pen.mjs';
import { signedDesk } from './people.mjs';

const PHONE = createPen(), PAD = createPen('another phone'), THIRD = createPen('a third phone'), numberOf = proof => JSON.parse(proof.say).yes;
/** Somebody who has signed in and lets it order by itself, up to $15. `under` is the number of that yes. */
async function lets(storage, more, { pen = PHONE, ...options } = {}) {
  const d = await signedDesk(storage, options); await d.join(pen); d.t += 1000; const proof = pen.advance(d.t, more), under = numberOf(proof), said = d.desk.permit(proof); d.t += 1000;
  return Object.assign(d, { proof, under, said, alone: async (more = {}) => (await d.order({ pen, under, ...more })).asked, off: () => { d.t += 1000; return d.desk.permit(pen.noMore(d.t, under)); } });
}

/** Everything that isn't an order they've let it make. `rule` is what stops it. */
export const TRIES = [
  ['a yes in advance that nobody ever gave', 'r9-permit-in-force', async d => d.alone({ under: numberOf(PHONE.advance(1)) })],
  ["one from somebody else's phone", 'r9-permit-in-force', async d => { await d.join(PAD, 'somebody else entirely'); return d.alone({ pen: PAD }); }],
  ['one from another phone of theirs', 'r9-permit-in-force', async d => { await d.join(PAD); return d.alone({ pen: PAD }); }],
  ['one that ran out', 'r9-permit-in-force', async d => { d.t += 30 * DAY; return d.alone(); }],
  ['one that was turned off', 'r9-permit-in-force', async d => { d.off(); return d.alone(); }],
  ['one that was turned off, and the old word sent again', 'r9-permit-in-force', async d => { assert.deepEqual(d.off(), { on: null }); assert.deepEqual(d.desk.permit(d.proof), { on: null }); return d.alone(); }],
  ['one that a newer one took the place of', 'r9-permit-in-force', async d => { d.t += MINUTE; d.desk.permit(PHONE.advance(d.t, { each: 500 })); return d.alone({ cents: 400 }); }],
  ['one from before they signed out', 'r9-permit-in-force', async d => { await d.me(PHONE, 'out'); await d.join(PHONE); return d.alone(); }],
  ['one while nobody is signed in, at a real shop', 'r9-permit-in-force', async d => { await d.me(PHONE, 'out'); d.t += 1000; const proof = PHONE.advance(d.t); assert.ok(d.desk.permit(proof).on); return d.alone({ under: numberOf(proof), from: 'soup.test' }); }],
  ['one from before the account was deleted on another phone', 'r9-permit-in-force', async d => { await d.join(PAD); await d.me(PAD, 'gone'); await d.join(PHONE); return d.alone(); }],
  ['an order that was waiting when it was turned off', 'r9-your-yes', async d => { const asked = await d.alone(); d.off(); return asked; }],
  ['a cent more than they let it', 'r9-within-the-permit', async d => d.alone({ cents: 1501 })],
  ['more than they let it spend in a week', 'r3-own-week', async d => { assert.equal(await d.buy(PHONE, 2500), true); return d.alone({ cents: 1500, week: 3900 }); }],
  ['past $50 in a week, where somebody has to look', 'r3-told-past-fifty', async d => { for (let n = 0; n < 2; n++) assert.equal(await d.buy(PHONE, 2000, { week: 20_000 }), true); return d.alone({ cents: 1100, week: 20_000 }); }],
  ['a second order on one trip', 'r3-one-order', async d => { const asked = await d.alone(); assert.ok((await d.ask('open', asked)).ok); return d.alone({ trip: asked.trip }); }],
  ['one made by itself that passes for a tapped one', 'r9-exactly-your-yes', async d => { const { under, ...asked } = await d.alone(); return asked; }],
  ['a tapped one that passes for one made by itself', 'r9-exactly-your-yes', async d => ({ ...await d.alone({ under: undefined }), under: d.under })],
];

export const CASES = {
  'a yes in advance lets orders out by themselves, up to what it says, and the book says which they were': async storage => {
    const d = await lets(storage); assert.deepEqual(d.said, { on: { yes: d.under, each: 1500, until: '2027-01-22T20:00:01Z' } });
    assert.ok((await d.ask('open', await d.alone({ cents: 1500 }))).ok, 'to the cent'); assert.equal(await d.buy(PHONE, 1600), true, 'and what they tap for may cost more'); assert.deepEqual(d.entries().map(e => [e.under, e.cents]), [[d.under, 1500], ['', 1600]]);
    for (const e of d.entries()) assert.deepEqual(d.ask('settle', { yes: e.yes, trip: e.trip, state: 'placed', id: e.yes }).ok, true); assert.deepEqual([d.desk.read({}).week.orders, d.desk.read({}).week.alone], [2, 1]); assert.deepEqual(d.stopped(), []);
    assert.throws(() => storage.sql.exec("UPDATE entries SET under = ''").toArray(), /stays as it was/, 'and nobody makes a tapped one of it afterwards');
  },
  'nothing else goes out by itself': async (_, again) => {
    for (const [why, rule, tries] of TRIES) { const d = await lets(again()), asked = await tries(d), before = d.entries().length, r = await d.ask('open', asked); assert.equal(r.ok, false, why); assert.equal(d.entries().length, before, why); assert.deepEqual(d.stopped().filter(s => s !== 'account-not-apple'), [rule], why); }
  },
  "in practice it counts without an account, because those shops are made up, and it's one a phone": async storage => {
    const d = await signedDesk(storage), a = PHONE.advance(d.t), b = PAD.advance(d.t, { each: 500 }); for (const [proof, each] of [[a, 1500], [b, 500]]) assert.equal(d.desk.permit(proof).on.each, each); assert.deepEqual(d.desk.permit(a), d.desk.permit(a), 'said twice, it is one');
    for (const [pen, proof, cents, ok] of [[PHONE, a, 1500, true], [PAD, b, 501, false], [PAD, b, 500, true], [THIRD, a, 100, false]]) { const { asked } = await d.order({ pen, cents, under: numberOf(proof) }); assert.equal((await d.ask('open', asked)).ok, ok, `${cents}`); }
  },
  'the container hears of one only while a phone asks about that trip, and only the one that trip goes by': async storage => {
    const d = await lets(storage), { say, asked } = await d.order({ pen: PHONE, under: d.under }), other = await d.order({ pen: PHONE }), told = []; assert.deepEqual(d.ask('permit', { trip: asked.trip }), { ok: false });
    await d.desk.handle(say, async () => { const { as } = d.ask('about', { trip: asked.trip }), so = { under: d.under, up_to: 1500, purse: as }; for (const claims of [undefined, so, { ...so, up_to: 2500 }, { ...so, purse: 'x' }, { ...so, under: 'x' }, null]) told.push(d.ask('permit', { trip: asked.trip, ...(claims !== undefined && { claims }) }).ok); told.push(d.ask('permit', { trip: other.asked.trip }).ok); });
    assert.deepEqual(told, [true, true, false, false, false, false, false]); assert.deepEqual(d.stopped(), Array(4).fill('r9-permit-in-force'), 'and whoever claims another one is in the log');
    await d.desk.handle(say, async () => { assert.deepEqual(d.ask('permit', { trip: asked.trip }), { ok: true, under: d.under, up_to: 1500 }); d.off(); assert.deepEqual(d.ask('permit', { trip: asked.trip }), { ok: false }, 'gone at once'); });
  },
  'one that runs out while its order waits stays home': async storage => {
    const d = await lets(storage, { until: '2026-12-23T21:00:00Z' }), { say, asked } = await d.order({ pen: PHONE, under: d.under }), ask = () => d.ask('permit', { trip: asked.trip }).ok;
    await d.desk.handle(say, async () => { assert.equal(ask(), true); d.t = Date.parse('2026-12-23T21:00:00Z') - 1; assert.equal(ask(), true); for (const later of [1, 1000]) { d.t += later; assert.equal(ask(), false); } });
  },
  'signing out ends it on that phone, and deleting the account on all of them': async (_, again) => {
    for (const [last, left] of [['out', [[PAD, 1]]], ['gone', []]]) { const d = await lets(again()); await d.join(PAD); d.t += 1000; d.desk.permit(PAD.advance(d.t)); const on = () => d.rows('SELECT purse FROM permits WHERE off = 0').length; assert.equal(on(), 2); await d.me(PHONE, last); assert.equal(on(), left.length, last); }
  },
  'a word that turns it off counts whenever it arrives, and one that turns it on only right away': async storage => {
    const d = await lets(storage), later = PHONE.advance(d.t + MINUTE), off = PHONE.noMore(d.t); d.t += 3 * HOUR; assert.equal(d.desk.permit(later), null, 'that one is hours old'); assert.ok(d.desk.permit(PHONE.advance(d.t)).on, 'they said so again'); assert.ok(d.desk.permit(off).on, 'what they said before that is over');
    assert.equal(d.desk.permit({ ...PHONE.noMore(d.t), key: PAD.key }), null, 'and nobody else can say it'); d.t += 1000; assert.deepEqual(d.desk.permit(PHONE.noMore(d.t)), { on: null }, 'whichever it was'); d.t += 40 * DAY; await d.desk.wake(); assert.deepEqual(d.rows('SELECT * FROM permits'), [], 'and nothing of it stays');
  },
};
