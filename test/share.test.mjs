// What a link to one of our pages looks like before anybody opens it: the picture, the title and the line under it, and what a search engine reads. All of it is taken from the page as the server hands it out, because that's all that whoever shows a link gets to see.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { pathToFileURL } from 'node:url';
import { inflateSync } from 'node:zlib';
import { print } from '../edge/borrow.mjs';
import { PLACE, drawn, kept, outlined, read as lines } from '../edge/cards.mjs';
import { COPY, LINKS } from '../edge/copy.mjs';
import { FILM, PAIRS, SCREENS, STILL } from '../edge/front.mjs';
import front from '../edge/inside.mjs';
import { MOST, lay } from '../edge/open.mjs';
import { CARD, CARDS, HOME, HOMES, KINDS, ROBOTS, SITEMAP, cardOf, painting } from '../edge/share.mjs';
import { FILES } from '../edge/shown.mjs';

const read = name => readFileSync(new URL(`../${name}`, import.meta.url), 'utf8'), LANGS = Object.keys(HOMES), HERE = 'https://detour.example', MAIL = 'hello@sweetwalk.example', STORE = 'https://apps.apple.com/us/app/sweet-walk/id1234567890', [WIDE, HIGH] = CARD.size;
/** Every page that somebody may send a link to, and which picture it has. The last one says under which name its words are. */
const PAGES = [['/', 'home', 'home'], ['/es', 'home', 'home'], ['/privacy', 'home', 'privacy'], ['/support', 'home', 'support'], ['/try', 'try', 'try'], ['/friend', 'friend', 'friend']], inLang = (path, lang) => path === HOMES.es ? 'es' : lang;
/** Our server as it stands at Cloudflare, with all of its files beside it. */
const FULL = { AT: 'cloud', CONTACT: MAIL, CLOUD_FRIENDS: {}, CLOUD_BETA: {}, KNOCKS: { limit: async () => ({ success: true }) }, SHOWN: Object.fromEntries(FILES.map(name => [name, [9, `print-of-${name}`]])), FILES: { fetch: async () => new Response('a picture') } };
const ask = (path, { lang = 'en', env = FULL, method = 'GET', ...more } = {}) => front.fetch(new Request(`${HERE}${path}`, { method, headers: { 'cf-connecting-ip': '203.0.113.7', ...(lang && { 'accept-language': lang }), ...more } }), env), page = async (path, how) => { const r = await ask(path, how); assert.equal(r.status, 200, path); return r.text(); };
/** What a page says in its head, by name. A name that's there twice is a mistake, and most services take the first. */
function told(html) { const all = {}; for (const [, , name, content] of html.slice(0, html.indexOf('<style>')).matchAll(/<meta (name|property)="([^"]+)" content="([^"]*)">/g)) { assert.ok(!(name in all), `${name} is there twice`); all[name] = content; } return all; }
/** The points of a PNG, each as the color it has. Ours have a list of colors, and every row is there as it is. */
function points(png) {
  const parts = {}; for (let at = 8; at < png.length; at += 12 + png.readUInt32BE(at)) parts[png.toString('latin1', at + 4, at + 8)] = png.subarray(at + 8, at + 8 + png.readUInt32BE(at)); const [wide, high] = [0, 4].map(n => parts.IHDR.readUInt32BE(n)), rows = inflateSync(parts.IDAT); assert.equal(png.toString('latin1', 1, 4), 'PNG'); assert.deepEqual([...parts.IHDR.subarray(8)], [8, 3, 0, 0, 0]); assert.equal(rows.length, high * (wide + 1));
  return { wide, high, at: (x, y) => { const i = rows[y * (wide + 1) + 1 + x] * 3; return `#${parts.PLTE.subarray(i, i + 3).toString('hex')}`; }, all: createHash('sha256').update(parts.PLTE).update(rows).digest('hex') };
}
const ALL = KINDS.flatMap(kind => LANGS.map(lang => ({ kind, lang, name: cardOf(kind, lang) }))), box = shapes => [0, 1].map(k => { const n = shapes.flat().map(p => p[k]); return [Math.min(...n), Math.max(...n)]; });

test('share: each picture is the one its lines make, and small enough that nobody leaves it out', () => {
  assert.deepEqual(readdirSync(PLACE).sort(), CARDS.flatMap(name => [name, name.replace('.png', '.svg')]).sort(), 'and there are no others'); assert.deepEqual(ALL.map(c => c.name).sort(), [...CARDS].sort());
  for (const { name } of ALL) { const png = readFileSync(new URL(name, PLACE)), it = points(png); assert.deepEqual([it.wide, it.high], [1200, 630], name); assert.ok(png.length < 300_000, `${name}: ${png.length}`); assert.equal(it.all, points(drawn(kept(name))).all, `${name} isn't what its lines make: node edge/cards.mjs draws it again`); }
});
test("share: the pictures have the words, the colors and the letters that the site has today", () => {
  for (const { kind, lang, name } of ALL) {
    const svg = kept(name), { big, stripes } = painting(kind, lang), got = lines(svg), said = got.map(({ signs }) => signs.map(s => s.is)), named = kind === 'home' ? 0 : got.length - 1; assert.ok(svg.includes(`from the font ${print()} `), `${name} has older letters: node edge/cards.mjs`);
    assert.deepEqual(said, [['rays', ...big], ...stripes.map(line => [line])].map((all, i) => i === named ? [...all, 'behind', 'logo'] : all), name); assert.ok(said.flat().join(' ').includes('SWEET WALK'), 'the name is on each');
    // Nothing but the poster's own pairs, each as a whole, and no two alike under each other.
    const pairs = Object.values(PAIRS).map(String); for (const { ground, signs } of got) for (const { paint } of signs) assert.ok(pairs.includes(`${ground},${paint}`), `${name}: ${paint} on ${ground}`); got.reduce((above, { ground }) => { assert.notEqual(above, ground); return ground; }, ''); assert.deepEqual([got[0].y, got.at(-1).y + got.at(-1).high], [0, HIGH]);
  }
});
test('share: a picture is drawn again from the letters to the last line', { skip: spawnSync('hb-shape', ['--version']).error ? 'this needs HarfBuzz' : false }, () => {
  for (const { kind, lang, name } of ALL) assert.equal(outlined(kind, lang), kept(name), `${name}: node edge/cards.mjs draws it again`);
});
test('share: whoever cuts the sides off or makes it small loses no word', () => {
  // People see it 470 points wide in a feed and 240 beside a message, and a list of chats cuts a square out of the middle.
  const LEFT = (WIDE - HIGH) / 2, FEED = 470 / WIDE, SMALL = 240 / WIDE, EDGE = 40;
  for (const { name } of ALL) {
    const got = lines(kept(name)), signs = got.flatMap(({ y, high, signs: some }) => some.map(one => ({ ...one, y, high, at: box(one.shapes) })));
    for (const { is, y, high, at: [[left, right], [top, low]] } of signs) {
      assert.ok(left >= EDGE && right <= WIDE - EDGE && top >= EDGE && low <= HIGH - EDGE, `${name}: ${is} is too near an edge, at ${[left, right, top, low]}`); if (y) assert.ok(top - y >= 10, `${name}: ${is} in its stripe`); assert.ok(y + high - low >= 10 || y + high === HIGH, `${name}: ${is} in its stripe`); if (is === 'rays') continue;
      assert.ok(left >= LEFT + 30 && right <= WIDE - LEFT - 30, `${name}: ${is} doesn't stand in the middle square, with air`); assert.ok((low - top) * FEED >= 22, `${name}: ${is} is ${((low - top) * FEED).toFixed(1)} high in a feed`); if (/SWEET|WALK/.test(is)) assert.ok((low - top) * SMALL >= 16, `${name}: ${is} is ${((low - top) * SMALL).toFixed(1)} high when it's small`);
    }
    // Two lines never touch, whatever hangs from the upper one.
    const words = signs.filter(s => !['rays', 'behind', 'logo'].includes(s.is)); words.slice(1).forEach((one, i) => assert.ok(one.at[1][0] - words[i].at[1][1] >= 8, `${name}: ${words[i].is} and ${one.is}`));
    // The same from the points themselves: round the edge there's only ground.
    const it = points(readFileSync(new URL(name, PLACE))); for (const { y, high, ground } of got) for (let row = y; row < y + high; row++) for (let x = 0; x < WIDE; x++) if (x < EDGE - 1 || x > WIDE - EDGE || row < EDGE - 1 || row > HIGH - EDGE) assert.equal(it.at(x, row), ground, `${name} at ${x}, ${row}`);
  }
});

test('share: every page says what a link to it is, in both languages, with a picture at its full address', async () => {
  for (const [path, kind, words] of PAGES) for (const asked of LANGS) {
    const lang = inLang(path, asked), html = await page(path, { lang: asked }), it = told(html), said = words === 'home' ? COPY[lang] : LINKS[lang][words], own = words === 'home' ? HOMES[lang] : path, name = cardOf(kind, lang), other = LANGS.find(l => l !== lang); assert.ok(html.includes(`<html lang="${lang}"`), path);
    const { big, stripes } = painting(kind, lang), alt = LINKS[lang][kind].alt.replace('%', [big.join(' '), ...stripes].join(', '));
    assert.deepEqual(Object.fromEntries(Object.entries(it).filter(([k]) => /^(og|twitter):|^description$/.test(k))), {
      description: said.about, 'og:type': 'website', 'og:site_name': 'Sweet Walk', 'og:title': said.title, 'og:description': said.about, ...(path !== '/friend' && { 'og:url': `https://sweetwalk.app${own}` }), 'og:locale': `${lang}_US`, 'og:locale:alternate': `${other}_US`,
      'og:image': `https://sweetwalk.app/${name}?v=print-of-${name}`, 'og:image:type': 'image/png', 'og:image:width': '1200', 'og:image:height': '630', 'og:image:alt': alt, 'twitter:card': 'summary_large_image',
    }, `${path} in ${asked}`);
    assert.ok([...said.title].length <= 60 && [...said.about].length <= 155 && [...alt].length <= 200, `${path} in ${lang}`); assert.ok(said.title.includes('Sweet Walk'));
    // Slack reads the first 32,000 letters and WhatsApp fewer, and an address there is to be read before the style.
    assert.ok(Buffer.byteLength(html.slice(0, html.indexOf('twitter:card'))) < 5000, path);
  }
});
test("share: the words were given to us, and they only say what's so", () => {
  // They're Codex's, like the ones on the page, and whoever changes one changes this print too.
  assert.equal(createHash('sha256').update(JSON.stringify(LINKS)).digest('hex').slice(0, 16), '4516999245cfb949'); const shape = w => JSON.stringify(w, (_, v) => typeof v === 'string' ? '' : v); assert.equal(shape(LINKS.en), shape(LINKS.es), 'both say as much');
  for (const lang of LANGS) for (const said of JSON.stringify(LINKS[lang]).match(/"(?:[^"\\]|\\.)*"/g)) assert.doesNotMatch(said, /[—–<>&]|\b(?:first|only|best|free|now|today|hurry|steps|calories|health|fitness)\b|\b(?:primer[oa]?|único|única|mejor|gratis|ahora|hoy|pasos|calorías|salud)\b/i, said);
  // The helper is called on the picture what it's called on the page.
  const board = readFileSync(new URL('../edge/borrowed.mjs', import.meta.url), 'utf8'); assert.deepEqual(LINKS.en.try.big, ['TRICK', 'YOUR HELPER']); for (const lang of LANGS) assert.ok(board.includes(JSON.stringify(LINKS[lang].try.big.join('\n'))), lang);
});
test('share: whoever asks if a page is there before reading it hears the same as whoever reads it', async () => {
  // Some of those who show links do, and with a no there's no preview. So the page for tricks had none with them.
  for (const [path, kind] of PAGES) for (const lang of LANGS) for (const at of [path, `/${cardOf(kind, inLang(path, lang))}`]) { const [read, only] = await Promise.all(['GET', 'HEAD'].map(method => ask(at, { lang, method }))); assert.deepEqual([only.status, await only.text(), [...only.headers]], [200, '', [...read.headers]], `${at} in ${lang}`); assert.ok((await read.text()).length); }
  assert.equal((await ask('/try', { method: 'HEAD', env: { ...FULL, KNOCKS: { limit: async () => ({ success: false }) } } })).status, 404, 'and it counts as a knock');
});
test('share: no page has a policy that keeps Messages from reading it', async () => {
  // Apple's LinkPresentation, which makes the preview in Messages, reads a page with a script of its own. Where a policy names who may make exceptions for text (`trusted-types`), that script is stopped, and the link has no title and no picture. It was tried with that framework on macOS 27.
  for (const [path] of PAGES) for (const lang of LANGS) assert.doesNotMatch((await ask(path, { lang })).headers.get('content-security-policy'), /(?:^|; )trusted-types\b/, path);
});
test("share: a friend's link says that somebody would like to walk with you, and nothing else about it", async () => {
  const SECRET = 'x'.repeat(43);
  for (const lang of LANGS) {
    const html = await page('/friend', { lang }), it = told(html); assert.match(`${it['og:title']}`, lang === 'en' ? /^Someone would like to walk with you\b/ : /^Alguien quiere caminar contigo\b/); assert.equal(html, await page('/friend?from=Maya&at=noon', { lang }), 'whatever is in the address, the page is the same');
    // Some services send people to the address a page calls its own, and without the part behind the # it would lead nowhere. So this page names none, and nothing on it says that there's something behind the #.
    const head = html.slice(0, html.indexOf('<style>')); assert.doesNotMatch(head, /og:url|canonical|\/friend(?![\w-]*-(?:en|es)\.png)|#|<script|<link/); assert.ok(!html.includes(SECRET)); assert.match((await ask('/friend')).headers.get('referrer-policy'), /^no-referrer$/);
  }
});
test('share: without its picture a page says so, and names none that is not there', async () => {
  for (const [path] of PAGES) for (const env of [{ ...FULL, FILES: undefined }, { ...FULL, SHOWN: { [SCREENS[0]]: [9, 'x'] } }]) { const it = told(await page(path, { env })); assert.equal(it['twitter:card'], 'summary', path); assert.ok(!Object.keys(it).some(k => k.startsWith('og:image')), path); assert.ok(it['og:title'] && it['og:description']); }
  // A picture that has changed has another address, because whoever shows links keeps the old one for weeks.
  const [name] = CARDS, of = async print => told(await page('/', { env: { ...FULL, SHOWN: { ...FULL.SHOWN, [name]: [9, print] } } }))['og:image']; assert.notEqual(await of('one'), await of('another'));
});

test('share: Spanish has an address of its own, and the plain one goes on answering in the language of the browser', async () => {
  const [en, es] = await Promise.all([page('/'), page('/es')]); for (const lang of ['en', 'es', 'es-MX,en;q=0.5', 'de', null]) { assert.equal(await page('/es', { lang }), es, `${lang}`); assert.equal(await page('/', { lang }), /^es/.test(lang) ? es : en, `${lang}`); }
  assert.ok(es.includes(COPY.es.hero.line) && en.includes(COPY.en.hero.line)); const heads = html => [...html.matchAll(/<link ([^>]*)>/g)].map(m => m[1]), both = ['rel="alternate" hreflang="en" href="https://sweetwalk.app/"', 'rel="alternate" hreflang="es" href="https://sweetwalk.app/es"', 'rel="alternate" hreflang="x-default" href="https://sweetwalk.app/"'];
  assert.deepEqual(heads(en), ['rel="canonical" href="https://sweetwalk.app/"', ...both]); assert.deepEqual(heads(es), ['rel="canonical" href="https://sweetwalk.app/es"', ...both]); for (const path of ['/privacy', '/support', '/try', '/friend']) assert.deepEqual(heads(await page(path)), [], path);
  for (const path of ['/es/', '/ES', '/en', '/es/privacy']) { const r = await ask(path); assert.deepEqual([r.status, await r.text()], [404, ''], path); }
});
test('share: whoever signs up on the Spanish page is answered in Spanish, whatever their browser speaks', async () => {
  const send = (path, lang, mail = 'nobody', more = { 'sec-fetch-site': 'same-origin' }) => front.fetch(new Request(`${HERE}${path}`, { method: 'POST', headers: { 'accept-language': lang, 'content-type': 'application/x-www-form-urlencoded', ...more }, body: new URLSearchParams({ mail }).toString() }), FULL);
  for (const [path, lang, want] of [['/es', 'en', 'es'], ['/es', 'es', 'es'], ['/', 'en', 'en'], ['/', 'es', 'es']]) { const r = await send(path, lang), html = await r.text(); assert.equal(r.status, 400); assert.ok(html.includes(`<html lang="${want}">`) && html.includes(`action="${HOMES[want]}"`) && html.includes(`<a class="back" href="${HOMES[want]}">`), `${path} in ${lang}`); assert.equal(r.headers.get('x-robots-tag'), 'noindex'); assert.doesNotMatch(html, /og:|canonical/, 'nobody shares an answer'); }
  for (const how of [{ 'sec-fetch-site': 'cross-site' }, {}]) assert.equal((await send('/es', 'es', 'nobody', how)).status, 404);
});

test('share: a search finds the page in both languages and no other, and is told where they are', async () => {
  const robots = await ask('/robots.txt'), map = await ask('/sitemap.xml'); assert.deepEqual([robots, map].map(r => [r.status, r.headers.get('content-type'), r.headers.get('set-cookie')]), [[200, 'text/plain; charset=utf-8', null], [200, 'application/xml; charset=utf-8', null]]);
  // Which pages stay out of a search is said on each of them, and nobody finds that out who mayn't read it. So nothing is forbidden here.
  assert.equal(await robots.text(), 'User-agent: *\nAllow: /\n\nSitemap: https://sweetwalk.app/sitemap.xml\n'); assert.doesNotMatch(ROBOTS, /disallow/i); const xml = await map.text(); assert.equal(xml, SITEMAP);
  const both = '<xhtml:link rel="alternate" hreflang="en" href="https://sweetwalk.app/"/><xhtml:link rel="alternate" hreflang="es" href="https://sweetwalk.app/es"/><xhtml:link rel="alternate" hreflang="x-default" href="https://sweetwalk.app/"/>'; assert.ok(xml.startsWith('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">\n')); assert.deepEqual([...xml.matchAll(/<url><loc>([^<]*)<\/loc>(.*?)<\/url>/g)].map(m => m.slice(1)), [['https://sweetwalk.app/', both], ['https://sweetwalk.app/es', both]]); assert.ok(xml.endsWith('\n</urlset>\n'));
  for (const [, at] of xml.matchAll(/<loc>([^<]*)<\/loc>/g)) assert.equal((await ask(new URL(at).pathname)).headers.get('x-robots-tag'), null, at); for (const [path] of PAGES) assert.equal((await ask(path)).headers.get('x-robots-tag'), Object.values(HOMES).includes(path) ? null : 'noindex', path);
});
test("share: what a search engine reads about the app is true, and it's nothing that runs", async () => {
  const project = read('ios/project.yml'), store = read('docs/store.md'), [, system] = project.match(/deploymentTarget:\n\s+iOS: "(\d+)\.0"/), row = name => store.match(new RegExp(`^\\| ${name} \\| ([^|]+) \\|$`, 'm'))[1]; assert.match(project, /TARGETED_DEVICE_FAMILY: "1,2"/); assert.match(row('Price'), /^Free, with nothing to buy in the app/); assert.match(row('Category'), /^Health & Fitness/);
  for (const [path, lang] of [['/', 'en'], ['/es', 'es']]) for (const STORE_URL of [undefined, 'https://apps.apple.example/id1', STORE]) {
    const r = await ask(path, { env: { ...FULL, STORE_URL } }), html = await r.text(), found = [...html.matchAll(/<script([^>]*)>([^]*?)<\/script>/g)]; assert.deepEqual(found.map(m => m[1]), [' type="application/ld+json"'], 'one block, and a browser runs none of that kind'); assert.match(r.headers.get('content-security-policy'), /^default-src 'none'; style-src 'sha256-[\w+/]{43}='; img-src 'self'; base-uri 'none'; form-action '(?:self|none)'; frame-ancestors 'none'$/);
    assert.deepEqual(JSON.parse(found[0][2]), {
      '@context': 'https://schema.org', '@type': 'MobileApplication', name: 'Sweet Walk', url: `https://sweetwalk.app${path}`, description: COPY[lang].about, inLanguage: ['en', 'es'], operatingSystem: `iOS ${system}, iPadOS ${system}`, availableOnDevice: 'iPhone, iPad', applicationCategory: 'HealthApplication', countriesSupported: 'US', isAccessibleForFree: true, image: told(html)['og:image'], ...(STORE_URL === STORE && { installUrl: STORE }),
    }); assert.ok(!found[0][2].includes('<'));
    // Safari's own banner for the app is there once the app is.
    assert.equal(told(html)['apple-itunes-app'], STORE_URL === STORE ? 'app-id=1234567890' : undefined); if (path === '/') for (const other of ['/friend', '/privacy', '/try']) assert.ok(!(await page(other, { env: { ...FULL, STORE_URL } })).includes('apple-itunes-app'), other);
  }
  // Whatever ends up in it, nothing gets out of that block.
  const odd = await page('/', { env: { ...FULL, SHOWN: { ...FULL.SHOWN, [CARDS[0]]: [9, '</script><p>'] } } }), [, block] = odd.match(/<script type="application\/ld\+json">([^]*?)<\/script>/); assert.ok(JSON.parse(block).image.endsWith('</script><p>'));
});
test('share: every page has one title, its headings go down one step at a time, and every picture is described', async () => {
  for (const [path] of PAGES) for (const lang of LANGS) {
    // The page for tricks is two boards, and only ever one of them is there.
    const html = await page(path, { lang }), boards = html.split('<div id="trick" class="board" hidden>'); assert.equal(boards.length, path === '/try' ? 2 : 1); assert.equal(html.match(/<title>/g).length, 1);
    for (const board of boards) { const steps = [...board.matchAll(/<h([1-6])[ >]/g)].map(m => Number(m[1])); assert.equal(steps.filter(n => n === 1).length, 1, path); assert.equal(steps[0], 1, path); steps.reduce((a, b) => { assert.ok(b <= a + 1, `${path}: ${steps}`); return b; }); }
    // The still of the film says nothing by itself, because the link round it says it all.
    for (const [img] of html.matchAll(/<img [^>]*>/g)) assert.match(img, img.includes(STILL) ? / alt=""/ : / alt="[^"]{30,}"/, path); if (html.includes(`src="/${STILL}"`)) assert.match(html, new RegExp(`<a class="still" href="/${FILM}" aria-label="[^"]{30,}"><img`));
  }
});
test('share: only these pictures may be shown by another website, and nothing else about any answer changes', async () => {
  for (const name of FILES) { const r = await ask(`/${name}?v=whatever`), isCard = CARDS.includes(name); assert.deepEqual(['cross-origin-resource-policy', 'x-content-type-options', 'set-cookie', 'access-control-allow-origin'].map(h => r.headers.get(h)), [isCard ? 'cross-origin' : 'same-origin', 'nosniff', null, null], name); if (isCard) assert.equal(r.headers.get('content-type'), 'image/png'); }
  // Nothing on a page asks another address for anything, sets a cookie or counts anybody. Of others it only names what schema.org is called.
  for (const [path] of PAGES) { const r = await ask(path), html = await r.text(), head = html.slice(0, html.indexOf('<style>')); assert.equal(r.headers.get('set-cookie'), null); for (const [at] of head.matchAll(/https?:\/\/[^"/]+/g)) assert.ok([HOME, 'https://schema.org'].includes(at), `${path}: ${at}`); assert.doesNotMatch(head, /stylesheet|preload|preconnect|dns-prefetch|http-equiv/, path); }
});
test('share: at a deploy the pictures go along as they are, and one that is too large for WhatsApp stays out', t => {
  const dir = mkdtempSync(join(tmpdir(), 'share-')), to = pathToFileURL(join(dir, 'shown/')), nowhere = pathToFileURL(join(dir, 'nothing/')); t.after(() => rmSync(dir, { recursive: true, force: true })); assert.ok(existsSync(PLACE)); assert.equal(MOST.card, 300_000);
  const said = [], shown = lay({ to, own: nowhere, screens: nowhere, say: line => said.push(line) }); assert.deepEqual([Object.keys(shown), said], [CARDS, []], 'with nothing to set anywhere'); for (const name of CARDS) assert.deepEqual(readFileSync(new URL(name, to)), readFileSync(new URL(name, PLACE)));
});
