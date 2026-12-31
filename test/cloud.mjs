// A pretend Cloudflare: the real objects from edge/inside.mjs, a real SQLite, and containers that are only doors on this computer.
import { createHost, inMemory } from './host.mjs';

/** What an object has when it starts, and keeps when it starts again: its storage and its one alarm, and nothing else. */
export const storage = inMemory;

/** `serve` starts whatever is in the runner's container and answers with its port and a way to stop it, and `post` does the same for the one that sends an email. `slow` is how long it takes to be ready, in milliseconds. */
export function cloud({ env, serve, post, slow = 0, image = 'registry.example/runner@sha256:1' }) {
  const log = [], posts = [], at = { image, slow, failing: false, over: false };
  /** Every object has a container of its own. */
  const container = (log, serve) => {
    let box = null; const sleep = async () => { const was = box; box = null; await (await was?.up)?.stop(); };
    return {
      get running() { return box !== null; }, get images() { return { base: at.image }; }, sleep,
      start(how) { if (box) throw new Error('already running'); log.push({ started: how }); if (at.failing || at.over) return; const mine = box = { up: new Promise(ok => setTimeout(ok, at.slow)).then(() => serve(how)) }; mine.up.then(up => { mine.port = up.port; }); },
      async destroy() { log.push('destroyed'); await sleep(); }, async setInactivityTimeout(ms) { log.push({ stays: ms }); }, async interceptOutboundHttp(host, to) { log.push({ intercepts: host, to }); },
      getTcpPort: n => ({ fetch: async (url, init) => { log.push({ knocked: n, url, ...init }); if (!box?.port) throw new Error('The container is not listening'); const to = new URL(url); return fetch(`http://127.0.0.1:${box.port}${to.pathname}`, { ...init, headers: { connection: 'close', ...init?.headers } }); } }),
    };
  };
  const { names, space, reach } = createHost({ env, storage, container: (kind, name) => kind !== 'runner' ? undefined : name === 'the one' ? container(log, serve) : container(posts, post) }), one = () => reach('runner', 'the one');
  return { log, posts, at, names, space, sleep: () => names.get('runner the one')?.container.sleep(),
    /** When a test is over. A page that it left open goes on asking, and without this that would start a container nobody ever stops. Then the file never comes to its end, and nobody learns why. */
    close: async () => { at.over = true; await Promise.all([...names.values()].map(one => one.container?.sleep())); },
    /** While it rings it isn't set any more, as Cloudflare has it. */
    alarm: { get at() { return one().storage.alarm.at; }, ring: async () => { one().storage.alarm.at = null; await one().object.alarm(); } },
    /** What a deploy does: the objects start again, and the container goes on. */
    deploy: () => { for (const one of names.values()) one.object = null; }, rows: (kind, q) => [...names].find(([key]) => key.startsWith(kind))[1].storage.db.prepare(q).all() };
}
