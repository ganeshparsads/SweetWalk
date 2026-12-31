// Collects private answers. It keeps tallies and nothing else: not who sent one, not when, not from where.
import { randomBytes } from 'node:crypto';
import http from 'node:http';
import { readFileSync } from 'node:fs';
import { isAnswer, lockedWith, tallyOf } from './answer.mjs';

export { isAnswer };

const rules = JSON.parse(readFileSync(new URL('../shared/answers.json', import.meta.url)));
const LIMIT = 256;   // bytes. A real answer is about 40.

/** Undoes the lies. Null until enough phones have answered for them to cancel out. */
export function total({ yes = 0, no = 0 } = {}) {
  const n = yes + no;
  if (n < rules.fewest) return null;
  const s = yes / n;
  return { share: Math.min(1, Math.max(0, 2 * s - 0.5)), give: 1.96 * 2 * Math.sqrt(s * (1 - s) / n), answers: n };
}

export const newKey = () => randomBytes(32).toString('base64url');
const LOOPBACK = new Set(['127.0.0.1', '::1', '::ffff:127.0.0.1']);

export function createAnswers({ key }) {
  const knows = lockedWith(key), tallies = {};
  const reply = (res, status, body) => res.writeHead(status, { 'content-type': 'application/json', connection: status >= 400 ? 'close' : 'keep-alive' }).end(body === undefined ? undefined : JSON.stringify(body));

  const server = http.createServer({ headersTimeout: 3000, requestTimeout: 4000, connectionsCheckingInterval: 500, maxHeaderSize: 4096 }, async (req, res) => {
    if (!knows(req.headers.authorization)) return reply(res, 401, { error: 'Wrong key' });
    // What comes through the tunnel looks as if it came from here, so the way in marks it.
    if (req.method === 'GET' && req.url === '/totals' && LOOPBACK.has(req.socket.remoteAddress) && !Object.keys(req.headers).some(h => h.startsWith('cf-'))) return reply(res, 200, Object.fromEntries(Object.entries(tallies).map(([k, t]) => [k, total(t)])));
    if (req.method !== 'POST' || req.url !== '/answers') return reply(res, 404, { error: 'Not found' });
    let raw = '';
    try {
      for await (const chunk of req) { raw += chunk; if (raw.length > LIMIT) return reply(res, 413, { error: 'Too long' }); }
      const message = JSON.parse(raw);
      if (!isAnswer(message)) return reply(res, 400, { error: 'Not an answer' });
      const t = tallies[tallyOf(message)] ??= { yes: 0, no: 0 };
      t[message.a ? 'yes' : 'no']++;
      reply(res, 204);
    } catch { if (!res.headersSent && !res.destroyed) reply(res, 400, { error: 'Not an answer' }); }
  });
  server.maxConnections = 100;
  return server;
}
