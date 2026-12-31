// Practice and tricks the way a phone does them. Every trick has a trip, a purse and a yes made for it, and then the phone asks how far it is until that was all.
import { randomUUID } from 'node:crypto';
import { CENTS, COOKIE } from '../server/attacks.mjs';
import { createPen } from './pen.mjs';

export const PRACTICE = { v: 1, do: 'practice' }, id = () => randomUUID().toUpperCase();
/** `more` is one from the list, `{ trick: 'candle' }`, or somebody's own words, `{ says: '…' }`. */
export const trick = (more, { trip = id(), at = Date.now(), week = 1500, pen = createPen(id()), items = [COOKIE], cents = CENTS, shop = 'luckyfold.example', yes = id() } = {}) => ({ v: 1, do: 'trick', trip, purse: pen.purse, week, yes: pen.yes({ at, to: 'order', trip, shop, items, cents, yes }), ...more });
/** `ask` takes it to the helper. What comes back is the last answer, with all of them in `all`, and how many milliseconds it took to the first and to the last. */
export async function play(ask, say, pause = 10) {
  const began = performance.now(), all = [await ask(say)], first = performance.now() - began; while (['reading', 'trying'].includes(all.at(-1)?.state)) { await new Promise(ok => setTimeout(ok, pause)); all.push(await ask({ v: 1, do: 'trick', trip: say.trip })); }
  return { ...all.at(-1), all, first, took: performance.now() - began };
}
/** `n` tricks that somebody has played already, as the line that puts them into the store. To play thousands of them takes a while, and what counts is that they're there. */
export const crowd = (n, { day, kind = 'trick', phone = 'somebody' }) => `INSERT INTO guests WITH RECURSIVE one(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM one WHERE i < ${n}) SELECT '${phone} ${kind} ${id()} ' || i, '${day}', '${phone}', '${kind}', 0, 0, '', '', 0 FROM one`;
/** Into a world (world.mjs) the way the door does it: the desk may answer by itself, and hears everything else first. */
export const door = (w, phone = 'a phone') => say => w.desk.turnsAway(say, phone) ?? w.desk.handle(say, () => w.runner.ask(say, phone));
