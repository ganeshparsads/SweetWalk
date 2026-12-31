// Our privacy policy: that everybody can read it, that the page does nothing else, and that what it says is so. Whoever keeps something longer, asks somebody new or gives a button another name has to change it, and the date with it. Whoever our code can ask anything is in it by name.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync } from 'node:fs';
import test from 'node:test';
import { MOST } from '../agent/coach.mjs';
import { COPY } from '../edge/copy.mjs';
import { KEEPS as WISHES, createWisher } from '../agent/wish.mjs';
import { LASTS as BOXES, meant } from '../edge/friends.mjs';
import { WORDS as FRONT } from '../edge/front.mjs';
import { Beta, Boxes, Runner, Tallies } from '../edge/inside.mjs';
import { STYLE, THEIRS, WORDS } from '../edge/privacy.mjs';
import front from '../edge/worker.mjs';
import { STAYS } from '../gate/journal.mjs';
import { KEPT } from '../server/book.mjs';
import { KEPT as CALLED, TOLD } from '../server/calls.mjs';
import { LASTS as COACH, LIMITS } from '../server/coach.mjs';
import { GOOD } from '../server/codes.mjs';
import { createCounter } from '../server/counter.mjs';
import { createDesk } from '../server/desk.mjs';
import { createDisk } from '../server/disk.mjs';
import { LASTS as IDLE } from '../server/people.mjs';
import { LASTS as CARDS, createShelf } from '../server/shelf.mjs';
import { LASTS as YES } from '../server/yes.mjs';

const DAY = 864e5, read = name => readFileSync(new URL(`../${name}`, import.meta.url), 'utf8'), LANGS = Object.keys(WORDS), all = lang => JSON.stringify(WORDS[lang]), list = (lang, n) => WORDS[lang].parts[n][1];
const env = more => ({ KNOCKS: { limit: async () => ({ success: true }) }, ...more }), get = (more = {}, { method = 'GET', url = 'https://detour.example/privacy', ...headers } = {}) => front.fetch(new Request(url, { method, headers }), env(more));

test('everybody can read it, whether there are friends or not, and the page does nothing else', async () => {
  for (const more of [{}, { CLOUD_FRIENDS: {} }, { AT: 'cloud' }]) for (const lang of LANGS) {
    const r = await get(more, { 'accept-language': lang }), html = await r.text(); assert.equal(r.status, 200); assert.equal(r.headers.get('content-type'), 'text/html; charset=utf-8'); assert.ok(html.includes(`<html lang="${lang}">`) && html.includes(`<h1>${WORDS[lang].title}</h1>`) && html.includes(WORDS[lang].since));
    assert.match(r.headers.get('content-security-policy'), /^default-src 'none'; style-src 'sha256-[\w+/]{43}='; base-uri 'none'; form-action 'none'; frame-ancestors 'none'$/); assert.deepEqual(['referrer-policy', 'x-content-type-options', 'cache-control', 'cross-origin-opener-policy', 'set-cookie'].map(h => r.headers.get(h)), ['no-referrer', 'nosniff', 'no-store', 'same-origin', null]);
    for (const word of ['<script', 'src=', 'url(', '@import', '<link', '<img', '<form', '<input', '<iframe', '<noscript', 'undefined', 'object Object', '*', '%']) assert.ok(!html.replace(/<style>[^]*<\/style>/, '').includes(word), `${word} is on the page`); assert.doesNotMatch(html, /\son\w+\s*=/); assert.equal(html.match(/<style>/g).length, 1);
    // The ways out are the others' own policies and a letter to us.
    assert.deepEqual([...html.matchAll(/href="([^"]*)"/g)].map(([, to]) => to), Object.values(THEIRS)); for (const to of Object.values(THEIRS)) { const { protocol, search, hash, username } = new URL(to); assert.deepEqual([protocol, search, hash, username], ['https:', '', '', '']); }
  }
  // Somebody who only asks whether it's there hears so. Everything else gets what nonsense gets.
  const asked = await get({}, { method: 'HEAD' }); assert.equal(asked.status, 200); assert.equal(await asked.text(), ''); for (const how of [{ method: 'POST' }, { url: 'http://detour.example/privacy' }, { url: 'https://detour.example/privacy/more' }, { url: 'https://detour.example/Privacy' }]) assert.equal((await get({}, how)).status, 404, JSON.stringify(how)); assert.equal((await get({ KNOCKS: { limit: async () => ({ success: false }) } })).status, 404, 'a flood gets nothing');
});
test('it is in the language somebody reads, and nothing they send gets on it', async () => {
  for (const [asks, lang] of [['es-MX,es;q=0.9', 'es'], ['en-US,en;q=0.9', 'en'], ['de"><script>alert(1)</script>', 'en'], ['', 'en']]) { const html = await (await get({}, { 'accept-language': asks, url: 'https://detour.example/privacy?x=<b>alert(1)</b>' })).text(); assert.ok(html.includes(`<html lang="${lang}">`)); assert.ok(!html.includes('alert(1)')); }
});
test('it says where to write to us, and only an address ever gets there', async () => {
  const mail = 'hello@sweetwalk.example'; for (const lang of LANGS) {
    const page = async CONTACT => (await get({ CONTACT }, { 'accept-language': lang })).text(); for (const right of [mail, ` ${mail}\n`]) assert.ok((await page(right)).includes(`<a href="mailto:${mail}">${mail}</a>`));
    for (const wrong of [undefined, '', 'madeup', 'hello@', 'hello@madeup', `${mail}?cc=a@b.example`, `"><script>alert(1)</script>${mail}`, `${mail}, ${mail}`, 'https://sweetwalk.example']) { const html = await page(wrong); assert.ok(html.includes('App Store, ') && !html.includes('mailto:'), `${wrong}`); if (wrong) assert.ok(!html.includes(wrong)); }
  }
  // With a name in front it also says who's behind it, which is somebody's name or a company's, and never anything a browser would do something with.
  for (const lang of LANGS) {
    const { who } = WORDS[lang].parts[8][1], page = async CONTACT => (await get({ CONTACT }, { 'accept-language': lang })).text();
    for (const name of ['Jo Madeup', 'Sweet Walk, Inc.', "Zoë O'Madeup-Ñandú", 'The four of us']) { const html = await page(`${name} <${mail}>`); assert.ok(html.includes(`<p>${who.replace('%', name)}</p>`), name); assert.ok(html.includes(`<a href="mailto:${mail}">${mail}</a>`)); }
    for (const wrong of [mail, `<${mail}>`, `<b>Jo</b> <${mail}>`, `Jo & Sam <${mail}>`, `Jo "Madeup" <${mail}>`, `Jo <madeup>`, `Jo <${mail}> <${mail}>`, `Jo\nMadeup <${mail}>`, `${'a'.repeat(81)} <${mail}>`]) { const html = await page(wrong); assert.ok(!html.includes(who.replace('%', '').trim()), wrong); assert.equal(html.includes('mailto:'), wrong === mail, wrong); }
  }
  // The app goes by the very same rule, and nobody's address is in here.
  const rule = /const MAIL = \/\^(.*)\$\/;/.exec(read('edge/privacy.mjs'))[1]; assert.ok(read('ios/SweetWalk/Services/Outside.swift').includes(`wholeMatch(of: /${rule}/)`), rule); assert.doesNotMatch(read('edge/privacy.mjs').replace(/\/\^.*\$\//, ''), /[\w.+-]+@[\w-]+\.(?!example\b)[a-z]{2,}/i);
});
test('it says that the app comes from the App Store, and TestFlight is only for whoever tries a version early', () => {
  for (const lang of LANGS) { const [title, text] = WORDS[lang].parts[5]; assert.match(text, /^[^.]*App Store[^.]*\./, title); assert.equal(all(lang).match(/TestFlight/g).length, 1, 'and nobody is sent there'); assert.match(text, lang === 'en' ? /If you try a version early, through Apple's TestFlight/ : /Si pruebas una versión antes de tiempo, por TestFlight/); }
});
test('site: whoever asks for the beta reads there what becomes of their address, from the page they type it on', () => {
  const [en, es] = [WORDS.en, WORDS.es].map(w => ({ where: w.parts[5][1], stays: w.parts[6][1].at(-1), gone: w.parts[7][1].at(-1) })); assert.match(en.where, /On our website you can ask for an invitation to the beta[^]*we keep the email address you type there, and the day, and we use it for that one invitation and nothing else\. We see it, and so does Apple when we invite you\.$/); assert.match(es.where, /En nuestro sitio web puedes pedir una invitación a la beta[^]*guardamos el correo electrónico que escribes ahí, y el día, y lo usamos para esa única invitación y para nada más\. Lo vemos nosotros, y también Apple cuando te invitamos\.$/);
  assert.match(en.stays, /^\*Your email address,\*.*until the beta is over, or until you ask us to take it off the list\.$/); assert.match(es.stays, /^\*Tu correo electrónico,\*.*hasta que termine la beta, o hasta que nos pidas quitarlo de la lista\.$/); assert.match(en.gone, /^\*The list for the beta\*.*we take it off\.$/); assert.match(es.gone, /^\*La lista para la beta\*.*lo quitamos\.$/);
  // The page with the form says the same in one sentence, and leads here.
  assert.equal(FRONT.en.beta.promise, 'We’ll send one invitation to the beta to this address and use it for nothing else.'); assert.equal(FRONT.es.beta.promise, 'Te enviaremos una sola invitación a la beta a esta dirección y no la usaremos para nada más.');
});
test('once alerts go out by email it says who carries them, and not before', async () => {
  const on = { MAIL_TOKEN: 'madeup', ALERT_TO: 'hello@sweetwalk.example' }; for (const lang of LANGS) {
    const page = async more => (await get(more, { 'accept-language': lang })).text(), links = html => [...html.matchAll(/href="([^"]*)"/g)].map(([, to]) => to), html = await page(on), at = html.indexOf('<b>Gmail</b>'); assert.ok(at > html.indexOf('<b>Square</b>') && at < html.indexOf('<b>Cloudflare</b>'), 'among those our server asks'); assert.deepEqual(links(html), Object.values(THEIRS)); assert.ok(!html.includes(on.ALERT_TO) && !html.includes(on.MAIL_TOKEN));
    // Neither the key alone nor the address alone sends anything.
    for (const off of [{}, { MAIL_TOKEN: 'madeup' }, { ALERT_TO: on.ALERT_TO }, { ...on, MAIL_TOKEN: ' ' }, { ...on, ALERT_TO: '\n' }]) assert.doesNotMatch(await page(off), /Gmail/);
  }
});
test('it says how long as the code has it', () => {
  const said = { 1: ['a day', 'un día'], 7: ['a week', 'una semana'], 8: ['eight days', 'ocho días'] }, minutes = { 10: ['ten minutes', 'diez minutos'] }, line = (n, what, ...is) => LANGS.forEach((lang, i) => { const one = list(lang, 6)[n]; for (const w of is) assert.ok(one.includes(Array.isArray(w) ? w[i] : `${w} ${['days', 'días'][i]}`), `${what}: ${one}`); });
  line(0, 'an order', said[KEPT / DAY] ?? ['?', '?']); line(1, 'what was stopped', STAYS / DAY); line(2, 'a yes', [`${YES / 36e5} hours`, `${YES / 36e5} horas`]); line(3, 'whose a device is', IDLE); line(4, 'boxes', BOXES.friends, BOXES.link); line(5, 'phones on a bell', BOXES.friends, BOXES.coach); const { places, ...own } = CARDS; line(6, "places' own words", said[Math.max(...Object.values(own))] ?? ['?', '?']); line(6, 'which ones have closed', places); line(7, 'wishes', WISHES); line(8, 'what a coach knows', LIMITS.nudges, COACH); assert.equal(MOST.back, 365, 'a year'); line(11, 'a code', minutes[GOOD / 6e4] ?? ['?', '?'], said[1]); line(12, 'a call', said[CALLED / DAY] ?? ['?', '?'], { 1: ['a minute', 'un minuto'] }[TOLD / 6e4] ?? ['?', '?'], said[1]);
  const { when } = JSON.parse(read('.swytchcode/integrations/policies.json')).policies.find(p => p.id === 'r4-cards-few-places'); LANGS.forEach((lang, i) => assert.ok(list(lang, 2)[4].includes({ 8: ['up to eight places', 'hasta ocho lugares'] }[when.value]?.[i] ?? '?')));
});
// One table has it all: what it is, what Apple calls it, whether it's tied to somebody, what for and who gets it (docs/store.md). What the app tells Apple, what the policy says and what the server writes down are each held to that.
const table = (after, page = read('docs/store.md')) => { const at = page.indexOf(after); assert.ok(at >= 0, after); return page.slice(at).split('\n\n').find(p => p.startsWith('| ')).split('\n').slice(2).map(l => l.split('|').slice(1, -1).map(c => c.trim())); };
const DATA = table('**Nothing is used to track anybody.**').map(([what, apple, linked, use, gets, says]) => ({ what, apple, linked: linked === 'Yes', use: use.split(', '), gets: gets === 'Nobody' ? [] : gets.split(', '), says: says.split('; ') })), LEFT = table("This isn't on the list").map(([what, why, says]) => ({ what, why, says }));
const bold = line => line.match(/^\*([^*]+?)[:,]?\*/)[1];
test('what the app tells Apple it collects is what stays with us', () => {
  const says = read('ios/SweetWalk/PrivacyInfo.xcprivacy').replace(/\s+/g, ' '), called = s => s.replace(/ /g, ''), all = [...says.matchAll(/<dict> <key>NSPrivacyCollectedDataType<\/key> <string>NSPrivacyCollectedDataType(\w+)<\/string> <key>NSPrivacyCollectedDataTypeLinked<\/key> <(true|false)\/> <key>NSPrivacyCollectedDataTypeTracking<\/key> <(true|false)\/> <key>NSPrivacyCollectedDataTypePurposes<\/key> <array>(.*?)<\/array> <\/dict>/g)].map(([, name, linked, tracks, use]) => [name, { linked: linked === 'true', tracks: tracks === 'true', use: [...use.matchAll(/Purpose(\w+)</g)].map(m => m[1]).sort() }]);
  assert.equal(new Set(all.map(([name]) => name)).size, says.match(/<key>NSPrivacyCollectedDataType<\/key>/g).length, 'each is in there once'); const names = [...new Set(DATA.map(d => d.apple))];
  assert.deepEqual(Object.fromEntries(all), Object.fromEntries(names.map(name => { const rows = DATA.filter(d => d.apple === name); return [called(name), { linked: rows.some(d => d.linked), tracks: false, use: [...new Set(rows.flatMap(d => d.use.map(called)))].sort() }]; })));
  assert.match(says, /<key>NSPrivacyTracking<\/key> <false\/> <key>NSPrivacyTrackingDomains<\/key> <array\/>/);
});
// Finished walks go from the phone into Apple Health and nowhere else. So the policy has them under what stays there, and Apple is told that no health data is collected.
test('what goes into Apple Health stays on the phone, and everything we publish says so', () => {
  const [en, es] = LANGS.map(lang => list(lang, 1)); assert.match(en, /If you put your walks in Apple Health, .* The app keeps none of it, and we never hear of it\./); assert.match(es, /Si pones tus paseos en Salud, .* La app no guarda nada de eso, y a nosotros nunca nos llega\./);
  for (const lang of LANGS) for (const n of [2, 3, 6]) for (const line of list(lang, n)) assert.doesNotMatch(line, /Apple Health|\bSalud\b/, 'nobody hears of it, so it is on no list of who does');
  const row = LEFT.filter(l => /Apple Health/.test(l.what)); assert.equal(row.length, 1); assert.match(row[0].why, /none of it gets to our server, to the model or to friends/); assert.match(row[0].why, /the answer for Health is no/); assert.ok(!DATA.some(d => /health/i.test(d.what + d.apple))); assert.doesNotMatch(read('ios/SweetWalk/PrivacyInfo.xcprivacy'), /Health/);
  // The one thing called Fitness is what somebody's coach knows, and nothing measured is in that.
  assert.deepEqual(DATA.filter(d => d.apple === 'Fitness').map(d => d.says).flat(), ['What your coach knows']); assert.doesNotMatch(read('ios/SweetWalkKit/Sources/SweetWalkCore/Coach.swift'), /Walked|Figure|Measure|calorie|\bsteps\b/i);
});
test('the table for Apple, and our policy, know of the same things that stay, and of the same people who get them', () => {
  const stays = list('en', 6).map(bold), known = [...DATA.flatMap(d => d.says), ...LEFT.map(l => l.says).filter(Boolean)]; assert.deepEqual([...new Set(known)].sort(), [...stays].sort(), 'every line under "How long it stays" is in there, and nothing else is'); for (const { what, why } of LEFT) assert.ok(why.length > 10, what);
  // Whoever gets something is one of those our server passes things on to, and all of those get something. The websites it reads only see that it's there.
  const passes = list('en', 3).map(bold).filter(who => !who.startsWith('The places')); for (const { what, gets } of DATA) for (const who of gets) assert.ok(passes.some(p => p.startsWith(who)), `${what}: ${who}`); for (const who of passes.filter(p => p !== 'Cloudflare')) assert.ok(DATA.some(d => d.gets.some(g => who.startsWith(g))), `nobody says what ${who} gets`);
});
/** Every table that our server writes into, and what of Apple's list is in it. A sentence stands for one with nothing about anybody, or with nothing that the app has asked for. */
const TABLES = {
  entries: ['Purchase History', 'Coarse Location'], calls: ['Purchase History', 'Name'], yeses: ['Purchase History', 'Coarse Location'], permits: ['Purchase History'], sales: ['Purchase History'], attempts: ['Other Data Types'], lately: ['Other Data Types'], people: ['User ID', 'Device ID'], coached: ['Fitness', 'Device ID'], strolls: ['Fitness'], nudges: ['Fitness'], bells: ['Device ID'], wakes: ['Device ID'], wishes: ['Search History'], guests: ['Other Data Types'], tallies: ['Product Interaction'],
  beta: 'the email address that somebody has typed on our website, and never in the app', answered: 'scrambled, who wrote to our address, for a month', boxes: 'sealed letters', counts: 'how many boxes there are', woken: 'how many phones were woken for the coach on a day', pass: "our own pass for Apple's bells", makers: "Apple's, Google's and Facebook's public keys", codes: 'a scrambled code, for ten minutes', mailed: 'scrambled, whom an email went to and when, for a day', came: 'how many signed in today', gone: 'where the log begins', emails: 'which alerts went out', quiet: 'a scrambled number that asked not to be called again, and it is ours for now', mailing: 'how sending them went', unsent: 'why the last one did not go, in one of our own words', used_calls: 'how many calls went to Swytchcode', month_calls: 'the same for a month, and what they were for', salts: "what makes a day's prints", shelf: 'what places say', counter: 'what restaurants sell', silent: 'who did not answer us', used: 'random bytes of a letter', made: 'which container runs', spent: 'what the model cost', kept: 'what a page says',
};
/** A column with one of these names says who it was. */
const NAMES = ['purse', 'person', 'who', 'phone'];
test('it only says that something is tied to nobody where our server really cannot tell whose it is', async () => {
  const disks = [], disk = () => { const d = createDisk(); disks.push(d); return { ...d, getAlarm: async () => null, setAlarm: async () => {} }; }, keys = { ANSWERS_KEY: 'A'.repeat(43), RUNNER_KEY: 'B'.repeat(43), OWNER_KEY: 'C'.repeat(43) }, one = disk(), ctx = storage => ({ storage, container: { running: false } });
  try {
    new Runner(ctx(one), keys); createDesk({ storage: one, key: keys.RUNNER_KEY, counter: createCounter({ storage: one }), accounts: { secret: keys.OWNER_KEY, send: async () => { throw new Error('nobody is asked'); }, mail: async () => { throw new Error('nobody is written to'); } } }); createShelf({ storage: one }); const wisher = createWisher({ storage: one, say: async () => '{"places":["bakery"],"food":["dumplings"]}' }); const asks = { v: 1, do: 'wish', wish: 'dumplings', for: 'eat' }; assert.ok((await wisher.ask(asks)).food.length, 'and it is kept');
    new Boxes(ctx(disk()), keys); new Tallies(ctx(disk()), keys); new Beta(ctx(disk()), keys);
    const made = Object.fromEntries(disks.flatMap(d => d.db.prepare("SELECT name FROM sqlite_master WHERE type = 'table'").all().map(({ name }) => [name, d.db.prepare(`PRAGMA table_info(${name})`).all().map(c => c.name)])));
    // Some only make themselves when somebody needs them, so the code is asked for those as well. `fresh` is one that's on its way to another name.
    const written = ['agent', 'edge', 'gate', 'server'].flatMap(at => readdirSync(new URL(`../${at}`, import.meta.url)).filter(f => f.endsWith('.mjs')).flatMap(f => [...read(`${at}/${f}`).matchAll(/CREATE TABLE (?:IF NOT EXISTS )?(?!IF\b)(\w+) /g)].map(m => m[1]))).filter(name => name !== 'fresh');
    assert.deepEqual([...new Set([...Object.keys(made), ...written])].sort(), Object.keys(TABLES).sort(), 'whoever adds a table says here what is in it');
    // Five have such a column and still can't tell. Who asked not to be called again is the phone at the other end, scrambled, and nothing says who had it called. A practice walk has a print of the phone, made with a salt that's gone a day later. A bell has what Apple calls the phone, and nothing beside it, and so has the one that wakes it for the coach. A code has a print of the phone that's made for that alone and is nowhere else, and it's gone after ten minutes.
    const says = name => (made[name] ?? []).filter(c => NAMES.includes(c)), CANT = { guests: ['phone'], bells: ['phone'], wakes: ['phone'], codes: ['phone'], quiet: ['phone'] }; for (const [name, only] of Object.entries(CANT)) assert.deepEqual(says(name), only);
    const tied = Object.keys(TABLES).filter(name => says(name).length && !CANT[name]); assert.deepEqual(tied.sort(), ['attempts', 'calls', 'coached', 'entries', 'lately', 'nudges', 'people', 'permits', 'strolls', 'yeses']);
    for (const name of Object.keys(TABLES).filter(name => Array.isArray(TABLES[name]))) for (const apple of TABLES[name]) assert.ok(DATA.some(d => d.apple === apple && (!tied.includes(name) || d.linked)), `${name}: ${apple}`);
    for (const { what, apple, linked } of DATA) if (!DATA.some(d => d.apple === apple && d.linked !== linked)) assert.equal(tied.some(name => TABLES[name].includes?.(apple)), linked, what);
    // Nor can either of them hear it. Whoever says who they are beside a wish or a bell gets nothing.
    assert.deepEqual(made.wishes, ['wish', 'said', 'until']); assert.equal(await wisher.ask({ ...asks, purse: 'somebody' }), null); const hangs = { v: 1, do: 'bell', box: Buffer.alloc(16, 1).toString('base64url'), word: Buffer.alloc(32, 1).toString('base64url'), phone: Buffer.alloc(32, 1).toString('base64url'), apple: 'live', days: BOXES.friends }; assert.ok(meant(hangs)); assert.equal(meant({ ...hangs, purse: 'somebody' }), null); const sleeps = { ...hangs, half: 33, days: BOXES.coach }; assert.ok(meant(sleeps)); assert.equal(meant({ ...sleeps, purse: 'somebody' }), null);
  } finally { for (const d of disks) d.close(); }
});
test('who reads what somebody typed is named, the model and whose computers it runs on, and nothing is typed for it before a yes', () => {
  // The three lines about it: help with choosing, a trick of their own, and who our server asks.
  for (const lang of LANGS) { const told = [...list(lang, 2), ...list(lang, 3)].filter(line => line.includes('Adaption')); assert.equal(told.length, 3); for (const line of told) assert.ok(line.includes('DeepSeek'), line); }
  const core = read('ios/SweetWalkKit/Sources/SweetWalkCore/Practice.swift'), screen = read('ios/SweetWalk/Screens/PracticeScreens.swift'); for (const name of ['whoReadsIt', 'needsAYes']) assert.match(core, new RegExp(`public var ${name}: String \\{ say\\("[^"]*DeepSeek, a large model at Adaption`), name);
  // A board of setup asks. Who it is and what it gets is what the yes there is a yes to, so that stays word for word, and the page about the app has the same. The no is right under the yes, and starting out is neither.
  const asked = 'DeepSeek, an AI that Adaption runs, can help choose your walks. It gets what you pick and type, the kinds of places you\'ve been to lately, and roughly how far each option is. We never add your name, address or location.';
  const who = read('ios/SweetWalk/Screens/WhatItGets.swift'); assert.ok(who.includes(`struct WhoPicks: View {\n    var body: some View { Text(say("${asked}")).sentence() }\n}`)); const setup = read('ios/SweetWalk/Screens/Welcome.swift'); assert.match(setup, /var better: some View \{\n[^\n]*\n\s*VStack[^\n]*\n\s*WhoPicks\(\)\n/); assert.match(setup, /Button\(say\("Yes, help me choose"\)\) \{ model\.getHelp\(true\); next\(\) \}[^\n]*\n\s*Button\(say\("No, my \\\(model\.words\.device\) can choose"\)\) \{ model\.getHelp\(false\); next\(\) \}/); assert.ok(setup.includes('Button(say("Start my first walk"), action: start)')); assert.match(setup, /private func start\(\) \{\n\s*guard model\.tells != nil else \{ return model\.welcome\(\) \}\n\s*isAsked = true; Task \{ await model\.askToRemind\(\); isAsked = false; model\.welcome\(\) \}\n\s*\}/);
  // Whoever was past setup before that has the same sentence on the start board, right above the yes. No other button in the app is a yes to it, so there are two.
  assert.match(who, /if model\.asksOnce \{\n[^\n]*\n\s*WhoPicks\(\)\n[^\n]*\n\s*Button\(say\("Let DeepSeek pick"\)\) \{ withAnimation\(\.quick\) \{ model\.getHelp\(true\) \} \}/); const screens = readdirSync(new URL('../ios/SweetWalk/Screens/', import.meta.url)).map(f => read(`ios/SweetWalk/Screens/${f}`)).join('\n'); assert.equal(screens.match(/getHelp\(true\)/g).length, 2); assert.equal(screens.match(/\bAskedOnce\(model: model\)/g).length, 1);
  for (const [lang, says] of [['en', 'An AI does it: DeepSeek, run by Adaption.'], ['es', 'Lo hace una IA: DeepSeek, a cargo de Adaption.']]) assert.equal(list(lang, 2).filter(line => line.includes(says)).length, 1, says);
  // The only field for it is on a part of the board that isn't there without the yes.
  assert.equal(screen.match(/PillField\(/g).length, 1); assert.match(screen, /if practice\.mayWrite \{ writing \} else \{/); assert.equal(screen.match(/\bwriting\b/g).length, 2); assert.match(screen, /var writing: some View \{\n(?:(?!\n    \}).)*PillField\(/s);
});
test('both languages say the same, as far as a computer can tell', () => {
  const [en, es] = LANGS.map(lang => WORDS[lang]), shape = w => w.parts.map(([, text]) => Array.isArray(text) ? text.map(t => t.startsWith('*')) : typeof text === 'string' ? 'text' : Object.keys(text)), numbers = w => w.parts.map(([, text]) => [text].flat().map(t => JSON.stringify(t).match(/\d+/g) ?? []));
  assert.deepEqual(LANGS, ['en', 'es']); assert.deepEqual(shape(en), shape(es)); assert.deepEqual(numbers(en), numbers(es)); const day = (lang, w) => new Intl.DateTimeFormat(lang, { dateStyle: 'long', timeZone: 'UTC' }).format(new Date(`${w} UTC`)), since = en.since.replace('Since ', '');
  assert.equal(day('en-US', since), since, 'a day that exists'); assert.equal(es.since, `Desde el ${day('es', since)}`);
});
test('what somebody has to tap is called that in the app', () => {
  const app = ['Screens/KnowsPages.swift', 'Screens/CoachPages.swift', 'Screens/YouPages.swift', 'Screens/SettingsPage.swift', 'Screens/WalkedPages.swift', 'Screens/Around.swift', 'Screens/HelperPages.swift', 'Screens/RootView.swift', 'Screens/SignScreen.swift', 'Screens/Welcome.swift', 'Screens/LimitsPage.swift', 'Screens/AccountPages.swift', 'Services/AppleSignIn.swift'].map(f => read(`ios/SweetWalk/${f}`)).join('\n') + read('ios/SweetWalkKit/Sources/SweetWalkCore/Way.swift'), spanish = read('ios/SweetWalkKit/Sources/SweetWalkCore/Spanish.swift'), [en, es] = LANGS.map(lang => [...all(lang).matchAll(/“([^”]+)”/g)].map(m => m[1])); assert.ok(en.length > 4); assert.equal(en.length, es.length);
  // One of them is on a page of iOS's own. The app names it too, on the way to stop a sign-in at Apple.
  const theirs = ['Sign in with Apple']; assert.ok(theirs.every(name => en.includes(name) && read('ios/SweetWalkKit/Sources/SweetWalkCore/Account.swift').includes(`tap your name, then ${name}, then Sweet Walk`) && spanish.includes(`luego ${es[en.indexOf(name)]}, luego Sweet Walk`)));
  en.forEach((name, i) => { if (theirs.includes(name)) return; const key = name.replace('iPhone', '%'); assert.ok(app.includes(`"${key.replace('%', '\\(words.device)')}"`), name); assert.ok(spanish.includes(`"${key}": "${es[i].replace('iPhone', '%1')}"`), es[i]); });
  // Whatever comes right after "Settings" or "Profile" is on the page that opens from there.
  for (const [way, page] of [['“Settings” at the bottom', 'SettingsPage'], ['“Profile” at the bottom', 'YouPages']]) {
    const there = read(`ios/SweetWalk/Screens/${page}.swift`), first = [...all('en').matchAll(new RegExp(`${way}, then “([^”]+)”`, 'g'))].map(m => m[1]); assert.ok(first.length, way); for (const name of first) assert.ok(['RowButton', 'tile'].some(door => there.includes(`${door}(say("${name.replace('iPhone', '\\(words.device)')}")`)), name);
  }
  // The yes to the large model is taken back where it says: that row leads to the page with the switch, and the policy sends nobody anywhere else for it. The tile in the settings asks the same question again.
  assert.match(all('en'), /then “My data”, and turn off “Let DeepSeek pick”/); assert.match(read('ios/SweetWalk/Screens/SettingsPage.swift'), /RowButton\(say\("My data"\)[^\n]*open\(\.privacy\)/); assert.match(read('ios/SweetWalk/Screens/RootView.swift'), /case \.privacy: KnowsPage\(/);
  const knows = read('ios/SweetWalk/Screens/KnowsPages.swift'); assert.match(knows.slice(knows.indexOf('struct KnowsPage:')).split('\n}\n')[0], /if model\.hasRunner, !model\.stall\.isHeldBack \{\n\s*Part\(title: say\("Who picks your walks"\)[^\n]*\{ LetItPick\(model: model\) \}/); const picks = knows.slice(knows.indexOf('struct LetItPick')).split('\n}\n')[0]; assert.match(picks, /set: \{ model\.getHelp\(\$0\) \}\) \{ Text\(say\("Let DeepSeek pick"\)\)/); assert.match(picks, /Button\(say\("What it gets"\)\) \{ pages\.wrappedValue\.append\(\.gets\) \}/);
});
test('nobody changes the words and leaves the date', () => {
  // The day from which the words are as they are, and a print of them.
  const SINCE = { 'December 27, 2026': '08592fa2b27fbcbc', 'December 28, 2026': '31f7b32f9e527148', 'December 29, 2026': 'f9785322c2fd996a', 'December 30, 2026': 'f748e1bb6d9c6cb6' }, day = WORDS.en.since.replace('Since ', ''), print = createHash('sha256').update(JSON.stringify([WORDS, Object.values(THEIRS)])).digest('hex').slice(0, 16);
  assert.equal(SINCE[day], print, `The words of the policy have changed. Put today into both "since" lines and into this test, with ${print}`);
});
test('it can be read by anybody: its two colors are far enough apart', () => {
  const [ground, paint] = /background: (#\w{6}); color: (#\w{6})/.exec(STYLE).slice(1), light = hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255).map(v => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4).reduce((sum, v, i) => sum + v * [0.2126, 0.7152, 0.0722][i], 0);
  assert.ok((light(ground) + 0.05) / (light(paint) + 0.05) >= 4.5);
});

/** Every file of the app and of our server that could ask somebody something. The policy itself only names the others' own policies. */
const POLICY = 'edge/privacy.mjs', SWIFT = ['ios/SweetWalk', 'ios/SweetWalkKnock', 'ios/SweetWalkWidgets', 'ios/Shared', 'ios/SweetWalkKit/Sources'].flatMap(at => readdirSync(new URL(`../${at}`, import.meta.url), { recursive: true }).filter(f => f.endsWith('.swift')).map(f => `${at}/${f}`)), SERVER = ['agent', 'edge', 'gate', 'server'].flatMap(at => readdirSync(new URL(`../${at}`, import.meta.url)).filter(f => f.endsWith('.mjs')).map(f => `${at}/${f}`)).filter(f => f !== POLICY);
/** Who runs each address that anything of ours connects to, by the name the policy gives them. */
const ASKED = { 'maps.apple.com': 'Apple Maps', 'api.weather.gov': 'US weather service', 'data.openstreetmap.us': 'OpenStreetMap US', 'app.ticketmaster.com': 'Ticketmaster', 'overturemaps-us-west-2.s3.us-west-2.amazonaws.com': 'Overture Maps Foundation', 'tiles.openfreemap.org': 'OpenFreeMap', 'api.inaturalist.org': 'iNaturalist', 'en.wikipedia.org': 'Wikipedia', 'api.retellai.com': 'Retell', 'connect.squareup.com': 'Square', 'connect.squareupsandbox.com': 'Square', 'api.prod.adaptionlabs.ai': 'Adaption', 'appleid.apple.com': 'Sign in with Apple', 'accounts.google.com': 'Google', 'www.googleapis.com': 'Google', 'oauth2.googleapis.com': 'Google', 'www.facebook.com': 'Facebook', 'graph.facebook.com': 'Facebook', 'api.push.apple.com': "Apple's notifications", 'api.sandbox.push.apple.com': "Apple's notifications" };
const IN_SPANISH = { 'US weather service': 'servicio meteorológico de EE. UU.', 'Sign in with Apple': 'Iniciar sesión con Apple', "Apple's notifications": 'Las notificaciones de Apple' };
/** Addresses that stand on a page or in a list, or that somebody gets to with a tap. Nothing connects to them. */
const ONLY_SAID = new Set(['schema.org', 'apps.apple.com', 'sweetwalk.app', 'api.w.org', 'resy.com', 'openfreemap.org', 'www.openmaptiles.org', 'www.openstreetmap.org', 'www.inaturalist.org', 'www.toasttab.com', 'parquet.apache.org', 'www.weather.gov', 'www.ticketmaster.com', 'squareup.com', 'overturemaps.org', 'www.apple.com']);
test('everybody that the app or our server can ask is in the policy by name, in both languages', () => {
  const asked = new Set([...SWIFT, ...SERVER].flatMap(f => [...read(f).matchAll(/https:\/\/([a-z\d.-]+\.[a-z]{2,})|\burl\("([a-z.]+\.[a-z]{2,})"/g)].map(m => m[1] ?? m[2])).filter(h => !ONLY_SAID.has(h) && !/\.(?:example|internal|test)$|^(?:example|your)\b|\.your\./.test(h)));
  assert.deepEqual([...asked].filter(h => !ASKED[h]), [], 'somebody new: the policy has to say what they hear'); assert.deepEqual(Object.keys(ASKED).filter(h => !asked.has(h)), [], 'somebody who is gone');
  // Swytchcode and Cloudflare hear something without an address in the code. TestFlight has a part of its own.
  for (const lang of LANGS) { const named = [2, 3].flatMap(n => list(lang, n)).map(line => line.split('*')[1]); for (const who of [...new Set(Object.values(ASKED)), 'Swytchcode', 'Cloudflare']) assert.ok(named.some(n => n.includes((lang === 'es' && IN_SPANISH[who]) || who)), `${who}, in ${lang}`); }
  // The phone asks them, and so does our server, so each of the two lists has them.
  for (const lang of LANGS) for (const who of ['Google', 'Facebook']) for (const n of [2, 3]) assert.ok(list(lang, n).some(line => line.split('*')[1].includes(who)), `${who} hears from the phone and from our server, in ${lang}`);
  assert.doesNotMatch(read(POLICY), /\bfetch\b|\bimport\b|\bprocess\b/, 'the page asks nobody itself');
});
test('the app says how long the helper keeps an order, as the code has it, and nothing says that it forgets', () => {
  const days = { 7: ['seven', 'siete'], 8: ['eight', 'ocho'], 30: ['30', '30'] }, [order, log] = [KEPT / DAY, STAYS / DAY].map(n => days[n] ?? ['?', '?']), said = `It keeps what you order for ${order[0]} days, and what was stopped for ${log[0]}, but never your name.`;
  assert.ok(read('ios/SweetWalk/Screens/HelperPages.swift').includes(`say("${said}")`), said); assert.match(read('ios/SweetWalkKit/Sources/SweetWalkCore/Spanish.swift'), new RegExp(`"${said}": "[^"]*${order[1]} días[^"]* ${log[1]},`));
  for (const f of [...SWIFT, ...SERVER, POLICY]) assert.doesNotMatch(read(f), /forgets every trip|keep no log|nothing is (kept|written down) there/i, f);
});
// A copy of the app that people get talks to a server of ours. So the app may not say that we hear nothing.
test('the app says what we could see, and never that we hear nothing', () => {
  const app = ['KnowsPages', 'HelperPages'].map(page => read(`ios/SweetWalk/Screens/${page}.swift`)).join('\n'); assert.match(app, /answered\.isEmpty \? say\("Nobody was told who you are\."\)/, 'the last line under What went out'); assert.match(app, /Outside\.isShared \? " " \+ say\("We run this one, so we could see that/, 'and under My helper');
  for (const f of [...SWIFT, POLICY, 'edge/front.mjs', 'edge/support.mjs']) assert.doesNotMatch(read(f), /people who made this: nothing|we (hear|get|see|learn) (about )?(nothing|none of (it|this))|(nothing|none of (it|this))( ever)? (comes|goes|gets) to us|we never see (what|where)|\blearns? (stays|never leaves)/i, f);
  for (const f of [POLICY, 'edge/front.mjs', 'edge/support.mjs']) assert.doesNotMatch(read(f), /there's no account|no hay cuentas|with no account/i, f);
  assert.doesNotMatch(JSON.stringify(COPY), /anonym|anónim|nothing leaves|nada sale/i, 'nor does the front page');
});
// The questions and training rows came from other people's texts, and from models that make things up.
