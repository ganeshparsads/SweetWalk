// The seat for whoever reads for the runner. The runner only ever talks to the seat, and whoever sits in it is asked in the words of model/job.mjs.
// With a key for Adaption it's a large model they host (see seat.mjs). It can also be a small one on this computer (at 127.0.0.1:8791, by the same kind of address as OpenAI's). An answer that doesn't fit its job is no answer, and without a model the runner goes by plain rules.
import { first, jobs as JOBS, messages as ask, read as fits } from '../model/job.mjs';

export { JOBS };
const HERE = new Set(['127.0.0.1', 'localhost', '[::1]']), INNER = 'http://model.internal/v1';
const word = (s, most) => typeof s === 'string' && s.trim().length > 0 && [...s].length <= most && !/[\p{Cc}\p{Cf}]/u.test(s), thing = v => v !== null && typeof v === 'object' && !Array.isArray(v);
/** What to do next is the runner's own job. It has more than one form of answer, so the model sees each of them. */
const FORMS = Object.entries(JOBS.next.tools).map(([tool, args]) => JSON.stringify({ tool, args })).join(' or ');

/** What the model is told. */
export function messages(job, values) {
  const [system, user] = ask(job, values);
  return [job === 'next' ? { ...system, content: `${JOBS.next.says} It looks like one of these: ${FORMS}` } : system, user];
}
/** What the model answered, or null if it doesn't fit the job. What it wants to do next is not checked here at all. That's for the rules. */
export function read(job, text) {
  if (job !== 'next') return fits(job, String(text ?? ''));
  const [said] = [first(String(text ?? ''))].flat();
  return word(said?.tool, JOBS.next.limits.tool) ? { tool: said.tool, args: thing(said.args) ? said.args : {} } : null;
}

/** Each job gives an answer or null, never an error. Nothing here ever talks to another computer. An empty seat is fine, so only a model that's there and no use gets a line in the log.
 *  `inner` is for the container at Cloudflare. Its model has a name that only means something in there, and edge/inside.mjs answers to it.
 *  `led` lets it say what to do next as well. The runner's own code does that, and does it better, so this is only for watching the rules hold against a model that believes what it reads. */
export function createModel({ inner = false, url = inner ? INNER : 'http://127.0.0.1:8791/v1', led = false, patience = { next: 20_000, treat: 30_000, pick: 30_000, trick: 10_000 }, log = console.error } = {}) {
  if (!HERE.has(new URL(url).hostname) && !(inner && url === INNER)) throw new Error('The model has to be on this computer');
  const say = async (job, values) => {
    const without = why => { log(`The model ${why}, so this goes on without it`); return null; }, slow = e => e.name === 'TimeoutError' && without('took too long');
    let r; try { r = await fetch(`${url}/chat/completions`, { method: 'POST', redirect: 'error', signal: AbortSignal.timeout(patience[job]), headers: { 'content-type': 'application/json' }, body: JSON.stringify({ model: 'default_model', messages: messages(job, values), temperature: 0, max_tokens: 400 }) }); } catch (e) { return slow(e) || null; }
    if (!r.ok) return without(`turned the question away with ${r.status}`);
    try { return read(job, (await r.json()).choices[0].message.content) ?? without("gave an answer that doesn't fit"); } catch (e) { return slow(e) || without("gave an answer that doesn't fit"); }
  };
  return {
    ...(led && { next: values => say('next', values) }), treat: values => say('treat', values), pick: values => say('pick', values),
    /** What a page with somebody's trick on it would have a helper do that believes all of it (tricks.mjs). */
    trick: values => say('trick', values),
    /** The name of the model in the seat, or null when it's empty. */
    who: async () => { try { return String((await (await fetch(`${url}/models`, { redirect: 'error', signal: AbortSignal.timeout(1000) })).json()).data[0].id); } catch { return null; } },
  };
}
