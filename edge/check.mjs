// Knocks at every address of a server as a stranger, and says which of them answered anything but the empty 404.
//   npm run check -- https://new.example               without a key, with a wrong one and with an old message
//   npm run check -- https://new.example --old FILE    the old message is one that a phone of that server really sent
//   npm run check -- square                            asks no server of ours, but Square, whether its answers still look the way we read them (square.mjs)
// It also looks at what somebody sees of a link to one of the pages: it reads each page, and fetches the picture that's named on it.
// It has none of the server's keys and never asks for one, so anybody can run it against any server of ours.
import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync, realpathSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { createAsker } from '../agent/sealed.mjs';
import { PAGES } from './page.mjs';
import { CARD, HOME, HOMES, ROBOTS } from './share.mjs';
import { mainOf } from './square.mjs';
import { TRY } from './try.mjs';
import { DOORS } from './worker.mjs';

const shared = name => JSON.parse(readFileSync(new URL(`../shared/${name}.json`, import.meta.url), 'utf8')), JSON_TYPE = 'application/json', key = () => randomBytes(32).toString('base64url');
/** The pages everybody may read. They're the only ones that may answer, and only when somebody opens them. */
export const OPEN = [...Object.keys(PAGES), TRY];
/** Addresses that somebody could guess, or that only mean something among our own programs. None of them is there. */
const NONE = ['/index.html', '/en', '/es/', '/privacy/more', '/log', '/round', '/hand', '/moves', '/v1/models', '/door', '/healthz', '/plans', '/menus', '/orders', '/orders/quote', '/today', '/beta', '/shown/trailer.mp4'];
/** What would count behind a door if it were open. A box is only looked into, and an answer to the weekly question would be one among thousands. */
const FITS = { '/answers': JSON.stringify(shared('answers').good[2]), '/friends': JSON.stringify({ v: 1, do: 'read', boxes: [randomBytes(16).toString('base64url')] }) };
/** Everything that's tried, as [what it is, address, how]. The doors come from the server's own list, so a new one is tried without anybody thinking of it here. */
export function knocks({ old = null } = {}) {
  const post = (body, type = JSON_TYPE, more = {}) => ({ method: 'POST', body, headers: { 'content-type': type, ...more } }), rules = { v: 1, do: 'rules' }, SEALS = DOORS['/runner'].type, FORM = 'application/x-www-form-urlencoded';
  const sealed = [['with a message that a wrong key sealed', createAsker(key()).sealed(rules).bytes], ['with an old message', Buffer.from(shared('sealed').asks[0].bytes, 'base64')], ...(old ? [['with an old message from a real phone', old]] : []), ['with a message nobody sealed', JSON.stringify(rules)]];
  return [
    ...Object.entries(DOORS).flatMap(([path, { type, most, key: locked, mark }]) => [
      ['opened in a browser', path, { method: 'GET' }], ['with nonsense', path, post(randomBytes(300), type)], ...(mark ? [] : [['with far too much', path, post(randomBytes(most + 1), type)]]),   // where a mark is asked for first, nobody reads what comes without one
      ...(locked ? [['without a key', path, post(FITS[path] ?? '{}', type)], ['with a wrong key', path, post(FITS[path] ?? '{}', type, { authorization: `Bearer ${key()}` })]] : mark ? [['without the mark that only Retell can make', path, post('{}', type)]] : sealed.map(([what, bytes]) => [what, path, post(bytes, type)])),
    ]),
    ...NONE.flatMap(path => [['opened in a browser', path, { method: 'GET' }], ['without a key', path, post('{}')], ['with a wrong key', path, post('{}', JSON_TYPE, { authorization: `Bearer ${key()}` })]]),
    ...['/.env', '/.git/config', '/totals', '/facts/trip', '/yes', '/open'].map(path => ['opened in a browser', path, { method: 'GET' }]), ...['/facts/trip', '/yes', '/open', '/settle'].map(path => ['without a key', path, post('{}')]),
    ...OPEN.map(path => ['with something sent to it', path, post('{}')]), ['with a walk', TRY, post(JSON.stringify({ v: 1, do: 'news', trip: '6F1C1C62-6C55-4E0B-9B52-0F6D0E1B7A11' }), JSON_TYPE, { 'sec-fetch-site': 'same-origin' })], ['with a sealed message', TRY, post(sealed[1][1], SEALS)],
    // The page at the address itself has a form that takes a mail address, and only from that page, in either language. What's sent here isn't one, so if the door were open nobody would get on the list.
    ...Object.values(HOMES).flatMap(path => [...[['with a form from another website', 'cross-site'], ['with a form from a neighbor', 'same-site'], ['with a form from nowhere']].map(([what, site]) => [what, path, post('mail=nobody', FORM, site && { 'sec-fetch-site': site })]), ['with a form that asks for more', path, post('mail=nobody&all=1', FORM, { 'sec-fetch-site': 'same-origin' })]]),
  ];
}

/** What a page says about the picture for a link to it. */
const PICTURE = /<meta property="og:image" content="([^"]+)">/, lines = text => text.split('\n').filter(line => !/^\s*(#|$)/.test(line)).join('\n');
/** What's wrong with such a picture, if anything is. It's fetched from the server that's being knocked at, and has to be one that others may show: a PNG of the size the page says, and not too large for WhatsApp. */
async function shows(ask, page, picture) {
  if (!picture.startsWith(`${HOME}/`)) return `${page} names a picture at another address than ours`; const { status, headers, body } = await ask(picture.slice(HOME.length), { method: 'GET' }); if (status !== 200) return `the picture that ${page} names isn't there: ${status}`;
  const size = body.toString('latin1', 1, 4) === 'PNG' && body.length > 24 ? [body.readUInt32BE(16), body.readUInt32BE(20)] : []; if (headers.get('content-type') !== 'image/png' || `${size}` !== `${CARD.size}` || body.length > CARD.most) return `the picture that ${page} names isn't a PNG of ${CARD.size.join(' x ')} with ${CARD.most} bytes at most`;
  return headers.get('cross-origin-resource-policy') === 'cross-origin' ? null : `no other website may show the picture that ${page} names`;
}

/** `pictures` is how many pages have one for links, and `wrong` what a link or a search would trip over. `open` is every address that answered, `pages` the ones that may. `up` is false when there's no sign of our server, and `calm` when it stopped listening halfway. Either way the empty answers show nothing. */
export async function strangers(base, { send = fetch, old } = {}) {
  const ask = async (path, init) => { try { const r = await send(new URL(path, base).href, { redirect: 'manual', signal: AbortSignal.timeout(70_000), ...init }); const body = Buffer.from(await r.arrayBuffer()); return { status: r.status, bytes: body.byteLength, body, headers: r.headers }; } catch (e) { return { status: `nothing at all (${e.cause?.code ?? e.message})`, bytes: 0, body: Buffer.alloc(0), headers: new Headers() }; } };
  const ours = async () => { try { const r = await send(new URL('/privacy', base).href, { redirect: 'manual', signal: AbortSignal.timeout(70_000) }); return r.status === 200 && (await r.text()).includes('Sweet Walk'); } catch { return false; } };
  const all = knocks({ old }), open = [], up = await ours(); if (!up) return { up, calm: true, open, pages: [], pictures: 0, wrong: [], tried: 0 };
  const pages = [], wrong = []; let pictures = 0;
  for (const path of OPEN) {
    const { status, bytes, body, headers } = await ask(path, { method: 'GET' }); if (status !== 200) continue; pages.push(path); const text = body.toString();
    // Cloudflare puts remarks of its own above our robots.txt, on what may be collected. A line that isn't a remark and isn't ours says something about our addresses that we didn't write.
    if (path === '/robots.txt' && lines(text) !== lines(ROBOTS)) if (lines(text)) open.push(`GET ${path}, with lines that aren't ours: ${status} and ${bytes} letters`); else wrong.push("robots.txt has nothing in it but remarks, so it doesn't say where our sitemap is");
    const [, picture] = /^text\/html/.test(headers.get('content-type') ?? '') && PICTURE.exec(text) || []; if (picture) { pictures++; const what = await shows(ask, path, picture); if (what) wrong.push(what); }
  }
  // Whoever types www in front of our address is sent on to the same page. A rule at Cloudflare does that before the server hears of it, and it isn't in this repository, so only our own address is asked.
  if (new URL(base).origin === HOME) { const www = HOME.replace('//', '//www.'), { status, headers } = await ask(`${www}/es?a=1`, { method: 'GET' }); if (status !== 301 || headers.get('location') !== `${HOME}/es?a=1`) wrong.push(`${www} doesn't lead to the same page without the www: ${status}`); }
  const next = all.entries(), answers = []; await Promise.all(Array.from({ length: 6 }, async () => { for (const [i, [, path, init]] of next) answers[i] = await ask(path, init); }));
  all.forEach(([what, path, { method }], i) => {
    const { status, bytes } = answers[i]; if (status === 404 && !bytes) return;
    open.push(`${method} ${path}, ${what}: ${status}${bytes ? ` and ${bytes} letters` : ''}`);
  });
  return { up, calm: await ours(), open, pages, pictures, wrong, tried: all.length };
}
/** What it comes to, for people. */
export function told({ up, calm, open, pages, pictures, wrong, tried }) {
  if (!up) return ["✖ There's no sign of our server here: its page /privacy doesn't answer. An address with nobody behind it gives empty answers too, so nothing was tried."];
  const said = [`Knocked ${tried} times, without a key, with a wrong one and with an old message.`, ...open.map(line => `✖ ${line}`)];
  if (!calm) said.push('✖ It stopped listening before the end, so the empty answers show nothing. Wait a minute and try again.'); else said.push(open.length ? `${open.length} got an answer. Every one of them should have been an empty 404.` : '✔ Every answer was the same empty 404.');
  said.push(...wrong.map(line => `✖ ${line[0].toUpperCase()}${line.slice(1)}.`)); if (!wrong.length) said.push(pictures ? `✔ ${pictures} pages name a picture for links to them, and each is there.` : '  No page names a picture for links to it.');
  return [...said, `  Open to everybody, on purpose: ${pages.join(', ')}`];
}

export async function main([base, flag, file, ...more], say = console.log) {
  if (base === 'square' && !flag) return mainOf(say);
  if (!/^(https:\/\/|http:\/\/(localhost|127\.0\.0\.1)(:|$))[^/]*\/?$/.test(base ?? '') || more.length || (flag && (flag !== '--old' || !file))) { say('Say where: npm run check -- https://new.example, or npm run check -- square'); return 2; }
  if (file && !existsSync(file)) { say(`There's no file ${file}`); return 2; }
  const r = await strangers(base, { old: file && readFileSync(file) }); told(r).forEach(line => say(line)); return !r.up ? 2 : r.open.length || r.wrong.length || !r.calm ? 1 : 0;
}
if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) process.exitCode = await main(process.argv.slice(2));
