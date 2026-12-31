// node edge/till.mjs --try, which the owner runs against Square's own test system. Here it only ever meets the pretend one, and nothing leaves this computer.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { chmodSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { differences, trial } from '../edge/till.mjs';
import { down, square } from './square.mjs';

const ROOT = fileURLToPath(new URL('..', import.meta.url)), KEYS = { test: 'the-real-test-key-nobody-has', live: 'the-real-live-key-nobody-has' };
/** The script against a Square of its own, which stands for the real one. */
async function tried({ on, key = KEYS.test, live, keep, change = () => {} } = {}) {
  const s = square({ keys: KEYS }), lines = []; s.on = on ?? null; change(s); let ok, wrong; try { ok = await trial({ key, live, keep, send: s.send, say: l => lines.push(l), pause: async () => {} }); } catch (e) { wrong = e.message; } return { s, ok, wrong, said: lines.join('\n') };
}
const left = s => s.links().length, states = s => s.orders().map(o => o.state);
/** Everything by which somebody could ask Square for something, or find out whose shop it is. */
const secret = ({ books, place }) => [...Object.values(KEYS), place.id, ...Object.values(books).flatMap(b => [...b.orders.values(), ...b.links.values(), ...b.payments.values(), ...b.refunds.values()].flatMap(x => [x.id, x.url, x.long_url])), ...books.test.orders.values().flatMap(o => o.fulfillments.map(f => f.pickup_details.recipient.display_name))].filter(Boolean);
const twisted = (path, change) => async (req, work) => { const r = await work(); if (!req.path.includes(path) || r.status !== 200) return r; const said = await r.json(); change(said); return Response.json(said); };

test('it makes an order, pays it, sees that, gives it back, and lets another one run out of time', async () => {
  const { s, ok, said } = await tried(); assert.equal(ok, true, said); assert.equal(said.match(/^ {2}done {5}/gm).length, 10, said); assert.doesNotMatch(said, /stopped/); assert.match(said, /Square answers the way test\/square\.mjs does/);
  assert.deepEqual(states(s), ['OPEN', 'OPEN', 'CANCELED', 'CANCELED']); assert.equal(left(s), 1, 'the page of an order that was paid is no use to anybody'); for (const o of s.orders().slice(0, 3)) assert.deepEqual(o.fulfillments.map(f => f.state), ['CANCELED']); assert.deepEqual(s.refunded().map(r => r.amount_money.amount), [1900, 950]); assert.equal(s.payments().length, 2);
  assert.ok(s.seen.every(r => r.money === 'test' && r.key === `Bearer ${KEYS.test}`)); assert.ok(s.requests('POST', '/v2/payments').some(r => r.body.source_id === 'cnon:card-nonce-declined'), 'a card that is refused was tried, too');
});
test('with --keep a paid one stays, to look at', async () => {
  const { s, ok, said } = await tried({ keep: true }); assert.equal(ok, true, said); assert.deepEqual(s.refunded().map(r => r.amount_money.amount), [950], 'the other one went back'); assert.deepEqual(s.orders()[0].fulfillments.map(f => f.state), ['PROPOSED']); assert.deepEqual(states(s), ['OPEN', 'OPEN', 'CANCELED', 'CANCELED']); assert.match(said, /Sweet Walk/); assert.ok(secret(s).every(x => !said.includes(x)), said);
});
test('it says no key, no link and nothing by which anybody could be found, whatever happens', async () => {
  const cases = [{}, { keep: true }, { key: 'some-other-key-0123456789' }, { on: down }, { on: twisted('/v2/', said => { said.note = `${KEYS.test} LPRETENDPLACE`; }) }, { on: async () => Response.json({ errors: [{ category: 'X', code: `${KEYS.test} x`, detail: KEYS.test, field: KEYS.test }] }, { status: 400 }) }];
  for (const how of cases) { const { s, said, wrong } = await tried(how); for (const x of secret(s)) assert.ok(!`${said}\n${wrong}`.includes(x), `${x}\n${said}\n${wrong}`); assert.doesNotMatch(said, /https?:\/\/(?!connect\.squareupsandbox\.com)/); assert.doesNotMatch(said, /[\dA-F]{8}/); }
});
test('it refuses a key for real money, and never goes to where that is', async () => {
  const same = await tried({ key: KEYS.live, live: KEYS.live }); assert.match(same.wrong, /for real money/); assert.equal(same.s.seen.length, 0, 'before anything is asked');
  const other = await tried({ key: KEYS.live }); assert.equal(other.ok, false); assert.match(other.said, /stopped[^]*doesn't know this key/); assert.equal(other.s.seen.length, 1, 'one look, and then nothing is made'); assert.ok(other.s.seen.every(r => r.money === 'test')); assert.equal(other.s.orders('live').length, 0);
  const none = await tried({ key: '' }); assert.match(none.wrong, /square-sandbox-key/); assert.equal(none.s.seen.length, 0);
});
test("it says where Square answers otherwise, by the field's name and never by what's in it", async () => {
  const change = said => { const o = said.order ?? said.related_resources?.orders?.[0]; if (o) { o.ticket_name = 'SECRETWORD'; o.created_at = 17; delete o.total_service_charge_money; } if (said.payment) said.payment.status = 'COMPLETED'; if (said.refund) said.refund.status = 'COMPLETED'; };
  const { ok, said } = await tried({ on: twisted('/v2/', change) }); assert.match(said, /Where Square answers otherwise/); assert.match(said, /related_resources\.orders\[\]\.created_at: a text here, a number there/); assert.match(said, /total_service_charge_money\.amount: isn't there/); assert.match(said, /only there: .*ticket_name/); assert.match(said, /refund\.status: PENDING here, COMPLETED there/); assert.ok(!said.includes('SECRETWORD')); assert.equal(ok, true, said);
  const no = await tried({ on: (req, work) => req.method === 'PUT' ? Response.json({ errors: [{ category: 'INVALID_REQUEST_ERROR', code: 'BAD_REQUEST', detail: 'SECRETWORD', field: 'order.state' }] }, { status: 400 }) : work() }); assert.equal(no.ok, false); assert.match(no.said, /Square said 400 BAD_REQUEST for order\.state to PUT \/v2\/orders\/\(id\)$/m); assert.match(no.said, /PUT \/v2\/orders\/\(id\): 200 here, 400 there/); assert.ok(no.said.split('\n').length < 12, no.said); assert.ok(!no.said.includes('SECRETWORD'));
  assert.deepEqual(differences(new Map([['GET x', new Map([['a', 'a text'], ['state', 'OPEN']])]]), new Map([['GET x', new Map([['a', 'a text'], ['state', 'OPEN']])]])), []);
});
test('when something is wrong it says so, says no for all of it, and leaves nothing open', async () => {
  for (const [why, how, says] of [['a payment that never completes', { on: twisted('/v2/payments', said => { said.payment.status = 'APPROVED'; }) }, /stopped {2}.*paid/i], ['a page somewhere else', { on: twisted('payment-links', said => { said.payment_link.url = 'https://pay.example/x'; }) }, /stopped {2}.*page[^]*till-not-that/], ['money of another country', { change: s => { s.place.currency = 'CAD'; } }, /stopped {2}.*dollars/], ['an order that nobody can open', { on: (req, work) => req.method === 'PUT' ? Response.json({ errors: [{ category: 'INVALID_REQUEST_ERROR', code: 'BAD_REQUEST' }] }, { status: 400 }) : work() }, /stopped {2}.*refused[^]*couldn't be opened/], ['nobody there', { on: down }, /stopped {2}/]]) {
    const { s, ok, said } = await tried(how); assert.equal(ok, false, why); assert.match(said, says, why); if (how.on !== down) assert.ok(s.orders().every(o => o.state === 'CANCELED' || s.payments().some(p => p.order_id === o.id)), `${why}: ${states(s)}`);
  }
});
test('from the command line it takes the key out of its file, and says how it went', t => {
  const home = mkdtempSync(join(tmpdir(), 'detour-')); t.after(() => rmSync(home, { recursive: true, force: true }));
  for (const what of ['agent', 'answers', 'edge', 'gate', 'server', 'shared', 'test/square.mjs', 'test/pen.mjs', 'package.json', 'model/key.mjs', 'model/job.mjs', 'model/rules.mjs', 'model/make']) cpSync(join(ROOT, what), join(home, what), { recursive: true });
  writeFileSync(join(home, 'web.mjs'), `import { square } from './test/square.mjs'; const s = square({ keys: ${JSON.stringify(KEYS)} }); globalThis.fetch = s.send; process.on('exit', () => console.log('ASKED ' + s.seen.length + ' ' + s.seen.filter(r => r.money !== 'test').length));`);
  const run = (...args) => { const r = spawnSync(process.execPath, ['--import', join(home, 'web.mjs'), join(home, 'edge/till.mjs'), ...args], { encoding: 'utf8', timeout: 60_000 }), said = r.stdout + r.stderr; for (const key of Object.values(KEYS)) assert.ok(!said.includes(key)); assert.doesNotMatch(said, /file:/); return { code: r.status, said, asked: /ASKED (\d+ \d+)/.exec(said)[1] }; }, put = (name, text, mode = 0o600) => { mkdirSync(join(home, '.runtime'), { recursive: true }); writeFileSync(join(home, '.runtime', name), text); chmodSync(join(home, '.runtime', name), mode); };
  const idle = run(); assert.equal(idle.code, 1); assert.match(idle.said, /node edge\/till\.mjs --try/); assert.equal(idle.asked, '0 0'); const none = run('--try'); assert.equal(none.code, 1); assert.match(none.said, /square-sandbox-key/); assert.equal(none.asked, '0 0'); assert.ok(!existsSync(join(home, '.runtime')), 'and it makes nothing');
  put('square-sandbox-key', `${KEYS.test}\n`, 0o644); const open = run('--try'); assert.match(open.said, /chmod 600 \//); assert.equal(open.asked, '0 0'); put('square-sandbox-key', `${KEYS.test}\n`); const good = run('--try'); assert.equal(good.code, 0, good.said); assert.match(good.asked, /^[1-9]\d* 0$/);
  put('square-live-key', KEYS.test); const same = run('--try'); assert.equal(same.code, 1); assert.match(same.said, /for real money/); assert.equal(same.asked, '0 0'); assert.equal(readFileSync(join(home, '.runtime/square-sandbox-key'), 'utf8'), `${KEYS.test}\n`);
});
