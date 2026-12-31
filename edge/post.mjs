// What runs in the container that sends the owner an email, for as long as that takes. It has the key to the mail's own project at Swytchcode, and no order, no yes and no page ever comes near it.
// It's knocked at from inside.mjs, the way the runner's is.
import http from 'node:http';
import { SERVER, gmail } from '../gate/email.mjs';
import { Unsent } from '../gate/unsent.mjs';
import { trust } from './start.mjs';

/** It says whether the email went. If not, it says why in one word of ours, and nothing when it doesn't know. */
export const createPost = send => http.createServer(async (req, res) => {
  const say = (status, word) => res.writeHead(status, { connection: 'close' }).end(word);
  if (req.method !== 'POST') return say(404);
  try { const { subject, text } = JSON.parse(Buffer.concat(await Array.fromAsync(req))); await send({ subject, text }); say(204); } catch (e) { say(502, e instanceof Unsent ? e.why : ''); }
});

if (process.argv[1]?.endsWith('edge/post.mjs')) {
  let send; try { send = gmail({ to: process.env.ALERT_TO, tenant: SERVER }); } catch { send = () => { throw new Unsent('address'); }; }
  trust(); createPost(send).listen(process.env.DOOR ?? 8790, '0.0.0.0');
}
