// The way to the large open models Adaption hosts, for this computer and for Cloudflare alike, so there's no disk in here. Whoever starts it gives it a key and somewhere to keep the bill.
// Adaption hears a nameless note with kinds of place to put in order (choose.mjs), or the public text of a place's own page (seat.mjs), and never who asks.
// There's one key for everybody and nothing in a request to tell people apart. These models have no memory: each question is answered from what's in it, and nothing else.
export const WHERE = 'https://api.prod.adaptionlabs.ai/api/v1/chat/completions';
const CLIENT = 'detour-app', MINUTE = 60_000;
/** Who can be asked: whose model it is, its licence, which lets anybody train on what it says, and Adaption's price in credits for a million tokens in and out (December 2026). */
export const HOSTED = {
  'glm-5.2': { original: 'zai-org/GLM-5.2', licence: 'MIT', price: [1.4, 4.4] },
  'qwen3.5-397b': { original: 'Qwen/Qwen3.5-397B-A17B', licence: 'Apache 2.0', price: [0.55, 3.5] },
  'glm-5.3-flash': { original: 'zai-org/GLM-5.3-Flash', licence: 'MIT', price: [0.15, 0.5] },
  'gemma-4-31b-it': { original: 'google/gemma-4-31B-it', licence: 'Apache 2.0', price: [0.09, 0.34] },
  'qwen4-35b-a3b': { original: 'Qwen/Qwen4-35B-A3B', licence: 'Apache 2.0', price: [0.06, 0.36] },
  'deepseek-v4.1-flash-1017': { original: 'deepseek-ai/DeepSeek-V4.1-Flash-1017', licence: 'MIT', price: [0.3, 1.2] },
};
/** Who helps with choosing and with reading. On 116 real places it found the most that was true and worth going for. It's never asked what to do next, because it steers badly. */
export const WHO = 'deepseek-v4.1-flash-1017';
/** How many requests a minute Adaption takes from one key. */
export const PACE = 25;
export const credits = (model, { prompt_tokens: into = 0, completion_tokens: out = 0 }) => (into * HOSTED[model].price[0] + out * HOSTED[model].price[1]) / 1e6;

/** One question, sent once. `parts` are what's always told, which never changes and so comes first, and what's asked. Whatever goes wrong is said without the key.
 *  A redirect is an answer like any other that isn't a yes, and nobody goes where it points. Cloudflare can't be told to make an error of it. */
export async function post({ key, model, parts, most, heat = 0, patience, where = WHERE, send = fetch }) {
  const quiet = s => String(s ?? '').replaceAll(key, '(the key)').slice(0, 300);
  if (!HOSTED[model]) throw new Error(`${model} isn't one of ${Object.keys(HOSTED).join(', ')}`);
  if (new URL(where).protocol !== 'https:') throw new Error('Adaption is only ever asked over https');
  try {
    const r = await send(where, { method: 'POST', redirect: 'manual', signal: AbortSignal.timeout(patience), headers: { authorization: `Bearer ${key}`, 'content-type': 'application/json', accept: 'application/json', 'user-agent': CLIENT },
      body: JSON.stringify({ model, messages: [{ role: 'system', content: parts[0] }, { role: 'user', content: parts[1] }], temperature: heat, max_tokens: most, reasoning_effort: 'none', store: false }) });
    const body = r.status === 200 ? await r.json() : await r.json().catch(() => null), { usage } = body ?? {};
    if (r.status !== 200) return { ok: false, status: r.status, why: quiet(body?.message ?? body?.error?.message), later: Number(r.headers.get('retry-after')) || 0 };
    // Without a bill a limit would count it as free.
    return { ok: true, text: String(body?.choices?.[0]?.message?.content ?? ''), usage: usage?.prompt_tokens > 0 && usage.completion_tokens >= 0 ? usage : null };
  } catch (e) { throw new Error(quiet(e.message)); }
}

/** For when somebody's waiting. It gives an answer or null, and null at once when there's no key, no room this minute or nothing left to spend. It never waits for a turn, never tries twice, and never says why.
 *  `book` is where the bill is kept: `spent(day)` gives what that day cost and what all of them did, and `add(day, credits)` writes it down. `lately` is when anybody asked with that key, for two that share one. */
export function createHosted({ key, book, caps, model = WHO, now = Date.now, send, pace = PACE, lately = [] }) {
  const secret = (key ?? '').trim();
  return async (parts, { most, patience }) => {
    const at = now(), day = new Date(at).toISOString().slice(0, 10); while (lately.length && at - lately[0] >= MINUTE) lately.shift();
    if (!secret || lately.length >= pace) return null;
    // The most it could cost goes on the bill first, and the difference comes off once there's an answer. One that's given up on may be charged for all the same. A token is at least a byte.
    const worst = credits(model, { prompt_tokens: Buffer.byteLength(parts.join('')) + 100, completion_tokens: most }), spent = book.spent(day);
    if (spent.day + worst > caps.day || spent.all + worst > caps.all) return null;
    lately.push(at); book.add(day, worst);
    let r; try { r = await post({ key: secret, model, parts, most, patience, send }); } catch { return null; }
    if (!r.ok) book.add(day, -worst); else if (r.usage) book.add(day, credits(model, r.usage) - worst);
    return r.ok ? r.text : null;
  };
}
/** The most that tricks may cost in a day, in credits. Anybody can play one with whatever words they like, so it's a small part of what a day may cost. */
export const FOR_TRICKS = 0.5;
/** Two that ask with one key and share one bill: `help` for choosing and reading, and `tricks` for words that somebody made up to fool the helper. What tricks cost is on lines of its own and counts for both limits. They get no turn in a minute when somebody else needs it. */
export function createBoth({ book, caps, ...rest }) {
  const lately = [], aside = { spent: day => ({ ...book.spent(day), day: book.spent(`${day} tricks`).day }), add: (day, credits) => book.add(`${day} tricks`, credits) };
  return { help: createHosted({ book, caps, lately, ...rest }), tricks: createHosted({ book: aside, caps: { ...caps, day: FOR_TRICKS }, lately, pace: PACE / 5, ...rest }) };
}
