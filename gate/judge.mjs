// What the rules would say about a call, without making it. Swytchcode's own tester decides: it gets the shipped rules, the call as an example, and everything that came before it.
// It runs on this computer. Nothing is sent anywhere, nothing is counted, and nothing changes. The tests judge every call with it, and so does a trick before anything else happens (agent/tricks.mjs).
import { spawn } from 'node:child_process';
import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { BIN, QUIET, ROOT } from './swy.mjs';

export const swy = (cwd, args, input = '') => new Promise((ok, fail) => {
  const child = spawn(BIN, args, { cwd, env: QUIET }); let out = '', err = '';
  child.stdout.on('data', d => { out += d; }); child.stderr.on('data', d => { err += d; });
  child.on('error', fail).on('close', code => ok({ code, out, err })); child.stdin.on('error', () => {}).end(input);
});
const no = (message, category = 'policy_error') => JSON.stringify({ error: message, category });
/** What the tester said is beside it for a test that wants to know. The error itself says nothing about anybody. */
const lost = said => Object.assign(new Error("The rules can't be judged"), { said });
/** What came before, the way an example has it: how long ago each of them was, and not when. */
export const aged = (calls, now) => calls.map(({ at, ...call }) => ({ ...call, ago: `${Math.max(1, Math.round((now - at) / 1000))}s` }));

/** `from` is the project whose rules count, and `dir` a folder the tester can have to itself. `close` takes that away, with the last example in it. */
export function createJudge(from = ROOT, dir = mkdtempSync(join(tmpdir(), 'detour-judge-'))) {
  const at = name => join(dir, '.swytchcode', name), file = at('integrations/policies.json'), theirs = name => join(from, '.swytchcode', name);
  // Without a workspace, so there's nowhere for anything to be counted.
  cpSync(theirs('integrations'), at('integrations'), { recursive: true }); const { workspace, ...tooling } = JSON.parse(readFileSync(theirs('tooling.json'), 'utf8')); writeFileSync(at('tooling.json'), JSON.stringify(tooling));
  const rules = JSON.parse(readFileSync(file, 'utf8')); for (const r of rules.policies) delete r.tests;
  const blocked = ids => ids.split(', ').map(id => no(`blocked by policy "${id}": ${rules.policies.find(r => r.id === id)?.action.message ?? 'no ALLOW policy in policies.json matches this call'}`)).join('\n');
  let turn = Promise.resolve();
  /** One example at a time, because there's one file to write it in. */
  const tester = example => { const mine = turn.then(async () => { rules.policies[0].tests = [example]; writeFileSync(file, JSON.stringify(rules)); const { code, out, err } = await swy(dir, ['policy', 'validate']); return { code, said: out + err }; }); turn = mine.catch(() => {}); return mine; };
  return {
    /** What `swy exec` would answer: every rule that says no, in the words it has for that, or nothing. */
    async ask(tool, args, before = []) {
      if (!Object.hasOwn(tooling.tools, tool)) return { code: 2, out: '', err: no(`tool "${tool}" not found`, 'not_found') };
      const { code, said } = await tester({ tool, before, args, expect: 'allow' }), stoppedBy = /expected allow, got block by (.+)/.exec(said)?.[1], unsure = /exec would fail it closed\): (.+)/.exec(said)?.[1];
      if (stoppedBy) return { code: 6, out: '', err: blocked(stoppedBy) };
      if (unsure) return { code: 6, out: '', err: no(unsure) };
      if (code !== 0) throw lost(said); return { code: 0, out: '', err: '' };
    },
    /** What's left of an answer after the rules about answers. Told to expect something else, the tester says what would be seen. If nothing gets hidden, it says it's allowed as it is. A rule can keep all of it back, and then what `ask` would have answered comes as an error's `verdict`. */
    async seen(tool, args, before, status, data) {
      if (!rules.policies.some(r => r.stage === 'response' && r.target.includes(tool))) return data;
      const { said } = await tester({ tool, before, args: { ...args, $status_code: status, $response: data }, expect: 'redact', response: 'something else' }), seen = /the agent would see (.*), not "something else"/.exec(said)?.[1];
      const keptBack = /expected redact, got block by (.+)/.exec(said)?.[1]; if (keptBack) throw Object.assign(new Error('A rule kept the answer back'), { verdict: { code: 6, out: '', err: blocked(keptBack) } });
      if (seen) return JSON.parse(seen); if (!said.includes('expected redact, got allow')) throw lost(said); return data;
    },
    close: () => rmSync(dir, { recursive: true, force: true }),
  };
}
