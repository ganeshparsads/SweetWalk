// Who would like to try the app early. People leave an email address on the page at the address itself (front.mjs), and it's kept here with the day, in an object of its own that has nothing else in it.
// An address is in no log, in no error and in no answer. Whoever is on the list already hears the same as somebody new, so nobody can find out here whether somebody else is.
// Only the owner reads the list, with the owner's key, and can take one off it or all of them: node edge/cloud.mjs --beta
import { written } from './privacy.mjs';
import { nothing } from './worker.mjs';

/** What our own objects call it when it's the owner who asks (inside.mjs). What comes from outside is always called detour. */
export const LIST = 'beta.internal';
/** And what they call it when a letter has come (hello.mjs). That side hears whether it's somebody's first, and nothing about the list. */
export const HELLO = 'hello.internal';
/** How many there can be, which is how many people Apple lets try an app early. Then how many new ones in a day, and how many the owner gets at once. */
export const MOST = { all: 10_000, day: 1_000, page: 200, letters: 200 };
/** No mail address is longer than this. */
const LONGEST = 254, DAY = 86_400_000;
/** For so many days whoever wrote to us isn't answered by a program again. */
const QUIET = 30;
/** A mail address with nothing around it, the way somebody typed it, or null. */
export const address = said => { const to = typeof said === 'string' ? said.trim() : ''; return to.length <= LONGEST && written(to)?.to === to ? to : null; };

export class Beta {
  #sql; #now; #most; #had = null;
  /** `now` and `most` are for tests. */
  constructor(ctx, _, { now = Date.now, most = MOST } = {}) {
    this.#sql = ctx.storage.sql; this.#now = now; this.#most = most;
    // They lie in the order of their letters, so nobody can see who came after whom. The same address with other capitals is the same one.
    this.#sql.exec('CREATE TABLE IF NOT EXISTS beta (mail TEXT PRIMARY KEY COLLATE NOCASE, day TEXT) WITHOUT ROWID');
  }
  async fetch(request) {
    const say = await request.json(), { hostname } = new URL(request.url); if (hostname === LIST) return Response.json(this.#owner(say)); if (hostname === HELLO) return Response.json({ first: this.#first(say) });
    const mail = address(say.mail); return mail ? Response.json({ is: this.#keep(mail) }) : nothing();
  }
  /** How many there are, and how many since midnight. It's only counted when this object starts, on a new day, and after somebody was taken off. */
  #count(day) { if (this.#had?.day !== day) this.#had = { day, ...this.#sql.exec('SELECT count(*) AS n, coalesce(sum(day = ?), 0) AS fresh FROM beta', day).toArray()[0] }; return this.#had; }
  /** Whether there's room is looked at before the address is, so somebody on a full list hears what everybody hears. One that's there already is written once more, the way it was: Cloudflare only answers when what was written is safe, and without that the quicker answer would say who's on the list. */
  #keep(mail) {
    const day = new Date(this.#now()).toISOString().slice(0, 10), had = this.#count(day); if (had.n >= this.#most.all || had.fresh >= this.#most.day) return 'later';
    const isNew = !this.#sql.exec('SELECT 1 FROM beta WHERE mail = ?', mail).toArray().length; this.#sql.exec('INSERT INTO beta VALUES (?, ?) ON CONFLICT (mail) DO UPDATE SET day = day', mail, day); if (isNew) { had.n++; had.fresh++; } return 'done';
  }
  /** Whether this print is a new one and there's room for one more answer today. It's kept from here on, so of two letters at once only one is answered. `forget` takes it back, because the answer didn't get off. */
  #first({ print, forget }) {
    const day = Math.floor(this.#now() / DAY); this.#sql.exec('CREATE TABLE IF NOT EXISTS answered (print TEXT PRIMARY KEY, day INTEGER NOT NULL) WITHOUT ROWID'); this.#sql.exec('DELETE FROM answered WHERE day <= ?', day - QUIET);
    if (forget) { this.#sql.exec('DELETE FROM answered WHERE print = ?', print); return false; }
    if (this.#sql.exec('SELECT count(*) AS n FROM answered WHERE day = ?', day).toArray()[0].n >= this.#most.letters) return false;
    return this.#sql.exec('INSERT INTO answered VALUES (?, ?) ON CONFLICT (print) DO NOTHING RETURNING 1 AS one', print, day).toArray().length === 1;
  }
  #owner({ after = '', forget }) {
    if (forget !== undefined) { this.#had = null; return { gone: (forget === 'all' ? this.#sql.exec('DELETE FROM beta RETURNING 1 AS one') : this.#sql.exec('DELETE FROM beta WHERE mail = ? RETURNING 1 AS one', forget)).toArray().length }; }
    const rows = this.#sql.exec('SELECT mail, day FROM beta WHERE mail > ? ORDER BY mail LIMIT ?', after, this.#most.page).toArray(); return { rows, next: rows.length === this.#most.page ? rows.at(-1).mail : null };
  }
}

const list = async (env, name, say) => env.CLOUD_BETA.getByName('the one').fetch(`http://${name}/`, { method: 'POST', body: JSON.stringify(say) });
/** Somebody has sent the form. What comes back is whether it's done, whether that was no address, or whether there's no room. */
export async function asksFor(mail, env) { if (!address(mail)) return 'wrong'; const r = await list(env, 'detour', { mail }).catch(() => null); return r?.ok ? (await r.json()).is : 'later'; }
/** What the owner asked, once it was opened with the owner's key. */
export async function answers({ v, after, forget }, env) { if (v !== 1 || !env.CLOUD_BETA) return null; const r = await list(env, LIST, { after, forget }); return r.ok ? r.json() : null; }

/** The same list from the owner's side. `ask` seals something with the owner's key and brings the answer, and `words` are what was typed after --beta. */
export async function people(ask, [word, who] = []) {
  const say = async more => { const said = await ask({ v: 1, do: 'beta', ...more }); if (!said) throw new Error("It didn't answer. If you've never put it in place since there is a list, do that first"); return said; };
  if (word === undefined) { const all = []; let after; do { const { rows, next } = await say({ after }); all.push(...rows); after = next; } while (after); return all.length ? `Would like to try it early: ${all.length}\n${all.map(({ mail, day }) => `  ${day}  ${mail}`).join('\n')}` : 'Nobody is on the list.'; }
  if (word !== 'forget' || who !== 'all' && !address(who)) throw new Error('It takes nothing, or who to forget: --beta forget jo@sweetwalk.example, or --beta forget all');
  const { gone } = await say({ forget: who }); return who === 'all' ? `The list is empty now. There ${gone === 1 ? 'was 1' : `were ${gone}`} on it.` : gone ? "It's off the list." : "That one wasn't on the list.";
}
