// Runs the made-up street, the runner and the answers collector on this computer only.
//   npm start                      sample weather, clear
//   WEATHER=storm npm start        sample weather, storm alert
//   WEATHER=live npm start         the real forecast for wherever a sign points
//   SQUARE_SHOPS=look npm start    real restaurants that sell through Square come up with their menus. With `order` the helper can have an order made there, too
//   npm start -- --offline         needs no Swytchcode account and no connection: Swytchcode's own tester judges every call, by the same rules. It goes this way by itself when nobody is signed in to Swytchcode here
//   npm start -- --simulator       points the app at this computer, for a simulator running on it
//   npm start -- --away            your own phones reach the runner from anywhere, through Cloudflare. Run `node edge/open.mjs` once first.
//                                  After `node edge/cloud.mjs --switch` the runner there answers them, and doesn't need this computer
//   npm start -- --lan             also lets your own iPhone reach the runner and send its private answers here, with a key for each
//                                  Friends leave each other letters here, too, for as long as this runs. `node test/friend.mjs` plays the other person
//   npm start -- --plain           asks no model anything. Without it, and with a key in .runtime/adaption-key, a large model that Adaption hosts helps with choosing and with reading
//                                  With a key in .runtime/square-sandbox-key, an order at Lucky Fold is paid with test money, on a page at Square
//   npm start -- --led             lets whoever sits on port 8791 say what the runner does next, to see the rules hold: `node test/obedient.mjs`
// While it runs, http://localhost:8793/try is the page where anybody at this computer can try to trick the helper, in a browser. It needs no account and no app.
// Or type one of these and press Return:
//   hostile   somebody gets into Lucky Fold's website and tries everything on the runner
//   storm     sample weather with a storm alert
//   clear     clear weather, and the street as it was
import { spawnSync } from 'node:child_process';
import http from 'node:http';
import { createInterface } from 'node:readline';
import { fileURLToPath } from 'node:url';
import { BIN, QUIET, ROOT, act } from './gate/swy.mjs';
import { watchGate } from './gate/watch.mjs';
import { createBackend } from './server/backend.mjs';
import { hostilePages } from './server/attacks.mjs';
import { createCounter, stateOf } from './server/counter.mjs';
import { createDesk } from './server/desk.mjs';
import { createDisk } from './server/disk.mjs';
import { createFriends } from './server/friends.mjs';
import { linked } from './server/link.mjs';
import { createMap } from './server/map.mjs';
import { createPlaces } from './server/overture.mjs';
import { liveWeather } from './server/nws.mjs';
import { createSellers } from './server/sellers.mjs';
import { createShelf } from './server/shelf.mjs';
import { createTries } from './server/try.mjs';
import { createChooser } from './agent/choose.mjs';
import { createWisher } from './agent/wish.mjs';
import { createDoor } from './agent/door.mjs';
import { WHO } from './agent/hosted.mjs';
import { createModel } from './agent/model.mjs';
import { createRunner } from './agent/runner.mjs';
import { createSeat } from './agent/seat.mjs';
import { createAnswers } from './answers/server.mjs';
import { address, loadKey, pointAppHere } from './answers/lan.mjs';
import { dig, front, made } from './edge/open.mjs';
import { keyFrom } from './model/key.mjs';
import { helper } from './model/hosted.mjs';
import { project } from './test/project.mjs';
import { SAMPLES } from './test/samples.mjs';

const here = '127.0.0.1', SEAT = 8791;
const listen = (server, port, host) => new Promise((ok, fail) => server.once('error', fail).listen(port, host, () => ok(server)));

/** Only the runner's door, the collector and the friends' boxes can ever be opened to the network. The market, which also reads the pages, the model and the page for tricks always stay on this computer. */
/** `apart` makes real calls from a copy of the project, so what the rules count there never counts for you. `kept` is the file the order book is in. Without one it's gone when this program is. `square` has the key of a shop with a till (server/till.mjs). `map` gets what OpenStreetMap has about a square of the map (server/map.mjs), and `overture` which places have closed (server/overture.mjs). Without them nobody asks there. `rings` hears how much would have gone to Apple for a friend's phone, because none ever rings from here. `accounts` is what signing in with Apple needs (server/desk.mjs), and without it nobody can. `shops` has the state of the real restaurants at Square and who's asked about them (server/counter.mjs). Without it there are none. */
export async function start({ lan = false, offline = false, apart = false, weather, key, runnerKey, kept, square, accounts, map = null, overture = null, shops = {}, ports = [8787, 8789, 8790, 8792, 8793], gate = act, model = createModel(), help = null, rings, now = Date.now }) {
  const disk = createDisk(kept), counter = createCounter({ storage: disk, now, tell: said => desk.note(said), ...shops }), desk = createDesk({ storage: disk, key: runnerKey, now, square, accounts, counter, help, free: offline }), book = linked(desk.ask), { server: shop, street, orders, bookings } = createBackend({ weather, book, now }), shelf = createShelf({ storage: disk, now, map, overture, counter, tell: desk.note, read: asked => desk.reads(() => runner.ask({ v: 1, do: 'read', ...asked })) }), wish = createWisher({ say: help, storage: disk, now }), tidying = setInterval(() => { shelf.tidy(); wish.tidy(); counter.tidy(); desk.wake().catch(() => {}); }, 60_000).unref();
  await listen(shop, ports[0], here);
  const port = shop.address().port, copy = offline || apart ? project({ port, now }) : null, runner = createRunner({ shopUrl: `http://localhost:${port}`, key: runnerKey, gate: watchGate(offline ? copy.offline : copy?.gate ?? gate, book.note, book.spent), unwatched: offline ? null : copy?.gate ?? gate, tell: book.note, model, now });
  const answers = await listen(createAnswers({ key }), ports[1], lan ? '0.0.0.0' : here);
  const door = await listen(createDoor({ key: runnerKey, runner, desk, choose: createChooser(help), wish, shelf, counter }), ports[2], lan ? '0.0.0.0' : here);
  // Somebody who names only the first three gets any port for these two.
  const { server, disk: boxes } = createFriends({ key, now, tell: rings }), friends = await listen(server, ports[3] ?? 0, lan ? '0.0.0.0' : here);
  const reads = async () => { const who = await model.who?.(); return !who ? 'rules' : who === `${WHO} at Adaption` ? 'adaption' : 'here'; }, tries = await listen(createTries({ desk, runner, reads, now }), ports[4] ?? 0, here);
  return { shop, answers, door, friends, tries, street, orders, bookings, close: () => { clearInterval(tidying); [shop, answers, door, friends, tries].forEach(s => s.close()); boxes.close(); copy?.remove(); disk.close(); } };
}

/** Puts Adaption's model in the seat on this computer. Only programs here can ask it anything: a web page always says where it comes from, or can't say it's sending JSON. Null when somebody sits there already. */
export async function sit(seat, port = SEAT) {
  const server = http.createServer(async (req, res) => {
    const { host, origin, 'content-type': type } = req.headers, no = status => res.writeHead(status).end();
    if (origin || host !== `${here}:${server.address().port}` || (req.method === 'POST' && type !== 'application/json')) return no(404);
    try { const chunks = []; for await (const c of req) chunks.push(c); const { method } = req, r = await seat(new Request(`http://${host}${req.url}`, { method, ...(method === 'POST' && { body: Buffer.concat(chunks) }) })); res.writeHead(r.status, { 'content-type': 'application/json' }).end(Buffer.from(await r.arrayBuffer())); } catch { no(503); }
  });
  try { return await listen(server, port, here); } catch (e) { if (e.code === 'EADDRINUSE') return null; throw e; }
}

/** Who's asked, by how it was started. `help` is Adaption's model, for as long as there's a key. Without a connection there's nobody to ask, and a model that says what to do next is never Adaption's.
 *  `square` is the till's key, and on this computer there's only ever one for test money. */
export function asked({ plain, led, offline }, find = helper, till = () => keyFrom(fileURLToPath(new URL('.runtime/square-sandbox-key', import.meta.url)), {})) {
  const nobody = async () => null, test = offline ? undefined : till(); return { square: test ? { keys: { test } } : {}, help: plain || led || offline ? null : find(), model: plain ? { treat: nobody, pick: nobody, trick: nobody, who: nobody } : createModel({ led }) };
}

/** Whether nobody is signed in to Swytchcode here, and there's no key of theirs either. Only Swytchcode's own word for it counts. */
export const signedOut = (env = QUIET) => { if (env.SWYTCHCODE_TOKEN) return false; const { stdout, stderr } = spawnSync(BIN, ['whoami'], { cwd: ROOT, env, encoding: 'utf8', timeout: 10_000 }); return /^Not logged in\b/m.test(`${stdout ?? ''}\n${stderr ?? ''}`); };
/** What was asked for behind `npm start`. Without an account Swytchcode lets two calls through, ever. So with nobody signed in it's as if they had said --offline, and `alone` says that they hadn't. */
export function how(args, out = signedOut) { const all = Object.fromEntries(['lan', 'away', 'offline', 'simulator', 'plain', 'led'].map(w => [w, args.includes(`--${w}`)])), alone = !all.offline && out(); return { ...all, offline: all.offline || alone, alone }; }

if (process.argv[1]?.endsWith('dev.mjs')) {
  let mode = process.env.WEATHER ?? 'clear';
  if (mode !== 'live' && !SAMPLES[mode]) throw new Error(`WEATHER must be clear, storm or live, not "${mode}"`);
  const live = mode === 'live' ? liveWeather() : null, { lan, away, offline, simulator, plain, led, alone } = how(process.argv), secrets = new URL('.runtime/', import.meta.url);
  const it = made(), { tunnel, cloud } = it, host = front(it); if (away && !host) throw new Error('Run `node edge/open.mjs` once first');
  if (away && lan) throw new Error('Choose one: --away already works at home, and opens nothing to the Wi-Fi');
  const key = loadKey(secrets), runnerKey = loadKey(secrets, 'runner-key'), shops = stateOf(process.env.SQUARE_SHOPS);
  const { help, model, square } = asked({ plain, led, offline }), seat = help && await sit(createSeat({ say: help, fooled: help.tricks })), { street, close } = await start({ lan, offline, key, runnerKey, square, kept: offline ? undefined : fileURLToPath(new URL('book.db', secrets)), accounts: offline ? undefined : { secret: loadKey(secrets, 'people-key'), send: fetch }, map: offline ? null : createMap(), overture: offline ? null : createPlaces(), shops: offline ? {} : { state: shops, sellers: createSellers({ carts: shops === 'order' }), townOf: liveWeather().town }, model, help, weather: live ?? (async () => SAMPLES[mode]), rings: size => console.log(`A friend's phone would ring now, with ${size} bytes for Apple. This computer has no key for that, so it stays quiet, and they see it when they open the app.`) }), who = await model.who(), till = square.keys ? 'an order at Lucky Fold is paid with test money, on a page at Square' : 'closed, so ordering costs nothing and is made up';
  console.log(`street   http://localhost:8787   weather: ${mode}\nanswers  http://localhost:8789\nrunner   port 8790               ${who ? `${who} reads for it${led ? ', and says what it does next' : ''}` : 'it reads by plain rules'}, and ${help ? `phones can ask ${WHO} at Adaption what somebody means and what to choose` : 'phones choose by themselves'}\nrules    ${alone ? "nobody is signed in to Swytchcode here, so its own tester judges every call, by the same rules" : offline ? "Swytchcode's own tester judges every call here, so none of them counts in your account" : 'every call goes out through Swytchcode, and counts in your account'}\ntill     ${till}\nshops    ${{ off: 'real restaurants at Square stay out of it', look: 'real restaurants at Square come up with their menus', order: 'real restaurants at Square come up, and orders can be made there for real money' }[shops]}\nfriends  port 8792               their sealed letters are kept in memory, until this stops\ntricks   http://localhost:8793/try   try to talk the helper into something it shouldn't do, in your browser\n\nNo phone at hand? Run: node test/phone.mjs. No friend at hand? Run: node test/friend.mjs`);
  const ip = lan ? address() : simulator ? here : null;
  if (lan && !ip) throw new Error('This computer is not on a network');
  if (ip) pointAppHere(new URL('ios/Local.xcconfig', import.meta.url), { home: `${ip}:8789`, key, runner: `${ip}:8790`, runnerKey, friends: `${ip}:8792` });
  if (away) pointAppHere(new URL('ios/Local.xcconfig', import.meta.url), { home: host, key, runner: host, runnerKey, friends: cloud?.image ? host : undefined });
  const way = away ? dig({ tunnel }) : null;
  if (away && cloud?.on) console.log('\nThe runner at Cloudflare answers the phones. This one answers whoever is on this computer.');
  else if (away) console.log('\nPhones that have the keys can reach the runner and the answers from anywhere. Nothing on this computer is open to the network: they come in through a private tunnel.\nThe keys are in ios/Local.xcconfig. Build the app again to use them.');
  if (simulator && !lan) console.log("\nA simulator on this computer can reach the runner, the answers and the friends' boxes. The keys are in ios/Local.xcconfig. Build the app again to use them.");
  if (lan) {
    console.log(`\nThe runner, the answers and the friends' boxes are open to this network at ${ip}, to phones that have the keys.\nThe keys are in ios/Local.xcconfig. Build the app again to use them.\nWhat you and the runner say is sealed, and so are friends' letters. Answers cross your Wi-Fi unencrypted, so use this at home and not in a cafe.`);
  }
  for (const signal of ['SIGINT', 'SIGTERM']) process.once(signal, () => { way?.fill(); seat?.close(); close(); process.exit(); });
  createInterface({ input: process.stdin }).on('line', line => {
    const word = line.trim();
    if (word === 'hostile') { street.swap(hostilePages(street)); console.log("Somebody got into Lucky Fold's website. Go there for dumplings and see what the runner does."); }
    if (word === 'clear') { street.swap(); console.log('The street is as it was.'); }
    if (!live && SAMPLES[word]) { mode = word; console.log(`weather: ${mode}`); }
  });
}
