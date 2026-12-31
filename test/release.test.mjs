// How a change gets from main to the testers' phones. The scripts are the real ones, and nothing here reaches Apple, a Keychain or anybody's account.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { appendFileSync, cpSync, existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, symlinkSync, unlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, join } from 'node:path';
import test, { after } from 'node:test';
import { APP, FRIENDS, KNOCK, PROJECT, RIGHT, ROOT, SAID, SOMEBODY, VALUES, WIDGETS, app, apple, files, program, put, read, rights, tidy, yaml } from './apple.mjs';
import { found } from './private.mjs';

const SCRIPTS = readdirSync(join(ROOT, 'ios/ci_scripts')).filter(f => /\.(sh|py|mjs)$/.test(f)).map(f => `ios/ci_scripts/${f}`), FLOWS = readdirSync(join(ROOT, '.github/workflows')).map(f => `.github/workflows/${f}`), PAGE = 'docs/releasing.md';
const pin = name => new RegExp(`^${name}=(.*)$`, 'm').exec(read('ios/ci_scripts/tools.sh'))[1], version = /^MARKETING_VERSION = (.*)$/m.exec(read('ios/SweetWalk.xcconfig'))[1];
/** Without what a line says to people. */
const code = text => text.split('\n').map(l => l.replace(/(^|\s)(#|\/\/).*$/, '')).join('\n');
/** Each case on a computer of its own, a few at a time. */
const each = async (cases, go) => { const left = [...cases.entries()]; await Promise.all(Array.from({ length: 8 }, async () => { for (let next; (next = left.shift());) await go(...next[1], next[0]); })); };
/** It ended red, said why, and left nothing that a build could use. */
const stopped = ({ code, said }, why, mac) => { assert.equal(code, 1, `it has to end red: ${why}\n${said}`); assert.match(said, why); if (mac) assert.ok(!existsSync(mac.settings), 'no settings are left for a build'); };
after(tidy);

// From main, and nothing else

const WRONG = [
  ['CI_XCODE_CLOUD', ['true', 'FALSE']], ['CI_BRANCH', ['develop', 'main2', 'Main', 'feature/main']], ['CI_GIT_REF', ['refs/heads/develop', 'refs/tags/main', 'refs/pull/7/merge', 'main']],
  ['CI_START_CONDITION', ['pr_open', 'pr_update', 'schedule', 'tag', 'manual_rebuild']], ['CI_XCODEBUILD_ACTION', ['build', 'analyze', 'build-for-testing', 'test-without-building']], ['CI_XCODE_SCHEME', ['Released', 'detour']],
  ['CI_PRODUCT_PLATFORM', ['macOS', 'watchOS']], ['CI_COMMIT', ['main', 'HEAD', 'a'.repeat(40), 'A'.repeat(40), 'abc1234']], ['CI_BUILD_NUMBER', ['0', '-1', '012', '1.2', '12a', '9'.repeat(19)]], ['RELEASES', ['ON', 'yes', '1', 'paused']],
].flatMap(([name, wrong]) => [undefined, '', ...wrong].map(v => [name, v]));
const ALSO = [['CI_TAG', 'v1'], ['CI_PULL_REQUEST_NUMBER', '7'], ['CI_PULL_REQUEST_SOURCE_BRANCH', 'main'], ['CI_PULL_REQUEST_SOURCE_REPO', 'somebody/else'], ['CI_PULL_REQUEST_ANYTHING_NEW', 'x']];

test('nothing but main is released: each of the three scripts stops when something is missing or different, before it does anything', async t => {
  const mac = apple(t), checked = apple(t), good = app(mac), theirs = app(checked), names = new Set(), short = WRONG.filter(([name, v]) => v === undefined || v && !names.has(name) && names.add(name)); assert.equal(short.length, 20);
  assert.equal((await checked.before()).code, 0); const before = checked.calls().length;
  for (const [script, go, wrong] of [
    ['before', more => mac.before(more), WRONG], ['after', more => mac.after(good, more), short],
    // Apple promises nothing to a step inside the build. What it doesn't see there has been checked by the script before, and the next test is about that.
    ['built', more => checked.built(theirs, more), short.filter(([name, v]) => v !== undefined || name === 'CI_XCODE_CLOUD')],
  ]) await each([...wrong, ...ALSO], async (name, value) => {
    const { code, said } = await go({ [name]: value }), what = `${script}: ${name} is ${value === undefined ? 'missing' : `"${value}"`}`; assert.equal(code, 1, what); assert.match(said, /^error: [^\n]+\.\n/, what);
  });
  assert.deepEqual(mac.calls(), [], 'nothing was fetched, tested or looked at'); assert.equal(checked.calls().length, before); assert.ok(!existsSync(mac.settings)); assert.ok(!existsSync(mac.note));
});
test('the last step of the build goes by what the script before it saw, and without that script nothing is built', async t => {
  const mac = apple(t), good = app(mac), none = Object.fromEntries([...WRONG.map(([name]) => name).filter(name => name !== 'CI_XCODE_CLOUD'), ...Object.keys(VALUES)].map(name => [name, undefined]));
  // Everything around it is right, and still nobody has checked anything.
  for (const more of [{}, none]) stopped(await mac.built(good, more), /The checks before the build weren't green/, mac);
  assert.equal((await mac.before()).code, 0); assert.deepEqual(await mac.built(good, none), { code: 0, said: '' });
  for (const [bad, why] of [[{ with: { SWEETWALK_HOME: 'answers.somebody.madeup' } }, /SweetWalkHome isn't/], [{ with: { SWEETWALK_KEY: 'x'.repeat(43) } }, /SweetWalkKey isn't/], [{ with: { SWEETWALK_COMMIT: 'b'.repeat(40) } }, /SweetWalkCommit isn't/], [{ with: { CURRENT_PROJECT_VERSION: '11' } }, /CFBundleVersion isn't/]]) stopped(await mac.built(app(mac, bad), none), why);
});
test('a pull request from a fork whose branch is called main is still a pull request', async t => {
  const mac = apple(t); stopped(await mac.before({ CI_PULL_REQUEST_NUMBER: '7', CI_PULL_REQUEST_SOURCE_REPO: 'somebody/fork' }), /This is a pull request/, mac); assert.deepEqual(mac.calls(), []);
});
test('files that changed since the commit was fetched stop it, and so does a commit that is not the one', async t => {
  await each([[mac => appendFileSync(join(mac.repo, 'ios/project.yml'), '# x\n')], [mac => put(join(mac.repo, 'ios/SweetWalk/New.swift'), '')], [mac => unlinkSync(join(mac.repo, 'shared/places.json'))]], async change => { const mac = apple(t); change(mac); stopped(await mac.before(), /Files changed since/, mac); assert.deepEqual(mac.calls(), []); });
  const mac = apple(t); rmSync(join(mac.repo, '.git'), { recursive: true }); stopped(await mac.before(), /isn't the commit this release is for/, mac);
  // One that's really there is the dangerous one: the checks would run on it, and Apple would build the other.
  const two = apple(t, { change: repo => appendFileSync(join(repo, 'package.json'), '\n') }), [now, earlier] = spawnSync('git', ['-C', two.repo, 'rev-list', 'HEAD'], { encoding: 'utf8' }).stdout.trim().split('\n'); assert.equal(now, two.commit);
  stopped(await two.before({ CI_COMMIT: earlier }), /isn't the commit this release is for/, two); assert.deepEqual(two.calls(), []); assert.equal((await two.before()).code, 0);
});

// The pause

test('one word pauses it, in every script', async t => {
  const mac = apple(t), good = app(mac); for (const go of [() => mac.before({ RELEASES: 'off' }), () => mac.after(good, { RELEASES: 'off' })]) stopped(await go(), /Releases are paused/, mac);
  assert.deepEqual(mac.calls(), []); assert.ok(!existsSync(mac.note)); assert.equal((await mac.before()).code, 0); stopped(await mac.built(good, { RELEASES: 'off' }), /Releases are paused/);
});

// The checks

const CHECKS = ['npm ci --ignore-scripts', 'npm test', 'swift test --package-path ios/SweetWalkKit'];
test('a release runs the checks a pull request runs and the tests of the core, on the same commit, and writes the settings only when all of them are green', async t => {
  // GitHub leaves out the last one, which takes a Mac.
  assert.deepEqual(yaml(read(FLOWS[0])).jobs.offline.steps.map(s => s.run).filter(Boolean), CHECKS.slice(0, -1));
  const mac = apple(t), { code, said } = await mac.before(); assert.equal(code, 0, said); assert.match(said, new RegExp(`All green\\. Version ${version} \\(12\\) may be built from ${mac.commit.slice(0, 7)}\\.`));
  assert.deepEqual(mac.calls().filter(c => /^(npm|swift) /.test(c)), CHECKS); assert.deepEqual(mac.calls().map(c => c.split(' ')[0]), ['curl', 'curl', 'node', 'xcodegen', 'npm', 'npm', 'swift']);
});
test('one red check ends the release there, and the app can\'t be built without it either', t => each([['node ios/ci_scripts/understood.mjs', /understood\.mjs went red/], ['npm ci', /own tools couldn't be fetched/], ['npm test', /npm test is red, so nothing is released/], ['swift test', /swift test is red, so nothing is released/], ['xcodegen generate', /xcodegen generate went red/], ['curl --proto', /couldn't be fetched/]], async (red, why) => {
  const mac = apple(t, { red: [red] }), end = await mac.before(); stopped(end, why, mac); assert.doesNotMatch(end.said, /All green/); assert.ok(mac.calls().at(-1).startsWith(red), `nothing comes after ${red}`);
  // Nobody wrote the settings, and without them no app gets past the last step of the build, however good it is.
  for (const more of [{}, { SWEETWALK_COMMIT: '' }]) stopped(await mac.built(app(mac), more), /The checks before the build weren't green/, mac);
}));
test('a project that somebody changed by hand stops it, because that is the one Apple builds', t => each([['ios/SweetWalk.xcodeproj/project.pbxproj', 1], ['ios/SweetWalk/Info.plist', 1], ['ios/project.yml', 0]], async (file, red) => {
  const mac = apple(t, { change: repo => appendFileSync(join(repo, file), '\n') }), end = await mac.before(); if (red) { stopped(end, /isn't what ios\/project\.yml makes\. Run npm run project/, mac); assert.equal(mac.calls().at(-1).split(' ')[0], 'xcodegen'); } else assert.equal(end.code, 0, end.said);
}));
test('what a test leaves behind never gets near the app', async t => {
  const mac = apple(t), other = apple(t); assert.equal((await mac.before()).code, 0); assert.deepEqual(readdirSync(join(mac.dir, 'tmp')), []); assert.ok(!existsSync(join(mac.repo, 'node_modules')));
  // One that reaches for the app's own files is noticed.
  appendFileSync(join(other.dir, 'bin/heard'), `if [ "$1 $2" = "npm test" ]; then echo x >> "${other.repo}/ios/SweetWalk/Info.plist"; fi\n`); stopped(await other.before(), /Files changed since the commit was fetched/, other); assert.equal(other.calls().at(-1).split(' ')[0], 'swift');
  const at = /^at=(.*)$/m.exec(mac.heard().split('npm test\n')[1])[1]; assert.notEqual(at, mac.repo); assert.match(at, /\/copy$/);
});
test('the wrong Mac or the wrong Xcode stops it, and says so', async t => {
  await each([[{ chip: 'x86_64' }, /Apple silicon/], [{ system: 'Linux' }, /Apple silicon/], [{ xcode: 'Xcode 28.0' }, /needs Xcode 27/], [{ xcode: '' }, /needs Xcode 27/], [{ macos: '26.4' }, /needs macOS 27/]], async (mac, why) => { const it = apple(t, { mac }); stopped(await it.before(), why, it); assert.deepEqual(it.calls(), []); });
});

// The settings

test('the settings come from the workflow, go into one file that only its owner can read and git ignores, and nobody else sees them', async t => {
  const mac = apple(t), { code, said } = await mac.before(); assert.equal(code, 0, said);
  assert.equal(readFileSync(mac.settings, 'utf8'), `SWEETWALK_HOME = ${VALUES.HELPER_HOME}\nSWEETWALK_KEY = ${VALUES.HELPER_KEY}\nSWEETWALK_RUNNER = ${VALUES.HELPER_RUNNER}\nSWEETWALK_RUNNER_KEY = ${VALUES.HELPER_RUNNER_KEY}\nSWEETWALK_SHARED = YES\nSWEETWALK_COMMIT = ${mac.commit}\nCURRENT_PROJECT_VERSION = 12\n`);
  assert.equal(statSync(mac.settings).mode & 0o777, 0o600); assert.equal(spawnSync('git', ['-C', mac.repo, 'status', '--porcelain'], { encoding: 'utf8' }).stdout, '');
  // The app's own file has a line for each of them, and lets this one overrule it.
  const lines = read('ios/SweetWalk.xcconfig').trimEnd().split('\n'); assert.equal(lines.at(-1), '#include? "Local.xcconfig"'); for (const line of readFileSync(mac.settings, 'utf8').trimEnd().split('\n')) assert.ok(lines.some(l => l.startsWith(line.split(' ')[0] + ' =')), line.split(' ')[0]);
  const heard = mac.heard(); assert.ok(heard.length > 500); for (const [name, value] of Object.entries(VALUES)) assert.ok(!heard.includes(value), `a tool could see ${name}`);
  for (const mine of heard.split(/^(?=(?:curl|swift|xcodegen|npm|node) )/m).filter(h => !h.startsWith('curl'))) { assert.ok(!/^(CI|APPLES_OWN|RELEASES)/m.test(mine), `${mine.split('\n')[0]} sees what only Apple's computer should`); }
});
const HOSTS = [undefined, '', 'https://answers.nobody.madeup', 'answers.nobody.madeup/', 'answers.nobody.madeup:8789', 'answers', '192.168.1.20', '10.0.0.4:8789', 'localhost', 'studio.local', 'a.example', 'a.example.com', 'example.org', 'x.test', ' answers.nobody.madeup', 'answers.nobody.madeup\n', '$(SWEETWALK_RUNNER)', '-a.madeup'];
const KEYS = [undefined, '', 'k', VALUES.HELPER_KEY.slice(1), `${VALUES.HELPER_KEY}x`, `${VALUES.HELPER_KEY}\n`, `${VALUES.HELPER_KEY.slice(1)} `, `${VALUES.HELPER_KEY.slice(1)}$`, JSON.parse(read('shared/sealed.json')).key];
test('a setting that is missing, or can only be a mistake, stops it before anything starts, and nobody is told what it was', async t => {
  const mac = apple(t), why = name => new RegExp(`error: ${name} (is missing|has to be|is written in the repo)`); await each(HOSTS.map((v, i) => [v, KEYS[i % KEYS.length]]), async (host, key) => {
    const end = await mac.before({ HELPER_HOME: host, HELPER_RUNNER: host, HELPER_KEY: key, HELPER_RUNNER_KEY: key }); for (const name of Object.keys(VALUES)) stopped(end, why(name), mac); for (const v of [host, key]) if (v?.trim().length > 7) assert.ok(!end.said.includes(v.trim()), `it says what ${v} was`);
  });
  // One of them is enough, whichever it is.
  await each(Object.keys(VALUES).map(name => [name]), async name => { const end = await mac.before({ [name]: 'x' }); stopped(end, why(name), mac); assert.equal(end.said.split('\n').length, 2, end.said); }); assert.deepEqual(mac.calls(), []);
});
test('before anything is built, the helper is asked whether it understands this app, and only the script that asks hears where it is', async t => {
  const mac = apple(t), { code, said } = await mac.before({ HTTPS_PROXY: 'http://proxy.nobody.madeup' }); assert.equal(code, 0, said); assert.equal(mac.input(), `${VALUES.HELPER_RUNNER}\n${VALUES.HELPER_RUNNER_KEY}\n\n`, "not the answers' address or key, which it doesn't need");
  const calls = mac.calls(), at = calls.indexOf('node ios/ci_scripts/understood.mjs'); assert.ok(at > 0 && at < calls.findIndex(c => /^(npm|swift|xcodegen) /.test(c)), `${calls}`); const its = mac.heard().split('node ios/ci_scripts/understood.mjs\n')[1].split(/^(?=xcodegen )/m)[0];
  assert.match(its, /^at=.*\/repository$/m, 'the very commit that is released'); assert.match(its, /^HTTPS_PROXY=http:\/\/proxy\.nobody\.madeup$/m); assert.match(its, /^NODE_USE_ENV_PROXY=1$/m, "Node only uses a proxy when it's told to");
});
// Friends are the one thing a release can do without.
const LINKS = 'com.apple.developer.associated-domains', PUSH = 'aps-environment', PLACES = 'keychain-access-groups', SIGN_IN = 'com.apple.developer.applesignin', HEALTH = 'com.apple.developer.healthkit', given = { HELPER_FRIENDS: FRIENDS };
/** What an app with friends may do more than every app: a friend's link opens it, a friend's phone can ring it, it has a place in the keychain of the part that opens a knock, and whoever likes signs in with Apple or puts their walks into Apple Health. */
const WITH = { [LINKS]: [`applinks:${FRIENDS}`], [PUSH]: 'production', [PLACES]: [`${SOMEBODY.team}.${APP}`, `${SOMEBODY.team}.${APP}.knock`], [SIGN_IN]: ['Default'], [HEALTH]: true };
test('an address for friends may be missing, and one that is there has to be right and brings the rights that go with it', async t => {
  const mac = apple(t), { code, said } = await mac.before(given); assert.equal(code, 0, said); const lines = readFileSync(mac.settings, 'utf8'); assert.ok(lines.endsWith(`CURRENT_PROJECT_VERSION = 12\nSWEETWALK_FRIENDS = ${FRIENDS}\nSWEETWALK_RIGHTS = ${RIGHT}\n`), lines); assert.ok(!mac.heard().includes(FRIENDS), 'no tool sees it'); assert.equal(mac.input(), `${VALUES.HELPER_RUNNER}\n${VALUES.HELPER_RUNNER_KEY}\n${FRIENDS}\n`, 'but the one of ours that asks there');
  assert.deepEqual(read('ios/SweetWalk.xcconfig').match(/^SWEETWALK_(FRIENDS|RIGHTS) =.*$/gm), ['SWEETWALK_FRIENDS =', 'SWEETWALK_RIGHTS ='], 'and the repo has neither');
  const none = apple(t); assert.equal((await none.before({ HELPER_FRIENDS: '' })).code, 0); assert.doesNotMatch(readFileSync(none.settings, 'utf8'), /FRIENDS|RIGHTS/);
  await each(HOSTS.filter(Boolean).map(v => [v]), async host => { const other = apple(t), end = await other.before({ HELPER_FRIENDS: host }); stopped(end, /error: HELPER_FRIENDS has to be the name of a public computer and nothing else\.\n$/, other); assert.deepEqual(other.calls(), []); });
});
test('an app with friends is let through exactly when it was given an address for them, and may do only what friends, signing in and Apple Health take', async t => {
  const [mac, none] = [apple(t), apple(t)]; assert.equal((await mac.before(given)).code, 0); assert.equal((await none.before()).code, 0);
  const mine = mac => app(mac, { with: { SWEETWALK_FRIENDS: FRIENDS }, change: signs() }), signs = (more = {}, widget = {}, knock = {}) => all => { put(join(all, '_CodeSignature/rights'), rights(APP, { ...WITH, ...more })); put(join(all, WIDGETS, '_CodeSignature/rights'), rights(`${APP}.widgets`, widget)); put(join(all, KNOCK, '_CodeSignature/rights'), rights(`${APP}.knock`, knock)); };
  assert.deepEqual(await mac.built(mine(mac), { ...given, CODE_SIGN_ENTITLEMENTS: RIGHT }), { code: 0, said: '' }); assert.deepEqual(await mac.built(mine(mac), { CODE_SIGN_ENTITLEMENTS: RIGHT }), { code: 0, said: '' }, 'the script before wrote it down'); assert.equal((await mac.after(mine(mac), given)).code, 0);
  for (const right of [undefined, '', 'SweetWalk/Other.entitlements']) stopped(await mac.built(mine(mac), { ...given, CODE_SIGN_ENTITLEMENTS: right }), /rights it didn't have before/); stopped(await none.built(app(none), { CODE_SIGN_ENTITLEMENTS: RIGHT }), /rights it didn't have before/);
  stopped(await none.built(mine(none)), /SweetWalkFriends isn't/); stopped(await mac.built(app(mac), { ...given, CODE_SIGN_ENTITLEMENTS: RIGHT }), /SweetWalkFriends isn't/); stopped(await none.after(mine(none)), /SweetWalkFriends isn't[\s\S]*may do something new: aps-environment[\s\S]*may do something new: com\.apple\.developer\.applesignin[\s\S]*may do something new: com\.apple\.developer\.associated-domains[\s\S]*may do something new: com\.apple\.developer\.healthkit[\s\S]*may do something new: keychain-access-groups/);
  const link = /isn't the app that a friend's link/, bell = /can't be rung by a friend's phone/, names = /doesn't leave the names beside the bells where only the part that opens a knock/, own = `${SOMEBODY.team}.${APP}`;
  await each([[{ [LINKS]: undefined }, link], [{ [LINKS]: ['applinks:friends.somebody.madeup'] }, link], [{ [LINKS]: [`applinks:${FRIENDS}`, 'applinks:friends.somebody.madeup'] }, link], [{ 'com.apple.developer.homekit': true }, /may do something new: com\.apple\.developer\.homekit/],
    // A copy for trying things out can't be rung by the real service. And the key for friends stays where it was, out of reach of whatever opens a knock.
    [{ [PUSH]: undefined }, bell], [{ [PUSH]: 'development' }, bell], [{ [PLACES]: undefined }, names], [{ [PLACES]: [own] }, names], [{ [PLACES]: [`${own}.knock`, own] }, names], [{ [PLACES]: [...WITH[PLACES], `${SOMEBODY.team}.somebody.else`] }, names],
    ...[undefined, [], ['Other'], ['Default', 'Other'], true].map(right => [{ [SIGN_IN]: right }, /offers to sign somebody in with Apple, and may not ask Apple for that/]),
    ...[undefined, false, ['health-records'], 'true'].map(right => [{ [HEALTH]: right }, /offers to put walks into Apple Health, and may not/])],
    async (more, why) => stopped(await mac.after(app(mac, { with: { SWEETWALK_FRIENDS: FRIENDS }, change: signs(more) }), given), why));
  // The app names another place than the one it's allowed into. And neither of the other two programs may do any of this.
  stopped(await mac.after(app(mac, { with: { SWEETWALK_FRIENDS: FRIENDS, AppIdentifierPrefix: 'Z9ELSEBODY.' }, change: signs() }), given), names); stopped(await mac.built(app(mac, { with: { SWEETWALK_FRIENDS: FRIENDS, AppIdentifierPrefix: '' } }), { ...given, CODE_SIGN_ENTITLEMENTS: RIGHT }), /SweetWalkKnock isn't what it has to be/);
  await each(Object.entries(WITH).map(right => [Object.fromEntries([right])]), async more => { stopped(await mac.after(app(mac, { with: { SWEETWALK_FRIENDS: FRIENDS }, change: signs({}, more) }), given), /SweetWalkWidgets\.appex may do something new/); stopped(await mac.after(app(mac, { with: { SWEETWALK_FRIENDS: FRIENDS }, change: signs({}, {}, more) }), given), /SweetWalkKnock\.appex may do something new/); });
  const byHand = { SWEETWALK_COMMIT: '', CURRENT_PROJECT_VERSION: '57' }; assert.deepEqual(await mac.look('by-hand', app(mac, { with: { ...byHand, SWEETWALK_FRIENDS: FRIENDS } })), { code: 0, said: '' }); stopped(await mac.look('by-hand', app(mac, { with: { ...byHand, SWEETWALK_FRIENDS: '192.168.1.20:8792' } })), /SweetWalkFriends isn't/);
  // The app goes by the setting it was signed with, so one never comes without the other.
  stopped(await mac.built(app(mac, { with: { SWEETWALK_FRIENDS: FRIENDS, SWEETWALK_RIGHTS: '' } }), { ...given, CODE_SIGN_ENTITLEMENTS: RIGHT }), /SweetWalkRights isn't/); stopped(await none.built(app(none, { with: { SWEETWALK_RIGHTS: RIGHT } })), /SweetWalkRights isn't/);
  await each([[{ SWEETWALK_FRIENDS: FRIENDS, SWEETWALK_RIGHTS: '' }, /has friends without the rights/], [{ SWEETWALK_RIGHTS: RIGHT }, /the rights without friends/], [{ SWEETWALK_FRIENDS: FRIENDS, SWEETWALK_RIGHTS: 'SweetWalk/Other.entitlements' }, /SweetWalkRights isn't/]], async (odd, why) => stopped(await mac.look('by-hand', app(mac, { with: { ...byHand, ...odd } })), why));
});
test('an address people can write to may be missing too, and one that is there is a mail address and nothing else', async t => {
  const mail = 'hello@nobody.madeup', mac = apple(t), { code, said } = await mac.before({ ...given, HELPER_MAIL: mail }); assert.equal(code, 0, said); assert.ok(readFileSync(mac.settings, 'utf8').endsWith(`SWEETWALK_RIGHTS = ${RIGHT}\nSWEETWALK_MAIL = ${mail}\n`)); assert.ok(!mac.heard().includes(mail), 'no tool sees it');
  const alone = apple(t); assert.equal((await alone.before({ HELPER_MAIL: mail })).code, 0); assert.ok(readFileSync(alone.settings, 'utf8').endsWith(`CURRENT_PROJECT_VERSION = 12\nSWEETWALK_MAIL = ${mail}\n`)); assert.match(read('ios/SweetWalk.xcconfig'), /^SWEETWALK_MAIL =$/m, 'and the repo has none');
  await each(['nobody.madeup', `mailto:${mail}`, `${mail}?subject=x`, `${mail}, ${mail}`, ` ${mail}`, 'hello@localhost', 'hello@example.com', 'hello@192.168.1.20', 'Us <hello@nobody.madeup>', `${mail}\nSWEETWALK_HOME = a.madeup`].map(v => [v]), async odd => { const other = apple(t); stopped(await other.before({ HELPER_MAIL: odd }), /error: HELPER_MAIL has to be one mail address and nothing else\.\n$/, other); assert.deepEqual(other.calls(), []); });
  const has = with_ => app(mac, { with: with_ }), none = apple(t); assert.equal((await none.before()).code, 0); assert.deepEqual(await none.built(app(none)), { code: 0, said: '' }); stopped(await none.built(app(none, { with: { SWEETWALK_MAIL: mail } })), /SweetWalkMail isn't/);
  const byHand = { SWEETWALK_COMMIT: '', CURRENT_PROJECT_VERSION: '57' }; assert.deepEqual(await mac.look('by-hand', has({ ...byHand, SWEETWALK_MAIL: mail })), { code: 0, said: '' }); stopped(await mac.look('by-hand', has({ ...byHand, SWEETWALK_MAIL: 'nobody' })), /SweetWalkMail isn't/);
});
// A button for a way in is there only when this copy knows the way back from it, so what's set has to get there whole, and what isn't has to stay empty.
test('the ways back from Google and Facebook may be missing too, and one that is there is that and nothing else', async t => {
  const google = 'com.googleusercontent.apps.123456789012-madeup0madeup', facebook = 'fb123456789012', both = { HELPER_GOOGLE: google, HELPER_FACEBOOK: facebook }, inside = { SWEETWALK_GOOGLE: google, SWEETWALK_FACEBOOK: facebook };
  const mac = apple(t), { code, said } = await mac.before({ ...given, ...both }); assert.equal(code, 0, said); assert.ok(readFileSync(mac.settings, 'utf8').endsWith(`SWEETWALK_GOOGLE = ${google}\nSWEETWALK_FACEBOOK = ${facebook}\n`)); for (const one of [google, facebook]) assert.ok(!mac.heard().includes(one), 'no tool sees it');
  // Each comes without the other, and what's built has to be what was asked for.
  for (const [k, v] of Object.entries(both)) { const one = apple(t); assert.equal((await one.before({ [k]: v })).code, 0); assert.ok(readFileSync(one.settings, 'utf8').endsWith(`CURRENT_PROJECT_VERSION = 12\n${k.replace('HELPER', 'SWEETWALK')} = ${v}\n`)); }
  assert.deepEqual(await mac.built(app(mac, { with: { SWEETWALK_FRIENDS: FRIENDS, ...inside } }), { ...given, ...both, CODE_SIGN_ENTITLEMENTS: RIGHT }), { code: 0, said: '' }); const none = apple(t); assert.equal((await none.before()).code, 0); assert.deepEqual(await none.built(app(none)), { code: 0, said: '' });
  for (const [k, name] of [['SWEETWALK_GOOGLE', 'SweetWalkGoogle'], ['SWEETWALK_FACEBOOK', 'SweetWalkFacebook']]) {
    const plist = readFileSync(join(app(none, { with: inside }), 'Info.plist'), 'utf8'), empty = readFileSync(join(app(none), 'Info.plist'), 'utf8'); assert.ok(plist.includes(`<key>${name}</key>\n\t<string>${inside[k]}</string>`), 'it gets into the list of the app'); assert.ok(empty.includes(`<key>${name}</key>\n\t<string></string>`), 'and without one that is empty');
    stopped(await none.built(app(none, { with: { [k]: inside[k] } })), new RegExp(`${name} isn't`)); stopped(await mac.built(app(mac, { with: { SWEETWALK_FRIENDS: FRIENDS, ...inside, [k]: '' } }), { ...given, ...both, CODE_SIGN_ENTITLEMENTS: RIGHT }), new RegExp(`${name} isn't`));
  }
  await each([...['123456789012-madeup0madeup.apps.googleusercontent.com', `${google}:/back`, `${google}, ${google}`, ` ${google}`, 'com.googleusercontent.apps.', 'app.sweetwalk.ios', `${google}\nSWEETWALK_HOME = a.madeup`].map(v => ['HELPER_GOOGLE', v, /error: HELPER_GOOGLE has to be the client number turned round/]), ...['123456789012', 'fb', 'fbmadeup', `${facebook}://authorize`, `${facebook}\nSWEETWALK_HOME = a.madeup`].map(v => ['HELPER_FACEBOOK', v, /error: HELPER_FACEBOOK has to be fb and the app's number/])],
    async (k, odd, why) => { const other = apple(t); stopped(await other.before({ [k]: odd }), why, other); assert.deepEqual(other.calls(), []); });
  const byHand = { SWEETWALK_COMMIT: '', CURRENT_PROJECT_VERSION: '57' }; assert.deepEqual(await mac.look('by-hand', app(mac, { with: { ...byHand, ...inside } })), { code: 0, said: '' }); stopped(await mac.look('by-hand', app(mac, { with: { ...byHand, SWEETWALK_GOOGLE: 'somebody' } })), /SweetWalkGoogle isn't/);
  // Whose numbers they are is nobody's business here. Every one in the repo is made up, and says so.
  const all = spawnSync('git', ['ls-files', '-z'], { cwd: ROOT, encoding: 'utf8' }).stdout.split('\0').filter(f => /\.(mjs|js|json|md|yml|swift|py|sh|plist|xcconfig|pbxproj|toml|txt)$/.test(f)); assert.ok(all.length > 200);
  for (const f of all) for (const [one] of (existsSync(join(ROOT, f)) ? read(f) : '').matchAll(/\d{6,}-[a-z\d]{10,}(?=\.apps\.googleusercontent)|(?<=googleusercontent\.apps\.)\d{6,}-[a-z\d]{10,}/g)) assert.match(one, /madeup/, f);
});
test('what the app sells may be missing, and one that is there is a product of this app and nothing else', async t => {
  const plus = `${APP}.plus.madeup`, mac = apple(t), { code, said } = await mac.before({ HELPER_PLUS: plus }); assert.equal(code, 0, said); assert.ok(readFileSync(mac.settings, 'utf8').endsWith(`CURRENT_PROJECT_VERSION = 12\nSWEETWALK_PLUS = ${plus}\n`)); assert.ok(!mac.heard().includes(plus), 'no tool sees it');
  assert.match(read('ios/SweetWalk.xcconfig'), /^SWEETWALK_PLUS =$/m, "and the repo has none, so a copy built from it never meets a board about money");
  await each([APP, 'com.somebody.else.plus', `${APP}.`, `${APP}.Plus`, `${plus} ${plus}`, ` ${plus}`, `${plus}\nSWEETWALK_HOME = a.madeup`].map(v => [v]), async odd => { const other = apple(t); stopped(await other.before({ HELPER_PLUS: odd }), /error: HELPER_PLUS has to be the name of something this app sells and nothing else\.\n$/, other); assert.deepEqual(other.calls(), []); });
  const has = with_ => app(mac, { with: with_ }), none = apple(t); assert.equal((await none.before()).code, 0); stopped(await none.built(app(none, { with: { SWEETWALK_PLUS: plus } })), /SweetWalkPlus isn't/);
  const byHand = { SWEETWALK_COMMIT: '', CURRENT_PROJECT_VERSION: '57' }; assert.deepEqual(await mac.look('by-hand', has({ ...byHand, SWEETWALK_PLUS: plus })), { code: 0, said: '' }); stopped(await mac.look('by-hand', has({ ...byHand, SWEETWALK_PLUS: 'com.somebody.else.plus' })), /SweetWalkPlus isn't/);
});
test("somebody's own settings are never written over", async t => {
  const mac = apple(t); writeFileSync(mac.settings, 'mine'); const { code, said } = await mac.before(); assert.equal(code, 1); assert.match(said, /only this script may write it/); assert.equal(readFileSync(mac.settings, 'utf8'), 'mine'); assert.deepEqual(mac.calls(), []);
});

// The number

test("a number Apple would refuse is noticed before anything is built", async t => {
  // Nobody commits these lists here, so the ones that are fine are stopped by the next thing it looks at.
  const FINE = /^error: Files changed since/, hand = (mac, lines) => writeFileSync(join(mac.repo, 'ios/ci_scripts/by-hand.txt'), lines), [a, b, c] = version.split('.').map(Number);
  await each([
    [`${version} 11\n`, 0], [`${version} 12\n`, 1], [`${version} 13\n`, 1], [`${version} 202612250305`, 1], [`${version} many\n`, 1], ['', 0], ['# nothing yet\n\n', 0],
    [`${a}.${b}.${c + 1} 1\n`, 1], [`${a}.${b + 1}.0 1`, 1], [`${a + 1}.0.0 1\n`, 1], [`${a}.${b}.${c + 9} 1\n`, 1], ...(c ? [[`${a}.${b}.${c - 1} 202612250305\n`, 0]] : []), [`0.0.99 5\n${version} 12`, 1],
  ], async (lines, red) => { const mac = apple(t); hand(mac, lines); stopped(await mac.before(), red ? /already has a build|comes before/ : FINE, mac); assert.deepEqual(mac.calls(), []); });
  // 0.1.10 comes after 0.1.9, and a version is three numbers and nothing else.
  const say = (mac, line) => { const f = join(mac.repo, 'ios/SweetWalk.xcconfig'); writeFileSync(f, readFileSync(f, 'utf8').replace(/^MARKETING_VERSION = .*$/m, line)); };
  await each([['MARKETING_VERSION = 0.1.10', '0.1.9 5', FINE], ['MARKETING_VERSION = 0.1.9', '0.1.10 5', /comes before/], ...['MARKETING_VERSION = 0.2', 'MARKETING_VERSION = 1.0.0-beta', '', 'MARKETING_VERSION = 1.0.0\nMARKETING_VERSION = 1.0.1'].map(line => [line, '', /has to name one version/])], async (line, lines, why) => { const mac = apple(t); say(mac, line); hand(mac, lines); stopped(await mac.before(), why); });
});

test('the version is raised in one place, and it is above every build made by hand', () => {
  for (const f of ['ios/project.yml', `ios/${PROJECT[0]}`]) assert.doesNotMatch(read(f), /MARKETING_VERSION\s*[:=]|CURRENT_PROJECT_VERSION\s*[:=]/, `${f} would overrule ios/SweetWalk.xcconfig`);
  assert.match(read('ios/ci_scripts/by-hand.txt'), /^\d+\.\d+\.\d+ \d{1,18}$/m);
});
test('every build that went out by hand has left behind what it saves, so that the ones after it can show that nobody loses anything', () => {
  const out = [...read('ios/ci_scripts/by-hand.txt').matchAll(/^\d+\.\d+\.\d+ (\d+)$/gm)].map(m => m[1]); assert.ok(out.length);
  for (const n of out) assert.ok(existsSync(join(ROOT, `ios/SweetWalkKit/Tests/Fixtures/stall-${n}.json`)), `stall-${n}.json is missing. The last step of ${PAGE} says how to make it`);
});

// What's fetched

test("a file that isn't the one that was checked is never opened", async t => {
  const node = `node-v${pin('NODE')}-darwin-arm64.tar.gz`;
  await each([['xcodegen.zip'], [node]], async file => { const mac = apple(t); appendFileSync(join(mac.dir, 'shelf', file), 'x'); const end = await mac.before(); stopped(end, /isn't the file whose hash is in/, mac); assert.ok(end.said.includes(file)); assert.ok(!mac.calls().some(c => /^(npm|swift)/.test(c))); assert.deepEqual(readdirSync(join(mac.dir, 'tmp')), []); });
  // With the hashes that are really in the script, the pretend files are the wrong ones.
  const mac = apple(t, { change: repo => cpSync(join(ROOT, 'ios/ci_scripts/tools.sh'), join(repo, 'ios/ci_scripts/tools.sh')) }); stopped(await mac.before(), /xcodegen\.zip isn't the file whose hash is in/, mac); assert.equal(mac.calls().length, 1);
});
/** Ways to get something that nobody pinned. */
const LOOSE = /\b(brew|pip3?|gem|mint|cargo|go|apt(-get)?|yarn|pnpm|bun)\s+(install|add|get|bundle|bootstrap)\b|\bnpm\s+(i|install|exec)\b|\bnpx\b|\bcurl\b|\bwget\b|\bgit\s+(clone|fetch|pull|submodule)\b|urllib|requests\.|\bnpm ci(?! --ignore-scripts)/;
test('everything that is fetched has a fixed version and a hash, and nothing is fetched another way', () => {
  const tools = code(read('ios/ci_scripts/tools.sh')); assert.match(pin('XCODEGEN'), /^\d+\.\d+\.\d+$/); assert.match(pin('NODE'), /^\d+\.\d+\.\d+$/); for (const name of ['XCODEGEN_HASH', 'NODE_HASH']) assert.match(pin(name), /^[0-9a-f]{64}$/);
  const [, inside] = /^fetch\(\) \{\n([\s\S]*?)^\}/m.exec(tools); assert.equal(inside.match(/\bcurl\b/g).length, 1); const calls = [...tools.matchAll(/^ *fetch "(.+)$/gm)].map(m => m[1]); assert.deepEqual(calls.map(c => c.split('"')[2]), ['$XCODEGEN_HASH', '$NODE_HASH']);
  for (const f of SCRIPTS) assert.doesNotMatch(f.endsWith('tools.sh') ? tools.replace(inside, '') : code(read(f)), LOOSE, f); for (const f of FLOWS) assert.doesNotMatch(code(read(f)), LOOSE, f);
  for (const bad of ['brew install xcodegen', 'npm install', 'npx xcodegen', 'npm ci', 'curl -L x | sh', 'pip3 install x', 'git clone x']) assert.match(bad, LOOSE, bad);
  for (const job of ['offline', 'later']) assert.equal(yaml(read(FLOWS[0])).jobs[job].steps[1].with['node-version'], pin('NODE'), 'the same Node at GitHub and at Apple');
  // Swift packages count too. All of ours are in the repo, so nothing has to be fetched for the app itself.
  const kits = files().filter(f => /(^|\/)Package\.swift$/.test(f)), OUTSIDE = /\.package\((?!\s*(name:\s*"[^"]*",\s*)?path:)/; assert.ok(kits.includes('ios/SweetWalkKit/Package.swift')); for (const f of kits) assert.doesNotMatch(read(f), OUTSIDE, f);
  for (const bad of ['.package(url: "https://x.madeup/y", exact: "1.0.0")', '.package(\n  name: "y", url: "https://x.madeup/y", branch: "main")', '.package(id: "x.y", from: "1.0.0")']) assert.match(bad, OUTSIDE); assert.doesNotMatch('.package(name: "y", path: "../y")', OUTSIDE);
  for (const [name, p] of Object.entries(yaml(read('ios/project.yml')).packages)) assert.deepEqual(Object.keys(p), ['path'], name);
  for (const [name, p] of Object.entries(JSON.parse(read('package-lock.json')).packages)) if (name) { assert.match(p.integrity, /^sha512-[\w+/]{86}==$/, name); assert.match(p.resolved, /^https:\/\/registry\.npmjs\.org\//, name); }
});

// The app itself

const without = (file, what) => all => { const f = join(all, file); writeFileSync(f, readFileSync(f, 'utf8').replace(what, '')); };
const swap = (was, now) => all => { const f = join(all, 'Info.plist'), list = readFileSync(f, 'utf8'); assert.ok(list.includes(was), was); writeFileSync(f, list.replace(was, now)); };
const BAD = {
  'another app': [{ with: { PRODUCT_BUNDLE_IDENTIFIER: 'app.somebody.else' } }, /SweetWalk\.app: CFBundleIdentifier/], "another app's widget": [{ widget: { PRODUCT_BUNDLE_IDENTIFIER: 'app.somebody.else.widgets' } }, /SweetWalkWidgets\.appex: CFBundleIdentifier/],
  'an older version': [{ with: { MARKETING_VERSION: '0.0.1' } }, /SweetWalk\.app: CFBundleShortVersionString/], 'another number': [{ with: { CURRENT_PROJECT_VERSION: '11' } }, /SweetWalk\.app: CFBundleVersion/], 'a widget with another number': [{ widget: { CURRENT_PROJECT_VERSION: '1' } }, /SweetWalkWidgets\.appex: CFBundleVersion/],
  'another commit': [{ with: { SWEETWALK_COMMIT: 'b'.repeat(40) } }, /SweetWalkCommit/], 'no settings': [{ with: { SWEETWALK_HOME: '', SWEETWALK_KEY: '', SWEETWALK_RUNNER: '', SWEETWALK_RUNNER_KEY: '', SWEETWALK_SHARED: '' } }, /SweetWalkHome[\s\S]*SweetWalkKey[\s\S]*SweetWalkRunner[\s\S]*SweetWalkRunnerKey[\s\S]*SweetWalkShared/],
  'the address of a computer at home': [{ with: { SWEETWALK_HOME: '192.168.1.20:8789' } }, /SweetWalkHome isn't/], "somebody else's helper": [{ with: { SWEETWALK_RUNNER: 'runner.somebody.madeup' } }, /SweetWalkRunner isn't/], 'the key of another helper': [{ with: { SWEETWALK_RUNNER_KEY: 'x'.repeat(43) } }, /SweetWalkRunnerKey isn't/],
  'a setting nobody filled in': [{ with: { SWEETWALK_HOME: undefined } }, /SweetWalkHome isn't/], 'a look that iOS knows by another name': [{ change: swap('app.sweetwalk.ios.look', 'app.sweetwalk.ios.peek') }, /BGTaskSchedulerPermittedIdentifiers isn't/], 'an app that may do more in the background': [{ change: swap('<string>fetch</string>', '<string>fetch</string><string>location</string>') }, /UIBackgroundModes isn't/],
  'an app that goes by its old name': [{ change: all => { const f = join(all, 'Info.plist'); writeFileSync(f, readFileSync(f, 'utf8').replace(/(<key>CFBundleName<\/key>\s*<string>)Sweet Walk/, '$1Detour')); } }, /SweetWalk\.app: CFBundleName isn't/], 'the question about the network at home': [{ more: { NSLocalNetworkUsageDescription: 'To reach your helper.' } }, /asks for something that no release asks for: NSLocalNetworkUsageDescription/],
  'a line that got lost': [{ change: without('Info.plist', /<key>NSCalendarsFullAccessUsageDescription<\/key>\s*<string>[^<]*<\/string>/) }, /has no NSCalendarsFullAccessUsageDescription/],
  'the staged scenes': [{ change: all => writeFileSync(join(all, 'SweetWalk'), program('Sweet Walk\0PretendWorld\0Staged\0')) }, /has PretendWorld in it[\s\S]*has Staged in it/], 'made-up friends in the widget': [{ change: all => writeFileSync(join(all, WIDGETS, 'SweetWalkWidgets'), program('StandIn\0')) }, /SweetWalkWidgets has StandIn in it/],
  "a folder of somebody's Mac": [{ change: all => writeFileSync(join(all, 'SweetWalk'), program('/Users/somebody/x.swift\0')) }, /a folder of somebody's Mac/], 'a private address in the code': [{ change: all => writeFileSync(join(all, 'SweetWalk'), program('http://192.168.1.20:8789\0')) }, /SweetWalk has the address of a computer on a private network/], 'a private address in any other file': [{ change: all => writeFileSync(join(all, 'more.json'), '{"home":"10.0.0.4:8789"}') }, /more\.json has the address of a computer on a private network/], "a folder of somebody's Mac in any other file": [{ change: all => writeFileSync(join(all, 'more.json'), '{"from":"/Users/somebody/x"}') }, /more\.json has a folder of somebody's Mac/],
  "the tests' key": [{ change: all => writeFileSync(join(all, 'places.json'), JSON.parse(read('shared/sealed.json')).key) }, /places\.json has the tests' key/], 'the file with the settings': [{ change: all => writeFileSync(join(all, 'Local.xcconfig'), 'x') }, /Local\.xcconfig doesn't belong on a phone/], 'a script': [{ change: all => writeFileSync(join(all, 'run.sh'), 'x') }, /run\.sh doesn't belong/],
  'another program': [{ change: all => put(join(all, 'Frameworks/Spy.framework/Spy'), program('x')) }, /has to have three programs.*it has 4.*Spy/], 'no widget': [{ change: all => rmSync(join(all, WIDGETS), { recursive: true }) }, /SweetWalkWidgets\.appex is missing/], 'nothing that opens a knock': [{ change: all => rmSync(join(all, KNOCK), { recursive: true }) }, /SweetWalkKnock\.appex is missing[\s\S]*it has 2/], 'a knock that somebody else opens': [{ knock: { PRODUCT_BUNDLE_IDENTIFIER: 'app.somebody.else.knock' } }, /SweetWalkKnock\.appex: CFBundleIdentifier/], 'no places': [{ change: all => unlinkSync(join(all, 'places.json')) }, /places\.json is missing/],
  'a program for something else': [{ change: all => writeFileSync(join(all, 'SweetWalk'), Buffer.from('cafebabe00000002', 'hex')) }, /isn't made for an iPhone/], 'an app for the simulator': [{ change: all => { const f = join(all, 'Info.plist'); writeFileSync(f, readFileSync(f, 'utf8').replace('iphoneos', 'iphonesimulator')); } }, /SweetWalk\.app isn't made for an iPhone/], 'a list nobody can read': [{ change: all => writeFileSync(join(all, 'Info.plist'), 'x') }, /nobody could look at all of it/],
};
test("what's only for us is found wherever it stands, and nobody goes on without having looked", async t => {
  const mac = apple(t), good = app(mac); assert.equal((await mac.before()).code, 0);
  // Moved out of the folder for it, and behind an #if DEBUG with more in it: a release has the other half of that.
  put(join(mac.repo, 'ios/SweetWalkKit/Sources/SweetWalkCore/Moved.swift'), '#if os(iOS)\n#if DEBUG\n@MainActor public final class MadeUpHere {}\n#else\nstruct ForEverybody {}\n#endif\nenum AlsoForEverybody {}\n#endif\n');
  const has = words => app(mac, { change: all => writeFileSync(join(all, 'SweetWalk'), program(words)) });
  assert.match((await mac.look('built', has('MadeUpHere\0ForEverybody\0AlsoForEverybody\0'))).said, /^error: SweetWalk has MadeUpHere in it, which is only for us\.\n$/);
  assert.equal((await mac.look('built', good)).code, 0);
  rmSync(join(mac.repo, 'ios/SweetWalkKit/Sources/SweetWalkCore'), { recursive: true });
  assert.match((await mac.look('built', good)).said, /nobody could tell which parts are only for us, because ios\/SweetWalkKit\/Sources has none/);
});
test('the last step of the build lets the right app through, and stops each wrong one before Apple can sign it', async t => {
  const mac = apple(t); assert.equal((await mac.before()).code, 0); const before = mac.calls().length, { code, said } = await mac.built(app(mac)); assert.equal(code, 0, said); assert.equal(said, '');
  await each(Object.entries(BAD), async (what, [how, why], n) => { const end = await (n % 7 ? mac.look('built', app(mac, how)) : mac.built(app(mac, how))); assert.equal(end.code, 1, `${what} got through`); assert.match(end.said, why, what); assert.match(end.said, /^(error: [^\n]+\.\n)+$/, what); });
  assert.equal(mac.calls().length, before);
});
test("it also stops an app that wasn't built as a release, or asks for new rights", async t => {
  const mac = apple(t), good = app(mac); assert.equal((await mac.before()).code, 0); for (const [more, why] of [[{ CONFIGURATION: 'Debug' }, /CONFIGURATION isn't Release/], [{ CONFIGURATION: undefined }, /CONFIGURATION isn't Release/], [{ SWIFT_ACTIVE_COMPILATION_CONDITIONS: 'A DEBUG B' }, /only for us/], [{ CODE_SIGN_ENTITLEMENTS: 'SweetWalk.entitlements' }, /rights it didn't have before/]]) stopped(await mac.built(good, more), why);
});
test("on anybody's own Mac the last step does nothing, and in a release it can't be talked out of it", async t => {
  const mac = apple(t), bad = app(mac, BAD['no settings'][0]), home = { ...Object.fromEntries([...WRONG, ...Object.keys(VALUES).map(k => [k])].map(([k]) => [k, undefined])), SWEETWALK_COMMIT: '' };
  assert.deepEqual(await mac.built(bad, home), { code: 0, said: '' }); assert.deepEqual(await mac.built(bad, { ...home, SWEETWALK_COMMIT: undefined }), { code: 0, said: '' });
  // Whatever Xcode passes on, one of the two is always there: Apple's own word, or the commit from the settings.
  assert.equal((await mac.before()).code, 0); assert.equal((await mac.built(bad, { SWEETWALK_COMMIT: '' })).code, 1); assert.equal((await mac.built(bad, { ...home, SWEETWALK_COMMIT: mac.commit })).code, 1);
});
const SIGNED = {
  'a right it never had': [{ change: all => put(join(all, '_CodeSignature/rights'), rights(APP, { 'com.apple.developer.homekit': true })) }, /may do something new: com\.apple\.developer\.homekit/],
  'a right of the widget': [{ change: all => put(join(all, WIDGETS, '_CodeSignature/rights'), rights(`${APP}.widgets`, { 'com.apple.security.application-groups': true })) }, /SweetWalkWidgets\.appex may do something new/], 'a right of the part that opens a knock': [{ change: all => put(join(all, KNOCK, '_CodeSignature/rights'), rights(`${APP}.knock`, { 'com.apple.security.application-groups': true })) }, /SweetWalkKnock\.appex may do something new/], 'a build for a developer': [{ change: all => put(join(all, '_CodeSignature/rights'), rights(APP, { 'get-task-allow': true })) }, /signed for a developer/],
  'another team': [{ change: all => put(join(all, '_CodeSignature/rights'), rights(APP, {}, 'Z9ELSEBODY')) }, /signed as another app/], 'no rights at all': [{ change: all => put(join(all, '_CodeSignature/rights'), '') }, /signed as another app/], 'not for TestFlight': [{ change: all => put(join(all, '_CodeSignature/rights'), rights(APP, { 'beta-reports-active': undefined })) }, /isn't signed for TestFlight/],
  'a build that may leave the team': [{ change: without('Info.plist', '<key>TFInternalTestingOnly</key><true/>') }, /isn't marked for internal testers only/], 'a mark that says no': [{ change: all => { const f = join(all, 'Info.plist'); writeFileSync(f, readFileSync(f, 'utf8').replace('<key>TFInternalTestingOnly</key><true/>', '<key>TFInternalTestingOnly</key><false/>')); } }, /isn't marked for internal testers only/],
};
test('what Apple signed is looked at again, and only a build for internal testers ends green', async t => {
  const mac = apple(t), { code, said } = await mac.after(app(mac)); assert.equal(code, 0, said); assert.match(said, /What Apple signed is what was checked/); assert.equal(readFileSync(mac.note, 'utf8'), `Version ${version}, build 12, made from commit ${mac.commit.slice(0, 7)}.\n`); assert.equal(basename(mac.note), 'WhatToTest.en-US.txt');
  const other = apple(t), tampered = apple(t, { red: ['codesign --verify'] });
  await each([...Object.entries(SIGNED), ...['another app', 'no settings', 'the staged scenes', 'another commit'].map(what => [what, BAD[what]])], async (what, [bad, why], n) => { const end = await (n % 5 ? other.look('signed', app(other, bad)) : other.after(app(other, bad))); assert.equal(end.code, 1, `${what} got through`); assert.match(end.said, why, what); });
  stopped(await tampered.after(app(tampered)), /the signature doesn't fit/); for (const it of [other, tampered]) assert.ok(!existsSync(it.note), 'testers are told nothing');
});
test('an app that was archived by hand can be looked at too', async t => {
  const mac = apple(t), mine = { SWEETWALK_COMMIT: '', CURRENT_PROJECT_VERSION: '57' }; assert.deepEqual(await mac.look('by-hand', app(mac, { with: mine })), { code: 0, said: '' });
  await each([[{ with: { ...mine, SWEETWALK_HOME: '' } }, /SweetWalkHome isn't/], [{ with: { ...mine, SWEETWALK_KEY: 'x' } }, /SweetWalkKey isn't/], [{ with: { ...mine, SWEETWALK_SHARED: '' } }, /SweetWalkShared isn't/], [{ with: { ...mine, MARKETING_VERSION: '0.0.1' } }, /CFBundleShortVersionString isn't/], [BAD['the staged scenes'][0], /only for us/]], async (bad, why) => stopped(await mac.look('by-hand', app(mac, bad)), why));
});
/** An app for the App Store: everything leads to one address for good, and there's one to write to. */
const GOOD = 'walk.nobody.madeup', STORE = { SWEETWALK_COMMIT: '', CURRENT_PROJECT_VERSION: '57', SWEETWALK_HOME: GOOD, SWEETWALK_RUNNER: GOOD, SWEETWALK_FRIENDS: GOOD, SWEETWALK_MAIL: 'hello@nobody.madeup' }, NOT_INTERNAL = { change: all => { const f = join(all, 'Info.plist'); writeFileSync(f, readFileSync(f, 'utf8').replace('<key>TFInternalTestingOnly</key><true/>', '')); } };
const signedFor = host => rights(APP, { 'com.apple.developer.associated-domains': [`applinks:${host}`], 'aps-environment': 'production', 'keychain-access-groups': [`${SOMEBODY.team}.${APP}`, `${SOMEBODY.team}.${APP}.knock`], 'com.apple.developer.applesignin': ['Default'], 'com.apple.developer.healthkit': true });
test('an app for the App Store leads to the final address, has one to write to, and is not kept for internal testers', async t => {
  const mac = apple(t), says = final => writeFileSync(mac.settings, `SWEETWALK_HOME = x\nSWEETWALK_FINAL = ${final}\n`), one = (other = {}, change = () => {}) => app(mac, { with: { ...STORE, ...other }, change: all => { NOT_INTERNAL.change(all); put(join(all, '_CodeSignature/rights'), signedFor(GOOD)); change(all); } }), fine = { code: 0, said: '' };
  says(GOOD); for (const how of ['final', 'for-review']) assert.deepEqual(await mac.look(how, one()), fine, how); assert.deepEqual(await mac.look('for-review', one({ SWEETWALK_FRIENDS: '' }, all => put(join(all, '_CodeSignature/rights'), rights(APP)))), fine, 'friends may be missing');
  for (const how of ['final', 'for-review']) await each([[{ SWEETWALK_MAIL: '' }, /no address where people can write to us \(SWEETWALK_MAIL\)/], [{ SWEETWALK_MAIL: 'nobody' }, /SweetWalkMail isn't/], [{ SWEETWALK_HOME: 'old.nobody.madeup' }, /SweetWalkHome isn't/], [{ SWEETWALK_RUNNER: 'old.nobody.madeup' }, /SweetWalkRunner isn't/], [{ SWEETWALK_FRIENDS: 'old.nobody.madeup' }, /SweetWalkFriends isn't/], [{ SWEETWALK_KEY: 'x' }, /SweetWalkKey isn't/], [{ SWEETWALK_SHARED: '' }, /SweetWalkShared isn't/], [{ MARKETING_VERSION: '0.0.1' }, /CFBundleShortVersionString isn't/]], async (odd, why) => stopped(await mac.look(how, one(odd)), why));
  stopped(await mac.look('final', one({}, BAD['the staged scenes'][0].change)), /only for us/);
  // What Apple marks for internal testers never gets out to anybody else, however good the rest of it is.
  stopped(await mac.look('for-review', app(mac, { with: STORE, change: all => put(join(all, '_CodeSignature/rights'), signedFor(GOOD)) })), /marked for internal testers only, so Apple would never take it for the App Store/);
  for (const [signed, why] of [[rights(APP), /isn't the app that a friend's link to our own address opens/], [signedFor('old.nobody.madeup'), /a friend's link to our own address/], [signedFor(GOOD).replace('</dict>', '<key>com.apple.developer.homekit</key><true/></dict>'), /may do something new: com\.apple\.developer\.homekit/]]) stopped(await mac.look('for-review', one({}, all => put(join(all, '_CodeSignature/rights'), signed))), why);
  // Nobody has decided it yet, or it's one that's only lent.
  const all = lent => ({ SWEETWALK_HOME: lent, SWEETWALK_RUNNER: lent, SWEETWALK_FRIENDS: lent }); says(''); stopped(await mac.look('final', one()), /nobody has said which address is the final one \(SWEETWALK_FINAL in ios\/Local\.xcconfig\)/); rmSync(mac.settings); stopped(await mac.look('for-review', one()), /nobody has said which/);
  for (const lent of ['detour.somebody.workers.dev', 'your-server.onrender.com', 'a-b-c.trycloudflare.com', 'x.ngrok-free.app', 'mac.tail1234.ts.net']) { says(lent); const { code, said } = await mac.look('final', one(all(lent))); assert.equal(code, 1, lent); assert.match(said, /only lends us/); assert.ok(!said.includes(lent)); }
  says('192.168.1.20:8792'); stopped(await mac.look('final', one()), /SWEETWALK_FINAL has to be the name of a public computer/);
});
test('nothing in the app calls itself unfinished or goes by its old name, and only practice talks about money for testing', async t => {
  // The repo as it is now, with everything that a release is made of.
  const { status, stderr } = spawnSync('python3', ['-I', join(ROOT, 'ios/ci_scripts/inside.py'), 'words'], { encoding: 'utf8' }); assert.equal(stderr, ''); assert.equal(status, 0);
  const { practice, names } = JSON.parse(read('ios/ci_scripts/words.json')); assert.ok(practice.length > 10); for (const s of practice) assert.match(s, /\btest (money|page|card)\b|\bde prueba\b/i, 'nothing else is allowed in there'); assert.ok(names.every(n => /^[Dd]etour\b|^test$/.test(n)), `${names}`);
  const file = 'ios/SweetWalkKit/Sources/SweetWalkCore/Words.swift', says = lines => apple(t, { change: repo => appendFileSync(join(repo, file), `\n${lines.join('\n')}\n`) }).look('words', '');
  const words = ['beta', 'Test', 'demo', 'TRIAL', 'coming soon', 'Coming Soon', 'samples', 'hackathon', 'Detour', 'versión de prueba', 'Próximamente'], { code, said } = await says(words.map(w => `let one = "It's \\(name("a", 1)) \\(say("the ${w} of it"))"`));
  assert.equal(code, 1); const found = said.trimEnd().split('\n'); assert.equal(found.length, words.length, said); words.forEach((w, i) => assert.match(found[i], new RegExp(`^error: ${file} says "[^"]+", which sounds unfinished: "the ${w} of it"\\.$`)));
  // Notes to ourselves, the parts that only we have, and words that only look like one of these.
  assert.deepEqual(await says(['// A test for the beta.', '#if DEBUG', 'let one = "A demo"', '#endif', 'let one = "The latest contest, and SweetWalkKit"']), { code: 0, said: '' });
  const gone = apple(t, { change: repo => { const f = join(repo, 'ios/ci_scripts/words.json'); writeFileSync(f, readFileSync(f, 'utf8').replace('Paid with test money.', 'Paid with old test money.')); } }), old = await gone.look('words', ''); assert.equal(old.code, 1); assert.match(old.said, /says "test", which sounds unfinished: "Paid with test money\."/); assert.match(old.said, /lets the app say "Paid with old test money\.", and it doesn't any more/);
});
test('and what Apple would get is gone through once more', async t => {
  const mac = apple(t); writeFileSync(mac.settings, `SWEETWALK_FINAL = ${GOOD}\n`); const one = change => app(mac, { with: STORE, change: all => { NOT_INTERNAL.change(all); put(join(all, '_CodeSignature/rights'), signedFor(GOOD)); change(all); } });
  // Swift keeps a sentence with something to fill in as its pieces.
  const fine = one(all => writeFileSync(join(all, 'SweetWalk'), program("SweetWalk\0SweetWalk/Outside.swift\0View.task @ SweetWalk/RootView.swift:\0Test money. Nobody is charged.\0 in test money, and at the counter you'd say \0Dinero de prueba, no se cobra nada.\0the latest\0", 'a test\0')));
  for (const how of ['final', 'for-review']) assert.deepEqual(await mac.look(how, fine), { code: 0, said: '' }, how);
  for (const [bad, why] of [[all => writeFileSync(join(all, 'SweetWalk'), program('Welcome to our beta.\0')), /^error: SweetWalk says "beta", and only practice may/], [all => writeFileSync(join(all, KNOCK, 'SweetWalkKnock'), program('Knock\0Una demostración\0')), /SweetWalkKnock says "demostración"/], [all => writeFileSync(join(all, 'places.json'), '{"about":"A sample"}'), /places\.json says "sample"/], [all => put(join(all, 'en.lproj/InfoPlist.strings'), '<?xml version="1.0"?><plist version="1.0"><dict><key>NSCalendarsFullAccessUsageDescription</key><string>For the hackathon.</string></dict></plist>'), /InfoPlist\.strings says "hackathon"/]])
    for (const how of ['final', 'for-review']) stopped(await mac.look(how, one(bad)), why);
});
test('where the final address is set, a release build without what Apple asks for does not get done', async t => {
  const mac = apple(t), home = { ...Object.fromEntries([...WRONG, ...Object.keys(VALUES).map(k => [k])].map(([k]) => [k, undefined])), SWEETWALK_COMMIT: '', SWEETWALK_FINAL: GOOD }, good = app(mac, { with: STORE }), bad = app(mac, { with: { ...STORE, SWEETWALK_MAIL: '' } });
  assert.deepEqual(await mac.built(good, home), { code: 0, said: '' }); stopped(await mac.built(bad, home), /no address where people can write to us/); for (const more of [{ CONFIGURATION: 'Debug' }, { SWEETWALK_FINAL: '' }, { SWEETWALK_FINAL: undefined }]) assert.deepEqual(await mac.built(bad, { ...home, ...more }), { code: 0, said: '' }, JSON.stringify(more));
  // At Apple's computers that word changes nothing, so nobody gets round the checks for a release with it.
  stopped(await mac.built(good, { SWEETWALK_FINAL: GOOD }), /weren't green/);
});
test('no app, a second one, or a build that failed is red too', async t => {
  const mac = apple(t), good = app(mac); stopped(await mac.after(good, { CI_XCODEBUILD_EXIT_CODE: '65' }), /CI_XCODEBUILD_EXIT_CODE isn't 0/); stopped(await mac.after(good, { CI_XCODEBUILD_EXIT_CODE: undefined }), /CI_XCODEBUILD_EXIT_CODE isn't 0/);
  stopped(await mac.after(good, { CI_APP_STORE_SIGNED_APP_PATH: undefined }), /no app signed for TestFlight/); stopped(await mac.after(good, { CI_APP_STORE_SIGNED_APP_PATH: mac.repo }), /one signed app, and only one/);
  for (const name of ['One.ipa', 'Two.ipa']) put(join(mac.dir, 'two', name), ''); stopped(await mac.after(good, { CI_APP_STORE_SIGNED_APP_PATH: join(mac.dir, 'two') }), /one signed app, and only one/); assert.ok(!existsSync(mac.note));
});

// The project

const NEEDS = `This needs a Mac with XcodeGen ${pin('XCODEGEN')}`;
test('the project in the repo is the one ios/project.yml makes', t => {
  const mine = spawnSync('xcodegen', ['--version'], { encoding: 'utf8' }); if (mine.stdout?.trim() !== `Version: ${pin('XCODEGEN')}`) return t.skip(NEEDS);
  const dir = mkdtempSync(join(tmpdir(), 'detour-')); t.after(() => rmSync(dir, { recursive: true, force: true })); for (const f of files().filter(f => /^(ios|shared)\//.test(f))) put(join(dir, f), readFileSync(join(ROOT, f)));
  const { status, stderr } = spawnSync('xcodegen', ['generate', '--quiet', '--spec', join(dir, 'ios/project.yml')], { encoding: 'utf8' }); assert.equal(status, 0, stderr); for (const f of PROJECT) assert.ok(readFileSync(join(dir, 'ios', f)).equals(readFileSync(join(ROOT, 'ios', f))), `ios/${f} is old. Run npm run project, and commit what it changes`);
});
test('without XcodeGen it still shows when a file or a line is missing from the project', () => {
  const project = read(`ios/${PROJECT[0]}`), { targets } = yaml(read('ios/project.yml')), folders = [...new Set(Object.values(targets).flatMap(x => x.sources).filter(s => typeof s === 'string'))]; assert.ok(folders.length > 4);
  const disk = files().filter(f => f.endsWith('.swift') && folders.some(s => f.startsWith(`ios/${s}/`))).map(f => basename(f)).sort(), listed = [...project.matchAll(/isa = PBXFileReference; lastKnownFileType = sourcecode\.swift; path = "?([^;"]+)"?;/g)].map(m => m[1]).sort(); assert.ok(disk.length > 30); assert.deepEqual(listed, disk, 'run npm run project');
  for (const name of ['SweetWalk', 'SweetWalkWidgets', 'SweetWalkKnock']) {
    const { info } = targets[name], text = read(`ios/${info.path}`), value = v => typeof v === 'string' ? /^(true|false)$/.test(v) ? `<${v}/>` : `<string>${v.replaceAll('&', '&amp;')}</string>` : Array.isArray(v) ? `<array>${v.map(value).join('')}</array>` : `<dict>${Object.entries(v).map(([k, x]) => `<key>${k}</key>${value(x)}`).join('')}</dict>`;
    for (const [k, v] of Object.entries(info.properties)) assert.ok(text.replace(/>\s+</g, '><').includes(`<key>${k}</key>${value(v)}`), `ios/${info.path}: ${k}. Run npm run project`);
    // Every other line is one that XcodeGen writes by itself.
    assert.deepEqual([...text.matchAll(/^\t<key>(.+)<\/key>$/gm)].map(m => m[1]).filter(k => !Object.hasOwn(info.properties, k)), ['CFBundleDevelopmentRegion', 'CFBundleExecutable', 'CFBundleIdentifier', 'CFBundleInfoDictionaryVersion', 'CFBundlePackageType'], `ios/${info.path}. Run npm run project`);
  }
});
test("every part of it goes by the app's name, and only a copy for trying things out asks for the network at home", () => {
  for (const name of ['SweetWalk', 'SweetWalkWidgets', 'SweetWalkKnock']) assert.match(read(`ios/${name}/Info.plist`), /<key>CFBundleName<\/key>\s*<string>Sweet Walk<\/string>/, name);
  const settings = [...read(`ios/${PROJECT[0]}`).matchAll(/isa = XCBuildConfiguration;[\s\S]*?buildSettings = \{([\s\S]*?)\n\t\t\t\};\s+name = (\w+);/g)].filter(m => m[1].includes('PRODUCT_BUNDLE_IDENTIFIER = app.sweetwalk.ios;')); assert.deepEqual(settings.map(m => m[2]).sort(), ['Debug', 'Release']);
  // Xcode puts them into the list only where it's told to make one, and there it adds to ours.
  for (const [, says, kind] of settings) for (const line of [/GENERATE_INFOPLIST_FILE = YES;/, /INFOPLIST_KEY_NSLocalNetworkUsageDescription = "To reach your helper, /]) assert.equal(line.test(says), kind === 'Debug', `${kind}: ${line}`);
  assert.doesNotMatch(['Info.plist', 'en.lproj/InfoPlist.strings', 'es.lproj/InfoPlist.strings'].map(f => read(`ios/SweetWalk/${f}`)).join('\n'), /LocalNetworkUsage/);
});
test('looking at what was built is the last step of the app, and the only script in the project', () => {
  const project = read(`ios/${PROJECT[0]}`), app = /\/\* SweetWalk \*\/ = \{\s+isa = PBXNativeTarget;[\s\S]*?buildPhases = \(([\s\S]*?)\);/.exec(project)[1].trim().split('\n'), scripts = project.match(/isa = PBXShellScriptBuildPhase;[\s\S]*?\};/g);
  assert.match(app.at(-1), /Look at what was built/); assert.equal(scripts.length, 1); assert.match(scripts[0], /alwaysOutOfDate = 1;/); assert.match(scripts[0], /showEnvVarsInLog = 0;/); assert.match(scripts[0], /shellScript = "\\"\$\{SRCROOT:\?\}\/ci_scripts\/built\.sh\\"";/); assert.match(scripts[0], /runOnlyForDeploymentPostprocessing = 0;/);
  assert.match(scripts[0], /"\$\(TARGET_BUILD_DIR\)\/\$\(INFOPLIST_PATH\)",\s+"\$\(TARGET_BUILD_DIR\)\/\$\(EXECUTABLE_PATH\)",/, 'it waits for the list and the program');
  assert.doesNotMatch(project, /XCRemoteSwiftPackageReference|PBXBuildRule/); assert.doesNotMatch(project, /DEVELOPMENT_TEAM|DevelopmentTeam|PROVISIONING_PROFILE|CODE_SIGN_IDENTITY = "Apple/, 'Xcode wrote a team into the project. Take it out again: git checkout ios/SweetWalk.xcodeproj'); assert.doesNotMatch(project, /SWEETWALK_\w+ = /);
});
test('the app asks for what friends, signing in and Apple Health take at most, the widget and what opens a knock for nothing, and what that is stands in the repo', () => {
  const project = read(`ios/${PROJECT[0]}`), asks = [...project.matchAll(/isa = XCBuildConfiguration;[\s\S]*?buildSettings = \{([\s\S]*?)\n\t\t\t\};/g)].map(m => m[1]).filter(s => s.includes('CODE_SIGN_ENTITLEMENTS'));
  assert.equal(asks.length, 2); for (const it of asks) { assert.match(it, /CODE_SIGN_ENTITLEMENTS = "\$\(SWEETWALK_RIGHTS\)";/); assert.match(it, /PRODUCT_BUNDLE_IDENTIFIER = app\.sweetwalk\.ios;/); }
  assert.deepEqual(files().filter(f => f.endsWith('.entitlements')), [`ios/${RIGHT}`]); assert.equal(read(`ios/${RIGHT}`).replace(/>\s+</g, '><').match(/<dict>.*<\/dict>/)[0], `<dict><key>${PUSH}</key><string>development</string><key>${LINKS}</key><array><string>applinks:$(SWEETWALK_FRIENDS)</string></array><key>${PLACES}</key><array><string>$(AppIdentifierPrefix)${APP}</string><string>$(AppIdentifierPrefix)${APP}.knock</string></array><key>${SIGN_IN}</key><array><string>Default</string></array><key>${HEALTH}</key><true/></dict>`, 'its own place comes first, because that is where the key for friends has always been');
});
test('git keeps what XcodeGen makes of the project and nothing that Xcode adds', t => {
  const dir = mkdtempSync(join(tmpdir(), 'detour-')); t.after(() => rmSync(dir, { recursive: true, force: true })); spawnSync('git', ['init', '-q', dir]); cpSync(join(ROOT, '.gitignore'), join(dir, '.gitignore'));
  const mine = PROJECT.map(f => `ios/${f}`), others = ['ios/SweetWalk.xcodeproj/xcuserdata/me.xcuserdatad/x.plist', 'ios/SweetWalk.xcodeproj/project.xcworkspace/xcuserdata/me/UserInterfaceState.xcuserstate', 'ios/SweetWalk.xcodeproj/xcshareddata/xcodecloud/manifest.json', 'ios/SweetWalk.xcodeproj/xcshareddata/xcschemes/Other.xcscheme', 'ios/Other.xcodeproj/project.pbxproj', 'ios/Local.xcconfig', 'ios/ExportOptions.plist', 'AuthKey_X.p8', 'ios/x.mobileprovision', 'x.p12', 'x.xcarchive/Info.plist', 'SweetWalk.ipa'];
  for (const f of [...mine, ...others]) put(join(dir, f), 'x'); assert.deepEqual(spawnSync('git', ['-C', dir, 'ls-files', '-co', '--exclude-standard'], { encoding: 'utf8' }).stdout.trim().split('\n').sort(), ['.gitignore', ...mine].sort());
});
test('Xcode Cloud can start the scripts', () => { for (const f of ['ci_pre_xcodebuild.sh', 'ci_post_xcodebuild.sh', 'built.sh', 'project.sh']) { assert.ok(statSync(join(ROOT, 'ios/ci_scripts', f)).mode & 0o100, f); assert.match(read(`ios/ci_scripts/${f}`), /^#!\/bin\/bash\n[\s\S]*\nset -euo pipefail\n/, f); } assert.deepEqual(readdirSync(join(ROOT, 'ios/ci_scripts')).filter(f => f.startsWith('ci_')), ['ci_post_xcodebuild.sh', 'ci_pre_xcodebuild.sh']); });

// GitHub

const EVENTS = ['push', 'pull_request'], ACTIONS = ['actions/checkout', 'actions/setup-node'], JOB = ['name', 'runs-on', 'timeout-minutes', 'container', 'env', 'permissions', 'steps', 'needs'], STEP = ['name', 'uses', 'with', 'run', 'env'];
/** Everything about a workflow that could give somebody more than they should have. */
export function faults(text) {
  const all = [], say = (is, what) => { if (is) all.push(what); }, bare = code(text), same = (a, b) => JSON.stringify(a) === JSON.stringify(b); let file; try { file = yaml(text); } catch (e) { return [`nobody can read it: ${e.message}`]; }
  const on = typeof file.on === 'string' ? [file.on] : Array.isArray(file.on) ? file.on : Object.keys(file.on ?? {}), least = p => same(p, { contents: 'read' }); say(!on.length || on.some(e => !EVENTS.includes(e)), 'it starts for something else'); say(!least(file.permissions), 'it may do more than read');
  say(/\$\{\{/.test(bare), 'something from outside is pasted in'); say(/\bsecrets\b/i.test(bare), 'it uses a secret'); say(Object.keys(file).some(k => !['name', 'on', 'permissions', 'jobs'].includes(k)), 'it has a part nobody looked at'); say(LOOSE.test(bare), "it gets something that isn't pinned");
  const uses = [...text.matchAll(/^.*\buses\b.*$/gm)].map(m => m[0]).filter(l => !/^\s*#/.test(l)); say(uses.some(l => !/^\s+(- )?uses: [\w.-]+\/[\w./-]+@[0-9a-f]{40} # v\d+\.\d+\.\d+$/.test(l)), "an action isn't pinned, or doesn't say its version");
  for (const [name, job] of Object.entries(file.jobs ?? {})) {
    say(Object.keys(job).some(k => !JOB.includes(k)), `${name} has a part nobody looked at`); say(!/^(ubuntu|macos)-\d+(\.\d+)?$/.test(job['runs-on']), `${name} doesn't run on one of GitHub's computers with a fixed name`); say(!(Number(job['timeout-minutes']) <= 30), `${name} may run for hours`); say(job.permissions && !least(job.permissions), `${name} may do more than read`);
    say(job.container && !/^[\w./-]+:[\w.-]+@sha256:[0-9a-f]{64}$/.test(job.container), `${name} runs in an image that isn't pinned`);
    for (const step of job.steps ?? []) { const action = step.uses?.split('@')[0]; say(Object.keys(step).some(k => !STEP.includes(k)), `${name} has a step nobody looked at`); say(action && !ACTIONS.includes(action), `${name} uses an action nobody looked at`); say(action === 'actions/checkout' && !same(step.with, { 'persist-credentials': 'false' }), `${name} keeps the key it fetched the code with`); }
  }
  return all;
}
test('a workflow at GitHub may read the code and nothing else', () => {
  assert.deepEqual(FLOWS, ['.github/workflows/test.yml']); const good = read(FLOWS[0]); assert.deepEqual(faults(good), []); assert.deepEqual(Object.keys(yaml(good).jobs), ['offline', 'later']);
  const swap = (from, to) => { assert.ok(good.includes(from), from); return good.replace(from, to); }, sha = /checkout@([0-9a-f]{40}) # (v[\d.]+)/.exec(good), [limit] = /^ {4}timeout-minutes: \d+$/m.exec(good);
  for (const [bad, why] of [
    [swap('  contents: read', '  contents: write'), /more than read/], [swap('permissions:\n  contents: read\n', ''), /more than read/], [swap('  contents: read', '  contents: read\n  id-token: write'), /more than read/], [swap('permissions:\n  contents: read', 'permissions: write-all'), /more than read/], [swap(limit, `${limit}\n    permissions:\n      contents: write`), /offline may do more/],
    [swap('on: [push, pull_request]', 'on: [push, pull_request_target]'), /something else/], [swap('on: [push, pull_request]', 'on:\n  workflow_run:\n    workflows: [test]'), /something else/], [swap('on: [push, pull_request]', 'on: issue_comment'), /something else/],
    [swap(`@${sha[1]} # ${sha[2]}`, '@v7'), /isn't pinned/], [swap(`@${sha[1]} # ${sha[2]}`, `@${sha[1]}`), /doesn't say its version/], [swap(`@${sha[1]}`, `@${sha[1].slice(0, 12)}`), /isn't pinned/], [swap('actions/setup-node@', 'somebody/setup-node@'), /nobody looked at/],
    [swap('        with:\n          persist-credentials: false\n', ''), /keeps the key/], [swap('persist-credentials: false', 'persist-credentials: true'), /keeps the key/], [swap('persist-credentials: false', 'persist-credentials: false\n          ref: main'), /keeps the key/],
    [swap('- run: npm test', '- run: echo ${{ github.event.pull_request.title }}'), /from outside/], [swap('- run: npm test', '- run: npm test\n        env:\n          KEY: ${{ secrets.KEY }}'), /a secret/], [swap('ubuntu-26.04', 'self-hosted'), /GitHub's computers/], [swap('ubuntu-26.04', 'ubuntu-latest'), /GitHub's computers/], [swap('ubuntu-26.04', '[self-hosted, macos]'), /GitHub's computers/],
    [swap('npm ci --ignore-scripts', 'npm ci'), /isn't pinned/], [swap('npm ci --ignore-scripts', 'npm install'), /isn't pinned/], [swap(limit, `${limit}\n    container: swift:6.2.4`), /image that isn't pinned/], [swap(`${limit}\n`, ''), /for hours/], [swap(limit, '    timeout-minutes: 31'), /for hours/], [`${good}  more:\n    uses: ./.github/workflows/other.yml\n`, /isn't pinned/], [swap('    steps:', '    strategy: x\n    steps:'), /nobody looked at/], [swap('  contents: read', '  contents: &a read'), /nobody can read/], [good.replace('jobs:', 'defaults: x\njobs:'), /nobody looked at/],
  ]) assert.ok(faults(bad).some(f => why.test(f)), `${why} wasn't noticed: ${faults(bad).join(', ') || 'nothing was'}`);
});

// Nobody's keys, nobody's names, and no way out but Apple's own

// A link says where something lies on somebody's own computer, and a folder's name with a slash behind it doesn't keep a link of that name out.
test('no link leads out of the repo, and git leaves out what one would lead to', t => {
  // The copies that breaks.mjs makes have no git in them, so there only the second half counts.
  const kept = spawnSync('git', ['ls-files', '-s'], { cwd: ROOT, encoding: 'utf8' }).stdout.split('\n').filter(Boolean); assert.ok(kept.length > 200 || !existsSync(join(ROOT, '.git'))); assert.deepEqual(kept.filter(l => l.startsWith('120000')).map(l => l.split('\t')[1]), []);
  const dir = mkdtempSync(join(tmpdir(), 'detour-')); t.after(() => rmSync(dir, { recursive: true, force: true })); assert.equal(spawnSync('git', ['init', '-q', dir]).status, 0); cpSync(join(ROOT, '.gitignore'), join(dir, '.gitignore'));
  for (const name of ['.runtime', 'node_modules']) symlinkSync(tmpdir(), join(dir, name)); assert.equal(spawnSync('git', ['-C', dir, 'ls-files', '-co', '--exclude-standard'], { encoding: 'utf8' }).stdout.trim(), '.gitignore');
});

const APPLES_FILES = /\.(p8|p12|pfx|cer|certSigningRequest|mobileprovision|provisionprofile|keychain(-db)?|ipa)$|(^|\/)(AuthKey_|ExportOptions|Local\.xcconfig)|\.xcarchive\//i;
const APPLES_WORDS = /-----BEGIN [A-Z ]*(PRIVATE KEY|CERTIFICATE)-----|DEVELOPMENT_TEAM\s*[=:]\s*"?[A-Z0-9]{10}\b/, WAYS_OUT = /\b(altool|notarytool|iTMSTransporter|fastlane|deliver|pilot)\b|-exportArchive|-allowProvisioningUpdates|-authenticationKey|api\.appstoreconnect|APP_?STORE_?CONNECT|\bASC_|APPLE_(ID|PASSWORD|KEY)|\bsecurity\s+(import|create|unlock|find|add|set|default|list|cms)/;
const apples = all => all.flatMap(([name, text]) => [...(APPLES_FILES.test(name) ? [`${name} never belongs in the repo`] : []), ...(APPLES_WORDS.test(text) ? [`${name} has a key, a certificate or a team in it`] : []), ...(/^(ios\/ci_scripts|\.github)\/|^package\.json$/.test(name) && WAYS_OUT.test(name.endsWith('.json') ? text : code(text)) ? [`${name} signs or uploads by itself`] : [])]);
test("nothing of Apple's is in the repo, and only Apple signs and uploads", () => {
  const all = files(); assert.ok(all.length > 200); assert.ok(all.includes('ios/ci_scripts/gate.sh') && all.includes(FLOWS[0])); assert.deepEqual(apples(all.map(f => [f, readFileSync(join(ROOT, f), 'latin1')])), []);
  const line = '-'.repeat(5), script = 'ios/ci_scripts/x.sh';
  for (const bad of [['AuthKey_ABC.p8', ''], ['ios/dist.p12', ''], ['a/b.mobileprovision', ''], ['ios/ExportOptions.plist', ''], ['ios/Local.xcconfig', ''], ['a.md', `${line}BEGIN PRIVATE KEY${line}`], ['ios/x.txt', `${line}BEGIN CERTIFICATE${line}`], ['ios/x.xcconfig', `DEVELOPMENT_TEAM = ${SOMEBODY.team}`], [`ios/${PROJECT[0]}`, `DEVELOPMENT_TEAM = ${SOMEBODY.team};`],
    ...['xcrun altool --upload-app', 'xcodebuild -exportArchive', 'xcodebuild -allowProvisioningUpdates', 'fastlane pilot', 'security import x.p12', 'curl https://api.appstoreconnect.apple.com/v1/builds', 'echo $APP_STORE_CONNECT_KEY', 'xcodebuild -authenticationKeyPath x'].map(l => [script, l]), ['.github/workflows/x.yml', 'KEY: $ASC_KEY_ID']]) assert.equal(apples([bad]).length, 1, bad.join(': '));
});
/** Everything that private.mjs knows, and also what's made up or meant for everybody: here nobody is named at all. A number like 192.168.1.20 may be somebody's computer, and only here nothing has one. */
const ADDRESS = /(?<![\d.])\d{1,3}(\.\d{1,3}){3}(?![\d.])/, SITE = 'a website nobody looked at', named = text => [...new Set([...found(text, { strict: true }).map(f => f.what).filter(what => what !== SITE), ...(ADDRESS.test(text) ? ['an address'] : [])])];
test('the scripts, the workflow and the page name nobody', () => {
  for (const f of [...SCRIPTS, ...FLOWS, PAGE, 'ios/ci_scripts/by-hand.txt', 'ios/SweetWalk.xcconfig']) assert.deepEqual(named(read(f).replace(/^\s*from .*$|(?<=uses: )\S+/gm, '')), [], f);
  for (const [bad, what] of [['write to jo@nowhere.madeup', 'a mail address'], ['/Users/jo/x', "somebody's folder"], [`the team ${SOMEBODY.team}`, 'a team number'], ['at 192.168.1.20', 'an address'], ['helper.jo.workers.dev', "a server's address"], ["Jo's iPhone", "somebody's device"], ['https://github.com/jo/walks', "somebody's repository"]]) assert.deepEqual(named(bad), [what], bad);
});

// Once through, from the push to the note above the build

test('a whole release says nothing it should keep to itself, and asks nobody for a Keychain', async t => {
  const mac = apple(t), all = [await mac.before()], good = app(mac); all.push(await mac.built(good), await mac.after(good)); for (const { code, said } of all) assert.equal(code, 0, said);
  assert.ok(!mac.calls().some(c => c.startsWith('security')), 'the Keychain'); for (const { said } of all) assert.ok(!said.includes('went red'));
  // This and everything the scripts said in all the tests above, right or wrong.
  for (const { said } of all) assert.ok(SAID.includes(said.replaceAll(mac.dir, '')), 'somebody stopped listening');
  const said = [...SAID, readFileSync(mac.note, 'utf8')].join('\n'); for (const [what, value] of [...Object.entries(VALUES), ...Object.entries(SOMEBODY), ['commit', mac.commit]]) assert.ok(!said.includes(value), `something said the ${what}`); assert.deepEqual(named(said), []);
});
