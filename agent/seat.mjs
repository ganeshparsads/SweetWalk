// Reading, by a large model that Adaption hosts. It sits where the runner's model always sits (see model.mjs) and answers two questions: what's worth going for on a page, and which dishes on a menu are what they're after.
// It's no way in to a paid service for anybody else. A question has to be one of those two in exactly our own words, with a kind from shared/note.json where somebody's own words would have been.
// There's a third one, for tricks in practice (tricks.mjs), and that one does have somebody's own words in it. It has a budget of its own, it's short, and neither the question nor the answer is ever kept.
import { createHash } from 'node:crypto';
import note from '../shared/note.json' with { type: 'json' };
import { jobs, messages, read } from '../model/job.mjs';
import { WHO } from './hosted.mjs';

const KIND = note.kinds.join('|'), FITS = { today: '[A-Z][a-z]+day \\d{4}-\\d\\d-\\d\\d', place: '[^\\n]{1,200}', want: KIND, wish: KIND, text: '[^]*' };
const FORMS = Object.fromEntries(['pick', 'treat', 'trick'].map(job => [job, new RegExp(`^${jobs[job].in.replace(/[.?]/g, '\\$&').replace(/\{(\w+)\}/g, (_, name) => `(?<${name}>${FITS[name]})`)}$`)]));
/** Which job somebody is asking about, if it's one of the three and word for word what we'd ask. */
export function jobOf(asked) {
  for (const [job, form] of Object.entries(FORMS)) {
    const values = form.exec(String(asked?.[1]?.content ?? ''))?.groups;
    if (values && values.text.length <= jobs[job].limits.text && JSON.stringify(messages(job, values)) === JSON.stringify(asked)) return job;
  }
  return null;
}
/** Answers about public pages, until the day they were given on is over, by the clock in Greenwich. So what's written down says which day, and never when. */
const until = at => (Math.floor(at / 86_400_000) + 1) * 86_400_000;
export function createKept() { const all = new Map(); return { get(print, at) { for (const [old, k] of all) if (k.until <= at) all.delete(old); return all.get(print)?.text ?? null; }, set: (print, text, until) => { all.set(print, { text, until }); } }; }

/** `say` asks Adaption and may have nothing to say. Then the seat is as good as empty, and the runner goes by plain rules. `fooled` asks it about a trick, and without that one nobody does. */
export const createSeat = ({ say, fooled = async () => null, kept = createKept(), now = Date.now }) => async request => {
  const { pathname } = new URL(request.url), no = status => new Response(null, { status });
  if (request.method === 'GET' && pathname === '/v1/models') return Response.json({ object: 'list', data: [{ id: `${WHO} at Adaption`, object: 'model' }] });
  if (request.method !== 'POST' || pathname !== '/v1/chat/completions') return no(404);
  let asked; try { asked = (await request.json()).messages; } catch { return no(404); }
  const job = jobOf(asked); if (!job) return no(404);
  const parts = asked.map(m => m.content), said = text => text === null ? no(503) : Response.json({ choices: [{ message: { role: 'assistant', content: text } }] });
  if (job === 'trick') return said(await fooled(parts, { most: 400, patience: 9000 }));
  const print = createHash('sha256').update(JSON.stringify([WHO, parts])).digest('hex'); let text = kept.get(print, now());
  if (text === null) { text = await say(parts, { most: 700, patience: 20_000 }); if (text !== null && read(job, text)) kept.set(print, text, until(now())); }
  return said(text);
};
