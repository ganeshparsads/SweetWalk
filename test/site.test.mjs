// What the page at the address itself shows besides words: the trailer, three screens of the app, and a little motion. The files are laid beside the Worker when it's deployed, and it hands them out itself, in parts too, because Safari plays nothing that it can't have in parts.
import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, truncateSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { CARDS, THINGS } from '../edge/app.mjs';
import { FILM, PAIRS, SCREENS, STILL, WORDS, answer, front, painted, titled } from '../edge/front.mjs';
import { MOST, config, lay } from '../edge/open.mjs';
import { CARDS as LINKED, preview } from '../edge/share.mjs';
import { FILES, cards, part, there } from '../edge/shown.mjs';
import { SIGNS, TITLES } from '../edge/signs.mjs';
import worker from '../edge/worker.mjs';

const HOME = 'https://detour.example', LANGS = Object.keys(WORDS), ALL = new Set(FILES);
/** A folder for one test, as an address. */
const folder = t => { const dir = mkdtempSync(join(tmpdir(), 'site-')); t.after(() => rmSync(dir, { recursive: true, force: true })); return pathToFileURL(`${dir}/`); };
/** Made-up files, and what Cloudflare keeps them in. That always hands out the whole file, whatever part it's asked for, and counts how much of it was read. */
function place(files) {
  const read = []; return { read, SHOWN: Object.fromEntries(Object.entries(files).map(([name, bytes]) => [name, [bytes.length, `print-of-${name}`]])), FILES: { fetch: async (url, init) => {
    assert.equal(init?.headers, undefined, 'nothing about who asks goes along'); const name = new URL(url).pathname.slice(1), bytes = files[name]; if (!bytes) return new Response(null, { status: 404 }); let at = 0;
    return new Response(new ReadableStream({ pull(out) { if (at >= bytes.length) return out.close(); const piece = bytes.subarray(at, at + 1000); at += piece.length; read.push(piece.length); out.enqueue(new Uint8Array(piece)); } }));
  } } };
}
const FILMED = randomBytes(12_345), ask = (it, path, headers = {}, method = 'GET', more = {}) => worker.fetch(new Request(`${HOME}${path}`, { method, headers }), { KNOCKS: { limit: async () => ({ success: true }) }, ...it, ...more }), bytes = async r => Buffer.from(await r.arrayBuffer());

test('site: the trailer comes whole or in any part, the way Safari asks for it', async () => {
  const it = place({ [FILM]: FILMED }), whole = await ask(it, `/${FILM}`); assert.equal(whole.status, 200); assert.deepEqual(['content-type', 'content-length', 'accept-ranges', 'content-range', 'x-content-type-options', 'cross-origin-resource-policy', 'set-cookie'].map(h => whole.headers.get(h)), ['video/mp4', '12345', 'bytes', null, 'nosniff', 'same-origin', null]); assert.deepEqual(await bytes(whole), FILMED);
  // Safari begins with the first two letters, and plays nothing when it gets anything else.
  for (const [range, from, to] of [['bytes=0-1', 0, 1], ['bytes=0-12344', 0, 12_344], ['bytes=0-', 0, 12_344], ['bytes=999-1000', 999, 1000], ['bytes=1000-1999', 1000, 1999], ['bytes=5000-99999', 5000, 12_344], ['bytes=12344-', 12_344, 12_344], ['bytes=-500', 11_845, 12_344], ['bytes=-99999', 0, 12_344]]) {
    const r = await ask(it, `/${FILM}`, { range }); assert.deepEqual([r.status, r.headers.get('content-range'), r.headers.get('content-length')], [206, `bytes ${from}-${to}/12345`, String(to - from + 1)], range); assert.deepEqual(await bytes(r), FILMED.subarray(from, to + 1), range);
  }
  for (const range of ['bytes=12345-', 'bytes=99999-100000', 'bytes=-0']) { const r = await ask(it, `/${FILM}`, { range }); assert.deepEqual([r.status, r.headers.get('content-range'), await r.text()], [416, 'bytes */12345', ''], range); }
  for (const range of ['bytes=5-2', 'bytes=-', 'bytes=0-1,5-6', 'letters=0-1', 'bytes=a-b', '']) { const r = await ask(it, `/${FILM}`, { range }); assert.equal(r.status, 200, range); assert.deepEqual(await bytes(r), FILMED, range); }
});
test('site: nothing is read after the part that was asked for, and a part of an older film is never given', async () => {
  const it = place({ [FILM]: FILMED }), r = await ask(it, `/${FILM}`, { range: 'bytes=0-1' }); assert.deepEqual(await bytes(r), FILMED.subarray(0, 2)); assert.ok(it.read.reduce((sum, n) => sum + n, 0) <= 4000, `${it.read}`);
  const tag = r.headers.get('etag'); assert.match(tag, /^"[\w.-]+"$/); assert.equal((await ask(it, `/${FILM}`, { range: 'bytes=0-1', 'if-range': tag })).status, 206); const old = await ask(it, `/${FILM}`, { range: 'bytes=0-1', 'if-range': '"another"' }); assert.equal(old.status, 200); assert.deepEqual(await bytes(old), FILMED);
  const only = await ask(it, `/${FILM}`, {}, 'HEAD'); assert.deepEqual([only.status, only.headers.get('content-length'), await only.text()], [200, '12345', '']);
});
test('site: only the files that were laid out have an address, and everything else is the same empty 404', async () => {
  const it = place({ [FILM]: FILMED, [SCREENS[0]]: Buffer.from('a picture'), 'keys.txt': Buffer.from('a secret') }), nothing = async (path, ...more) => { const r = await ask(it, path, ...more); assert.deepEqual([r.status, (await r.text()).length, [...r.headers]], [404, 0, []], path); };
  assert.equal((await ask(it, `/${SCREENS[0]}`)).headers.get('content-type'), 'image/jpeg'); for (const path of [`/${STILL}`, `/${SCREENS[1]}`, '/keys.txt', '/shown', `/shown/${FILM}`, `/${FILM}/`, `/${FILM.toUpperCase()}`, '/01-first.jpg', '/toString']) await nothing(path); await nothing(`/${FILM}`, {}, 'POST');
  // Without the place they're in, or with a file gone missing from it, there's nothing. And a flood ends here like anywhere else.
  await nothing(`/${FILM}`, {}, 'GET', { FILES: undefined }); await nothing(`/${FILM}`, {}, 'GET', { SHOWN: undefined }); await nothing(`/${FILM}`, {}, 'GET', { FILES: { fetch: async () => new Response('sorry', { status: 404 }) } }); await nothing(`/${FILM}`, {}, 'GET', { KNOCKS: { limit: async () => ({ success: false }) } });
  assert.deepEqual([...there(it)], [FILM, SCREENS[0]]); assert.deepEqual([...there({})], []); assert.deepEqual([part('bytes=0-0', 1), part(null, 1)], [[0, 0], null]);
});

test('site: with the files it leads to the film, which never plays by itself, and every picture says what is on it', async () => {
  for (const lang of LANGS) {
    const w = WORDS[lang], full = place(Object.fromEntries(FILES.map(name => [name, Buffer.from('x')]))), r = await ask(full, '/', { 'accept-language': lang }), html = await r.text(), head = preview('home', lang, { card: cards(full) });
    // The still is a link to the film itself. The browser plays that by its own means, and Back leads back here.
    assert.ok(html.includes(`<a class="still" href="/${FILM}" aria-label="${w.own.shows}">`)); assert.ok(html.includes(head)); assert.doesNotMatch(html.replace(head, ''), /<video|autoplay|<script|<iframe|<link/);
    const figures = [...html.matchAll(/<figure><img src="\/([^"]+)"[^>]* alt="([^"]+)"><figcaption>([^<]+)<\/figcaption><\/figure>/g)].map(m => m.slice(1)); assert.deepEqual(figures, SCREENS.map((name, n) => [name, w.own.seen[n], w.screens[n]]));
    // Pictures come from our own address, and nothing else has to be let in for the film.
    assert.match(r.headers.get('content-security-policy'), /^default-src 'none'; style-src 'sha256-[\w+/]{43}='; img-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'$/); for (const [img] of html.matchAll(/<img [^>]*>/g)) assert.match(img, / src="\/[\w.-]+"/);
  }
});
test('site: without them the page is whole, and its policy lets in no more than it needs', async () => {
  const policy = async files => { const r = await ask(place(files), '/'), html = await r.text(); return { html, says: r.headers.get('content-security-policy').split('; ').filter(p => /^(img|media|font)/.test(p)) }; }, x = Buffer.from('x');
  const bare = await policy({}); assert.deepEqual(bare.says, []); assert.doesNotMatch(bare.html, /<img|<figure|class="film|class="real/); assert.ok(bare.html.includes('class="helper ') && bare.html.includes('<footer ')); const film = await policy({ [FILM]: x }); assert.deepEqual(film.says, []); assert.match(film.html, /<a class="still"[^>]*><svg /, 'without its still it has a sign to press all the same'); assert.doesNotMatch(film.html, /<img|<figure/);
  const one = await policy({ [SCREENS[1]]: x }); assert.deepEqual(one.says, ["img-src 'self'"]); assert.equal(one.html.match(/<figure>/g).length, 1); assert.ok(one.html.includes(WORDS.en.own.seen[1]) && !one.html.includes('class="film'), 'and the words belong to the picture that is there');
});

test('site: at a deploy the trailer comes from this computer and the screens as they are, and what is missing or too large stays out', t => {
  const dir = folder(t), [own, screens, to] = ['own/', 'screens/', 'shown/'].map(n => new URL(n, dir)), said = [], cards = new URL('cards/', dir), go = () => { said.length = 0; return lay({ to, own, screens, cards, say: line => said.push(line) }); }, laid = () => existsSync(to) ? readdirSync(to).sort() : []; for (const at of [own, screens, cards]) mkdirSync(at);
  assert.deepEqual([go(), laid(), said], [{}, [], []], 'nothing there is nothing wrong'); for (const name of SCREENS) writeFileSync(new URL(name, screens), `picture ${name}`); for (const other of ['01-first.jpg', FILM]) writeFileSync(new URL(other, screens), 'not this one'); writeFileSync(new URL(STILL, own), 'still'); writeFileSync(new URL('runner-key', own), 'a secret');
  assert.deepEqual(Object.keys(go()), SCREENS, 'a still without its film is no use'); assert.deepEqual(laid(), [...SCREENS].sort(), 'and nothing else that lies there goes along'); writeFileSync(new URL(FILM, own), 'film'); assert.deepEqual(Object.keys(go()), [FILM, STILL, ...SCREENS]); const all = go(); assert.deepEqual(Object.keys(all), FILES.filter(name => !LINKED.includes(name))); for (const name of Object.keys(all)) { assert.equal(all[name][0], readFileSync(new URL(name, to)).length); assert.match(all[name][1], /^[\w-]{16}$/); } assert.equal(readFileSync(new URL(FILM, to), 'utf8'), 'film');
  // Taken again with the same name, a picture is another one.
  writeFileSync(new URL(SCREENS[0], screens), `pictura ${SCREENS[0]}`); assert.notEqual(go()[SCREENS[0]][1], all[SCREENS[0]][1]);
  truncateSync(fileURLToPath(new URL(FILM, own)), MOST.file); assert.ok(go()[FILM], 'as large as Cloudflare takes it'); truncateSync(fileURLToPath(new URL(FILM, own)), MOST.file + 1); assert.deepEqual(Object.keys(go()), SCREENS); assert.match(said.join('\n'), /goes without trailer\.mp4: it has 26214401 bytes/); assert.ok(!laid().includes(FILM), 'and the one from last time is gone');
  writeFileSync(new URL(SCREENS[0], screens), Buffer.alloc(MOST.pictures - 40)); assert.deepEqual(Object.keys(go()), [SCREENS[0], SCREENS[1]], 'all pictures together have a most'); assert.equal(MOST.file, 25 * 1024 * 1024); assert.ok(MOST.pictures <= 900_000);
  // A picture for links comes from a folder of its own and has a most of its own, and takes no room from the others.
  const [first, second] = LINKED; writeFileSync(new URL(first, cards), Buffer.alloc(MOST.card)); writeFileSync(new URL(second, cards), Buffer.alloc(MOST.card + 1)); writeFileSync(new URL(LINKED[2], own), 'not from here'); assert.deepEqual(Object.keys(go()), [SCREENS[0], SCREENS[1], first]); assert.ok(said.includes(`A link to us goes without ${second}: it has 300001 bytes, and there's room for 300000.`), said.join('\n'));
});
test('site: Cloudflare hears of the files only when there are some, and hands out none by itself', () => {
  const it = { services: {}, cloud: { image: 'registry.example/runner@sha256:1', on: true } }, bare = config(it), full = config({ ...it, shown: { [FILM]: [4, 'print'] } }); assert.equal(bare.assets, undefined); assert.ok(!('SHOWN' in bare.vars)); assert.deepEqual(full.vars, { ...bare.vars, SHOWN: { [FILM]: [4, 'print'] } });
  // Our code is asked first about every address, so what's in that folder has no address of its own, and one that isn't there stays our empty 404.
  const { directory, ...how } = full.assets; assert.deepEqual(how, { binding: 'FILES', run_worker_first: true, html_handling: 'none' }); assert.match(directory, /\/\.runtime\/edge\/shown\/$/); assert.deepEqual({ ...full, assets: 0, vars: 0 }, { ...bare, assets: 0, vars: 0 });
});

// MARK: How it looks and moves

const { style: STYLE } = front('en', { CLOUD_BETA: {} }, ALL);
/** What a rule in curly brackets has in it, however many more there are inside, and where it ends. */
const inside = (css, from) => { let at = css.indexOf('{', from), deep = 0; const first = at + 1; do { deep += { '{': 1, '}': -1 }[css[at]] ?? 0; at++; } while (deep); return [css.slice(first, at - 1), at]; };
/** The style without anything that only counts sometimes. */
const always = css => { const at = css.search(/@(media|container|keyframes|property)/); return at < 0 ? css : css.slice(0, at) + always(css.slice(inside(css, at)[1])); };
/** What the style says about one thing. */
const rules = css => [...css.matchAll(/([^{};]+)\{([^{}]*)\}/g)].map(m => [m[1].trim(), m[2]]), rule = (sel, css = always(STYLE)) => rules(css).find(([of]) => of === sel)?.[1] ?? assert.fail(`nothing about ${sel}`), says = (sel, what, css) => rule(sel, css).split(';').find(d => d.startsWith(`${what}:`))?.slice(what.length + 1) ?? assert.fail(`${sel} has no ${what}`);
const MOTION = '@media (prefers-reduced-motion:no-preference)', rem = size => [...size.matchAll(/([\d.]+)rem/g)].map(m => Number(m[1]));

/** From how wide on two things stand beside each other, and what the style says from there on. A length in it as points, in a window or a box of some size: `%` and `cqw` count from the box, and letters grow with the window. */
const FROM_HERE = 62.5 * 16, BROAD = [...STYLE.matchAll(/@media \(min-width:62\.5rem\)/g)].map(m => inside(STYLE, m.index)[0]).join(''), root = (w, own = 16) => Math.min(own * 1.4, Math.max(own, own / 2 + 0.00555 * w));
const px = (said, w, h = 0, box = w, own = 16) => Function('clamp', 'min', 'max', `return ${said.replace(/([\d.]+)(rem|vw|svh|cqh|cqw|%)/g, (_, n, of) => `(${n * { rem: root(w, own), vw: w / 100, svh: h / 100, cqh: h / 100, cqw: box / 100, '%': box / 100 }[of]})`)}`)((a, b, c) => Math.max(a, Math.min(b, c)), Math.min, Math.max);
test('site: nothing to read is small, and with letters twice as large nothing sticks out', () => {
  // Every size there is in the style, and what a window makes of it. Signs and titles are drawn, so theirs only says how large the drawing is.
  const names = sel => sel.split(/,(?![^(]*\))/), sizes = css => rules(css).flatMap(([sel, body]) => { const said = body.match(/(?:^|;)font(?:-size)?:(?:\d+ )?([^;/]+)/)?.[1]; return said && !/inherit|cq/.test(said) ? names(sel).map(one => [one, said]) : []; }), all = new Map(sizes(always(STYLE))), broad = new Map([...all, ...sizes(BROAD)]), LABELS = ['.ring small', '.month', '.chips label'];
  assert.ok(all.size > 15 && all.has('body')); for (let w = 320; w <= 3840; w += 20) for (const [one, said] of w < FROM_HERE ? all : broad) { const size = px(said, w); assert.ok(size >= (LABELS.includes(one) ? 12 : 17) - 0.001, `${one} at ${w}: ${size}`); }
  // Where it gets wide is counted in letters too, so whoever has them large keeps the page of a phone for longer.
  for (const [, of] of STYLE.matchAll(/@media[^{]*width:([^)]+)/g)) assert.match(of, /^[\d.]+rem$/);
  // The longest word of a title is as wide as seven of its letters are high, or less. The month has seven numbers beside each other, and the logo has its name.
  for (const own of [16, 24, 32]) for (const w of [320, 360, 390]) { for (const one of ['h2,.big', '.why h2']) assert.ok(px(says(one, 'font-size'), w, 0, w, own) <= Math.max(38, w * 0.131), `${one} at ${w} with ${own}`); assert.ok(px(says('.month', 'font-size'), w, 0, w, own) <= w * 0.045); assert.ok(px(says('.name>svg', 'width'), w, 0, w, own) + 4.7 * px(says('.name', 'font-size'), w, 0, w, own) + rem(says('.name', 'gap'))[0] * root(w, own) <= w, `the name at ${w} with ${own}`); }
});
test('site: the logo is the picture in the browser\'s tab', async () => {
  // Browsers ask for it at this address by themselves. It's there without any files, and nothing about who asks changes it.
  const r = await ask(place({}), '/favicon.ico'); assert.deepEqual([r.status, ...['content-type', 'cache-control', 'x-content-type-options', 'set-cookie'].map(h => r.headers.get(h))], [200, 'image/x-icon', 'public, max-age=86400', 'nosniff', null]); const only = await ask(place({}), '/favicon.ico', {}, 'HEAD'); assert.deepEqual([only.status, await only.text()], [200, '']);
});
test('site: nothing moves for whoever asked for stillness, nothing moves for ever, and nothing is hidden until something has moved', () => {
  const at = STYLE.indexOf(MOTION), [moving, end] = inside(STYLE, at), rest = STYLE.slice(0, at) + STYLE.slice(end); assert.ok(at > 0 && STYLE.indexOf('prefers-reduced-motion', at + 60) < 0);
  // What's left is the slider: its knob only sets two numbers, and those say how many minutes there are and which cards are up.
  const slider = 'animation:minutes linear both;animation-timeline:--knob;animation-range:entry 100% exit 0%'; assert.ok(rule('.state').includes(slider)); assert.doesNotMatch(rest.replace(slider, '').replace(/@keyframes \w+|@supports not \([^{]*|(?:view-timeline|timeline-scope):--knob(?: inline)?/g, ''), /animation|transition|scroll-behavior|timeline/); assert.doesNotMatch(STYLE, /infinite|alternate/);
  // The poster is painted once, and what covers its lines is only there while that goes on.
  assert.equal(says('.face::after', 'clip-path', moving), 'inset(0 0 0 100%)'); assert.ok(!rest.includes('.face::after')); for (const [sel] of rules(rest).filter(([, body]) => /(^|;)opacity:0(;|$)|visibility:hidden/.test(body))) assert.match(sel, /input|:not\(|:has\(/, `${sel} is out of sight whatever somebody picks`);
});
test('page: a touch moves only what it is about, and leaves a way back', () => {
  // Three cards lie beside each other and go sideways on a phone. Nothing else holds the page, and a finger that begins on the slider can still go up and down.
  const snaps = rules(STYLE).filter(([, body]) => /scroll-snap-type|overflow-x|overflow:auto/.test(body)).map(([sel]) => sel); assert.deepEqual(snaps, ['.deck']); assert.equal(says('[type=range]', 'touch-action'), 'pan-y'); assert.doesNotMatch(STYLE, /touch-action:(?:none|pan-x)|overscroll-behavior|position:(?:fixed|sticky)/);
  assert.equal(says(':checked + i,input:not(:checked) + i + i,.deck li:not(:has(:checked)) :is(.then,h3>:last-child),.deck li:has(:checked) h3>:nth-child(2)', 'display'), 'none', 'before a yes and after it there are other words');
  // A browser that can't follow the knob gets the minutes to choose from in its place, and never both.
  const [other] = inside(STYLE, STYLE.indexOf('@supports not (')); assert.equal(says('.start .chips', 'display'), 'none'); assert.equal(says('.tries', 'display'), 'none', 'and nobody is asked to try what does nothing there'); assert.match(other, /@container style\(--on:1\)\{\.start \.few\{display:flex\}\}/); assert.equal(says('.track', 'display', other), 'none');
  // One that can't look up what was asked leaves the first three up, so there's nothing to press there that would say something else.
  assert.match(STYLE, /\.scope\{[^}]*--on:1\}/); assert.ok(STYLE.includes('@container style(--on:1){.start :is(.mood,.move)>.chips:not(.few){display:flex}.tries{display:block}}'));
});
test('site: everything on it can be read, hit and seen from a keyboard', () => {
  const light = hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255).map(v => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4).reduce((sum, v, i) => sum + v * [0.2126, 0.7152, 0.0722][i], 0), far = (a, b) => { const [x, y] = [light(a), light(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05); }, both = (sel, ...names) => (names.length ? names : ['background', 'color']).map(what => says(sel, what));
  // Everything is in the two colors of what it's on, the right way round or the other, so there's nothing else to look at.
  for (const name of Object.keys(PAIRS)) assert.deepEqual(both(`.${name}`, '--g', '--p'), PAIRS[name]); for (const [name] of STYLE.matchAll(/(?<=\.)over-\w+(?=\{)/g)) assert.deepEqual(both(`.${name}`, '--g', '--p'), PAIRS[name.slice(5)].toReversed()); for (const [, ground, paint] of STYLE.matchAll(/--g:(#\w{6});--p:(#\w{6})/g)) assert.ok(far(ground, paint) >= 4.5 && Object.values(PAIRS).some(pair => pair.includes(ground) && pair.includes(paint)), `${ground} ${paint}`);
  assert.ok(far(says('.still circle', 'fill'), says('.still svg', 'fill')) >= 4.5);
  // What's said in sentences is clearer still on a wide screen. On the two loudest boards it lies on a slip of paper, and on two more it's in another color.
  const lies = body => { const of = Object.fromEntries(body.split(';').map(d => d.split(':'))); return { of, on: of['--slip'] ?? of['--g'], ink: of['--ink'] ?? of['--p'] }; }, grounds = rules(STYLE).filter(([, body]) => body.includes('--g:')); assert.ok(grounds.length > 20); for (const [sel, body] of grounds) { const { on, ink } = lies(body); assert.ok(far(on, ink) >= 7, `${sel}: ${on} ${ink} ${far(on, ink)}`); }
  for (const name of new Set(CARDS.map(c => THINGS[c.what].color))) { const { of } = lies(rule(`.${name}`)), own = name === 'radish' ? says('.deck .radish:has(:checked)', '--ink', BROAD) : of['--ink'], on = of['--slip'] ?? of['--p'], ink = own ?? of['--g']; assert.ok(far(on, ink) >= 7, `${name} after a yes: ${on} ${ink}`); }
  for (const sel of ['.pill', '.chips label:has(:checked)', 'button']) assert.equal(says(sel, 'background'), 'var(--p)', sel); for (const sel of ['.pill', '.chips :checked + span', 'button']) assert.equal(says(sel, 'color'), 'var(--g)', sel); assert.match(rule('#mail,button'), /border:3px solid var\(--p\)/); assert.match(rule('#mail'), /background:none;color:inherit/, 'the field has the colors of its board');
  const pointed = [...STYLE.matchAll(/@media \(hover:hover\)/g)].map(m => inside(STYLE, m.index)[0]).join(''); assert.equal(STYLE.match(/\w:hover(?!\))/g).length, pointed.match(/:hover/g).length, 'on a phone it would stay on what was touched last, and look like the choice');
  // What shows where somebody is has the color of the words there. Where the field itself can't be seen, what belongs to it shows it.
  assert.equal(says(':focus-visible,label:has(:focus-visible),.track:has(:focus-visible)', 'outline'), '4px solid currentColor'); assert.deepEqual(rules(STYLE).filter(([, body]) => /outline:(?:0|none)/.test(body)).map(([sel]) => sel), ['label :focus-visible,.track :focus-visible']);
  // A finger needs 44 points, and the page's own unit is never less than 16 of them.
  assert.match(says('html', 'font-size'), /^clamp\(100%,/); const unit = Number(says('body', 'font').match(/500 ([\d.]+)rem/)[1]) * 16, points_ = (sel, what) => rem(says(sel, what))[0] * 16; assert.equal(unit, 19); for (const [sel, what] of [['#mail,button', 'min-height'], ['.pill', 'min-height'], ['.chips label', 'min-height'], ['.track', 'height'], ['::-webkit-slider-thumb', 'width'], ['::-webkit-slider-thumb', 'height']]) assert.ok(points_(sel, what) >= 44, sel); assert.ok(points_('.more,.back,footer a', 'padding') * 2 + unit * 1.35 >= 44);
  for (const lang of LANGS) for (const html of [front(lang, { CLOUD_BETA: {} }, ALL).html, front(lang, { CLOUD_BETA: {} }).html, ...['done', 'wrong', 'later'].map(is => answer(lang, is, { CLOUD_BETA: {} }).html)]) {
    assert.equal(html.match(/<h1/g).length, 1); assert.doesNotMatch(html, /undefined|\bNaN\b|tabindex/);
    // What's drawn is said beside it, so no drawing is heard itself. Each is out of the way on its own, or lies in something that is.
    const drawn = html.replace(/<(div|i|span)(?= [^>]*\binert>)[^]*?<\/\1>/g, '').replace(/<div class="month" aria-hidden="true">[^]*?<\/div>/g, ''); for (const [svg] of drawn.matchAll(/<svg[^>]*>/g)) assert.match(svg, /aria-hidden="true"/); assert.ok(!/<(?:div|i|span)\b[^>]*\binert\b[^>]*>(?:(?!<\/div>|<\/i>|<\/span>)[^])*<(input|a|button|label)\b/.test(html), 'and nothing to press lies in one of them');
    // Whatever somebody fills in or picks has a name, and so does every group of choices.
    for (const { 0: tag, 1: all, index } of html.matchAll(/<input ([^>]*)>/g)) { const [, id] = all.match(/\bid="?(\w+)/) ?? []; assert.ok(/aria-label="[^"]{3,}"/.test(all) || id && new RegExp(`<label for="?${id}"?>[^<]{5,}</label>`).test(html) || html.slice(0, index).endsWith(id ? '' : '<label>') && /^<(span|i)>[^<]{1,}</.test(html.slice(index + tag.length)) || /<label class=pill>$/.test(html.slice(0, index)) && /^<i>[^<]{5,}</.test(html.slice(index + tag.length)), tag); }
    for (const [, group] of html.matchAll(/<div class="[^"]*"( [^>]*)?>(?=(?:(?!<div)[^])*?<input type=radio)/g)) if (group?.includes('role=')) assert.match(group, /role="group" aria-label(?:ledby)?="[^"]+"/);
    // Everything the page names is there, and nothing is there twice.
    const ids = [...html.matchAll(/ id="?([^"\s>]+)/g)].map(m => m[1]); assert.equal(new Set(ids).size, ids.length); for (const [, to] of html.matchAll(/(?:href="?#|aria-labelledby="|for="?)([^"\s>]+)/g)) assert.ok(ids.includes(to), to);
  }
});
test('site: every sign and title on the page has all of its letters', () => {
  assert.deepEqual(Object.keys(SIGNS), LANGS); for (const title of titled()) assert.ok(TITLES.at[title], title);
  for (const lang of LANGS) { const { stripes, more } = painted()[lang]; for (const { at } of SIGNS[lang]) for (const line of stripes) assert.ok(at[line], line); for (const [text] of more) assert.ok(SIGNS[lang].some(({ at }) => at[text]), text); }
  for (const { letters, at } of [...Object.values(SIGNS).flat(), TITLES]) for (const line of Object.keys(at)) for (const c of line.replaceAll(' ', '')) assert.ok(letters[c], `${line}: ${c}`);
});
