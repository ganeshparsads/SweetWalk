// What somebody sees who types the server's address into a browser. The poster comes first: seven stripes with what gets people out, as tall as the window, in our own painted letters. Under it the page says what Sweet Walk is and why, and then it's made of the app's own boards (app.mjs) and tells one walk in the order it happens: what for and instead of what, how far, three suggestions, the way there, and what's left of it afterwards.
// The start board in the middle works like the one in the app. Whoever moves the minutes or picks something else gets three other suggestions, and the walk under them is the first of those. Its words are in copy.mjs.
// The page has no script. Everything on it that does something is a field in no form: a slider, choices and ticks. So a finger, a mouse, a keyboard and whoever listens get the same, and none of it is a step to go back through. The slider's knob is where the style reads the minutes from: something is hung on it that the style can follow the way it follows a page being scrolled. A browser that can't do that shows six choices of minutes in its place, and one that can't tell which three are up shows the first three.
// Nothing on it comes from anywhere else, so opening it tells nobody anything. Every sign and title is drawn (signs.mjs), because a font would be one more thing to fetch, and because the letters are the same ones on every computer that way. With no motion everything lies where it ends up.
import { APP, CARDS, FIRST, FROM, LEAST, MONTH, MOODS, MOST, THINGS, WAYS, back, put, shout, suggested } from './app.mjs';
import { COPY } from './copy.mjs';
import { written } from './privacy.mjs';
import { HOMES, preview } from './share.mjs';
import { LOGO, SIGNS, TITLES } from './signs.mjs';

/** What the copy doesn't have. Whatever is in a picture gets said to people who can't see it, and what a button to Apple says. */
const OWN = {
  en: {
    shows: 'The trailer: signs for walks, a walk, and what comes of it. All that is said is also written on the screen.',
    seen: ['The app suggests dumplings fourteen minutes away, and says how long you would stay and when you would be home.', 'What the walk is for fills the screen in large letters. Under it are a bar for each minute, and a button for when you are there.', 'A month as a grid of small squares. Every day out has a ring of rays in it.'],
    join: 'Join the beta', opens: 'It opens in TestFlight, which is what Apple has for trying apps early.', get: 'Get it in the App Store',
  },
  es: {
    shows: 'El tráiler: letreros para paseos, un paseo, y lo que queda de él. Todo lo que se dice también está escrito en la pantalla. En inglés.',
    seen: ['La app propone dumplings a catorce minutos, y dice cuánto te quedarías y a qué hora estarías en casa. En inglés.', 'El motivo del paseo llena la pantalla en letras grandes. Debajo hay una barra por cada minuto, y un botón para cuando llegas. En inglés.', 'Un mes como una cuadrícula de cuadros pequeños. Cada día que saliste tiene un anillo de rayos. En inglés.'],
    join: 'Únete a la beta', opens: 'Se abre en TestFlight, lo que tiene Apple para probar apps antes de tiempo.', get: 'Consíguela en la App Store',
  },
};
export const WORDS = Object.fromEntries(Object.entries(COPY).map(([lang, copy]) => [lang, { ...copy, own: OWN[lang], app: APP[lang] }]));
/** The poster's own words, a line for each stripe. The last stripe has two, and those are the sign over the form too. */
const LINES = { en: ['Walks for', 'dumplings', 'live music', 'sunsets', 'coffee', 'somewhere new'], es: ['Paseos por', 'dumplings', 'música en vivo', 'el atardecer', 'un café', 'un lugar nuevo'] }, STRIPES = ['plum', 'tomato', 'pond', 'honey', 'kraft', 'radish', 'lemon', 'lemon'];
/** The poster as one sentence, for whoever listens to it. */
export const poster = lang => { const [first, ...rest] = LINES[lang]; return `${first} ${rest.join(', ')}, ${WORDS[lang].beta.sign.join(' ').toLowerCase()}`; };
/** Ground and paint, by their names in DESIGN.md. Four of them are here turned over as well, the way a card does that on a board as dark as itself. */
export const PAIRS = { plum: ['#4a1036', '#ffb36b'], tomato: ['#bd2c19', '#ffebc2'], pond: ['#0f3d63', '#a9ebc6'], honey: ['#f2a900', '#4a1c0a'], kraft: ['#cdae80', '#38230f'], radish: ['#f7c6cf', '#9c1038'], persimmon: ['#f0802f', '#3b1206'], lemon: ['#0b4a30', '#ffd93d'], storm: ['#2c3846', '#ffd93d'], receipt: ['#f7f1e3', '#2b2118'] };
const OVER = ['plum', 'pond', 'lemon', 'radish'];
/** The files the page can show, by their names in docs/screens, and the trailer with its still. They're put beside the Worker when it's deployed (shown.mjs). */
export const FILM = 'trailer.mp4', STILL = 'trailer.jpg', SCREENS = ['7-results.jpg', '12-walking.jpg', '39-month.jpg'];
/** How large those pictures are. The browser keeps the room for them, so nothing jumps when they come. */
const SIZE = [603, 1311], STILLS = [1280, 720];
/** What the helper would order, and for how much: the first thing in our own practice shop (server/street.mjs). */
export const PRICE = '$9.50';
/** Three habits, what the poster has instead of each, and in which colors. */
export const SWAPS = [['order', 'dumplings', 'plum'], ['scroll', 'sunset', 'honey'], ['tv', 'live', 'tomato']];
/** What somebody can say afterwards, in which colors, and in how many lines. */
const FELT = ['over-lemon', 'radish', 'honey', 'storm'];

// MARK: What's painted. `node edge/borrow.mjs` draws all of it

const loud = line => line.toLocaleUpperCase('es');
/** The cuts of the poster. Each is drawn for a window of one size and used for shapes up to the next one, so that its letters are pulled as little as possible: how wide the margin is there, how high the head with the logo, how much air there is between two lines, and how finely it's drawn. */
export const CUTS = [
  { upto: 0.68, size: [390, 750], margin: 19.5, head: 52, gap: 13, high: 160, far: 0.9 },
  { upto: 1.12, size: [768, 960], margin: 38.4, head: 62, gap: 16, high: 160, far: 0.9 },
  { upto: Infinity, size: [1440, 830], margin: 72, head: 56, gap: 12, high: 180, far: 1 },
];
/** How wide the signs on the boards are for their height. A sign fills its place the way it does in the app, in the letters that need the least pulling for it. Spanish needs more room for the same thing. */
export const SHAPES = { en: { card: 4.4, board: 4.9, line: 8.6, kind: 4, felt1: 3.2, felt2: 6.7 }, es: { card: 5.2, board: 5.8, line: 8.6, kind: 4, felt1: 3.4, felt2: 7 } };
/** The word for a walk. A long one gets two lines, so its letters stay fat. */
const felt = word => word.length < 11 ? [word] : [word.slice(0, word.lastIndexOf(' ')), word.slice(word.lastIndexOf(' ') + 1)];
/** What's painted in every language: the eight lines of the poster, which are there in every cut, and every sign on the boards with its shape. */
export const painted = () => Object.fromEntries(Object.entries(WORDS).map(([lang, { app, beta, done }]) => { const shape = SHAPES[lang], as = (how, ...lines) => lines.flat().map(line => [loud(line), shape[how]]); return [lang, { stripes: [...LINES[lang], ...beta.sign].map(loud), more: [
  ...as('board', SWAPS.flatMap(([habit, what]) => [THINGS[what][lang], app.habits[habit]]), app.instead), ...as('card', [...new Set(CARDS.map(c => c.what))].map(what => THINGS[what][lang]), app.stopped, app.month), ...as('line', app.move, app.out, app.set), ...as('kind', app.kind, app.sent),
  ...app.felt.map(felt).flatMap(all => all.map(line => [loud(line), shape[`felt${all.length}`]])), ...done.sign.map(line => [loud(line), 7]) ] }]; }));
/** Every word that's written in the letters of the titles, and every number of minutes in a ring. */
export const titled = () => [...new Set([...Object.values(WORDS).flatMap(w => [w.hero.line, w.ask.title, w.three.title, w.after.title, w.film.title, w.helper.title, w.privacy.title, w.wrong.title, w.full.title]), 'Sweet Walk', ...CARDS.map(c => `${c.minutes}`)].join(' ').split(' '))];

const svg = (box, inside, more = '') => `<svg viewBox="${box.join(' ')}"${more}>${inside}</svg>`;
/** What a letter is called on the page: which alphabet it's from, and which one it is. */
const called = (from, c) => `${from}${/[a-z\d]/i.test(c) ? c : c.codePointAt(0)}`, use = (from, line, [left, wide, ...at]) => ({ left, wide, inside: [...line].map((c, i) => c === ' ' ? '' : `<use href=#${called(from, c)}${at[i] ? ` x=${at[i]}` : ''} />`).join('') });
/** A painted line in one of the cuts. A line that hasn't been drawn yet leaves a hole, until `node edge/borrow.mjs` has run. */
const line = (lang, cut, text) => { const { high, at } = SIGNS[lang]?.[cut] ?? {}; return { high, ...use('abc'[cut], loud(text), at?.[loud(text)] ?? []) }; }, NONE = 6;
/** Which of the cuts a sign of that shape is painted in: of those that have it, the one that's closest. */
export const nearest = (wides, shape) => wides.reduce((best, wide, k) => wide && (best < 0 || Math.abs(Math.log(wide / shape)) < Math.abs(Math.log(wides[best] / shape))) ? k : best, -1);
const cutOf = (lang, text, shape) => Math.max(0, nearest(CUTS.map((_, k) => { const it = SIGNS[lang]?.[k]; return it?.at[loud(text)]?.[1] / it?.high || 0; }), shape));
const sign = (lang, text, shape) => { const { high, left, wide, inside } = line(lang, cutOf(lang, text, shape), text); return svg([left, -high - NONE, wide, high + 2 * NONE], inside, ' preserveAspectRatio=none'); };
/** Several of them, one under the other, as they are. The words are there for whoever listens to the page or looks for something on it, and what's seen is the drawing. */
const signs = (lang, some) => some.map(text => `<span><b>${text}</b><i inert>${sign(lang, text, 7)}</i></span>`).join(' ');
/** What's written on a board in one shape, in one line or several. */
const drawn = (lang, how, ...lines) => lines.flat().map(text => sign(lang, text, SHAPES[lang][how])).join(''), board = (lang, how, ...lines) => `<span class="signs is-${how}" inert>${drawn(lang, how, ...lines)}</span>`;
/** Words in the letters of the titles. Each is a drawing as high as the line, so they go onto the next line like any others. */
const word = text => { const { em } = TITLES, { left, wide, inside } = use('', text, TITLES.at?.[text] ?? []); return svg([left, Math.round(em * -0.75), wide, em], inside); }, title = text => `<b>${text}</b><i inert>${text.split(' ').map(one => word(one)).join('')}</i>`;
/** The logo: the shoe print with its soft rays behind it, one of the two drawings there are of it. `shoe` is what's printed in the middle. */
const logo = ({ rays, soft }, shoe) => svg([-500, -500, 1000, 1000], `<path opacity="${soft}" d="${rays}"/>${shoe}`, ' aria-hidden="true"'), NAME = () => `${logo(LOGO.small, `<path d="${LOGO.small.shoe}"/>`)}<span class="title">${title('Sweet Walk')}</span>`;
/** The minutes round their number, a ray for each, long and short in turn. A circle is as long as there are minutes, and the style leaves a gap after every ray. It begins where one of the long ones is right at the top, as in the app, and an odd number has its two long ones in a row at the foot. */
const begins = n => Math.round(-90 - 360 / n * ((n % 2 ? n >> 1 : 0) + 0.11));
const ring = (lang, { minutes: n, way }) => { const { app } = WORDS[lang]; return `<span class=ring><svg aria-hidden="true"><circle pathLength=${n} /><circle pathLength=${n} /></svg><i inert>${word(`${n}`)}</i><b>${n}</b><small>${app.min}<br>${app[way]}</small></span>`; };

// MARK: The style

/** The style without its remarks, its lines and whatever else only we need. */
const tight = css => css.replace(/\/\*[^]*?\*\/|\n */g, '').replace(/;? *(?=[{}])|(?<=[{;:,>~}]) +| +(?=[>~])|\b0(?=\.\d)/g, '').replace(/ ([*\/]) /g, '$1').replaceAll('--ground', '--g').replaceAll('--paint', '--p');
/** Where the page gets wide. That's in letters, so whoever has large ones keeps the page of a phone for longer. */
const WIDE = '(min-width: 62.5rem)';
const EDGE = 'var(--edge)', SOFT = 'cubic-bezier(0.22, 1, 0.36, 1)', each = (some, rule) => some.map(rule).join('\n');
/** Which cut of the poster shows in a window of which shape, and how its rows share that window out. A browser that can't tell shows the first one, and so does a wide window, where the poster has the letters of a phone. The logo isn't on it there, so the first line begins right under its edge. */
const wide = lang => { const { size: [, high], gap } = CUTS[0], air = gap / high * 50, [first, ...rest] = SIGNS[lang]?.[0].rows ?? [1]; return `.stripes { grid-template-rows: ${[first + air, ...rest, air].map(n => `${+n.toFixed(1)}fr`).join(' ')}; } .top + .face { padding-top: ${air.toFixed(1)}cqh; }`; };
const cuts = lang => CUTS.map(({ size: [, high], head, gap }, k) => { const parts = [head / high * 100, ...(SIGNS[lang]?.[k].rows ?? []), gap / high * 50], shows = (n, how) => `.face > :nth-child(${n + 1}) { display: ${how}; }`, rule = `.stripes { grid-template-rows: ${parts.map(n => `${+n.toFixed(1)}fr`).join(' ')}; } ${k ? shows(k - 1, 'none') : ''} ${shows(k, 'block')}${k ? '' : ` @media ${WIDE} { ${wide(lang)} }`}`; return k ? `@media not all and ${WIDE} { @container poster (min-aspect-ratio: ${Math.round(CUTS[k - 1].upto * 100)}/100) { ${rule} } }` : rule; }).join('\n');
/** The shapes of the signs in a language. */
const shapes = lang => each(Object.entries(SHAPES[lang]), ([name, shape]) => `.is-${name} > svg { aspect-ratio: ${shape}; }`);
/** The pairs of colors, and those that are the wrong way round here. */
const COLORS = Object.fromEntries([...Object.entries(PAIRS), ...OVER.map(name => [`over-${name}`, PAIRS[name].toReversed()])]);
/** Four of them are bright rather than clear: enough for a sign or a button, and too little for sentences. On a wide screen those are in another color from the palette there, and on the two loudest they lie on a slip of paper. */
const SLIP = '--slip: #ffebc2; --ink: #3b1206; --pad: 0.875rem 1.125rem;', CLEAR = { tomato: SLIP, persimmon: SLIP, radish: '--ink: #4a1036;', 'over-radish': '--ink: #f7f1e3;' };
const pair = name => `--ground: ${COLORS[name][0]}; --paint: ${COLORS[name][1]}; ${CLEAR[name] ?? ''}`;

/** Everything the start board can be asked: a way to get there, a mood and a stretch of minutes are one number, and that's what the style goes by. They're counted closely, because Chromium looks up none over 255. */
const A_MOOD = FROM.length, A_WAY = A_MOOD * MOODS.length;
export const ASKED = WAYS.flatMap((how, w) => MOODS.flatMap((mood, m) => FROM.map((from, s) => { const up = suggested(mood, from, how); return { k: w * A_WAY + (m + 1) * A_MOOD + s + 1, up, far: mood !== 'new' && CARDS[up[0]].what !== mood }; })));
const FIRST_UP = suggested(MOODS[0], FIRST), when = some => some.map(({ k }) => `style(--k: ${k})`).join(' or ');
/** Those that can be the first of the three, and so the walk under them. */
const LEADS = [...new Set(ASKED.map(({ up }) => up[0]))].toSorted((a, b) => a - b), GOALS = [...new Set(LEADS.map(i => CARDS[i].what))];
/** Which cards are up, and which walk is under them. Those that are up at first are there without being asked for, and go when something else is. */
const ups = () => [
  ...CARDS.map((_, i) => [i, ASKED.filter(({ up }) => up.includes(i))]).filter(([, some]) => some.length).map(([i, some]) => FIRST_UP.includes(i) ? `@container not (${when(some)}) { .deck > .c${i} { display: none; } }` : `@container ${when(some)} { .deck > .c${i} { display: flex; } }`),
  `@container ${when(ASKED.filter(({ far }) => far))} { .near { display: block; } }`,
  ...LEADS.toSorted((a, b) => (b === FIRST_UP[0]) - (a === FIRST_UP[0])).map(i => { const { what, minutes } = CARDS[i], some = when(ASKED.filter(({ up }) => up[0] === i)), rest = `.walk { ${pair(THINGS[what].color)} } .bars > :nth-child(n + ${minutes + 1}) { display: none; }`; return FIRST_UP[0] === i ? `.walk { ${pair(THINGS[what].color)} } @container not (${some}) { .walk .t0, .walk .w${i} { display: none; } } @container ${some} { ${rest} }` : `@container ${some} { .walk .t${GOALS.indexOf(what)}, .walk .w${i} { display: block; } ${rest} }`; }),
].join('\n');
/** How far along the slider's way its knob is with so many minutes, counted from the right, where most of them are. The bounds lie between two minutes, because no two browsers agree on what's exactly there. */
const along = minutes => Math.round((MOST - minutes) / (MOST - LEAST) * 100), KNOB = FROM.map((from, s) => `${s === FROM.length - 1 ? 0 : along(FROM[s + 1] - 0.5)}%, ${s ? along(from - 0.5) - 0.01 : 100}% { --s: ${s + 1}; }`).join(' ');
/** The same minutes as choices, for a browser that can't follow the knob. */
export const FEW = [5, 10, 15, 20, 25, 30];

const STYLE = tight(`
@property --n { syntax: '<number>'; inherits: true; initial-value: ${FIRST}; }
@property --s { syntax: '<integer>'; inherits: true; initial-value: ${FROM.findLastIndex(from => from <= FIRST) + 1}; }
@property --m { syntax: '<integer>'; inherits: true; initial-value: 1; }
@property --w { syntax: '<integer>'; inherits: true; initial-value: 0; }
@property --k { syntax: '<integer>'; inherits: true; initial-value: 0; }
* { box-sizing: border-box; }
html { background: #4a1036; color: #ffb36b; font-size: clamp(100%, 0.5rem + 0.555vw, 140%); -webkit-text-size-adjust: 100%; -webkit-tap-highlight-color: transparent; }
body { font: 500 1.1875rem/1.5 ui-rounded, 'Segoe UI Variable Text', 'Segoe UI', Roboto, system-ui, sans-serif; text-wrap: pretty; --edge: 5vw; }
body, h1, h2, h3, p, figure, ul, fieldset { margin: 0; padding: 0; border: 0; min-width: 0; }
${each(Object.keys(COLORS), name => `.${name} { ${pair(name)} }`)}
${Object.keys(COLORS).map(name => `.${name}`).join(', ')} { background: var(--ground); color: var(--paint); }
b { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); white-space: nowrap; }
strong { font-weight: 800; }
svg { display: block; fill: currentColor; overflow: visible; }
.store { position: absolute; width: 0; height: 0; }
/* A title is a row of drawings, one for each word. Each is as high as the line, and has the space after it. */
.title { line-height: 0; }
.title i > svg { display: inline-block; height: 1em; margin: 0.02em 0.23em 0.02em 0; vertical-align: -0.25em; }
.title i > :last-child { margin-right: 0; }

/* The poster. It's as tall as the window, and its rows share that out the way each cut was drawn. */
.poster { container: poster / size; height: max(100svh, 33rem); }
.stripes { display: grid; height: 100%; background: #0b4a30; }
.top, .face { position: relative; padding: 0 5vw; min-width: 0; min-height: 0; }
.face > svg { display: none; width: 100%; height: 100%; min-height: 0; }
.top { display: flex; align-items: center; gap: 1.1cqh; font-size: 2.9cqh; padding-top: 0.6cqh; }
.top > svg { width: 5.4cqh; }
@media (orientation: portrait) { .poster { min-height: 35rem; } }
@container poster (min-aspect-ratio: 98/100) { .top { font-size: 2.8cqh; padding-top: 0; } .top > svg { width: 4.8cqh; } }

/* Under it. */
section { position: relative; padding: clamp(5rem, 8vw, 7.5rem) ${EDGE}; display: grid; gap: 2.5rem; }
section > div, li { min-width: 0; }
h2, .big { font-size: min(13vw, clamp(2.375rem, 4.6vw, 4.5rem)); text-wrap: balance; }
h3 { font-size: 1.875rem; line-height: 0; }
section p { max-width: 36rem; }
.title + p { margin-top: 1.25rem; }
.large { font-size: clamp(1.25rem, 1.6vw, 1.4375rem); line-height: 1.45; }
.pill { display: flex; align-items: center; justify-content: center; min-height: 3.75rem; padding: 0.5rem 1.5rem; border-radius: 1.875rem; font: inherit; font-weight: 700; line-height: 1.2; text-align: center; text-decoration: none; background: var(--paint); color: var(--ground); cursor: pointer; }
.why .pill { display: inline-flex; margin-top: 2rem; }
.why h2 { font-size: min(13vw, clamp(2.5rem, 5.6vw, 5.5rem)); }

/* A card is a small board: round corners, two colors, and 20 points inside. */
.card { border-radius: 2.125rem; padding: 1.25rem; display: flex; flex-direction: column; gap: 1rem; position: relative; }
.card p, .card strong { line-height: 1.3; }
.signs { display: grid; gap: 0.5rem; }
.signs > svg { width: 100%; }
.pile { display: grid; }
.pile > * { grid-area: 1 / 1; }
.pile > :not(:first-child) { visibility: hidden; }
label { cursor: pointer; }
label > input { position: absolute; opacity: 0; width: 1px; height: 1px; margin: 0; pointer-events: none; }
.chips { display: flex; flex-wrap: wrap; gap: 0.5rem; }
.chips label { position: relative; display: flex; align-items: center; min-height: 2.75rem; padding: 0.25rem 1rem; border: 2px solid; border-radius: 1.375rem; font-size: 1.0625rem; font-weight: 600; line-height: 1.2; }
.chips :checked + span { color: var(--ground); }
.chips label:has(:checked) { background: var(--paint); border-color: var(--paint); }
:focus-visible, label:has(:focus-visible), .track:has(:focus-visible) { outline: 4px solid currentColor; outline-offset: 4px; }
label :focus-visible, .track :focus-visible { outline: 0; }
${each(SWAPS.slice(1), ([, , color], i) => `.swap:has(.h${i + 2}:checked) { ${pair(color)} }`)}
.swap:not(:has(.h1:checked)) .pile > :first-child, .felt:not(:has(.h1:checked)) .pile > :first-child { visibility: hidden; }
${[2, 3, 4].map(n => `:has(.h${n}:checked) > .pile > :nth-child(${n})`).join(', ')} { visibility: visible; }

/* The start board. */
.scope { timeline-scope: --knob; --on: 1; }
.state { --k: calc(var(--w) + var(--m) * ${A_MOOD} + var(--s)); animation: minutes linear both; animation-timeline: --knob; animation-range: entry 100% exit 0%; }
@keyframes minutes { from { --n: ${MOST}; } to { --n: ${LEAST}; } ${KNOB} }
${each(MOODS.slice(1).map((_, i) => [i + 2, `.state:has(.m${i + 2}:checked)`]), ([n, is]) => `${is} { --m: ${n}; } ${is} .mood .pile > :nth-child(${n}) { visibility: visible; }`)}
.state:not(:has(.m1:checked)) .mood .pile > :first-child { visibility: hidden; }
.play { gap: 1.75rem; }
.play > h3 { margin-top: 0.75rem; scroll-margin-top: 1.5rem; }
.start { display: grid; gap: 0.75rem; }
.far { font-size: 1.5rem; }
.far::before, .num::before { counter-reset: n calc(var(--n)); content: counter(n); }
.by > :not(:first-child), .near { display: none; }
${each(WAYS.slice(1), (_, i) => `.state:has(.y${i + 2}:checked) { --w: ${(i + 1) * A_WAY}; } .state:has(.y${i + 2}:checked) .by > :nth-child(${i + 2}) { display: inline; }`)}
.state:not(:has(.y1:checked)) .by > :first-child { display: none; }
.track { position: relative; overflow: hidden; height: 3rem; border: 2px solid; border-radius: 1.5rem; margin-top: auto; }
.track::before { content: ''; position: absolute; inset: 0 auto 0 0; width: calc((100% - 2.75rem) * (var(--n) - ${LEAST}) / ${MOST - LEAST} + 2.75rem); border-radius: 1.375rem; background: currentColor; }
[type=range] { position: relative; appearance: none; -webkit-appearance: none; display: block; width: 100%; height: 100%; margin: 0; background: none; cursor: pointer; touch-action: pan-y; }
::-webkit-slider-thumb { -webkit-appearance: none; anchor-name: --thumb; width: 2.75rem; height: 2.75rem; border: 0.5rem solid var(--paint); border-radius: 50%; background: var(--ground); }
.track > i { position: absolute; top: 0; left: anchor(--thumb left, 7px); width: 2.75rem; height: 1px; view-timeline: --knob inline; pointer-events: none; }
/* A browser that can't look up what was asked would leave the same three up, so there it has nothing to press. */
.start .chips { display: none; }
.tries { display: none; }
@container style(--on: 1) { .start :is(.mood, .move) > .chips:not(.few) { display: flex; } .tries { display: block; } }
@supports not (selector(::-webkit-slider-thumb) and (timeline-scope: --a) and (anchor-name: --a) and (view-timeline: --a inline)) {
  .track { display: none; }
  @container style(--on: 1) { .start .few { display: flex; } }
  ${each(FEW, (n, i) => `.state:has(.n${i + 1}:checked) { --n: ${n}; --s: ${FROM.findLastIndex(from => from <= n) + 1}; }`)}
}
.near { margin-top: -0.75rem; }
.mood .pile { flex: 1; align-items: center; }
.find { min-height: 4.5rem; border-radius: 2.25rem; }

/* The suggestions lie beside each other, and on a phone the next one looks in at the edge. */
.deck { list-style: none; display: flex; gap: 0.75rem; margin: 0 calc(0px - ${EDGE}); padding: 0 ${EDGE}; overflow-x: auto; scroll-snap-type: x mandatory; scroll-padding: 0 ${EDGE}; scrollbar-width: none; }
.deck > * { flex: 0 0 min(84%, 22rem); scroll-snap-align: start; }
.deck > li { display: none; overflow: hidden; gap: 1.25rem; }
.deck > ${FIRST_UP.map(i => `.c${i}`).join(', .deck > ')} { display: flex; }
.deck li > * { position: relative; }
/* A yes turns the card over, and the paint spreads from the button. */
.deck li::before { content: ''; position: absolute; inset: 0; background: var(--paint); clip-path: circle(0 at 50% calc(100% - 3rem)); }
.deck li:has(:checked)::before { clip-path: circle(150% at 50% calc(100% - 3rem)); }
.deck li:has(:checked) { color: var(--ground); }
/* With very large letters the words go under the ring. */
.what { display: flex; flex-wrap: wrap; align-content: center; align-items: center; gap: 1rem; flex: 1; font-size: 1.0625rem; }
.what > .ring { flex: 0 0 max(7rem, 38%); }
.what > p { flex: 1 1 6rem; min-width: 0; }
.what strong { display: block; font-size: 1.375rem; line-height: 1.15; margin-bottom: 0.375rem; }
.ring { position: relative; display: grid; justify-items: center; align-content: center; aspect-ratio: 1; }
.ring > svg, .month svg { position: absolute; inset: 0; width: 100%; height: 100%; fill: none; stroke: currentColor; }
circle { cx: 50%; cy: 50%; transform-origin: 50% 50%; }
.ring circle { r: 37%; stroke-width: 8%; stroke-dasharray: 0.22 0.78; }
.ring circle + circle { r: 39.5%; stroke-width: 13%; stroke-dasharray: 0.22 1.78; }
${each([...new Set(CARDS.map(c => c.minutes))], n => `.ring [pathLength='${n}'] { transform: rotate(${begins(n)}deg); }`)}
.ring > i { height: 1.875rem; }
.ring > i > svg { height: 100%; }
.ring small { font-size: 0.75rem; font-weight: 800; line-height: 1.1; text-align: center; }
.deck li:has(:checked) .pill { background: var(--ground); color: var(--paint); }
/* What's there only before a yes, and only after it. */
:checked + i, input:not(:checked) + i + i, .deck li:not(:has(:checked)) :is(.then, h3 > :last-child), .deck li:has(:checked) h3 > :nth-child(2) { display: none; }
i { font-style: normal; }

/* The way there. */
.walk { background: var(--ground); color: var(--paint); min-height: min(92svh, 60rem); align-content: center; gap: 2rem; }
.walk > h3 ~ h3, .eyes > i { display: none; }
.both { display: contents; }
.eyes > .w${FIRST_UP[0]} { display: inline; }
.way { display: grid; --tall: clamp(5rem, 13vw, 12rem); }
.bars { grid-area: 1 / 1; display: flex; justify-content: space-between; gap: 1.5%; height: var(--tall); opacity: 0.3; }
.bars > i { flex: 1; max-width: calc(var(--tall) * 0.24); border-radius: 9rem; background: currentColor; }
.bars + .bars { opacity: 1; clip-path: inset(0 62% 0 0); }
.eyes { font-size: clamp(1.375rem, 2.4vw, 2.125rem); font-weight: 600; line-height: 1.3; }

/* What's left of it. */
.after { gap: 3rem; }
.after > div { display: grid; gap: 1.25rem; align-content: start; }
.felt .pile { flex: 1; align-items: center; margin: 5.5rem 0; }
.felt .burst { position: absolute; inset: 0; width: 100%; height: calc(100% - 7.5rem); z-index: 0; }
.felt > :not(.burst) { position: relative; }
${each(FELT.slice(1), (color, i) => `.felt:has(.h${i + 2}:checked) { ${pair(color)} }`)}
.who { display: flex; justify-content: space-between; align-items: baseline; }
.who strong { font-size: 1.5rem; }
.friend .pile { flex: 1; align-items: center; }
.friend:has(:checked) .pile > :first-child { visibility: hidden; }
.friend:has(:checked) .pile > :last-child { visibility: visible; }
.month { display: grid; grid-template-columns: repeat(7, 1fr); gap: 0.3rem; font-size: min(0.875rem, 4.4vw); font-weight: 700; line-height: 1; text-align: center; flex: 1; align-content: space-between; }
.month > * { display: grid; place-items: center; position: relative; border-radius: 28%; }
.month > :nth-child(n + 8) { aspect-ratio: 1; }
.month > :nth-child(8) { grid-column: ${MONTH.blank + 1}; }
.month circle { r: 37%; stroke-width: 14%; stroke-dasharray: 0.3 0.7; }

/* The app itself. */
.film { display: grid; gap: 2rem; }
.still { position: relative; display: block; aspect-ratio: 16 / 9; border-radius: 2.125rem; overflow: hidden; background: #4a1036; }
.still img { display: block; width: 100%; height: 100%; object-fit: cover; }
/* The still has a ring of rays on it, a ray for every second, and the sign to play it stands in there, where the seconds are written. */
.still svg { position: absolute; left: 50%; top: 50%; width: 22.6%; transform: translate(-50%, -50%); fill: #ffb36b; }
.still img + svg { left: 78.6%; top: 61.4%; }
.still circle { r: 50%; fill: #4a1036; }
.deck > figure { flex-basis: min(66%, 18rem); }
figure img { display: block; width: 100%; height: auto; border-radius: 1.75rem; }
figcaption { line-height: 1.4; margin-top: 1rem; }

/* What leaves the phone. */
.sent li + li { margin-top: 0.875rem; }
.sent ul { list-style: none; font-size: 1.0625rem; line-height: 1.35; overflow-wrap: anywhere; }
.sent li strong { display: block; }
a { color: inherit; font-weight: 700; text-underline-offset: 0.2em; text-decoration-thickness: 0.12em; }
.more, .back, footer a { display: inline-block; min-width: 2.75rem; padding: 0.7rem 0; }
.more { margin-top: 1rem; }

.sign { display: grid; gap: 1.5vw; }
.sign svg { width: 100%; }
.join { gap: 3.5rem; }
.join > div { display: grid; gap: 1.75rem; }

footer { padding: 4rem ${EDGE} 4.5rem; display: grid; gap: 2rem; }
.name { display: flex; align-items: center; gap: 1.25rem; font-size: min(2.5rem, 10.5vw); }
.name > svg { flex: none; width: min(8rem, 33vw); }
footer nav { margin-top: 0.75rem; display: flex; flex-wrap: wrap; gap: 0 2rem; }

@media (min-width: 44rem) {
  .start, .after, .helper { grid-template-columns: 1fr 1fr; }
  .start > a, .after > h2 { grid-column: 1 / -1; }
  .deck > figure { flex: 1 1 0; }
  figure img { border-radius: 2.25rem; }
}
/* From here on there's room for two things beside each other. The poster stands on the left, as tall as the window, in the letters it has on a phone. What Sweet Walk is stands right of it, on one color, and nobody has to scroll for it. */
@media ${WIDE} {
  body { --edge: max(4vw, 50vw - 40.5rem); --post: 44%; --tall: clamp(40rem, 100svh, 95vw); font-size: 1.25rem; }
  .poster { position: absolute; z-index: 1; top: 0; left: 0; width: var(--post); height: var(--tall); min-height: 0; }
  .face { padding: 0 max(5cqw, 50cqw - 23.5cqh); }
  /* The logo is over the words about it, on the right. */
  .top { position: absolute; top: 0; left: 100%; width: max-content; padding: 2.25rem 4.5vw; gap: 0.875rem; font-size: 1.75rem; white-space: nowrap; background: none; color: ${PAIRS.receipt[1]}; }
  .top > svg { width: 3.5rem; }
  .why { display: block; padding: 0 0 7rem; }
  .why > :first-child { display: grid; align-content: center; justify-items: start; min-height: var(--tall); margin-left: var(--post); padding: 7.5rem 5vw 7.5rem 4.5vw; }
  .why > .swap { display: grid; grid-template: 1fr auto 1fr / 1fr 1fr; gap: 1.25rem 4rem; margin: 5rem ${EDGE} 0; padding: 2.5rem; }
  .swap > .pile { grid-row: 1 / -1; }
  .swap > #swap { align-self: end; }
  h2, .big { font-size: 2.875rem; }
  .why h2 { font-size: clamp(2.5rem, 3.9vw, 3.625rem); }
  .large { font-size: clamp(1.1875rem, 1.7vw, 1.4375rem); }
  .chips label { font-size: 1.125rem; }
  .what, .sent ul { font-size: 1.1875rem; }
  .what { align-content: start; }
  .month { font-size: 1rem; }
  /* What's said in sentences is as clear as it can be on what it lies on. */
  .both, .card > p:not([id], .who), .what > p { align-self: start; padding: var(--pad, 0); border-radius: 1.125rem; background: var(--slip, none); }
  .both, .large, .card > p:not([id], .who), .what > p, .sent ul, .more { color: var(--ink, inherit); }
  .deck .radish:has(:checked) { --ink: #f7f1e3; }
  .both { display: grid; gap: 1rem; }
  .private { grid-template-columns: 7fr 5fr; gap: 4rem; align-items: center; }
  .play > :first-child { display: grid; grid-template-columns: 1fr 1fr; gap: 0.75rem; align-items: center; }
  .deck { overflow: visible; }
  .film { grid-template-columns: 1fr 2fr; gap: 4rem; align-items: center; }
  .real .deck { gap: 4rem; }
  .deck > li { flex: 1 1 0; }
  .what > .ring { flex-basis: 9.25rem; }
  .what > p { flex-basis: 9rem; align-self: center; }
  .ring small { font-size: 0.875rem; }
  .after { grid-template-columns: repeat(3, 1fr); gap: 3rem 1.25rem; }
  .after > div { grid-row: span 2; grid-template-rows: subgrid; }
  .walk, .join { grid-template-columns: 6fr minmax(32rem, 5fr); gap: 2rem 4rem; min-height: 0; }
  .walk > h3, .way { grid-column: 1; }
  .walk > .both { grid-area: 1 / 2 / span 2; align-self: center; }
  .helper { gap: 4rem clamp(2rem, 4vw, 5rem); align-items: center; }
  .join { align-items: center; }
  footer { grid-template-columns: 7fr 5fr; align-items: center; }
}
/* Only for a real pointer. On a phone it would stay on whatever was touched last, and look like the choice. */
@media (hover: hover) {
  .face:hover { background: var(--paint); color: var(--ground); }
}
@media (prefers-reduced-motion: no-preference) {
  html { scroll-behavior: smooth; }
  .deck li::before { transition: clip-path 0.55s ${SOFT}; }
  .deck li, .deck .pill, .face, .swap, .felt { transition: color 0.2s, background 0.2s; }
  .bars + .bars { animation: walk linear both; animation-timeline: view(); animation-range: cover 15% cover 75%; }
  /* The one thing that moves by itself: the poster is painted, line by line, once. */
  .face::after { content: ''; position: absolute; inset: 0; background: var(--ground); clip-path: inset(0 0 0 100%); animation: paint 0.8s ${SOFT} backwards; }
  ${each(STRIPES.slice(1), (_, i) => `.face:nth-child(${i + 3})::after { animation-delay: ${((i + 1) * 0.09).toFixed(2)}s; }`)}
}
@keyframes paint { from { clip-path: inset(0); } }
@keyframes walk { from { clip-path: inset(0 100% 0 0); } to { clip-path: inset(0); } }
`);
/** What the page needs besides when there's something to fill in. A page has only what's on it. */
const FORM = `
form { display: grid; gap: 0.75rem; }
form label { font-weight: 700; }
#mail, button { width: 100%; min-height: 3.875rem; padding: 0 1.625rem; border-radius: 2rem; border: 3px solid var(--paint); font: inherit; font-weight: 700; }
#mail { background: none; color: inherit; }
button { background: var(--paint); color: var(--ground); cursor: pointer; }
form p { font-size: 1.0625rem; line-height: 1.45; }
@media (min-width: 44rem) {
  form { grid-template-columns: 1fr auto; }
  button { width: auto; }
  form label, form p { grid-column: 1 / -1; }
}
@media ${WIDE} {
  form { grid-template-columns: 1fr; }
  form p { font-size: 1.1875rem; }
}`;

// MARK: The page

/** Only a page of Apple's store may stand behind the one button, and only an invitation of Apple's behind the other. */
const store = at => /^https:\/\/apps\.apple\.com\/[\w/.-]+$/.test(at ?? '') ? at : null, invites = at => /^https:\/\/testflight\.apple\.com\/join\/[A-Za-z\d]+$/.test(at ?? '') ? at : null;
/** Whether people can sign up here: only while there's nowhere better to send them, and somewhere to keep what they say (beta.mjs). */
/** The way into the beta, for as long as that's where the page leads. */
export const betaAt = ({ STORE_URL, BETA_URL }) => store(STORE_URL) ? null : invites(BETA_URL);
export const asks = ({ CLOUD_BETA, STORE_URL, BETA_URL }) => Boolean(CLOUD_BETA) && !store(STORE_URL) && !invites(BETA_URL);

/** What's drawn once and used all over the page: the letters of its alphabets that are on it and no others, and the shoe out of the large logo. */
const stored = (lang, body) => { const used = new Set([...body.matchAll(/href="?#(\w+)/g)].map(m => m[1])), all = [...[...(SIGNS[lang] ?? []).map((cut, k) => ['abc'[k], cut.letters]), ['', TITLES.letters ?? {}]].flatMap(([from, letters]) => Object.entries(letters).map(([c, d]) => [called(from, c), d])), ['shoe', LOGO.large.shoe]]; for (const [id, d] of all) if (used.has(id) && Array.isArray(d)) used.add(d[0]); return `<svg class="store" aria-hidden="true">${all.filter(([id]) => used.has(id)).map(([id, d]) => Array.isArray(d) ? `<g id=${id}><use href=#${d[0]} /><path d="${d[1]}"/></g>` : `<path id=${id} d="${d}"/>`).join('')}</svg>`; };
/** A sign that comes again on the page is the first one again, and so is a row of letters, whatever stands behind it. */
const once = (html, alphabets) => {
  const twice = some => [...new Set(some.filter((one, i) => some.indexOf(one) < i))].toSorted((a, b) => b.length - a.length), kept = [];
  for (const one of twice(html.match(/<svg viewBox="[-\d ]+" preserveAspectRatio=none>[^]*?<\/svg>/g) ?? [])) { html = html.replaceAll(one, `<svg><use href=#s${kept.length} /></svg>`); kept.push(one.replace('<svg', `<symbol id=s${kept.length}`).replace(/svg>$/, 'symbol>')); }
  const all = twice(`${kept}${html}`.match(/(?:<use href=#\w?[a-z](?: x=\d+)? \/>){4,}/gi) ?? []).reduce((all, line, i) => { const [first, ...others] = all.split(line); return `${first}<g id="g${i}">${line}</g>${others.join(`<use href="#g${i}"/>`)}`; }, `${alphabets.replace('</svg>', '')}${kept.join('')}</svg>\n${html}`); return all;
};
const page = (lang, called, body, { head = '', more = '' } = {}) => { const style = `${STYLE}${tight(more)}`; return { style, html: `<!doctype html>
<html lang="${lang}">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${called}</title>
${head}<style>${style}</style>
${once(body, stored(lang, body))}
</html>
` }; };

/** One line of the poster, in all of its cuts. The style shows the one that fits the window. The air above and below is part of the drawing, so it grows along. */
const stripe = (lang, i) => CUTS.map((_, k) => { const { high, left, wide, inside } = line(lang, k, painted()[lang].stripes[i]), air = SIGNS[lang]?.[k].air[i]; return svg([left, -high - air, wide, high + 2 * air], inside, ' preserveAspectRatio=none'); }).join('');
const opening = lang => `<header class="poster">
<h1><b>${poster(lang)}</b></h1>
<div class="stripes">
<p class="top plum">${NAME()}</p>
${STRIPES.map((color, i) => `<div class="face ${color}" inert>${stripe(lang, i)}</div>`).join('\n')}
</div>
</header>`;
const first = said => said[0].toLocaleUpperCase('es') + said.slice(1), heading = (text, more = '') => `<h2 class="title"${more}>${title(text)}</h2>`, text = said => `<p class="large">${said}</p>`;
/** One choice of several, as a chip. */
const chip = (group, name, says, isOn) => `<label><input type=radio name=${group} class=${name}${isOn ? ' checked' : ''}><span>${says}</span></label>`;
/** What it is and why, and beside that the app's own question about it: what for, instead of what. */
const why = (lang, w, env) => { const { app } = w; return `<section class="why receipt">
<div>${heading(w.hero.line)}${text(w.hero.under)}${goes(w, env)}</div>
<div class="swap card plum" role="group" aria-labelledby="swap"><div class="pile">${SWAPS.map(([habit, what]) => `<p><b>${THINGS[what][lang]} ${app.instead.toLowerCase()} ${app.habits[habit]}</b>${board(lang, 'board', THINGS[what][lang], app.instead, app.habits[habit])}</p>`).join('')}</div><p id="swap"><strong>${app.ask}</strong></p><div class="chips">${SWAPS.map(([habit], i) => chip('swap', `h${i + 1}`, first(app.habits[habit]), !i)).join('')}</div><p>${w.instead.text}</p></div>
</section>`; };
/** The way to the sign-up, wherever that is just now. */
const goes = (w, { STORE_URL, BETA_URL, ...env }) => { const shop = store(STORE_URL), beta = invites(BETA_URL), to = shop ?? beta ?? (asks(env) ? '#mail' : null); return to ? `<a class="pill" href="${to}">${shop ? w.own.get : beta ? w.own.join : w.hero.join}</a>` : ''; };
/** What it says for every way to get there. The style shows the one that was picked. */
const by = says => `<i class=by>${WAYS.map(how => `<i>${says[how]}</i>`).join('')}</i>`;
/** The app's start board, with the button that leads to what it finds. */
const start = (lang, w) => { const { app } = w; return `<div class="start">
<div class="move card over-plum">${board(lang, 'line', app.move)}<p>${by(app.upTo)}<br><strong class="far">${app.each.replace('%', '')}</strong></p><div class="track"><input type="range" min="${LEAST}" max="${MOST}" value="${FIRST}" aria-label="${app.slider}"><i></i></div><div class="few chips" role="group" aria-label="${app.slider}">${FEW.map((n, i) => chip('n', `n${i + 1}`, n, n === FIRST)).join('')}</div><div class="chips" role="group" aria-label="${app.how}">${[...WAYS.slice(1), WAYS[0]].map(how => chip('way', `y${WAYS.indexOf(how) + 1}`, app.ways[how], how === WAYS[0])).join('')}</div></div>
<div class="mood card honey" role="group" aria-labelledby="mood"><p id="mood"><strong>${app.mood}</strong></p><div class="pile">${MOODS.map(mood => board(lang, 'card', THINGS[mood][lang])).join('')}</div><div class="chips">${MOODS.map((mood, i) => chip('mood', `m${i + 1}`, THINGS[mood][lang], !i)).join('')}</div></div>
<a class="find pill" href="#found">${app.find}</a>
</div>`; };
/** A button that's a tick, and what it says before and after. */
const agrees = (before, after) => `<label class=pill><input type=checkbox><i>${before}</i><i>${after}</i></label>`;
const suggestion = (lang, w, c, i) => { const { app } = w, thing = THINGS[c.what], leave = put(app.at, c.leave); return `<li class="c${i} card ${thing.color}"><h3><b>${thing[lang]}</b>${board(lang, 'card', thing[lang])}${board(lang, 'line', app.out)}</h3><div class=what>${ring(lang, c)}<p><strong>${c.place}</strong><i class=then>${put(app.leave, leave)} </i>${put(app.stay, c.stay, put(app.home, back(c)))}.</p></div>${agrees(put(app.go, leave), app.change)}</li>`; };
const play = (lang, w) => `<section class="play plum">
<div>${heading(w.ask.title)}<p class="tries large">${w.ask.text}</p></div>
${start(lang, w)}
<h3 class="title" id="found">${title(w.three.title)}</h3>
<p class="near large">${put(w.app.near, '<i class=num></i>')}</p>
<ul class="deck">
${CARDS.map((c, i) => suggestion(lang, w, c, i)).join('\n')}
</ul>
<p>${w.three.text}</p>
</section>`;
/** A bar for every minute there, all of them faint, and over them those that somebody has walked already. There are as many as the longest walk has, and the style leaves out what's too much. */
const BARS = `<div class="bars" aria-hidden="true">${'<i></i>'.repeat(Math.max(...LEADS.map(i => CARDS[i].minutes)))}</div>`;
const walk = (lang, w) => `<section class="walk">
${GOALS.map((what, n) => `<h3 class=t${n}><b>${THINGS[what][lang]}</b>${board(lang, 'card', THINGS[what][lang])}</h3>`).join('')}
<div class="way">${BARS}${BARS}</div>
<div class="both"><p class="eyes">${w.app.eyes}<br>${LEADS.map(i => `<i class=w${i}>${put(w.app.far, CARDS[i].place, CARDS[i].minutes)}</i>`).join('')}</p>
<p class="large">${w.walk.text}</p></div>
</section>`;
/** How it was, what a friend sees of a walk, and the month. */
const after = (lang, w) => { const { app } = w; return `<section class="after pond">
${heading(w.after.title)}
<div><div class="felt card over-lemon" role="group" aria-label="${w.after.title}"><svg class="burst" viewBox="0 0 390 420" preserveAspectRatio=none aria-hidden="true"><path d="${shout(14, 390, 420, 96)}"/></svg><div class="pile">${app.felt.map(felt).map(all => `<span class="signs is-felt${all.length}" inert>${all.map(one => sign(lang, one, SHAPES[lang][`felt${all.length}`])).join('')}</span>`).join('')}</div><div class="chips">${app.felt.map((one, i) => chip('felt', `h${i + 1}`, one, !i)).join('')}</div></div><p>${w.after.word}</p></div>
<div><div class="friend card tomato"><p class="who"><strong>Maya</strong>${app.today}</p><div class="pile">${board(lang, 'kind', app.kind)}<span class="signs is-felt1" inert>${sign(lang, app.sweet, SHAPES[lang].felt1)}</span></div><p>${app.outFor}</p>${agrees(app.say, app.said)}</div><p>${w.after.friends}</p></div>
<div><div class="card radish"><h3><b>${app.month}</b>${board(lang, 'card', app.month)}</h3><div class="month" aria-hidden="true">${[...app.days].map(day => `<i>${day}</i>`).join('')}${Array.from({ length: MONTH.days }, (_, k) => { const [color, n] = MONTH.out[k + 1] ?? []; return n ? `<i class=${color}><svg><circle pathLength=${n} /></svg>${k + 1}</i>` : `<i>${k + 1}</i>`; }).join('')}</div></div><p>${w.after.month}</p></div>
</section>`; };
/** The trailer. Its still leads to the film itself, and the browser plays that by its own means. */
const PLAY = '<svg viewBox="0 0 100 100" aria-hidden="true"><circle/><path d="M36 25q0-7 6-3.5l38 24q5.5 3.5 0 7l-38 24q-6 3.5-6-3.5z"/></svg>';
/** The app itself, as far as there's something to show of it: the film, and three of its screens. */
const real = (w, there) => {
  const film = there.has(FILM) ? `<div class="film">${heading(w.film.title)}<a class="still" href="/${FILM}" aria-label="${w.own.shows}">${there.has(STILL) ? `<img src="/${STILL}" width="${STILLS[0]}" height="${STILLS[1]}" loading="lazy" alt="">` : ''}${PLAY}</a></div>` : '';
  const screens = SCREENS.map((name, n) => [name, w.screens[n], w.own.seen[n]]).filter(([name]) => there.has(name)).map(([name, says, alt]) => `<figure><img src="/${name}" width="${SIZE[0]}" height="${SIZE[1]}" loading="lazy" alt="${alt}"><figcaption>${says}</figcaption></figure>`).join('\n');
  return (film || screens) && `<section class="real receipt">\n${film}${screens && `<div class="deck">\n${screens}\n</div>`}\n</section>`;
};
/** What the helper is for, and what holds it. The second card is what the app shows when it was tricked. */
const helper = (lang, w) => { const { app } = w; return `<section class="helper honey">
<div>${heading(w.helper.title)}${text(w.helper.text)}</div>
<div class="card plum"><h3><b>${app.set.join(' ')}</b>${board(lang, 'line', app.set)}</h3><p><strong>${app.waits}</strong><br>${THINGS.dumplings[lang]}, ${PRICE}. ${app.order}</p>${agrees(put(app.ready, PRICE), app.places)}</div>
<div class="card tomato"><h3><b>${app.stopped}</b>${board(lang, 'card', app.stopped)}</h3><div class="both"><p><strong>${app.tried}</strong></p><p>${app.then.join(' ')}</p></div></div>
<div>${text(w.helper.trick)}</div>
</section>`; };
/** What leaves the phone. The card is the app's own page about that. */
const privacy = (lang, w) => { const { app } = w; return `<section class="private radish">
<div>${heading(w.privacy.title)}${text(w.privacy.text)}<a class="more" href="/privacy">${w.privacy.link}</a></div>
<div class="sent card over-radish"><h3><b>${app.sent.join(' ')}</b>${board(lang, 'kind', app.sent)}</h3><p>${app.left}</p><ul>${app.list.map(([who, what]) => `<li><strong>${who}</strong>${what}</li>`).join('')}</ul></div>
</section>`; };

/** The one thing people can fill in. It goes to the address the page has in this language, so nothing of it is ever in an address, and the answer is in the same one. */
const form = (lang, { beta }) => `<form method="post" action="${HOMES[lang]}"><label for="mail">${beta.mail}</label><input id="mail" name="mail" type="email" autocomplete="email" maxlength="254" required><button>${beta.button}</button><p>${beta.promise}</p></form>`;
/** Where somebody goes from here: to the App Store, to the beta, or onto the list for it. The sign over it is the last stripe of the poster again. */
const joins = (lang, w, { STORE_URL, BETA_URL, ...env }) => {
  const shop = store(STORE_URL), beta = invites(BETA_URL), all = body => `<section class="join lemon">\n<h2 class="sign">${signs(lang, w.beta.sign)}</h2>\n<div>${body}</div>\n</section>`;
  if (shop) return all(`<a class="get pill" href="${shop}">${w.own.get}</a>`);
  if (beta) return all(`<div><a class="get pill" href="${beta}">${w.own.join}</a><p>${w.own.opens}</p></div>`);
  return asks(env) ? all(`${text(w.beta.text)}${form(lang, w)}`) : '';
};
const foot = (w, env) => `<footer class="plum">
<p class="name">${logo(LOGO.large, '<use href="#shoe"/>')}<span class="title">${title('Sweet Walk')}</span></p>
<div><p>${store(env.STORE_URL) ? '' : `${w.foot.soon}. `}${w.foot.where}</p>
<nav>${written(env.CONTACT) ? `<a href="/support">${w.foot.help}</a>` : ''}<a href="/privacy">${w.foot.privacy}</a></nav></div>
</footer>`;

/** The page, its style, and what it needs besides: pictures from its own address, as far as they're there, and whether there's a form on it. Without a way to write to us there's no page for help, so nothing leads there. `there` is which of its files were put beside it (shown.mjs), and `card` where the picture for a link to it is. */
export function front(lang, env = {}, there = new Set(), card) {
  const w = WORDS[lang], pictures = there.has(FILM) && there.has(STILL) || SCREENS.some(name => there.has(name));
  return { may: pictures ? "img-src 'self'; " : '', asks: asks(env), ...page(lang, w.title, `${opening(lang)}
<main>
${[why(lang, w, env), `<div class="scope"><div class="state">\n${play(lang, w)}\n${walk(lang, w)}\n</div></div>`, after(lang, w), real(w, there), helper(lang, w), privacy(lang, w), joins(lang, w, env)].filter(Boolean).join('\n')}
</main>
${foot(w, env)}`, { head: `${preview('home', lang, { card, store: store(env.STORE_URL) })}\n`, more: [cuts(lang), shapes(lang), ups(), asks(env) && FORM].filter(Boolean).join('\n') }) };
}
/** What somebody reads who has sent the form: that it's done, that it wasn't an address, or that there's no room. What they wrote isn't on any of them. */
export function answer(lang, is, env = {}) {
  const w = WORDS[lang], { sign: all, title: head, text: says } = w[is === 'later' ? 'full' : is];
  return { asks: is === 'wrong', ...page(lang, `Sweet Walk | ${all ? all.join(' ') : head}`, `<main>
<section class="join lemon said">
${all ? `<h1 class="sign">${signs(lang, all)}</h1>` : `<h1 class="title big">${title(head)}</h1>`}
<div>${text(says)}${is === 'wrong' ? form(lang, w) : ''}<p><a class="back" href="${HOMES[lang]}">${w.foot.back}</a></p></div>
</section>
</main>
${foot(w, env)}`, { more: `.said { min-height: 70svh; align-content: center; }${is === 'wrong' ? FORM : ''}` }) };
}
