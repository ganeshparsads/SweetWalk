// What an account is for, held to the code: one property says whether a copy may get to know somebody, and what's said about storing is what the policy says.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { WORDS } from '../edge/privacy.mjs';

const read = path => readFileSync(new URL(`../${path}`, import.meta.url), 'utf8'), swift = dir => readdirSync(new URL(`../${dir}`, import.meta.url), { recursive: true }).filter(f => f.endsWith('.swift')).map(f => [f.split('/').at(-1), read(`${dir}/${f}`)]);
/** Every line of code that says it, with the file it's in. Remarks don't count, and neither do sentences. */
const lines = (files, is) => files.flatMap(([f, s]) => s.split('\n').map(l => l.replace(/(^|\s)\/\/.*/, '').replace(/"(?:[^"\\]|\\.)*"/g, '""')).filter(l => is.test(l)).map(l => `${f}: ${l.trim()}`));
const core = swift('ios/SweetWalkKit/Sources/SweetWalkCore'), app = swift('ios/SweetWalk').filter(([f]) => !f.startsWith('Staged'));

test('whether it may get to know somebody is said in one place, and nothing picks by what it learned around that', () => {
  assert.deepEqual(lines(core, /var mayGetToKnow\b/), ['Guest.swift: public var mayGetToKnow: Bool { !isHeldBack }']); assert.deepEqual(lines(core, /var isGuest\b/), ['Guest.swift: public var isGuest: Bool { canSignIn == true && signedIn == nil }']); assert.deepEqual(lines(core, /var isHeldBack\b/), ['Guest.swift: public var isHeldBack: Bool { isGuest && guestRules == true }']);
  // What it learned is written in one file and handed out in one more. Whoever picks, asks a model or shows why goes by `goesBy`, and that's nothing for a guest.
  const learned = lines(core, /(?<![.\w])(?:self\.|stall\.|s\.)?taste\.(?!learn\(|expect\(|forget)/).filter(l => !/ (?:let mood = |let taste = goesBy)/.test(l) && !/^(Planner|Note)\.swift/.test(l)); assert.deepEqual(learned, ['Never.swift: let down = Set(taste.strong.filter { !$0.isUp }.map(\\.id))', 'Stall.swift: public var hunches: [Taste.Opinion] { taste.opinions(wants: wants.map(whereIt) + Kind.standIns) }'], 'only the two pages that show it, to be rubbed out or to be never suggested');
  assert.deepEqual(lines(core, /\btaste: taste\b|= taste\b|return taste\b/).map(l => l.split(':')[0]).filter(f => !['Planner.swift', 'Note.swift'].includes(f)).sort(), ['Guest.swift', 'Guest.swift', 'Stall.swift'], 'and what can be taken back'); assert.match(read('ios/SweetWalkKit/Sources/SweetWalkCore/Note.swift'), /let taste = goesBy, strong = taste\.strong/);
  assert.deepEqual(lines(core, /Planner\.choose\(/).map(l => l.split(':')[0]), ['Guest.swift'], 'one way to choose'); assert.deepEqual(lines(app, /\.taste\b/), []);
  // It learns in three places, and each of them asks first.
  const learns = lines(core, /\btaste\.learn\(/); assert.equal(learns.length, 3, learns.join('\n')); assert.equal(learns.filter(l => /if mayGetToKnow \{/.test(l)).length, 2); assert.match(read('ios/SweetWalkKit/Sources/SweetWalkCore/Stall.swift'), /private mutating func learnsFromWalks\(\) \{\n\s*guard mayGetToKnow else \{ return \}/);
});
test('one switch turns on everything that takes an account, and it is on in the app that people get', () => {
  assert.deepEqual(lines(app, /let guestRules = /), ['StallModel.swift: static let guestRules = true']); assert.deepEqual(lines(app, /\bguestRules: (?!Bool)/), [], 'and no copy is made with another answer');
  // The rules ask for both. The bare fact that somebody is a guest decides one thing: nobody asks them about the large model.
  assert.deepEqual(lines(core, /\bisGuest\b/).map(l => l.split(':')[0]), ['Guest.swift', 'Guest.swift', 'Stall.swift']); assert.deepEqual(lines(core, /\bguestRules\b/).map(l => l.split(':')[0]), ['Guest.swift', 'Stall.swift']);
  // Who comes in how, and who is asked about the large model at setup, goes by the same two questions.
  const model = read('ios/SweetWalk/StallModel.swift'); assert.match(model, /var comesIn: Setup\.Way \{ account == nil \? \.plain : stall\.isGuest \? \.guest : \.member \}/); assert.match(model, /var hasPicks: Bool \{ hasRunner && !stall\.isGuest \}/);
});
test('nothing else decides that by whether somebody has signed in', () => {
  // How it stands is asked about their account itself: what came of a tap, whose week it is, what the page about it says, what the receipt says, and whose key signs for a call to a place. Everything else asks whether they're a guest.
  assert.deepEqual([...new Set(lines(app, /\bsignedIn\b/).map(l => l.split(':')[0]))].sort(), ['Account.swift', 'AccountPages.swift', 'KnowsPages.swift']);
  assert.deepEqual([...new Set(lines(core, /\bsignedIn\b/).map(l => l.split(':')[0]))].sort(), ['Account.swift', 'AccountKeeper.swift', 'Call.swift', 'Guest.swift']);
});
test('the large model is asked for nobody who is a guest, and never hears who anybody is', () => {
  const stall = read('ios/SweetWalkKit/Sources/SweetWalkCore/Stall.swift'), note = read('ios/SweetWalkKit/Sources/SweetWalkCore/Note.swift');
  assert.match(read('ios/SweetWalkKit/Sources/SweetWalkCore/Guest.swift'), /public var letsItPick: Bool \{ mayGetToKnow && getsHelp == true \}/); assert.match(stall, /public var mayRead: Bool \{ letsItPick && sharesWishes == true \}/); assert.match(stall, /public var isUnasked: Bool \{ !isGuest && getsHelp == nil \}/); assert.match(note, /guard letsItPick, let note = nextNote\(/);
  // Signing in is no answer about it. The yes and the no are on the two boards that ask, one at setup and one on the start board, on the board behind its tile in the settings, and on the switch. The tile is the one way to that board, and a guest hasn't got it.
  assert.deepEqual(lines(app, /(?<!case )\.picks\b(?!\?)/), ['SettingsPage.swift: if model.hasPicks { RowButton(say(""), stall.getsHelp == true ? say("") : say("")) { open(.picks) } }']);
  assert.match(stall, /mutating func takesThemIn\(\) \{ learnsFromWalks\(\); passSignIn\(\) \}/); const says = lines(app, /(?<!stall\.|func )\bgetHelp\(/).map(l => `${l.split(':')[0]} ${l.match(/getHelp\((\S+?)\)/)[1]}`).sort(); assert.deepEqual(says, ['KnowsPages.swift $0', 'Welcome.swift false', 'Welcome.swift true', 'WhatItGets.swift false', 'WhatItGets.swift true', 'WhatItGets.swift yes']); assert.match(read('ios/SweetWalk/StallModel.swift'), /var asksFirst: Bool \{ hasRunner && stall\.isUnasked \}/); assert.deepEqual(lines(core, /\bgetHelp\(|getsHelp = /).map(l => l.split(':')[0]), ['Stall.swift']);
  assert.doesNotMatch(note.replace(/\/\/.*/g, ''), /\b(firstName|account|purse|signedIn)\b/, 'nothing about who they are is even near it');
});
test('a coach is only there for whoever has signed in and said yes to better picks', () => {
  // The switch is in the settings and leads to the coach's own page, where the yes is. What it turns on asks the same question once more, and the line on the start board does too.
  const coach = read('ios/SweetWalkKit/Sources/SweetWalkCore/Coach.swift'); assert.match(read('ios/SweetWalk/Screens/SettingsPage.swift'), /if model\.hasRunner, model\.stall\.letsItPick \{ CoachSwitch\(model: model\) \}/); assert.match(coach, /func offersCoach\([^)]*\) -> Bool \{\n\s*guard letsItPick, !isCoached,/); assert.match(coach, /public var isCoached: Bool \{ letsItPick && coaching\?\.isOn == true \}/); assert.match(coach, /guard on != isCoached, letsItPick \|\| !on else \{ return \}/);
  assert.deepEqual(lines(app, /(?<!stall\.|func )\bgetCoached\(/).map(l => l.split(':')[0]), ['CoachPages.swift', 'CoachPages.swift']); assert.deepEqual(lines(app, /stall\.getCoached\(/).map(l => l.split(':')[0]), ['StallModel.swift']);
});
test('what is stored is said with the times the policy has, in both languages', () => {
  const guest = read('ios/SweetWalkKit/Sources/SweetWalkCore/Guest.swift'), spanish = read('ios/SweetWalkKit/Sources/SweetWalkCore/Spanish.swift'), said = [...guest.slice(guest.indexOf('func stored(')).split('\n    }\n')[0].matchAll(/say\("((?:[^"\\]|\\.)*)"\)/g)].map(m => m[1].replace('\\(device)', '%')); assert.equal(said.length, 9, said.join('\n'));
  const also = said.map(s => { const at = spanish.indexOf(`"${s}": "`); assert.ok(at >= 0, s); return spanish.slice(at + s.length + 5).split('"')[0]; }), days = s => [...s.matchAll(/(\d+) (?:days|días)/g)].map(m => +m[1]), words = { eight: 8, ocho: 8 };
  const policy = (lang, title, about) => { const line = [...WORDS[lang].parts.find(([t]) => t === title)[1], ...WORDS[lang].parts[3][1]].find(t => t.startsWith(about)); assert.ok(line, about); return line.replace(/\b(eight|ocho) (days|días)/, (_, n, d) => `${words[n]} ${d}`); };
  for (const [lang, lines, title, about] of [['en', said, 'How long it stays', ['*Which devices are yours,*', '*An order or a table,*', '*A yes that nobody has used yet:*', '*Cloudflare* ', '*Boxes for friends:*']], ['es', also, 'Cuánto tiempo se queda', ['*Qué dispositivos son tuyos,*', '*Un pedido o una mesa,*', '*Un sí que nadie ha usado todavía:*', '*Cloudflare* ', '*Las cajas de los amigos:*']]]) {
    assert.deepEqual(lines.flatMap(days), [180, 8, 30, 31, 14, 60], lang); assert.equal(days(policy(lang, title, lang === 'en' ? '*What Apple calls your phone,*' : '*Cómo llama Apple a tu teléfono,*')).at(-1), 14, 'and the bell for the coach'); about.forEach((a, i) => assert.equal(days(policy(lang, title, a))[0], [180, 8, 30, 31, 60][i], a));
  }
});
