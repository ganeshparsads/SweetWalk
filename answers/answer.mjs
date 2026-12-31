// What a private answer is, and who may give one. Whoever collects them uses this: server.mjs on your computer, or edge/inside.mjs at Cloudflare.
import { createHash, timingSafeEqual } from 'node:crypto';

const DAYS = { walk: ['sign', 'quiet'], worth: [undefined], swap: [undefined], week7: [undefined] };

/** Exactly the message the app shows before anyone agrees to send it. Anything else could carry an identity. */
export const isAnswer = m => m !== null && typeof m === 'object' && !Array.isArray(m)
  && m.v === 1 && Object.hasOwn(DAYS, m.q) && DAYS[m.q].includes(m.day) && typeof m.a === 'boolean'
  && Object.keys(m).every(k => ['v', 'q', 'day', 'a'].includes(k));

/** The tally an answer goes on, such as "walk quiet". */
export const tallyOf = m => [m.q, m.day].filter(Boolean).join(' ');

const digest = s => createHash('sha256').update(s).digest();
/** Tells whether somebody has the key. Hashing both sides first makes the comparison take the same time whatever was sent. */
export function lockedWith(key) {
  if (!/^[\w-]{43,}$/.test(key ?? '')) throw new Error('Answers need a random key of at least 256 bits');
  const want = digest(`Bearer ${key}`);
  return said => timingSafeEqual(digest(said ?? ''), want);
}
