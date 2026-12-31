// What somebody's phone says to the coach, signed the way the app does, and a year of a made-up person. Nobody in here is anybody.
import { MOST, countOf } from '../agent/coach.mjs';
import { write } from '../server/coach.mjs';
import { DAY, NOON } from './book.mjs';
import { createPen } from './pen.mjs';

export const PHONE = createPen(), PAD = createPen('another phone'), HERS = createPen("somebody else's phone");
export const PROFILE = { most: 30, days: 4, joys: ['chocolate', 'bakery'], goals: ['orderLess'] };
export const iso = at => `${new Date(at).toISOString().slice(0, 19)}Z`, dayOf = (n, from = NOON) => new Date(from + n * DAY).toISOString().slice(0, 10);
let n = 0; export const id = () => `00000000-0000-4000-8000-${String(++n).padStart(12, '0')}`;
/** One time they went, `ago` days before today. */
export const went = (ago = 0, more) => ({ id: id(), day: dayOf(-ago), did: 'went', kind: 'bakery', minutes: 10, part: 'afternoon', known: 'new', company: 'alone', way: 'foot', ...more });
export const passed = (ago = 0, why, more) => ({ ...went(ago, more), did: 'passed', ...(why && { why }) });
export const signed = (pen, said) => ({ v: 1, do: 'coach', ...pen.sign(write(said)) });
export const hear = (pen, { at = NOON, strolls = [], now = {}, ...more } = {}) => signed(pen, { v: 1, at: iso(at), coach: 'hear', now: { day: dayOf(0, at), part: 'midday', ...now }, strolls, ...more });
export const gone = (pen, at = NOON) => signed(pen, { v: 1, at: iso(at), coach: 'gone' });
/** The fullest message there can be: every field there is, in its longest words. */
export const fullest = (pen, words) => { const long = all => [...all].sort((a, b) => b.length - a.length); return hear(pen, { now: { sky: long(words.skies)[0] }, profile: { most: 60, days: 7, joys: long(words.kinds).slice(0, MOST.joys), goals: ['scrollLess', 'orderLess', 'withAFriend', 'somewhereNew'] }, strolls: Array.from({ length: MOST.strolls }, () => went(9, { minutes: 120, kind: long(words.kinds)[0], part: 'afternoon', company: 'together', sky: long(words.skies)[0], instead: long(words.instead)[0], worth: false, ordered: false })) }); };
/** Numbers that look like chance and are the same again for the same seed. */
export const dice = seed => () => { seed = seed + 0x6D2B79F5 | 0; let x = Math.imul(seed ^ seed >>> 15, 1 | seed); x = x + Math.imul(x ^ x >>> 7, 61 | x) ^ x; return ((x ^ x >>> 14) >>> 0) / 4294967296; };
export { countOf };
