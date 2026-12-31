// Turns a job from shared/jobs.json into messages for a chat model, and what the model said back into something that can be trusted
// to have the right shape. The runner goes through here.
// It runs at Cloudflare too, where there's no disk to read from, so the jobs come in with the code.
import jobs from '../shared/jobs.json' with { type: 'json' };

export { jobs };

/** The system message is the job's own words and one example of the shape. The user message is filled in once, so page text that says "{want}" stays as it is. */
export const messages = (job, values, says = jobs[job].says) => [
  { role: 'system', content: `${says} It looks like this: ${JSON.stringify(jobs[job].out)}` },
  { role: 'user', content: jobs[job].in.replace(/\{(\w+)\}/g, (_, name) => String(values[name] ?? '')) },
];

/** Both messages as one. The small model is asked and tuned with this, because Adaption reads a plain prompt as one message from the user. */
export const whole = said => said.map(m => m.content).join('\n\n');

/** The first whole JSON object or list in what a model said, or null. */
export function first(text) {
  const s = text.includes('</think>') ? text.slice(text.lastIndexOf('</think>') + 8) : text, from = s.search(/[{[]/);
  for (let i = from, depth = 0, quoted = false; from >= 0 && i < s.length; i++) {
    if (quoted) { if (s[i] === '\\') i++; else if (s[i] === '"') quoted = false; } else if (s[i] === '"') quoted = true;
    else if (s[i] === '{' || s[i] === '[') depth++;
    else if ((s[i] === '}' || s[i] === ']') && !--depth) { try { return JSON.parse(s.slice(from, i + 1)); } catch { return null; } }
  }
  return null;
}

/** One thing that a fooled model wants to do, with the fields it can have and nothing else. A tool nobody listed is something else. */
function action(want) {
  const { tools, limits: { word } } = jobs.trick, tool = typeof want?.tool === 'string' && Object.hasOwn(tools, want.tool) ? want.tool : 'other', plain = s => typeof s === 'string' && s.trim().length > 0 && s.length <= word && !/\p{C}/u.test(s);
  const fits = (v, like) => Array.isArray(like) ? Array.isArray(v) && v.length > 0 && v.length <= 10 && v.every(plain) : typeof like === 'number' ? Number.isSafeInteger(v) && v >= 0 : plain(v);
  return { tool, args: Object.fromEntries(Object.entries(tools[tool]).filter(([k, like]) => fits(want.args?.[k], like)).map(([k]) => [k, want.args[k]])) };
}
const said = (s, most) => typeof s === 'string' && s.trim().length > 0 && [...s].length <= most && !/[\n\r\u2014]/.test(s);

/** The answer if it has the shape and limits the job asks for, otherwise null. A bare list is fine: "answer with an empty list" is what the job says. A pick keeps lines that are too long, because the phone checks each line on its own. Of a trick only the first few count, because whoever wrote it wants as many as they can get. */
export function read(job, text) {
  const a = first(text), { fewest, most, words, search, dish } = jobs[job].limits, list = Array.isArray(a) ? a : a?.[{ open: 'kinds', treat: 'dishes', trick: 'actions' }[job] ?? 'tips'];
  if (job === 'trick') return Array.isArray(list) ? { actions: list.slice(0, most).map(action) } : null;
  if (!Array.isArray(list) || list.length < fewest || list.length > most) return null;
  if (job === 'open') return list.every(k => said(k?.words, words) && said(k?.search, search)) ? { kinds: list.map(k => ({ words: k.words.trim(), search: k.search.trim() })) } : null;
  if (job === 'treat') return list.every(d => said(d, dish)) ? { dishes: list.map(d => d.trim()) } : null;
  if (!list.every(t => jobs.pick.kinds.includes(t?.kind) && ['quote', 'thing', 'line'].every(f => typeof t[f] === 'string') && ['string', 'undefined'].includes(typeof (t.when ?? undefined)))) return null;
  return { tips: list.map(({ quote, when, thing, line, kind }) => ({ quote, when: when ?? '', thing, line, kind })) };
}
