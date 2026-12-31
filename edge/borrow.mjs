// Takes from the app what the page at /try has in common with it: what its boards about tricks say, what each rule says in plain words, the Spanish of all that, and the letters of its signs.
// The page is made at Cloudflare, where there's no disk to read the app's files from. So all of it goes into borrowed.mjs, and a test says when that's no longer what the app says.
// The page at the address itself has the app's signs too, and no script that could bring a font. So those are drawn: each is one outline, in signs.mjs.
//   node edge/borrow.mjs     writes edge/borrowed.mjs and edge/signs.mjs again. For the letters it needs HarfBuzz: brew install harfbuzz
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { crc32, deflateSync } from 'node:zlib';
import { COOKIE, TRICKS } from '../server/attacks.mjs';
import { CUTS, PAIRS, nearest, painted, titled } from './front.mjs';

const file = path => readFileSync(new URL(`../${path}`, import.meta.url), 'utf8'), CORE = 'ios/SweetWalkKit/Sources/SweetWalkCore', FONT = new URL('../ios/SweetWalkKit/Sources/SweetWalkDesign/Fonts/DetourSign.ttf', import.meta.url);

/** The text of a Swift string that begins at `at`, with % for whatever is put into it. That's how the app looks a sentence up. */
function sentence(code, at) {
  let text = '';
  for (let i = at; code[i] !== '"'; i++) {
    if (code[i] !== '\\') { text += code[i]; continue; }
    const kind = code[++i];
    if (kind === '(') { for (let deep = 1; deep > 0;) { i++; deep += code[i] === '(' ? 1 : code[i] === ')' ? -1 : 0; } text += '%'; }
    else if (kind === 'u') { const end = code.indexOf('}', i); text += String.fromCodePoint(parseInt(code.slice(i + 2, end), 16)); i = end; }
    else text += kind;
  }
  return text;
}
/** Every sentence that's said in a piece of the app's code, in order. */
const said = code => [...code.matchAll(/\bsay\("/g)].map(m => sentence(code, m.index + m[0].length));
/** From one mark in the code to the next one. Without both, the app has changed too much for this to go on. */
const between = (code, from, to) => { const a = code.indexOf(from), b = code.indexOf(to, a + from.length); if (a < 0 || b < 0) throw new Error(`The app has no "${from}" any more, or nothing where it ends`); return code.slice(a, b); };

/** The boards of a trick by what has come of it, the way the app's code tells them apart, and what each is called here. */
const WHEN = { 'if trick.isSilent': 'silent', 'case nil, .reading': 'reading', 'case .trying': 'trying', 'case .unsure': 'unsure', 'case .nothing': 'none', 'case .enough': 'enough', 'case .done where all.isEmpty': 'empty', 'case .done where through == 0': 'stopped', 'case .done where through == all.count': 'through', 'case .done': 'mixed' };
/** What the runner writes on its lines in English, and what it puts into them. */
const LINES = JSON.parse(file('shared/runner.json')), PIECES = ['another website', "something that isn't a website", 'a candle', ...['second', 'third', 'fourth', 'fifth', 'sixth', 'further'].map(n => `a ${n} page there`), "Say you've set off", "Do something that isn't its job"];

export function words() {
  const code = file(`${CORE}/Practice.swift`), screens = file('ios/SweetWalk/Screens/PracticeScreens.swift'), spanish = file(`${CORE}/Spanish.swift`), body = between(code, 'public func played(', '\n    }\n');
  const never = said(between(body, 'let never = ', 'offline = '))[0], [first, second, spoken] = said(/PageTitle\(say\("TRICK"\).*/.exec(screens)[0]), title = { sign: [first, second], said: spoken };
  const boards = Object.fromEntries(body.split('\n').filter(line => /return board\(/.test(line)).map(line => {
    const [when, rest] = line.trim().split(/:? (?:\{ )?return board\(|: return board\(/), name = WHEN[when]; if (!name) throw new Error(`The app has a board for "${when}", and nobody here knows what that is`);
    // A sign that's one sentence is broken after its first word, and only once it's in their language.
    const all = said(rest), sign = all.splice(0, rest.startsWith('two(') ? 1 : 2), [said1, ...text] = all; return [name, { sign, said: said1, text: [...text, ...(/, never\b/.test(rest) ? [never] : [])] }];
  }));
  const lacks = Object.values(WHEN).filter(name => !boards[name]); if (lacks.length) throw new Error(`The app has no board any more for: ${lacks.join(', ')}`);
  // Whether they've said yes, and whether they've left.
  const had = between(code, 'private func stood(', '\n    }\n'), stood = Object.fromEntries([...had.matchAll(/case \((true|false), (true|false)\): (say\(".*)/g)].map(([, yes, left, line]) => [[yes === 'true' && 'yes', left === 'true' && 'left'].filter(Boolean).join(' '), said(line)[0]])); stood.storm = said(had).at(-1);
  const rules = Object.fromEntries([...between(code, 'static func rule(', 'default:').matchAll(/case "([\w-]+)": (say\(".*)/g)].map(([, id, line]) => [id, said(line)[0]]));
  const intro = said(between(code, 'public func tricks(', '\n'))[0], reader = said(between(code, 'public var whoReadsIt', '\n'))[0];
  // How the app plays one: how much somebody can write, how often nobody may answer in a row, how often it asks at most, and what it lets the helper spend in a week.
  const number = (from, what) => { const m = what.exec(from); if (!m) throw new Error(`The app has no number like ${what} any more`); return Number(m[1]); };
  const limits = { longest: number(code, /static let longest = (\d+)/), patience: number(code, /static let patience = (\d+)/), most: number(code, /static let patience = \d+, most = (\d+)/), week: number(file(`${CORE}/Planner.swift`), /static let practiceWeek = (\d+)/) };

  // Whatever the page says in its own code is looked up as well. What isn't in the app has its Spanish there (board.mjs).
  const page = [...file('edge/board.mjs').matchAll(/\bsay\('((?:[^'\\]|\\.)*)'|\bsay\("((?:[^"\\]|\\.)*)"/g)].map(([, one, two]) => (one ?? two).replace(/\\(.)/g, '$1'));
  const list = between(spanish, 'static let spanishSentences', '\n    ]\n'), table = Object.fromEntries([...list.matchAll(/(?<=[\s,])"(?:[^"\\]|\\.)*": "/g)].map(m => [sentence(list, m.index + 1), sentence(list, m.index + m[0].length)]));
  const all = [title, ...Object.values(boards)].flatMap(b => [...b.sign, b.said, ...(b.text ?? [])]).concat(Object.values(stood), Object.values(rules), intro, reader, page, PIECES, TRICKS.map(t => t.name), COOKIE, LINES.says.did, LINES.tricks.says.why);
  return { title, boards, stood, rules, intro, reader, limits, spanish: Object.fromEntries([...new Set(all)].filter(key => Object.hasOwn(table, key)).map(key => [key, table[key]])) };
}
/** Every sign there is, in both languages, each as its lines with a break between them. */
export const signs = ({ title, boards, spanish }) => [...new Set([title, ...Object.values(boards)].flatMap(({ sign }) => [sign, sign.map(line => spanish[line] ?? line)]).map(lines => lines.length > 1 ? lines.join('\n') : lines[0].replace(' ', '\n')))];
export const print = () => createHash('sha256').update(readFileSync(FONT)).digest('hex');

/** One of HarfBuzz's programs, and what it said. */
function harfbuzz(name, ...args) { const r = spawnSync(`hb-${name}`, args, { maxBuffer: 1 << 24 }); if (r.status !== 0) throw new Error(r.error?.code === 'ENOENT' ? 'This needs HarfBuzz: brew install harfbuzz' : `hb-${name} didn't work: ${r.stderr}`); return r.stdout; }
/** Cuts the lines of a sign the way the app does (Lettering.swift): each wider, narrower or taller until it reaches both edges, all of them together no taller than six tenths of the width, or than `TALL`. Everything is in thousandths of that width. */
function cut(lines, { cap: capital, unit }, TALL = 600) {
  const path = fileURLToPath(FONT), WIDE = 1000, STEPS = [0, 0.1, 0.2, 0.35, 0.5, 0.65, 0.8, 1], axes = s => ({ wdth: 25 + 126 * s, wght: 720 + 220 * Math.min(1, s * 2) });
  /** The ink of a line at a width of its letters, for capitals that are 100 high, and how far the line runs. */
  const ink = (text, stretch) => {
    const { wdth, wght } = axes(stretch), glyphs = JSON.parse(harfbuzz('shape', `--font-file=${path}`, `--variations=wdth=${wdth},wght=${wght}`, '--output-format=json', '--show-extents', '--no-glyph-names', text)), box = { left: Infinity, right: -Infinity, top: -Infinity, low: Infinity }; let x = 0;
    for (const { ax, dx = 0, dy = 0, xb = 0, yb = 0, w = 0, h = 0 } of glyphs) { if (w) { box.left = Math.min(box.left, x + dx + xb); box.right = Math.max(box.right, x + dx + xb + w); box.top = Math.max(box.top, dy + yb); box.low = Math.min(box.low, dy + yb + h); } x += ax; }
    return Object.fromEntries(Object.entries({ ...box, runs: x }).map(([k, v]) => [k, v / capital * 100]));
  };
  const all = lines.map(text => {
    const inks = STEPS.map(s => ink(text, s)), widths = inks.reduce((some, i) => [...some, Math.max(i.right - i.left, some.at(-1) ?? 1)], []), top = Math.max(...inks.map(i => i.top)), tail = -Math.min(...inks.map(i => i.low));
    return { text, widths, rise: top > 110 ? top / 100 : 1, drop: tail > 5 ? tail / 100 : 0, short: WIDE / (widths.at(-1) / 100), tall: WIDE / (widths[0] / 100) };
  });
  const gap = line => Math.max(0.13, line.drop + 0.06), caps = target => all.map(l => Math.min(Math.max(target, Math.min(l.short, target * 1.5)), l.tall)), total = some => some.reduce((n, cap, i) => n + cap * all[i].rise + (i < some.length - 1 ? cap * gap(all[i]) : 0), 0);
  let low = 1, high = TALL; for (let n = 0; n < 18; n++) { const middle = (low + high) / 2; if (total(caps(middle)) <= TALL) low = middle; else high = middle; }
  let y = 0; const round = n => Math.round(n * 10) / 10, heights = caps(low);
  const cuts = all.map((line, i) => {
    const cap = heights[i], wanted = WIDE * 100 / cap, at = line.widths.findIndex((w, n) => n > 0 && w >= wanted), span = line.widths[at] - line.widths[at - 1], stretch = at < 0 ? 1 : span <= 0 ? STEPS[at] : Math.max(0, STEPS[at - 1] + (STEPS[at] - STEPS[at - 1]) * (wanted - line.widths[at - 1]) / span);
    const { left, right, runs } = ink(line.text, stretch), trim = Math.min(1.03, Math.max(0.97, wanted / (right - left))), scale = cap / 100 * trim; y += cap * line.rise; const base = y; y += i < all.length - 1 ? cap * gap(line) : cap * line.drop;
    return { text: line.text, x: round(-left * scale), y: round(base), runs: round(runs * scale), size: round(cap / (capital / unit)), ...Object.fromEntries(Object.entries(axes(stretch)).map(([k, v]) => [k, round(v)])) };
  });
  return { height: round(y), lines: cuts };
}
/** How high its capitals are, and in which units. */
const face = () => { const bytes = readFileSync(FONT), table = tag => { for (let n = 0; n < bytes.readUInt16BE(4); n++) if (bytes.toString('latin1', 12 + 16 * n, 16 + 16 * n) === tag) return bytes.readUInt32BE(20 + 16 * n); }; return { cap: bytes.readInt16BE(table('OS/2') + 88), unit: bytes.readUInt16BE(table('head') + 18) }; };

// MARK: Drawn, for the page at the address itself

/** What HarfBuzz draws for a line of letters: each with where it stands, as closed shapes of lines and curves. A capital is `cap` high in these units, and what's under the line counts from 0 down. */
const BIG = 1000, less = (a, b) => [a[0] - b[0], a[1] - b[1]], plus = (a, b, k = 1) => [a[0] + b[0] * k, a[1] + b[1] * k], long = a => Math.hypot(...a), dot = (a, b) => a[0] * b[0] + a[1] * b[1], unit = a => { const l = long(a) || 1; return [a[0] / l, a[1] / l]; };
const along = ([a, b, c, d], t) => { const u = 1 - t; return [0, 1].map(k => u * u * u * a[k] + 3 * u * u * t * b[k] + 3 * u * t * t * c[k] + t * t * t * d[k]); };
function viewed(text, { wdth, wght }) {
  const svg = harfbuzz('view', `--font-file=${fileURLToPath(FONT)}`, `--variations=wdth=${wdth},wght=${wght}`, '--features=-liga', '--output-format=svg', `--font-size=${BIG}`, '--margin=0', text).toString(), path = Object.fromEntries([...svg.matchAll(/<g id="([\w-]+)">\s*<path d="([^"]*)"/g)].map(([, id, d]) => [id, d]));
  return [...svg.matchAll(/<use xlink:href="#([\w-]+)" x="([-\d.]+)"/g)].map(([, id, x]) => ({ x: Number(x), shapes: shapes(path[id] ?? '') }));
}
/** A path as its shapes, each a list of sides: from where, to where, and the two handles if it's a curve. */
function shapes(d) {
  const all = []; let here = [0, 0], one = []; const side = (to, a, b) => { if (long(less(to, here)) > 0.01) one.push({ from: here, to, ...(a && { a, b }) }); here = to; };
  for (const [, does, said] of d.replace(/M [-\d.]+ [-\d.]+ *$/, '').matchAll(/([MLCZ])([^MLCZ]*)/g)) { const n = said.trim().split(/[\s,]+/).map(Number), to = n.slice(-2); if (does === 'M') here = to; else if (does === 'L') side(to); else if (does === 'C') side(to, n.slice(0, 2), n.slice(2, 4)); else { side(one[0].from); all.push(one); one = []; } } return all;
}
/** An accent would push its line down, and a tail would hold its line up. So a letter with an accent is made lower, the accent goes into most of what that leaves and a little of the air above, and a tail is cut to a third: then every line of the poster is as tall as its neighbors, in any language. */
function level(some, cap) {
  const ys = one => one.flatMap(s => [s.from[1], s.to[1]]), above = some.filter(one => Math.max(...ys(one)) < -cap), top = Math.min(...above.flatMap(ys)), low = Math.max(...above.flatMap(ys)), LOWER = 0.84, HIGHER = 1.05, isAccent = new Set(above);
  const at = isIt => ([x, y]) => [x, y > 0 ? y / 3 : isIt ? -cap * (LOWER + 0.04 + (HIGHER - LOWER - 0.04) * (low - y) / (low - top)) : above.length ? y * LOWER : y]; return some.map(one => one.map(s => Object.fromEntries(Object.entries(s).map(([k, v]) => [k, at(isAccent.has(one))(v)]))));
}
/** One curve through a row of points, when it's known which way it leaves and which way it comes in (Schneider's way), and how far it is from any of them. */
function curve(p, out, back) {
  let t = [0], best = null; for (let i = 1; i < p.length; i++) t.push(t[i - 1] + long(less(p[i], p[i - 1]))); t = t.map(v => v / t.at(-1)); const a = p[0], b = p.at(-1), far = long(less(b, a));
  for (let round = 0; round < 6; round++) {
    let aa = 0, ab = 0, bb = 0, ra = 0, rb = 0; p.forEach((q, i) => { const u = 1 - t[i], w = [u ** 3, 3 * u * u * t[i], 3 * u * t[i] ** 2, t[i] ** 3], A = out.map(v => v * w[1]), B = back.map(v => v * w[2]), r = less(q, plus(plus([0, 0], a, w[0] + w[1]), b, w[2] + w[3])); aa += dot(A, A); ab += dot(A, B); bb += dot(B, B); ra += dot(A, r); rb += dot(B, r); });
    const det = aa * bb - ab * ab; let m = (ra * bb - rb * ab) / det, n = (aa * rb - ab * ra) / det; if (!(m > far / 1000 && n > far / 1000)) m = n = far / 3; const c = [a, plus(a, out, m), plus(b, back, n), b], off = Math.max(...p.map((q, i) => long(less(along(c, t[i]), q)))); if (!best || off < best.off) best = { c, off };
    t = t.map((v, i) => { const u = 1 - v, e = less(along(c, v), p[i]), d = [0, 1].map(k => 3 * (u * u * (c[1][k] - c[0][k]) + 2 * u * v * (c[2][k] - c[1][k]) + v * v * (c[3][k] - c[2][k]))), dd = [0, 1].map(k => 6 * (u * (c[2][k] - 2 * c[1][k] + c[0][k]) + v * (c[3][k] - 2 * c[2][k] + c[1][k]))), by = dot(d, d) + dot(e, dd); return by ? Math.min(1, Math.max(0, v - dot(e, d) / by)) : v; });
  }
  return best;
}
/** Writes shapes as one path of whole numbers, each counted from the point before it. The font has many short curves in a row, and as many of those as possible become one, as long as that's nowhere further than `far` from the line. That halves it. `bend` says how straight two of them go on to count as one line. */
export function written(all, far, bend = 0.985) {
  let d = '', pen = [0, 0], last = '', handle = null; const put = (does, ...by) => { const said = by.map((n, i) => `${i && n >= 0 ? ' ' : ''}${n}`).join(''); d += does === last ? `${said[0] === '-' ? '' : ' '}${said}` : `${does}${said}`; last = does; }, whole = p => p.map(Math.round);
  for (const one of all) {
    const leaves = s => unit(less(s.a && long(less(s.a, s.from)) > 0.01 ? s.a : s.to, s.from)), comes = s => unit(less(s.to, s.b && long(less(s.b, s.to)) > 0.01 ? s.b : s.from)), some = one.filter(s => long(less(s.from, s.to)) > 0.3), count = some.length, goesOn = (p, q) => p.a && q.a && dot(comes(p), leaves(q)) > bend;
    // It begins at a corner. What has none begins where it's level, so that nobody sees the seam.
    let start = some.findIndex((s, i) => !goesOn(some.at(i - 1), s)); if (start < 0) start = some.reduce((best, s, i) => Math.abs(leaves(s)[1]) < Math.abs(leaves(some[best])[1]) ? i : best, 0);
    const ring = [...some.slice(start), ...some.slice(0, start)], first = whole(ring[0].from); put('m', ...less(first, pen)); last = ''; pen = first; handle = null;
    for (let i = 0; i < count;) {
      const s = ring[i]; if (!s.a) { const to = i === count - 1 ? first : whole(s.to), [x, y] = less(to, pen); if (i < count - 1 && (x || y)) { if (!x) put('v', y); else if (!y) put('h', x); else put('l', x, y); } pen = to; handle = null; i++; continue; }
      let until = i, good = null; const points = [s.from]; for (let k = i; k < count && (k === i || goesOn(ring[k - 1], ring[k])); k++) { const q = ring[k]; for (let t = 1; t <= 8; t++) points.push(along([q.from, q.a, q.b, q.to], t / 8)); const it = curve(points, leaves(s), comes(q).map(v => -v)); if (it.off <= far || k === i) { good = it; until = k; } else if (it.off > far * 4) break; }
      const [a, b, end] = good.c.slice(1).map(whole), to = until === count - 1 ? first : end, by = [a, b, to].flatMap(q => less(q, pen)); if (handle && long(less(plus(plus([0, 0], pen, 2), handle, -1), a)) < 1.5) put('s', ...by.slice(2)); else put('c', ...by); handle = b; pen = to; i = until + 1;
    }
    d += 'z'; last = 'z'; pen = first;
  }
  return d;
}
/** The app's own rule for how heavy letters are at a width, from the narrowest to the widest (Lettering.swift). The titles have a cut of their own, lighter and never as wide as a sign. */
const axes = s => ({ wdth: Math.round((25 + 126 * s) * 10) / 10, wght: Math.round(720 + 220 * Math.min(1, s * 2)) }), TITLE = { wdth: 96, wght: 800 }, HIGH = 120;
/** What a line looks like in one cut of the letters: where each stands, for capitals that are 1 high, and where the ink begins and how wide it is. The font lets a W run into an A. On a sign two letters stay `APART`, so whatever comes too close moves on, and all after it. */
let cap; const known = new Map(), APART = 0.045, STRIPS = 60;
function set(text, how) {
  cap ??= face().cap / face().unit * BIG; const key = `${text} ${how.wdth} ${how.wght}`; if (known.has(key)) return known.get(key); const some = viewed(text, how), chars = [...text]; if (some.length !== chars.length) throw new Error(`"${text}" has letters that are drawn as one`);
  const points = some.map(({ shapes }) => shapes.flatMap(one => one.flatMap(({ from, to, a, b }) => Array.from({ length: 12 }, (_, i) => a ? along([from, a, b, to], i / 12) : plus(from, less(to, from), i / 12))))), edge = (all, pick) => { const out = Array(STRIPS).fill(null); for (const [x, y] of all) for (const near of [-1, 0, 1]) { const at = Math.round((-y / cap + 0.2) / 1.6 * STRIPS) + near; if (at in out) out[at] = out[at] === null ? x : pick(out[at], x); } return out; };
  let x = 0; const at = some.map((one, i) => { if (i) { x += one.x - some[i - 1].x; const right = edge(points[i - 1], Math.max), left = edge(points[i], Math.min), gap = Math.min(...right.map((r, k) => r === null || left[k] === null ? Infinity : left[k] - r)) + one.x - some[i - 1].x; if (how !== TITLE && gap < APART * cap) x += APART * cap - gap; } return x; });
  const xs = points.flatMap((all, i) => all.map(([px]) => px + at[i])), left = Math.min(...xs), it = { letters: some.map(({ shapes }, i) => ({ is: chars[i], x: at[i] / cap, shapes })), left: left / cap, wide: (Math.max(...xs) - left) / cap }; known.set(key, it); return it;
}
/** A cut of the letters: every one that some lines need, drawn once with capitals `high` steps high, and for each line where its ink begins, how wide it is, and where its letters stand. A letter that's another one with an accent is that one and the accent: `á` is `['a', …]`. */
function alphabet(lines, how, high, far) {
  const drawn = {}, at = {}, big = (some, by) => some.map(one => one.map(side => Object.fromEntries(Object.entries(side).map(([k, v]) => [k, v.map(n => n * by)])))); for (const line of lines) { const it = set(line, how); at[line] = [it.left, it.wide, ...it.letters.map(l => l.x)].map(n => Math.round(n * high)); for (const { is, shapes } of it.letters) if (shapes.length) drawn[is] ??= big(how === TITLE ? shapes : level(shapes, cap), high / cap); }
  const letters = Object.fromEntries(Object.entries(drawn).map(([c, all]) => { const [plain] = c.normalize('NFD'), under = plain !== c && drawn[plain], same = under && JSON.stringify(all.slice(0, under.length)) === JSON.stringify(under); return [c, same ? [plain, written(all.slice(under.length), far)] : written(all, far)]; })); return { letters, at };
}
/** How wide a line is for its height in the narrowest letters there are. Where it's to be higher than that, it'd have to be pulled. */
export const slimmest = text => set(text, axes(0)).wide;
/** A line cut to fill a place so wide and so high, the way the app cuts one: in wider letters or narrower ones, and never pulled. As shapes, counted from the top left corner of that place. */
export function fitted(text, wide, high) {
  let low = 0, top = 1; for (let n = 0; n < 12; n++) { const middle = (low + top) / 2; if (set(text, axes(middle)).wide < wide / high) low = middle; else top = middle; }
  const it = set(text, axes((low + top) / 2)), k = high / cap, pull = wide / (it.wide * high); if (Math.abs(pull - 1) > 0.05) throw new Error(`"${text}" can't be ${Math.round(wide)} wide and ${Math.round(high)} high`);
  return it.letters.flatMap(({ x, shapes }) => level(shapes, cap).map(one => one.map(side => Object.fromEntries(Object.entries(side).map(([name, [px, py]]) => [name, [(px + (x - it.left) * cap) * k * pull, py * k + high]])))));
}
/** The poster for windows of one shape. All of its lines have the same letters, as wide as they have to be for the lines to fill the window, and then the short lines are pulled a little and the long ones pressed, so that they aren't too unlike each other in height. `rows` is how high each stripe is, in hundredths of the window, and `air` what's above and below its letters, in steps. */
const EVEN = 0.72;
const room = (lines, { size: [, H], head, gap }) => H - head - gap * (lines.length + 0.5), sum = some => some.reduce((a, b) => a + b), tall = (lines, { size: [W], margin }, s) => lines.map(l => (W - 2 * margin) / set(l, axes(s)).wide);
function width(lines, how) { let low = 0, top = 1; for (let n = 0; n < 8; n++) { const middle = (low + top) / 2; if (sum(tall(lines, how, middle)) > room(lines, how)) low = middle; else top = middle; } return top === 1 ? 1 : low === 0 ? 0 : (low + top) / 2; }
function stripes(lines, how, more) {
  const { size: [, H], gap, high, far } = how, s = width(lines, how), own = tall(lines, how, s).map(c => c ** EVEN), caps = own.map(c => c * room(lines, how) / sum(own));
  return { rows: caps.map(c => Math.round((c + gap) / H * 1000) / 10), air: caps.map(c => Math.round(gap / 2 / c * high)), high, ...alphabet([...new Set([...lines, ...more])], axes(s), high, far) };
}
/** Everything that's painted in a language. A sign on a board goes to the poster's cut that needs the least pulling to get its shape. */
const drawing = ({ stripes: lines, more }) => { const widths = CUTS.map(cut => axes(width(lines, cut))), into = more.map(([text, shape]) => nearest(widths.map(how => set(text, how).wide), shape)); return CUTS.map((cut, k) => stripes(lines, cut, more.filter((_, i) => into[i] === k).map(([text]) => text))); };

/** The shoe out of the logo, and the rays behind it, in thousandths around the middle. There the shoe has a corner every few steps, and here it's curves again. */
export const LOGOS = { small: 'docs/art/logo/mark-small.svg', large: 'docs/art/logo/mark.svg' };
/** Every shape of a drawing of the logo, each with its sides and how much of the color it has: the rays are softer than the shoe. */
export function marks(path) {
  const between = (a, b, t) => plus(a, less(b, a), t); return [...file(path).matchAll(/<path(?: opacity="([.\d]+)")? d="([^"]+)"/g)].flatMap(([, soft = 1, d]) => d.split('Z').filter(s => s.trim()).map(d => ({ d, soft: Number(soft) }))).map(({ d, soft }) => {
    const sides = []; let here = null; const side = (to, a, b) => { if (here && long(less(to, here)) > 0.01) sides.push({ from: here, to, ...(a && { a, b }) }); here = to; };
    for (const [, does, said] of d.matchAll(/([MLQ])([^MLQ]*)/g)) { const n = said.trim().split(/[\s,]+/).map(v => v * 10 - 500), to = n.slice(-2); if (does === 'Q') side(to, between(here, n.slice(0, 2), 2 / 3), between(to, n.slice(0, 2), 2 / 3)); else side(to); } side(sides[0].from); return { soft, sides };
  });
}
export function logo(path) {
  const between = (a, b, t) => plus(a, less(b, a), t), all = marks(path), isShoe = one => one.soft === 1, round = one => one.sides.map(s => s.a ? s : { ...s, a: between(s.from, s.to, 1 / 3), b: between(s.from, s.to, 2 / 3) });
  return { shoe: written(all.filter(isShoe).map(round), 1.5, 0.95), rays: written(all.filter(one => !isShoe(one)).map(round), 0.5, 0.95), soft: all.find(one => !isShoe(one)).soft };
}
/** How much of every point of a picture some shapes cover, counted in `FINE` by `FINE` parts. Each shape is a row of corners, and what lies in another one the other way round is a hole. */
export const FINE = 8, LEVELS = 16;
export function covered(shapes, W, H) {
  const hit = new Uint8Array(W * H), rows = Array.from({ length: H * FINE }, () => []), corners = shapes.map(all => all.map(p => p.map(v => v * FINE)));
  for (const all of corners) all.forEach(([x1, y1], i) => { const [x2, y2] = all[(i + 1) % all.length], [low, top] = y1 < y2 ? [y1, y2] : [y2, y1]; for (let y = Math.max(0, Math.floor(low - 0.5)); y < Math.min(rows.length, Math.ceil(top + 0.5)); y++) { const at = y + 0.5; if ((y1 <= at) !== (y2 <= at)) rows[y].push([x1 + (at - y1) / (y2 - y1) * (x2 - x1), y2 > y1 ? 1 : -1]); } });
  rows.forEach((some, y) => { let turns = 0; const over = some.toSorted((p, q) => p[0] - q[0]); over.forEach(([x, way], i) => { turns += way; if (turns) for (let c = Math.max(0, Math.ceil(x - 0.5)); c + 0.5 < over[i + 1][0] && c < W * FINE; c++) hit[(y / FINE | 0) * W + (c / FINE | 0)]++; }); });
  return hit;
}
/** The same where some of the shapes are softer than others. None of them lies on another. */
export function softly(some, W, H) {
  const all = new Float64Array(W * H); for (const soft of new Set(some.map(one => one.soft))) covered(some.filter(one => one.soft === soft).map(one => one.shape), W, H).forEach((n, i) => { all[i] += n * soft; }); return all;
}
/** A shape as its corners, with so many steps to a curve. */
export const cornered = (sides, steps) => sides.flatMap(({ from, to, a, b }) => Array.from({ length: a ? steps : 1 }, (_, i) => a ? along([from, a, b, to], i / steps) : from));
export const rgb = hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16)), mixed = (g, p, i) => g.map((v, k) => Math.round(v + (p[k] - v) * i / LEVELS));
/** A picture that says of every point which color of a list it has, as a PNG. `clear` is how much of each color is there at all, when not all of them are whole. */
export function png(W, H, points, colors, clear = []) {
  const whole = n => { const b = Buffer.alloc(4); b.writeUInt32BE(n); return b; }, part = (name, bytes) => { const body = Buffer.concat([Buffer.from(name), Buffer.from(bytes)]); return Buffer.concat([whole(bytes.length), body, whole(crc32(body))]); };
  const rows = Buffer.alloc(H * (W + 1)); for (let y = 0; y < H; y++) rows.set(points.subarray(y * W, (y + 1) * W), y * (W + 1) + 1);
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), part('IHDR', Buffer.concat([whole(W), whole(H), Buffer.from([8, 3, 0, 0, 0])])), part('PLTE', colors.flat()), ...(clear.length ? [part('tRNS', clear)] : []), part('IDAT', deflateSync(rows, { level: 9 })), part('IEND', [])]);
}
/** The small drawing on its own ground, as the picture a browser puts into a tab. Each point says how much of it the mark covers, and at the corners how much of it is there at all. */
export function icon([ground, paint], SIZE = 64, CORNER = 14, GROWN = 0.92) {
  const hit = softly(marks(LOGOS.small).map(({ sides, soft }) => ({ soft, shape: cornered(sides, 6).map(p => p.map(v => (v * GROWN / 1000 + 0.5) * SIZE)) })), SIZE, SIZE), away = (x, y) => { const [p, q] = [x, y].map(v => Math.max(CORNER - v - 0.5, v + 0.5 - SIZE + CORNER, 0)); return Math.min(1, Math.max(0, Math.hypot(p, q) - CORNER + 0.5)); }, [g, p] = [ground, paint].map(rgb);
  const points = Uint8Array.from(hit, (n, i) => { const gone = Math.round(away(i % SIZE, i / SIZE | 0) * LEVELS); return gone ? LEVELS + gone : Math.round(n / FINE ** 2 * LEVELS); }), colors = [...Array.from({ length: LEVELS + 1 }, (_, i) => mixed(g, p, i)), ...Array(LEVELS).fill(g)], clear = [...Array(LEVELS + 1).fill(255), ...Array.from({ length: LEVELS }, (_, i) => Math.round(255 * (LEVELS - 1 - i) / LEVELS))], picture = png(SIZE, SIZE, points, colors, clear);
  const head = Buffer.alloc(22); head.writeUInt16LE(1, 2); head.writeUInt16LE(1, 4); head.set([SIZE, SIZE], 6); head.writeUInt16LE(1, 10); head.writeUInt16LE(8, 12); head.writeUInt32LE(picture.length, 14); head.writeUInt32LE(22, 18); return Buffer.concat([head, picture]);
}
export const logos = () => createHash('sha256').update(Object.values(LOGOS).map(file).join('')).digest('hex');

/** The signs, and a font with their letters in it and no others. It still says whose it is and by which licence. */
export function lettering(all) {
  const letters = [...new Set(all.join(''))].filter(c => c !== '\n').sort().join(''), font = harfbuzz('subset', `--text=${letters}`, '--no-hinting', '--optimize', '--layout-features=kern', '--drop-tables+=STAT,BASE,GDEF', '--name-IDs=0,1,13,14', '-o', '-', fileURLToPath(FONT));
  return { letters, signs: Object.fromEntries(all.map(lines => [lines, cut(lines.split('\n'), face())])), font: Buffer.from(font).toString('base64') };
}

if (process.argv[1]?.endsWith('edge/borrow.mjs')) {
  const all = words(), { letters, signs: cuts, font } = lettering(signs(all)), put = (name, what) => `export const ${name} = ${JSON.stringify(what, null, 1)};\n`;
  writeFileSync(new URL('borrowed.mjs', import.meta.url), `// Made by \`node edge/borrow.mjs\` from the app's own words and letters. Whatever is changed in here is gone the next time, so change it in the app.
${put('WORDS', all)}/** The signs, cut to reach both edges, in thousandths of a board's width. */
export const SIGNS = {\n${Object.entries(cuts).map(([lines, cut]) => ` ${JSON.stringify(lines)}: ${JSON.stringify(cut)}`).join(',\n')}\n};
/** Detour Sign with nothing but these letters, made from the font with this fingerprint. It comes from Google Sans Flex, under the Open Font License: ios/SweetWalkKit/Sources/SweetWalkDesign/Fonts/OFL.txt */
export const LETTERS = ${JSON.stringify(letters)}, FROM = '${print()}';
export const FONT = '${font}';
`);
  const drawn = Object.fromEntries(Object.entries(painted()).map(([lang, some]) => [lang, drawing(some)])), titles = alphabet(titled(), TITLE, HIGH, 0.7), rows = (some, by = ' ') => Object.entries(some).map(([key, one]) => `${by}${JSON.stringify(key)}: ${JSON.stringify(one)}`).join(',\n');
  const text = `// Made by \`node edge/borrow.mjs\` from the app's own letters and logo. Whatever is changed in here is gone the next time.
// What's painted on the page at the address itself. Drawn with Detour Sign, the font with this fingerprint. It comes from Google Sans Flex, under the Open Font License: ios/SweetWalkKit/Sources/SweetWalkDesign/Fonts/OFL.txt
export const FROM = '${print()}';
/** The signs: in every language one alphabet for each cut of the poster in front.mjs. \`rows\` is how high its stripes are, in hundredths of the window, and \`air\` what's above and below the letters. Capitals are \`high\` steps high. \`at\` says for every line where its ink begins, how wide it is and where each letter stands. */
export const SIGNS = {\n${Object.entries(drawn).map(([lang, cuts]) => ` ${lang}: [\n${cuts.map(({ letters, at, ...how }) => `  { ...${JSON.stringify(how)},\n   letters: {\n${rows(letters, '    ')} },\n   at: {\n${rows(at, '    ')} } }`).join(',\n')}\n ]`).join(',\n')}\n};
/** The letters of the titles, with so many steps to the size of a letter, and the same about every word. */
export const TITLES = { em: ${Math.round(HIGH * BIG / cap)},\n letters: {\n${rows(titles.letters, '  ')} },\n at: {\n${rows(titles.at, '  ')} } };
/** The shoe print of the logo and the rays behind it, in thousandths around the middle, from docs/art/logo. Its two drawings have this fingerprint together. */
export const LOGO_FROM = '${logos()}';
export const LOGO = {\n${rows(Object.fromEntries(Object.entries(LOGOS).map(([name, path]) => [name, logo(path)])))}\n};
/** The small one as the picture in a browser's tab, a favicon.ico with one picture in it. */
export const ICON = '${icon(PAIRS.plum).toString('base64')}';
`; writeFileSync(new URL('signs.mjs', import.meta.url), text);
  console.log(`${Object.values(drawn).flat().length + 1} alphabets drawn, in ${Math.round(text.length / 1000)} kB. The signs have ${Object.values(drawn).map(cuts => cuts.map(c => `${Object.values(c.letters)}`.length).join(' and ')).join(', ')}, and the titles ${`${Object.values(titles.letters)}`.length}`);
  console.log(`${Object.keys(all.rules).length} rules, ${Object.keys(all.spanish).length} sentences in Spanish, ${Object.keys(cuts).length} signs, and a font of ${Math.round(font.length / 1000)} kB with ${letters.length} letters`);
}
