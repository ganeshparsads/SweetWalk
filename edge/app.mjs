// What the page at the address itself (front.mjs) has of the app: what's written on its boards, how it draws minutes as rays, and a small town to find three suggestions in.
// The words are the app's to the letter, with % where something goes in, and a test looks them up there in both languages. The town is made up, and what it suggests goes by the app's own rules: three different things at three different places, none of them farther than somebody said, and the first one is what they're in the mood for, when that's near enough.

export const APP = {
  en: {
    ask: 'What could a walk take the place of?', instead: 'INSTEAD OF', habits: { order: 'ordering in', scroll: 'scrolling', tv: 'TV' },
    move: ['GET ME', 'MOVING'], ways: { any: 'Any', WALK: 'Walk', RUN: 'Run', BIKE: 'Bike' }, how: 'Walking, running or biking?', upTo: { any: 'Go for up to', WALK: 'Walk for up to', RUN: 'Run for up to', BIKE: 'Bike for up to' }, each: '% minutes each way', slider: 'Minutes to get there', mood: "I'm in the mood for", find: "Let's Go!", near: 'Nothing like that within % minutes. This is close by.',
    min: 'MIN', WALK: 'WALK', RUN: 'RUN', BIKE: 'BIKE', stay: 'Stay % minutes, %', home: 'home by %', at: 'at %', go: "I'll go %", leave: 'Leave %.', out: ['SEE YOU', 'OUT THERE'], change: 'Change of plan',
    eyes: 'Phone away, eyes up.', far: '% in % minutes.', felt: ['Sweet!', 'Needed that', 'Worth it!', 'Soggy'],
    today: 'Today', kind: ['GOOD', 'FOOD'], outFor: 'Out for good food', say: 'Say sweet!', said: 'You said sweet', sweet: 'SWEET!', month: 'DECEMBER', days: 'MTWTFSS',
    waits: 'It could be waiting for you', order: 'Your helper orders it when you set off, and you pay there.', ready: 'Have it ready, %', set: ["IT'LL BE", 'READY'], places: 'Your helper places the order when you set off.',
    stopped: 'STOPPED', tried: 'Your helper tried to order a candle for $18.00.', then: ["You didn't ask for that, so it was blocked.", 'Your own order is still on.'],
    sent: ['WHAT', 'WENT OUT'], left: 'Everything that left this phone, written down before it went.',
    list: [['US weather service', 'Asked for the forecast around 45.52,-122.68'], ['Apple Maps', 'Looked for “dumplings” near you'], ['Apple Maps', 'Asked how long it takes to get to 3 of them']],
  },
  es: {
    ask: '¿En vez de qué podrías salir a caminar?', instead: 'EN VEZ DE', habits: { order: 'pedir a domicilio', scroll: 'ver el teléfono', tv: 'ver la tele' },
    move: ['QUIERO', 'MOVERME'], ways: { any: 'Cualquiera', WALK: 'A pie', RUN: 'Corriendo', BIKE: 'En bici' }, how: '¿A pie, corriendo o en bici?', upTo: { any: 'Salir hasta', WALK: 'Caminar hasta', RUN: 'Correr hasta', BIKE: 'Ir en bici hasta' }, each: '% minutos de ida', slider: 'Minutos para llegar', mood: 'Tengo ganas de', find: '¡Vamos!', near: 'No hay nada así a menos de % minutos. Esto queda cerca.',
    min: 'MIN', WALK: 'CAMINA', RUN: 'CORRE', BIKE: 'BICI', stay: 'Quédate % minutos, %', home: 'en casa a las %', at: 'a las %', go: 'Voy %', leave: 'Sal %.', out: ['NOS VEMOS', 'AFUERA'], change: 'Cambio de plan',
    eyes: 'Guarda el teléfono y mira alrededor.', far: '% en % minutos.', felt: ['¡Genial!', 'Me hacía falta', 'Valió la pena', 'Lluvioso'],
    today: 'Hoy', kind: ['BUENA', 'COMIDA'], outFor: 'Un paseo por buena comida', say: '¡Di genial!', said: 'Dijiste genial', sweet: '¡GENIAL!', month: 'DICIEMBRE', days: 'LMXJVSD',
    waits: 'Te podría estar esperando', order: 'Tu ayudante lo pide cuando sales, y pagas ahí.', ready: 'Tenerlo listo, %', set: ['VA A ESTAR', 'LISTO'], places: 'Tu ayudante hace el pedido cuando sales.',
    stopped: 'DETENIDO', tried: 'Tu ayudante intentó pedir una vela por $18.00.', then: ['No lo pediste, así que se bloqueó.', 'Tu propio pedido sigue en pie.'],
    sent: ['LO QUE', 'SALIÓ'], left: 'Todo lo que salió de este teléfono, anotado antes de salir.',
    list: [['Servicio meteorológico de EE. UU.', 'Pidió el pronóstico cerca de 45.52,-122.68'], ['Apple Maps', 'Buscó “dumplings” cerca de ti'], ['Apple Maps', 'Preguntó cuánto se tarda en llegar a 3 de ellos']],
  },
};
/** One of its sentences with what goes in. */
export const put = (sentence, ...some) => some.reduce((all, one) => all.replace('%', () => one), sentence);

// MARK: The town

/** What there is to go out for, and the colors it has on a board in plum. */
export const THINGS = {
  dumplings: { en: 'Dumplings', es: 'Dumplings', color: 'over-plum' }, live: { en: 'Live music', es: 'Música en vivo', color: 'tomato' }, sunset: { en: 'A sunset', es: 'Un atardecer', color: 'honey' }, coffee: { en: 'Coffee', es: 'Un café', color: 'persimmon' }, new: { en: 'Somewhere new', es: 'Un lugar nuevo' },
  bread: { en: 'Warm bread', es: 'Pan caliente', color: 'honey' }, park: { en: 'A park', es: 'Un parque', color: 'over-pond' }, lemons: { en: 'Lemons', es: 'Limones', color: 'over-lemon' }, books: { en: 'Books', es: 'Libros', color: 'over-pond' }, records: { en: 'Records', es: 'Discos', color: 'tomato' }, cream: { en: 'Ice cream', es: 'Helado', color: 'radish' },
};
/** What somebody can be in the mood for here: the five lines of the poster, in its order. */
export const MOODS = ['dumplings', 'live', 'sunset', 'coffee', 'new'];
/** How somebody can get there. "Any" is on foot or by bike, as in the app: nobody is made to run who hasn't said so. */
export const WAYS = ['any', 'WALK', 'RUN', 'BIKE'];
/** Every place there is and what for, with the minutes on foot, running and by bike, when to go, and how long to stay. Those for a mood come first, and then whatever else there is. */
const TOWN = [
  ['dumplings', 'Lucky Fold', 14, 7, 5, '6:30', 20], ['live', 'Side B', 7, 4, 3, '7:10', 40], ['live', 'The Cellar', 13, 7, 5, '7:30', 45], ['sunset', 'Heron Park', 18, 9, 5, '4:05', 15], ['sunset', 'Kite Hill', 22, 11, 7, '4:00', 15],
  ['coffee', 'Crumb & Sons', 22, 11, 7, '3:10', 25], ['coffee', 'The Kettle', 9, 5, 3, '3:20', 25], ['coffee', 'Slow Pour', 4, 2, 1, '3:30', 25],
  ['bread', 'Crumb & Sons', 22, 11, 7, '4:15', 10], ['park', 'Heron Park', 18, 9, 5, '3:15', 20], ['lemons', 'Corner Market', 17, 9, 5, '5:10', 10], ['books', 'Second Chapter', 5, 3, 2, '4:30', 25], ['records', 'Side B', 7, 4, 3, '4:45', 25], ['cream', 'Two Scoops', 5, 3, 2, '3:45', 15],
];
const ALL = TOWN.flatMap(([what, place, foot, run, bike, leave, stay]) => [['BIKE', bike], ['RUN', run], ['WALK', foot]].map(([way, minutes]) => ({ what, place, way, minutes, leave, stay })));
/** How many minutes there can be, how many there are at first, and from how many on something else is up. */
export const LEAST = 5, MOST = 30, FIRST = 15, FROM = [5, 7, 9, 14, 18, 22];
/** Which three are up for a mood, so many minutes and a way to get there: the farthest that still fits and is what they're in the mood for, and then others that are told apart by what they're for, where they are and what color they have. With any way, whoever can walk there isn't sent by bike. Coffee only fills in. When nothing they're in the mood for is near enough, all three are something else, and the board says so. */
const three = (mood, limit, how) => {
  const fits = c => c.minutes <= limit && (how === 'any' ? c.way === 'WALK' || c.way === 'BIKE' && !ALL.some(o => o.way === 'WALK' && o.what === c.what && o.place === c.place && o.minutes <= limit) : c.way === how), late = c => c.what === 'coffee', wants = ['dumplings', 'live', 'sunset'];
  const all = ALL.filter(fits).toSorted((a, b) => late(a) - late(b) || b.minutes - a.minutes), up = all.filter(c => c.what === mood).slice(0, 1);
  for (const c of all) if (up.length < 3 && c.what !== mood && !wants.includes(c.what) && up.every(o => o.place !== c.place && o.what !== c.what && THINGS[o.what].color !== THINGS[c.what].color)) up.push(c);
  return up;
};
/** Every suggestion that ever comes up, in the order they'd lie beside each other. */
export const CARDS = (() => { const seen = new Set(WAYS.flatMap(how => MOODS.flatMap(mood => FROM.flatMap(from => three(mood, from, how))))); return ALL.filter(c => seen.has(c)); })();
/** The three as places in that list. */
export const suggested = (mood, limit, how = 'any') => three(mood, limit, how).map(c => CARDS.indexOf(c)).toSorted((a, b) => a - b);
/** When somebody's home again who leaves at that time, walks there, stays and walks back. */
export const back = ({ leave, minutes, stay }) => { const [h, m] = leave.split(':').map(Number), all = h * 60 + m + 2 * minutes + stay; return `${Math.floor(all / 60)}:${String(all % 60).padStart(2, '0')}`; };
/** A month of it: on which days somebody went out, for what, and how many minutes it was. December of 2026 begins on a Tuesday. */
export const MONTH = { blank: 1, days: 31, out: { 2: ['honey', 14], 3: ['plum', 14], 4: ['pond', 18], 6: ['persimmon', 9], 8: ['plum', 14], 9: ['tomato', 13], 11: ['pond', 18], 12: ['lemon', 17], 13: ['honey', 22], 15: ['plum', 14], 17: ['tomato', 7], 18: ['pond', 5], 19: ['persimmon', 22], 20: ['lemon', 17], 22: ['plum', 14], 23: ['honey', 22], 24: ['persimmon', 9], 26: ['pond', 18], 27: ['lemon', 17] } };

// MARK: Minutes, drawn

/** Out from behind a word that reaches both edges, one above it and one below in turn, the way the app does it (Burst.swift). Each ray is narrow where it starts. */
export function shout(count, width, height, word) {
  const unit = width / 390, clear = word / 2 + 20 * unit, spread = Math.atan((width / 2 - 26 * unit) / clear) * 0.97, whole = n => Math.round(n);
  return Array.from({ length: count }, (_, i) => {
    const down = i % 2, many = down ? count >> 1 : count + 1 >> 1, place = i >> 1, lean = -spread + 2 * spread * place / (many - 1), near = clear / Math.cos(lean), edge = Math.min((height / 2 - 22 * unit) / Math.cos(lean), (width / 2 - 10 * unit) / Math.max(1e-6, Math.abs(Math.sin(lean)))), far = Math.max(near + 12 * unit, near + (edge - near) * (place % 2 ? 0.66 : 1));
    const s = Math.sin(lean), c = (down ? 1 : -1) * Math.cos(lean), at = (r, side) => `${whole(width / 2 + s * r - c * side)} ${whole(height / 2 + c * r + s * side)}`, wide = Math.min(2.6 * unit + (far - near) * 0.038, 8.5 * unit) * 1.4;
    return `M${at(near, 4 * unit)}L${at(far, wide)} ${at(far, -wide)} ${at(near, -4 * unit)}z`;
  }).join('');
}
