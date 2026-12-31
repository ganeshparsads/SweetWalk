// The large open model that Adaption hosts, for the runner on this computer. It costs credits, so every answer is counted.
import { appendFileSync, existsSync, mkdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createBoth } from '../agent/hosted.mjs';
import { keyFrom } from './key.mjs';

/** The most all of this may ever cost, in credits. */
export const CAP = 100;
const root = fileURLToPath(new URL('..', import.meta.url)), KEY = join(root, '.runtime/adaption-key'), book = join(process.env.MODEL_DIR ?? join(root, '.runtime/model'), 'credits.jsonl');
/** The lines of the bill. */
export const records = file => existsSync(file) ? readFileSync(file, 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l)) : [];
export const spent = (file = book) => records(file).reduce((n, r) => n + r.credits, 0);

/** What the runner on this computer has spent, with the day on each line, because a day has a limit of its own. */
export const bill = (file = book) => ({
  spent: day => records(file).reduce((n, r) => ({ day: n.day + (r.day?.startsWith(day) ? r.credits : 0), all: n.all + r.credits }), { day: 0, all: 0 }),
  add(day, credits) { mkdirSync(dirname(file), { recursive: true }); appendFileSync(file, `${JSON.stringify({ day, credits })}\n`); },
});
/** The help this computer gives when there's a key on it: an answer or nothing, at once. Null without a key. Its `tricks` is the same for tricks that somebody plays, with a budget of their own on the same bill. */
export const helper = ({ key = keyFrom(KEY), ledger = book, caps = { day: 2, all: CAP }, ...rest } = {}) => { if (!key) return null; const { help, tricks } = createBoth({ key, book: bill(ledger), caps, ...rest }); return Object.assign(help, { tricks }); };
