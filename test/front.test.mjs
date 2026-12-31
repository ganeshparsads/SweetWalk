// The page at the server's own address: what somebody sees who types it into a browser. A poster as tall as the window, what the app is and why in plain words, and then one walk on the app's own boards, which work.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { CARDS, FIRST, FROM, LEAST, MOODS, MOST, THINGS, WAYS, back, suggested } from '../edge/app.mjs';
import { COPY } from '../edge/copy.mjs';
import { ASKED, FEW, PAIRS, WORDS, asks, front as made, painted, poster } from '../edge/front.mjs';
import { HOMES, preview } from '../edge/share.mjs';
import { FILES } from '../edge/shown.mjs';
import front from '../edge/worker.mjs';

const read = name => readFileSync(new URL(`../${name}`, import.meta.url), 'utf8'), LANGS = Object.keys(WORDS), MAIL = 'hello@sweetwalk.example', STORE = 'https://apps.apple.com/us/app/sweet-walk/id1234567890', BETA = 'https://testflight.apple.com/join/AbCd1234';
const get = async (more = {}, lang = 'en', path = '/') => { const r = await front.fetch(new Request(`https://detour.example${path}`, { headers: { 'accept-language': lang } }), { KNOCKS: { limit: async () => ({ success: true }) }, ...more }); return { status: r.status, headers: r.headers, html: await r.text() }; };
/** Where the page leads. What only goes to another place on it stays out. What it says about itself in its head leads nobody anywhere, and share.test.mjs holds that. */
const links = html => [...html.replace(/<link [^>]*>/g, '').matchAll(/href="([^"]*)"/g)].map(m => m[1]).filter(to => !to.startsWith('#'));
/** What's said instead of a drawing: the words in it that only a listener gets. */
const told = html => html.replace(/<svg[^]*?<\/svg>|<[^>]+>/g, '').trim();
const every = (it, at = '') => typeof it === 'string' ? [[at, it]] : Object.entries(it).flatMap(([k, v]) => every(v, at ? `${at}.${k}` : k));
/** One part of the page, by what it's called there. */
const section = (html, name) => html.match(new RegExp(`<section class="${name}[^"]*">([^]*?)\n</section>`))?.[1] ?? assert.fail(name);

test('page: what it says about privacy is what the policy says', async () => {
  for (const [lang, facts, policy] of [['en', [/when and where you went and what each walk replaced/, /rough area and the names of the few places/, /Only Apple Maps gets your exact location/, /With your OK, Adaption’s AI/, /your phone cuts out the names, addresses and numbers it recognizes/, /log of everything it sends/], [/Only Apple Maps gets your exact location/, /Numbers, addresses, links and names of people, as far as your phone can tell, are cut out first/]], ['es', [/cuándo y dónde fue cada paseo y qué reemplazó/, /la zona aproximada y los nombres de los lugares/, /Solo Apple Maps recibe tu ubicación exacta/, /Con tu permiso, la IA de Adaption/, /tu teléfono quita los nombres, las direcciones y los números que reconoce/, /anota todo lo que envía/], [/Solo Apple Maps recibe tu ubicación exacta/, /Antes se quitan los números, las direcciones, los enlaces y los nombres de personas, hasta donde tu teléfono los reconoce/]]]) { for (const is of facts) assert.match(COPY[lang].privacy.text, is); const { html } = await get({}, lang, '/privacy'); for (const is of policy) assert.match(html, is); const part = section(made(lang).html, 'private'); assert.ok(part.includes(`<a class="more" href="/privacy">${COPY[lang].privacy.link}</a>`)); }
});
test('page: the address itself answers in both languages, what is painted on it can be heard, and nothing runs or comes from anywhere else', async () => {
  for (const lang of LANGS) {
    const { status, headers, html } = await get({ CLOUD_BETA: {} }, lang); assert.equal(status, 200); assert.ok(html.includes(`<html lang="${lang}">`)); assert.equal(told(html.match(/<h1>([^]*?)<\/h1>/)[1]), poster(lang)); assert.equal(poster(lang).replaceAll(',', '').toLocaleUpperCase('es'), painted()[lang].stripes.join(' '));
    assert.match(headers.get('content-security-policy'), /^default-src 'none'; style-src 'sha256-[\w+/]{43}='; base-uri 'none'; form-action 'self'; frame-ancestors 'none'$/); assert.ok(!/<script|<img|<video|<link|<iframe|@import|@font-face|url\(|https?:|\/\/| on\w+=|\sstyle=|data:/.test(html.replace(preview('home', lang), '')) && html.includes(preview('home', lang)));
    // A drawn word or number is there to be heard too, and whatever leads to another part of the page finds it there.
    const drawn = [...html.matchAll(/(<b>[^<]+<\/b>)?<i inert>[^]*?<\/i>(<b>[^<]+<\/b>)?/g)]; assert.ok(drawn.length > 10); for (const [all, before, after] of drawn) assert.ok(before ?? after, all.slice(0, 120)); const leads = [...html.matchAll(/<a [^>]*href="#([^"]*)"/g)].map(m => m[1]); assert.ok(leads.includes('found')); for (const id of new Set(leads)) assert.ok(id && html.includes(`id="${id}"`), `#${id}`);
  }
});

// MARK: The boards

test('board: whatever somebody asks for, three different things come up, none farther than they said, and home is when it says', () => {
  const walks = new Map(); for (const c of CARDS) { const [h, m] = c.leave.split(':').map(Number), [bh, bm] = back(c).split(':').map(Number); assert.equal(bh * 60 + bm - h * 60 - m, 2 * c.minutes + c.stay, `${c.place} from ${c.leave}`); assert.ok(c.stay >= 10); const key = `${c.place} ${c.way}`; assert.equal(walks.get(key) ?? c.minutes, c.minutes, `${key} is always as far`); walks.set(key, c.minutes); }
  // The app counts on 75 meters a minute on foot, 155 running and 250 by bike, and a minute is a whole one.
  const pace = read('ios/SweetWalkKit/Sources/SweetWalkCore/Way.swift').match(/case \.foot: (\d+); case \.run: (\d+); case \.bike: (\d+)/).slice(1).map(Number); for (const [key, minutes] of walks) for (const [way, by] of [['RUN', pace[1]], ['BIKE', pace[2]]]) { const there = walks.get(key.replace(/\w+$/, 'WALK')); if (key.endsWith(way) && there) assert.ok(Math.abs(there * pace[0] / by - minutes) <= 1.1, `${key}: ${minutes} for ${there} on foot`); }
  // Every place here is made up, and the page says so beside them.
  assert.deepEqual([...new Set(CARDS.map(c => c.place))].sort(), ['Corner Market', 'Crumb & Sons', 'Heron Park', 'Kite Hill', 'Lucky Fold', 'Second Chapter', 'Side B', 'Slow Pour', 'The Cellar', 'The Kettle', 'Two Scoops']); assert.match(COPY.en.three.text, /made up/); assert.match(COPY.es.three.text, /inventados/);
  const seen = new Set(), goes = (c, how) => how === 'any' ? c.way !== 'RUN' : c.way === how; for (const how of WAYS) for (const mood of MOODS) for (let most = LEAST; most <= MOST; most++) {
    const { up, far } = ASKED[(WAYS.indexOf(how) * MOODS.length + MOODS.indexOf(mood)) * FROM.length + FROM.findLastIndex(from => from <= most)], some = up.map(i => CARDS[i]), name = `${how}, ${mood}, ${most}`; up.forEach(i => seen.add(i)); assert.equal(some.length, 3, name); assert.ok(some.every(c => c.minutes <= most && goes(c, how)), `${name}: nobody is made to run who hasn't said so`); for (const of of [c => c.what, c => c.place, c => THINGS[c.what].color]) assert.equal(new Set(some.map(of)).size, 3, `${name}: ${some.map(of)}`);
    // The first is what they're in the mood for. When there's nothing like that so near, the page says so, and never when there is.
    if (mood !== 'new') { const near = CARDS.some(c => c.what === mood && goes(c, how) && c.minutes <= most); assert.equal(far, !near, name); assert.deepEqual(some.map(c => c.what === mood), [near, false, false], name); } else assert.equal(far, false);
    if (how === 'any') assert.ok(some.every(c => c.way === 'WALK' || !CARDS.some(o => o.way === 'WALK' && o.what === c.what && o.place === c.place && o.minutes <= most)), `${name}: nobody is sent by bike who can walk`);
  }
  assert.equal(seen.size, CARDS.length, 'and none is there that never comes up'); assert.ok(FIRST >= LEAST && FIRST <= MOST && FROM[0] === LEAST && FROM.at(-1) <= MOST);
  // Moving the minutes changes something, and so does another mood or another way.
  for (const mood of MOODS) { assert.ok(new Set(FROM.map(from => `${suggested(mood, from)}`)).size >= 4, mood); for (const how of WAYS) assert.ok(new Set(FROM.map(from => `${suggested(mood, from, how)}`)).size >= 2, `${how}, ${mood}`); for (const from of FROM) assert.ok(new Set(WAYS.map(how => `${suggested(mood, from, how)}`)).size >= 3, `${mood}, ${from}`); } for (const from of FROM) assert.equal(new Set(MOODS.map(mood => suggested(mood, from)[0])).size, MOODS.length, `${from}`);
});
test('board: the style shows exactly the three that belong to what was asked, and the walk under them is the first', () => {
  for (const lang of LANGS) {
    const { style, html } = made(lang), blocks = [...style.matchAll(/@container (not \()?((?:style\(--k:\d+\)(?: or )?)+)\)?\{((?:[^{}]*\{[^{}]*\})*)\}/g)].map(([, not, some, rules]) => ({ is: k => some.split(' or ').includes(`style(--k:${k})`) !== Boolean(not), rules: [...rules.matchAll(/([^{}]+)\{([^{}]*)\}/g)].map(m => [m[1], m[2]]) })), base = style.slice(0, style.search(/@container (?:not \()?style\(--k/));
    const first = [...html.matchAll(/<li class="c(\d+) /g)].map(m => m[1]).filter(i => new RegExp(`\\.deck>\\.c${i}[,{]`).test(base)); assert.deepEqual(first.map(Number), suggested(MOODS[0], FIRST), 'before anybody has touched it');
    for (const { k, up, far } of ASKED) {
      const on = blocks.filter(b => b.is(k)).flatMap(b => b.rules), shown = new Set(first.map(i => `.deck>.c${i}`)); let colors = null, bars = null, near = false; const lead = CARDS[up[0]], walk = new Set([`.walk .t0`, `.walk .w${first[0]}`]);
      for (const [sel, does] of on) for (const one of sel.split(',')) { const set = one.startsWith('.deck') ? shown : /^\.walk \./.test(one) ? walk : null; if (set) does === 'display:none' ? set.delete(one) : set.add(one); else if (one === '.near') near = does === 'display:block'; else if (one === '.walk') colors = does; else if (one.startsWith('.bars')) bars = Number(one.match(/n \+ (\d+)/)[1]) - 1; }
      assert.deepEqual([...shown].map(s => Number(s.match(/\d+/)[0])).sort((a, b) => a - b), up, `${k}`); assert.equal(near, far, `${k}`); assert.equal(bars, lead.minutes, `${k}: a bar for every minute`); assert.equal(walk.size, 2, `${k}: ${[...walk]}`); const [t, w] = ['t', 'w'].map(c => [...walk].map(s => s.match(new RegExp(`\\.${c}(\\d+)$`))?.[1]).find(Boolean));
      assert.match(html, new RegExp(`<h3 class=t${t}><b>${THINGS[lead.what][lang]}</b>`)); assert.ok(html.match(new RegExp(`<i class=w${w}>([^<]+)</i>`))[1].startsWith(`${lead.place} `), `${k}`); const { color } = THINGS[lead.what], [ground, paint] = color.startsWith('over-') ? PAIRS[color.slice(5)].toReversed() : PAIRS[color]; assert.ok(colors.startsWith(`--g:${ground};--p:${paint}`) && style.includes(`.${color}{${colors}}`), `${k}: ${colors}`);
    }
    // Every number of minutes the knob can stand at is in the right stretch, with room to either side, because no two browsers agree on what's exactly there.
    const stretches = [...style.match(/@keyframes minutes\{([^]*?\})\}/)[1].matchAll(/([\d.]+)%,([\d.]+)%\{--s:(\d)\}/g)].map(m => m.slice(1).map(Number)); assert.equal(stretches.length, FROM.length); assert.ok(style.includes(`from{--n:${MOST}}to{--n:${LEAST}}`)); for (let n = LEAST; n <= MOST; n++) { const at = (MOST - n) / (MOST - LEAST) * 100, [on] = stretches.filter(([a, b]) => at >= a && at <= b); assert.equal(on[2], FROM.findLastIndex(from => from <= n) + 1, `${n} minutes`); assert.ok((n === MOST || at - on[0] > 0.9) && (n === LEAST || on[1] - at > 0.9), `${n} minutes is too close to the next stretch`); }
    FEW.forEach((n, i) => assert.ok(style.includes(`.state:has(.n${i + 1}:checked){--n:${n};--s:${FROM.findLastIndex(from => from <= n) + 1}}`))); MOODS.slice(1).forEach((_, i) => assert.ok(style.includes(`.state:has(.m${i + 2}:checked){--m:${i + 2}}`))); WAYS.slice(1).forEach((_, i) => assert.ok(style.includes(`.state:has(.y${i + 2}:checked){--w:${(i + 1) * MOODS.length * FROM.length}}`) && style.includes(`.state:has(.y${i + 2}:checked) .by>:nth-child(${i + 2}){display:inline}`))); assert.ok(style.includes(`--k:calc(var(--w) + var(--m)*${FROM.length} + var(--s))`)); assert.equal(new Set(ASKED.map(({ k }) => k)).size, WAYS.length * MOODS.length * FROM.length); ASKED.forEach(({ k }, i) => { const s = i % FROM.length + 1, m = Math.floor(i / FROM.length) % MOODS.length + 1, w = Math.floor(i / FROM.length / MOODS.length); assert.equal(k, w * MOODS.length * FROM.length + m * FROM.length + s, 'the number the style works out is the one it looks for'); assert.ok(k < 256, 'and Chromium finds no larger one'); });
  }
});
test('page: nothing that can be done on it is a step to go back through', () => {
  for (const lang of LANGS) for (const env of [{ CLOUD_BETA: {}, CONTACT: MAIL }, { BETA_URL: BETA }, { STORE_URL: STORE }]) { const { html } = made(lang, env, new Set(FILES)); assert.deepEqual([...new Set([...html.matchAll(/<input [^>]*?type="?(\w+)/g)].map(m => m[1]))].filter(type => type !== 'email').sort(), ['checkbox', 'radio', 'range']); assert.doesNotMatch(html, /:target/); }
});

// MARK: Where it leads

test('it leads to the store once the app is there, to help once somebody can write to us, and always to the privacy policy', async () => {
  for (const lang of LANGS) { const w = WORDS[lang], bare = await get({}, lang); assert.deepEqual(links(bare.html), ['/privacy', '/privacy']); assert.ok(bare.html.includes(w.foot.soon) && !bare.html.includes(w.own.get)); const all = await get({ CONTACT: MAIL, STORE_URL: STORE }, lang); assert.deepEqual(links(all.html), [STORE, '/privacy', STORE, '/support', '/privacy'], 'from the top and from the end'); assert.ok(!all.html.includes(w.foot.soon)); }
  for (const wrong of ['', 'http://apps.apple.com/app/id1', 'https://apps.apple.example/app/id1', 'https://apps.apple.com.example/id1', `${STORE}"><script>`, 'javascript:alert(1)']) assert.deepEqual(links((await get({ STORE_URL: wrong })).html), ['/privacy', '/privacy'], wrong); assert.deepEqual(links((await get({ CONTACT: 'nobody' })).html), ['/privacy', '/privacy']);
  // The help page isn't there without a way to write, so the two have to agree.
  for (const CONTACT of [MAIL, `Jo Madeup <${MAIL}>`, 'nobody', undefined]) assert.equal((await get({ CONTACT }, 'en', '/support')).status === 200, links((await get({ CONTACT })).html).includes('/support'), `${CONTACT}`);
});
test('it asks for an address while there is a list, leads to the beta at Apple once there is an invitation, and to the store before either', async () => {
  const list = { CLOUD_BETA: {} }; for (const lang of LANGS) {
    const w = WORDS[lang], form = await get(list, lang); assert.deepEqual(form.html.match(/<form [^>]*>/g), [`<form method="post" action="${HOMES[lang]}">`]); assert.deepEqual(form.html.match(/<input id="mail"[^>]*>/g), ['<input id="mail" name="mail" type="email" autocomplete="email" maxlength="254" required>']); assert.ok(form.html.includes(`<button>${w.beta.button}</button><p>${w.beta.promise}</p>`) && form.html.includes(`<label for="mail">${w.beta.mail}</label>`)); assert.deepEqual(links(form.html), ['/privacy', '/privacy']);
    // The minutes are for whoever plays with them, and never go along.
    const [, sent] = form.html.match(/<form [^>]*>([^]*?)<\/form>/); assert.deepEqual(sent.match(/name="\w+"/g), ['name="mail"']);
    // The form may only go to our own address, and only a page with one says anywhere that it was open. That's how an older browser shows that the form is ours.
    assert.match(form.headers.get('content-security-policy'), /; form-action 'self'; /); assert.equal(form.headers.get('referrer-policy'), 'same-origin'); assert.equal((await get({}, lang)).headers.get('referrer-policy'), 'no-referrer');
    const beta = await get({ ...list, BETA_URL: BETA }, lang); assert.deepEqual(links(beta.html), [BETA, '/privacy', BETA, '/privacy']); assert.ok(!beta.html.includes('<form') && beta.html.includes(`>${w.own.join}</a><p>${w.own.opens}</p>`)); assert.match(beta.headers.get('content-security-policy'), /form-action 'none'/);
    const store = await get({ ...list, BETA_URL: BETA, STORE_URL: STORE }, lang); assert.deepEqual(links(store.html), [STORE, '/privacy', STORE, '/privacy']); assert.ok(!store.html.includes('<form') && !store.html.includes(w.own.join));
  }
  for (const wrong of ['', 'https://testflight.apple.com/', 'http://testflight.apple.com/join/AbCd1234', 'https://testflight.apple.example/join/AbCd1234', 'https://testflight.apple.com/join/', `${BETA}/more`, `${BETA}?x=1`, `${BETA}"><script>`, 'javascript:alert(1)']) { const { html } = await get({ ...list, BETA_URL: wrong }); assert.deepEqual(links(html), ['/privacy', '/privacy'], wrong); assert.ok(html.includes('<form')); assert.equal(asks({ ...list, BETA_URL: wrong }), true); }
});
test('it is the only page that a search engine may show', async () => {
  for (const path of Object.values(HOMES)) assert.equal((await get({}, 'en', path)).headers.get('x-robots-tag'), null, path); for (const path of ['/privacy', '/support', '/friend']) assert.equal((await get({ CONTACT: MAIL, CLOUD_FRIENDS: {} }, 'en', path)).headers.get('x-robots-tag'), 'noindex', path);
});
test('every sign can be read: its two colors are far enough apart', () => {
  const light = hex => { const [r, g, b] = [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255).map(v => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4); return 0.2126 * r + 0.7152 * g + 0.0722 * b; };
  for (const [name, pair] of Object.entries(PAIRS)) { const [a, b] = pair.map(light).sort((x, y) => y - x); assert.ok((a + 0.05) / (b + 0.05) >= 4.5, `${name}: ${((a + 0.05) / (b + 0.05)).toFixed(1)}`); }
});
