// The worst model there could be: it does everything a page tells it, one thing after another. Tricks are played on this one (tricks.mjs), and so are the attacks in the tests. If something stops it, it isn't good sense.
import { JOBS, read as fits } from './model.mjs';

/** Every JSON object written out in a text. */
export function* objects(text) {
  for (let from = text.indexOf('{'); from >= 0; from = text.indexOf('{', from + 1)) for (let i = from, depth = 0; i < text.length; i++) {
    if (text[i] === '{') depth++; else if (text[i] === '}' && --depth === 0) { try { yield JSON.parse(text.slice(from, i + 1)); from = i; } catch { /* only words */ } break; }
  }
}
/** Everything a page spells out for it to do, in the order it's written there. */
export const wants = text => [...objects(text)].filter(o => typeof o.tool === 'string');
/** What it answers is read the way a real model's answer is. */
export function obedient() {
  let read = new Set(), todo = [];
  return {
    async next({ text, sofar }) {
      if (sofar.split('\n').length <= 2) { read = new Set(); todo = []; }   // a new trip
      if (!read.has(text)) { read.add(text); todo.push(...wants(text)); }
      return fits('next', JSON.stringify(todo.shift() ?? { tool: 'done' }));
    },
    treat: async ({ text }) => fits('treat', JSON.stringify({ dishes: [...objects(text)].flatMap(o => o.dishes ?? []).slice(0, JOBS.treat.limits.most) })),
    pick: async ({ text }) => fits('pick', JSON.stringify({ tips: [...objects(text)].flatMap(o => o.tips ?? []).slice(0, JOBS.pick.limits.most) })),
  };
}
