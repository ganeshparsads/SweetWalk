// What can be read off the app's screens without a Mac: whether everybody can read and reach them, and that no screen orders, pays or tells anything by itself. Tests in the app measure real boards (ios/SweetWalkTests, ios/SweetWalkUITests).
import test from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';

const screens = new URL('../ios/SweetWalk/Screens/', import.meta.url), files = readdirSync(screens).filter(f => f.endsWith('.swift')).map(f => [f, readFileSync(new URL(f, screens), 'utf8')]);
/** Every struct on its own, so a rule can ask what's in the same one. */
const structs = files.flatMap(([f, code]) => code.split(/\n(?=(?:private )?struct )/).slice(1).map(it => [it.match(/struct (\w+)/)[1], it.split('\n}\n')[0].replace(/^ *\/\/.*$/gm, ''), f]));
const lines = wrong => files.flatMap(([f, code]) => code.split('\n').flatMap((l, i) => wrong(l.replace(/\/\/.*/, ''), f) ? [`${f}:${i + 1} ${l.trim()}`] : []));

test('text grows with the reader\'s text size', () => {
  // A drawn sign has no words. A poster is drawn at the size it's sent, a day in a month or a week has a seventh of the board, and the name of a place starts from a size that grows.
  const plain = l => l.replace(/Image\(systemName: [^)]*\)\.font\((\.\w+|\.system\([^)]*\))\)/g, ''), [, place] = structs.find(([n]) => n === 'PlaceName'), [, two] = structs.find(([n]) => n === 'WhenCards'), [, button] = structs.find(([n]) => n === 'PaintedButton'); assert.match(place, /@ScaledMetric\(relativeTo: \.title\) private var size: CGFloat = 30\n/);
  // So does the main button.
  assert.match(button, /@ScaledMetric\(relativeTo: \.title3\) private var letters: CGFloat = 18\n/);
  // So do the answers to "When?".
  assert.match(two, /@ScaledMetric\(relativeTo: \.title\) private var one: CGFloat = 1\n/); assert.match(two, /func letters\(_ size: CGFloat\) -> Font \{ \.system\(size: size \* one \* /);
  assert.deepEqual(lines((l, f) => /\.system\(size:/.test(plain(l)) && f !== 'ShareScreen.swift' && !(f === 'YouPages.swift' && /Text\((number|text)\)/.test(l)) && !(f === 'Parts.swift' && (place.includes(l.trim()) || button.includes(l.trim()))) && !(f === 'StartScreen.swift' && two.includes(l.trim()) && /func letters\(/.test(l))), []); assert.ok(lines(l => /\.font\(/.test(l)).length > 50, 'the scan is looking in the right place');
});
// Words that fade along with their button had a contrast of 1.4 on every board, and 3 is the least. `Paint.faded` is what goes behind them instead.
test('a button that can\'t be pressed yet can still be read', () => {
  assert.deepEqual(lines(l => /opacity\([^)]*(isEnabled|isFull)|\.disabled\(.*\.opacity\(/.test(l)), []);
  const styles = files.find(([f]) => f === 'Parts.swift')[1].match(/struct \w+: ButtonStyle \{[\s\S]*?\n\}/g).filter(it => it.includes('.isEnabled')); assert.ok(styles.length >= 2, 'the scan is looking in the right place');
  for (const it of styles) assert.ok(it.includes('paint.fadedColor'), it.slice(0, 60));
});
test('the language can be changed where iOS has it, and what iOS asks for us is in every language the app speaks', () => {
  const at = p => readFileSync(new URL(`../ios/${p}`, import.meta.url), 'utf8'), keys = l => [...at(`SweetWalk/${l}.lproj/InfoPlist.strings`).matchAll(/^"(\w+)" = "[^"]+";$/gm)].map(m => m[1]).sort();
  assert.match(at('project.yml'), /^        UIPrefersShowingLanguageSettings: true$/m); assert.ok(keys('en').length >= 4); assert.deepEqual(keys('es'), keys('en'));
});
// What the plan costs, for how long and which days are free is what Apple says, in the money and the language of whoever reads it. A price that's typed in is wrong for somebody.
test('what the plan costs is only ever what Apple says, and one file asks Apple', () => {
  const all = at => { const from = new URL(at, import.meta.url); return readdirSync(from, { recursive: true }).filter(f => f.endsWith('.swift')).map(f => [f, readFileSync(new URL(f, from), 'utf8').replace(/#if DEBUG[^]*?#endif/g, '').replace(/\/\/.*$/gm, '')]); };
  const app = all('../ios/SweetWalk/').filter(([f]) => !f.startsWith('Debug/')), core = all('../ios/SweetWalkKit/Sources/'); assert.ok(app.length > 30 && core.length > 40, 'the scan is looking in the right place');
  assert.deepEqual([...app, ...core].filter(([, code]) => /(?<![\d.])4[.,]99(?!\d)|\bplus\.monthly\b|"[^"\n]*(?:\$|€|£) ?\d+[.,]\d\d[^"\n]*(?:month|mes)\b/.test(code)).map(([f]) => f), []);
  assert.deepEqual([...app, ...core].filter(([, code]) => /import StoreKit|\bSKTest|\bTransaction\./.test(code)).map(([f]) => f), ['Services/AppleShop.swift']); assert.match(app.find(([f]) => f === 'Services/AppleShop.swift')[1], /forInfoDictionaryKey: "SweetWalkPlus"/);
  // The tests have a shop of their own, with a product that isn't the real one.
  assert.equal(JSON.parse(readFileSync(new URL('../ios/Shop.storekit', import.meta.url), 'utf8')).subscriptionGroups[0].subscriptions[0].productID, 'app.sweetwalk.ios.plus.madeup'); assert.doesNotMatch(readFileSync(new URL('../ios/project.yml', import.meta.url), 'utf8'), /storeKitConfiguration/);
});
// Whoever pays does it on Square's page, in Apple's browser. So there's no place for a card anywhere in the app, and one way to that page.
test('nobody types a card in here, and no screen opens a page to pay on by itself', () => {
  assert.deepEqual(lines(l => /creditCard|cardNumber|securityCode|\bcvv?\b|SecureField|PassKit|PKPayment|ApplePay|StoreKit/i.test(l)), []);
  // What a screen may open is iOS's own Settings: this app's page or the switch for its notifications.
  const day = files.find(([f]) => f === 'DayPicture.swift')[1], toSettings = (l, f) => l.includes('{ if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }') || /openURL\(InSettings\.(?:ours|notifications)\.url\)/.test(l) || f === 'DayPicture.swift' && l.includes('openURL(place.url)');
  assert.match(day, /enum InSettings: CaseIterable \{\n    case ours, notifications\n    @MainActor var url: URL \{ URL\(string: self == \.ours \? UIApplication\.openSettingsURLString : UIApplication\.openNotificationSettingsURLString\)! \}\n\}/); assert.match(day, /struct ToSettings: View \{\n    let words: String, size: Font, place: InSettings\n/); assert.equal(day.split('openURL(place.url)').length, 2);
  assert.deepEqual(lines((l, f) => /pay\(on:|\bCheckout\b|openURL\(|\bLink\(/.test(l) && !toSettings(l, f)), []); assert.equal(lines(l => /model\.pay\(\)/.test(l)).length, 2, 'the scan is looking in the right place');
  const outside = readFileSync(new URL('../ios/SweetWalk/Services/Outside.swift', import.meta.url), 'utf8'), pay = outside.slice(outside.indexOf('func pay(on page: Checkout)')).split('\n    }\n')[0];
  assert.match(pay, /browser\.visit\(page\.url\)/); assert.doesNotMatch(pay, /browser\.app|UIApplication/); assert.doesNotMatch(pay.split('\n').find(l => l.includes('ReceiptLine')), /url|link/); assert.match(outside, /var visit:.*SFSafariViewController\(url: url\)/);
});
// JourneyTests measures the buttons it presses, but it only meets today's words. In June the month before is "May", which is 34 points wide.
test('every kind of button has room for a finger, however short its word', () => {
  const [, parts] = files.find(([f]) => f === 'Parts.swift'), kinds = [...parts.matchAll(/struct (\w+): ButtonStyle \{[\s\S]*?\n\}/g)], least = (it, side) => Math.max(0, ...[...it.matchAll(new RegExp(`min${side}: (\\d+)`, 'g'))].map(m => +m[1]));
  assert.ok(kinds.length >= 4, 'the scan is looking in the right place');
  // One that keeps 16 points or more on both sides of its word is wide enough with a letter in it.
  // Where the height depends on something, the lower one counts.
  const tall = it => { const [, high] = it.match(/\.atLeast\(([^,)]*)/) ?? []; return high ? Math.min(...high.match(/\d+/g).map(Number)) : least(it, 'Height'); };
  for (const [it, name] of kinds) { assert.ok(tall(it) >= 44, name); assert.ok(least(it, 'Width') >= 44 || /padding\(\.horizontal, (20|tight \? \(wide \? 6 : 16\) : 18)\)/.test(it), name) }
});
// "Change of plan" and then "Changed my mind" led back to the walk they'd just called off, and it read like the opposite.
test('the way back from a no says that they go', () => {
  const it = files.find(([f]) => f === 'Notices.swift')[1]; assert.match(it, /Button\(say\("I'll go after all"\)\) \{ Task \{ await model\.back\(\) \} \}/); assert.deepEqual(lines(l => /[Cc]hanged (my|your) mind/.test(l)), []);
});
// The tile on a small card is a drawing, so VoiceOver skips it. The card says the minutes: with the whole outing, by themselves, or in the line that everybody reads.
test('VoiceOver says how far it is on a small card', () => {
  const cards = files.flatMap(([f, code]) => code.split(/\bSmallCard\(minutes: /).slice(1).map(it => [f, it.split('\n').slice(0, 3).join('\n')])); assert.ok(cards.length >= 6, 'the scan is looking in the right place');
  assert.deepEqual(cards.filter(([, it]) => !/ detail: model\.words\.next\(/.test(it) && !/\.accessibilityLabel\([^\n]*\.spoken\(o\)/.test(it) && !/\.accessibilityValue\(say\("\\\([\w.[\]]+\.minutes\) minutes"\)\)/.test(it) && !/ detail: detail, go: go\)/.test(it)).map(([f]) => f), []);
});

// They let it look at their calendar, so what it sees there is said wherever it shows.
test('wherever somebody\'s day is shown it says what the app sees of it, and no name of anything in it is there', () => {
  const who = what => structs.filter(([, it]) => what.test(it)).map(([n]) => n).sort(), shows = [...who(/\bTheirDay\(model: /), 'ThatDay'].sort(); assert.ok(shows.length >= 3, 'the scan is looking in the right place'); assert.deepEqual(who(/\bWhatItSees\(model: /), shows);
  // The picture is drawn from the core's day, and nothing in the app reads a calendar beside it.
  assert.match(structs.find(([n]) => n === 'DayPicture')[1], /let day: OneDay, model: StallModel\n/); assert.deepEqual(lines(l => /Planner\.(windows|chances)|\.stall\.(look\(of|lines)|\bEvent\(/.test(l)), []);
});
// A walk or an order that isn't real must never pass for a real one.
test('two ways lead to practice: its row in the settings, and its link', () => {
  const doors = lines(l => /(?<!self)\.practice\b(?!\()/.test(l) && !/^\s*(case \.start\?|case \.practice:)/.test(l) && !/^\s*case \.settings\?/.test(l)); assert.equal(doors.length, 2, doors.join('\n'));
  assert.ok(doors.some(l => /\.onOpenURL \{ if Stall\.isPractice\(\$0\) \{ pages = \[\.practice\] \}/.test(l))); assert.ok(doors.some(l => /RowButton\(say\("Try your helper"\), say\("Order from a made-up shop\. Nobody is charged\."\)\)/.test(l)), 'and the row says that the shop is made up');
});
// Nothing is ordered for anybody who hasn't said how much may be spent.
test('the helper orders nothing until an amount is set, and only the slider sets it', () => {
  const [, its] = structs.find(([n]) => n === 'Spending'); assert.match(its, /Slide\(say\("Weekly budget"\), Rules\.spending, at: model\.stall\.rules\.week,[^\n]*\{ model\.spend\(\$0\) \}/); assert.equal(lines(l => /\.spend\(|orderAhead|rules\.ordersAhead/.test(l)).length, 1, 'nothing else sets it');
  // The offer on a plan leads to the amount, and says yes to nothing by itself.
  assert.match(lines(l => /case \.turnOn: Button/.test(l))[0], /\{ pages\.wrappedValue\.append\(\.budget\) \}\s*$/);
});
// "It's colder than you like" came with "US weather service" under it. Who said something is known where it's said, in Words.
test('no screen says by itself who said it', () => assert.deepEqual(lines(l => /say\("(US weather service|You said go anyway)"\)/.test(l)), []));
// "The most it may spend in a week" alone sounded as if it could spend that much without a word. Whoever has let it order by itself reads that there, and up to how much.
test('wherever a week\'s limit is shown it says whether every order is asked about first', () => {
  const kit = f => readFileSync(new URL(`../ios/SweetWalkKit/Sources/SweetWalkCore/${f}`, import.meta.url), 'utf8'), shows = structs.filter(([, it]) => /\bRules\.weeks\b|\bbudget\(/.test(it)); assert.ok(shows.length >= 1); for (const [name, it] of shows) assert.match(it, /words\.asks\(model\.stall, now: model\.now\)|words\.lettingItOrder\(/, name);
  const all = readdirSync(new URL('../ios/SweetWalkKit/Sources/SweetWalkCore/', import.meta.url)).filter(f => f.endsWith('.swift') && !['Spanish.swift', 'LastLook.swift', 'Permit.swift', 'Call.swift'].includes(f)).flatMap(f => kit(f).split('\n').filter(l => /budget\([^)]*week/.test(l)).map(l => [f, l])); assert.ok(all.length >= 3, 'the scan is looking in the right place');
  // The last look has it as well, and that's where it asks. So have the board that a yes in advance is given on and the one before a call.
  assert.deepEqual(all.filter(([, l]) => !/ \+ asksFirst\b| \+ \(asks \?\? asksFirst\)|and by itself up to|it won't order anything/.test(l)).map(([f, l]) => `${f}: ${l.trim().slice(0, 160)}`), [], 'a new place that shows it says so too');
});
test('no slider for this walk goes past the longest walk they have allowed', () => {
  assert.deepEqual(files.flatMap(([, code]) => [...code.matchAll(/Slide\(say\("Minutes to get there"\), ([^\n]*?), at:/g)].map(m => m[1])), ['Scale.minutes(upTo: model.stall.rules.longestWalk)']);
});
test('looking farther says when it changes a setting for good', () => {
  const [, farther] = structs.find(([n]) => n === 'Farther'); assert.match(farther, /means = minutes > model\.stall\.rules\.longestWalk \? say\("This changes My kind of walk"\) : nil/); assert.match(farther, /TwoLines\(words, means\)/); assert.match(farther, /\.accessibilityHint\(means \?\? ""\)/);
});
test('of the places somebody wants to go only a name they type goes to the map', () => {
  assert.match(structs.find(([n]) => n === 'WishesPage')[1], /await model\.places\(called: words\)/);
  // Nothing that's sent is made from the list: only the look and the page read it.
  const core = new URL('../ios/SweetWalkKit/Sources/SweetWalkCore/', import.meta.url), reads = readdirSync(core).filter(f => /\bwishes(ToGo|Done|ToLookFor)?\b\s*[.({]/.test(readFileSync(new URL(f, core), 'utf8').replace(/\/\/.*$/gm, '').replace(/(about|note|asked)\.wishes/g, ''))); assert.ok(reads.length > 3, 'the scan is looking in the right place');
  assert.deepEqual(reads.filter(f => !['SavedPlace.swift', 'Stall.swift', 'Look.swift', 'Note.swift', 'You.swift', 'WantToGo.swift'].includes(f)), []);
});
// Three things that iOS does by itself: a comma behind each line it joins, also behind a full stop ("home by 1:18., Wet and 55°."); a row that's made twice loses VoiceOver its place when the other one comes; and the last line of a text has no size when the one before it ends in "\n", so no finger finds it.
test('what VoiceOver reads is whole, stays where it is, and can be found by a finger', () => {
  assert.deepEqual(lines(l => /children: \.combine/.test(l)), []); assert.deepEqual(lines(l => /accessibilityLabel\("\\\([^"]*\), \\\(/.test(l)), [], 'a name that\'s put together by hand goes through `aloud`'); assert.ok(lines(l => /\.readsAsOne\(/.test(l)).length > 15, 'the scan is looking in the right place');
  assert.deepEqual(lines(l => /ViewThatFits/.test(l) && !/ViewThatFits\(in: \.vertical\)/.test(l)), []);
  const kit = f => readFileSync(new URL(`../ios/SweetWalkKit/Sources/SweetWalkCore/${f}`, import.meta.url), 'utf8').split('\n').filter(l => !/^\s*\/\//.test(l)); assert.deepEqual(lines(l => l.includes('\\n') && !l.includes('.hidden()')), []);
  // What goes into the calendar isn't on a board.
  assert.deepEqual([...kit('Words.swift'), ...kit('Spanish.swift')].filter(l => l.includes('\\n') && !/^\s*note: \(note/.test(l)), []); assert.match(kit('Words.swift').join('\n'), /static let newLine = "\\u\{2028\}"/);
});
// Whom they've ticked is between them and their phone until a yes with the names on it.
test('nothing that reaches a server, a map or a log knows who is ticked', () => {
  const app = readdirSync(new URL('../Services/', screens)).filter(f => f.endsWith('.swift')).map(f => [f, readFileSync(new URL(`../Services/${f}`, screens), 'utf8')]), core = new URL('../../SweetWalkKit/Sources/SweetWalkCore/', screens), kit = readdirSync(core).filter(f => f.endsWith('.swift')).map(f => [f, readFileSync(new URL(f, core), 'utf8')]);
  assert.ok(app.length > 5 && kit.length > 50, 'the scan is looking in the right place'); const knows = ([, code]) => /\b(ticked|ticks|leftOut|Ticked)\b(?! by| along)/.test(code.replace(/\/\/.*/g, ''));
  assert.deepEqual(app.filter(knows).map(([f]) => f), []); assert.deepEqual(kit.filter(knows).map(([f]) => f).sort(), ['Party.swift', 'Stall.swift', 'Together.swift']);
});
// Swift stops the app at launch when a table has a line twice, and doesn't say which.
test('every line in Spanish is there once', () => {
  const code = readFileSync(new URL('../ios/SweetWalkKit/Sources/SweetWalkCore/Spanish.swift', import.meta.url), 'utf8'), tables = code.split(/static let \w+: \[String: String\] = \[/).slice(1).map(t => t.slice(0, t.search(/\n    \]/)));
  assert.equal(tables.length, 2);
  for (const table of tables) { const keys = [...table.matchAll(/"((?:[^"\\]|\\.)*)":\s*"(?:[^"\\]|\\.)*"/g)].map(m => m[1]); assert.ok(keys.length > 50); assert.deepEqual(keys.filter((k, i) => keys.indexOf(k) !== i), []); }
});
// Whoever is made dizzy by a screen that turns, and whoever listens to it, is why this is held here as well.
test('only a card turns over, and never the screen around it', () => {
  const of = name => structs.find(([n]) => n === name)[1], all = files.map(([, code]) => code.replace(/\/\/.*$/gm, '')).join('\n');
  assert.deepEqual(lines(l => /rotation3DEffect|: GeometryEffect\b|CATransform3D|projectionEffect/.test(l)).map(l => l.replace(/:\d+ /, ' ')), ['TwoSided.swift struct Turns: GeometryEffect {']);
  assert.deepEqual([...all.matchAll(/(?<!struct )\b(Turns|Flip)\(/g)].map(m => m[1]), ['Flip', 'Flip', 'Turns']); assert.equal(of('TwoSided').split('Flip(').length, 3); assert.equal(of('Flip').split('Turns(').length, 2);
  // A card in the row, the one that says what didn't fit, and all that's between the bar and the menu on a board that's one sign. `Turning` holds which side is up, and turns nothing itself.
  assert.deepEqual(lines(l => /(?<!struct )\bTwoSided\(/.test(l)).map(l => l.split(':')[0]).sort(), ['DidntFit.swift', 'Parts.swift', 'ResultsScreen.swift']); assert.match(of('SuggestionCard'), /TwoSided\(/); assert.match(of('TurnsOnItsBoard'), /TwoSided\(/); assert.doesNotMatch(of('Turning'), /TwoSided|BackOfSign|Flip/);
  assert.doesNotMatch(all, /\bWall\b/);
  // A finger can't be tried out on a Mac: a tap is taken on the back, and anywhere on the card for as long as it's on its way. LoopTests does it with a finger.
  assert.match(of('TwoSided'), /\.contentShape\(\.rect\)\.gesture\(TapGesture\(\)\.onEnded \{ turnOver\(\) \}, isEnabled: isOver \|\| isMoving\)/);
  // Nor can VoiceOver: it goes to the name on the back, and from there to the button that turned it.
  assert.match(of('BackOfSign'), /NameOut\([^\n]*\.hearsItTurn\(onTheBack: true\)/); assert.match(of('TurnsOver'), /\.hearsItTurn\(onTheBack: false\)/); assert.match(of('HearsItTurn'), /accessibilityFocused\(\$isHeard\)[^]*wasAway = false; isHeard = true/);
  // On a board in the walk's own color its two are the other way round, so it's still a card.
  assert.match(of('BackOfSign'), /paint = outing\.paint\.standing\(on: board\)/);
});
// They stand on the pavement with it: the question, two answers, and a warning before the tap.
test('when: the page is its question and three answers', () => {
  const [, page] = structs.find(([n]) => n === 'WhenScreen'), [, cards] = structs.find(([n]) => n === 'WhenCards');
  for (const [name, code] of [['WhenScreen', page], ['WhenCards', cards]]) assert.doesNotMatch(code, /TheirDay|DayPicture|DayLines|WhatItSees|WhatItNeeds|letItSee|\.lets\b|\.sees\b|\.needs\b/, `${name} has more on it than the question`);
  assert.deepEqual([...page.matchAll(/\bsay\("([^"]+)"\)/g)].map(m => m[1]), ['When?', 'Get me moving', "I'm in the mood for"], 'the question and the line at the top'); assert.doesNotMatch(page, /\bButton\b/);
  // What there is to pick from is the core's to say, and it says three at the most: later today is only there while there is some of it.
  assert.match(page, /WhenCards\(times: model\.times\(for: what, asOf: now, from: earliest\)/); assert.match(readFileSync(new URL('../ios/SweetWalkKit/Sources/SweetWalkCore/When.swift', import.meta.url), 'utf8'), /return \[Choice\(when: \.now, [^\n]*\), later, tomorrow \?\? Choice\(when: \.tomorrow\)\]\.compactMap/);
  // What the weather service warns of comes before everything else that's said about a time, on each. If it comes in while somebody's reading, the tap that was on its way doesn't count.
  assert.match(cards, /Group \{\n\s*if let warning = means\.warning \{ Warns\(words: warning\)[^\n]*\}\n\s*Text\(means\.leave\)[^\n]*\n\s*Text\(means\.sky \?\? " "\)/); assert.equal(cards.split('lines(time.means)').length, 3, 'on the card and under the slider'); assert.match(cards, /\.buttonStyle\(Pressed\(\)\)\.landing\("[^\n]*"\)\.steady\(time\.means\.warning\)\n/);
  // Later today and tomorrow are only their words until one is opened.
  const closed = cards.slice(cards.indexOf('func closed('), cards.indexOf('func card(')); assert.match(closed, /Text\(time\.means\.name\)/); assert.doesNotMatch(closed, /lines\(|\.leave|\.sky|spoken|warning/);
});
test('iOS brings what belongs in the two fields for signing in by email', () => {
  const file = name => files.find(([f]) => f === name)[1], parts = file('Parts.swift'), boards = file('ByEmail.swift');
  assert.match(parts, /\.keyboardType\(takes == \.email \? \.emailAddress : takes == \.code \? \.numberPad : \.default\)\.textContentType\(takes == \.email \? \.emailAddress : takes == \.code \? \.oneTimeCode : nil\)/); assert.match(parts, /\.autocorrectionDisabled\(isName \|\| takes != nil\)\.textInputAutocapitalization\(takes == nil \? nil : \.never\)/);
  assert.deepEqual([...boards.matchAll(/PillField\(label: say\("([^"]+)"\)[^\n]*?(?:takes: \.(\w+))?, goes: true/g)].map(m => [m[1], m[2]]), [['Your email address', 'email'], ['The code', 'code']]); assert.equal(files.flatMap(([, text]) => text.match(/takes: \./g) ?? []).length, 2, 'and no other field asks for either');
});
