// The server for the phone's own tests: the very front and the very object that Cloudflare runs, and somebody who shares no line with the app. One order in on each line, one answer out. `ios/SweetWalkKit/Tests/SweetWalkCoreTests/Across.swift` starts it, and it ends when nobody's there any more.
// Each test has a world of its own, with a clock that says what the test says.
import { createInterface } from 'node:readline';
import front from '../edge/worker.mjs';
import { createFriends } from '../server/friends.mjs';
import { appleWith, newPushKey } from './bells.mjs';
import { createFriend } from './friend.mjs';

const KEY = 'A'.repeat(43), worlds = new Map(), AT = 'https://friends.example', PUSH = await newPushKey();
function world(id) {
  if (!worlds.has(id)) { const w = { t: 0, people: new Map() }, apple = w.apple = appleWith(PUSH, { now: () => w.t }), { PUSH_KEY: key, PUSH_KEY_ID: keyId, APPLE_TEAM: team } = apple.env; w.it = createFriends({ key: KEY, now: () => w.t, push: { key, id: keyId }, team, send: apple.send }); w.knock = (url, init) => front.fetch(new Request(url, init), w.it.env); worlds.set(id, w); }
  return worlds.get(id);
}
const rows = (w, table = 'boxes') => w.it.disk.db.prepare(`SELECT * FROM ${table}`).all().map(r => Object.fromEntries(Object.entries(r).map(([k, v]) => [k, v instanceof Uint8Array ? Buffer.from(v).toString('base64url') : v])));
const does = {
  /** What a phone asks, as the text it sent. */
  async ask(w, { body }) { const r = await w.knock(`${AT}/friends`, { method: 'POST', headers: { 'content-type': 'application/json', authorization: `Bearer ${KEY}` }, body }); return { status: r.status, body: await r.text() }; },
  /** Everything there is, for tests that look through it. */
  kept: w => ({ body: JSON.stringify(rows(w)) }), bells: w => ({ body: JSON.stringify(rows(w, 'bells')) }), wakes: w => ({ body: JSON.stringify(rows(w, 'wakes')) }), wipe(w) { for (const table of ['boxes', 'bells', 'wakes', 'counts']) w.it.disk.sql.exec(`DELETE FROM ${table}`); return {}; },
  /** Apple's end: a phone gets the app or loses it, and what the phones got so far. */
  phone(w, { say, what }) { if (what === 'gone') w.apple.loses(say); else w.apple.has(say, what); return {}; }, rang: w => ({ body: JSON.stringify(w.apple.rang.map(({ phone, ...payload }) => ({ phone: Buffer.from(phone, 'hex').toString('base64url'), payload: JSON.stringify(payload), about: payload.about, knock: payload.knock }))) }), async ring(w) { await w.it.ring(); return {}; },
  /** The other one, by name. `what` is one of the things createFriend can do. */
  async person(w, { name, picture, what, say }) {
    if (!w.people.has(name)) w.people.set(name, createFriend({ url: AT, key: KEY, name, picture, now: () => w.t, send: w.knock }));
    const one = w.people.get(name), [first] = one.friends;
    const said = await { link: () => one.link(), open: async () => (await one.open(say))?.name ?? null, yes: async () => (await one.yes(say))?.name ?? null, look: () => one.look(), show: () => one.show(...say.split(' ').reverse()), sweet: () => one.sweet(first, say), along: () => one.along(first), call: () => one.call(say), remove: () => one.remove(first),
      asks: () => one.along(first, JSON.parse(say)), moves: () => one.move(first, Number(say)), off: () => one.off(first), in: () => one.answer(first, true), cant: () => one.answer(first, false), hang: () => one.hang(first, say), claim: () => one.claim(first, JSON.parse(say)), ring: () => { const { is, ...it } = JSON.parse(say); return one.ring(first, is, it); } }[what]();
    return { body: JSON.stringify(what === 'look' ? said.map(({ name, picture, walks, sweet, asked, along, answers }) => ({ name, picture, walks, sweet, asked, along, answers })) : said ?? null) };
  },
};
for await (const line of createInterface({ input: process.stdin })) {
  const { id, world: of, now, do: what, ...more } = JSON.parse(line), w = world(of); w.t = now;
  // Side by side, the way knocks at a door come in.
  Promise.resolve().then(() => does[what](w, more)).then(said => ({ id, ...said }), e => ({ id, trouble: e.stack ?? String(e) })).then(said => process.stdout.write(`${JSON.stringify(said)}\n`));
}
