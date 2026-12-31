// The only door to the outside: every action the runner takes is a `swy exec` call.
import { spawn } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

export const ROOT = fileURLToPath(new URL('..', import.meta.url));
// The program itself where npm put it, because its wrapper adds up to a second to every call.
const program = `${ROOT}node_modules/swytchcode-cli-${process.platform}-${process.arch}/bin/swytchcode`;
export const BIN = existsSync(program) ? program : `${ROOT}node_modules/.bin/swy`;
/** It's told nothing it doesn't need: no statistics, and not the key the phones have. */
const { RUNNER_KEY, ...ours } = process.env;
export const QUIET = { ...ours, SWYTCHCODE_NO_TELEMETRY: '1' };
/** With anything else as its key, Swytchcode still answers, and counts for nobody. */
export const isKey = token => /^swy_key_[\w-]+$/.test(token ?? '');
const LONGEST = 30_000, R7 = 'r7-known-actions';

/** Swytchcode itself isn't working, which is never the same as a rule saying no. `unsure` means the request may have arrived. */
export class Trouble extends Error {
  constructor(message, unsure = false) { super(`Swytchcode could not run this: ${message}`); this.unsure = unsure; }
}
const load = (cwd, file) => JSON.parse(readFileSync(`${cwd}/.swytchcode/${file}`, 'utf8'));
const stopped = rules => ({ ok: false, blockedBy: rules[0].id, reason: rules[0].why, rules });

/** Asks Swytchcode to do one thing. Answers with what came back, or with every rule that stopped it. */
export async function act(tool, body, { cwd = ROOT, ask = exec } = {}) {
  let rules, tools;
  try { rules = load(cwd, 'integrations/policies.json'); ({ tools } = load(cwd, 'tooling.json')); } catch { throw new Trouble('its rules are missing'); }
  // Without a rules file, or with an empty one, Swytchcode allows everything. So that has to stop here.
  if (rules.version !== 2 || rules.defaults?.on_no_match !== 'deny' || !rules.policies?.length) throw new Trouble('its rules would let anything through');
  const known = Object.hasOwn(tools, tool), wrong = known && misfit(tools[tool].inputs[0].body.schema, body);
  if (wrong) return stopped([{ id: R7, why: wrong }]);
  // Asked for a public action it doesn't know, Swytchcode 2.28.5 first adds it to the project, and only then asks the rules. So somebody else's never gets that far.
  if (!known && !/^detour\./.test(tool)) return stopped([{ id: R7, why: NOT_OURS }]);
  const { code, out, err } = await ask(tool, body, cwd);
  return read(code, out, err, known);
}

const FITS = { string: v => typeof v === 'string', integer: Number.isSafeInteger, boolean: v => typeof v === 'boolean', '[]STRING': v => Array.isArray(v) && v.every(FITS.string) };
/** Swytchcode 2.28.5 doesn't check the fields of a provider written by hand, so a note slipped in beside an order would go along with it. */
export function misfit({ properties, required }, body) {
  if (Object.keys(body).some(k => !Object.hasOwn(properties, k))) return 'Nothing extra goes along with it';
  if (required.some(k => body[k] === undefined) || Object.entries(body).some(([k, v]) => v !== undefined && !FITS[properties[k].type]?.(v))) return "That isn't how to ask for it";
  return null;
}

/** The call goes in on stdin, so nothing in it can become an option. `params` and `tenant` are for the owner's mail (email.mjs), and the helper's twelve actions have neither. */
export function exec(tool, body, cwd, { params, tenant } = {}) {
  return new Promise((resolve, reject) => {
    const child = spawn(BIN, ['exec', '--json', ...(tenant ? ['--tenant', tenant] : [])], { cwd, env: QUIET, timeout: LONGEST, killSignal: 'SIGKILL' });
    let out = '', err = '';
    child.stdout.on('data', d => { out += d; });
    child.stderr.on('data', d => { err += d; });
    child.on('error', e => reject(new Trouble(e.code === 'ENOENT' ? 'it is not installed' : e.message)));
    child.on('close', code => code === null ? reject(new Trouble('it took too long', true)) : resolve({ code, out, err }));
    child.stdin.on('error', () => {});   // it can say no before it has read everything
    child.stdin.end(JSON.stringify({ tool, args: { ...(params && { params }), body } }));
  });
}

export function read(code, out, err, known = true) {
  if (code === 0) {
    const reply = JSON.parse(out), ok = reply.status_code >= 200 && reply.status_code < 300;
    return { ok, blockedBy: null, rules: [], data: reply.data, reason: ok ? null : (reply.data?.reasons ?? ['They said no']).join('. ') };
  }
  const errors = err.split('\n').filter(l => l.startsWith('{"error"')).map(l => JSON.parse(l));
  if (code === 6) {
    const rules = errors.map(e => rule(e.error)).filter(Boolean);
    if (rules.length) return stopped(rules);
  }
  if (!known && (code === 2 || errors[0]?.category === 'validation')) return stopped([{ id: R7, why: NOT_OURS }]);
  throw new Trouble(errors[0]?.error ?? (err.trim() || `it stopped with ${code}`), code === 4);
}
const NOT_OURS = 'Not something the runner does';
function rule(message) {
  const [, id, why] = /^blocked by policy "([^"]+)": (.*)$/s.exec(message) ?? [];
  if (id) return id === 'on_no_match' ? { id: R7, why: NOT_OURS } : { id, why };
  const unsure = /^policy "([^"]+)": /.exec(message);   // it couldn't decide, and then it says no
  return unsure && { id: unsure[1], why: "The rules couldn't tell, so no" };
}
