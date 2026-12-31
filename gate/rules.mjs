// Puts our rules into a Swytchcode account, in a workspace of their own, so that a server with a key from that account goes by them.
// Somebody has to be signed in to the account for that, on their own computer: with a key, rules can only be read.
//   npx swy login                  once, with the account the server's key is from
//   npm run rules                  makes the workspace sweet-walk-render and puts the rules there
//   npm run rules -- --again       after a change to the rules, or when the workspace was there before
//   npm run rules -- --workspace NAME      another one
//   npm run rules -- --check       only looks whether the workspace has our rules. That takes nothing but the key, in SWYTCHCODE_TOKEN.
// A workspace has the rules it was last sent and no others. So one that's there already is left alone until you say --again: it may be another server's.
import { spawnSync } from 'node:child_process';
import { cpSync, existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { BIN, QUIET, ROOT, isKey } from './swy.mjs';

export const NAME = 'sweet-walk-render', FILE = '.swytchcode/integrations/policies.json', LINK = '.swytchcode/workspace.json';
/** How `--check` ends when nobody could say, and not with a no. */
export const UNSURE = 2;
/** As somebody who's signed in. A key in the surroundings would win over that, and could only read. */
const { SWYTCHCODE_TOKEN, ...signedIn } = QUIET; export { signedIn };
const swy = (args, cwd, env = signedIn) => { const r = spawnSync(BIN, args, { cwd, env, encoding: 'utf8', timeout: 60_000 }); return { code: r.status, text: `${r.stdout ?? ''}${r.stderr ?? ''}${r.error ? r.error.message : ''}` }; };
/** The same rules in the same order. In what order the parts of one rule are written down means nothing. */
const sorted = v => Array.isArray(v) ? v.map(sorted) : v && typeof v === 'object' ? Object.fromEntries(Object.keys(v).sort().map(k => [k, sorted(v[k])])) : v, plain = v => JSON.stringify(sorted(v)) ?? '';
const same = (a, b) => plain(JSON.parse(a)) === plain(JSON.parse(b));
/** Works in a copy, so nothing in the project changes and nobody commits which workspace somebody used. */
function inCopy(root, work) {
  const at = mkdtempSync(join(tmpdir(), 'sweet-walk-rules-'));
  try { cpSync(join(root, '.swytchcode'), join(at, '.swytchcode'), { recursive: true, filter: f => basename(f) !== 'workspace.json' }); return work(at, readFileSync(join(root, FILE), 'utf8'), () => readFileSync(join(at, FILE), 'utf8')); } finally { rmSync(at, { recursive: true, force: true }); }
}

/** Answers with what happened, in one line. `ok` only when Swytchcode itself said that the workspace has these rules now. */
export function putRules({ name = NAME, again = false, run = swy, root = ROOT, say = () => {} } = {}) {
  const no = why => ({ ok: false, why });
  if (!/^[a-z0-9][a-z0-9-]{1,39}$/.test(name)) return no('A workspace is named with small letters, digits and dashes.');
  const who = run(['whoami'], root).text;
  if (!/^auth:\s+user session$/m.test(who) || !/^session:\s+valid/m.test(who)) return no('Nobody is signed in to Swytchcode here. Run `npx swy login` with the account the server\'s key is from, and then this again.');
  say(`Signed in as ${/^email:\s+(\S+)/m.exec(who)?.[1] ?? 'somebody without an address'}.`);
  if (run(['policy', 'validate'], root).code !== 0) return no('The rules in this copy of the project aren\'t valid. `npx swy policy validate` says why.');
  const list = run(['workspace'], root); if (list.code !== 0) return no('Swytchcode didn\'t say which workspaces there are.');
  const there = list.text.split('\n').some(l => l.trim().split(/\s+/)[0] === name && /[0-9a-f]{8}-[0-9a-f]{4}-/.test(l));
  if (there && !again) return no(`There's a workspace "${name}" already, and its rules would be replaced. If they're ours, add --again.`);
  return inCopy(root, (at, ours, back) => {
    const used = run(['workspace', 'use', name, ...there ? [] : ['--create']], at); if (used.code !== 0) return no(`The workspace "${name}" couldn't be used.`);
    // It ends with an error about our provider, which isn't in Swytchcode's catalog. What counts is what it says about the rules.
    const said = /^\s*Policies:.*$/m.exec(run(['sync'], at).text)?.[0].trim();
    if (!said || !/Policies: (Saved|.*(unchanged|up to date|no change|nothing))/i.test(said)) return no(`Swytchcode didn't say that it has the rules${said ? `, but: ${said}` : ''}.`);
    if (!same(ours, back())) return no('The workspace gave back other rules than the ones it was sent.');
    return { ok: true, name, rules: JSON.parse(ours).policies.length, said };
  });
}

/** What Swytchcode 2.28.5 says when it has put the workspace's rules in the place of ours, or found that they're the same. With a key it can do nothing else. */
export const READ = ['Policies: up to date', "Policies: wrote the workspace's saved policies", "so policies.json was set back to the workspace's saved policies"];
/** And what it says when there's no such workspace, and when that one has no rules. In both cases it would go by whatever is on the disk, without a word. */
export const NONE = { workspace: 'no workspace named', rules: ["the server doesn't provide signed policies (HTTP 404)", 'this workspace had no saved policies'] };
/** Whether the workspace of a key goes by our rules. What every call is held against is what the workspace was last sent, and not the file beside us, so with somebody else's rules in there nothing would look wrong. `unsure` is when Swytchcode didn't answer: that says nothing about the rules.
 *  Without a key it doesn't look, because for somebody who's signed in the same command sends our rules there. */
export function sameRules({ name = NAME, key = SWYTCHCODE_TOKEN, run = (args, cwd) => swy(args, cwd, QUIET), root = ROOT } = {}) {
  const no = (why, unsure = false) => ({ ok: false, unsure, why }), put = 'Put them there with `npm run rules`'; if (!isKey(key)) return no('SWYTCHCODE_TOKEN has no key of Swytchcode\'s in it. Those start with swy_key_.');
  return inCopy(root, (at, ours, back) => {
    const used = run(['workspace', 'use', name], at).text, linked = existsSync(join(at, LINK)), { code, text } = linked ? run(['sync'], at) : { text: used };
    if (used.includes(NONE.workspace)) return no(`Swytchcode knows no workspace "${name}" for this key. ${put}, and make a key for that workspace.`);
    if (/(?:returned status|HTTP) 40[13]\b/.test(text)) return no(`Swytchcode doesn't take the key${linked ? ` for the workspace "${name}"` : ''}.`);
    if (NONE.rules.some(words => text.includes(words))) return no(`The workspace "${name}" has no rules yet. ${put}.`);
    if (!linked || code === null || /could not sync the workspace's policies/.test(text)) return no("Swytchcode didn't say which rules the workspace has.", true);
    if (!READ.some(words => text.includes(words))) return no("Swytchcode said something about the workspace's rules that we don't know.");
    const [mine, theirs] = [ours, back()].map(t => JSON.parse(t)), by = all => new Map(all.policies.map(p => [p.id, plain(p)])), [a, b] = [by(mine), by(theirs)], other = [...new Set([...a.keys(), ...b.keys()])].filter(id => a.get(id) !== b.get(id));
    return same(ours, back()) ? { ok: true, name, rules: mine.policies.length } : no(`The workspace "${name}" goes by other rules than this version has${other.length ? `: ${other.slice(0, 5).join(', ')}${other.length > 5 ? ` and ${other.length - 5} more` : ''}` : ''}. Send it these with \`npm run rules -- --again\`.`);
  });
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const given = process.argv.slice(2), i = given.indexOf('--workspace'), name = i < 0 ? NAME : given[i + 1] ?? '', look = given.includes('--check'), r = look ? sameRules({ name }) : putRules({ again: given.includes('--again'), name, say: console.log });
  console.log(!r.ok ? r.why : look ? `The workspace "${r.name}" goes by the ${r.rules} rules this version has.` : `The workspace "${r.name}" has the ${r.rules} rules now. ${r.said}`); process.exitCode = r.ok ? 0 : r.unsure ? UNSURE : 1;
}
