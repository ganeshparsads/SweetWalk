// Gets this repository ready to be opened to everybody. It opens nothing: it never pushes, and it asks GitHub nothing.
//   npm run public -- FOLDER            a fresh repository in a new folder, with the files of the version you're on in one commit that names nobody, and then a look through all of it
//   npm run public -- --look FOLDER     only the look, at a repository that's there already
//   npm run public -- --history         what the history here holds: which kinds of private things, and in how many commits. It says none of them. Behind it you can name branches, such as --remotes=origin
// It ends with 1 when there's something in it that nobody outside may read. What counts as that is in private.mjs.
import { execFileSync, spawn, spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, statSync } from 'node:fs';
import { homedir } from 'node:os';
import { join, resolve, sep } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { found, say, through, within } from './private.mjs';

const ROOT = fileURLToPath(new URL('..', import.meta.url)), WHO = { name: 'Sweet Walk', email: 'hello@sweetwalk.app' }, HEAVY = 50_000_000;
/** Git without anybody's own settings: no name, no signature, no hooks and no template, and the clock in UTC, so the hour doesn't say where somebody lives. */
const CLEAN = { PATH: process.env.PATH, HOME: '/nowhere', TZ: 'UTC', GIT_CONFIG_GLOBAL: '/dev/null', GIT_CONFIG_NOSYSTEM: '1', GIT_TERMINAL_PROMPT: '0', GIT_AUTHOR_NAME: WHO.name, GIT_AUTHOR_EMAIL: WHO.email, GIT_COMMITTER_NAME: WHO.name, GIT_COMMITTER_EMAIL: WHO.email };
const git = (at, ...args) => execFileSync('git', ['-C', at, '-c', 'core.hooksPath=/dev/null', ...args], { env: CLEAN, maxBuffer: 1e9, stdio: ['ignore', 'pipe', 'pipe'] }).toString(), lines = text => text.split('\n').filter(Boolean), one = (at, ...args) => git(at, ...args).trim();
const many = (n, thing) => `${n.toLocaleString('en-US')} ${thing}${n === 1 ? '' : 's'}`;

/** Everything that would be open with this repository and shouldn't be, in words. Empty means nothing was found. `like` is the version its files have to be. */
export function look(at, { like } = {}) {
  const wrong = [], commits = lines(git(at, 'log', '--all', '--format=%H')), files = git(at, 'ls-tree', '-r', '-z', '--name-only', 'HEAD').split('\0').filter(Boolean);
  if (commits.length !== 1) wrong.push(`It has ${many(commits.length, 'commit')}, and one is enough`);
  for (const id of commits) {
    const [author, writer, words] = git(at, 'log', '-1', '--format=%an <%ae> %ai%x00%cn <%ce> %ci%x00%B', id).split('\0'), ours = `${WHO.name} <${WHO.email}> `; for (const [what, is] of [['author', author], ['committer', writer]]) if (!is.startsWith(ours)) wrong.push(`Commit ${id.slice(0, 8)} names its ${what}`); else if (!is.endsWith(' +0000')) wrong.push(`Commit ${id.slice(0, 8)} says in which time zone it was made`);
    for (const { what } of found(words)) wrong.push(`What commit ${id.slice(0, 8)} says has ${what} in it`);
  }
  if (lines(git(at, 'remote')).length) wrong.push('It knows another repository already'); const refs = lines(git(at, 'for-each-ref', '--format=%(refname)')); if (refs.join() !== 'refs/heads/main') wrong.push(`It has more than the branch main: ${refs.join(', ')}`);
  if (/dangling|unreachable|missing|error/.test(git(at, 'fsck', '--full', '--unreachable', '--no-reflogs'))) wrong.push('Something lies in it that no commit has');
  if (like && one(at, 'rev-parse', 'HEAD^{tree}') !== like) wrong.push("Its files aren't those of the version it was made from");
  if (lines(git(at, 'status', '--porcelain')).length) wrong.push('Something lies beside it that was never committed');
  for (const f of files) if (statSync(join(at, f)).size > HEAVY) wrong.push(`${f} is larger than GitHub likes`);
  wrong.push(...new Set(through(at, files).map(say))); return { wrong, commits: commits.length, files: files.length };
}

/** The files of a version in a new repository. Nothing else comes along: not the history, not who wrote it, not what isn't committed. */
export function fresh(to, { from = ROOT, version = 'HEAD', now = new Date() } = {}) {
  const at = resolve(to); if (`${at}${sep}`.startsWith(resolve(from) + sep)) throw new Error('Choose a folder outside of this project'); if (existsSync(at) && readdirSync(at).length) throw new Error(`${to} isn't empty. Choose a new folder`);
  const like = one(from, 'rev-parse', `${version}^{tree}`), left = lines(git(from, 'status', '--porcelain')).length; mkdirSync(at, { recursive: true });
  const { status } = spawnSync('tar', ['-x', '-C', at], { input: execFileSync('git', ['-C', from, 'archive', '--format=tar', like], { env: CLEAN, maxBuffer: 1e9 }) }); if (status !== 0) throw new Error("The files couldn't be put there");
  git(at, 'init', '-q', '--template=', '-b', 'main'); git(at, '-c', 'core.autocrlf=false', 'add', '-A', '-f');
  const day = now.toISOString().slice(0, 10), when = `${day}T12:00:00 +0000`; execFileSync('git', ['-C', at, '-c', 'core.hooksPath=/dev/null', 'commit', '-q', '--no-gpg-sign', '-m', `Sweet Walk, as it was on ${day}`], { env: { ...CLEAN, GIT_AUTHOR_DATE: when, GIT_COMMITTER_DATE: when } }); git(at, 'reflog', 'expire', '--expire=now', '--all');
  return { at, left, ...look(at, { like }) };
}

/** Which kinds of private things a history holds: for each the commits that put one in, the files, and whether the newest version still has it. */
export async function history(at = ROOT, revs = ['HEAD']) {
  if (revs.some(r => !/^(?:--(?:all|remotes|branches)(?:=[\w./*-]+)?|[\w./@^~-]+)$/.test(r) || r.startsWith('-') && !r.startsWith('--'))) throw new Error('Those are no names of branches');
  const kinds = new Map(), put = (what, commit, file) => { const k = kinds.get(what) ?? { commits: new Set(), files: new Set(), now: false }; k.commits.add(commit); if (file) k.files.add(file); kinds.set(what, k); return k; };
  const logs = git(at, 'log', ...revs, '--format=%H%x00%an <%ae>%x00%cn <%ce>%x00%B%x00%x01').split('\x01').map(l => l.trim()).filter(Boolean).map(l => l.split('\0'));
  for (const [id, author, writer, words] of logs) { for (const { what } of [author, writer].flatMap(who => found(who))) put(`${what}, in who made it`, id); if ([author, writer].some(who => !who.endsWith(`<${WHO.email}>`))) put('who made it, by name', id); for (const { what } of found(words)) put(`${what}, in what it says`, id); }
  // Which commits brought which version of which file. A merge counts only for what neither side had.
  const brought = new Map(); let id; for (const line of lines(git(at, '-c', 'core.quotepath=false', 'log', ...revs, '--format=%H', '--raw', '-c', '--no-abbrev', '--no-renames'))) {
    if (/^[\da-f]{40}$/.test(line)) { id = line; continue; } const [, names, file] = /^:+(.*?)\t(.*)$/.exec(line) ?? [], blob = names?.split(' ').filter(w => /^[\da-f]{40}$/.test(w)).at(-1); if (!blob || /^0+$/.test(blob)) continue; const b = brought.get(blob) ?? { file, commits: new Set() }; b.commits.add(id); brought.set(blob, b);
  }
  const newest = new Set(lines(git(at, 'ls-tree', '-r', '--format=%(objectname)', 'HEAD')));
  await each(at, [...brought.keys()], (blob, bytes) => { const { file, commits } = brought.get(blob); for (const what of new Set(within(file, bytes).map(f => f.what))) for (const c of commits) { const k = put(`${what}, in a file`, c, file); k.now ||= newest.has(blob); } });
  return { commits: logs.length, versions: brought.size, kinds: [...kinds].map(([what, k]) => ({ what, commits: k.commits.size, files: k.files.size, now: k.now })).sort((a, b) => b.commits - a.commits) };
}
/** Hands over what's in each of these, one after another, so that no history is too long for it. */
function each(at, ids, work) {
  return new Promise((ok, no) => {
    const p = spawn('git', ['-C', at, 'cat-file', '--batch'], { env: CLEAN, stdio: ['pipe', 'pipe', 'ignore'] }); let parts = [], have = 0, need = 0, head = null;
    p.stdout.on('data', d => {
      parts.push(d); have += d.length; if (have < need) return; let all = Buffer.concat(parts), from = 0;
      for (;;) { if (!head) { const end = all.indexOf(10, from); if (end < 0) { need = 0; break; } const [id, , size] = all.subarray(from, end).toString().split(' '); head = { id, size: Number(size) }; from = end + 1; } if (all.length - from < head.size + 1) { need = head.size + 1; break; } work(head.id, all.subarray(from, from + head.size)); from += head.size + 1; head = null; need = 0; }
      all = all.subarray(from); parts = [all]; have = all.length;
    });
    p.on('error', no).on('close', code => code === 0 && !head ? ok() : no(new Error("Git didn't hand over everything"))); p.stdin.on('error', () => {}).end(ids.map(id => `${id}\n`).join(''));
  });
}

export async function main(args, tell = console.log) {
  const report = ({ wrong, commits, files }, name) => { tell(`${name}: ${many(files, 'file')} in ${many(commits, 'commit')}.`); for (const w of wrong) tell(`✖ ${w}`); tell(wrong.length ? `Don't open it yet: ${many(wrong.length, 'thing')} to put right.` : '✔ Nobody is named in it, and there is no key, no address and no folder of ours.'); return wrong.length ? 1 : 0; };
  if (args[0] === '--history') {
    const { commits, versions, kinds } = await history(ROOT, args.length > 1 ? args.slice(1) : ['HEAD']); tell(`${many(commits, 'commit')}, with ${many(versions, 'version')} of files. What each kind is about isn't shown.\n`);
    for (const k of kinds) tell(`${k.commits.toLocaleString('en-US').padStart(6)} commits  ${k.what}${k.files ? `: ${many(k.files, 'file')}${k.now ? ', and one is still there today' : ', none of them today'}` : ''}`); tell(`\n${kinds.length ? 'Whoever opens this repository opens all of that too, and every branch and pull request with it. A fresh one has none of it: npm run public -- FOLDER' : 'Nothing private was found in it.'}`); return kinds.length ? 1 : 0;
  }
  if (args[0] === '--look' && args.length === 2) return report(look(resolve(args[1])), args[1]);
  if (args.length !== 1 || args[0].startsWith('-')) { tell('npm run public -- FOLDER          a fresh repository in a new folder, and a look through it\nnpm run public -- --look FOLDER   only the look\nnpm run public -- --history       what the history here holds'); return 2; }
  const made = fresh(args[0].replace(/^~(?=\/)/, homedir())); if (made.left) tell(`${many(made.left, 'file')} here ${made.left === 1 ? "isn't" : "aren't"} committed, so ${made.left === 1 ? "it didn't" : "they didn't"} come along.`); const code = report(made, made.at); tell('Nothing was sent anywhere.'); return code;
}
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) process.exitCode = await main(process.argv.slice(2)).catch(e => { console.error(e.message); return 2; });
