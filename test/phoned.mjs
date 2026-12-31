// A whole world in which somebody can have the made-up shop phoned: signed in, with the real runner, the market, the book and the rules, and a pretend Retell at the end of it. Nobody is ever phoned.
import assert from 'node:assert/strict';
import { FOLD } from './calls.mjs';
import { SAM, createStandIn, me } from './people.mjs';
import { SETTINGS, retell } from './retell.mjs';
import { NOON, PEN, TRIP, world } from './world.mjs';

/** `yes` is a tap on "Call them", with whatever is different about it, and `there` is when they'll be there. */
export async function whole(body, { now, calls, ...options } = {}) {
  const began = Date.now(); now ??= () => NOON + Date.now() - began; const there = () => `${new Date(now() + 1_800_000).toISOString().slice(0, 19)}Z`, apple = await createStandIn(now); let w; const r = retell({ now, hears: (...it) => w.desk.report(...it) });
  const join = async (pen, who) => assert.equal((await w.desk.me(me(pen, 'in', now(), await apple.token(who, pen)))).is, 'in');
  return world(async it => { w = it; await join(PEN, SAM); return body({ ...w, r, now, there, join, yes: (more, changed, { pen = PEN, ...ask } = {}) => pen.call({ trip: TRIP, place: FOLD, ...ask }, { starts: there(), ...more }, now(), changed) }); }, { now, accounts: { secret: 'B'.repeat(43), send: apple.send }, retell: { ...SETTINGS, send: r.send }, ...(calls && { calls: calls(r) }), ...options });
}
