// A stand-in for Adaption on this computer, as their documents describe it. Nothing is sent anywhere, and no key is needed.
import { once } from 'node:events';
import { createServer } from 'node:http';

export const KEY = 'pretend-key-1234', ADAPTION = 'https://api.prod.adaptionlabs.ai', USAGE = { prompt_tokens: 1000, completion_tokens: 100 };
/** `reply` turns what was asked into the text, or into something else altogether: `{ status, headers, message }`, `{ text, usage }`, `{ raw }`, or null to never answer. `send` goes in the place of fetch and brings what's for Adaption here. */
export async function theirs(t, reply = asked => asked) {
  const seen = [], server = createServer(async (q, a) => {
    const parts = []; for await (const c of q) parts.push(c); const raw = Buffer.concat(parts).toString(), body = JSON.parse(raw || 'null'); seen.push({ path: q.url, headers: q.headers, body, raw });
    const said = await reply(body?.messages[1].content, seen.length, body); if (said === null) return;
    const { status = 200, headers = {}, text, usage = USAGE, message, raw: bytes } = typeof said === 'string' ? { text: said } : said;
    a.writeHead(status, { 'content-type': 'application/json', ...headers }); a.end(bytes ?? JSON.stringify(status === 200 ? { choices: [{ message: { role: 'assistant', content: text } }], usage } : { error: { message } }));
  }).listen(0, '127.0.0.1');
  t.after(() => { server.close(); server.closeAllConnections(); }); await once(server, 'listening');
  const base = `http://127.0.0.1:${server.address().port}`, real = fetch;
  return { seen, base, send: (url, init) => real(String(url).replace(ADAPTION, base), init) };
}
