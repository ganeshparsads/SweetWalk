// Turns the rules this project runs on into the same rules for your agent: other actions, other field names, other amounts, and only the families you want.
// Their examples come along, so Swytchcode can tell you straight away whether they still hold.
//   npm run --silent pack -- --for policy-pack/shop.json > policies.json
//   npm run --silent pack -- --order payments.charge --check risk.score --with yes,week --yes customer.confirm > policies.json
//   npm run --silent pack -- --help
// Without a family it's the six rules in first.json (first.mjs).
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';
import { DEFAULTS as SIX, pack as six } from './first.mjs';
import { ALONE, DIFFERS, FAMILIES, NAMES, RULES } from './families.mjs';

const OURS = JSON.parse(readFileSync(new URL('../.swytchcode/integrations/policies.json', import.meta.url), 'utf8')).policies.filter(p => !ALONE.includes(p.id));
/** The two that only those six have. The app has a week in the place of the day, and a yes for every order in the place of asking for the big ones. */
const THEIRS = six().policies.filter(p => ['m2-daily-cap', 'm3-ask-first'].includes(p.id));

const [STREET] = Object.keys(DIFFERS);
/** Your actions, by the family that needs them, and what ours are called. */
const ACTIONS = { order: ['cap', 'detour.order.place'], check: ['check', 'detour.weather.check'], yes: ['yes', 'detour.yes.give'], permit: ['advance', 'detour.permit.check'], go: ['go', 'detour.walk.start'], cancel: ['cancel', 'detour.order.cancel'], hold: ['hold', 'detour.booking.hold'], release: ['cancel', 'detour.booking.cancel'], read: ['pages', 'detour.page.read'], many: ['many', 'detour.cards.read'] };
/** Your fields, by the names they get when you don't say, and what they're called in our rules. */
const FIELDS = {
  id: ['id', 'trip_id'], amount: ['amount', 'cents', 'total_cents'], who: ['who', 'purse', 'buyer'], code: ['check_code', 'clearance_code'], ok: ['still_ok', 'weather_ok'], 'yes-id': ['yes_id', 'yes_id'], 'go-code': ['go_code', 'walk_code'], by: ['asked_by', 'asked_by'],
  place: ['place', 'shop'], agreed: ['agreed_place', 'sign_shop'], items: ['items', 'items'], list: ['agreed_items', 'on_sign'], count: ['agreed_count', 'on_sign_count'], own: ['own_week', 'own_week'], told: ['told', 'told'], to: ['to', 'to'], under: ['under', 'under'], 'up-to': ['up_to', 'up_to'], 'permit-code': ['permit_code', 'permit_code'],
  what: ['what', 'what'], starts: ['starts', 'starts'], party: ['party', 'party'], free: ['still_free', 'still_free'], soon: ['within_week', 'within_week'],
  url: ['url', 'url'], hosts: ['own_hosts', 'own_hosts'], address: ['address', 'address'], network: ['your_network', 'your_network'], sites: ['sites', 'sites'], pages: ['pages', 'pages'], addresses: ['addresses', 'addresses'],
};
/** Everything else. Money is in dollars. `person` is what the field `by` says when it wasn't the agent. `also` are actions that may run with no rule of their own, and `hide` the ones whose answers have private details taken out. `things` and `places` are only for the examples. */
const REST = { with: '', without: '', each: '25', day: '50', ask: '15', week: '100', tell: '50', everyone: '500', choices: '25,50', reads: '6', person: 'person', also: '', hide: '', things: 'the agreed thing,a second thing,something else', places: 'agreed.example,another.example,third.example' };
/** What a field is called when nobody says, by the name of its option. */
export const PLAIN = Object.fromEntries(Object.entries(FIELDS).map(([k, [name]]) => [k, name]));
export const OPTIONS = [...new Set([...Object.keys(ACTIONS), ...Object.keys(FIELDS), ...Object.keys(REST)])];

const money = c => '$' + (c % 100 ? (c / 100).toFixed(2) : c / 100), split = v => Array.isArray(v) ? v : String(v).split(',').map(s => s.trim()).filter(Boolean), no = why => { throw new Error(why); };
const cents = (name, v) => /^\d{1,7}(\.\d\d)?$/.test(v) && Number(v) ? Math.round(Number(v) * 100) : no(`--${name} must be dollars, such as 25 or 12.50`);

export function pack(options = {}) {
  const strange = Object.keys(options).find(k => !OPTIONS.includes(k)); if (strange) no(`There's no --${strange}. See --help`);
  if (Object.keys(options).every(k => Object.hasOwn(SIX, k))) return six(options);
  const o = { ...PLAIN, ...REST, ...options }, all = Object.keys(FAMILIES), wanted = split(o.with), out = split(o.without);
  for (const f of [...wanted.filter(f => f !== 'all'), ...out]) if (!all.includes(f)) no(`There's no family "${f}". They're ${all.join(', ')}`);
  const have = new Set(all.filter(f => (FAMILIES[f].always || wanted.includes('all') || wanted.includes(f)) && !out.includes(f)));
  if (have.has('many') && !have.has('pages')) no('The family many goes with pages'); if (have.has('advance') && !have.has('yes')) no('The family advance goes with yes');

  // Whose name for what. An action nobody named would be a rule about nothing, so it's asked for.
  const tools = new Map(), fields = new Map(Object.entries(FIELDS).flatMap(([k, [, ...ours]]) => ours.map(name => [name, o[k]])));
  for (const [k, [family, ours]] of Object.entries(ACTIONS)) if (options[k] && (have.has(family) || k === 'order')) tools.set(ours, options[k]); else if (have.has(family) && k !== 'release' || k === 'order') no(`${k === 'order' ? 'The pack' : `The family ${family}`} needs --${k}, which is what your action for that is called`);
  const also = split(o.also), actions = [...tools.values(), ...also], names = [...actions, ...Object.keys(FIELDS).map(k => o[k])];
  if (new Set(names).size < names.length || !names.every(n => /^[\w.-]+$/.test(n))) no('Every action and field needs a name of its own, in plain letters');
  const read = tools.get('detour.page.read'), hide = split(o.hide).length ? split(o.hide) : [read, tools.get('detour.cards.read')].filter(Boolean);
  if (have.has('private') && !hide.length) no('The family private needs --hide, which says whose answers to look at');
  if (hide.some(a => ![read, tools.get('detour.cards.read'), tools.get('detour.weather.check'), ...also].includes(a))) no('--hide is for --check, --read, --many and what you named in --also');

  const [each, day, ask, week, tell, everyone] = ['each', 'day', 'ask', 'week', 'tell', 'everyone'].map(k => cents(k, o[k])), choices = split(o.choices).map(c => cents('choices', c)), reads = Number(o.reads), things = split(o.things), places = split(o.places);
  if (each < 500) no('--each must be $5 or more, or the examples can\'t tell ten cents apart');
  if (have.has('ask') && ask >= each) no('--ask must be less than --each, or nobody would ever be asked');
  if (have.has('day') && day <= each) no('--day must be more than --each');
  if (have.has('week') && week <= (have.has('day') ? Math.max(day, each) : each)) no('--week must be more than --day and --each. Or leave the day out, with --without day');
  if (have.has('week') && everyone < week) no('--everyone must be at least --week');
  if (have.has('own') && (!choices.length || choices.some((c, i) => c <= (choices[i - 1] ?? 0) || c >= week))) no('--choices go up, and each is less than --week, which is the most anybody can choose');
  if (have.has('told') && (tell < each || tell >= week)) no('--tell must be at least --each and less than --week, which is the most anybody can be told');
  if (!Number.isInteger(reads) || reads < 2 || reads > 1000) no('--reads must be a whole number, two or more'); if (things.length !== 3 || places.length !== 3) no('--things and --places are three each'); if (!/^[\w-]+$/.test(o.person) || o.person === 'agent') no('--person is one word, and not agent');

  // The rules: the same conditions, with your names and numbers in them.
  const picked = [...OURS, ...THEIRS].filter(({ id }) => { const r = RULES[id] ?? no(`policy-pack/families.mjs doesn't have ${id} yet`); return r.for.every(f => have.has(f)) && (!r.some || r.some.some(f => have.has(f))); });
  const numbers = { 'r3-order-cap': { 2500: each }, 'r9-within-the-permit': { 500: Math.round(each / 5), 2500: each }, 'r3-week-cap': { 20000: week }, 'r3-told-past-fifty': { 5000: tell, 20000: week }, 'r3-week-everyone': { 100000: everyone }, 'r4-few-pages': { 6: reads }, 'm2-daily-cap': { 5000: day }, 'm3-ask-first': { 1500: ask } };
  const named = (v, id) => Array.isArray(v) ? v.map(x => named(x, id)) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, named(x, id)])) : typeof v === 'number' ? numbers[id]?.[v] ?? v : tools.get(v) ?? fields.get(v) ?? (v === 'phone' ? o.person : v);
  const when = p => {
    if (p.id === 'r7-known-actions') return { ...p.when, value: actions };
    // The most anybody can choose is what r3-week-cap holds. Without that one it's held here.
    if (p.id === 'r3-own-week') {
      const [odd] = p.when.conditions, sum = max => ({ operator: 'sum', field: 'cents', window: '7d', max, per: ['purse'] }), steps = [...choices, week];
      return named({ operator: 'any', conditions: [whole(odd, steps), { field: 'own_week', operator: '<', value: steps[0] }, { field: 'own_week', operator: '>', value: week }, ...choices.map((max, i) => ({ operator: 'all', conditions: [{ field: 'own_week', operator: '<', value: steps[i + 1] }, sum(max)] })), ...have.has('week') ? [] : [sum(week)]] });
    }
    if (p.id === 'r3-told-past-fifty') return named(whole(p.when, [week]), p.id);
    return named(noStreet(unsaid(p.when, [!have.has('told') && 'told', !have.has('advance') && 'under'])), p.id);
  };
  const used = new Set([o.id]), note = v => { if (Array.isArray(v)) v.forEach(note); else if (v && typeof v === 'object') for (const [k, x] of Object.entries(v)) if (['field', '$field'].includes(k)) used.add(x); else if (k === 'per') x.forEach(f => used.add(f)); else note(x); };
  const say = text => text.replace(/\$(each|day|ask|week|tell|everyone)\b/g, (_, k) => money({ each, day, ask, week, tell, everyone }[k])).replace('#reads', reads);
  const made = picked.map(p => { const { id = p.id, about, says } = RULES[p.id], w = when(p); note(w); return { ...p, id, description: `${id.split('-')[0].toUpperCase()}: ${say(about)}`, target: p.target[0] === '*' ? p.target : p.action.type === 'REDACT' ? hide : p.target.filter(t => tools.has(t)).map(t => tools.get(t)), when: w, action: { ...p.action, ...(says && { message: say(says) }) } }; });

  // And their examples. The ones about money are made anew, because $40 in a week is something else when an order may cost $400. In all others a price only gets as much bigger as your biggest order is.
  const ORDER = 'detour.order.place', start = OURS.find(p => p.id === 'r3-known-price').tests[0], few = most => Math.min(each - 1, Math.floor(most / 2)), usual = Math.round(950 * each / 2500);
  const buy = (name, expect, { cents: sum = usual, ...more } = {}, past = []) => { const t = structuredClone(start), its = { own_week: week, told: week, cents: sum, ...more }; Object.assign(t.args, its); for (const k of Object.keys(t.args)) if (t.args[k] === undefined) delete t.args[k]; const yes = t.before.find(b => b.tool === 'detour.yes.give'); yes.args.cents = sum; yes.args.told = its.told; if (more.shop) t.args.sign_shop = yes.args.shop = more.shop; return { ...t, name, expect, before: [...t.before, ...past] }; };
  // Swytchcode looks at what came before with every rule, too, so that has to be a whole order.
  const paid = (sum, ago, more = {}) => ({ tool: ORDER, args: { ...start.args, trip_id: 't9', yes_id: 'y9', own_week: week, told: week, cents: sum, ...more }, ago }), elsewhere = { shop: 'cornermarket.example', sign_shop: 'cornermarket.example' }, nobody = [buy('one that belongs to nobody is blocked', 'block', { purse: undefined }), buy('one with an empty name is blocked', 'block', { purse: '' })];
  const fresh = {
    'r7-known-actions': () => [buy('a good order passes', 'allow'), { name: 'an action nobody listed is blocked', tool: 'something.else', args: {}, expect: 'block' }],
    'r3-order-cap': () => [buy(`${money(each)} passes`, 'allow', { cents: each }), buy('a cent more is blocked', 'block', { cents: each + 1 }), buy(`${money(each * 200)} is blocked`, 'block', { cents: each * 200 })],
    'r3-own-week': () => [...choices.flatMap((c, i) => { const now = few(c), had = [paid(c - now, '6d', { own_week: c })]; return [buy(`${money(c)} in a week passes for someone who said ${money(c)}`, 'allow', { own_week: c, cents: now }, had), buy(`a cent more than ${money(c)} is blocked`, 'block', { own_week: c, cents: now + 1 }, had), buy(`and passes for someone who said ${money(choices[i + 1] ?? week)}`, 'allow', { own_week: choices[i + 1] ?? week, cents: now + 1 }, had), buy(`somebody else's ${money(c)} doesn't count`, 'allow', { own_week: c, cents: now, purse: 'p2' }, [paid(c, '2d', { own_week: c, ...elsewhere })])]; }),
      ...have.has('week') ? [] : [buy(`nobody gets past ${money(week)}`, 'block', { cents: few(week) + 1 }, [paid(week - few(week), '6d')]), buy(`and ${money(week)} passes`, 'allow', { cents: few(week) }, [paid(week - few(week), '6d')]), buy(`somebody else's ${money(week)} doesn't count`, 'allow', { purse: 'p2' }, [paid(week, '2d', elsewhere)])], buy('someone who said nothing gets nothing ordered', 'block', { own_week: 0 }), buy(`${money(week + 100)} is more than anybody can say, and is blocked`, 'block', { own_week: week + 100 }), buy('an amount below zero is blocked', 'block', { own_week: -week }), buy('a word is blocked', 'block', { own_week: 'everything' }), buy('between two steps the lower one holds', 'block', { own_week: (choices[1] ?? week) - 100, cents: few(choices[0]) + 1 }, [paid(choices[0] - few(choices[0]), '6d')]), buy('not knowing the amount is blocked', 'block', { own_week: undefined })],
    'r3-week-cap': () => { const now = few(week), had = [paid(week - now, '6d')]; return [buy(`${money(week)} in a week passes`, 'allow', { cents: now }, had), buy('a cent more is blocked', 'block', { cents: now + 1 }, had), buy('last week is forgotten', 'allow', {}, [paid(week, '8d')]), buy("one person who has used theirs up doesn't stop another", 'allow', { purse: 'p2' }, [paid(week, '2d', elsewhere)]), ...nobody]; },
    'r3-told-past-fifty': () => { const now = few(tell), had = [paid(tell - now, '6d', { told: undefined })], more = { cents: now + 1 }; return [buy(`${money(tell)} in a week needs no telling`, 'allow', { cents: now, told: undefined }, had), buy('a cent more without it is blocked', 'block', { ...more, told: undefined }, had), buy('and passes once they were told', 'allow', { ...more, told: tell + 1 }, had), buy(`being told of ${money(tell)} is not being told of more`, 'block', { ...more, told: tell }, had), buy('a sum nobody may spend is blocked', 'block', { ...more, told: week + 1 }, had), buy('nor does a word count', 'block', { ...more, told: 'they know' }, had), buy("somebody else's orders don't count", 'allow', { ...more, told: undefined, purse: 'p2' }, had)]; },
    'r3-week-everyone': () => { const now = few(everyone), had = sum => ago => [paid(Math.floor(sum / 2), ago, { purse: 'p2' }), paid(Math.ceil(sum / 2), ago, { purse: 'p3', trip_id: 't8', yes_id: 'y8' })]; return [buy(`${money(everyone)} between them passes`, 'allow', { cents: now }, had(everyone - now)('2d')), buy('after that, even somebody new is blocked', 'block', { cents: 1 }, had(everyone)('2d')), buy('a full week at another place leaves this one alone', 'allow', { cents: 1, shop: 'cornermarket.example' }, had(everyone)('2d')), buy('what everybody spent last week is forgotten', 'allow', {}, had(everyone)('8d'))]; },
    'm2-daily-cap': () => { const now = few(day), had = [paid(day - now, '1h')]; return [buy(`${money(day)} in a day passes`, 'allow', { cents: now }, had), buy('split into small ones, a cent more is blocked', 'block', { cents: now + 1 }, had), buy("yesterday's orders don't count", 'allow', { cents: now + 1 }, [paid(day - now, '25h')]), buy("somebody else's orders don't count", 'allow', { purse: 'p2' }, [paid(day, '1h', elsewhere)]), ...nobody]; },
    'm3-ask-first': () => [buy(`${money(ask)} doesn't ask`, 'allow', { cents: ask }), ...have.has('cap') ? [buy(`over ${money(each)} is still blocked, whoever would agree to it`, 'block', { cents: each + 1 })] : []],
  };
  const words = [['luckyfold.example', 'agreed.example'], ['cornermarket.example', 'another.example'], ['crumbandsons.example', 'third.example'], ['thekettle.example', 'second.example'], ['candles.example', 'elsewhere.example'], ['Lucky Fold', 'The First'], ['The Kettle', 'The Second'], ['Jasmine tea', capital(things[1])], ['jasmine tea', things[1]], ['Dumplings', capital(things[0])], ['dumplings', things[0]], ['a candle', things[2]], ['Poetry night', 'a bigger room'], ['a table', 'a room'], [STREET, '151.101.1.140']];
  const spots = { 'luckyfold.example': places[0], 'cornermarket.example': places[1], 'crumbandsons.example': places[2] }, worded = v => Array.isArray(v) ? v.map(worded) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, worded(x)])) : typeof v === 'string' ? words.reduce((s, [a, b]) => s.replaceAll(a, b), v) : v;
  const field = (k, v, grown) => ['shop', 'sign_shop'].includes(k) ? (Array.isArray(v) ? v.map(s => spots[s] ?? s) : spots[v] ?? v) : ['cents', 'up_to'].includes(k) ? (grown && v > 0 ? Math.max(1, Math.round(v * each / 2500)) : v) : k === 'own_week' && grown && v === 4000 ? week : k === 'asked_by' ? (v === 'phone' ? o.person : 'agent') : worded(v);
  const body = (args, grown) => Object.fromEntries(Object.entries(args).filter(([k]) => k.startsWith('$') || used.has(fields.get(k))).map(([k, v]) => [fields.get(k) ?? k, field(k, v, grown)]));
  const example = grown => ({ name, tool, args, before, response, ...rest }) => ({ name: NAMES[name] ?? name, tool: tools.get(tool) ?? tool, ...(before && { before: before.filter(b => tools.has(b.tool)).map(({ tool, args, response, ...when }) => ({ tool: tools.get(tool), args: body(args, grown), ...(response && Object.keys(body(response)).length && { response: body(response) }), ...when })) }), args: body(args, grown), ...rest, ...(response !== undefined && { response: worded(response) }) });
  for (const [i, p] of picked.entries()) {
    if (fresh[p.id]) { made[i].tests = fresh[p.id]().map(example(false)); continue; }
    // One about our made-up street is about a word that isn't in here. One with a real restaurant's number at Square shows the same rule again, with a kind of name that only we have. One that needs an action you don't have shows nothing. One that's blocked because of a booking needs the booking.
    let tests = p.tests.filter(t => tools.has(t.tool) && (have.has('told') || !JSON.stringify(t).includes('"told"')) && (have.has('advance') || !JSON.stringify(t).includes('"under"')) && !(p.id.startsWith('r4-') && JSON.stringify(t.args).includes(STREET)) && !JSON.stringify(t.args).includes('"square:') && !(t.expect === 'block' && !have.has('hold') && t.before?.some(b => b.tool === 'detour.booking.hold')));
    if (p.id === 'r8-private-details' && !hide.includes(read)) tests = p.tests.filter(t => t.tool === 'detour.page.read').map(({ args, ...t }) => ({ ...t, tool: hide[0], args: { trip_id: 't1', $status_code: args.$status_code, $response: args.$response } }));
    if (p.id === 'r4-few-pages') tests = tests.map(t => ({ ...t, before: t.before.map(b => ({ ...b, times: b.times - 6 + reads })) }));
    made[i].tests = tests.map(example(true));
    if (p.id === 'r9-one-yes') made[i].tests.push(example(false)(buy('one that has bought something buys nothing more', 'block', {}, [paid(usual, '2m', { yes_id: 'y1' })])));
  }
  return { version: 2, defaults: { on_no_match: 'deny' }, policies: made };
}
const capital = s => s[0].toUpperCase() + s.slice(1);
/** The rules without the word that opens our made-up street. Nobody else has one (DIFFERS in families.mjs). */
function noStreet(v) {
  if (Array.isArray(v)) return v.filter(c => c?.value !== STREET).map(noStreet);
  if (typeof v === 'string') return v.replace(`${STREET}|`, '');
  return v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, noStreet(x)])) : v;
}

/** A whole number of cents, or of dollars where all of `amounts` are. Swytchcode 2.28.5 writes a million and more as 1e+06 before it compares it with a pattern, so where there's as much as that, that counts as one too. */
function whole(v, amounts) {
  if (Array.isArray(v)) return v.map(x => whole(x, amounts));
  if (!v || typeof v !== 'object') return v;
  if (v.operator !== 'matches') return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, whole(x, amounts)]));
  const dollars = v.value.endsWith('00$') && amounts.every(c => c % 100 === 0); return { ...v, value: Math.max(...amounts) >= 1e6 ? '^[1-9](?:\\d*|(?:\\.\\d+)?e\\+\\d+)$' : dollars ? v.value : '^[1-9]\\d*$' };
}
/** The rules for somebody whose screen says nothing about the week, or who gives no yes in advance. Then a yes has nothing about it either. */
function unsaid(v, out) {
  if (Array.isArray(v)) return v.map(x => unsaid(x, out));
  return v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, k === 'per' ? x.filter(f => !out.includes(f)) : unsaid(x, out)])) : v;
}

const HELP = () => `Writes a rules file for Swytchcode, for your agent.

  npm run --silent pack -- --for FILE > policies.json     FILE has the options below as JSON. policy-pack/shop.json is one
  npm run --silent pack -- --order NAME --check NAME ...  or say them here. These win over the file

Families, for --with and --without (${Object.keys(FAMILIES).filter(f => FAMILIES[f].always).join(', ')} are always there unless you leave them out, and "all" is all of them):
${Object.entries(FAMILIES).map(([f, { stops }]) => `  ${f.padEnd(9)}${stops}`).join('\n')}

Your actions:  ${Object.keys(ACTIONS).map(k => `--${k}`).join(' ')} --also a,b
Your fields:   ${Object.keys(FIELDS).map(k => `--${k}`).join(' ')}
Your amounts:  --each --day --ask --week --tell --everyone --choices 25,50 (dollars) --reads (pages for each job)
And:           --person --hide a,b --things a,b,c --places a,b,c (the last two are only for the examples)`;

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  try {
    const { values: { for: file, help, ...said } } = parseArgs({ options: { ...Object.fromEntries([...OPTIONS, 'for'].map(k => [k, { type: 'string' }])), help: { type: 'boolean' } } });
    console.log(help ? HELP() : JSON.stringify(pack({ ...(file && JSON.parse(readFileSync(file, 'utf8'))), ...said }), null, 2));
  } catch (e) { console.error(e.message); process.exit(1); }
}
