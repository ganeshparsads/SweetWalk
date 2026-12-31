// Shows that private answers add up: made-up phones with a known truth send real messages to a real collector.
//   npm run answers            3,000 phones
//   npm run answers -- 500     too few for some questions, so those stay hidden
import { readFileSync } from 'node:fs';
import http from 'node:http';
import { createAnswers, newKey } from './server.mjs';

const { schedule, truthOdds } = JSON.parse(readFileSync(new URL('../shared/answers.json', import.meta.url)));
/** What's true of the made-up people. The collector is never told. */
export const TRUTH = { 'walk sign': 0.42, 'walk quiet': 0.3, worth: 0.55, swap: 0.35, week7: 0.28 };

export async function simulate(phones) {
  const key = newKey(), server = createAnswers({ key }), agent = new http.Agent({ keepAlive: true, maxSockets: 40 });
  await new Promise(done => server.listen(0, '127.0.0.1', done));
  const { port } = server.address();
  const ask = (method, path, body) => new Promise((ok, fail) => {
    const req = http.request({ port, host: '127.0.0.1', path, method, agent, headers: { authorization: `Bearer ${key}` } }, res => { let text = ''; res.on('data', d => text += d).on('end', () => ok({ status: res.statusCode, text })); });
    req.on('error', fail).end(body);
  });
  const messages = [];
  for (let p = 0; p < phones; p++) for (const q of schedule) {
    const day = q === 'walk' ? (Math.random() < 2 / 7 ? 'quiet' : 'sign') : undefined, truth = Math.random() < TRUTH[[q, day].filter(Boolean).join(' ')];
    messages.push(JSON.stringify({ a: Math.random() < truthOdds ? truth : !truth, day, q, v: 1 }));
  }
  let next = 0;
  await Promise.all(Array.from({ length: 40 }, async () => { while (next < messages.length) { const { status } = await ask('POST', '/answers', messages[next++]); if (status !== 204) throw new Error(`The collector answered ${status}`); } }));
  const totals = JSON.parse((await ask('GET', '/totals')).text);
  agent.destroy(); server.close();
  return { totals, sent: messages.length };
}

if (process.argv[1]?.endsWith('simulate.mjs')) {
  const phones = Number(process.argv[2] ?? 3000), { totals, sent } = await simulate(phones);
  const pct = x => `${(100 * x).toFixed(0)}%`;
  console.log(`SIMULATED: ${phones.toLocaleString('en-US')} made-up phones, ${sent.toLocaleString('en-US')} answers, one in four a lie\n`);
  console.table(Object.fromEntries(Object.entries(TRUTH).map(([k, truth]) => { const t = totals[k]; return [k, { 'really true': pct(truth), 'worked out': t ? `${pct(t.share)}, give or take ${(100 * t.give).toFixed(0)} points` : 'hidden: under 1,000 answers', answers: t?.answers ?? '' }]; })));
}
