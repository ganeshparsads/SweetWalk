// A made-up Apple computer, so a release can be tried without Apple, without a Mac and without anybody's keys.
// The scripts in ios/ci_scripts are the real ones, in a small repo of their own. Only the tools they call are pretend, and each writes down who called it and what it could see.
import { execFileSync, spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { chmodSync, cpSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
import { newKey } from '../answers/server.mjs';

export const ROOT = fileURLToPath(new URL('..', import.meta.url)), APP = 'app.sweetwalk.ios', WIDGETS = 'PlugIns/SweetWalkWidgets.appex', KNOCK = 'PlugIns/SweetWalkKnock.appex';
export const PROJECT = ['SweetWalk.xcodeproj/project.pbxproj', 'SweetWalk.xcodeproj/project.xcworkspace/contents.xcworkspacedata', 'SweetWalk.xcodeproj/xcshareddata/xcschemes/SweetWalk.xcscheme', 'SweetWalk.xcodeproj/xcshareddata/xcschemes/Released.xcscheme', 'SweetWalk/Info.plist', 'SweetWalkWidgets/Info.plist', 'SweetWalkKnock/Info.plist'];
export const read = path => readFileSync(join(ROOT, path), 'utf8');
export const put = (path, text, mode) => { mkdirSync(dirname(path), { recursive: true }); writeFileSync(path, text); if (mode) chmodSync(path, mode); };

/** Of the right shape, and nobody's: they lead nowhere, and the keys are new every time. */
export const VALUES = { HELPER_HOME: 'answers.nobody.madeup', HELPER_KEY: newKey(), HELPER_RUNNER: 'runner.nobody.madeup', HELPER_RUNNER_KEY: newKey() };
/** An address for friends, which a release may have and doesn't need. */
export const FRIENDS = 'friends.nobody.madeup';
/** What such a copy is signed with, and no other one is. */
export const RIGHT = 'SweetWalk/Friends.entitlements';
/** What codesign says about whoever signed. No log may repeat it. */
export const SOMEBODY = { person: 'Quincy Madeup', team: 'Q7MADEUP42' };
/** Everything any of the scripts said, in all of the tests. */
export const SAID = [];

const temp = () => mkdtempSync(join(tmpdir(), 'detour-')), made = [];
export const tidy = () => { for (const dir of made) rmSync(dir, { recursive: true, force: true }); };
const git = (repo, ...args) => execFileSync('git', ['-C', repo, '-c', 'user.name=nobody', '-c', 'user.email=nobody@nowhere.madeup', '-c', 'core.hooksPath=/dev/null', '-c', 'commit.gpgsign=false', '-c', 'maintenance.auto=false', '-c', 'gc.auto=0', ...args], { env: { PATH: process.env.PATH, HOME: repo, GIT_CONFIG_NOSYSTEM: '1' }, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
const zip = (folder, what, to) => execFileSync('python3', ['-I', '-m', 'zipfile', '-c', to, what], { cwd: folder });

// Each pretend tool says who it is. `heard` writes that down with everything around it, and ends red for whoever is in the file `red`. What goes into Node is a file of its own.
const HEARD = `#!/bin/sh
here=$(cd "$(dirname "$0")/.." && pwd)
{ echo "$*"; echo "at=$(pwd)"; env; } >> "$here/heard"
[ "$1" != node ] || cat > "$here/input"
if grep -qxF "$1 $2" "$here/red"; then echo "$1 $2 went red"; exit 1; fi
`;
const TOOLS = {
  heard: HEARD,
  curl: `#!/bin/sh
heard curl "$@" || exit 1
while [ $# -gt 1 ]; do [ "$1" != -o ] || to=$2; shift; done
cp "$(dirname "$0")/../shelf/$(basename "$1")" "$to"
`,
  swift: '#!/bin/sh\nheard swift "$@"\n', security: '#!/bin/sh\nheard security "$@"\n',
  codesign: `#!/bin/sh
echo "Authority=Apple Distribution: ${SOMEBODY.person} (${SOMEBODY.team})" >&2
heard codesign "$@" >&2 || exit 1
for app; do :; done
[ "$1" != -d ] || cat "$app/_CodeSignature/rights"
`,
};
/** What the Mac says about itself. */
export const MAC = { system: 'Darwin', chip: 'arm64', macos: '27.2.1', xcode: 'Xcode 27.2' };

/** The repo as it is now, made small, and a shelf with the two files a release fetches. Their hashes are the only thing changed in the scripts. */
let base;
function start() {
  if (base) return base.dir;
  const dir = temp(), repo = join(dir, 'repository'), shelf = join(dir, 'shelf'), kit = temp(); made.push(dir, kit); mkdirSync(shelf);
  for (const f of ['ios/ci_scripts', 'ios/project.yml', 'ios/SweetWalk.xcconfig', 'ios/SweetWalk', 'ios/Shared', 'ios/SweetWalkWidgets', 'ios/SweetWalkKnock', 'ios/SweetWalkKit/Sources/SweetWalkCore', ...PROJECT.map(f => `ios/${f}`), 'shared/places.json', 'shared/sealed.json', 'package.json', 'package-lock.json', '.gitignore']) cpSync(join(ROOT, f), join(repo, f), { recursive: true, filter: from => !from.includes('__pycache__') });
  // The pretend XcodeGen makes what's in the repo now, whatever a test has done to its own copy.
  put(join(kit, 'xcodegen/bin/xcodegen'), '#!/bin/sh\nheard xcodegen "$@" && cp -R "$(dirname "$0")/../share/made/." ios/\n', 0o755);
  for (const f of PROJECT) put(join(kit, 'xcodegen/share/made', f), read(`ios/${f}`));
  const scripts = join(repo, 'ios/ci_scripts/tools.sh'), pin = name => new RegExp(`^${name}=(.*)$`, 'm').exec(readFileSync(scripts, 'utf8'))[1], node = `node-v${pin('NODE')}-darwin-arm64`;
  for (const tool of ['npm', 'node']) put(join(kit, node, 'bin', tool), `#!/bin/sh\nheard ${tool} "$@"\n`, 0o755);
  zip(kit, 'xcodegen/', join(shelf, 'xcodegen.zip')); execFileSync('tar', ['-czf', join(shelf, `${node}.tar.gz`), '-C', kit, node]);
  const hash = file => createHash('sha256').update(readFileSync(join(shelf, file))).digest('hex');
  writeFileSync(scripts, readFileSync(scripts, 'utf8').replace(pin('XCODEGEN_HASH'), hash('xcodegen.zip')).replace(pin('NODE_HASH'), hash(`${node}.tar.gz`)));
  git(repo, 'init', '-q', '-b', 'main'); git(repo, 'add', '-A'); git(repo, 'commit', '-qm', 'a made-up commit');
  base = { dir, commit: git(repo, 'rev-parse', 'HEAD') }; return dir;
}

/**
 * One of Apple's computers with the commit on it. `change` may do something to the repo first, and is committed. `red` names the tools that fail, such as "npm test".
 * `before`, `built` and `after` start the three scripts the way Xcode Cloud and Xcode do, with `more` around them. Undefined takes something away.
 */
export function apple(t, { change, red = [], mac = {} } = {}) {
  const dir = temp(), repo = join(dir, 'repository'), its = { ...MAC, ...mac }; t.after(() => rmSync(dir, { recursive: true, force: true }));
  cpSync(start(), dir, { recursive: true }); mkdirSync(join(dir, 'home')); mkdirSync(join(dir, 'tmp')); writeFileSync(join(dir, 'heard'), ''); writeFileSync(join(dir, 'red'), red.join('\n'));
  if (change) { change(repo); git(repo, 'add', '-A'); git(repo, 'commit', '-qm', 'changed', '--allow-empty'); }
  for (const [name, text] of Object.entries({ ...TOOLS, uname: `#!/bin/sh\ncase $1 in -s) echo ${its.system} ;; *) echo ${its.chip} ;; esac\n`, sw_vers: `#!/bin/sh\necho ${its.macos}\n`, xcodebuild: `#!/bin/sh\necho "${its.xcode}"\n` })) put(join(dir, 'bin', name), text, 0o755);
  const commit = change ? git(repo, 'rev-parse', 'HEAD') : base.commit, around = {
    PATH: `${join(dir, 'bin')}:/usr/bin:/bin:/usr/sbin:/sbin`, HOME: join(dir, 'home'), TMPDIR: join(dir, 'tmp'), ...VALUES, RELEASES: 'on', APPLES_OWN: 'something only Apple knows',
    CI: 'TRUE', CI_XCODE_CLOUD: 'TRUE', CI_BRANCH: 'main', CI_GIT_REF: 'refs/heads/main', CI_START_CONDITION: 'push', CI_XCODEBUILD_ACTION: 'archive', CI_XCODE_SCHEME: 'SweetWalk', CI_PRODUCT_PLATFORM: 'iOS', CI_BUILD_NUMBER: '12', CI_COMMIT: commit,
  };
  const go = (command, args, more = {}) => new Promise(done => {
    const env = Object.fromEntries(Object.entries({ ...around, ...more }).filter(([, v]) => v !== undefined)), p = spawn(command, args, { cwd: scripts, env, stdio: ['ignore', 'pipe', 'pipe'] });
    let said = ''; for (const out of [p.stdout, p.stderr]) out.on('data', d => { said += d; });
    p.on('error', e => done({ code: -1, said: String(e) })).on('close', code => { SAID.push(said.replaceAll(dir, '')); done({ code, said }); });
  });
  const scripts = join(repo, 'ios/ci_scripts'), run = (script, more) => go(join(scripts, script), [], more), settings = join(repo, 'ios/Local.xcconfig');
  return {
    dir, repo, commit, settings, heard: () => readFileSync(join(dir, 'heard'), 'utf8'), input: () => readFileSync(join(dir, 'input'), 'utf8'), calls: () => readFileSync(join(dir, 'heard'), 'utf8').split('\n').filter(l => /^(curl|swift|codesign|security|xcodegen|npm|node) /.test(l)),
    before: more => run('ci_pre_xcodebuild.sh', more),
    /** What the last two do with an app, without everything around it. */
    look: (how, app) => go('python3', ['-I', join(scripts, 'inside.py'), how, app]),
    /** The last step of the build, with what Xcode puts around it, and with the poorest language there is. Linux doesn't have the Mac's, and its bash would say so. */
    built: (app, more) => run('built.sh', { LC_ALL: process.platform === 'darwin' ? 'en_US.US-ASCII' : 'C', CONFIGURATION: 'Release', SWIFT_ACTIVE_COMPILATION_CONDITIONS: '', TARGET_BUILD_DIR: dirname(app), WRAPPER_NAME: 'SweetWalk.app', SWEETWALK_COMMIT: commit, ...more }),
    after: (app, more) => { const signed = mkdtempSync(join(dir, 'signed-')); zip(dirname(dirname(app)), 'Payload/', join(signed, 'SweetWalk.ipa')); return run('ci_post_xcodebuild.sh', { CI_XCODEBUILD_EXIT_CODE: '0', CI_APP_STORE_SIGNED_APP_PATH: signed, ...more }); },
    note: join(repo, 'ios/TestFlight/WhatToTest.en-US.txt'),
  };
}

/** A program with two parts, like a real one: what a phone loads, and names that only a debugger reads. */
export const program = (words, names = '') => {
  const parts = [['__TEXT', Buffer.from(words)], ['__LINKEDIT', Buffer.from(names)]], head = Buffer.alloc(32 + 72 * parts.length); let at = head.length;
  head.writeUInt32LE(0xfeedfacf, 0); head.writeUInt32LE(parts.length, 16);
  parts.forEach(([name, bytes], i) => { const c = 32 + 72 * i; head.writeUInt32LE(0x19, c); head.writeUInt32LE(72, c + 4); head.write(name, c + 8, 'latin1'); head.writeBigUInt64LE(BigInt(at), c + 40); head.writeBigUInt64LE(BigInt(bytes.length), c + 48); at += bytes.length; });
  return Buffer.concat([head, ...parts.map(p => p[1])]);
};
const list = (source, values, more = {}) => read(`ios/${source}/Info.plist`).replace(/\$\((\w+)\)/g, (all, name) => values[name] ?? all).replace(/<\/dict>\s*<\/plist>\s*$/, `${Object.entries(more).map(([k, v]) => `<key>${k}</key>${v === true ? '<true/>' : `<string>${v}</string>`}`).join('')}</dict></plist>`);
export const rights = (id, more = {}, team = SOMEBODY.team) => `<?xml version="1.0"?><plist version="1.0"><dict>${Object.entries({ 'application-identifier': `${team}.${id}`, 'com.apple.developer.team-identifier': SOMEBODY.team, 'get-task-allow': false, 'beta-reports-active': true, ...more }).filter(([, v]) => v !== undefined).map(([k, v]) => `<key>${k}</key>${typeof v === 'boolean' ? `<${v}/>` : Array.isArray(v) ? `<array>${v.map(x => `<string>${x}</string>`).join('')}</array>` : `<string>${v}</string>`}`).join('')}</dict></plist>`;

/** The app the way Xcode leaves it: the lists from the repo with the settings filled in, and the three programs. `with` changes a setting, `more` adds to the app's list, and `change` does anything else to the folder. */
export function app({ dir, commit }, { with: other = {}, widget = {}, knock = {}, more = {}, change = () => {} } = {}) {
  const all = join(mkdtempSync(join(dir, 'app-')), 'Payload/SweetWalk.app'), values = { DEVELOPMENT_LANGUAGE: 'en', AppIdentifierPrefix: `${SOMEBODY.team}.`, EXECUTABLE_NAME: 'SweetWalk', PRODUCT_NAME: 'SweetWalk', PRODUCT_BUNDLE_IDENTIFIER: APP, MARKETING_VERSION: /^MARKETING_VERSION = (.*)$/m.exec(read('ios/SweetWalk.xcconfig'))[1], CURRENT_PROJECT_VERSION: '12', SWEETWALK_FRIENDS: '', SWEETWALK_RIGHTS: other.SWEETWALK_FRIENDS ? RIGHT : '', SWEETWALK_MAIL: '', SWEETWALK_GOOGLE: '', SWEETWALK_FACEBOOK: '', SWEETWALK_PLUS: '', SWEETWALK_HOME: VALUES.HELPER_HOME, SWEETWALK_KEY: VALUES.HELPER_KEY, SWEETWALK_RUNNER: VALUES.HELPER_RUNNER, SWEETWALK_RUNNER_KEY: VALUES.HELPER_RUNNER_KEY, SWEETWALK_SHARED: 'YES', SWEETWALK_COMMIT: commit, ...other };
  put(join(all, 'Info.plist'), list('SweetWalk', values, { DTPlatformName: 'iphoneos', TFInternalTestingOnly: true, ...more }));
  put(join(all, WIDGETS, 'Info.plist'), list('SweetWalkWidgets', { ...values, EXECUTABLE_NAME: 'SweetWalkWidgets', PRODUCT_NAME: 'SweetWalkWidgets', PRODUCT_BUNDLE_IDENTIFIER: `${APP}.widgets`, ...widget }));
  put(join(all, KNOCK, 'Info.plist'), list('SweetWalkKnock', { ...values, EXECUTABLE_NAME: 'SweetWalkKnock', PRODUCT_NAME: 'SweetWalkKnock', PRODUCT_BUNDLE_IDENTIFIER: `${APP}.knock`, ...knock }));
  // The names for a debugger say Staged.o and somebody's folder. No phone loads them, and Apple takes them out.
  put(join(all, 'SweetWalk'), program('Sweet Walk\0places\0Outside\0', '/Users/somebody/Staged.o\0PretendWorld\0'));
  put(join(all, WIDGETS, 'SweetWalkWidgets'), program('WalkCard\0')); put(join(all, KNOCK, 'SweetWalkKnock'), program('Knock\0'));
  put(join(all, 'places.json'), read('shared/places.json')); put(join(all, '_CodeSignature/rights'), rights(APP)); for (const [at, id] of [[WIDGETS, 'widgets'], [KNOCK, 'knock']]) put(join(all, at, '_CodeSignature/rights'), rights(`${APP}.${id}`));
  change(all);
  return all;
}

/** Every file that belongs to the repo, and no link to a folder, such as somebody's node_modules. In a copy without its history, everything that git would leave out is skipped by name. */
export function files() {
  try { return git(ROOT, 'ls-files', '-co', '--exclude-standard', '-z').split('\0').filter(f => f && statSync(join(ROOT, f), { throwIfNoEntry: false })?.isFile()); } catch {
    const out = new Set(['node_modules', '.git', '.build', '.swiftpm', '.runtime', '.claude', 'build', 'DerivedData', 'xcuserdata', '__pycache__', 'Local.xcconfig', '.DS_Store']), all = [];
    const walk = at => { for (const f of readdirSync(at, { withFileTypes: true })) if (!out.has(f.name)) f.isDirectory() ? walk(join(at, f.name)) : all.push(relative(ROOT, join(at, f.name))); };
    walk(ROOT); return all;
  }
}

/** The little of YAML that our own files use. It refuses anything else, so nothing can hide in a corner it doesn't know. */
export function yaml(text) {
  const no = (why, n) => { throw new Error(`line ${n}: ${why}`); }, rows = [];
  text.split('\n').forEach((line, i) => { const n = i + 1; if (line.includes('\t')) no('a tab', n); const bare = line.replace(/(^|\s)#.*$/, (all, before, at) => /^(?:[^"']|"[^"]*"|'[^']*')*$/.test(line.slice(0, at)) ? '' : no('a # inside quotes', n)).trimEnd(); if (bare.trim()) rows.push({ n, at: bare.length - bare.trimStart().length, text: bare.trim() }); });
  const scalar = (s, n) => {
    if (/^"[^"\\]*"$|^'[^']*'$/.test(s)) return s.slice(1, -1);
    if (/^\[.*\]$/.test(s)) return s.slice(1, -1).trim() ? s.slice(1, -1).split(',').map(x => scalar(x.trim(), n)) : [];
    if (/^[&*!|>{}[\]%@`"'?]|^-\s|: |^<<|:$/.test(s)) no(`"${s}" is more than this reads`, n);
    return s;
  };
  const block = at => {
    if (/^- /.test(rows[0].text)) {
      const all = [];
      while (rows.length && rows[0].at === at) { const row = rows[0]; if (!/^- /.test(row.text)) no('a list that turns into something else', row.n); const inside = row.text.slice(2).trimStart(); if (/^[\w.~-]+:( |$)/.test(inside)) { rows[0] = { n: row.n, at: at + row.text.length - inside.length, text: inside }; all.push(block(rows[0].at)); } else { rows.shift(); all.push(scalar(inside, row.n)); } }
      return all;
    }
    const all = {};
    while (rows.length && rows[0].at === at) {
      const { n, text: line } = rows.shift(), [, said, value] = /^([\w.~-]+|"[^"\\]+"):(?: +(.+))?$/.exec(line) ?? no(`"${line}" isn't a name and a value`, n), name = said.replace(/^"|"$/g, '');
      if (Object.hasOwn(all, name)) no(`${name} is there twice`, n);
      if (/^[|>]-?$/.test(value)) { const lines = []; while (rows.length && rows[0].at > at) lines.push(rows.shift().text); all[name] = lines.join('\n'); continue; }
      all[name] = value !== undefined ? scalar(value, n) : rows.length && (rows[0].at > at || rows[0].at === at && /^- /.test(rows[0].text)) ? block(rows[0].at) : null;
    }
    if (rows.length && rows[0].at > at) no('it moves in where nothing starts', rows[0].n);
    return all;
  };
  const all = rows.length ? block(rows[0].at) : {}; if (rows.length) no('it moves out too far', rows[0].n); return all;
}
