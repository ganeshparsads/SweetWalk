// What opens a friend's knock is a program of its own, because iOS starts it while the app is closed and the phone may be locked. So it knows as little as it can: for each friend a name and one key. This holds it to that.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { SAYS } from '../edge/push.mjs';

const at = path => readFileSync(new URL(`../ios/${path}`, import.meta.url), 'utf8'), bare = code => code.replace(/^\s*\/\/.*$/gm, '');
const list = path => Object.fromEntries([...at(path).matchAll(/<key>([^<]+)<\/key>\s*(?:<string>([^<]*)<\/string>|<array>([\s\S]*?)<\/array>)/g)].map(([, key, one, many]) => [key, many === undefined ? one : [...many.matchAll(/<string>([^<]*)<\/string>/g)].map(m => m[1])]));
/** The part of the project that belongs to one program, up to the next one. */
const target = name => at('project.yml').match(new RegExp(`^  ${name}:\\n((?:    .*\\n|\\n|  #.*\\n)+)`, 'm'))[1];

test('it is one file that reads names and keys, and it can reach nobody', () => {
  assert.deepEqual(readdirSync(new URL('../ios/SweetWalkKnock/', import.meta.url)).sort(), ['Info.plist', 'Knock.swift']);
  const code = bare(at('SweetWalkKnock/Knock.swift'));
  assert.deepEqual([...code.matchAll(/^import (\w+)$/gm)].map(m => m[1]).sort(), ['Foundation', 'Security', 'SweetWalkCore', 'UserNotifications'], 'nothing that draws, and nothing that talks to anybody');
  assert.doesNotMatch(code, /URLSession|https?:|Network|UserDefaults|group\.|\bprint\(|NSLog|Logger|os_log/, 'it asks nobody, tells nobody and writes nothing into a log');
  // It looks once, in one place, and can't put anything there or take it away.
  assert.deepEqual([...code.matchAll(/\bSecItem\w+/g)].map(m => m[0]), ['SecItemCopyMatching']); assert.deepEqual([...code.matchAll(/kSecAttr\w+: ([^,\]]+)/g)].map(m => m[1]), ['Knocker.place']);
  assert.doesNotMatch(code, /sweetwalk\.friends|PhoneKeys|Letters|Friends\b/, 'the key that everything between friends hangs on is nothing it knows of');
  // Whatever it makes of a knock comes from the rules, and a knock that can't be opened says what Apple was told.
  assert.equal(code.match(/\.shows\(/g).length, 1); assert.ok(code.includes('say(kept: Heard.unopened)'));
});

test('it asks for no right, and all it can get at is a place of its own in the keychain', () => {
  const its = target('SweetWalkKnock'), app = target('SweetWalk'), widgets = target('SweetWalkWidgets');
  assert.doesNotMatch(its, /ENTITLEMENTS/); assert.doesNotMatch(widgets, /ENTITLEMENTS/); assert.ok(its.includes('PRODUCT_BUNDLE_IDENTIFIER: app.sweetwalk.ios.knock\n'));
  assert.deepEqual([...its.matchAll(/product: (\w+)/g)].map(m => m[1]), ['SweetWalkCore'], 'it takes the rules along, and no picture');
  // Every program can read what lies under its own name without asking. The app is let in there as well, and its own name stays first: whatever it keeps without naming a place, like the key for friends, goes on lying where nobody else can look.
  const rights = list('SweetWalk/Friends.entitlements'); assert.deepEqual(rights['keychain-access-groups'], ['$(AppIdentifierPrefix)app.sweetwalk.ios', '$(AppIdentifierPrefix)app.sweetwalk.ios.knock']);
  assert.ok(app.includes('SweetWalkKnock: $(AppIdentifierPrefix)app.sweetwalk.ios.knock\n')); assert.equal(list('SweetWalk/Info.plist').SweetWalkKnock, rights['keychain-access-groups'][1], 'and the app says it leaves them right there');
  const knock = at('SweetWalkKnock/Info.plist'); assert.ok(knock.includes('<string>com.apple.usernotifications.service</string>') && knock.includes('<string>SweetWalkKnock.Knock</string>')); assert.match(at('SweetWalkKnock/Knock.swift'), /^final class Knock: UNNotificationServiceExtension \{$/m, 'iOS finds it by that name');
});

test('what iOS says when nothing could be opened is there in both languages, word for word what the app would say', () => {
  const words = l => [...at(`SweetWalk/${l}.lproj/Localizable.strings`).matchAll(/^"([^"]+)" = "([^"]+)";$/gm)].map(m => [m[1], m[2]]);
  assert.deepEqual(words('en'), [[SAYS, SAYS]]); const [[key, spanish], ...more] = words('es'); assert.deepEqual([key, more], [SAYS, []]);
  assert.ok(at('SweetWalkKit/Sources/SweetWalkCore/Spanish.swift').includes(`"${SAYS}": "${spanish}"`)); assert.ok(at('SweetWalkKit/Sources/SweetWalkCore/Along.swift').includes(`static let unopened = "${SAYS}"`));
});
