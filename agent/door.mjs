// The runner's one door. Your phone knocks here with a sealed ask, over your own Wi-Fi or through edge/worker.mjs. Anything else gets the same empty answer,
// so nobody can find out what was wrong with it.
import http from 'node:http';
import { createChooser } from './choose.mjs';
import { BROWSER, createLink } from './sealed.mjs';
import { canTake, isAsk, isRead } from './shapes.mjs';
import { createWisher } from './wish.mjs';

const LIMIT = 8192, PATIENCE = 8000;
/** What Swytchcode heard of a trick is for the page in a browser, which shows it (edge/board.mjs). No phone does, and an answer that's longer than all others would tell whoever listens what it's about. */
const plain = (answer, phone) => { if (phone === BROWSER || !answer?.heard) return answer; const { heard, ...rest } = answer; return rest; };

/** `desk` has the order book, when it's in this program (server/desk.mjs). It hears every ask before the runner does, and what's paid at Square and who signed in only it can speak about. At Cloudflare it's outside, and has heard it already.
 *  `choose` helps with choosing, and `wish` says what somebody means (wish.mjs). Both are answered here, where the ask is unsealed, and the runner never hears of them. `shelf` has what places say about themselves (server/shelf.mjs), and `counter` the restaurants that sell through Square (server/counter.mjs), when those are in this program too.
 *  `inner` is for the door in the container, which only the object around it can reach. That one keeps the shelf, so it may ask for websites to be read, and nobody else can. */
export function createDoor({ key, runner, desk = { handle: (say, work) => work() }, choose = createChooser(null), wish = createWisher(), shelf = null, counter = null, now = Date.now, remembered = false, inner = false, patience = PATIENCE, log = console.error }) {
  const link = createLink(key, { now, remembered }), most = inner ? 2 * LIMIT : LIMIT;   // the calendars of eight websites come along
  const server = http.createServer({ headersTimeout: 3000, requestTimeout: 4000, connectionsCheckingInterval: 500, maxHeaderSize: 4096 }, async (req, res) => {
    const no = () => { if (!res.headersSent && !res.destroyed) res.writeHead(404, { connection: 'close' }).end(); };
    if (req.method !== 'POST' || req.url !== '/runner' || req.headers['content-type'] !== 'application/octet-stream') return no();
    const chunks = []; let size = 0, timer;
    try {
      for await (const c of req) { chunks.push(c); size += c.length; if (size > most) return no(); }
      const ask = link.open(Buffer.concat(chunks));
      if (!ask) return no();
      if (!isAsk(ask.say) && !(inner && isRead(ask.say))) { log("Your phone asked for something that isn't in shared/runner.json"); return no(); }
      const can = canTake(ask.say); if (can) return res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, can));
      if (ask.say.do === 'choose') return res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, await choose(ask.say)));
      if (ask.say.do === 'wish') return res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, await wish.ask(ask.say)));
      if (ask.say.do === 'cards') return shelf ? res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, await shelf.ask(ask.say))) : no();
      if (ask.say.do === 'sellers') return counter ? res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, await counter.near(ask.say))) : no();
      if (ask.say.do === 'pay') return desk.pay ? res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, await desk.pay(ask.say))) : no();
      if (ask.say.do === 'me') { const said = await desk.me?.(ask.say); return said ? res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, said)) : no(); }
      if (ask.say.do === 'call' || ask.say.do === 'hang') { const work = () => runner.ask(ask.say, ask.phone), said = desk.call ? await desk.call(ask.say, work) : await work(); if (desk.call && ask.say.do === 'hang') desk.handle(ask.say, work).catch(() => {}); return res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, said)); }
      if (ask.say.do === 'ways') return desk.ways ? res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, desk.ways())) : no();
      if (ask.say.do === 'coach') { const said = await desk.coach?.(ask.say); return said ? res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, said)) : no(); }
      if (ask.say.do === 'permit') { const said = desk.permit?.(ask.say); return said ? res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, said)) : no(); }
      const told = desk.turnsAway?.(ask.say, ask.phone); if (told) return res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, told));
      // Ordering can take a while. Then the phone gets what there is, and asks for news later.
      const soon = new Promise(ok => { timer = setTimeout(() => ok(runner.ask({ v: 1, do: ask.say.do === 'trick' ? 'trick' : 'news', trip: ask.say.trip }, ask.phone)), patience); });
      const work = desk.handle(ask.say, () => runner.ask(ask.say, ask.phone)), answer = await Promise.race(ask.say.trip ? [work, soon] : [work]);
      res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(link.answer(ask.id, plain(answer, ask.phone)));
    } catch (e) { if (!req.destroyed || req.complete) log(`The runner had trouble: ${e.message}`); no(); } finally { clearTimeout(timer); }
  });
  server.maxConnections = 100;
  return server;
}
