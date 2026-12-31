// What Cloudflare does in front of a Worker, on this computer: somebody knocks, `answer` hears of it as a Request the way it would there, and what it says goes back. The friends' boxes and the page for tricks come through here.
import http from 'node:http';

/** The most anybody has to say at any door, and a good deal more. */
const LONGEST = 65_536;
/** All of it, or null when there's no end to it. It's read before anybody hears of it, because Node falls over when somebody stops listening halfway: one knock that's too long would be the end of everybody's server. */
async function all(req) { const parts = []; let size = 0; for await (const part of req.iterator({ destroyOnReturn: false })) { size += part.length; if (size > LONGEST) return null; parts.push(part); } return Buffer.concat(parts); }

export function createFront(answer) {
  const server = http.createServer({ headersTimeout: 3000, requestTimeout: 8000, maxHeaderSize: 8192 }, async (req, res) => {
    try {
      const { method, url, headers: { host, connection, ...headers } } = req, body = method === 'POST' ? await all(req) : undefined; if (body === null) throw new Error("That's too long");
      const r = await answer(new Request(`https://${host}${url}`, { method, headers, ...(body?.length && { body }) }));
      res.writeHead(r.status, { ...Object.fromEntries(r.headers), ...(r.ok ? {} : { connection: 'close' }) }).end(Buffer.from(await r.arrayBuffer()));
    } catch { if (!res.headersSent) res.writeHead(404, { connection: 'close' }).end(); }
  });
  server.maxConnections = 200;
  return server;
}
