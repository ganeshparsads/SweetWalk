// The pictures that a link to one of our pages is shown with (share.mjs). Each is the poster of the front page in small: stripes, painted letters, and the logo beside the name.
//   node edge/cards.mjs     draws all of them again, into docs/art/share. It needs HarfBuzz: brew install harfbuzz
// Each is there twice: as lines, cut from the app's own letters, and as the points that are made from those lines and nothing else. So any computer can make the points again and see that they're the same.
// People see them as wide as half a hand, or as a small square in a list of chats. So there are only a few words on each, as large as they go, and all of them stand in the square in the middle: whoever cuts the sides off loses nothing but the rays.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { PAIRS } from './front.mjs';
import { FINE, LEVELS, LOGOS, cornered, covered, fitted, logos, marks, mixed, png, print, rgb, slimmest, softly, written } from './borrow.mjs';
import { CARD, HOMES, KINDS, cardOf, painting, spoken } from './share.mjs';

export const PLACE = new URL('../docs/art/share/', import.meta.url), [WIDE, HIGH] = CARD.size;
/** Which stripes each has, from the top down, and how high the letters on the small ones are. The first is the one with the two big lines. */
const LOOKS = { home: [['plum'], ['tomato', 62], ['pond', 62], ['honey', 62]], friend: [['pond'], ['honey', 58], ['plum', 88]], try: [['lemon'], ['tomato', 58], ['plum', 88]] };
/** The letters are as wide as `SIGN`, in the middle. `AIR` is above and below them in a stripe, and `EDGE` at the top and at the foot of the picture, where some cut the corners round. `BESIDE` is between the name and the logo. */
const SIGN = 560, LEFT = (WIDE - SIGN) / 2, AIR = 16, EDGE = 44, BETWEEN = 14, BESIDE = 20;
/** How high a line may be: its letters get narrower with it, and just before they can't any more it's enough. */
const most = text => Math.floor(SIGN / slimmest(text) / 1.08);
/** How far a line goes beyond its capitals: above them, as an accent does, and below them, as `¿` does. */
const beyond = (text, high) => { const ys = fitted(text, SIGN, high).flat().map(({ to: [, y] }) => y); return [-Math.min(...ys), Math.max(...ys) - high].map(n => Math.max(0, Math.ceil(n))); };

/** The rays to both sides of the big lines, each getting wider on its way out. Every other one is shorter. */
function rays(middle, half, near = 334, far = [556, 450], count = 5) {
  const lean = Math.atan(half / far[0]); return [-1, 1].flatMap(way => Array.from({ length: count }, (_, i) => { const a = -lean + 2 * lean * i / (count - 1), across = way * Math.cos(a), down = Math.sin(a), at = (r, w) => [WIDE / 2 + across * r - down * w, middle + down * r + across * w], from = near / Math.cos(a), to = far[i % 2] / Math.cos(a), ray = [at(from, 4), at(to, 12), at(to, -12), at(from, -4)]; return way > 0 ? ray : ray.reverse(); }));
}
/** What's on one: its stripes, each with where it begins, how high it is and its two colors, and all that's painted, each with the place it fills.
 *  The two big lines share what the small ones leave. One that's too long for its half leaves the rest to the other, what's too much for both goes to the small line, and what's left then is air. */
export function plan(kind, lang) {
  const { big, stripes } = painting(kind, lang), [[ground], ...rest] = LOOKS[kind], small = rest.map(([, high]) => high), tops = big.map(most), [above, below] = kind === 'home' ? [0, 0] : beyond(big[0], tops[0]), top = EDGE + above, between = BETWEEN + below, all = HIGH - top - EDGE - between - 2 * AIR * rest.length, sum = some => some.reduce((a, b) => a + b, 0), room = all - sum(small);
  const caps = tops.map((highest, i) => Math.floor(Math.min(highest, Math.max(room / 2, room - tops[1 - i])))); if (kind !== 'home') small[0] = Math.min(Math.max(small[0], most(stripes[0])), small[0] + room - sum(caps)); const air = AIR + Math.floor((all - sum(caps) - sum(small)) / (2 * rest.length));
  const foot = top + sum(caps) + between + air, line = (text, y, high, isName) => isName ? [{ text, box: [LEFT, y, SIGN - high - BESIDE, high] }, { mark: true, box: [LEFT + SIGN - high, y, high, high] }] : [{ text, box: [LEFT, y, SIGN, high] }]; let y = foot;
  const under = rest.map(([color], i) => { const last = i === rest.length - 1, at = y; y += small[i] + 2 * air; return { y: at, high: last ? HIGH - at : small[i] + 2 * air, pair: PAIRS[color], signs: line(stripes[i], at + air, small[i], kind !== 'home' && last) }; });
  return { stripes: [{ y: 0, high: foot, pair: PAIRS[ground], signs: big.flatMap((text, i) => line(text, top + (i && caps[0] + between), caps[i], kind === 'home' && i === 1)) }, ...under], rays: rays((EDGE + foot - air) / 2, (foot - air - EDGE) / 2 - 14) };
}
/** The lines of one, as a drawing. Its numbers are tenths of a point. */
const TENTHS = 10, EXACT = 1.5;
export function outlined(kind, lang) {
  const { stripes, rays: some } = plan(kind, lang), moved = (shapes, k, x, y) => shapes.map(sides => sides.map(side => Object.fromEntries(Object.entries(side).map(([name, [px, py]]) => [name, [(px * k + x) * TENTHS, (py * k + y) * TENTHS]])))), path = (is, fill, shapes, soft = 1) => `<path data-is="${is}" fill="${fill}"${soft < 1 ? ` opacity="${soft}"` : ''} d="${written(shapes, EXACT)}"/>`;
  const sided = corners => corners.map((from, i) => ({ from, to: corners[(i + 1) % corners.length] })), painted = ({ text, mark, box: [x, y, wide, high] }, fill) => mark ? [...new Set(marks(LOGOS.small).map(one => one.soft))].map(soft => path(soft < 1 ? 'behind' : 'logo', fill, moved(marks(LOGOS.small).filter(one => one.soft === soft).map(({ sides }) => sides), high / 1000, x + high / 2, y + high / 2), soft)).join('\n') : path(text, fill, moved(fitted(text, wide, high), 1, x, y));
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${WIDE * TENTHS} ${HIGH * TENTHS}" width="${WIDE}" height="${HIGH}">
<title>${spoken(kind, lang)}</title>
<desc>Made by node edge/cards.mjs from the font ${print()} and the logo ${logos()}. The font comes from Google Sans Flex, under the Open Font License.</desc>
${stripes.map(({ y, high, pair: [ground, paint], signs }, n) => [`<rect y="${y * TENTHS}" width="${WIDE * TENTHS}" height="${high * TENTHS}" fill="${ground}"/>`, ...(n ? [] : [path('rays', paint, moved(some.map(sided), 1, 0, 0))]), ...signs.map(one => painted(one, paint))].join('\n')).join('\n')}
</svg>
`;
}
/** The shapes of a path that borrow.mjs wrote: each number is counted from the point before it. */
export function traced(d) {
  const all = []; let pen = [0, 0], one = [], handle = null; const by = (x, y) => [pen[0] + x, pen[1] + y], side = (to, a, b) => { one.push({ from: pen, to, ...(a && { a, b }) }); pen = to; handle = b ?? null; };
  for (const [, does, said] of d.matchAll(/([mlhvcsz])([^mlhvcsz]*)/g)) {
    const n = (said.match(/-?\d+/g) ?? []).map(Number); if (does === 'm') pen = by(...n); if (does === 'z') { side(one[0].from); all.push(one); one = []; }
    if (does === 'h') for (const x of n) side(by(x, 0)); if (does === 'v') for (const y of n) side(by(0, y)); if (does === 'l') for (let i = 0; i < n.length; i += 2) side(by(n[i], n[i + 1]));
    if (does === 'c') for (let i = 0; i < n.length; i += 6) side(by(n[i + 4], n[i + 5]), by(n[i], n[i + 1]), by(n[i + 2], n[i + 3])); if (does === 's') for (let i = 0; i < n.length; i += 4) side(by(n[i + 2], n[i + 3]), handle ? [2 * pen[0] - handle[0], 2 * pen[1] - handle[1]] : pen, by(n[i], n[i + 1]));
  }
  return all;
}
/** What's in such a drawing: its stripes from the top down, each with what's painted on it, as the corners of every shape in points. */
export function read(svg) {
  const stripes = []; for (const [, rect, path] of svg.matchAll(/^<(?:rect ([^>]*)|path ([^>]*))\/>$/gm)) { const of = (name, from = rect ?? path) => from.match(new RegExp(`(?:^| )${name}="([^"]*)"`))[1]; if (rect) stripes.push({ y: of('y') / TENTHS, high: of('height') / TENTHS, ground: of('fill'), signs: [] }); else stripes.at(-1).signs.push({ is: of('data-is'), paint: of('fill'), soft: Number(/ opacity="([.\d]+)"/.exec(path)?.[1] ?? 1), shapes: traced(of('d')).map(sides => cornered(sides, 12).map(p => p.map(n => n / TENTHS))) }); }
  return stripes;
}
/** The points of one, from its lines. Each is one of its stripe's two colors, or somewhere between them at the edge of a letter. */
export function drawn(svg) {
  const stripes = read(svg), hit = softly(stripes.flatMap(({ signs }) => signs.flatMap(({ shapes, soft }) => shapes.map(shape => ({ soft, shape })))), WIDE, HIGH), points = new Uint8Array(WIDE * HIGH); stripes.forEach(({ y, high }, n) => { for (let i = y * WIDE; i < (y + high) * WIDE; i++) points[i] = n * (LEVELS + 1) + Math.round(hit[i] / FINE ** 2 * LEVELS); });
  return png(WIDE, HIGH, points, stripes.flatMap(({ ground, signs: [{ paint }] }) => { const both = [ground, paint].map(rgb); return Array.from({ length: LEVELS + 1 }, (_, i) => mixed(...both, i)); }));
}
/** The lines of a picture that's kept. */
export const kept = (name, place = PLACE) => readFileSync(new URL(name.replace('.png', '.svg'), place), 'utf8');

if (process.argv[1]?.endsWith('edge/cards.mjs')) {
  mkdirSync(PLACE, { recursive: true }); for (const kind of KINDS) for (const lang of Object.keys(HOMES)) { const name = cardOf(kind, lang), svg = outlined(kind, lang), bytes = drawn(svg); writeFileSync(new URL(name.replace('.png', '.svg'), PLACE), svg); writeFileSync(new URL(name, PLACE), bytes); console.log(`${name}, ${Math.round(bytes.length / 1000)} kB, from ${Math.round(svg.length / 1000)} kB of lines`); }
}
