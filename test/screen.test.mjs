// Nothing may wait for another part of iOS where the screen is drawn. Tapping "I'll go" once froze the app for minutes, because it took back a notification right there.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { APP } from '../edge/page.mjs';

const app = new URL('../ios/SweetWalk/', import.meta.url);
/** Calls that don't come back until another process has answered. */
const WAITS = /\.(removePendingNotificationRequests|removeAllPendingNotificationRequests|removeDeliveredNotifications|removeAllDeliveredNotifications|setNotificationCategories|setBadgeCount|submitTaskRequest|submit|cancelAllTaskRequests)\(|\.cancel\(taskRequestWithIdentifier|\.add\(UNNotificationRequest|\.(save|remove|events)\((event|matching|\w+, span)|Activity\.request\(|\.activities\b|areActivitiesEnabled/g;

/** The pieces of a file that are `Errand.run { … }` or an async function that isn't tied to the screen, by where they begin and end. */
function elsewhere(code) {
  const found = [], open = /Errand\.run \{|(@MainActor[^\n{]*)?func [^\n{]*\basync\b[^\n{]*\{/g;
  for (const m of code.matchAll(open)) {
    if (m[1]) continue;
    let depth = 1, i = m.index + m[0].length;
    for (; depth && i < code.length; i++) depth += { '{': 1, '}': -1 }[code[i]] ?? 0;
    found.push([m.index, i]);
  }
  return found;
}
const slow = code => { const fine = elsewhere(code); return [...code.matchAll(WAITS)].filter(m => !fine.some(([a, b]) => m.index > a && m.index < b)).map(m => m[0]); };

test('the screen never waits for another part of iOS', () => {
  assert.deepEqual(slow('func a() { Errand.run { b() }; try? store.save(event, span: .thisEvent) }'), ['.save(event'], 'it would be seen'); assert.deepEqual(slow('func a() async -> Bool { store.events(matching: p) }'), []);
  const files = readdirSync(app, { recursive: true }).filter(f => f.endsWith('.swift')).map(f => [f, readFileSync(new URL(f, app), 'utf8')]); assert.ok(files.some(([, code]) => code.match(WAITS)));
  assert.deepEqual(files.flatMap(([f, code]) => slow(code).map(call => `${f}: ${call}`)), []);
});

/** From the brace after this to the one that closes it. */
const part = (code, from) => { const at = code.indexOf(from); assert.ok(at >= 0, `there's no ${from}`); let depth = 0, i = code.indexOf('{', at); const start = i; do depth += { '{': 1, '}': -1 }[code[i]] ?? 0; while (depth && ++i < code.length); return code.slice(start, i + 1); };

// A yes is signed with a key that never leaves the phone. Only one file knows how, the rules only know that somebody signs, and no test ever asks a person or a real keychain for anything.
// Three things lie in the keychain. The key for friends does because it has to get to somebody's other devices, and the number Apple has for whoever signed in because it may not. One file may go there, only to look, to add and to take away, and never in a way that asks for a face or a passcode.
// The third are the names of friends and what opens the knocks of their phones. They lie in a place that the part with the notifications can read too. That part only ever looks. `test/knock.test.mjs` has the rest about it.
const swift = (at, skip = []) => { const from = new URL(at, import.meta.url); return readdirSync(from, { recursive: true }).filter(f => f.endsWith('.swift') && !/(^|\/)\.build\//.test(f) && !skip.includes(f)).map(f => [f, readFileSync(new URL(f, from), 'utf8').replace(/^\s*\/\/.*$/gm, '')]); };
const KEEPERS = /\bSec(Item|Key|AccessControl)\w*|\bkSec\w+|\bLA(Context|Policy|Error)\b|\bimport (LocalAuthentication|Security)\b|\bbiometry\w*|\baccessControl:/;
const RING = 'SweetWalk/Services/Keyring.swift', KNOCK = 'SweetWalkKnock/Knock.swift', PLACE = 'kSecAttrAccessGroup: place', ASKS = /\bSec(?!Item(CopyMatching|Add|Delete)\b|urity\b)[A-Z]\w*|\bLA(Context|Policy|Error)\b|\bLocalAuthentication\b|\bbiometry\w*|\baccessControl:|\bkSecAttr(AccessControl|AccessGroup)\b/;
test('one file goes to the keychain, for three things, another only looks, and signing asks nobody to look at the phone', () => {
  const all = swift('../ios/'); assert.ok(all.length > 60, 'the scan is looking in the right place'); assert.deepEqual(all.filter(([, code]) => KEEPERS.test(code)).map(([f]) => f).sort(), [RING, KNOCK]);
  const ring = all.find(([f]) => f === RING)[1], shared = part(ring, 'struct Nameplates'); assert.doesNotMatch(ring.replace(PLACE, ''), ASKS, 'it looks, adds and takes away, and nothing else');
  // Only the names lie where somebody else may look, and only on this phone. The key itself never does.
  assert.ok(shared.includes(PLACE) && shared.includes('kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly') && !shared.includes('kSecAttrSynchronizable')); assert.equal(ring.split('kSecAttrAccessGroup').length, 2);
  const knock = all.find(([f]) => f === KNOCK)[1]; assert.deepEqual([...new Set(knock.match(/\bSecItem\w+/g))], ['SecItemCopyMatching'], 'that one only looks'); assert.doesNotMatch(knock, ASKS);
  // Each has a drawer of its own. The key syncs, and Apple's number stays on this device, in its copies too.
  const drawers = [...ring.matchAll(/func item\(.*kSecAttrService: "([^"]+)".*kSecAttrSynchronizable: (true|false)\]/g)].map(m => [m[1], m[2]]); assert.deepEqual(drawers, [['app.sweetwalk.friends', 'true'], ['app.sweetwalk.account', 'false']]);
  assert.deepEqual([...ring.matchAll(/kSecAttrAccessible: (\w+)/g)].map(m => m[1]), ['kSecAttrAccessibleAfterFirstUnlock', 'kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly', 'kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly']);
  assert.ok(ASKS.test('SecItemUpdate(a, b)') && ASKS.test('kSecAttrAccessGroup: "x"') && ASKS.test('SecAccessControlCreateWithFlags(a)') && !ASKS.test('import Security') && !ASKS.test('SecItemAdd($0 as CFDictionary, nil)'), 'and that check can tell too');
  assert.deepEqual(all.filter(([, code]) => /SecureEnclave/.test(code)).map(([f]) => f), ['SweetWalk/Services/Pen.swift']);
  assert.ok(KEEPERS.test('SecItemAdd(q as CFDictionary, nil)') && KEEPERS.test('try LAContext().evaluatePolicy') && !KEEPERS.test('Section("Seconds")'), 'the check itself can tell');
});
test('the phone\'s own key is only ever used by the copy on a phone', () => {
  // Practice has one of its own, in memory and gone with it. So nothing that's only practice is ever signed the way a real order is.
  assert.deepEqual(swift('../ios/SweetWalk/').filter(([f]) => !f.startsWith('Debug/')).flatMap(([f, code]) => [...code.matchAll(/PhonePens\([^)]*\)/g)].map(([made]) => [f, made])).sort(), [['Practice.swift', 'PhonePens(hasChip: false)'], ['StallModel.swift', 'PhonePens()']]);
  // One staged scene may, the one that was told to ask the real helper: on a phone a yes is signed there the way it is in the app.
  const real = 'runs == "real" ? PhonePens() : Staged.pens', debug = swift('../ios/SweetWalk/Debug/').map(([f, code]) => [f, f === 'Staged.swift' ? code.replace(real, '') : code]);
  for (const [f, code] of [...swift('../ios/SweetWalkTests/'), ...swift('../ios/SweetWalkKit/Tests/'), ...debug]) for (const [made] of code.matchAll(/PhonePens\([^)]*\)/g)) assert.equal(made, 'PhonePens(hasChip: false)', f);
  for (const [f, code] of swift('../ios/SweetWalkKit/Sources/')) assert.doesNotMatch(code, /PrivateKey|PhonePens|Signing\./, `${f}: the rules only know that somebody signs`);
});

test('the real keychain is only ever used by the copy on a phone, and every test brings its own', () => {
  for (const [f, code] of swift('../ios/SweetWalk/')) for (const kind of ['PhoneKeys', 'Nameplates']) assert.equal(new RegExp(`${kind}\\(`).test(code), f === 'StallModel.swift', `${f}: no staged board has it either`);
  for (const [f, code] of swift('../ios/SweetWalkTests/')) for (const [made] of code.matchAll(/(PhoneKeys|Nameplates)\(.{0,12}/g)) assert.match(made, /^\w+\(safe: /, f);
  for (const [f, code] of [...swift('../ios/SweetWalkKit/'), ...swift('../ios/SweetWalkUITests/'), ...swift('../ios/SweetWalkWidgets/'), ...swift('../ios/SweetWalkKnock/')]) assert.doesNotMatch(code, /PhoneKeys|Nameplates/, f);
  // Apple's number for somebody lies there too, so the same goes for that.
  assert.deepEqual(swift('../ios/').flatMap(([f, code]) => [...code.matchAll(/\bAppleNumber\((.{0,6})/g)].map(m => [f, m[1]])).filter(([, how]) => how !== 'safe: ').map(([f, how]) => [f, how[0]]), [['SweetWalk/StallModel.swift', ')']]);
  // Without one handed in it's the phone's, and that one is private to its file.
  const ring = swift('../ios/SweetWalk/Services/').find(([f]) => f === 'Keyring.swift')[1]; assert.match(ring, /fileprivate static var phones: Safe/); assert.equal(ring.match(/SecItem\w+\(/g).length, 3, 'each of the three once, where it can be handed in instead');
});

// Only Apple can say who somebody is, and only to an app that it knows. So one file asks it, the app alone hands that out, and every test and every staged board brings somebody made up.
test('one file knows how to sign in with Apple, only the copy on a phone has it, and it asks for no more than it says', () => {
  const all = swift('../ios/'), APPLES = /\bASAuthorization\w*|\bSignInWithAppleButton\b/; assert.deepEqual(all.filter(([, code]) => APPLES.test(code)).map(([f]) => f), ['SweetWalk/Services/AppleSignIn.swift']);
  assert.ok(APPLES.test('SignInWithAppleButton(x)') && APPLES.test('ASAuthorizationController(x)') && !APPLES.test('AppleSignIn.isHere'), 'the check itself can tell');
  assert.deepEqual(all.flatMap(([f, code]) => [...code.matchAll(/\bAppleSignIn\([^)]*\)/g)].map(m => [f, m[0]])), [['SweetWalk/StallModel.swift', 'AppleSignIn(print: outside.print)']]);
  // A number for this app, and a name if they like. Never an address, and nothing of Apple's that could be sent on but the token, and the code that ends it all again. That one is read once and only goes where an account is deleted.
  const it = all.find(([f]) => f === 'SweetWalk/Services/AppleSignIn.swift')[1]; assert.match(it, /requestedScopes = name \? \[\.fullName\] : \[\]; request\.nonce = nonce\n/); assert.equal(it.match(/requestedScopes/g).length, 1); assert.doesNotMatch(it, /email|realUserStatus/i); assert.equal(it.match(/authorizationCode/g).length, 1);
  const uses = all.filter(([f]) => !/Tests\/|Debug\//.test(f)).flatMap(([f, code]) => [...code.matchAll(/\bapple\??\.code\b/g)].map(m => [f, code.slice(0, m.index).match(/func (\w+)/g).at(-1)])); assert.deepEqual(uses, [['SweetWalkKit/Sources/SweetWalkCore/AccountKeeper.swift', 'func delete']]);
  // Our server takes a token only when it was made for this app. A copy with another name offers nothing, because it couldn't work.
  const [, name] = it.match(/rights\?\.isEmpty == false && name == "([^"]+)"/); assert.equal(name, APP); assert.match(readFileSync(new URL('../ios/project.yml', import.meta.url), 'utf8'), new RegExp(`PRODUCT_BUNDLE_IDENTIFIER: ${name.replaceAll('.', '\\.')}\\n`));
});

// The same goes for the pages of Google and Facebook. They come up in Safari's own sheet, so the app never sees what somebody types there, and no package of theirs is in it.
test('one file opens a page of Google or Facebook, only the copy on a phone has it, and it asks for a number and nothing else', () => {
  const all = swift('../ios/'), SHEET = /\bASWebAuthentication\w*/; assert.deepEqual(all.filter(([, code]) => SHEET.test(code)).map(([f]) => f), ['SweetWalk/Services/WebSignIn.swift']); assert.deepEqual(all.filter(([, code]) => /\bAuthenticationServices\b/.test(code)).map(([f]) => f).sort(), ['SweetWalk/Services/AppleSignIn.swift', 'SweetWalk/Services/WebSignIn.swift']);
  assert.deepEqual(all.flatMap(([f, code]) => [...code.matchAll(/\bWebSignIn\([^)]*\)/g)].map(m => [f, m[0]])), [['SweetWalk/StallModel.swift', 'WebSignIn(outside: outside)']]);
  for (const [f, code] of all) assert.doesNotMatch(code, /\bimport (GoogleSignIn|FBSDK\w*|Facebook\w*|Firebase\w*|WebKit)\b|\bWKWebView\b/, f);
  const page = all.find(([f]) => f === 'SweetWalkKit/Sources/SweetWalkCore/SignInPage.swift')[1]; assert.deepEqual([...page.matchAll(/\("scope", ("[^"]*"|\w+)\)/g)].map(m => m[1]), ['"openid"']); assert.doesNotMatch(page, /client_secret|\bprofile\b|user_birthday|public_profile/);
  // The project brings no package of anybody's but our own.
  const project = readFileSync(new URL('../ios/project.yml', import.meta.url), 'utf8'); assert.doesNotMatch(project, /^\s+url: https?:/m);
});

// Their calendar is theirs. Reading it takes a yes, and iOS asks for that once, at a moment that explains itself. Putting a plan in by themselves takes none.
test('iOS asks to see the calendar at three moments, only once, and Apple\'s own sheet does without', () => {
  const all = swift('../ios/SweetWalk/'), asks = /request(FullAccess|WriteOnlyAccess|Access)\w*\(/g;
  assert.deepEqual(all.flatMap(([f, code]) => [...code.matchAll(asks)].map(m => [f, m[0]])), [['Services/OnPhone.swift', 'requestFullAccessToEvents(']]);
  assert.match(all.find(([f]) => f === 'Services/OnPhone.swift')[1], /func askForCalendar\(\) async -> Bool \{ \(try\? await EKEventStore\(\)\.requestFullAccessToEvents\(\)\) \?\? false \}/);
  const [stage, app] = [all.filter(([f]) => f.startsWith('Debug/')), all.filter(([f]) => !f.startsWith('Debug/'))], lines = (files, what) => files.flatMap(([f, code]) => code.split('\n').filter(l => what.test(l)).map(l => [f, l.trim()]));
  // On the way on from the board in setup that says what for, the first time the calendar is up, and when somebody taps their day. Whoever has answered isn't asked again, and no other board goes round that.
  assert.deepEqual(lines(app, /model\.askForCalendar\(|Witness/), []); assert.deepEqual(lines(app, /model\.letItSee\(\)/).map(([f]) => f).sort(), ['Screens/CalendarPage.swift', 'Screens/DayPicture.swift', 'Screens/Welcome.swift']);
  assert.match(all.find(([f]) => f === 'StallModel.swift')[1], /func letItSee\(\) async \{ if lets\?\.calendar == \.unasked \{ _ = await askForCalendar\(\) \} \}/);
  assert.match(lines(app, /model\.letItSee\(\)/).find(([f]) => f.endsWith('CalendarPage.swift'))[1], /initial: true\) \{ if \$1 == \.unasked \{/); assert.match(lines(app, /model\.letItSee\(\)/).find(([f]) => f.endsWith('DayPicture.swift'))[1], /^Button \{ Task \{ await model\.letItSee\(\) \} \} label: \{ DayPicture\(/);
  // Tests and staged boards have one in memory. One test makes events of Apple's kind, to see what's read of them, and it never keeps one, looks for one or asks anybody.
  assert.deepEqual(swift('../ios/').filter(([, code]) => /\bEK[A-Z]\w+|import EventKit/.test(code)).map(([f]) => f).sort(), ['SweetWalk/Services/OnPhone.swift', 'SweetWalkTests/EventTests.swift']);
  assert.doesNotMatch(swift('../ios/SweetWalkTests/').find(([f]) => f === 'EventTests.swift')[1], /\b(request\w*Access|authorizationStatus|save|commit|remove|calendars?\(|events?\(|enumerateEvents|defaultCalendarForNewEvents|predicateForEvents|refreshSourcesIfNecessary|OnPhone)\b/);
  // One staged board can be told to use the real one, for a walk with somebody who has said so. No test of ours tells it to. What's asked on the others is a phone in memory, and it answers by itself.
  assert.deepEqual(lines(stage, /OnPhone\(\)|Witness\b|askForCalendar\(/), [
    ['Debug/Staged.swift', 'struct Witness: Diary {'], ['Debug/Staged.swift', 'private let phone = OnPhone()'],
    ['Debug/Staged.swift', 'func ask() async -> Bool { let may = await phone.askForCalendar(); writeDown("asked: \\(may ? "yes" : "no")"); return may }'],
    ['Debug/Staged.swift', 'func askForCalendar() async -> Bool { if lets.calendar == .unasked { kept.withLock { $0.asked.append("calendar") }; lets.calendar = agrees.contains(.calendar) ? .yes : .no }; return lets.calendar == .yes }'],
    ['Debug/Staged.swift', 'model.diary = own == "phone" ? Witness() : jotter; (model.agenda, model.bell, model.alarm) = (phone, phone, phone)'],
    ['Debug/Staged.swift', 'if let own = model.diary as? Witness { Task { if arguments.contains("-clear") { await own.clear() } else if !own.isOpen, await own.ask() { _ = await model.askForCalendar() } } }'],
  ]);
  for (const [f, code] of [...swift('../ios/SweetWalkUITests/'), ...swift('../ios/SweetWalkTests/')]) assert.doesNotMatch(code, /"-calendar",\s*"phone"/, f);
  // Made-up days are only ever written into a simulator's calendar.
  const phone = app.find(([f]) => f === 'Services/OnPhone.swift')[1], sims = phone.match(/#if targetEnvironment\(simulator\)[\s\S]*?#endif/g); assert.equal(sims.length, 2); assert.ok(sims[0].includes('func fillTheDay()') && !phone.replace(sims[0], '').includes('fillTheDay')); assert.match(sims[1], /^#if targetEnvironment\(simulator\)\s*true\s*#else\s*PhoneName\.isTest\(/, 'and the other one only says which of Apple\'s services a simulator is known to');
});

// Only when, never what. One file opens their calendar, and this is all it reads of an event there that isn't ours. What anything is called, where it is, who else is there and what somebody has written about it stay closed.
const WHAT = /\.(title|location|structuredLocation|notes|url|organizer|attendees|recurrenceRules|alarms|calendar|birthdayContactIdentifier|occurrenceDate|creationDate|lastModifiedDate|timeZone|has\w+)\b/;
test('of their calendar only the times are read, and whether they count', () => {
  const phone = swift('../ios/SweetWalk/Services/').find(([f]) => f === 'OnPhone.swift')[1], theirs = part(phone, 'extension Event {');
  assert.deepEqual([...new Set([...theirs.matchAll(/\bevent\.(\w+)/g)].map(m => m[1]))].sort(), ['attendees', 'availability', 'endDate', 'isAllDay', 'startDate', 'status']);
  // Of whoever else is asked along it only looks for them, and for whether they've said no.
  assert.ok(theirs.includes('isDeclined: event.attendees?.contains { $0.isCurrentUser && $0.participantStatus == .declined } ?? false)')); assert.equal(theirs.match(/\$0/g).length, 2);
  // Their days are only ever read through that.
  const busy = part(phone, 'func busy('), ours = part(phone, 'func find('); assert.match(busy, /others = all\.filter \{ one in !own\.contains \{ \$0 === one \} \}\.compactMap \{ Event\(\$0\)\.takes \}/); for (const code of [busy, ours]) assert.doesNotMatch(code, WHAT);
  assert.equal(phone.match(/events\(matching:/g).length, 2, 'to see when they\'re busy, and to find ours when it has got another name'); assert.equal(phone.match(/\bEvent\(/g).length, 1); assert.equal(phone.match(/enumerateEvents|calendarItem|EKReminder|EKCalendar\b/g), null);
  // Only ours is read whole: by its name, or because it begins and ends on the same minute as the one that was written.
  assert.equal(phone.match(/\bEntry\(event\)/g).length, 1); assert.ok(ours.includes('store.event(withIdentifier: name).flatMap(read)') && ours.includes('.lazy.filter(isThen).compactMap(read)')); assert.equal(ours.match(/\bread\b/g).length, 3);
  assert.match(ours, /func isThen\(_ event: EKEvent\) -> Bool \{ abs\(event\.startDate\.timeIntervalSince\(written\.from\)\) < 60 && abs\(event\.endDate\.timeIntervalSince\(written\.to\)\) < 60 \}/);
  // What the rules get to work with has no room for a word.
  const kit = part(swift('../ios/SweetWalkKit/Sources/SweetWalkCore/').find(([f]) => f === 'Free.swift')[1], 'public struct Event'); assert.deepEqual([...kit.matchAll(/public var ([^{\n]+)/g)].map(m => m[1].trim()), ['from, to: Date', 'isAllDay: Bool', 'isFree: Bool', 'isCalledOff: Bool', 'isDeclined: Bool', 'takes: DateInterval?']);
  assert.ok(WHAT.test('event.title') && WHAT.test('$0.hasNotes') && !WHAT.test('event.startDate'), 'the check itself can tell');
});

// An answer to a notification is a yes or a no to a walk and to nothing else. Whatever costs something is signed with one of their pens, so nothing that an answer, a look by itself or a change in their calendar leads to ever picks one up.
/** Every function of the model that one of them gets to, by name, however many calls away. */
const reaches = (code, from) => {
  const all = new Map(); for (const [, name] of code.matchAll(/\bfunc (\w+)[(<]/g)) all.set(name, ''); for (const m of code.matchAll(/\bfunc (\w+)[(<]/g)) all.set(m[1], all.get(m[1]) + part(code.slice(m.index), 'func '));
  const seen = new Set([from]), due = [from]; while (due.length) { const does = all.get(due.pop()) ?? ''; for (const name of all.keys()) if (!seen.has(name) && new RegExp(`(?<![\\w.])(self\\.)?${name}\\(`).test(does)) { seen.add(name); due.push(name); } }
  return [...seen].map(name => [name, all.get(name)]);
};
test('nothing is ordered, held or paid from a notification, nor by the app itself, except under a yes in advance', () => {
  const model = swift('../ios/SweetWalk/').find(([f]) => f === 'StallModel.swift')[1], signs = from => reaches(model, from).filter(([name, does]) => name === 'agree' || /\bpens?\b|\bworld\.pay\(/.test(does)).map(([name]) => name);
  // Woken for the coach, it asks the coach, and that's a signed question. What's signed there can't be anything else.
  for (const from of ['answer', 'opened', 'lookByItself', 'wakesForCoach', 'calendarHasChanged', 'hear']) { assert.ok(reaches(model, from).length > 8, `${from}: the scan is looking in the right place`); assert.deepEqual(signs(from), [...['lookByItself', 'wakesForCoach'].includes(from) ? ['talkToCoach'] : [], 'ordersByItself'], from); }
  const talk = part(model, 'func talkToCoach('); assert.deepEqual([talk.match(/\bpens?\b/g).length, talk.match(/stall\.toCoach\(pens: helper\.pens, now: now, calendar: calendar\)/g).length, talk.match(/\bhelper\.\w+/g)], [2, 1, ['helper.pens', 'helper.coach']]);
  const [[, coach]] = reaches(model, 'talkToCoach'); assert.deepEqual(coach.match(/[^\s(]+\([^()]*\bpens?\b/g), ['stall.toCoach(pens: helper.pens']); assert.match(model, /if isWoken \{ talkToCoach\(\);/); assert.match(swift('../ios/SweetWalkKit/Sources/SweetWalkCore/').find(([f]) => f === 'Coach.swift')[1], /mutating func toCoach\(pens: any Pens, now: Date, calendar: Calendar\) -> CoachAsk\? \{/);
  // What goes in by itself is the one thing left, and only under a yes they've given in advance: that hands the pens on and does nothing else, and the kit signs nothing there without one (PermitTests). Nothing that happens by itself gets to where that yes is given.
  assert.match(model, /private func ordersByItself\(\) \{ if let runner \{ stall\.ordersByItself\(pens: runner\.pens, now: now, calendar: calendar\) \} \}/);
  assert.deepEqual(['haveItReady', 'hold', 'pay', 'agree', 'letItOrder'].map(from => signs(from).includes(from)), Array(5).fill(true), 'the check itself can tell');
  // The kit is handed no pen with an answer, so there's nothing it could sign with. And whoever hears the answers from iOS only passes them on.
  assert.doesNotMatch(swift('../ios/SweetWalkKit/Sources/SweetWalkCore/').find(([f]) => f === 'Reply.swift')[1], /\bpens?\b|\bPens?\b|haveItReady|\bhold\(|\bYes\b/);
  const phone = swift('../ios/SweetWalk/Services/').find(([f]) => f === 'OnPhone.swift')[1], ears = part(phone, 'final class Listener'); assert.deepEqual([...ears.matchAll(/\bmodel\.(\w+)\(/g)].map(m => m[1]), ['wakesForCoach', 'isCalled', 'rang', 'answer', 'opened', 'answer', 'opened'], 'that our server has woken it for the coach, what Apple calls the phone, that a friend\'s phone has rung, and the two that answer, for a friend and for the app itself');
  // iOS ends an app that says from anywhere but the main thread that it's done with an answer, and an async function in place of this one does.
  assert.match(ears, /didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping @Sendable \(\) -> Void\) \{/); assert.match(ears, /Task \{ @MainActor in await hear\(said, about, kind, ring\); done\(\) \}/);
});

// Having somebody phoned takes a tap each time, also for whoever lets the helper order by itself. One button does it, and one function behind that signs.
test('nobody is phoned without a tap on the button that says so', () => {
  const app = swift('../ios/SweetWalk/').filter(([f]) => !f.startsWith('Debug/')), of = name => app.find(([f]) => f === name)[1], where = what => app.flatMap(([f, code]) => [...code.matchAll(what)].map(() => f)), calls = of('CallModel.swift');
  assert.deepEqual(where(/\bcall\??\.call\(/g), ['Screens/CallThem.swift']); assert.match(of('Screens/CallThem.swift'), /Button\(button\) \{ if let shown \{ call\.call\(shown\) \} \}/); assert.deepEqual(where(/\bPhoning\(/g), ['CallModel.swift']); assert.match(part(calls, 'func call('), /\bPhoning\(shown,/);
  for (const from of ['look', 'putBack', 'follow', 'hear', 'hangUp', 'phoneThem']) assert.ok(!reaches(calls, from).some(([name]) => name === 'call'), from);
  // The day itself only says how a call goes, and hangs up.
  assert.deepEqual([...new Set([...of('StallModel.swift').matchAll(/\bcall\?\.(\w+)/g)].map(m => m[1]))].sort(), ['hangUp', 'line']);
  // The kit writes a yes to a call in one place, and that knows of no yes in advance.
  const kit = swift('../ios/SweetWalkKit/Sources/SweetWalkCore/'); assert.deepEqual(kit.filter(([, code]) => /\bYes\(toCall:/.test(code)).map(([f]) => f), ['Call.swift']); assert.doesNotMatch(kit.find(([f]) => f === 'Call.swift')[1], /\bunder\b|\bpermit|\badvance\b/i);
});

// What a friend's phone is told can't be taken back, so nothing is ever said to one but by a tap that has their name on it, or that answers what they've asked.
test('a friend hears nothing but what somebody has tapped, and the button says who hears it', () => {
  const app = swift('../ios/SweetWalk/').filter(([f]) => !f.startsWith('Debug/')), model = app.find(([f]) => f === 'StallModel.swift')[1], says = /\bstall\.(ask|tell|tellItsOff|join|reply)\(/;
  for (const [f, code] of app) if (f !== 'StallModel.swift') assert.doesNotMatch(code, says, `${f}: only the model says something`);
  const names = [...new Set([...model.matchAll(/\bfunc (\w+)[(<]/g)].map(m => m[1]))], own = name => reaches(model, name)[0][1];
  assert.deepEqual(names.filter(name => says.test(own(name))).sort(), ['agree', 'askAlong', 'join', 'says', 'setRight']);
  // Nothing that happens by itself gets to one of those, however many calls away: not the app opening or looking, not their calendar, not the weather, and not a friend's letter.
  const speaks = from => reaches(model, from).filter(([, does]) => says.test(does)).map(([name]) => name);
  for (const from of ['wake', 'look', 'lookByItself', 'checkPlan', 'calendarHasChanged', 'rang', 'isCalled', 'hear', 'tellFriends', 'findTheWay', 'askToRemind', 'keepAnEyeOnIt']) assert.deepEqual(speaks(from), [], from);
  assert.deepEqual(['yes', 'join', 'decline', 'answer', 'bring'].map(from => speaks(from).length > 0), [true, true, true, true, true], 'the check itself can tell');
  // A yes only gets there with somebody handed to it, and so does a walk that starts now.
  for (const go of ['yes', 'letsGo']) { const does = own(go); assert.equal(does.match(/\baskAlong\(/g).length, 1); assert.match(does, /if !who\.isEmpty \{ askAlong\(who\) \}/, go); assert.match(model, new RegExp(`func ${go}\\(asking who: \\[Friend\\] = \\[\\],`), go); }
  // And these are all the taps there are.
  const taps = app.filter(([f]) => f !== 'StallModel.swift').flatMap(([f, code]) => code.split('\n').flatMap(l => [...l.matchAll(/\bmodel\.(askAlong|setRight|bring|join|decline|agree|yes|letsGo)\((?!\))/g)].map(m => [f.replace('Screens/', ''), m[1], l.trim()])));
  const buttons = { askAlong: /^case \.these\(let who\): Button\(say\("Ask \\\(Words\.names\(who\.map\(\\\.name\)\)\) along"\)\) \{ model\.askAlong\(who\) \}$/, setRight: /Button\((says|model\.words\.loose\(loose, now: model\.now\))\.button\) \{ model\.setRight\(loose\) \}/, decline: /^Button\(say\("(Can't|I can't after all)"\)\) \{ model\.decline\(invite\) \}/ };
  for (const [f, what, line] of taps.filter(([, what]) => buttons[what])) { assert.equal(f, 'AlongScreens.swift'); assert.match(line, buttons[what]); }
  assert.deepEqual(Object.fromEntries(Object.entries(Object.groupBy(taps, ([, what]) => what)).map(([what, all]) => [what, all.length]).filter(([what]) => what !== 'agree')), { askAlong: 1, setRight: 2, decline: 2, bring: 1, join: 1, yes: 1, letsGo: 1 });
  const offer = app.find(([f]) => f === 'Screens/ResultsScreen.swift')[1], along = app.find(([f]) => f === 'Screens/AlongScreens.swift')[1];
  assert.match(offer, /Button\([^\n]*!who\.isEmpty \? model\.words\.yes\(outing, asking: who\) : model\.words\.yes\(outing, in: model\.stall, now: model\.now\)\) \{ go\(asking: who\) \}/, 'the yes that asks somebody has their name on it'); assert.equal(offer.match(/\bgo\(asking: who\)/g).length, 1);
  assert.match(offer, /Button\(model\.words\.yes\(outing, notAsking: who\)\) \{ go\(\) \}/, 'and the other one asks nobody');
  // Several are named as well: whoever a tap tells is in the words on it, and nobody else is told by it.
  assert.match(offer, /let who = model\.asks\(on: outing\)\n/); assert.match(own('setRight'), /for one in loose\.all \{ stall\.tell\(one\.id,/); // With another walk to take its place they hear it with the yes to that, and what they've tapped before said so.
  const swap = readFileSync(new URL('../ios/SweetWalkKit/Sources/SweetWalkCore/Replace.swift', import.meta.url), 'utf8'); assert.match(swap, /guard let old, let was = planned\(old\), plan\?\.id != old else \{ return \}\n\s*for one in counts\(on: was, now: now\) \{ tellItsOff\(one\.id\) \}\n\s*drop\(old, now: now\)/);
  assert.match(own('agree'), /let all = isToBeReplaced \? \[\] : counting\(on: o\); if !all\.isEmpty \{ for one in all \{ stall\.tellItsOff\(one\.id\) \}; saySo\(\) \}/);
  assert.match(along, /let mates = model\.stall\.together\.filter \{ ids\.contains\(\$0\.id\) \}[^]*let says = model\.words\.drops\(mates\)[^]*Button\(model\.isToBeReplaced \? AnywayOrKeep\.words\(model\) : says\.button\) \{ model\.agree\(to: \.tells\(ids\)\) \}/);
  assert.match(along, /let asks = model\.bringingAsks\n[^]*Text\(asks \? say\("Ask \\\(who\.name\)"\) : who\.name\)/, 'whoever is picked with a plan up or out on the walk is asked, and it says so');
  assert.match(own('bring'), /if case \.offer\(let o\) = stall\.phase \{ stall\.bring\(who, on: o\.id\) \} else \{ askAlong\(who\) \}/); assert.match(model, /var bringingAsks: Bool \{ if case \.offer = stall\.phase \{ false \} else \{ true \} \}/, 'both go by the same');
  assert.equal(along.match(/\{ goAlong\(invite\) \}/g).length, 2); for (const line of along.split('\n').filter(l => l.includes('{ goAlong(invite) }'))) assert.match(line, /Button\(say\("(I'm in|Make it my plan)"\)\)/);
});

// Whoever doesn't want to say where they are, or has a phone that doesn't know, once had one button, and it led to Settings.
test('a phone that cannot say where it is leaves a field to type it in, and only one that may not is sent to Settings', () => {
  const read = f => readFileSync(new URL(f, app), 'utf8'), board = read('Screens/Notices.swift'), of = why => new RegExp(`\\n        case \\.${why}:\\n([\\s\\S]*?)\\n        (?://|case )`).exec(board.slice(board.indexOf('private var usual')))[1];
  assert.match(of('location'), /openSettingsURLString[\s\S]*WhereFrom\(model: model\)/); assert.match(of('lost'), /again\(\)[\s\S]*WhereFrom\(model: model\)/); assert.doesNotMatch(of('lost'), /ettings/);
  assert.match(part(board, 'struct WhereFrom'), /PillField\([\s\S]*model\.lookAround\(typed, keeping: keeps\)/);
  assert.match(read('Services/OnPhone.swift'), /throw answer == false \? Trouble\.noLocation : \.noFix/); assert.match(read('Services/OnPhone.swift'), /say\.yield\(\.at\(spot\.fix, old: spot\.old\)\)/, 'how old a place is goes along with it'); const model = read('StallModel.swift'); assert.match(model, /catch Trouble\.noLocation \{ trouble = \.location \} catch Trouble\.noFix \{ trouble = \.lost \}/);
  // Every look starts at the one function that knows about what they've typed. Whoever asks the phone behind its back would run into the same wall again.
  const own = part(model, 'private func here() async throws -> Here'), rest = model.replace(own, '').split('\nstruct ')[0].split('\nfinal class ').slice(0, 2).join(''); assert.match(own, /world\.here\(\)/); assert.doesNotMatch(rest, /await world\.here\(\)/);
  assert.match(part(model, 'func lookAround(_ words: String, keeping: Bool)'), /if keeping \{ stall\.keep\(around: place\) \}/); assert.match(read('Screens/KnowsPages.swift'), /model\.forgetWhere\(\)/);
});

// A name can be nasty, and so can whoever it belongs to. So wherever somebody turns up there's a way to block them and to tell us, also before they've become a friend, and whoever picks a name hears when it won't do.
test('words from other people are looked at, and whoever they come from can be blocked and told about right there', () => {
  const code = readFileSync(new URL('Screens/FriendScreens.swift', app), 'utf8'), view = name => code.split(new RegExp(`\\bstruct ${name}: View \\{`))[1].split('\n}\n')[0];
  for (const [name, opens] of [['Invited', /Button\(say\("Block or report"\)\) \{ withAnimation\(\.quick\) \{ isBlocking = true \} \}/], ['FriendPage', /Button\(say\("Block \\\(who\.name\)"\)\) \{ withAnimation\(\.quick\) \{ isBlocking = true \} \}/]]) {
    const board = view(name); assert.match(board, opens, name); assert.match(board, /\.block\((who\.)?id, true\)/, name); assert.match(board, /WriteAbout\(who: who, model: model\)/, name);
  }
  assert.match(view('WriteAbout'), /model\.write\(about: who\.name\)/); assert.match(view('MePage'), /if !Me\.isKind\(name\) \{ Text\(/);
});

// One tap on "Remove Maya" once took Maya off, on the very board that said she had just said yes.
test('nothing is taken away with a single tap, and it is asked about in one way', () => {
  const boards = readdirSync(new URL('Screens/', app)).map(f => [f, readFileSync(new URL(`Screens/${f}`, app), 'utf8').replace(/^\s*\/\/.*$/gm, '')]), taken = /\.does\(\.(remove|leave|delete)\b|\.does\(\.block\([^)]*, true\)|answer\(\$0, \.\w+\(|model\.(forget|forgetEverything|forgetWhere|takeOffPhoto|takeOff|unwish|remove|drop)\(/;
  // What can be had back right there, and what has a board of its own that asks.
  const fine = [
    ['WishList.swift', 'model.takeOff(place)', 'the list it goes back to has Undo'], ['WishList.swift', 'model.unwish(wish.id)', 'the same button saves it again'],
    ['KnowsPages.swift', 'model.forgetWhere()', 'typed again whenever the phone needs it'], ['KnowsPages.swift', 'model.forget(opinion)', 'a guess about them that they say is wrong'],
    ['GetsYouOut.swift', 'model.takeOff(want)', 'the chip stays, and the next tap picks it again'], ['YouPages.swift', 'model.takeOffPhoto()', 'the photo itself stays among theirs'],
    ['AccountPages.swift', 'private func leave() { isLeaving = true; Task { await book.does(.leave)', 'signing in again gets it back'], ['AccountPages.swift', 'Button(say("Delete my account"))', 'the board that asks'], ['AccountPages.swift', 'Button(say("Delete it without Apple"))', 'the same board'],
    ['FriendScreens.swift', 'Button(say("Remove \\(who.name)")) { Task {', 'the board that asks'],
  ];
  const found = boards.flatMap(([f, code]) => code.split('\n').filter(l => taken.test(l)).map(l => [f, l.trim()])), asked = found.filter(([, l]) => /\b(AreYouSure|RemoveThem)\(/.test(l));
  assert.deepEqual(found.filter(it => !asked.includes(it)).filter(([f, l]) => !fine.some(([where, what]) => where === f && l.includes(what))), [], 'ask first, with AreYouSure'); assert.ok(asked.length >= 5, 'the scan is looking in the right place');
  for (const [f, what] of fine) assert.ok(found.some(([where, l]) => where === f && l.includes(what)), `${f}: ${what} is gone, so take it off the list`);
  // Every one of those asks with the same two buttons, and what brings the question up does nothing else.
  const parts = boards.find(([f]) => f === 'Parts.swift')[1]; assert.match(part(parts, 'struct AreYouSure: View'), /Button\(no\) \{ answer\(false\) \}\.buttonStyle\(PaintedButton\(\)\)\s*if isFinal \{ Button\(yes\) \{ answer\(true\) \}\.buttonStyle\(RedButton\(\)\) \} else \{ Button\(yes\) \{ answer\(true\) \}\.buttonStyle\(OutlinedButton\(\)\) \}/);
  const all = boards.map(([, code]) => code).join('\n'); for (const [says, asks] of [['Remove \\(who.name)', 2], ['Block \\(who.name)', 1], ['Forget this place', 1], ['Erase everything it learned', 1]]) {
    const buttons = all.split('\n').filter(l => l.includes(`Button(say("${says}"))`) && !fine.some(([, what]) => l.includes(what))); assert.equal(buttons.length, asks, says);
    for (const l of buttons) assert.match(l, /Button\(say\("[^"]*"\)\) \{ (withAnimation\(\.quick\) \{ )?(isRemoving = true|isBlocking = true|pages\.wrappedValue\.append\(\.letGo\(who\)\)|forgetting = true|erasing = true)( \})? \}/, l.trim());
  }
});

