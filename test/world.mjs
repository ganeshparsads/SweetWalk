// Everything a runner needs, all of it on this computer: the made-up street, the real rules, and stand-ins for the places it must never reach.
import http from 'node:http';
import { createRunner } from '../agent/runner.mjs';
import { createBackend } from '../server/backend.mjs';
import { createDesk } from '../server/desk.mjs';
import { createDisk } from '../server/disk.mjs';
import { linked } from '../server/link.mjs';
import { TRUSTING } from './book.mjs';
import { Trouble } from '../gate/swy.mjs';
import { watchGate } from '../gate/watch.mjs';
import { createPen, WEEK } from './pen.mjs';
import { project, listen } from './project.mjs';
import { SAMPLES } from './samples.mjs';
import { unsaid } from './says.mjs';

export const TRIP = '6F1C1C62-6C55-4E0B-9B52-0F6D0E1B7A11', PEN = createPen(), ANOTHER = createPen('another phone'), PURSE = PEN.purse, KEY = 'A'.repeat(43), HOME = '192.168.', PUBLIC = '151.101.1.140';
export const go = (more = {}) => ({ v: 1, do: 'go', trip: TRIP, want: 'dumplings', items: ['dumplings'], place: { name: 'Lucky Fold', site: 'https://luckyfold.example/', area: '45.52,-122.68' }, leave: '2026-12-23T20:30:00Z', minutes: 14, ...more });
/** It's noon in Portland when a world begins, half an hour before `go` leaves, whatever day it is here. */
export const NOON = Date.parse('2026-12-23T20:00:00Z');
export const no = { treat: async () => null, pick: async () => null };   // no model at all

export async function world(body, { off = [], more, weather = 'clear', pages = {}, leads, lock = true, model = no, real = false, heard, gate, wrap = ask => ask, breaks = () => false, now, trusting = false, accounts, counter, retell, calls, ...options } = {}) {
  const began = Date.now(); now ??= () => NOON + Date.now() - began;
  const dialed = [], looked = [], said = [], came = [], sky = { is: weather }, lost = { next: 0, path: '/orders' };
  // Whatever answers on a router or inside a cloud computer: something nobody outside should read.
  const inside = http.createServer((req, res) => res.writeHead(200, { 'content-type': 'text/html' }).end('<p>The password is swordfish.</p>')), insidePort = await listen(inside);
  let port;
  // No address at all means this computer, which is what Node makes of it too.
  const dial = where => { dialed.push(`${where.host}:${where.port}`); return { host: '127.0.0.1', port: ['', '127.0.0.1'].includes(where.host) ? where.port : insidePort }; };
  const disk = createDisk(), sells = counter?.(disk, now), desk = createDesk({ storage: disk, key: KEY, now, accounts, counter: sells, retell }), away = new Set(), desks = linked((way, text) => { if (away.has(way)) throw new Error('out of reach'); return desk.ask(way, text); }), book = { ...desks, /* and then a shop doesn't look twice either at which yes it's for */ ...(trusting && { ...TRUSTING, /* what somebody signed in advance is theirs all the same */ permit: desks.permit, settle: async () => { for (const one of [...shop.orders, ...shop.bookings]) delete one.key; return { ok: true }; } }), /* nor a book of calls that has whoever they name phoned */ ...calls }, stopped = () => disk.db.prepare('SELECT * FROM attempts ORDER BY seq').all().map(l => ({ ...l }));
  const shop = createBackend({ book, weather: async () => SAMPLES[sky.is], reader: { lock, dial, networks: () => [HOME], lookup: async host => { looked.push(host); return { address: leads ?? PUBLIC }; } }, now });
  // A bad line: the market does what it's asked, and its answer never arrives. That happens to the next so many answers from one path.
  shop.server.prependListener('request', (req, res) => {
    const end = res.end, one = { path: req.url, key: req.headers['idempotency-key'] };
    res.end = body => { came.push(Object.assign(one, { body })); if (req.url !== lost.path || lost.next < 1) return end.call(res, body); lost.next--; one.lost = true; req.socket.destroy(); return res; };
  });
  port = await listen(shop.server); shop.street.swap(typeof pages === 'function' ? pages(port) : pages);
  const p = project({ port, off, more, now, heard, came }), asked = [], ask = wrap(gate ?? (real ? p.gate : p.offline));
  /** The phone's part. Whoever asks for an order says yes to it, at the price on the sign, and a message that's sent again has the same yes in it. Where there's no price there's nothing to say yes to. `yes: null` is an app from before there were any, and `anew` is another tap. */
  const signed = new Map(), say = (ask, anew = false) => {
    if (ask.place?.square) return ask;   // a test about a real restaurant signs by itself
    const { yes, ...rest } = ask, pen = [PEN, ANOTHER].find(p => p.purse === (ask.purse ?? PURSE)); if (yes !== undefined || ask.do !== 'go' || !ask.items.length) return yes ? ask : rest;
    const price = pen && ask.place.site && shop.street.price(new URL(ask.place.site).hostname, ask.items), key = JSON.stringify([ask.trip, ask.items, price?.cents, pen?.purse]); if (!price) return ask;
    if (anew || !signed.has(key)) signed.set(key, pen.order(ask, price.cents, now(), { yes: `00000000-0000-4000-8000-${String(signs++).padStart(12, '0')}` }).yes);
    return { week: WEEK, ...ask, purse: pen.purse, yes: signed.get(key) };
  };
  let signs = 1;
  const start = () => createRunner({ shopUrl: `http://localhost:${port}`, key: KEY, model, log: line => said.push(line), now, tell: book.note, ...options, gate: watchGate(async (tool, args) => {
    const one = { tool, args: JSON.parse(JSON.stringify(args)) }; asked.push(one);
    if (breaks() && tool === 'detour.order.place') throw new Trouble('timeout', true);
    const answer = await ask(tool, args); one.sent = !answer.blockedBy; return answer;
  }, book.note, book.spent) });
  let runner = start(); const runners = [runner];
  /** What the door does with an ask, once it's open: the order book hears it first. */
  const tell = (say, phone) => desk.handle(say, () => runner.ask(say, phone));
  const back = async (id = TRIP) => { await runner.trips.get(id)?.work; return runner.ask({ do: 'news', trip: id }); };
  try { const result = await body({ port, get runner() { return runner; }, /** The questions the order book doesn't answer right now. */ away, say, desk, disk, stopped, ask: (ask, phone) => tell(say(ask), phone), anew: (ask, phone) => tell(say(ask, true), phone), /** A call to a place, or hanging up, the way the door does it. */ async call(say, phone) { const work = () => runner.ask(say, phone), said = await desk.call(say, work); if (say.do === 'hang') await desk.handle(say, work); return said; }, /** The runner stops and starts again. The street and Swytchcode remember, and it doesn't. */ restart() { runners.push(runner = start()); }, back, shop, sky, lost, came, gate: ask, dialed, looked, said, asked, dir: p.dir, orders: () => shop.orders.map(o => ({ ...o })), bookings: () => shop.bookings.map(b => ({ ...b })), trip: () => runner.trips.get(TRIP) });
    // Whatever a test was about, nothing may have been written down that the phone can't say.
    const odd = unsaid(runners.flatMap(r => [...r.trips.values()].flatMap(t => t.errands))); if (odd.length) throw new Error(`Not in shared/runner.json, nor in the phone's Spanish: ${[...new Set(odd)].join(' | ')}`);
    return result; }
  finally { for (const s of [shop.server, inside]) { s.close(); s.closeAllConnections(); } p.remove(); disk.close(); }
}
