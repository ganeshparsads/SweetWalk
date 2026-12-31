// The six rules somebody gets who names no family: one order at a time, one day, a fresh check, and asking for the big ones. They're in first.json, and here they get your names and amounts.
import { readFileSync } from 'node:fs';

const OURS = JSON.parse(readFileSync(new URL('first.json', import.meta.url), 'utf8'));

/** What can be changed, and what it's called here. */
export const DEFAULTS = {
  order: 'detour.order.place',      // the action that spends money
  check: 'detour.weather.check',    // the action that has to happen first, and answers with a code
  amount: 'total_cents', who: 'buyer', code: 'clearance_code', ok: 'weather_ok', id: 'trip_id',   // names of fields
  each: '25', day: '50', ask: '15', // dollars: the most for one order, for one person in a day, and before a person is asked
};
const money = cents => '$' + (cents % 100 ? (cents / 100).toFixed(2) : cents / 100);
const cents = (name, value) => {
  if (!/^\d{1,7}(\.\d\d)?$/.test(value) || !Number(value)) throw new Error(`--${name} must be dollars, such as 25 or 12.50`);
  return Math.round(Number(value) * 100);
};

export function pack(options = {}) {
  const o = { ...DEFAULTS, ...options }, each = cents('each', o.each), day = cents('day', o.day), ask = cents('ask', o.ask);
  if (day % each || day < 2 * each) throw new Error('--day must be a whole number of the biggest orders, two or more');
  if (ask >= each) throw new Error('--ask must be less than --each, or nobody would ever be asked');
  if (day % 10) throw new Error('--day must divide by ten cents');
  const names = [o.order, o.check, o.amount, o.who, o.code, o.ok, o.id];
  if (new Set(names).size < names.length || !names.every(n => /^[\w.-]+$/.test(n))) throw new Error('Every action and field needs a name of its own, in plain letters');

  const renamed = new Map(['order', 'check', 'amount', 'who', 'code', 'ok', 'id'].map(k => [DEFAULTS[k], o[k]]));
  const amounts = new Map([[1500, ask], [1501, ask + 1], [2500, each], [2501, each + 1], [500_000, each * 200], [500, day / 10], [900, Math.min(ask, 900)], [5000, day]]);
  const words = text => text
    .replace(/^[A-Z]\d+: /, '').replace(/\$(25|50|15)\b/g, (_, n) => money({ 25: each, 50: day, 15: ask }[n]))
    .replace(/only Detour's own actions/, 'only these actions').replace(/a weather c(heck|ode)/, 'a c$1').replace(/storm after/, 'change after').replace(/The weather changed\. Pick another time/, 'Something has changed since the check. Try again')
    .replace(/the weather must still be OK/, 'what was checked must still be OK').replace(/: see docs\/approvals\.md/, '');
  const ids = { 'r1-fresh-weather-code': 'r1-fresh-code', 'r1-weather-still-ok': 'r1-still-ok' };
  const change = (value, key) => {
    if (Array.isArray(value)) return value.map(v => change(v, key));
    if (value && typeof value === 'object') return Object.fromEntries(Object.entries(value).map(([k, v]) => [renamed.get(k) ?? k, change(v, k)]));
    if (typeof value === 'string') return ['description', 'message', 'name'].includes(key) ? words(value) : renamed.get(value) ?? ids[value] ?? value;
    if (typeof value === 'number' && [DEFAULTS.amount, 'value', 'max'].includes(key)) return amounts.get(value) ?? value;
    return value;
  };
  const made = change(OURS);
  // These fill the day exactly, so they need as many of the biggest orders as fit.
  const [full, , yesterday, someoneElse] = made.policies.find(p => p.id === 'm2-daily-cap').tests;
  full.before[1].times = day / each - 1;
  for (const t of [yesterday, someoneElse]) t.before[1].times = day / each;
  return made;
}
