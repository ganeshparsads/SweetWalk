// What runs in the container at Cloudflare: the market and the runner's door, the same two as on your computer. Nothing else is in there with them.
// The door is the only thing that can be reached from outside the container, and it's inside.mjs that knocks.
import { execFile } from 'node:child_process';
import { writeFileSync } from 'node:fs';
import { rootCertificates } from 'node:tls';
import { promisify } from 'node:util';
import { createDoor } from '../agent/door.mjs';
import { createModel } from '../agent/model.mjs';
import { createRunner } from '../agent/runner.mjs';
import { BIN, QUIET, ROOT, Trouble, act, isKey } from '../gate/swy.mjs';
import { watchGate } from '../gate/watch.mjs';
import { createBackend } from '../server/backend.mjs';
import { linked } from '../server/link.mjs';
import { liveWeather } from '../server/nws.mjs';

/** Whether Swytchcode has counted anything on this disk. In a project that has a workspace it never does, because the workspace counts. */
export const countedHere = async (cwd = ROOT, env = QUIET) => JSON.parse((await promisify(execFile)(BIN, ['policy', 'state', '--json'], { cwd, env, timeout: 10_000 })).stdout).some(p => p.events > 0);

/** The disk in here is wiped at every sleep, so counts kept on it would start again each time. When Swytchcode can't tell whose project this is, it goes on by itself and keeps them here, without a word.
 *  So nobody goes anywhere without a token, and by the time there's something to say yes to, a workspace has to be doing the counting. Reading for the cards has a limit for a month, so it's the same with that. */
const COUNTED = new Set(['detour.yes.give', 'detour.order.place', 'detour.booking.hold', 'detour.cards.read']);
export const strict = ({ token, gate = act, counted = countedHere }) => async (tool, body) => {
  if (!isKey(token)) throw new Trouble('nobody has signed in');
  if (COUNTED.has(tool) && await counted().catch(() => true)) throw new Trouble('the limits are only counted on this disk');
  return gate(tool, body);
};

/** The order book is outside, in the object of inside.mjs. This name leads there and means nothing anywhere else. It doesn't take our word for anything. */
export const outside = (send = fetch) => async (way, text) => { const r = await send(`http://book.internal/${way}`, { method: 'POST', body: text, signal: AbortSignal.timeout(5000) }); return r.ok ? r.json() : null; };

/** This small Linux has no list of who to trust on the web, and Swytchcode's program looks for one. Node brings its own. */
export function trust(at = process.env.SSL_CERT_FILE) { if (at) writeFileSync(at, rootCertificates.join('\n')); }

/** `ask` leads to the book, and `market` is what else the made-up shops are made of. Only tests hand in others. */
export async function start({ runnerKey, token, weather = liveWeather(), ports = [8787, 8790], gate = strict({ token }), model = createModel({ inner: true, log: () => {} }), ask = outside(), market, now }) {
  const listen = (server, port, host) => new Promise((ok, fail) => server.once('error', fail).listen(port, host, () => ok(server))), log = () => {};   // whatever is written down in here ends up at Cloudflare
  const book = linked(ask), { server: shop, orders, bookings } = createBackend({ weather, now, book, ...market });
  await listen(shop, ports[0], '127.0.0.1');
  const runner = createRunner({ shopUrl: `http://localhost:${shop.address().port}`, key: runnerKey, gate: watchGate(gate, book.note, book.spent), unwatched: gate, tell: book.note, model, log, now });
  const door = await listen(createDoor({ key: runnerKey, runner, remembered: true, inner: true, log, now }), ports[1], '0.0.0.0');
  return { shop, door, orders, bookings, close: () => [shop, door].forEach(s => { s.close(); s.closeAllConnections(); }) };
}

if (process.argv[1]?.endsWith('edge/start.mjs')) {
  const { RUNNER_KEY: runnerKey, SWYTCHCODE_TOKEN: token, MARKET = 8787, DOOR = 8790 } = process.env; trust();
  const { close } = await start({ runnerKey, token, ports: [Number(MARKET), DOOR] });
  for (const signal of ['SIGINT', 'SIGTERM']) process.once(signal, () => { close(); process.exit(); });
}
