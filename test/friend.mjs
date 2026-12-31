// Another person, with this program in place of a phone. It's written from shared/friends.json, and shares no line with the app: when the two understand each other, that file says enough.
//   node test/friend.mjs                 makes a link, for you to open on your phone while `npm start -- --simulator` or `-- --lan` runs
//   node test/friend.mjs 'http://…#…'    says yes to a link your phone made
//   ... --at https://walk.your.domain    the same at Cloudflare. The key is the one the app has, from .runtime
//   NAME=Priya node test/friend.mjs      somebody else than Maya
// Once you're friends, type one of these and press Return:
//   look      what the phone shows Maya
//   food      shows it a walk for good food today. Also: green, friend, shows, books, games
//   sweet     says sweet to the newest walk, or takes it back
//   along     asks the phone along, to dumplings at Lucky Fold tomorrow at 12:10. Any of it can be something else: along coffee at Slow Pour 15:30 45.52310,-122.67650
//   move 13:00, or move 20 for that many minutes later, and off to call it off
//   in        says yes to what the phone asked, and cant says no. It looks every ten seconds, and tells you when there's something new
//   push      writes the last knock into a file, for a simulator: it then rings without any server, and without Apple
//   remove    ends it, empties both boxes and takes down both bells. Without that they're thrown away after 60 days
import { createHash, createPrivateKey, createPublicKey, diffieHellman, generateKeyPairSync, hkdfSync, randomBytes } from 'node:crypto';
import { writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createInterface } from 'node:readline';
import { loadKey } from '../answers/lan.mjs';
import { padded, seal, unseal } from '../agent/sealed.mjs';

export const V = 1, LETTER = 12_288, KNOCK = 1_024, KINDS = ['food', 'green', 'friend', 'shows', 'books', 'games'];
const SAYS = `sweet walk friends ${V}`, PKCS8 = Buffer.from('302e020100300506032b656e04220420', 'hex'), SPKI = Buffer.from('302a300506032b656e032100', 'hex');
export const text = bytes => Buffer.from(bytes).toString('base64url'), bytes = said => Buffer.from(said, 'base64url');

// MARK: Keys

/** A key pair for agreeing on secrets (X25519). `open` is the half that others may see, 32 bytes. */
export function pair(secret) {
  const key = secret ? createPrivateKey({ key: Buffer.concat([PKCS8, secret]), format: 'der', type: 'pkcs8' }) : generateKeyPairSync('x25519').privateKey;
  const open = createPublicKey(key).export({ format: 'der', type: 'spki' }).subarray(-32);
  return { open, agree: theirs => diffieHellman({ privateKey: key, publicKey: createPublicKey({ key: Buffer.concat([SPKI, theirs]), format: 'der', type: 'spki' }) }) };
}
const from = (secret, what, size, salt = '') => Buffer.from(hkdfSync('sha256', secret, salt, what, size));

// MARK: Boxes

/** Where a box is, the word it takes to write or empty it, and what seals the letter in it. Each has a purpose of its own in what it's made from, so none of them leads to another. */
export const box = (secret, what) => ({ at: text(from(secret, `${SAYS}, ${what}, address`, 16)), word: text(from(secret, `${SAYS}, ${what}, word`, 32)), key: from(secret, `${SAYS}, ${what}, key`, 32) });
/** What two friends share, made anew for every friendship: their keys agree on it, the link goes in, and so does who made the link. */
export const between = (agreed, link, maker, guest) => from(agreed, Buffer.concat([Buffer.from(`${SAYS}, friends, `), maker, guest]), 32, link);
/** What seals an answer. Only whoever made the link can work it out, so somebody who finds the link later learns nothing from the answer. */
export const forMaker = (agreed, link, once, maker) => from(agreed, Buffer.concat([Buffer.from(`${SAYS}, answer, key, `), once, maker]), 32, link);
/** Beside each of the two boxes that friends share hangs a bell, with an address, a word and a key of its own. Whoever reads the box hangs their phone on it, and whoever writes in it rings. */
export const bell = (shared, way) => box(shared, `${way}, bell`);
/** What a friendship is called on one's own devices. */
export const nameOf = link => text(from(link, `${SAYS}, link, name`, 8));

// MARK: Letters

/** What a letter is sealed along with: the address of its box, the version and the number. */
export const about = (at, n) => { const b = Buffer.alloc(25); bytes(at).copy(b); b[16] = V; b.writeBigUInt64BE(BigInt(n), 17); return b; };
export const sealed = ({ at, key }, n, say, nonce, size = LETTER) => seal(key, padded(typeof say === 'string' ? say : JSON.stringify({ v: V, n, ...say }), size), about(at, n), nonce);
export function opened({ at, key }, n, letter) { try { const said = JSON.parse(unseal(key, letter, about(at, n))); return said?.v === V && said.n === n ? said : null; } catch { return null; } }
/** An answer has the open half of a key made for it alone in front, so its text is that much shorter. */
export const answered = (at, link, maker, say, once = pair(), nonce) => Buffer.concat([once.open, seal(forMaker(once.agree(maker), link, once.open, maker), padded(typeof say === 'string' ? say : JSON.stringify({ v: V, n: 1, ...say }), LETTER - 32), about(at, 1), nonce)]);
export function answerIn(at, link, mine, letter) { const once = letter.subarray(0, 32); try { return opened({ at, key: forMaker(mine.agree(once), link, once, mine.open) }, 1, letter.subarray(32)); } catch { return null; } }

/** What a knock is about, without saying it. Two about the same invitation have the same, so on a phone the later one takes the place of the first, and nobody else can tell which invitation that is. */
export const topic = ({ key }, id) => text(from(key, `${SAYS}, knock, ${id}`, 16));
/** A knock is sealed like a letter, only smaller: what it's about stands where a letter has its address, and its number is always 1. */
export const knocked = (bell, id, say, nonce) => ({ about: topic(bell, id), knock: sealed({ at: topic(bell, id), key: bell.key }, 1, say, nonce, KNOCK) });
export const knockIn = ({ key }, { about, knock }) => opened({ at: about, key }, 1, knock);

export const print = bytes => createHash('sha256').update(bytes).digest('base64url');

// MARK: Somebody

const DAY = 86_400_000, WAYS = ['maker to guest', 'guest to maker'];
export const dayOf = at => { const d = new Date(at); return [d.getFullYear(), d.getMonth() + 1, d.getDate()].map((n, i) => String(n).padStart(i ? 2 : 4, '0')).join('-'); };
/** The part of a link that no server sees, or null. */
export const secretIn = link => { const said = /^(?:https?:\/\/[^/]+\/friend|sweetwalk:\/\/friend)#([\w-]{43})$/.exec(link)?.[1]; return said ? bytes(said) : null; };

/** An invitation is over once its time has passed, and an answer counts for as long as it was about nearly that time, and about that place. */
const MINUTE = 60, isAhead = now => it => it.meet > now() / 1000, isAbout = (answer, it) => answer.id === it.id && answer.at === it.at && Math.abs(answer.meet - it.meet) <= 10 * MINUTE;
/** What somebody has said to an invitation so far: true, false, or null while they haven't, or not since it moved. */
export const saidTo = (it, answers) => answers.find(a => isAbout(a, it))?.in ?? null;

/** One person with one device. It remembers its friends for as long as the program runs. `send` is the way to the server, for tests that want to look at what goes by. */
export function createFriend({ url, key, name, picture = 0, secret, now = Date.now, send = fetch }) {
  const mine = pair(secret), friends = [], links = [], seen = new Map(); let walks = [];
  /** What the server says, or an error when it says nothing. */
  async function ask(say) {
    const r = await send(`${url}/friends`, { method: 'POST', headers: { 'content-type': 'application/json', authorization: `Bearer ${key}` }, body: JSON.stringify({ v: V, ...say }), signal: AbortSignal.timeout(12_000) });
    if (!r.ok) throw new Error(`The server didn't answer (${r.status})`); return r.json();
  }
  const read = async boxes => boxes.length ? (await ask({ do: 'read', boxes: boxes.map(b => b.at) })).boxes.map(b => b && { n: b.n, letter: bytes(b.letter) }) : [];
  const write = async (b, n, letter, days = 60) => (await ask({ do: 'write', box: b.at, word: b.word, n, letter: text(letter), days })).is, empty = b => ask({ do: 'empty', box: b.at, word: b.word });
  /** A friend, by what the two share. `out` is the box for them, and `into` the one from them. */
  function meet(link, theirs, isMaker) {
    const shared = isMaker ? between(mine.agree(theirs.key), link, mine.open, theirs.key) : between(mine.agree(theirs.key), link, theirs.key, mine.open), [out, into] = (isMaker ? WAYS : WAYS.toReversed()).map(way => box(shared, way));
    // Theirs is the bell beside the box for them, and mine is the one beside the box from them.
    const [theirBell, myBell] = (isMaker ? WAYS : WAYS.toReversed()).map(way => bell(shared, way));
    const friend = { ...theirs, out, into, theirBell, myBell, walks: [], sweet: [], along: [], answers: [], said: { sweet: [], along: [], answers: [] } }; friends.push(friend); return friend;
  }
  /** Everything a friend is shown right now, in place of what was there. If another number got there first, it goes past that one. */
  async function tell(friend) {
    for (let tries = 0; tries < 4; tries++) {
      const [there] = await read([friend.out]), n = Math.max(there?.n ?? 0, seen.get(friend.out.at) ?? 0, Math.floor(now() / DAY) * 1e6) + 1;
      if (await write(friend.out, n, sealed(friend.out, n, { name, picture, walks, ...friend.said })) === 'written') { seen.set(friend.out.at, n); return; }
    }
    throw new Error("Somebody else keeps writing in that box");
  }
  /** Knocks at a friend's, once the letter is there. It says whether Apple took it for a phone of theirs, and null when none hangs on that bell. */
  async function ring(friend, is, { id, for: what, place, meet, zone }) {
    const { about, knock } = friend.last = knocked(friend.theirBell, id, { is, id, for: what, place, meet, zone });
    try { return (await ask({ do: 'ring', box: friend.theirBell.at, word: friend.theirBell.word, about, knock: text(knock) })).is === 'rung'; } catch (e) { if (/\(404\)/.test(e.message)) return null; throw e; }
  }
  /** Leaves the letter with three of each at most, and none whose time has passed. Then it knocks. */
  async function says(friend, is, it) { for (const list of ['along', 'answers']) friend.said[list] = friend.said[list].filter(isAhead(now)).slice(-3); await tell(friend); return ring(friend, is, it); }
  /** Puts something new in the place of what had the same id, at the end. */
  const put = (list, it) => [...list.filter(i => i.id !== it.id), it], asked = (friend, id) => friend.said.along.find(i => i.id === id) ?? friend.said.along.at(-1);
  const known = theirs => ({ key: bytes(theirs.key), name: theirs.name, picture: theirs.picture });
  const me = {
    friends, mine,
    /** Leaves a first letter, and gives out the link to it. */
    async link(at = url) {
      const secret = randomBytes(32), hello = box(secret, 'hello'); await write(hello, 1, sealed(hello, 1, { name, picture, key: text(mine.open) }), 7); links.push(secret); return `${at}/friend#${text(secret)}`;
    },
    /** Who a link is from, without telling anybody. Null once it's used up, or old. */
    async open(link) { const secret = secretIn(link), hello = secret && box(secret, 'hello'), [there] = hello ? await read([hello]) : [], said = there && opened(hello, there.n, there.letter); return said ? { ...known(said), secret } : null; },
    /** Says yes to a link. The first one who does is the friend. */
    async yes(link) {
      const from = await me.open(link); if (!from) return null; const { secret, ...theirs } = from, at = box(secret, 'answer');
      if (await write(at, 1, answered(at.at, secret, theirs.key, { name, picture, key: text(mine.open) }), 7) !== 'written') return null;
      const friend = meet(secret, theirs, false); await tell(friend); await empty(box(secret, 'hello')); return friend;
    },
    /** Sees who has said yes, and what everybody shows. */
    async look() {
      for (const [i, there] of (await read(links.map(l => box(l, 'answer')))).entries()) {
        const secret = links[i], at = box(secret, 'answer'), said = there && answerIn(at.at, secret, mine, there.letter); if (!said) continue;
        const friend = meet(secret, known(said), true); await tell(friend); for (const b of [box(secret, 'hello'), at]) await empty(b); links[i] = null;
      }
      links.splice(0, links.length, ...links.filter(Boolean));
      (await read(friends.map(f => f.into))).forEach((there, i) => {
        const f = friends[i], said = there && there.n >= (seen.get(f.into.at) ?? 0) ? opened(f.into, there.n, there.letter) : null; if (said) seen.set(f.into.at, said.n);
        Object.assign(f, said ? { name: said.name, picture: said.picture, walks: said.walks ?? [], sweet: said.sweet ?? [], asked: said.asked, along: (said.along ?? []).filter(isAhead(now)), answers: said.answers ?? [] } : { walks: [], sweet: [], asked: undefined, along: [], answers: [] });
      });
      return friends;
    },
    /** A walk is its day and its kind. Showing it twice is showing it once. */
    async show(kind, day = dayOf(now())) { walks = [...new Set([...walks, `${day} ${kind}`])]; for (const f of friends) await tell(f); },
    async sweet(friend, walk, isOn = true) { friend.said.sweet = [...friend.said.sweet.filter(w => w !== walk), ...(isOn ? [walk] : [])]; await tell(friend); },
    /** Asks a friend along: what for, where, when, and the time zone there. Like everything below, it comes back with whether their phone rang. */
    async along(friend, { id = text(randomBytes(16)), ...plan } = lunch(now())) { const it = { id, ...plan }; friend.said.asked = dayOf(now()); friend.said.along = put(friend.said.along, it); friend.told = it.meet; return says(friend, 'asks', it); },
    /** Another time. Up to ten minutes from what they were told only the letter says so, and more than that asks again. */
    async move(friend, meet, id) { const it = { ...asked(friend, id), meet }; friend.said.along = put(friend.said.along, it); if (Math.abs(meet - friend.told) <= 10 * MINUTE) { await tell(friend); return undefined; } friend.told = meet; return says(friend, 'moved', it); },
    async off(friend, id) { const it = { ...asked(friend, id), off: true }; friend.said.along = put(friend.said.along, it); return says(friend, 'off', it); },
    /** In, or can't, to what the friend asked last. */
    async answer(friend, isIn, id) { const it = friend.along.find(i => i.id === id) ?? friend.along.at(-1); friend.said.answers = put(friend.said.answers, { id: it.id, in: isIn, meet: it.meet, at: it.at }); return says(friend, isIn ? 'in' : 'cant', it); },
    /** Hangs a phone on the bell this friend rings, or takes it down. This program has none, so it's for tests. */
    async hang(friend, phone, apple = 'live') { return (await ask({ do: 'bell', box: friend.myBell.at, word: friend.myBell.word, phone, apple, days: 60 })).is; },
    /** Whatever a changed app would write, as it is, and a knock with whatever is in it. */
    async claim(friend, said) { Object.assign(friend.said, said); await tell(friend); }, ring,
    async call(newName) { name = newName; for (const f of friends) await tell(f); },
    async remove(friend) { for (const b of [friend.out, friend.into]) await empty(b); for (const b of [friend.theirBell, friend.myBell]) await ask({ do: 'unbell', box: b.at, word: b.word }); friends.splice(friends.indexOf(friend), 1); },
  };
  return me;
}

// MARK: For tries

/** Dumplings tomorrow at ten past twelve, by the clock of whoever asks. */
const HERE = Intl.DateTimeFormat().resolvedOptions().timeZone;
const lunch = now => { const d = new Date(now); d.setDate(d.getDate() + 1); d.setHours(12, 10, 0, 0); return { for: 'dumplings', place: 'Lucky Fold', at: '45.52340,-122.68120', meet: d.getTime() / 1000, zone: HERE }; };
/** A time today, or tomorrow once that's over. */
const next = (said, now = Date.now()) => { const [h, m] = said.split(':').map(Number), d = new Date(now); d.setHours(h, m, 0, 0); if (d <= now) d.setDate(d.getDate() + 1); return d.getTime() / 1000; };
/** `coffee at Slow Pour 15:30 45.52310,-122.67650`, or only some of it. What's left out is as in `usual`. */
export function planOf(said, usual) {
  const at = /(-?\d{1,2}\.\d+), ?(-?\d{1,3}\.\d+)/.exec(said), time = /\b(\d{1,2}:\d\d)\b/.exec(said), [what, place] = said.replace(at?.[0] ?? '', '').replace(time?.[0] ?? '', '').split(/(?:^| )at /).map(s => s.replace(/\s+/g, ' ').trim());
  return { ...usual, ...(what && { for: what }), ...(place && { place }), ...(at && { at: at.slice(1).map(n => Number(n).toFixed(5)).join() }), ...(time && { meet: next(time[1]) }) };
}

/** Names come from somebody else's phone, so nothing in one may move this window's cursor. */
const plain = said => `${said}`.replace(/[^\p{L}\p{N}\p{P}\p{S} ]/gu, '').slice(0, 40);
/** When, by the clock there, the way somebody would say it. */
const when = ({ meet, zone }) => { const said = timeZone => new Intl.DateTimeFormat('en-US', { weekday: 'long', hour: '2-digit', minute: '2-digit', hourCycle: 'h23', timeZone }).format(meet * 1000); try { return said(zone); } catch { return said(HERE); } };
const plan = it => `${plain(it.for ?? 'a walk')} at ${plain(it.place)}, ${when(it)}`;
/** What Apple would send, for a simulator: xcrun simctl push booted app.sweetwalk.ios knock.apns */
export const pushOf = ({ about, knock }) => ({ aps: { alert: { 'loc-key': 'A friend asked you along' }, sound: 'default', 'mutable-content': 1 }, v: V, about, knock: text(knock) });

if (process.argv[1]?.endsWith('test/friend.mjs')) {
  const args = process.argv.slice(2), n = args.indexOf('--at'), at = n < 0 ? null : args.splice(n, 2)[1], [link] = args, home = at ?? (link?.startsWith('http') ? new URL(link).origin : 'http://127.0.0.1:8792');
  const it = createFriend({ url: home, key: loadKey(new URL('../.runtime/', import.meta.url)), name: process.env.NAME ?? 'Maya', picture: 2 }), wait = ms => new Promise(ok => setTimeout(ok, ms)), say = said => console.log(`  ${said}`); let friend;
  try {
    if (link) { friend = await it.yes(link); if (!friend) throw new Error('That link is used up, or too old, or not all there'); } else {
      const mine = await it.link(); console.log(`Open this on your phone, or its second half in a simulator with: xcrun simctl openurl booted '${mine.replace(/^.*\/friend/, 'sweetwalk://friend')}'\n\n  ${mine}\n\nWaiting for your yes...`);
      while (!(friend = (await it.look())[0])) await wait(2000);
    }
  } catch (e) { console.error(e.cause ? `Nobody's there at ${home}. Is \`npm start\` running?` : e.message); process.exit(1); }
  /** What was last said here about each invitation, theirs and ours, so it's only said once. */
  const heard = new Map(), fresh = (id, said) => heard.get(id) !== said && Boolean(heard.set(id, said)), who = () => plain(friend.name);
  async function news() {
    await it.look();
    for (const a of friend.along) { const mine = saidTo(a, friend.said.answers), was = heard.has(a.id), said = a.off ? `${who()} called it off: ${plan(a)}.` : `${who()} ${was ? 'moved it' : 'asks you along'}: ${plan(a)}. ${mine === null ? 'Type in or cant.' : mine ? "You're in." : "You've said you can't."}`; if (fresh(a.id, `${a.meet} ${a.off}`)) say(said); }
    for (const a of friend.said.along) { const said = saidTo(a, friend.answers); if (said !== null && !a.off && fresh(`${a.id} answer`, `${said} ${a.meet}`)) say(`${who()} ${said ? "is in" : "can't"}: ${plan(a)}.`); }
  }
  const rang = did => say(did === undefined ? "That's so close that nobody is asked again. The letter has it." : did ? 'Their phone rang.' : `${did === null ? 'No phone hangs on their bell.' : "Their phone didn't ring. Apple didn't take it, or this server has no key for that."} They see it when they open the app.`);
  const has = (list, what) => { if (!list.length) throw new Error(what); return list.at(-1); }, open = () => friend.said.along.filter(a => !a.off && a.meet > Date.now() / 1000);
  console.log(`You're friends with ${who()}. Type look, ${KINDS.join(', ')}, sweet, along, move, off, in, cant, push or remove.`);
  const does = {
    async look() { await news(); say(`${who()} shows ${friend.walks.length ? friend.walks.map(plain).join(', ') : 'no walks'}${friend.sweet.length ? `, says sweet to ${friend.sweet.map(plain).join(', ')}` : ''}${friend.asked ? ', and asked you along' : ''}.`); },
    async along(said) { const near = friend.along.at(-1)?.at, to = planOf(said, { ...lunch(Date.now()), ...(near && { at: near }) }); say(`Asked ${who()} along: ${plan(to)}.`); rang(await it.along(friend, to)); },
    async move(said) { const was = has(open(), "You haven't asked them to anything that's still to come."), to = /^\d+$/.test(said) ? was.meet + said * MINUTE : /^\d{1,2}:\d\d$/.test(said) ? next(said) : null; if (!to) throw new Error('Say when: move 13:00, or move 20 for that many minutes later.'); const did = await it.move(friend, to); say(`Moved: ${plan(friend.said.along.at(-1))}.`); rang(did); },
    async off() { const was = has(open(), "You haven't asked them to anything that's still to come."); say(`Called off: ${plan(was)}.`); rang(await it.off(friend)); },
    in: () => does.says(true), cant: () => does.says(false), async says(isIn) { await news(); const to = has(friend.along.filter(a => !a.off), `${who()} hasn't asked you to anything that's still to come.`); rang(await it.answer(friend, isIn, to.id)); },
    push() { if (!friend.last) throw new Error('Nothing has rung yet. Type along first.'); const at = join(tmpdir(), 'knock.apns'); writeFileSync(at, JSON.stringify(pushOf(friend.last))); say(`xcrun simctl push booted app.sweetwalk.ios ${at}`); },
    remove: async () => { await it.remove(friend); process.exit(); },
    async sweet() { await it.look(); const walk = [...friend.walks].sort().at(-1); if (walk) await it.sweet(friend, walk, !friend.said.sweet.includes(walk)); else say("There's no walk to say it to yet."); }, ...Object.fromEntries(KINDS.map(kind => [kind, () => it.show(kind)])),
  };
  let busy = Promise.resolve(); const turn = work => busy = busy.then(work).catch(e => console.error(`  ${e.message}`)); setInterval(() => turn(news), 10_000).unref();
  for await (const line of createInterface({ input: process.stdin })) { const [, word, rest] = /^(\S*)\s*(.*)$/.exec(line.trim()); if (word !== 'says' && Object.hasOwn(does, word)) await turn(async () => { await does[word](rest); if (word !== 'look') say('Done.'); }); }
}
