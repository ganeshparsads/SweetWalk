// What Cloudflare keeps for you when the runner lives there: the runner in a container of its own, what it has let through, the order book, the till and the log, what places say about themselves, the help it gets from Adaption, and the tallies.
// The container reads strangers' pages, so it's the part that somebody could take over. That's why the order book, the till with the shop's key, and the log are out here, and why everything it says about them is taken for a stranger's word.
// Nothing here writes a log, and nothing here can be reached except through the doors in worker.mjs.
import { createHash } from 'node:crypto';
import { isAnswer, lockedWith, tallyOf } from '../answers/answer.mjs';
import { createChooser } from '../agent/choose.mjs';
import { WHERE, createBoth } from '../agent/hosted.mjs';
import { BROWSER, FRESH, createAsker, createLink } from '../agent/sealed.mjs';
import { createSeat } from '../agent/seat.mjs';
import { canTake, isAsk, isReady } from '../agent/shapes.mjs';
import { createWisher } from '../agent/wish.mjs';
import { Unsent } from '../gate/unsent.mjs';
import { network } from '../server/address.mjs';
import { createCounter, stateOf } from '../server/counter.mjs';
import { createDesk } from '../server/desk.mjs';
import { createMap } from '../server/map.mjs';
import { createPlaces } from '../server/overture.mjs';
import { liveWeather } from '../server/nws.mjs';
import { createSellers } from '../server/sellers.mjs';
import { readiness } from '../server/ready.mjs';
import { createShelf } from '../server/shelf.mjs';
import { createTickets } from '../server/tickets.mjs';
import { answers } from './beta.mjs';
import { NUMBERS } from './friends.mjs';
import { hello } from './hello.mjs';
import { createLetters } from './letter.mjs';
import { written } from './privacy.mjs';
import { cards } from './shown.mjs';
import { TRY, createTry } from './try.mjs';
import worker, { CALLS, MARK, nothing, upTo } from './worker.mjs';

/** What friends leave each other, and who would like to try the app early. Each is an object of its own. Nothing in this file has anything to do with the first, and the second only hears from here what the owner asked. */
export { Boxes } from './friends.mjs';
export { Beta } from './beta.mjs';

const DOOR = 8790, STAYS = 2 * 3600_000, WAKES = 11_000, SOON = 60_000, MODEL = 'model.internal', BOOK = 'book.internal', POST = 'post.internal', VISITS = 'visits.internal', ONE = 'the one', DAY = 86_400_000;
/** The most Adaption's help may cost, in credits: in a day, and in all. */
const CAPS = { day: 2, all: 50 };
/** Cloudflare puts an address on everything a Worker sends. On what an object like the one below sends it's always the free one, which Adaption turns away. On what the front of a Worker sends it's your own domain, and that gets in.
 *  So with a domain of your own, what the object asks Adaption goes round by the front. Only the object can: the pass is made from Adaption's key, which nobody outside has, and the way leads to Adaption and nowhere else. */
const ROUND = '/round', LONGEST = 65_536, pass = key => createHash('sha256').update(`round ${key}`).digest('base64url'), trimmed = (env, name) => (env[name] ?? '').trim(), secret = env => trimmed(env, 'ADAPTION_KEY');
const round = env => env.OWN ? (_, { headers, ...init }) => fetch(`https://${env.OWN}${ROUND}`, { ...init, headers: { ...headers, authorization: `Bearer ${pass(secret(env))}` } }) : undefined;

/** Nobody in a browser knocks more often than a phone may, and all of them together only get through to the object below in a few lines, each as long as one phone's. So a flood from many places fills the lines, and never the object that the phones need too. Somebody who knocks without end is only in the way of their own line. */
const LINES = 8, often = async (env, key) => (await env.KNOCKS.limit({ key: `try ${key}` })).success, lineOf = from => createHash('sha256').update(network(from)).digest()[0] % LINES;
/** The page where anybody can try to trick the helper, in a browser. What's asked there goes to the object, under a name that only this can use, along with the address it came from. The address goes no further than that. */
const tries = env => createTry({
  calm: from => often(env, network(from)), reads: async () => secret(env) ? 'adaption' : 'rules', code: env.CODE_URL, card: cards(env),
  play: async (say, from) => { if (!await often(env, `line ${lineOf(from)}`)) return null; const r = await env.CLOUD_RUNNER.getByName(ONE).fetch(`http://${VISITS}/`, { method: 'POST', body: JSON.stringify({ say, from }), signal: AbortSignal.timeout(12_000) }); return r.ok ? r.json() : null; },
});

export default {
  async fetch(request, env) {
    const { protocol, hostname, pathname, search } = new URL(request.url), key = secret(env); if (pathname === TRY && env.AT === 'cloud') return tries(env)(request);
    if (pathname !== ROUND) return worker.fetch(request, env);
    if (!key || hostname !== env.OWN || search || protocol !== 'https:' || request.method !== 'POST' || !lockedWith(pass(key))(request.headers.get('authorization'))) return nothing();
    try {
      const body = await upTo(LONGEST, request.body); if (!body?.length) return nothing();
      const headers = Object.fromEntries(['content-type', 'accept', 'user-agent'].map(name => [name, request.headers.get(name) ?? ''])), r = await fetch(WHERE, { method: 'POST', redirect: 'manual', signal: AbortSignal.timeout(20_000), headers: { ...headers, authorization: `Bearer ${key}` }, body }), later = r.headers.get('retry-after');
      return new Response(r.body, { status: r.status, headers: { 'content-type': 'application/json', 'cache-control': 'no-store', ...(later && { 'retry-after': later }) } });
    } catch { return nothing(); }
  },
  /** A letter to an address of ours that Cloudflare was told to bring here. */
  email: hello,
};
const pause = ms => new Promise(ok => setTimeout(ok, ms));
/** Alerts go out by email once there's a key for the project that can send one and nothing else (mail/), and an address. Sending takes Swytchcode's program, so another object like the one below does it, with a container of its own that lives for that one email. The runner's container has neither the key nor a way to it. */
const mail = env => trimmed(env, 'MAIL_TOKEN') && trimmed(env, 'ALERT_TO') ? async said => { const r = await env.CLOUD_RUNNER.getByName('the post').fetch(`http://${POST}/`, { method: 'POST', body: JSON.stringify(said) }); if (!r.ok) throw new Unsent(await r.text()); } : null;

/** The runner. There's one, with one container. A sealed ask wakes it, and two hours after the last one it sleeps and forgets what it was doing. What somebody said yes to and what came of it is kept out here.
 *  A note that asks for help choosing is opened and answered right here, and so is what somebody typed. Both go to nobody but Adaption, and the container sleeps through them. The note isn't written down. What a wish means is kept for whoever types the same next, without who asked. It sleeps through a phone that asks how to pay, too, and never hears of the page.
 *  It also sleeps through a phone that asks what a few places say about themselves, as long as all of it is known. The container only hears of a website that somebody has to read. */
export class Runner {
  #ctx; #env; #link; #owner; #say; #choose; #wish; #seat; #book; #cards; #counter; #asker; #ready = false; #waking = null;
  constructor(ctx, env) {
    const { sql } = ctx.storage; this.#ctx = ctx; this.#env = env;
    for (const table of ['used (nonce TEXT PRIMARY KEY, at INTEGER)', 'made (container TEXT)', 'spent (day TEXT PRIMARY KEY, credits REAL)', 'kept (print TEXT PRIMARY KEY, text TEXT, until INTEGER)']) sql.exec(`CREATE TABLE IF NOT EXISTS ${table}`);
    // The bill is in here because a limit that starts again after every sleep is no limit.
    const book = { spent: day => { const all = sql.exec('SELECT day, credits FROM spent').toArray(); const sum = rows => rows.reduce((n, r) => n + r.credits, 0); return { day: sum(all.filter(r => r.day.startsWith(day))), all: sum(all) }; }, add: (day, credits) => { sql.exec('INSERT INTO spent VALUES (?, ?) ON CONFLICT (day) DO UPDATE SET credits = credits + excluded.credits', day, credits); } };
    const kept = { get: (print, at) => sql.exec('SELECT text FROM kept WHERE print = ? AND until > ?', print, at).toArray()[0]?.text ?? null, set: (print, text, until) => { sql.exec('INSERT OR REPLACE INTO kept VALUES (?, ?, ?)', print, text, until); this.#by(until); } };
    const { help: say, tricks: fooled } = env.ADAPTION_KEY ? createBoth({ key: env.ADAPTION_KEY, book, caps: CAPS, send: round(env) }) : { help: null };
    this.#say = say; this.#choose = createChooser(say); this.#wish = createWisher({ say, storage: ctx.storage }); this.#seat = say && createSeat({ say, fooled, kept });
    // How long it stays is forgotten whenever this object starts again, and the container isn't.
    if (ctx.container.running) ctx.blockConcurrencyWhile(() => ctx.container.setInactivityTimeout(STAYS));
  }
  /** The order book, the till, the accounts and the log. Their tables make themselves the first time, and stay through every deploy. The shop's key is used here and nowhere else. A person's number is scrambled with the owner's key, which no app and no container has. Our numbers at Google and Facebook, and the way to send a code by email, are here only when somebody put them there, and each is one more way to sign in. A call to a place takes a key at Retell and the number of our own phone, and both stay out here (server/calls.mjs). Real money takes a key of its own, and somebody who switched it on (open.mjs). */
  get #desk() { const e = this.#env; return this.#book ??= createDesk({ storage: this.#ctx.storage, key: e.RUNNER_KEY, now: () => Date.now(), send: mail(e), square: { keys: { test: trimmed(e, 'SQUARE_TEST_KEY'), live: trimmed(e, 'SQUARE_LIVE_KEY') }, live: e.MONEY === 'live' }, accounts: { secret: e.OWNER_KEY, send: fetch, google: trimmed(e, 'GOOGLE_CLIENT'), facebook: trimmed(e, 'FACEBOOK_APP'), mail: createLetters(e), sign: { key: e.SIGN_KEY, id: e.SIGN_KEY_ID, team: e.APPLE_TEAM } }, counter: this.#sells, help: this.#say, retell: { key: trimmed(e, 'RETELL_KEY'), agent: trimmed(e, 'RETELL_AGENT'), number: trimmed(e, 'RETELL_NUMBER'), phone: trimmed(e, 'CALL_PHONE'), zone: trimmed(e, 'CALL_ZONE'), hook: e.OWN ? `https://${e.OWN}${CALLS}` : '' } }); }
  /** The real restaurants that sell through Square, and what's on their menus. Nobody asks Square anything until somebody has switched it on, and only the last of three states can make a cart (server/counter.mjs). The container has no part in it. */
  get #sells() { const { storage } = this.#ctx, state = stateOf(trimmed(this.#env, 'SQUARE_SHOPS')); return this.#counter ??= createCounter({ storage, state, sellers: createSellers({ carts: state === 'order' }), townOf: liveWeather().town, later: work => this.#ctx.waitUntil?.(work), tell: said => this.#desk.note(said) }); }
  /** What places say about themselves, kept for a while. The map, the list of places and Ticketmaster are asked right from here, because nothing a stranger writes can change where those questions go, and Ticketmaster's key stays here. Strangers' websites are only ever read in the container. */
  get #shelf() { const key = trimmed(this.#env, 'TICKETMASTER_KEY'); return this.#cards ??= createShelf({ storage: this.#ctx.storage, read: asked => this.#desk.reads(() => this.#read(asked)), map: createMap(), overture: createPlaces(), tickets: key ? createTickets({ key }) : null, counter: this.#sells, later: work => this.#ctx.waitUntil?.(work), tell: said => this.#desk.note(said) }); }
  /** Whether an app that leads here may go to Apple, and what's missing if not. */
  get #readiness() { const e = this.#env, has = name => Boolean(trimmed(e, name)); return readiness({ contact: Boolean(written(e.CONTACT)), account: ['SIGN_KEY', 'SIGN_KEY_ID', 'APPLE_TEAM'].every(has), practice: has('SQUARE_TEST_KEY') && e.MONEY !== 'live' }); }
  /** What has had its time goes, whether or not anybody asks again: what was read about public pages, what places said about themselves, a yes nobody acted on, entries, lines of the log. And an alert that's due goes out. */
  async alarm() {
    const { sql } = this.#ctx.storage; sql.exec('DELETE FROM kept WHERE until <= ?', Date.now()); const next = [sql.exec('SELECT min(until) AS until FROM kept').toArray()[0].until, await this.#desk.wake(), this.#shelf.tidy(), this.#wish.tidy(), this.#sells.tidy()].filter(Boolean);
    // A page that nobody paid on is closed on time. Everything else can wait for a minute.
    const due = this.#desk.due(), late = next.length ? Math.max(Math.min(...next), Date.now() + SOON) : Infinity, at = Math.min(late, due ? Math.max(due, Date.now() + 1000) : Infinity); if (at < Infinity) await this.#by(at);
  }
  /** An object has one alarm, so it's set for whatever comes first. */
  async #by(at) { const { storage } = this.#ctx, set = await storage.getAlarm(); if (set === null || at < set) await storage.setAlarm(at); }

  /** A minute from now somebody looks what there is to do, or sooner when a call can't wait that long. */
  async #soon() { await this.#by(Math.min(Date.now() + SOON, Math.max(this.#desk.due() ?? Infinity, Date.now() + 1000))); }

  /** What a phone asks, the first time an ask that's really from one comes by, and otherwise null. The container forgets what it has opened when it sleeps, so that's remembered here, for as long as an ask could still be fresh. Nonsense doesn't wake anybody.
   *  What's sealed with the owner's key, which no app and no container has, is the owner's. */
  #first(bytes) {
    const now = Date.now(), { sql } = this.#ctx.storage, opened = work => { try { return work().open(bytes); } catch { return null; } }; let ask = opened(() => this.#link ??= createLink(this.#env.RUNNER_KEY, { remembered: true })), isOwner = false;
    if (!ask) isOwner = Boolean(ask = opened(() => this.#owner ??= createLink(this.#env.OWNER_KEY, { remembered: true }))); if (!ask) return null;
    sql.exec('DELETE FROM used WHERE at < ?', now - 2 * FRESH);
    return sql.exec('INSERT OR IGNORE INTO used VALUES (?, ?) RETURNING nonce', bytes.subarray(0, 12).toString('hex'), now).toArray().length === 1 ? { ...ask, isOwner } : null;
  }

  /** A deploy doesn't restart a container, so one that was made from something older has to go first.
   *  One that was put in place again goes too, even when it's the same: Swytchcode looks for newer rules once a day, and one that starts looks right away. */
  async #start() {
    const { container: c, storage: { sql }, exports } = this.#ctx, { RUNNER_KEY, SINCE = '' } = this.#env, SWYTCHCODE_TOKEN = trimmed(this.#env, 'SWYTCHCODE_TOKEN'), image = c.images.base;
    const recipe = createHash('sha256').update([image, RUNNER_KEY, SWYTCHCODE_TOKEN, SINCE].join('\n')).digest('hex');
    if (c.running && sql.exec('SELECT container FROM made').toArray()[0]?.container !== recipe) await c.destroy();
    if (!c.running) {
      this.#ready = false; sql.exec('DELETE FROM made'); sql.exec('INSERT INTO made VALUES (?)', recipe);
      for (const [name, to] of [[MODEL, exports.ModelProxy], [BOOK, exports.BookProxy]]) await c.interceptOutboundHttp(name, to);   // these two names. Everything else goes out as it is
      c.start({ image, instance: 'basic', enableInternet: true, env: { RUNNER_KEY, SWYTCHCODE_TOKEN } });
      await c.setInactivityTimeout(STAYS);
    }
    return this.#open();
  }
  /** Wakes it once for everybody who waits for it. */
  #awake() { return this.#waking ??= this.#start().finally(() => { this.#waking = null; }); }
  /** Has the container read a few websites. It's asked the way a phone asks for anything, through the same door and sealed with the same key, and no phone can ask for this (agent/shapes.mjs). What it answers is a stranger's word (server/shelf.mjs), and not a long one. */
  async #read(asked) {
    const { sealed, opened } = this.#asker ??= createAsker(this.#env.RUNNER_KEY), { id, bytes } = sealed({ v: 1, do: 'read', ...asked }), r = await this.#knock(bytes), said = r.ok ? await upTo(LONGEST * 8, r.body) : null; return said && opened(Buffer.from(said), id);
  }
  /** The door says no to anything that isn't an ask, and only a door that's open can say so. */
  async #open() {
    const { container: c } = this.#ctx;
    for (const until = Date.now() + WAKES; !this.#ready && c.running && Date.now() < until; this.#ready || await pause(50)) try { this.#ready = (await c.getTcpPort(DOOR).fetch('http://container/', { signal: AbortSignal.timeout(1000) })).status === 404; } catch {}
    return this.#ready;
  }

  async fetch(request) {
    // Only the two proxies below ask for the first two names, the object that sends an email for the third, and the page for tricks for the last. What comes from outside is always called detour (see worker.mjs).
    const { hostname, pathname } = new URL(request.url); if (hostname === MODEL) return this.#seat ? this.#seat(request) : new Response(null, { status: 503 });
    if (hostname === BOOK) { const said = await this.#desk.ask(pathname.slice(1), await request.text()); await this.#by(Date.now() + SOON); return said ? Response.json(said) : nothing(); }
    if (hostname === POST) return this.#post(await request.text());
    if (hostname === VISITS) { const { say, from } = await request.json(), told = await this.#visits(say, from); return told ? Response.json(told) : nothing(); }
    // What Retell says about a call. It's a stranger's until its mark says otherwise, and it's read byte for byte, because that's what the mark is made from.
    if (pathname === CALLS) { const is = await this.#desk.report(Buffer.from(await request.arrayBuffer()).toString(), request.headers.get(MARK)); if (is) await this.#soon(); return is ? new Response(null, { status: 204 }) : nothing(); }
    const body = Buffer.from(await request.arrayBuffer()), ask = this.#first(body); if (ask?.isOwner) { const { do: what } = ask.say ?? {}, said = what === 'log' ? await this.#log(ask.say) : what === 'alert' ? await this.#alert(ask.say) : what === 'beta' ? await answers(ask.say, this.#env) : null; return said ? new Response(this.#owner.answer(ask.id, said)) : nothing(); }
    if (ask?.say?.do === 'choose') { const answer = await this.#choose(ask.say); return answer ? new Response(this.#link.answer(ask.id, answer)) : nothing(); }
    if (ask?.say?.do === 'wish') { const answer = await this.#wish.ask(ask.say), next = answer && this.#wish.tidy(); if (next) await this.#by(next); return answer ? new Response(this.#link.answer(ask.id, answer)) : nothing(); }
    // Before an app goes to Apple, somebody asks whether this server is fit for that (ios/ci_scripts/understood.mjs).
    if (isReady(ask?.say)) return new Response(this.#link.answer(ask.id, this.#readiness));
    if (!ask || !isAsk(ask.say)) return nothing();
    const can = canTake(ask.say); if (can) return new Response(this.#link.answer(ask.id, can));
    if (ask.say.do === 'pay') { await this.#by(Date.now() + SOON); return new Response(this.#link.answer(ask.id, await this.#desk.pay(ask.say))); }
    // A call to a place. How one stands is said out here, and only a new one wakes the container, so Swytchcode is asked. Whoever hangs up isn't kept waiting for that.
    if (['call', 'hang'].includes(ask.say.do)) { const work = async () => { const r = await this.#knock(body); return r.ok ? (this.#asker ??= createAsker(this.#env.RUNNER_KEY)).opened(Buffer.from(await r.arrayBuffer()), ask.id) : null; }, all = this.#desk.call(ask.say, work); this.#ctx.waitUntil?.(all); const said = await all; await this.#soon(); if (ask.say.do === 'hang') this.#ctx.waitUntil?.(this.#desk.handle(ask.say, work).catch(() => {})); return new Response(this.#link.answer(ask.id, said)); }
    // Who signed in is only known out here, and the container sleeps through it. What was wrong with an ask is in the log, and whoever sent it gets the answer that nonsense gets.
    if (ask.say.do === 'me') { await this.#by(Date.now() + SOON); const said = await this.#desk.me(ask.say); return said ? new Response(this.#link.answer(ask.id, said)) : nothing(); }
    // Which ways to sign in there are here. An app shows those and no other.
    if (ask.say.do === 'ways') return new Response(this.#link.answer(ask.id, this.#desk.ways()));
    // What somebody does is only kept out here, and so is what the coach makes of it. The alarm looks at midnight, which says no more than the day.
    if (ask.say.do === 'coach') { const said = await this.#desk.coach(ask.say); await this.#by((Math.floor(Date.now() / DAY) + 1) * DAY); return said ? new Response(this.#link.answer(ask.id, said)) : nothing(); }
    // Whether the helper may order by itself is between the phone and the book. The container sleeps through it.
    if (ask.say.do === 'permit') { const said = this.#desk.permit(ask.say); await this.#by(Date.now() + SOON); return said ? new Response(this.#link.answer(ask.id, said)) : nothing(); }
    // At midnight what has had its time goes. Set for any other time, the alarm would say when somebody asked.
    // Menus go at the full hour, and that says no more than the hour.
    if (['cards', 'sellers'].includes(ask.say.do)) { const said = ask.say.do === 'cards' ? await this.#shelf.ask(ask.say) : await this.#sells.near(ask.say); await this.#by(Math.min((Math.floor(Date.now() / DAY) + 1) * DAY, this.#sells.tidy() ?? Infinity)); return new Response(this.#link.answer(ask.id, said)); }
    // That there's no room for practice or a trick is said right here too, and what they use is counted where a sleep doesn't forget it (server/room.mjs).
    const told = this.#desk.turnsAway(ask.say, ask.phone); if (told) return new Response(this.#link.answer(ask.id, told));
    // The order book hears it first, as it was sealed on the phone. Whatever comes of it, a minute later somebody looks what there is to do: tell the owner, or let something go.
    await this.#by(Date.now() + SOON);
    return this.#desk.handle(ask.say, () => this.#knock(body));
  }
  /** To the container with a sealed ask, once it's awake. */
  async #knock(body) {
    if (!await this.#awake()) return nothing();
    return this.#ctx.container.getTcpPort(DOOR).fetch('http://container/runner', { method: 'POST', headers: { 'content-type': 'application/octet-stream' }, body });
  }
  /** A trick from the page. In a browser there's nothing to seal it with, because the page has no key and never hears of one. So it's sealed here, and who it's from isn't in it. */
  async #visits(say, from) {
    await this.#by(Date.now() + SOON); const { sealed, opened } = createAsker(this.#env.RUNNER_KEY, { phone: BROWSER });
    return this.#desk.visits(say, from, async ask => { const { id, bytes } = sealed(ask), r = await this.#knock(bytes); return r.ok ? opened(Buffer.from(await r.arrayBuffer()), id) : null; });
  }
  /** The log, and beside its first page how many phones were woken for the coach. Those numbers are kept where the phones are (friends.mjs), and where none ever hung there's nothing to say. */
  async #log(say) {
    const said = this.#desk.read(say); if (!said || say.since || !this.#env.CLOUD_FRIENDS) return said;
    const wakes = await this.#env.CLOUD_FRIENDS.getByName('the one').fetch(`http://${NUMBERS}/`).then(r => r.ok ? r.json() : null).catch(() => null); return wakes?.hangs || wakes?.sent ? { ...said, wakes } : said;
  }
  /** The owner tries whether an email from here arrives. It can take longer than anybody waits for an answer, so it's begun here, and asked about until it's over. Whatever waited for the mail to work goes a minute later. */
  async #alert({ id }) { const said = this.#desk.tries(id, work => this.#ctx.waitUntil?.(work)); await this.#by(Date.now() + SOON); return said; }
  /** One email, from a container that's told the mail's key and the address and nothing else, and that's gone when the email is. If it doesn't go, the answer is one word that says why (gate/unsent.mjs). */
  async #post(said) {
    const { container: c } = this.#ctx; if (c.running) await c.destroy(); this.#ready = false;
    c.start({ image: c.images.base, instance: 'basic', enableInternet: true, entrypoint: ['node', 'edge/post.mjs'], env: { SWYTCHCODE_TOKEN: trimmed(this.#env, 'MAIL_TOKEN'), ALERT_TO: trimmed(this.#env, 'ALERT_TO') } });
    const no = why => new Response(new Unsent(why).why, { status: 502 });
    try { if (!await this.#open()) return no('start'); const r = await c.getTcpPort(DOOR).fetch('http://container/', { method: 'POST', body: said }); return r.ok ? new Response(null, { status: 204 }) : no(await r.text()); } finally { await c.destroy(); }
  }
}

/** The private answers. Only the tallies are kept: not who sent one, not when, not from where. There's no way to ask for them. */
export class Tallies {
  #sql; #knows;
  constructor(ctx, env) { this.#sql = ctx.storage.sql; this.#knows = lockedWith(env.ANSWERS_KEY); this.#sql.exec('CREATE TABLE IF NOT EXISTS tallies (name TEXT PRIMARY KEY, yes INTEGER, no INTEGER)'); }
  async fetch(request) {
    let m; try { m = await request.json(); } catch {}
    if (!this.#knows(request.headers.get('authorization')) || !isAnswer(m)) return nothing();
    this.#sql.exec('INSERT INTO tallies VALUES (?, ?, ?) ON CONFLICT (name) DO UPDATE SET yes = yes + excluded.yes, no = no + excluded.no', tallyOf(m), +m.a, +!m.a);
    return new Response(null, { status: 204 });
  }
}

/** What the container sees behind a name that only means something in there. What it asks goes to the object above, which has the bill, Adaption's key, the shop's, the order book and the log. The container has none of them. */
const leading = to => ({
  async fetch(request, { CLOUD_RUNNER }) {
    const { method } = request, { pathname } = new URL(request.url);
    try { return await CLOUD_RUNNER.getByName(ONE).fetch(`http://${to}${pathname}`, { method, ...(method === 'POST' && { body: await request.text() }) }); } catch { return new Response(null, { status: 503 }); }
  },
});
export const ModelProxy = leading(MODEL), BookProxy = leading(BOOK);
