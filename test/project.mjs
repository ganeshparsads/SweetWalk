// A throwaway copy of the real Swytchcode project. Only the port changes, plus any rule a test breaks on purpose.
import { randomUUID } from 'node:crypto';
import { cpSync, mkdtempSync, readFileSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { setTimeout as wait } from 'node:timers/promises';
import { aged, createJudge, swy } from '../gate/judge.mjs';
import { ROOT, act, exec } from '../gate/swy.mjs';

export { swy };

const NOTHING = { field: '$tool', operator: '==', value: 'matches.nothing' }, ANYTHING = { field: '$tool', operator: 'exists' };

/** The same rules, with those that count thousands of calls taken down to a hundredth, and their examples just as far from the edge as before. Swytchcode's tester holds every call against all that came before it, so five thousand take it several seconds, and fifty no time. What a rule is made of can be tried out on these. Whether the numbers themselves are right is only said by the real ones (rules.test.mjs). */
export const few = rules => ({ ...rules, policies: rules.policies.map(p => {
  const { operator, max } = p.when, less = max - max / 100; if (operator !== 'rate' || max < 1000) return p;
  return { ...p, when: { ...p.when, max: max / 100 }, tests: p.tests.map(t => ({ ...t, before: t.before.map(b => ({ ...b, times: b.times - less })) })) };
}) });

/** `port` is where the market is, or something that says so, when it can move. `off` takes a whole rule, such as "r3", or one part of it, such as "r3-week-cap". `more` installs actions the runner shouldn't have. */
export function project({ port = 1, off = [], broken = [], more = {}, now = Date.now, heard = [], came = [] } = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'detour-')), file = name => join(dir, '.swytchcode', name);
  cpSync(join(ROOT, '.swytchcode'), join(dir, '.swytchcode'), { recursive: true });
  const edit = (name, change) => { const json = JSON.parse(readFileSync(file(name), 'utf8')); change(json); writeFileSync(file(name), JSON.stringify(json)); };
  edit('integrations/manifest.json', m => { m['detour.detour'].sandbox_endpoint = m['detour.detour'].production_endpoint = `http://localhost:${typeof port === 'function' ? port() : port}`; });
  edit('integrations/policies.json', p => {
    const rules = id => { const found = p.policies.filter(r => r.id === id || r.id.startsWith(`${id}-`)); if (!found.length) throw new Error(`No rule called ${id}`); return found; };
    // An allowlist that's off allows everything. Every other rule that's off stops nothing.
    for (const r of off.flatMap(rules)) r.when = r.action.type === 'ALLOW' ? ANYTHING : NOTHING;
    for (const r of broken.flatMap(rules)) r.when = NOTHING;
  });
  // A copy never counts in the workspace the real one has.
  edit('tooling.json', t => { delete t.workspace; for (const [tool, { fields }] of Object.entries(more)) t.tools[tool] = { ...t.tools['detour.weather.check'], inputs: [{ body: { schema: { properties: Object.fromEntries(fields.map(f => [f, { type: 'string' }])), required: [] } } }] }; });
  const paths = { ...Object.fromEntries([...readFileSync(file('integrations/detour/detour/0.1.0/wrekenfile.yaml'), 'utf8').matchAll(/^ {2}(detour\.[\w.]+):\n[\s\S]*?ENDPOINT: (\S+)/gm)].map(([, tool, path]) => [tool, path])), ...Object.fromEntries(Object.entries(more).map(([tool, { path }]) => [tool, path])) };
  /** Everything asked and answered goes into `heard`, in the order it was asked, with what the market really sent meanwhile, from `came`. heard.mjs says what of it may be kept. */
  const listening = ask => async (tool, body, cwd) => { const call = { tool, body: structuredClone(body), at: now() }, from = came.length; heard.push(call); return Object.assign(call, await ask(tool, body, cwd), { came: came.slice(from).filter(c => c.path === paths[tool]) }); };
  return {
    dir, gate: (tool, body) => act(tool, body, { cwd: dir, ask: listening(exec) }),
    /** The same gate and the same rules, for a computer where nobody has signed in to Swytchcode. */
    offline: (ask => (tool, body) => act(tool, body, { cwd: dir, ask }))(listening(judge({ dir, port, paths, now }))),
    remove: () => rmSync(dir, { recursive: true, force: true }),
  };
}

/** What `swy exec` would answer. Swytchcode's own tester decides, given the call and everything sent before it (gate/judge.mjs), and what it allows is sent from here, the way the manifest says. */
function judge({ dir, port, paths, now }) {
  const how = JSON.parse(readFileSync(join(dir, '.swytchcode/integrations/manifest.json'), 'utf8'))['detour.detour'].execution_policy;
  let bench; const sent = [];
  const decide = async (tool, body) => {
    bench ??= createJudge(dir, join(dir, 'bench')); const before = aged(sent, now()), verdict = await bench.ask(tool, body, before); if (verdict.code !== 0) return verdict;
    const call = { tool, args: body, at: now() }; sent.push(call);   // counted from here on, whatever comes back
    let r, data; try { r = await deliver(paths[tool], body); data = await r.json(); } catch (e) { return { code: 4, out: '', err: JSON.stringify({ error: e.message, category: 'network_error' }) }; }
    if (r.ok) call.response = data;
    try { return { code: 0, out: JSON.stringify({ status_code: r.status, data: await bench.seen(tool, body, before, r.status, data) }), err: '' }; } catch (e) { if (e.verdict) return e.verdict; throw e; }
  };
  /** An order whose answer got lost is only sent again when it carries a key, and always with the same one. The market never says it's busy, so a lost answer is the only reason to. */
  const deliver = async (path, body) => {
    const key = how.idempotency?.mode === 'dynamic' ? { 'idempotency-key': randomUUID() } : null, until = Date.now() + how.total_timeout_ms, to = typeof port === 'function' ? port() : port;
    for (let n = 0; ; n++) {
      try { return await fetch(`http://localhost:${to}${path}`, { method: 'POST', headers: { 'content-type': 'application/json', ...key }, body: JSON.stringify(body), signal: AbortSignal.timeout(Math.max(1, Math.min(how.http_timeout_ms, until - Date.now()))) }); }
      catch (e) { const rest = Math.min(how.base_delay_ms * 2 ** n, how.max_delay_ms); if (!key || n >= how.max_retries || Date.now() + rest >= until) throw e; await wait(rest); }
    }
  };
  let turn = Promise.resolve();
  return (tool, body) => { const mine = turn.then(() => decide(tool, body)); turn = mine.catch(() => {}); return mine; };
}

/** On this computer only, the way dev.mjs does it. */
export const listen = server => new Promise(r => server.listen(0, '127.0.0.1', () => r(server.address().port)));
