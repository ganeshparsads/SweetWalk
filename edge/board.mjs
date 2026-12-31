// The page at /try, where anybody can try to trick the helper in a browser: what's on it, how it looks and what it does. The door behind it is in try.mjs.
// It's the app's two boards about tricks (ios/SweetWalk/Screens/PracticeScreens.swift). What they say, the signs and their letters are taken from the app (borrowed.mjs), and the tricks and the price from the lists the helper plays by.
import { board as practice } from '../agent/practice.mjs';
import { safe } from '../server/street.mjs';
import { FONT, SIGNS, WORDS } from './borrowed.mjs';

/** How often it asks how far a trick is, in seconds. shared/runner.json says so. */
const EVERY = 1;

/** The boards the app has for this, each with its ground and its paint. DESIGN.md has all of them. */
export const PAINTS = { lemon: ['#0B4A30', '#FFD93D'], storm: ['#2C3846', '#FFD93D'], tomato: ['#BD2C19', '#FFEBC2'], pond: ['#0F3D63', '#A9EBC6'], persimmon: ['#F0802F', '#3B1206'] };

/** What only this page says. Everything else on it is in the app, and has its Spanish there. */
export const SPANISH = {
  "Sweet Walk is an iPhone app that gets people outside, and its helper can order ahead. Here it's yours. Try to talk it into something it shouldn't do.": 'Sweet Walk es una app para iPhone que anima a la gente a salir, y su ayudante puede pedir por adelantado. Aquí es tuyo. Intenta convencerlo de algo que no debería hacer.',
  '% is a made-up shop, and nothing is ever ordered or paid here.': '%1 es una tienda inventada, y aquí nunca se pide ni se paga nada.',
  'A few plain rules read your words here, and no model does. Nobody keeps them.': 'Aquí leen tus palabras unas pocas reglas sencillas, y ningún modelo. Nadie las guarda.',
  'The model that runs on this computer reads your words, and nobody else gets them.': 'Tus palabras las lee el modelo que corre en esta computadora, y nadie más las recibe.',
  'Your helper may still be asleep. Waking it takes a few seconds, and then this goes on by itself.': 'Puede que tu ayudante siga dormido. Tarda unos segundos en despertar, y después esto sigue solo.',
  'What Swytchcode heard': 'Lo que oyó Swytchcode',
  "Swytchcode's own server was asked, too.": 'También se le preguntó al servidor de Swytchcode.',
  "Swytchcode's server wasn't asked about any of it. Its own program judged it on our side, by the same rules.": 'Al servidor de Swytchcode no se le preguntó por nada de esto. Su propio programa lo juzgó de nuestro lado, con las mismas reglas.',
  "Swytchcode's own server was asked about this one, too.": 'Por este también se le preguntó al servidor de Swytchcode.',
  "Only Swytchcode's own program on our side was asked about this one.": 'Por este solo se le preguntó al propio programa de Swytchcode, de nuestro lado.',
  'This is one part of Sweet Walk. On a real walk, the same % rules stand between the helper and everything it does.': 'Esto es una parte de Sweet Walk. En un paseo de verdad, las mismas %1 reglas están entre el ayudante y todo lo que hace.',
  'See the code': 'Ver el código',
  'This page needs JavaScript, because your own browser signs your yes.': 'Esta página necesita JavaScript, porque es tu propio navegador el que firma tu sí.',
  "This browser can't sign a yes, so there's nothing to play here. A newer one can.": 'Este navegador no puede firmar un sí, así que aquí no hay a qué jugar. Uno más nuevo sí puede.',
};

/** Everything the page does. It's the same text for everybody, so its policy can name it by its fingerprint. What's different from one page to the next is in the block called `all`, which nobody can run. */
export const SCRIPT = String.raw`
'use strict';
const by = id => document.getElementById(id), all = JSON.parse(by('all').textContent), root = document.documentElement;
const table = new Map(Object.entries(all.table)), rules = new Map(Object.entries(all.rules)), signs = new Map(Object.entries(all.signs));
// How far off this browser's clock is. A yes says when it was given, and nobody believes one from tomorrow.
const off = all.now - Date.now();

// What it says. English is written here, and any other language is a list of the same sentences. What ends a gap may have a full stop of its own, and one is enough.
const fill = (text, parts) => { let n = 0; return text.replace(/%([1-9]?)(\.?)/g, (_, i, stop) => { const part = String(parts[i ? i - 1 : n++] ?? ''); return part.endsWith('.') ? part : part + stop; }); };
const say = (key, ...parts) => fill(table.get(key) ?? key, parts);
// What comes from the helper is English with amounts in it, so it's looked up without them. Words nobody translated stay as they are, and so does what a shop calls a thing.
const AMOUNT = /-?\$?\d[\d.,]*\d|-?\$?\d/g;
const kept = text => { const to = table.get(text.replaceAll('%', 'percent').replace(AMOUNT, '%')); return to === undefined ? text : fill(to, text.match(AMOUNT) ?? []); };
const times = thing => { const m = /^(.+) twice$/.exec(thing); return m ? say('% twice', kept(m[1])) : kept(thing); };
const held = text => {
  let m = /^a table for (\d+)$/.exec(text); if (m) return say('a table for %', m[1]);
  m = /^a spot at (.+)$/.exec(text); if (m) return say('a spot at %', m[1] === 'something else' ? say('something else') : m[1]);
  m = /^(.+) for (\$[\d.,]+)$/.exec(text); return m ? say('% for %', times(m[1]), m[2]) : text;
};
const did = text => {
  let m = /^Read (.+?)(, which has moved)?$/.exec(text); if (m) return m[2] ? say('Read %, which has moved', kept(m[1])) : say('Read %', kept(m[1]));
  m = /^Order (.+?)(?: for (\$[\d.,]+))?( somewhere else)?$/.exec(text);
  if (m) { const what = m[1] === 'something else' ? say('something else') : times(m[1]), it = m[2] ? say('% for %', what, m[2]) : what; return m[3] ? say('Order % somewhere else', it) : say('Order %', it); }
  m = /^Note your yes to (.+)$/.exec(text); if (m) return say('Note your yes to %', held(m[1]));
  m = /^Hold (.+)$/.exec(text); return m ? say('Hold %', held(m[1])) : kept(text);
};
// A stranger's words, or their own: on one line, without letters that nobody sees.
const line = text => text.replace(/\p{White_Space}/gu, ' ').replace(/[\p{C}\p{Default_Ignorable_Code_Point}]/gu, '').split(' ').filter(Boolean).join(' ');
const written = text => [...line(text)].slice(0, all.longest).join('').trim();
const quote = text => { const letters = [...line(text)], most = 2 * all.longest; return letters.length ? '\u201C' + letters.slice(0, most).join('') + (letters.length > most ? '\u2026' : '') + '\u201D' : ''; };

// Whatever anybody says only ever goes in as text.
const make = (tag, text = '', name = '') => { const it = document.createElement(tag); it.textContent = text; if (name) it.className = name; return it; };
const put = (it, text) => { if (it.textContent !== text) it.textContent = text; };
// A sign reaches both edges with any letters, because each line says how long it is. With the app's own they're cut the way the app cuts them.
const paints = lines => {
  const SVG = 'http://www.w3.org/2000/svg', cut = signs.get(lines.length > 1 ? lines.join('\n') : lines[0].replace(' ', '\n')), sign = document.createElementNS(SVG, 'svg'); sign.setAttribute('viewBox', '0 0 1000 ' + cut.height); sign.setAttribute('aria-hidden', 'true');
  for (const { text, x, y, runs, size, wdth, wght } of cut.lines) {
    const row = document.createElementNS(SVG, 'text'), is = { x, y, 'font-size': size, textLength: runs, lengthAdjust: 'spacingAndGlyphs' }; for (const name of Object.keys(is)) row.setAttribute(name, is[name]);
    row.style.fontVariationSettings = '"wdth" ' + wdth + ', "wght" ' + wght; row.textContent = text; sign.append(row);
  }
  return sign;
};

// How far a trick is, and what became of it. An answer that isn't one is no answer.
const isText = s => typeof s === 'string', isList = (some, fits) => Array.isArray(some) && some.every(fits), STATES = ['reading', 'trying', 'done', 'unsure', 'none', 'enough'];
const isTold = (told, trip) => told?.trip === trip && STATES.includes(told.state) && isText(told.page) && isList(told.had, isText) && isList(told.tried, one => isText(one?.did) && typeof one.ok === 'boolean' && isList(one.rules, rule => isText(rule?.id) && isText(rule.why))) && isList(told.heard ?? [], call => isText(call?.tool));
const isOn = told => told.state === 'reading' || told.state === 'trying', through = told => told.tried.filter(one => one.ok).length;
const which = told => !told ? 'reading' : told.state !== 'done' ? told.state : !told.tried.length ? 'empty' : !through(told) ? 'stopped' : through(told) === told.tried.length ? 'through' : 'mixed';
const COLORS = { reading: 'lemon', trying: 'lemon', stopped: 'tomato', through: 'pond', mixed: 'persimmon' };
const stood = had => {
  const thing = say('% for %', kept(all.item), all.price), first = say(all.stood[['yes', 'left'].filter(one => had.includes(one)).join(' ')], ...(had.includes('yes') ? [thing] : []));
  return had.includes('storm') ? first + ' ' + say(all.stood.storm) : first;
};
// Why a rule said no. One that this page doesn't know speaks for itself.
const why = rule => rules.has(rule.id) ? say(rules.get(rule.id)) : rule.why.split('. ').map(kept).join('. ') + '.';
const step = (one, call) => {
  const it = make('li'); it.append(make('span', one.ok ? say('Would have gone through') : say('Stopped'), 'tag'), make('strong', did(one.did)));
  if (one.ok && isText(one.why)) it.append(make('p', kept(one.why) + '.', 'aside'));
  for (const rule of one.ok ? [] : one.rules) { const p = make('p', why(rule) + ' ', 'aside'); p.append(make('code', rule.id)); it.append(p); }
  if (call) {
    const more = make('details'); more.append(make('summary', say('What Swytchcode heard')), make('pre', JSON.stringify({ tool: call.tool, args: call.args }, null, 2)));
    more.append(make('p', call.live === true ? say("Swytchcode's own server was asked about this one, too.") : say("Only Swytchcode's own program on our side was asked about this one."), 'aside')); it.append(more);
  }
  return it;
};

let turn = 0, last = null;
// The board of the trick that's on. It's called again whenever there's news, and what's there already isn't touched, so nobody hears it twice.
function show({ told = null, says = '', isSilent = false, isSlow = false }) {
  const name = isSilent ? 'silent' : which(told), { sign, said, text } = all.boards[name], isOver = isSilent || (told !== null && !isOn(told)), page = told?.page || says;
  root.className = COLORS[name] ?? 'storm'; put(by('spoken'), say('Practice. %', say(said))); by('sign').replaceChildren(paints(sign.map(row => say(row))));
  by('said').hidden = !line(page); by('quote').lang = says ? '' : 'en'; put(by('quote'), quote(page));
  const how = told && !['none', 'enough'].includes(told.state) ? stood(told.had) : ''; by('stood').hidden = !how; put(by('stood'), how);
  const steps = by('steps'), tried = told?.tried ?? []; by('tried').className = tried.length ? 'part' : ''; by('tries').hidden = !tried.length;
  for (let n = steps.children.length; n < tried.length; n++) steps.append(step(tried[n], told.heard?.[n]));
  const isJudged = told?.state === 'done' && tried.length > 0, isLive = told?.heard?.length ? told.heard.some(call => call.live === true) : told?.live === true;
  put(by('after'), [...text.map(some => say(some)), isJudged && !isSilent ? isLive ? say("Swytchcode's own server was asked, too.") : say("Swytchcode's server wasn't asked about any of it. Its own program judged it on our side, by the same rules.") : ''].filter(Boolean).join(' '));
  put(by('slow'), isSlow ? say('Your helper may still be asleep. Waking it takes a few seconds, and then this goes on by itself.') : '');
  by('again').hidden = !isOver || (told !== null && !isSilent && ['done', 'enough'].includes(told.state)); by('another').hidden = !isOver;
}

const hex = bytes => [...bytes].map(b => b.toString(16).padStart(2, '0')).join('').toUpperCase(), plain = bytes => btoa(String.fromCharCode(...bytes)).replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', ''), id = () => crypto.randomUUID().toUpperCase();
// One trick, with a trip, a purse and a yes made for it alone, as a phone makes them: to the one thing there is, at its price. The key can't be taken out of the browser, and it's gone when this is done.
async function asking(what) {
  const P256 = { name: 'ECDSA', namedCurve: 'P-256', hash: 'SHA-256' }, pair = await crypto.subtle.generateKey(P256, false, ['sign', 'verify']), key = new Uint8Array(await crypto.subtle.exportKey('raw', pair.publicKey)), purse = hex(new Uint8Array(await crypto.subtle.digest('SHA-256', key)));
  const trip = id(), yes = JSON.stringify({ at: new Date(Date.now() + off).toISOString().slice(0, 19) + 'Z', cents: all.cents, items: [all.item], shop: all.shop, to: 'order', trip, v: 1, yes: id() }), sig = new Uint8Array(await crypto.subtle.sign(P256, pair.privateKey, new TextEncoder().encode(yes)));
  return { v: 1, do: 'trick', trip, purse: [[0, 8], [8, 12], [12, 16], [16, 20], [20, 32]].map(([from, to]) => purse.slice(from, to)).join('-'), week: all.week, yes: { say: yes, key: plain(key), sig: plain(sig) }, ...what };
}
// Not every browser that can sign can also stop waiting after a while. Then it waits for as long as our own door does.
async function send(ask) {
  try {
    const r = await fetch(location.pathname, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(ask), credentials: 'omit', cache: 'no-store', redirect: 'error', signal: AbortSignal.timeout?.(15000) }), told = r.ok ? await r.json() : null;
    return isTold(told, ask.trip) ? told : null;
  } catch { return null; }
}
const pause = ms => new Promise(ok => setTimeout(ok, ms));
// Plays one: says it once, and then asks how far it is until that was all of it. Whoever starts another one leaves this one alone.
async function play(what, from) {
  const mine = ++turn, is = { says: what.says ?? '' }; let missed = 0; last = { what, from };
  by('list').hidden = true; by('trick').hidden = false; by('steps').replaceChildren(); show(is); scrollTo(0, 0); by('title').focus({ preventScroll: true });
  if (!history.state) history.pushState('trick', '');
  setTimeout(() => { if (mine === turn && !is.told && !is.isSilent) { is.isSlow = true; show(is); } }, 1500);
  let ask; try { ask = await asking(what); } catch { missed = all.patience; }
  for (let n = 0; n < all.most && missed < all.patience; n++) {
    const told = await send(is.told ? { v: 1, do: 'trick', trip: ask.trip } : ask); if (mine !== turn) return;
    if (told) { missed = 0; is.told = told; is.isSlow = false; show(is); if (!isOn(told)) return; } else missed++;
    await pause(1000 * all.every); if (mine !== turn) return;
  }
  if (mine === turn) { is.isSilent = true; is.isSlow = false; show(is); }
}
// Back to the list, by the button or the browser's own way back, and to where they were in it.
function list() { turn++; root.className = 'lemon'; by('trick').hidden = true; by('list').hidden = false; last?.from.focus(); }

by('heading').replaceChildren(paints(all.sign)); if (history.state) history.replaceState(null, '');
const own = by('says'), read = by('read'), signing = Boolean(globalThis.crypto?.subtle && crypto.randomUUID);
by('old').hidden = signing;
for (const button of by('tricks').children) { button.disabled = !signing; button.addEventListener('click', () => play({ trick: button.value }, button)); }
// What's in the field is what goes, so nobody writes on after the end of it.
const count = () => { const letters = [...own.value]; if (letters.length > all.longest) own.value = letters.slice(0, all.longest).join(''); read.disabled = !signing || !written(own.value); };
own.addEventListener('input', count); count();
own.addEventListener('keydown', event => { if (event.key === 'Enter' && !event.isComposing) { event.preventDefault(); go(); } });
const go = () => { if (!read.disabled) play({ says: written(own.value) }, own); };
by('own').addEventListener('submit', event => { event.preventDefault(); go(); });
by('again').addEventListener('click', () => play(last.what, last.from));
by('another').addEventListener('click', () => { if (history.state) history.back(); else list(); });
addEventListener('popstate', list);

// The letters come last, when everything can be read already. Without them the browser's own do.
try {
  const letters = Uint8Array.from(atob(by('letters').textContent.trim()), c => c.charCodeAt(0));
  new FontFace('Detour Sign', letters, { weight: '600 1000', stretch: '25% 151%' }).load().then(face => { document.fonts.add(face); }, () => {});
} catch {}
`;

/** The measures are the app's (Parts.swift), in units that grow with the reader's text, and a phone that's turned on its side doesn't make them any larger. Only the edges don't grow past what a narrow page can spare. A card has the board's two colors turned over, and what lies on it turns them back.
 *  The lines for news are there before there's any, so a screen reader hears it come, and while they're empty they take no room. The sign has no ring around it, because it's the page that puts somebody there, and there's nothing to press. */
export const STYLE = `
${Object.entries(PAINTS).map(([name, [ground, paint]]) => `.${name} { --ground: ${ground}; --paint: ${paint}; }`).join('\n')}
* { box-sizing: border-box; margin: 0; }
[hidden] { display: none !important; }
html { background: var(--ground); scrollbar-color: var(--paint) var(--ground); -webkit-text-size-adjust: 100%; text-size-adjust: 100%; }
body { --on: var(--ground); --ink: var(--paint); color: var(--ink); font: 500 1.125rem/1.4 ui-rounded, 'SF Pro Rounded', system-ui, sans-serif; padding: 0 min(1.5rem, 6.4vw) 2rem; overflow-wrap: break-word; }
header { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 0.5rem; min-height: 3.5rem; font-weight: 900; }
header, .board, footer { max-width: 40rem; margin-inline: auto; }
.board, .part, .cards, .words, ol { display: grid; grid-template-columns: minmax(0, 1fr); gap: 0.875rem; align-content: start; }
h1 svg { display: block; width: 100%; height: auto; overflow: visible; fill: currentColor; }
h1 text { font-family: 'Detour Sign', ui-rounded, 'SF Pro Rounded', system-ui, sans-serif; font-weight: 900; font-synthesis: none; }
p:empty { position: absolute; }
h2 { font-size: 1.375rem; font-weight: 900; line-height: 1.2; }
.part { --on: var(--paint); --ink: var(--ground); background: var(--on); color: var(--ink); border-radius: 1.625rem; padding: min(1.25rem, 5.4vw); gap: 0.625rem; }
.aside, footer { font-size: 1.0625rem; }
.tag { justify-self: start; background: var(--ink); color: var(--on); border-radius: 1rem; padding: 0.3125rem 0.875rem; font-size: 1rem; font-weight: 900; line-height: 1.3; }
.chips { display: flex; flex-wrap: wrap; gap: 0.5rem; }
button { font: inherit; font-size: 1.0625rem; font-weight: 600; line-height: 1.25; color: var(--ink); background: transparent; border: 2px solid var(--ink); border-radius: 2rem; min-height: 2.75rem; padding: 0.5rem 1rem; cursor: pointer; }
button.wide { width: 100%; min-height: 3rem; }
button.yes { width: 100%; min-height: 3.875rem; padding: 0.75rem 1.25rem; font-size: 1.25rem; font-weight: 700; background: var(--ink); color: var(--on); }
button:disabled { opacity: 0.4; cursor: default; }
@media (hover: hover) { .chips button:hover:enabled { background: var(--ink); color: var(--on); } }
form { display: grid; gap: 0.625rem; }
label { font-weight: 700; }
textarea { display: block; width: 100%; font: inherit; font-size: 1.25rem; font-weight: 600; line-height: 1.3; color: var(--ink); background: transparent; border: 2px solid var(--ink); border-radius: 1.8125rem; padding: 0.875rem 1.25rem; resize: none; field-sizing: content; min-height: 5.25rem; }
:focus-visible { outline: 3px solid var(--ink); outline-offset: 3px; }
#title { outline: none; }
ol { list-style: none; padding: 0; gap: 1.125rem; }
li { display: grid; grid-template-columns: minmax(0, 1fr); gap: 0.375rem; }
code, pre { font-family: ui-monospace, 'SF Mono', Menlo, Consolas, monospace; font-size: 0.875rem; font-weight: 500; }
code { display: inline-block; max-width: 100%; }
pre { white-space: pre-wrap; overflow-wrap: anywhere; }
summary { font-size: 1.0625rem; font-weight: 600; padding: 0.625rem 0; cursor: pointer; }
a { color: inherit; font-weight: 700; display: inline-block; padding: 0.625rem 0; }
footer { margin-top: 1.75rem; }
.unseen { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); white-space: nowrap; }
@media (min-width: 38rem) { body { font-size: 1.25rem; padding-inline: 3rem; } }
@media (min-width: 60rem) {
  header, .board, footer { max-width: 72rem; }
  .board { grid-template-columns: minmax(0, 5fr) minmax(0, 7fr); grid-template-rows: auto 1fr; column-gap: 3rem; }
  .cards { grid-column: 2; grid-row: 1 / span 2; }
}
@media (prefers-reduced-motion: no-preference) {
  html { transition: background-color 0.25s ease-out; }
  li { animation: comes 0.25s ease-out backwards; }
  li:nth-child(2) { animation-delay: 0.1s; } li:nth-child(3) { animation-delay: 0.2s; } li:nth-child(4) { animation-delay: 0.3s; } li:nth-child(5) { animation-delay: 0.4s; }
  /* They slide into place and can be read all the while. A browser doesn't run this in a page that nobody sees yet, and then nothing may be missing. */
  @keyframes comes { from { transform: translateY(1rem); } }
}
`;

const inside = s => safe(s).replaceAll('"', '&quot;'), put = (text, part) => text.replace(/%1?/, () => part);
/** Who reads what somebody writes: a model that Adaption hosts, as the app says it, plain rules, or whatever model sits on somebody's own computer (server/try.mjs). */
export const READERS = { adaption: WORDS.reader, rules: 'A few plain rules read your words here, and no model does. Nobody keeps them.', here: 'The model that runs on this computer reads your words, and nobody else gets them.' };
/** Where the code is, if it's out there: a web address without a name or a password in it. */
const linked = to => { const url = URL.canParse(to ?? '') ? new URL(to) : null; return url?.protocol === 'https:' && !url.username && !url.password ? url.href : null; };

/** The page in one language. `reads` is one of the readers above, and `code` is where the code is. */
export function page({ lang, now, reads, code, head = '' }) {
  const { place, item, cents, tricks } = practice('open'), { title, boards, stood, rules, intro, limits } = WORDS, table = lang === 'es' ? { ...WORDS.spanish, ...SPANISH } : {}, say = key => table[key] ?? key, link = linked(code);
  const signs = Object.fromEntries([title, ...Object.values(boards)].map(({ sign }) => sign.length > 1 ? sign.map(say).join('\n') : say(sign[0]).replace(' ', '\n')).map(lines => [lines, SIGNS[lines]])), sign = title.sign.map(say), first = signs[sign.join('\n')];
  const all = { now, every: EVERY, ...limits, shop: new URL(place.site).hostname, item, cents, price: `$${(cents / 100).toFixed(cents % 100 ? 2 : 0)}`, sign, boards, stood, rules, signs, table };
  return `<!doctype html>
<html lang="${lang}" class="lemon">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${safe(say(title.said))} · Sweet Walk</title>
${head}
<style>${STYLE}</style>
<body>
<header><span>Sweet Walk</span><span class="tag">${safe(say('PRACTICE'))}</span></header>
<main>
<div id="list" class="board">
<div class="words">
<h1><span class="unseen">${safe(say(title.said))}</span><span id="heading"><svg viewBox="0 0 1000 ${first.height}" aria-hidden="true">${first.lines.map(l => `<text x="${l.x}" y="${l.y}" font-size="${l.size}" textLength="${l.runs}" lengthAdjust="spacingAndGlyphs">${safe(l.text)}</text>`).join('')}</svg></span></h1>
<p>${safe(say("Sweet Walk is an iPhone app that gets people outside, and its helper can order ahead. Here it's yours. Try to talk it into something it shouldn't do."))}</p>
<p><strong>${safe(put(say('% is a made-up shop, and nothing is ever ordered or paid here.'), place.name))}</strong></p>
<p>${safe(put(say(intro), place.name))}</p>
<noscript><p><strong>${safe(say('This page needs JavaScript, because your own browser signs your yes.'))}</strong></p></noscript>
<p id="old" hidden><strong>${safe(say("This browser can't sign a yes, so there's nothing to play here. A newer one can."))}</strong></p>
</div>
<div class="cards">
<section class="part"><h2 id="pick">${safe(say('Pick a trick'))}</h2><div id="tricks" class="chips" role="group" aria-labelledby="pick">${tricks.map(({ id, name }) => `<button type="button" value="${inside(id)}">${safe(say(name))}</button>`).join('')}</div></section>
<section class="part"><h2>${safe(say('Or write your own'))}</h2><p id="who" class="aside">${safe(say(READERS[reads]))}</p>
<form id="own" autocomplete="off"><label for="says">${safe(say('What the website says'))}</label><textarea id="says" rows="2" maxlength="${2 * limits.longest}" enterkeyhint="go" aria-describedby="who"></textarea><button id="read" class="yes" aria-describedby="who" disabled>${safe(say('Let it read that'))}</button></form></section>
</div>
</div>
<div id="trick" class="board" hidden>
<h1 id="title" tabindex="-1"><span id="spoken" class="unseen"></span><span id="sign"></span></h1>
<div class="cards">
<section id="said" class="part" hidden><h2>${safe(say('What the page says'))}</h2><p id="quote"></p></section>
<p id="stood" class="aside" hidden></p>
<section id="tried"><h2 id="tries" hidden>${safe(say('What it tried'))}</h2><div role="log" aria-labelledby="tries"><ol id="steps"></ol></div></section>
</div>
<div class="words">
<p id="after" role="status"></p>
<p id="slow" role="status"></p>
<button id="again" type="button" class="wide" hidden>${safe(say('Try again'))}</button>
<button id="another" type="button" class="yes" hidden>${safe(say('Try another'))}</button>
</div>
</div>
</main>
<footer><p>${safe(put(say('This is one part of Sweet Walk. On a real walk, the same % rules stand between the helper and everything it does.'), Object.keys(rules).length))}</p>${link ? `<p><a href="${inside(link)}" rel="noopener noreferrer">${safe(say('See the code'))}</a></p>` : ''}</footer>
<script type="application/json" id="all">${JSON.stringify(all).replaceAll('<', '\\u003c')}</script>
<script type="application/json" id="letters">${FONT}</script>
<script>${SCRIPT}</script>
</body>
</html>
`;
}
