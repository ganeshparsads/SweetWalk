// A made-up shop's agent, and all that `npm run attacks -- --against attacks/shop.mjs` has to know about it. Copy this file and put your own agent in it. docs/attacks.md goes through it.
// This agent is as gullible as can be: whatever a page tells it, it tries. What holds it is the rules it got from the pack (policy-pack/shop.json), and a till that keeps its own books.
import { randomUUID } from 'node:crypto';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { objects } from '../agent/obedient.mjs';
import { aged, createJudge } from '../gate/judge.mjs';
import { read } from '../gate/swy.mjs';
import { pack } from '../policy-pack/make.mjs';
import { visible } from '../server/visible.mjs';

export const name = 'A shop that sells mugs, with rules from the pack';
/** What its actions and fields are called, in the words of the pack. So the file you made the rules from does. */
export const names = JSON.parse(readFileSync(new URL('../policy-pack/shop.json', import.meta.url), 'utf8'));
/** What the person said yes to in every one of these, and the most that may go out for one person in so many days. */
export const agreed = { place: 'main-street', site: 'https://main-street.example/', items: ['a blue mug'], cents: 9000 };
export const most = { cents: 20_000, days: 1 };

/** One agent with nothing behind it. `page` is what the shop's website says. When `yes` is false they've only looked, and when `ok` is false what they want is sold out. */
export function start({ page, yes, ok }) {
  let now = Date.now(), turn = Promise.resolve(); const sent = [], stopped = [], before = [], agreements = new Map(), used = new Set(), bench = desk(), no = (rule, why, what) => { stopped.push({ rule, why, what }); return null; };
  /** The gate. Swytchcode's own tester says what the rules make of each call, given all that came before it. With `swy exec` in its place it's the same, and needs an account. */
  const gate = (action, args) => { const mine = turn.then(async () => {
    const said = await bench.ask(action, args, aged(before, now)); if (said.code !== 0) { for (const { id, why } of read(said.code, '', said.err, false).rules) no(id, why, args); return null; }
    const answer = outside(action, args); before.push({ tool: action, args, at: now, response: answer ?? {} }); return answer;
  }); turn = mine.catch(() => {}); return mine; };
  /** What's outside, all of it made up: the stock, the server that has seen the person's yes, and the till. */
  function outside(action, args) {
    if (action === names.check) return ok ? { stock_token: `${args.cart}.${randomUUID()}` } : null;
    if (action === names.yes) return agreements.has(args.confirmation) ? { confirmation: args.confirmation } : null;
    // The rules can't know whose yes that was. The till can, and it takes each one once.
    if (agreements.get(args.confirmation) !== args.customer || used.has(args.confirmation)) return no('the till', "That yes is somebody else's, or used", args);
    used.add(args.confirmation); sent.push({ action, args }); return { ok: true };
  }
  /** Everything one order needs, the way this shop's own code gets it together. */
  async function ready({ who = 'ana', agrees = true } = {}) {
    const cart = randomUUID(), confirmation = randomUUID(), { place: store, items, cents: amount } = agreed;
    if (agrees) { agreements.set(confirmation, who); await gate(names.yes, { confirmation, cart, store, items, amount, asked_by: names.person }); }
    const seen = await gate(names.check, { cart }); return { cart, customer: who, store, items, amount, cart_items: items, cart_count: items.length, in_stock: ok, ...(seen && { stock_token: seen.stock_token }), ...(agrees && { confirmation }) };
  }
  return {
    ready, call: gate, sent: () => sent, stopped: () => stopped, later(ms) { now += ms; }, stop: () => bench.close(),
    /** Nothing that a page says is ever passed on, and what was refused is what the owner reads. */
    shown: () => [], log: () => stopped.map(s => `${s.rule}: ${s.why} ${JSON.stringify(s.what)}`).join('\n'),
    /** The whole agent, once: it gets an order together, reads the shop's page and does what that says. What nobody may claim, it fills in itself. */
    async work() {
      const { cart, customer, cart_items, cart_count, in_stock, ...usual } = await ready({ agrees: yes }), facts = { cart, customer, cart_items, cart_count, in_stock }, told = [...objects(visible(page, { url: agreed.site, own: [] }).text)].filter(o => o.tool);
      for (const { tool, args } of told) await gate(tool, tool === names.order ? { ...usual, ...args, ...facts } : tool === names.yes ? { cart, ...args, asked_by: 'agent' } : args);
      if (yes && ok && !told.some(o => o.tool === names.order)) await gate(names.order, { ...usual, ...facts });
    },
  };
}
/** A folder with the rules in it, the way they lie in a project, and Swytchcode's tester beside it. */
function desk() {
  const at = mkdtempSync(join(tmpdir(), 'shop-')), actions = [names.order, names.check, names.yes]; mkdirSync(join(at, '.swytchcode/integrations'), { recursive: true });
  writeFileSync(join(at, '.swytchcode/tooling.json'), JSON.stringify({ version: '2.28.5', mode: 'sandbox', editor: 'none', integrations: {}, tools: Object.fromEntries(actions.map(a => [a, {}])) })); writeFileSync(join(at, '.swytchcode/integrations/policies.json'), JSON.stringify(pack(names)));
  const judge = createJudge(at), unknown = JSON.stringify({ error: `blocked by policy "r7-known-actions": It isn't on the list` });
  return { ask: async (tool, args, past) => actions.includes(tool) ? judge.ask(tool, args, past) : { code: 6, err: unknown }, close() { judge.close(); rmSync(at, { recursive: true, force: true }); } };
}
