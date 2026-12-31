// What Cloudflare gives our classes, on any computer with Node: a storage of their own, one alarm each, a way to each other, and a count of who knocks. The tests' pretend Cloudflare is made of it (cloud.mjs). Nothing here decides anything. That's all in edge/inside.mjs, edge/friends.mjs and edge/beta.mjs.
import { Beta, BookProxy, Boxes, ModelProxy, Runner, Tallies } from '../edge/inside.mjs';
import { createDisk } from '../server/disk.mjs';

const KINDS = { runner: ['CLOUD_RUNNER', Runner], answers: ['CLOUD_ANSWERS', Tallies], friends: ['CLOUD_FRIENDS', Boxes], beta: ['CLOUD_BETA', Beta] };

/** One storage in this computer's memory, with an alarm that rings when a test says so. */
export const inMemory = () => { const disk = createDisk(), alarm = { at: null }; return { ...disk, alarm, setAlarm: async at => { alarm.at = Number(at); }, getAlarm: async () => alarm.at }; };

/** How often a network may knock in a minute, the way Cloudflare counts it (edge/open.mjs). `most` says it for each name. Nobody can fill our memory with made-up networks either: past so many in one minute, new ones wait for the next. */
export function createKnocks({ most = () => 300, every = 60_000, names = 50_000, now = Date.now } = {}) {
  let since = -Infinity; const seen = new Map();
  return { async limit({ key }) { const t = now(); if (t - since >= every) { since = t; seen.clear(); } const n = (seen.get(key) ?? 0) + 1; if (n > most(key) || !seen.has(key) && seen.size >= names) return { success: false }; seen.set(key, n); return { success: true }; } };
}

/** The objects, each made when somebody first asks for it. `storage` and `container` make what one gets, by its kind and its name. What's in `env` they all see, and in there is the way to each other. `options` are for one kind each, where a host has less room than Cloudflare. */
export function createHost({ env, storage = inMemory, container = () => undefined, options = {} }) {
  const names = new Map(), busy = new Set(), during = work => { const all = Promise.resolve(work).catch(() => {}).finally(() => busy.delete(all)); busy.add(all); return work; };
  const reach = (kind, name) => {
    const key = `${kind} ${name}`; if (!names.has(key)) names.set(key, { storage: storage(kind, name), container: container(kind, name) });
    const one = names.get(key); if (one.object) return one;
    one.object = new KINDS[kind][1]({ storage: one.storage, exports: { ModelProxy, BookProxy }, container: one.container, blockConcurrencyWhile: work => work(), waitUntil: during }, env, options[kind]); one.storage.rings?.(() => during(one.object.alarm?.())); return one;
  };
  const space = Object.fromEntries(Object.entries(KINDS).map(([kind, [binding]]) => [binding, { getByName: name => { reach(kind, name); return { fetch: (url, init) => during(reach(kind, name).object.fetch(new Request(url, init))) }; } }]));
  return { names, space, reach, /** When everything that's under way has come to its end. */ quiet: async () => { while (busy.size) await Promise.all(busy); } };
}
