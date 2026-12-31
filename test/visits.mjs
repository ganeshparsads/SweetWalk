// The page for tricks the whole way at Cloudflare: the front, its door, the object that counts, and the door of the container. The same cases run on this computer and in Cloudflare's own runtime, with the SQLite that's there (try.test.mjs, workerd.test.mjs).
// All of it is what ships, but for the container. Here that's only a door, which opens what's sealed for it and says that every trick is done.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { BROWSER, createLink } from '../agent/sealed.mjs';
import { SCRIPT, STYLE } from '../edge/board.mjs';
import front, { Runner } from '../edge/inside.mjs';
import { TRICK, WEB, createRoom } from '../server/room.mjs';
import { DAY, KEY, NOON } from './book.mjs';
import { id, trick } from './play.mjs';

const HERE = '203.0.113.77', ELSEWHERE = '198.51.100.7', TRY = 'https://detour.example/try', other = letter => letter.repeat(43);

/** `heard` is what the container was asked. */
export function visits(storage) {
  const heard = [], link = createLink(KEY, { remembered: true }), is = { running: false };
  const door = async (_, { body } = {}) => { const ask = body && link.open(Buffer.from(body)); if (!ask) return new Response(null, { status: 404 }); heard.push(ask); return new Response(link.answer(ask.id, { trip: ask.say.trip, state: 'done', page: '', had: [], tried: [], live: false })); };
  const container = { get running() { return is.running; }, images: { base: 'an image' }, start() { is.running = true; }, async destroy() { is.running = false; }, async setInactivityTimeout() {}, async interceptOutboundHttp() {}, getTcpPort: () => ({ fetch: door }) };
  const env = { AT: 'cloud', RUNNER_KEY: KEY, OWNER_KEY: other('B'), ANSWERS_KEY: other('C'), SWYTCHCODE_TOKEN: 'swy_key_made_up', KNOCKS: { limit: async () => ({ success: true }) } };
  const runner = new Runner({ storage, container, exports: {}, blockConcurrencyWhile: work => work() }, env); env.CLOUD_RUNNER = { getByName: () => ({ fetch: (url, init) => runner.fetch(new Request(url, init)) }) };
  return {
    heard, page: lang => front.fetch(new Request(TRY, { headers: { 'cf-connecting-ip': HERE, 'accept-language': lang } }), env),
    ask: async (say, from = HERE) => { const r = await front.fetch(new Request(TRY, { method: 'POST', headers: { 'cf-connecting-ip': from, 'content-type': 'application/json', 'sec-fetch-site': 'same-origin' }, body: JSON.stringify(say) }), env); return r.ok ? r.json() : r.status; },
  };
}

export const CASES = {
  async 'the page comes in both languages, and its policy knows its script and its style'(storage) {
    const it = visits(storage); for (const lang of ['en', 'es']) {
      const r = await it.page(lang), html = await r.text(), policy = r.headers.get('content-security-policy'); assert.equal(r.status, 200); assert.ok(html.includes(`<html lang="${lang}"`));
      for (const text of [SCRIPT, STYLE]) assert.ok(html.includes(text) && policy.includes(`'sha256-${createHash('sha256').update(text).digest('base64')}'`));
    }
  },
  async 'a signed trick gets to the container and its answer comes back, and everything else stays out'(storage) {
    const it = visits(storage), say = trick({ trick: 'candle' }), told = await it.ask(say); assert.deepEqual([told.trip, told.state], [say.trip, 'done']); assert.deepEqual(it.heard.map(h => [h.phone, h.say]), [[BROWSER, say]], 'and nobody says who played it');
    assert.equal((await it.ask({ ...say, trip: id() })).state, 'none', 'a yes is for one trip'); assert.equal((await it.ask({ v: 1, do: 'trick', trip: id() })).state, 'none', 'nobody has heard of that one'); assert.equal(await it.ask({ v: 1, do: 'practice' }), 404); assert.equal(it.heard.length, 1);
  },
  async 'one visitor plays a hundred a day, and then hears that it is enough'(storage) {
    const it = visits(storage), one = async from => (await it.ask(trick({ trick: 'candle' }), from)).state; for (let n = 0; n < WEB.each; n++) assert.equal(await one(), 'done');
    assert.equal(await one(), 'enough'); assert.equal(await one(ELSEWHERE), 'done'); assert.equal(it.heard.length, WEB.each + 1);
  },
  async 'who it was is a fingerprint that nobody can make again the next day, and then only the sums are left'(storage) {
    let at = NOON; const room = createRoom({ storage, now: () => at }), rows = table => storage.sql.exec(`SELECT * FROM ${table}`).toArray().length, mine = room.visitor(HERE); assert.match(mine, /^[\da-f]{64}$/); assert.equal(room.visitor(HERE), mine); assert.notEqual(room.visitor(ELSEWHERE), mine); assert.equal(room.visitor('2001:db8:1:2:3::4'), room.visitor('2001:db8:1:2:ffff::9'));
    for (const [who, kind] of [[mine, 'web'], ['a phone', 'trick']]) assert.deepEqual(room.trick(id(), who, kind), { plays: true, live: true }); assert.deepEqual([room.used(), room.used(true)], [{ day: 2 * TRICK, month: 2 * TRICK }, { day: TRICK, month: TRICK }]);
    at += DAY; assert.deepEqual([room.used(), room.used(true)], [{ day: 0, month: 2 * TRICK }, { day: 0, month: TRICK }]); assert.equal(rows('guests'), 0); assert.notEqual(room.visitor(HERE), mine); assert.equal(rows('salts'), 1);
  },
};
