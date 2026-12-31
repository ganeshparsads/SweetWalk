// The way to an open repository (public.mjs), with small ones made for it. Nothing leaves this computer.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { fresh, history, look, main } from './public.mjs';

const who = ['maria.lopez', 'gmail.com'].join('@'), server = 'walk-7x2q' + '.onrender.com', key = 'swy_key_' + '0a1b2c3d'.repeat(4);
/** A repository of somebody's, with a past that nobody outside may read. */
function theirs(t) {
  const dir = mkdtempSync(join(tmpdir(), 'public-')), at = join(dir, 'theirs'); t.after(() => rmSync(dir, { recursive: true, force: true })); mkdirSync(at);
  const git = (...args) => execFileSync('git', args, { cwd: at, env: { PATH: process.env.PATH, HOME: dir, GIT_CONFIG_NOSYSTEM: '1', TZ: 'America/Los_Angeles', GIT_AUTHOR_NAME: 'Maria Lopez', GIT_AUTHOR_EMAIL: who, GIT_COMMITTER_NAME: 'Maria Lopez', GIT_COMMITTER_EMAIL: who } }).toString();
  const put = (files, says) => { for (const [f, text] of Object.entries(files)) { mkdirSync(join(at, f, '..'), { recursive: true }); writeFileSync(join(at, f), text); } git('add', '-A'); git('-c', 'core.hooksPath=/dev/null', 'commit', '-qm', says); };
  git('init', '-q', '-b', 'work'); put({ 'keys.mjs': `const key = '${key}';\n` }, 'Start'); put({ 'keys.mjs': "const key = process.env.KEY;\n", 'README.md': `It runs at https://${server}\n`, '.gitignore': 'left\n' }, `Look at ${server}`); put({ 'README.md': 'It runs anywhere.\n', 'run.mjs': "console.log('Hello')\n" }, 'Tidy up'); writeFileSync(join(at, 'left'), key);
  return { dir, at, git, put };
}

test("a fresh repository has the same files in one commit, and nothing of who made them, when, or how", t => {
  const { dir, at, git } = theirs(t), to = join(dir, 'open'), made = fresh(to, { from: at, now: new Date('2026-12-31T04:00:00Z') });
  assert.deepEqual(made, { at: to, left: 0, wrong: [], commits: 1, files: 4 }); const git2 = (...args) => execFileSync('git', args, { cwd: to }).toString().trim();
  assert.equal(git2('log', '--all', '--format=%an|%ae|%cn|%ce|%ai|%ci|%s'), 'Sweet Walk|hello@sweetwalk.app|Sweet Walk|hello@sweetwalk.app|2026-12-31 12:00:00 +0000|2026-12-31 12:00:00 +0000|Sweet Walk, as it was on 2026-12-31'); assert.equal(git2('rev-parse', 'HEAD^{tree}'), git('rev-parse', 'HEAD^{tree}').trim());
  assert.deepEqual([git2('remote'), git2('for-each-ref', '--format=%(refname)'), git2('status', '--porcelain')], ['', 'refs/heads/main', '']); assert.ok(!existsSync(join(to, 'left')), "what git doesn't keep stays behind"); assert.ok(!existsSync(join(to, '.git/hooks')) && !existsSync(join(to, '.git/logs/refs/heads/main')) || !readFileSync(join(to, '.git/logs/refs/heads/main'), 'utf8').includes('Lopez'));
  const all = dir => readdirSync(dir, { recursive: true, withFileTypes: true }).filter(e => e.isFile()).map(e => readFileSync(join(e.parentPath, e.name), 'latin1')).join('\n'); for (const secret of [who, 'Lopez', key, server, at]) assert.ok(!all(to).includes(secret), 'nowhere in the folder, not even in what git writes for itself');
});
test('it keeps out of this project and out of a folder that has something in it, and says what was left behind', t => {
  const { dir, at } = theirs(t); assert.throws(() => fresh(join(at, 'open'), { from: at }), /outside of this project/); mkdirSync(join(dir, 'full')); writeFileSync(join(dir, 'full/mine'), 'mine'); assert.throws(() => fresh(join(dir, 'full'), { from: at }), /isn't empty/); assert.equal(readFileSync(join(dir, 'full/mine'), 'utf8'), 'mine');
  writeFileSync(join(at, 'later.mjs'), '// not yet\n'); const { left, files } = fresh(join(dir, 'open'), { from: at }); assert.deepEqual([left, files], [1, 4]);
});
test('the look says it when something private is in a file, in who made it, in what it says, or lies beside it', t => {
  const { dir, at } = theirs(t), to = join(dir, 'open'); fresh(to, { from: at }); const git = (env, ...args) => execFileSync('git', args, { cwd: to, env: { PATH: process.env.PATH, HOME: dir, GIT_CONFIG_NOSYSTEM: '1', ...env } });
  const maria = { GIT_AUTHOR_NAME: 'Maria', GIT_AUTHOR_EMAIL: who, GIT_COMMITTER_NAME: 'Sweet Walk', GIT_COMMITTER_EMAIL: 'hello@sweetwalk.app', GIT_COMMITTER_DATE: '2026-12-31T04:00:00 -0800' };
  writeFileSync(join(to, 'run.mjs'), `// ${key}\n`); git(maria, 'commit', '-qam', `Runs at ${server}`); git({}, 'branch', 'more'); git({}, 'remote', 'add', 'origin', 'https://github.com/jo/walks'); writeFileSync(join(to, 'new'), 'x'); const { wrong } = look(to), all = wrong.join('\n');
  for (const says of [/It has 2 commits/, /names its author/, /says in which time zone/, /What commit [\da-f]{8} says has a server's address in it/, /knows another repository already/, /more than the branch main/, /lies beside it/, /^run\.mjs:1 has a key in it$/m]) assert.match(all, says); for (const secret of [who, 'Maria', key, server]) assert.ok(!all.includes(secret), 'and it repeats none of it');
  fresh(join(dir, 'other'), { from: at }); assert.deepEqual(look(join(dir, 'other'), { like: 'another' }).wrong, ["Its files aren't those of the version it was made from"]);
  writeFileSync(join(dir, 'other/left'), key); assert.deepEqual(look(join(dir, 'other')).wrong, [], "what git ignores is never pushed, so whoever tried it out there can still look");
});
test('the list of what a history holds counts the kinds, says whether they are still there, and names none', async t => {
  const { at } = theirs(t), { commits, versions, kinds } = await history(at), of = what => kinds.find(k => k.what === what); assert.deepEqual([commits, versions], [3, 6]);
  assert.deepEqual(of('who made it, by name'), { what: 'who made it, by name', commits: 3, files: 0, now: false }); assert.equal(of('a mail address, in who made it').commits, 3); assert.deepEqual(of('a key, in a file'), { what: 'a key, in a file', commits: 1, files: 1, now: false }); assert.deepEqual(of("a server's address, in a file"), { what: "a server's address, in a file", commits: 1, files: 1, now: false }); assert.equal(of("a server's address, in what it says").commits, 1);
  for (const secret of [who, 'Lopez', key, server]) assert.ok(!JSON.stringify(kinds).includes(secret)); await assert.rejects(history(at, ['--output=x']), /no names of branches/);
});
test('it says how it is used, and it has no way to send anything', async () => {
  const said = []; assert.equal(await main([], line => said.push(line)), 2); assert.match(said.join(), /npm run public -- FOLDER .*npm run public -- --look FOLDER .*npm run public -- --history/s); assert.equal(await main(['--else'], () => {}), 2);
  assert.doesNotMatch(readFileSync(new URL('public.mjs', import.meta.url), 'utf8'), /'(?:push|remote add|fetch|clone|gh)'|fetch\(|https?:/);
});
