// What the compiler doesn't say about the app, and what a test run may not start by itself.
import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readdirSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';

const ios = new URL('../ios/', import.meta.url), files = readdirSync(ios, { recursive: true }).filter(f => f.endsWith('.swift') && !/(^|\/)\.?build\//.test(f)).map(f => [f, readFileSync(new URL(f, ios), 'utf8')]);

/** Without what's only there while somebody works on it. `#else` belongs to a release. */
const released = code => { const open = []; return code.split('\n').filter(l => { const [, what, rest] = /^\s*#(if|elseif|else|endif)\b\s*(.*)$/.exec(l) ?? []; if (what === 'if') open.push(rest === 'DEBUG'); else if (what === 'endif') open.pop(); else if (what) open[open.length - 1] = false; return !what && !open.includes(true); }).join('\n'); };
test('what a search took is written down while somebody works on it, and never in a release', () => {
  const app = files.filter(([f]) => /^(SweetWalk|Shared|SweetWalkWidgets|SweetWalkKit\/Sources\/SweetWalk(Core|Design))\//.test(f)), says = /\b(NSLog|os_log|LookClock)\b|\bLOOK \\\(|\b(debugPrint|Logger)\(|\bprint\("|\bclock\.(did|asked|line)\b|\bvar log\b/;
  assert.ok(app.length > 50 && app.some(([, code]) => /log\(clock\.line\)/.test(code)), 'it finds them');
  assert.deepEqual(app.flatMap(([f, code]) => released(code).split('\n').filter(l => says.test(l)).map(l => `${f}: ${l.trim()}`)), []);
});

// A copy for trying things out can have an Apple Health in memory, so that the question after a walk comes up on a phone it isn't signed for. In a release that would look as if walks were saved.
test('Apple Health in memory is never in a release, and what nobody walked never goes into the one on a phone', () => {
  const app = files.filter(([f]) => /^(SweetWalk|Shared|SweetWalkWidgets|SweetWalkKnock|SweetWalkKit\/Sources)\//.test(f)), start = app.find(([f]) => f === 'SweetWalk/SweetWalkApp.swift')[1], staged = app.find(([f]) => f === 'SweetWalk/Debug/Staged.swift')[1];
  assert.match(start, /if let book = Staged\.health\(/, 'it finds it'); assert.deepEqual(app.filter(([, code]) => /\b(Logbook|Staged)\b/.test(released(code).replace(/\/\/.*$/gm, ''))).map(([f]) => f), []);
  assert.match(released(start), /static var health: \(any Health\)\? \{\s*return AppleHealth\.mine\s*\}/); assert.match(released(start), /health: health, shop/);
  assert.equal(staged.match(/AppleHealth/g).length, 1); assert.match(staged, /if [^\n]*environment\["SIMULATOR_UDID"\] != nil \{ return AppleHealth\.mine \}/);
});

/** The compiler sees to it that two threads never change the same thing at once, unless somebody tells it to look away. The tests' own listener did. It lost a request now and then, and one time in twenty the whole app died of it (2026-12-27). */
test('nothing that several threads can change is hidden from the compiler', () => {
  const away = files.flatMap(([f, code]) => code.split('\n').filter(l => /nonisolated\(unsafe\)|@unchecked\s+Sendable/.test(l) && !/^\s*\/\//.test(l)).map(l => `${f}: ${l.trim()}`)); assert.ok(away.length > 3, 'it finds them');
  assert.deepEqual(away.filter(l => /nonisolated\(unsafe\).*\bstatic\b.*\bvar\b/.test(l)), []);
  // In the app itself only two typefaces are, and those are read once and never changed.
  assert.deepEqual(away.filter(l => /^(SweetWalk|Shared|SweetWalkWidgets|SweetWalkKit\/Sources\/SweetWalk(Core|Design))\//.test(l) && !/^SweetWalkKit\/Sources\/SweetWalkDesign\/Lettering\.swift: nonisolated\(unsafe\) private static let /.test(l)), []);
});
// `node --test` without a name starts everything in this folder, the app's big rounds and the breaks too. On 2026-12-28 that was three of them at once, with 10 GB of memory, on a Mac other people needed.
test('nobody who only types node --test starts the long runs', () => {
  for (const f of ['app', 'breaks', 'hands', 'released']) {
    // Nothing can be started from here, so without its guard it fails or says something.
    const { status, stdout, stderr } = spawnSync(process.execPath, ['--no-warnings', `test/${f}.mjs`], { cwd: new URL('..', import.meta.url), env: { NODE_TEST_CONTEXT: 'child', PATH: '/nowhere', CLOUDFLARED_PATH: '/nowhere', TMPDIR: tmpdir() }, timeout: 15000, encoding: 'utf8' });
    assert.deepEqual([f, status, stdout, stderr], [f, 0, '', '']);
  }
});
