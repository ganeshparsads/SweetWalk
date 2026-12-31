// What moves or comes up by itself: it stands still for whoever asked for that, and it never gets under a finger that was on its way to say yes. MotionTests watches the real board do it.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';

const app = new URL('../ios/SweetWalk/', import.meta.url), files = readdirSync(app, { recursive: true }).filter(f => f.endsWith('.swift') && !f.startsWith('Debug/')).map(f => [f, readFileSync(new URL(f, app), 'utf8').replace(/^\s*\/\/.*$/gm, '')]);
const where = wanted => files.flatMap(([f, code]) => [...code.matchAll(wanted)].map(m => [f, m[1] ?? m[0]])), code = f => files.find(([name]) => name === f)[1];
/** From an opening brace to the one that closes it. */
const block = (text, from) => { let depth = 0, i = text.indexOf('{', from); const start = i; do depth += { '{': 1, '}': -1 }[text[i]] ?? 0; while (depth && ++i < text.length); return [start, i]; };

// The taps in the hand stay, because Reduce Motion is about the eyes.
test('with Reduce Motion whatever takes a moment\'s time asks about it first', () => {
  const moving = files.flatMap(([f, text]) => text.split('\n').filter(l => /Moment\.\w+\.lasts|\.lighting,|\? \.going :/.test(l) && !/^\s*static (let|var|func)/.test(l)).map(l => [f, l.trim()]));
  assert.ok(moving.length >= 5, 'the scan is looking in the right place'); assert.deepEqual(moving.filter(([, l]) => !/\bcalm\b/.test(l)), []);
});
// "Invite a friend" turned into "Have it ready" under a finger once, and the order was one tap away.
// The tap that shows a place on Apple Maps comes and goes with what's known about its hours, so it's part of the same rule.
test('a button that can turn into another one by itself is steady first', () => {
  const plan = code('Screens/SignScreen.swift'), [a, b] = block(plan, plan.indexOf('var decision: some View')), it = plan.slice(a, b);
  const places = [...it.matchAll(/ZStack \{/g)].map(m => { const [from, to] = block(it, m.index); return [it.slice(from, to), it.slice(to + 1).trimStart().split('\n')[0]]; });
  assert.equal(places.length, 3); assert.match(places[0][0], /if asks \{ first \}/); assert.match(places[0][1], /\.steady\(First\(ahead: asks \? ahead : nil, mayLeave: mayLeave\)\)/);
  assert.match(places[1][0], /model\.turnTo\(own\)/); assert.match(places[1][1], /\.steady\(First\(ahead: own\.map \{ \.page\(\$0\) \}, mayLeave: asks && mayLeave, looksUp: looksHere\)\)/); assert.match(places[2][0], /\{ leave \}/);
  assert.match(it.slice(it.lastIndexOf('ZStack {')), /\}\s*\.steady\(isCrowded \? mayLeave : nil\)/); assert.ok(!it.replace(/ZStack \{[^\n]*|if asks \{ first \}[^\n]*/g, '').includes('leave }'), 'leaving is on no button that isn\'t');
  assert.match(places[1][0], /else if looksHere \{ LookItUp\(/); assert.equal(plan.split('LookItUp(').length, 2, 'and it stands nowhere else on a plan');
  // Whom it asks along comes and goes by itself as well: with what a friend answers, and with what they go by.
  const asks = code('Screens/AlongScreens.swift'), one = asks.indexOf('ZStack {', asks.indexOf('struct AskButton')), [from, to] = block(asks, one); assert.match(asks.slice(from, to), /model\.askAlong\(who\)/); assert.ok(asks.slice(to + 1).trimStart().startsWith('.steady(asks)'));
  assert.equal(plan.split('AskButton(').length, 4); assert.ok(!plan.includes('InviteButton('), 'and there\'s no second way of asking beside it');
  assert.match(code('Screens/BackOfSign.swift'), /ZStack \{ if looksUp \{ LookItUp\([^\n]*\} else \{ Button\(say\("Show the way"\)\)[^\n]*\.steady\(looksUp\)\n/);
});
// A new price comes up by itself on the walk, where "I'm there" was.
test('so is every board that comes up by itself, and nothing but a tap says yes to a price', () => {
  const root = code('Screens/RootView.swift'), [, end] = block(root, root.indexOf('ZStack {', root.indexOf('private var stage: some View'))); assert.match(root, /var body: some View \{\s*stage\s*\.background/); assert.ok(root.slice(end + 1).trimStart().startsWith('.steady(model.matter).steady(model.stall.hasTurned).steady(between)\n'));
  // The next walk is worked out a moment after "Not today", and its button is where "I'll go after all" was.
  const notes = code('Screens/NotQuite.swift'), [from, to] = block(notes, notes.indexOf('Group {', notes.indexOf('struct KeepNext'))); assert.ok(notes.slice(from, to).includes('model.keepNext()') && notes.slice(from, to).includes('model.seeAllNext()'));
  assert.ok(notes.slice(to + 1).trimStart().startsWith('.modifier(JustUp())')); assert.match(notes, /struct JustUp: ViewModifier \{\s*@State private var isUp = false\s*func body\(content: Content\) -> some View \{ content\.disabled\(!isUp\)\.task \{ if \(try\? await Task\.sleep\(for: \.seconds\(Moment\.steady\)\)\) != nil \{ isUp = true \} \} \}/);
  // There's one yes to an order, on the last look, and the button hands back what the board was drawn from. It takes no taps at first, neither where the plan's own button was nor when a price has just changed.
  const calls = where(/[^\n]*\.haveItReady\([^\n]*/g).filter(([f]) => f.startsWith('Screens/')); assert.deepEqual(calls.map(([f]) => f), ['Screens/LastLook.swift']); assert.match(calls[0][1], /if let button = it\.says\.button \{ Button\(button\) \{ model\.haveItReady\(it\.deal\);/);
  const last = code('Screens/LastLook.swift'), [open, shut] = block(last, last.indexOf('ZStack {', last.indexOf('struct OneYes'))); assert.ok(last.slice(open, shut).includes(calls[0][1].trim())); assert.match(last.slice(shut + 1).trimStart(), /^\.steady\(it\.deal\)\.modifier\(JustUp\(\)\)\n/);
  assert.match(code('Screens/SignScreen.swift'), /case \.ready: Button\(say\("See the order"\)\) \{ pages\.wrappedValue\.append\(\.lastLook\) \}/); for (const f of ['Screens/RootView.swift', 'Screens/PracticeScreens.swift']) assert.match(code(f), /\.steady\((model|practice\.day\?)\.stall\.run\?\.isWanted == true\)/, `${f}: a second tap on the yes isn't one on what comes up in its place`);
  // One yes for a whole week stands where the row that led to it was. It goes by the same: just what's on the board, and no taps at first.
  assert.match(code('Screens/PlannedForThem.swift'), /Button\(words\.agree\(week\)\) \{ model\.agree\(to: week\); goBack\?\(\) \}\.buttonStyle\(PaintedButton\(\)\)\.steady\(week\)\.modifier\(JustUp\(\)\)\n/); assert.equal(where(/\.agree\(to: week\)/g).filter(([f]) => f.startsWith('Screens/')).length, 1);
  // The same goes for a table: the button has its time and its number of people on it, and hands those back.
  const holds = where(/[^\n]*\bmodel\.hold\([^\n]*/g).filter(([f]) => f.startsWith('Screens/')); assert.equal(holds.length, 2);
  for (const [f, line] of holds) assert.match(line, /Button\((said|model\.words\.holding\(open, at: starts, for: party\))\.button \?\? ""\) \{ model\.hold\(open\.deal\(at: starts, for: party\), (then|its)\)[^\n]*\.steady\(open\)/, f);
  assert.ok(code('Screens/AheadScreens.swift').includes('said = model.words.holding(open, at: starts, for: party)'));
  // With it goes what the board said is in the way of that time, and of no other.
  for (const [f, its] of [['Screens/AheadScreens.swift', 'then = model.with(starts)'], ['Screens/HelperPages.swift', 'its = model.with(starts)']]) assert.ok(code(f).includes(its), f);
});
// iOS puts its question right across the screen, and only once, ever. So what there would be is said first, and only a tap on a button that says so makes iOS ask.
test('iOS is asked about reminders by the buttons that say what for, and from nowhere else', () => {
  // Apple Health is asked in its own words, about something else.
  assert.deepEqual(where(/requestAuthorization\((?!toShare:)/g).map(([f]) => f), ['Services/OnPhone.swift']); assert.deepEqual([...new Set(where(/requestAuthorization\(toShare:/g).map(([f]) => f))], ['Services/AppleHealth.swift']); assert.deepEqual(where(/[^\n]*\baskToNotify\(\)[^\n]*/g).filter(([, l]) => !/^\s*func /.test(l)).map(([f]) => f), ['StallModel.swift']);
  assert.deepEqual(where(/model\.askToRemind\(\)/g).map(([f]) => f).sort(), ['Screens/LimitsPage.swift', 'Screens/Welcome.swift']);
  // Setup asks on the way on from the board that says which there would be, right above the button, and only while nobody has asked. Their first walk waits for the answer.
  const setup = code('Screens/Welcome.swift'); assert.match(setup, /if let tells = model\.tells \{ Whole\(tells, \.aside\) \}\n\s*if !isLarge \{ firstWalk \}/); assert.match(setup, /guard model\.tells != nil else \{ return model\.welcome\(\) \}\n\s*isAsked = true; Task \{ await model\.askToRemind\(\); isAsked = false; model\.welcome\(\) \}/);
  assert.match(code('StallModel.swift'), /var tells: String\? \{ lets\?\.notices == \.unasked \? words\.notices\(friends: friends != nil\) : nil \}/);
  const model = code('StallModel.swift'), of = name => { const [a, b] = block(model, model.indexOf(`func ${name}()`)); return model.slice(a, b); }; assert.ok(of('askToRemind').includes('askToNotify()')); assert.match(code('Screens/SignScreen.swift'), /Task\.sleep\(for: \.seconds\(Moment\.still\)\)\) != nil else \{ return \}\s*await model\.offerToRemind\(\)/);
  // On the board they pick first, and iOS hears nothing of whoever wants neither.
  assert.match(code('Screens/SettingsPage.swift'), /Button\(model\.words\.remindMe\(picked\)\) \{ let picked = picked; done\(\); Task \{ await model\.remindMe\(picked\) \} \}/); assert.match(model, /stall\.remind\(of\)\s*if of\.isAny \{ await askToRemind\(\) \} else \{ passReminders\(\) \}\s*await remind\(\)/); assert.match(of('offerToRemind'), /guard let notices = lets\?\.notices, notices != \.no else \{ return await askToRemind\(\) \}/);
  assert.match(code('Screens/LimitsPage.swift'), /case \.notices: Button\(say\("Tell me"\)\) \{ Task \{ await model\.askToRemind\(\) \} \}/);
  // The word about the next walk is a yes of its own, and only a tap on its switch or its button gives it.
  assert.match(code('Screens/LimitsPage.swift'), /case \.tellMe: Button\(say\("Tell me"\)\) \{ model\.tellMe\(true\) \}/); assert.match(code('Screens/SettingsPage.swift'), /Toggle\(isOn: Binding \{ model\.tellsMe \} set: \{ model\.tellMe\(\$0\) \}\) \{ Text\(say\("When there's time for a walk, once a day at most"\)\) \}/);
  // Whatever opens the app for something says so, and then no suggestion comes up by itself in front of it.
  assert.match(code('Screens/RootView.swift'), /\.onOpenURL \{ if Stall\.isPractice\(\$0\) \{ pages = \[\.practice\] \} else \{ befriend\(\$0\) \}; model\.comesForThis\(\) \}/);
  for (const [name, says] of [['opened(by kind:', 'comesForThis();'], ['opened(by ring:', 'comesForThis()'], ['answer(_ reply: Heard.Reply', 'if reply == .isIn { comesForThis() }'], ['answer(_ reply: Reply', 'case .asksWhen(let want): comesForThis();']]) { const [a, b] = block(model, model.indexOf(`func ${name}`)); assert.ok(a > 0 && model.slice(a, b).includes(says), name); }
  // And never right behind the question about their calendar.
  assert.doesNotMatch(of('askForCalendar'), /askTo/);
});
