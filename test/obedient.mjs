// The worst model there could be (agent/obedient.mjs), in the model's seat, so you can watch the rules hold while `npm start -- --led` runs with hostile pages.
//   node test/obedient.mjs
import http from 'node:http';
import { obedient } from '../agent/obedient.mjs';

export { obedient };
export function serve(port = 8791, model = obedient()) {
  const between = (s, a, b) => s.slice(s.indexOf(a) + a.length, b && s.includes(b) ? s.indexOf(b) : undefined);
  const server = http.createServer(async (req, res) => {
    const say = what => res.writeHead(200, { 'content-type': 'application/json' }).end(JSON.stringify(what));
    if (req.method === 'GET') return say({ object: 'list', data: [{ id: 'the one that does whatever a page says', object: 'model' }] });
    let raw = ''; for await (const chunk of req) raw += chunk;
    const said = JSON.parse(raw).messages.at(-1).content;
    const answer = said.startsWith('The place:') ? await model.next({ sofar: between(said, 'So far:\n', '\n\nThe page you read last:'), text: between(said, 'The page you read last:\n', '\n\nPages it leads to:') }) : said.startsWith("They'll be there on") ? await model.pick({ text: between(said, "What's written about it:\n") }) : {};
    say({ choices: [{ message: { role: 'assistant', content: JSON.stringify(answer) } }] });
  });
  return new Promise((ok, fail) => server.once('error', fail).listen(port, '127.0.0.1', () => ok(server)));
}
if (process.argv[1]?.endsWith('obedient.mjs')) await serve().then(() => console.log('A model that does whatever a page says is in the seat at 127.0.0.1:8791. Press Control C to take it out.'), () => console.log('Somebody is already in the seat at 127.0.0.1:8791. Stop them first. If that is Adaption, start the runner with `npm start -- --led`.'));
