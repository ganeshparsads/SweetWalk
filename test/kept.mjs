// The whole system on this computer: the phone's sealed asks, the Worker, its objects with their real SQLite, and in the container what edge/start.mjs really starts. Swytchcode's own tester judges the rules.
import http from 'node:http';
import { createModel } from '../agent/model.mjs';
import { newKey } from '../answers/server.mjs';
import front from '../edge/inside.mjs';
import { outside, start, strict } from '../edge/start.mjs';
import { createShops } from '../server/backend.mjs';
import { createStreet } from '../server/street.mjs';
import { cloud } from './cloud.mjs';
import { createPhone } from './phone.mjs';
import { listen, project } from './project.mjs';
import { square } from './square.mjs';
import { KEY } from './theirs.mjs';
import { SAMPLES } from './samples.mjs';
import { PEN, TRIP, go } from './world.mjs';

// It's always about noon in here, on this computer's clock and on the shop's. Between 3:16 and 4:00 at night a trip in half an hour gets there on another day, and then nothing that's on "today" is on.
// A made-up shop goes by the sun where it stands, and in the evening it has no table left. So it stands wherever noon is when a test begins, and stays there.
const east = at => 12 - new Date(at).getUTCHours(), real = east(Date.now()); process.env.TZ = `Etc/GMT${real > 0 ? '-' : '+'}${Math.abs(real)}`;
let stands = null; const place = () => { const now = Date.now(); if (!stands || Math.abs(now - stands.since) > 1800_000) stands = { since: now, area: `45.52,${Math.min(east(now) * 15, 179).toFixed(2)}` }; return { name: 'Lucky Fold', site: 'https://luckyfold.example/', area: stands.area }; };

export const off = { v: 1, do: 'off', trip: TRIP }, news = { v: 1, do: 'news', trip: TRIP }, stop = { v: 1, do: 'stop', trip: TRIP }, at = ms => `${new Date(Date.now() + ms).toISOString().slice(0, 19)}Z`, soon = () => ({ leave: at(1800_000), place: place() }), look = () => go({ ...soon(), items: [] });
/** A yes to dumplings at the price on the sign, given just now, and one to a table for two, at a time they have. */
export const tap = more => PEN.order(go({ ...soon(), ...more }), 950, Date.now()), book = (starts = at(7200_000)) => PEN.book(go(soon()), { starts }, Date.now());
export const PHONE = 'DECAFBAD-0000-4000-8000-00000000CAFE';
/** Whatever an object sends to Square goes to the pretend one that knows its key, and to nobody if there's none. So no test can get to the real one. */
const squares = new Map(), web = globalThis.fetch;
/** The same goes for the map, the list of places, Ticketmaster, the weather service, Apple, Google and Facebook, Retell, and Square's list of real restaurants, which takes no key. A test that wants one of them brings its own, by name. */
export const SELLERS = 'connect.squareup.com/v2/mcp/cash-app'; export const LISTED = 'overturemaps-us-west-2.s3.us-west-2.amazonaws.com'; const others = new Map(), OTHERS = ['data.openstreetmap.us', LISTED, 'app.ticketmaster.com', 'api.weather.gov', 'appleid.apple.com', 'www.googleapis.com', 'www.facebook.com', 'api.retellai.com', SELLERS];
globalThis.fetch = (url, init) => { const to = String(url?.url ?? url), all = new URL(to), hostname = all.host + all.pathname === SELLERS ? SELLERS : all.hostname; if (OTHERS.includes(hostname)) { if (!others.has(hostname)) throw new Error('Nobody asks the real one from here'); return others.get(hostname)(to, init); } if (!/^https?:\/\/[^/]*square/.test(to)) return web(url, init); const s = squares.get(init?.headers?.authorization?.slice(7)); if (!s) throw new Error('Nobody asks the real Square from here'); return s.send(to, init); };
const free = async () => { const s = http.createServer(), port = await listen(s); await new Promise(ok => s.close(ok)); return port; }, never = new Promise(() => {});

/** The pages came too late for this trip, which says nothing about what breaks when. */
export class TooLate extends Error {}
/** Lets the container die at every step there is, six trips at a time, and says what came of each: `dying(nth)` gives the step and how it ended, or nothing when a trip got to its end without an `nth` step.
 *  On a computer with too much to do a page now and then comes later than a trip waits for it. Such a trip has no table to hold, or ends early. So whoever didn't get to a step goes again, and it takes three such trips to say that there's no such step. */
export async function steps(dying) {
  const all = []; let next = 0, end = Infinity;
  const once = async (nth, last) => { try { return await dying(nth); } catch (e) { if (last || !(e instanceof TooLate)) throw e; } };
  await Promise.all(Array.from({ length: 6 }, async () => { while (next < end) { const nth = next++; for (let n = 0; n < 3 && !all[nth] && nth < end; n++) { const r = await once(nth, n === 2); if (r) all[nth] = r; } if (!all[nth]) end = Math.min(end, nth); } }));
  return Object.fromEntries(all.slice(0, end));
}

/** What Swytchcode counted stays through every sleep, as it does in its workspace. What the made-up shops sold is gone when their container is, unless they're `lasting`, as real shops are.
 *  `till` puts a pretend Square behind it, and `beside` what stands in for the map and the like. `heard` is every answer the container got from outside.
 *  `cut` hears of every step the container takes that anybody outside notices, before and after it. When it says true, the container is dead, right there. */
export async function kept(body, { token = 'swy_key_made_up', help, own, mail, post, counted = async () => false, weather = 'clear', lasting = false, till = false, vars = {}, cut = () => false, model, pages = () => ({}), reader, more, beside = {}, ...options } = {}) {
  const RUNNER_KEY = newKey(), ANSWERS_KEY = newKey(), OWNER_KEY = newKey(), up = [], asked = [], heard = [], sky = { is: weather }, keys = { test: `pretend-square-${newKey()}`, live: `pretend-real-${newKey()}` }, s = till ? square({ now: () => Date.now(), keys }) : null, env = { AT: 'cloud', RUNNER_KEY, ANSWERS_KEY, OWNER_KEY, SWYTCHCODE_TOKEN: token, ...mail, ...(till && { SQUARE_TEST_KEY: `${keys.test}\n` }), ...vars, ...(help && { ADAPTION_KEY: `${KEY}\n` }), ...(own && { OWN: own }), KNOCKS: { limit: async () => ({ success: true }) } };
  const street = createStreet({ days: [0, 1, 2, 3, 4, 5, 6] }), shops = lasting ? createShops() : undefined, p = project({ port: () => up.at(-1)?.market ?? 1, more, now: () => Date.now() });
  const c = cloud({ env, post, ...options, serve: async ({ env: { RUNNER_KEY: runnerKey, SWYTCHCODE_TOKEN } }) => {
    const it = { market: await free(), stop: () => { if (it.over) return; it.over = true; it.one.close(); } }; up.push(it); street.swap(pages(it.market));
    const passes = async step => { if (!it.over && cut(step)) await c.sleep(); if (it.over) await never; }, watched = work => async (what, ...rest) => { await passes(`before ${what}`); const r = await work(what, ...rest); await passes(`after ${what}`); return r; };
    // A made-up name leads where Cloudflare was told that it does, and nowhere without that.
    const send = (url, init) => { const to = c.log.findLast(l => l.intercepts === new URL(url).hostname)?.to; if (!to) throw new Error('no such name'); return to.fetch(new Request(url, init), env).then(async r => { heard.push(await r.clone().text()); return r; }); };
    it.one = await start({ runnerKey, ports: [it.market, 0], weather: async () => SAMPLES[sky.is], market: { street, shops, reader }, ask: watched(outside(send)), model: model ?? createModel({ inner: true, log: () => {}, ...(!help && { patience: { treat: 1, pick: 1, trick: 1 } }) }), gate: strict({ token: SWYTCHCODE_TOKEN, gate: watched((tool, body) => { asked.push(tool); return p.offline(tool, body); }), counted }), now: () => Date.now() });
    return Object.assign(it, { orders: it.one.orders, bookings: it.one.bookings, port: it.one.door.address().port });
  } });
  for (const [name, answers] of Object.entries(beside)) others.set(name, answers); Object.assign(env, c.space); if (s) for (const key of Object.values(keys)) squares.set(key, s);
  const phone = createPhone({ url: '', key: RUNNER_KEY, phone: PHONE }), owner = createPhone({ url: '', key: OWNER_KEY }), through = async (path, type, body, headers) => front.fetch(new Request(`https://detour.example${path}`, { method: 'POST', body, headers: { 'content-type': type, ...headers } }), env);
  const knock = bytes => through('/runner', 'application/octet-stream', bytes), asks = phone => async say => { const { id, bytes } = phone.sealed(say), r = await knock(bytes); return r.status === 200 ? phone.opened(Buffer.from(await r.arrayBuffer()), id) : null; }, ask = asks(phone);
  const back = async (trip = TRIP) => { let n; do { n = await ask({ ...news, trip }); await new Promise(ok => setTimeout(ok, 20)); } while (n?.state === 'out'); return n; };
  const starts = () => c.log.filter(l => l.started).length, sold = kind => [...new Set(up.flatMap(u => u[kind] ?? []))];
  try { return await body({ ...c, env, s, keys, heard, phone, owner, knock, ask, tell: asks(owner), back, starts, up, asked, sky, street, /** What the shops sold, whichever container they were in. */ orders: () => sold('orders'), bookings: () => sold('bookings'), answer: (m, key = ANSWERS_KEY) => through('/answers', 'application/json', JSON.stringify(m), key && { authorization: `Bearer ${key}` }), /** What Retell sends, from outside like everybody. */ report: (body, mark, type = 'application/json') => through('/calls', type, body, mark && { 'x-retell-signature': mark }) }); } finally { await c.close(); up.forEach(u => u.stop()); p.remove(); Object.values(keys).forEach(key => squares.delete(key)); Object.keys(beside).forEach(name => others.delete(name)); }
}
