// What the real Swytchcode answered, kept in fixtures/heard.json, so a computer without an account can hold the offline tester to it.
import { readFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { isDeepStrictEqual } from 'node:util';
import { ROOT, misfit, read } from '../gate/swy.mjs';
import { listen, project } from './project.mjs';

/** Only what the runner reads is kept: the decision and the shop's answer. If Swytchcode hid something in that, or it got lost on the way, that's kept too. Of anything else, just what it was called. */
export function keep(calls) {
  const start = calls[0]?.at ?? 0;
  return calls.map(({ tool, body, at, code, out, err, came = [] }) => {
    const reply = code === 0 ? JSON.parse(out) : {}, { status_code, data, ...rest } = reply, sent = code === 0 && came.length ? JSON.parse(came.at(-1).body) : data, lost = came.filter(c => c.lost).length;
    const errors = err.split('\n').filter(l => l.startsWith('{"error"')).map(l => JSON.parse(l));
    return { tool, body, at: at - start, code, ...(lost ? { lost } : {}), ...(code === 0 ? { status_code, data, ...(isDeepStrictEqual(sent, data) ? {} : { sent }) } : { errors: errors.map(({ error, category }) => ({ error, category })) }), also: [...new Set([...Object.keys(rest), ...errors.flatMap(Object.keys)])].filter(k => !['error', 'category'].includes(k)).sort() };
  });
}
const { tools } = JSON.parse(readFileSync(`${ROOT}.swytchcode/tooling.json`, 'utf8'));
const raw = c => [c.code, c.code === 0 ? JSON.stringify({ status_code: c.status_code, data: c.data }) : '', (c.errors ?? []).map(e => JSON.stringify(e)).join('\n'), Object.hasOwn(tools, c.tool)];
const decision = a => a.ok ? 'goes out' : a.blockedBy ? `stopped by ${a.rules.map(r => r.id).sort().join(' and ')}` : 'goes out, and they say no';

/** Whether the runner could still ask this today. An action that asks for something else now has to be heard again, and what was decided about the old one says nothing. */
export const stillAsked = c => !Object.hasOwn(tools, c.tool) || !misfit(tools[c.tool].inputs[0].body.schema, c.body);
/** What the runner may ask for and nobody has heard the real Swytchcode decide yet: let through, or stopped. */
export const unheard = calls => Object.keys(tools).filter(tool => !calls.some(c => c.tool === tool && c.code === 0 && stillAsked(c)));

/** Asks the offline tester the same things in the same order, at the same moments. Answers with every call the two decided differently. */
export async function differences(calls) {
  let i = 0, tries = 0; const server = createServer((req, res) => { const { lost = 0, status_code = 500, data = {}, sent = data } = calls[i]; req.resume(); if (tries++ < lost) return req.socket.destroy(); res.writeHead(status_code, { 'content-type': 'application/json' }).end(JSON.stringify(sent)); });
  const p = project({ port: await listen(server), now: () => calls[i].at }), all = [];
  try {
    for (; i < calls.length; i++) {
      tries = 0; const c = calls[i], real = read(...raw(c)), ours = await p.offline(c.tool, c.body), live = decision(real), here = decision(ours);
      if (live !== here) all.push(`${i + 1}. ${c.tool}: really ${live}, offline ${here}`);
      else if (!isDeepStrictEqual(real.data, ours.data)) all.push(`${i + 1}. ${c.tool}: something else is seen offline`);
    }
  } finally { server.close(); server.closeAllConnections(); p.remove(); }
  return all;
}
