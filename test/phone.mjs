// A stand-in for the phone, sealed link and all.
//   node test/phone.mjs                          a trip to Lucky Fold for dumplings, while `npm start` runs. Its yes is signed with a key everybody can read here, so its week is everybody's too
//                                                With a key for Square it shows the page to pay on, and waits until it's paid
//   node test/phone.mjs https://example.com/     another place's website, only looked at
import { randomUUID } from 'node:crypto';
import { createInterface } from 'node:readline/promises';
import { loadKey } from '../answers/lan.mjs';
import { createAsker } from '../agent/sealed.mjs';
import { EVERY, isPage } from '../server/till.mjs';
import { createPen } from './pen.mjs';

export function createPhone({ url, key, ...options }) {
  const { sealed, opened } = createAsker(key, options);
  const post = bytes => fetch(`${url}/runner`, { method: 'POST', headers: { 'content-type': 'application/octet-stream' }, body: bytes, signal: AbortSignal.timeout(12_000) });
  return {
    sealed, post, opened,
    /** The answer, or null if there wasn't one that opens. */
    async ask(say) { const { id, bytes } = sealed(say), r = await post(bytes), said = r.ok ? Buffer.from(await r.arrayBuffer()) : null; return said && opened(said, id); },
  };
}

if (process.argv[1]?.endsWith('phone.mjs')) {
  const site = process.argv[2] ?? 'https://luckyfold.example/', shop = !process.argv[2], trip = randomUUID().toUpperCase(), input = createInterface({ input: process.stdin, output: process.stdout });
  const phone = createPhone({ url: 'http://127.0.0.1:8790', key: loadKey(new URL('../.runtime/', import.meta.url), 'runner-key') });
  const go = { v: 1, do: 'go', trip, want: shop ? 'dumplings' : 'a look around', items: [], place: { name: shop ? 'Lucky Fold' : new URL(site).hostname, site, area: '45.52,-122.68' }, leave: `${new Date().toISOString().slice(0, 19)}Z`, minutes: 14, pays: true };
  let shown = 0; const time = at => new Date(at).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
  const show = news => { if (!news) throw new Error("The runner didn't answer. Is `npm start` running?"); for (const e of news.errands.slice(shown)) console.log(`  ${e.ok ? 'done   ' : 'stopped'}  ${e.did}${e.why ? `. ${e.why}` : ''}`); shown = news.errands.length; return news; };
  let news = show(await phone.ask(go));
  while (news.state === 'out') { await new Promise(ok => setTimeout(ok, 400)); news = show(await phone.ask({ v: 1, do: 'news', trip })); }
  for (const t of news.tips) console.log(`\n  ${t.line}\n  From their own website`);
  if (shop) {
    await input.question('\nPress Return to have your dumplings ready '); show(await phone.ask(createPen('node test/phone.mjs').order({ ...go, items: ['dumplings'] }, news.order.cents, Date.now())));
    await input.question('\nPress Return to set off '); const { order } = show(await phone.ask({ v: 1, do: 'off', trip, pays: true }));
    if (order.pay) {
      const pay = async () => (await phone.ask({ v: 1, do: 'pay', trip })) ?? { state: 'unsure' }; let how = await pay(), page;
      while (['asking', 'unpaid', 'unsure'].includes(how.state)) {
        if (how.link && !page && ['test', 'live'].some(money => isPage(how.link, money))) { page = how.link; console.log(`\n  Pay $${(how.cents / 100).toFixed(2)} here, until ${time(how.until)}:\n  ${page}`); }
        await new Promise(ok => setTimeout(ok, EVERY)); how = await pay();
      }
      console.log(`\n  Paying for it: ${how.state}${how.number ? `. Your number is ${how.number}, ready at ${time(how.ready)}` : ''}.`);
    } else console.log(`\n  Your order is ${order.state}${order.ready ? `, ready at ${time(order.ready)}` : ''}.`);
  }
  input.close();
}
