// `npm start -- --offline` is all that a fresh copy needs. Played in an empty folder, with the real `npm start` around it and a stand-in for the npm that would fetch things, so nothing is ever downloaded here.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { chmodSync, copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { how, signedOut } from '../dev.mjs';
import { QUIET } from '../gate/swy.mjs';

const ROOT = fileURLToPath(new URL('..', import.meta.url)), NPM = process.env.PATH.split(delimiter).map(d => join(d, 'npm')).find(existsSync), LOCK = JSON.parse(readFileSync(join(ROOT, 'package-lock.json'), 'utf8')).packages, MINE = `node_modules/swytchcode-cli-${process.platform}-${process.arch}`, SWY = LOCK['node_modules/swytchcode'].version;
const skip = !NPM || !LOCK[MINE] ? 'there is no npm here' : false;
/** The stand-in: it writes down what it was asked, and puts there what `gives` says. */
const FAKE = `#!${process.execPath}
const fs = require('node:fs'); fs.appendFileSync(process.env.ASKED, process.argv.slice(2).join(' ') + '\\n'); if (process.env.GIVES === 'nothing') { console.error('npm error network'); process.exit(1); }
for (const p of ['node_modules/swytchcode', '${MINE}']) { fs.mkdirSync(p, { recursive: true }); fs.writeFileSync(p + '/package.json', JSON.stringify({ version: '${SWY}' })); }`;
const STARTED = "import { existsSync } from 'node:fs'; console.log('started', process.argv.slice(2).join(' '), existsSync('node_modules/swytchcode/package.json'));";

/** A copy with nothing fetched. The program it starts only says that it started, with what, and whether everything was there by then. */
function fresh(t) {
  const home = mkdtempSync(join(tmpdir(), 'ready-')), dir = join(home, 'copy'), bin = join(home, 'bin'), asked = join(home, 'asked'); t.after(() => rmSync(home, { recursive: true, force: true })); for (const d of [dir, bin]) mkdirSync(d);
  for (const f of ['package.json', 'package-lock.json', 'ready.mjs']) copyFileSync(join(ROOT, f), join(dir, f)); writeFileSync(join(dir, 'dev.mjs'), STARTED); writeFileSync(join(bin, 'npm'), FAKE); chmodSync(join(bin, 'npm'), 0o755); writeFileSync(asked, '');
  return { dir, asked: () => readFileSync(asked, 'utf8').split('\n').filter(Boolean), start(more = {}, args = ['start', '--', '--offline']) { const r = spawnSync(process.execPath, [realNpm(), ...args], { cwd: dir, encoding: 'utf8', env: { PATH: `${bin}${delimiter}${process.env.PATH}`, HOME: home, ASKED: asked, npm_config_update_notifier: 'false', npm_config_cache: join(home, 'cache'), ...more } }); return { code: r.status, out: r.stdout, err: r.stderr }; } };
}
const realNpm = () => NPM;

test('in a fresh copy `npm start -- --offline` alone is enough: it fetches what is missing, says so, and starts', { skip }, t => {
  const c = fresh(t), { code, out, err } = c.start(); assert.equal(code, 0, err); assert.match(out, new RegExp(`Not here yet: swytchcode ${SWY} and swytchcode-cli-\\S+ ${SWY}\\. Fetching with npm, just this once\\.\\nGot it\\.`)); assert.match(out, /\nstarted --offline true\n$/, 'and only then does it start, with everything there');
  assert.deepEqual(c.asked(), ['ci --ignore-scripts --no-audit --no-fund --loglevel=error'], 'exactly what the lock file names, and no package gets to run anything');
  const again = c.start(); assert.equal(again.code, 0); assert.ok(!/Not here|Got it/.test(again.out)); assert.equal(c.asked().length, 1, 'the second time there is nothing to fetch');
});
test('an older version than the one the lock file names is fetched again', { skip }, t => {
  const c = fresh(t); c.start(); writeFileSync(join(c.dir, 'node_modules/swytchcode/package.json'), '{"version":"1.0.0"}'); assert.match(c.start().out, /Not here yet: swytchcode \d/); assert.equal(c.asked().length, 2);
});
test("when it can't be fetched nothing starts, and it says what to do", { skip }, t => {
  const { code, out, err } = fresh(t).start({ GIVES: 'nothing' }); assert.notEqual(code, 0); assert.ok(!out.includes('started')); assert.match(err, /npm couldn't fetch it\. Are you connected\?/);
});
test("a folder that's only linked to is never emptied, because others use it too", { skip }, t => {
  const c = fresh(t), theirs = join(c.dir, '../theirs'); mkdirSync(theirs); symlinkSync(theirs, join(c.dir, 'node_modules')); const { code, err } = c.start(); assert.notEqual(code, 0); assert.match(err, /is a link to another folder/); assert.deepEqual(c.asked(), []);
});
test('the demo, the attacks and the email fetch it the same way', () => {
  const { scripts } = JSON.parse(readFileSync(join(ROOT, 'package.json'), 'utf8')); for (const name of ['start', 'demo', 'attacks', 'alerts']) assert.equal(scripts[`pre${name}`], 'node ready.mjs', name); assert.equal(scripts.start, 'node dev.mjs');
});
test('with nobody signed in to Swytchcode `npm start` goes by its tester, as it does with --offline, and says that it does', t => {
  const home = mkdtempSync(join(tmpdir(), 'nobody-')); t.after(() => rmSync(home, { recursive: true, force: true })); const { SWYTCHCODE_TOKEN, ...none } = QUIET;
  assert.equal(signedOut({ ...none, HOME: home, USERPROFILE: home }), true, 'by the words of the real program'); assert.equal(signedOut({ ...none, HOME: home, SWYTCHCODE_TOKEN: 'swy_key_made-up' }), false, 'with a key it is asked');
  const no = () => assert.fail('nobody looks'); assert.deepEqual(how(['--offline', '--lan'], no), { lan: true, away: false, offline: true, simulator: false, plain: false, led: false, alone: false }); assert.deepEqual([how([], () => true), how([], () => false)].map(h => [h.offline, h.alone]), [[true, true], [false, false]]);
  assert.match(readFileSync(join(ROOT, 'dev.mjs'), 'utf8'), /alone \? "nobody is signed in to Swytchcode here, so its own tester judges every call, by the same rules"/);
});
