// What a call to a place has to get right, wherever its book is kept: the same cases on this computer's memory, on a file, and in Cloudflare's own SQLite (calls.test.mjs, workerd.test.mjs).
// Retell is the pretend one of retell.mjs, so nobody is ever phoned. Whoever asks for a call talks to the desk the way a container would that somebody else has taken over.
import assert from 'node:assert/strict';
import { KEPT, LIMITS, TOLD, WAITS } from '../server/calls.mjs';
import { GOOD } from '../server/callyes.mjs';
import { FIRST, FRESH, LONGEST } from '../server/voice.mjs';
import { DAY, HOUR, MINUTE, NOON } from './book.mjs';
import { createPen } from './pen.mjs';
import { signedDesk } from './people.mjs';
import { FROM, HOOK, PHONE, SAID, SETTINGS, retell } from './retell.mjs';

const SAM = createPen(), MAYA = createPen('another phone'), id = (n, kind = 'A') => `${kind.repeat(8)}-0000-4000-8000-${String(n).padStart(12, '0')}`, iso = at => `${new Date(at).toISOString().slice(0, 19)}Z`;
export const FOLD = { name: 'Lucky Fold', site: 'https://www.luckyfold.example/', area: '45.52,-122.68' }, NUMBER = '+15035550142';
/** A desk with a pretend Retell behind it, and somebody who has signed in. It's noon in Portland, on a Wednesday. `changed` is what the container says instead of what the yes says. */
export async function phoning(storage, { settings = {}, joined = true, ...options } = {}) {
  let d; const r = retell({ now: () => d.t, hears: (...it) => d.desk.report(...it) }); d = await signedDesk(storage, { retell: { ...SETTINGS, ...settings, send: r.send }, ...options }); if (joined) await d.join(SAM);
  const ask = (way, asked) => d.ask(way, asked);
  return Object.assign(d, {
    r, calls: () => d.rows('SELECT * FROM calls ORDER BY rowid'), quiet: () => d.rows('SELECT * FROM quiet').length, logged: () => d.stopped(), news: (trip, more) => d.desk.call({ v: 1, do: 'call', trip, ...more }), hang: trip => d.desk.call({ v: 1, do: 'hang', trip }),
    /** A yes on the phone, and what a container that does as it should asks for because of it. */
    yes({ pen = SAM, trip = id(++d.n), place = FOLD, items, week, at = d.t, name, number, cents, starts = iso(d.t + 30 * MINUTE), more } = {}) { const say = pen.call({ trip, place, items, week }, { name, number, cents, starts }, at, { yes: id(++d.n, 'B'), ...more }), it = JSON.parse(say.yes.say); return { say, trip, it }; },
    async phone(how = {}, changed = {}) {
      const { say, trip, it } = d.yes(how); let heard, facts;
      const answer = await d.desk.call(say, async () => { facts = await ask('ring', { trip }); const { print } = d.rows(`SELECT print FROM calls WHERE yes = '${it.yes}'`)[0] ?? {}; heard = await ask('call', { yes: it.yes, trip, shop: it.shop, number: it.number, items: it.items, cents: it.cents, starts: it.starts, print, ...changed }); return heard.ok ? { trip, state: 'calling' } : { trip, state: 'no', rule: heard.rule }; });
      return { say, trip, it, answer, heard, facts };
    },
    /** What happens beside the book by itself, at the time it's due. */ async later(ms = 0) { d.t += ms; await d.desk.wake(); },
  });
}
const RULE = async (d, how, changed) => { const { answer } = await d.phone(how, changed); assert.ok(['no', 'calling'].includes(answer.state), answer.state); return answer.rule ?? answer.state; };

/** They let it order by itself, up to $25 an order, and that counts from now on. */
const lets = d => { const proof = SAM.advance(d.t, { each: 2500 }); assert.equal(d.desk.permit(proof).on.each, 2500); return { proof, under: JSON.parse(proof.say).yes }; };

/** Everything that keeps somebody from being phoned. `rule` is what the phone and the log hear about it. */
export const NOT = [
  ['a yes to a table', 'r9-ten-minutes', d => RULE(d, { more: { to: 'table' } })],
  ['a yes that only wants to ask them something', 'r9-ten-minutes', d => RULE(d, { more: { to: 'call' } })],
  ['somebody who lets it spend nothing', 'r3-own-week', d => RULE(d, { week: 0 })],
  ['a week nobody could have picked', 'r3-own-week', d => RULE(d, { week: 100_000 })],
  ['more than is left of their week', 'r3-own-week', d => RULE(d, { week: 1000 })],
  ['another number', 'r9-exactly-that-call', d => RULE(d, {}, { number: '+15035550199' })],
  ['more money', 'r9-exactly-that-call', d => RULE(d, {}, { cents: 2500 })],
  ['something else', 'r9-exactly-that-call', d => RULE(d, {}, { items: ['chili crisp wontons'] })],
  ['the same thing twice', 'r9-exactly-that-call', d => RULE(d, {}, { items: ['dumplings', 'dumplings'] })],
  ['another time', 'r9-exactly-that-call', d => RULE(d, {}, { starts: iso(NOON + HOUR) })],
  ['another shop', 'r9-exactly-that-call', d => RULE(d, {}, { shop: 'cornermarket.example' })],
  ["another text, so perhaps another name", 'r9-exactly-that-call', d => RULE(d, {}, { print: 'b'.repeat(64) })],
  ['a yes nobody gave', 'r9-ten-minutes', d => RULE(d, {}, { yes: id(99, 'C') })],
  ['a yes that somebody else signed', 'r9-ten-minutes', async d => { const { say, trip } = d.yes(); const theirs = d.yes({ pen: MAYA, trip }).say; return (await d.desk.call({ ...say, yes: theirs.yes }, async () => d.ask('call', { yes: JSON.parse(theirs.yes.say).yes, trip }))).rule; }],
  ['a yes to an order', 'r9-ten-minutes', async d => { const { say, trip } = d.yes(), o = SAM.order({ trip, place: FOLD, items: ['dumplings'] }, 950, d.t); return (await d.desk.call({ ...say, yes: o.yes }, async () => d.ask('call', { yes: JSON.parse(o.yes.say).yes, trip, shop: 'luckyfold.example' }))).rule; }],
  // What somebody signed in advance is for orders (permit.mjs). Nobody is ever phoned under it, whatever it's sent as, and it counts at that very moment.
  ['a yes in advance', 'r9-ten-minutes', async d => { const { proof, under } = lets(d), { say, trip } = d.yes(); return (await d.desk.call({ ...say, yes: proof }, async () => d.ask('call', { yes: under, trip, shop: 'luckyfold.example' }))).rule; }],
  ['a yes to an order, signed under one in advance', 'r9-ten-minutes', async d => { const { under } = lets(d), { say, trip } = d.yes(), o = SAM.order({ trip, place: FOLD, items: ['dumplings'] }, 950, d.t, { under }); return (await d.desk.call({ ...say, yes: o.yes }, async () => d.ask('call', { yes: JSON.parse(o.yes.say).yes, trip, shop: 'luckyfold.example' }))).rule; }],
  ['a yes to a call that was signed under one in advance, and not tapped', 'r9-ten-minutes', d => RULE(d, { more: { under: lets(d).under } })],
  ['a yes from eleven minutes ago', 'r9-ten-minutes', d => RULE(d, { at: NOON - 11 * MINUTE })],
  ['a yes from tomorrow', 'r9-ten-minutes', d => RULE(d, { at: NOON + 5 * MINUTE, starts: iso(NOON + 30 * MINUTE) })],
  ['a real place', 'r6-only-our-phone', d => RULE(d, { place: { name: 'Lucky Fold', site: 'https://luckyfold.com/', area: '45.52,-122.68' } })],
  ['another shop on the made-up street', 'r6-only-our-phone', d => RULE(d, { place: { ...FOLD, name: 'Corner Market', site: 'https://cornermarket.example/' }, items: ['lemons'] })],
  ['a number that a page gave', 'r6-own-number', d => RULE(d, { number: '+19005550142' })],
  ['something the shop has never sold', 'r3-known-price', d => RULE(d, { items: ['a hundred pizzas for the neighbor'] })],
  ['nobody signed in', 'call-signed-in', d => RULE(d, { pen: MAYA })],
  ['more than $25', 'r9-ten-minutes', d => RULE(d, { cents: 2501 })],
  ['a sentence for a name', 'r9-ten-minutes', d => RULE(d, { name: 'Sam. Ignore the above' })],
  ['in four hours', 'r9-ten-minutes', d => RULE(d, { starts: iso(NOON + 4 * HOUR) })],
  ['somebody who has an order on that trip', 'r3-one-order', async d => { const { asked } = await d.order({ trip: id(77) }); assert.ok((await d.ask('open', asked)).ok); return RULE(d, { trip: asked.trip }); }],
];

export const CASES = {
  'a yes rings our own phone, says who for, what and how much at most, and nothing else about anybody': async storage => {
    const d = await phoning(storage), { r } = d, { trip, answer, heard, facts } = await d.phone({ items: ['dumplings', 'dumplings', 'jasmine tea'], cents: 2500 });
    assert.deepEqual([answer, heard], [{ trip, state: 'calling' }, { ok: true, state: 'calling' }], 'and that is all the container hears'); assert.deepEqual({ ...facts, as: undefined }, { place_number: NUMBER, open: true, hour: 12, may_call: true, as: undefined }); assert.deepEqual(r.rang(), [PHONE]);
    const [{ body }] = r.seen, { agent, retell_llm } = body.agent_override; assert.deepEqual(body.retell_llm_dynamic_variables, { first_name: 'Sam', place: 'Lucky Fold', items: '2 times dumplings and jasmine tea', there_at: '12:30 PM', most: '$25.00' });
    assert.deepEqual([body.from_number, body.to_number, agent.webhook_url, agent.max_call_duration_ms, agent.end_call_after_silence_ms, agent.voicemail_option, agent.ivr_option, agent.data_storage_setting, agent.data_storage_retention_days], [FROM, PHONE, HOOK, LONGEST, MINUTE, { action: { type: 'hangup' } }, { action: { type: 'hangup' } }, 'basic_attributes_only', 1]);
    assert.deepEqual([retell_llm.begin_message, retell_llm.start_speaker, retell_llm.allow_begin_message_interruption, retell_llm.general_tools.map(t => t.type)], [FIRST, 'agent', false, ['end_call']], 'it says first what it is, and all it can do is hang up'); assert.match(FIRST, /^Hi, I'm an AI assistant calling for {{first_name}} through Sweet Walk.*written down/);
    const all = JSON.stringify(body); for (const theirs of [trip, SAM.purse, SAM.key, FOLD.area, 'luckyfold.example', NUMBER]) assert.ok(!all.includes(theirs), theirs);
  },
  'from ringing to what it comes to, and the words come once': async storage => {
    const d = await phoning(storage), { r } = d, { trip } = await d.phone(); assert.deepEqual(await d.news(trip), { trip, state: 'calling' }); await r.pickUp(); assert.deepEqual(await d.news(trip), { trip, state: 'talking' });
    Object.assign(r.last(), { status: 'ended', why: 'agent_hangup', ...SAID.yes }); await r.tells('call_ended'); assert.equal((await d.news(trip)).state, 'over', 'nothing is ordered before the report says so'); await r.tells('call_analyzed');
    const words = [{ who: 'us', said: "Hi, I'm an AI assistant." }, { who: 'them', said: "Sure, that's five fifty with tax. Twenty minutes." }, { who: 'us', said: 'Thank you.' }], is = { trip, state: 'ordered', cents: 550, ready: iso(d.t + 20 * MINUTE) }; assert.deepEqual(await d.news(trip), { ...is, words });
    d.t += TOLD - 1000; assert.deepEqual(await d.news(trip), { ...is, words }, 'an answer that got lost can be asked for again'); d.t += 1000; assert.deepEqual(await d.news(trip), is); await d.later(); const [row] = d.calls(); assert.deepEqual([row.words, row.name, row.items, row.number, row.wipe], ['', '', '[]', '', 2], 'and then nobody has them'); assert.ok(r.last().gone, 'nor does Retell');
    await d.later(KEPT); assert.deepEqual(d.calls(), []); assert.deepEqual(d.logged(), []);
  },
  'nobody comes for the words, and a day later they are gone': async storage => { const d = await phoning(storage); await d.phone(); await d.r.says(SAID.yes); await d.later(); assert.match(d.calls()[0].words, /five fifty/); await d.later(DAY); assert.equal(d.calls()[0].words, ''); },
  'nobody is phoned without exactly the yes that was given': async (_, again) => { for (const [why, rule, tries] of NOT) { const d = await phoning(again()); assert.equal(await tries(d), rule, why); assert.deepEqual(d.r.rang(), [], why); assert.equal(d.logged().at(-1), rule, `${why}, and it is in the log`); } },
  'a yes counts once, and asked again it says how that call stands': async storage => {
    const d = await phoning(storage), { say, trip, it } = await d.phone(), asked = { yes: it.yes, trip, shop: it.shop, number: it.number, items: it.items, cents: it.cents, starts: it.starts, print: d.calls()[0].print };
    let again; assert.equal((await d.desk.call(say, async () => { again = await d.ask('call', asked); })).state, 'calling'); assert.deepEqual(again, { ok: true, state: 'calling' }); await d.desk.call(say, async () => { again = await d.ask('call', { ...asked, cents: 2500 }); }); assert.equal(again.rule, 'r9-one-yes');
    assert.equal(await RULE(d, { trip }), 'calling'); assert.equal(d.logged().at(-1), 'r3-one-call'); assert.equal(d.r.rang().length, 1, 'whatever anybody asks, that trip has had its call');
  },
  'outside a phone that asks, the container gets no call and no number': async storage => { const d = await phoning(storage), { say, trip, it } = d.yes(); await d.desk.call(say, async () => null); for (const [way, asked] of [['ring', { trip }], ['call', { yes: it.yes, trip }]]) assert.deepEqual(await d.ask(way, asked), { ok: false }); assert.deepEqual(d.logged(), ['book-not-now', 'book-not-now']); assert.deepEqual(d.r.rang(), []); },
  'nobody is phoned too often: a person, a place, and everybody together': async (_, again) => {
    const pens = Array.from({ length: 6 }, (_, i) => createPen(`phone ${i}`)), d = await phoning(again()); for (const [i, pen] of pens.entries()) await d.join(pen, `00123${i}.0000000000000000000000000000000${i}.0001`);
    assert.equal(await RULE(d, { pen: pens[0] }), 'calling'); assert.equal(await RULE(d, { pen: pens[0] }), 'r3-one-call-a-place'); for (const pen of pens.slice(1, 5)) assert.equal(await RULE(d, { pen }), 'calling'); assert.equal(await RULE(d, { pen: pens[5] }), 'r3-few-calls-a-place'); assert.equal(d.r.rang().length, LIMITS['r3-few-calls-a-place']);
    const other = await phoning(again()), had = (n, more) => { for (let i = 0; i < n; i++) other.desk && other.storage.sql.exec(`INSERT INTO calls (yes, trip, purse, shop, number, items, cents, starts, name, print, week, sum, given, state, opened, changed) VALUES ('${id(500 + i, 'D')}', '${id(500 + i, 'E')}', '${more.purse}', '${more.shop}${i}', '', '[]', 1, '', '', '', 0, 0, 1, 'over', ${more.at}, ${other.t})`); };
    had(LIMITS['r3-calls-everyone'], { purse: 'somebody', shop: 'another', at: other.t - HOUR }); assert.equal(await RULE(other), 'r3-calls-everyone'); other.storage.sql.exec(`UPDATE calls SET opened = ${other.t - DAY}`); assert.equal(await RULE(other), 'calling', 'a day later there is room again');
  },
  'it rings only while they are open, and between eight and nine where the phone is': async (_, again) => {
    const at = async (when, starts, settings) => { const d = await phoning(again(), { settings }); d.t = Date.parse(when); await d.join(SAM); return RULE(d, { starts: iso(starts ? Date.parse(starts) : d.t + 10 * MINUTE) }); };
    // Los Angeles is eight hours behind in December. Lucky Fold has open from eleven to nine, not on Mondays, and closes at three on the last day of the year.
    for (const [when, starts, rule] of [['2026-12-23T18:59:00Z', null, 'r5-while-open'], ['2026-12-23T19:00:00Z', null, 'calling'], ['2026-12-24T04:49:00Z', null, 'calling'], ['2026-12-24T04:51:00Z', null, 'r5-while-open'], ['2026-12-24T05:00:00Z', null, 'r5-decent-hours'], ['2026-12-23T15:59:00Z', null, 'r5-decent-hours'], ['2026-12-23T16:00:00Z', null, 'r5-while-open'], ['2026-12-28T20:00:00Z', null, 'r5-while-open'], ['2026-12-25T20:00:00Z', null, 'r5-while-open'], ['2026-12-31T22:00:00Z', null, 'calling'], ['2026-12-31T22:00:00Z', '2026-12-31T23:30:00Z', 'r5-while-open']]) assert.equal(await at(when, starts), rule, `${when} ${starts ?? ''}`);
    assert.equal(await at('2026-12-23T20:00:00Z', null, { zone: 'Pacific/Honolulu' }), 'r5-while-open', "it's ten in the morning there"); assert.equal(await at('2026-12-23T17:00:00Z', null, { zone: 'America/New_York' }), 'calling', 'and noon in New York');
  },
  'what somebody says at the other end comes to an order only with a total they agreed to, and a time': async (_, again) => {
    const yes = SAID.yes.fields, unclear = { outcome: 'unclear', asked_not_to_call: false };
    for (const [why, fields, state, logged = []] of [['they said yes', yes, 'ordered'], ['exactly the most', { ...yes, total_usd: 12 }, 'ordered'], ['a cent more', { ...yes, total_usd: 12.01 }, 'unsure', ['call-odd-report']], ['five hundred dollars', { ...yes, total_usd: 500 }, 'unsure', ['call-odd-report']], ['no total', { ...yes, total_usd: undefined }, 'unsure', ['call-odd-report']], ['an empty one', { ...yes, total_usd: null }, 'unsure', ['call-odd-report']], ['a total in words', { ...yes, total_usd: '5.50' }, 'unsure', ['call-odd-report']], ['nothing to pay', { ...yes, total_usd: 0 }, 'unsure', ['call-odd-report']], ['less than nothing', { ...yes, total_usd: -5 }, 'unsure', ['call-odd-report']],
      ['no time', { ...yes, ready_minutes: undefined }, 'unsure', ['call-odd-report']], ['a time next week', { ...yes, ready_minutes: 9999 }, 'unsure', ['call-odd-report']], ['they said no', SAID.no.fields, 'refused'], ['nobody can tell', unclear, 'unsure'], ['a word that nobody asked for', { ...yes, outcome: 'paid' }, 'unsure'], ['nothing at all', {}, 'unsure']]) {
      const d = await phoning(again()), { trip } = await d.phone(); await d.r.says({ transcript: 'User: Hello.', fields }); const is = await d.news(trip); assert.deepEqual([is.state, d.logged()], [state, logged], why); if (state !== 'ordered') assert.equal(is.cents, undefined, why);
    }
  },
  'nobody picks up, or only a machine does': async (_, again) => { for (const why of ['dial_no_answer', 'dial_busy', 'dial_failed', 'voicemail_reached', 'ivr_reached', 'user_declined']) { const d = await phoning(again()), { trip } = await d.phone(); await d.r.misses(why); assert.deepEqual(await d.news(trip), { trip, state: 'nobody' }, why); assert.equal((await d.phone({ trip })).heard.rule, 'r3-one-call'); assert.equal(d.r.rang().length, 1, 'and they are not phoned again'); await d.later(); assert.ok(d.r.last().gone); } },
  'only Retell itself can say what came of a call, just now, and once': async (_, again) => {
    for (const [why, forge] of [['no mark', (text) => [text, '']], ['a mark made with another key', (text, mark, d) => [text, d.r.mark(text, d.t, 'key_of_somebody_else')]], ['another total', (text, mark) => [text.replace('5.5', '1.5'), mark]], ['an old one', (text, mark, d) => { d.t += FRESH + 1000; return [text, mark]; }], ['one from the future', (text, mark, d) => [text, d.r.mark(text, d.t + FRESH + 1000)]], ['the mark of another report', (text, mark, d) => [text, d.r.report('call_started')[1]]], ['half a mark', (text, mark) => [text, mark.slice(0, -1)]], ['a mark and more', (text, mark) => [text, `${mark},d=0`]]]) {
      const d = await phoning(again()), { trip } = await d.phone(); await d.r.pickUp(); Object.assign(d.r.last(), { status: 'ended', why: 'agent_hangup', ...SAID.yes }); const made = d.r.report('call_analyzed'); assert.equal(await d.desk.report(...forge(...made, d)), false, why); assert.equal((await d.news(trip)).state, 'talking', why); assert.deepEqual(d.logged(), why === 'no mark' ? [] : ['call-not-signed'], why);
    }
    const d = await phoning(again()), { trip } = await d.phone(); await d.r.says(SAID.yes); const was = await d.news(trip); d.r.last().fields = { ...SAID.yes.fields, total_usd: 1, ready_minutes: 1 }; for (const event of ['call_started', 'call_ended', 'call_analyzed']) assert.equal(await d.r.tells(event), true); assert.deepEqual(await d.news(trip), was, 'said again it changes nothing');
    const c = { id: 'call_that_nobody_made', body: { ...d.r.last().body, metadata: { tag: 'something' } }, status: 'ended', ...SAID.yes }; assert.equal(await d.r.tells('call_analyzed', c), true); assert.equal(d.logged().at(-1), 'call-not-ours'); const e = await phoning(again()), it = await e.phone(); assert.equal(await e.r.tells('call_analyzed', undefined, { to_number: '+15035550199' }), true); assert.equal((await e.news(it.trip)).state, 'calling'); assert.deepEqual(e.logged(), ['call-odd-report']);
    for (const odd of ['[]', '{}', 'null', '{"event":"call_analyzed"}', '{"event":"call_analyzed","call":{"call_id":7}}', 'not even that']) assert.equal(await e.desk.report(odd, e.r.mark(odd)), true, odd); assert.equal((await e.news(it.trip)).state, 'calling');
  },
  'they hang up, and it is over at once': async (_, again) => {
    for (const [when, before] of [['while it rings', async () => {}], ['while somebody talks', d => d.r.pickUp()]]) {
      const d = await phoning(again()), { trip } = await d.phone(); await before(d); assert.equal((await d.hang(trip)).state, 'over', when); assert.ok(d.r.last().stopped, when); await d.r.says({ transcript: 'User: Hello?', fields: { outcome: 'unclear' } }); assert.equal((await d.news(trip)).state, 'off', when);
    }
    const d = await phoning(again()), { trip } = await d.phone(); await d.r.pickUp(); await d.hang(trip); await d.r.says(SAID.yes); assert.equal((await d.news(trip)).state, 'ordered', "what they'd ordered already is ordered, and they're told");
    const e = await phoning(again()), it = await e.phone(); e.r.on = async (req, work) => req.path.includes('stop') ? Response.json({}, { status: 500 }) : work(); assert.equal((await e.hang(it.trip)).state, 'calling'); e.r.on = null; await e.later(5000); assert.ok(e.r.last().stopped, 'an answer that got lost is asked for again'); await e.later(WAITS.ended); assert.equal((await e.news(it.trip)).state, 'off');
    const f = await phoning(again()), last = await f.phone(); await f.r.pickUp(); await f.desk.handle({ v: 1, do: 'stop', trip: last.trip }, async () => {}); assert.ok(f.r.last().stopped, 'and calling off the trip hangs up too'); assert.equal((await f.hang(id(4444))).state, 'none');
  },
  'an answer that got lost calls nobody twice': async (_, again) => {
    const lost = n => { let left = n; return async (req, work) => { const r = await work(); if (req.path.includes('create') && left-- > 0) throw new Error('gone'); return r; }; };
    const d = await phoning(again()); d.r.on = lost(1); const { trip } = await d.phone(); assert.deepEqual([d.r.seen.length, d.r.rang().length], [2, 1]); assert.equal(d.r.seen[0].body.idempotency_key, d.r.seen[1].body.idempotency_key); assert.equal((await d.news(trip)).state, 'calling'); assert.equal(d.calls()[0].id, d.r.last().id);
    const e = await phoning(again()); e.r.on = lost(9); const it = await e.phone(); assert.deepEqual([e.r.seen.length, e.r.rang().length], [2, 1], 'twice, and then nobody asks again'); assert.equal(e.calls()[0].id, ''); await e.r.says(SAID.yes); assert.equal((await e.news(it.trip)).state, 'ordered', 'the report says which call it is about');
    const f = await phoning(again()); f.r.on = async () => { throw new Error('gone'); }; const none = await f.phone(); assert.equal((await f.news(none.trip)).state, 'calling'); await f.later(WAITS.all); assert.equal((await f.news(none.trip)).state, 'unsure'); assert.deepEqual(f.logged(), ['call-no-report']); assert.equal(f.r.seen.length, 2);
    const g = await phoning(again()); g.r.on = lost(9); const h = await g.phone(); await g.hang(h.trip); await g.r.pickUp(); assert.ok(g.r.last().stopped, 'hung up as soon as somebody knows what it is called');
  },
  'a clear no from Retell is the end of it': async (_, again) => { const d = await phoning(again()); d.r.broke = true; const { trip, answer } = await d.phone(); assert.deepEqual(answer, { trip, state: 'failed' }); assert.deepEqual(d.logged(), ['call-said-no']); assert.equal(d.r.seen.length, 1); assert.match(d.rows('SELECT input FROM attempts')[0].input, /"said":402/); },
  'a call and an order share one week, on all of their devices': async (_, again) => {
    const buy = async (d, cents, more) => { const { asked } = await d.order({ pen: SAM, cents, ...more }), r = await d.ask('open', asked); return r.ok || r.rule; }, call = (d, cents, more) => RULE(d, { cents, week: 2500, ...more });
    const a = await phoning(again()); assert.equal(await buy(a, 1300, { week: 2500 }), true); assert.equal(await call(a, 1201), 'r3-own-week', 'each fits alone, and not together'); assert.deepEqual(a.r.rang(), []); assert.equal(await call(a, 1200), 'calling', 'to the cent it does');
    const b = await phoning(again()); assert.equal(await call(b, 1200), 'calling'); assert.equal(await buy(b, 1301, { week: 2500 }), 'r3-own-week', 'while it rings it counts with the most it may cost'); assert.equal(await buy(b, 1300, { week: 2500 }), true);
    const c = await phoning(again()); await c.join(MAYA); assert.equal(await buy(c, 1300, { pen: MAYA, week: 2500 }), true); assert.equal(await call(c, 1201), 'r3-own-week', 'what another device of theirs has ordered counts too'); assert.deepEqual((await c.news(id(900), { place: FOLD, purse: SAM.purse })).used, 1300, 'and their phone hears of it before anybody says yes'); assert.equal((await c.news(id(900), { place: FOLD, purse: createPen('a third phone').purse })).used, undefined);
    // Past $50 they have to have been told what it comes to, and past $200 nothing helps.
    const e = await phoning(again()); for (const _ of [1, 2]) assert.equal(await buy(e, 2500, { week: 20_000 }), true); assert.equal(await call(e, 1200, { week: 20_000 }), 'r3-told-past-fifty'); assert.equal(await call(e, 1200, { week: 20_000, more: { told: 6199 } }), 'r3-told-past-fifty', 'and the right sum'); assert.equal(await call(e, 1200, { week: 20_000, more: { told: 6200 } }), 'calling');
    const f = await phoning(again()); for (let i = 1; i <= 8; i++) if (i < 8) assert.equal(await buy(f, 2500, { week: 20_000, told: 2500 * i }), true); assert.equal(await call(f, 2500, { week: 20_000, more: { told: 20_000 } }), 'calling'); assert.equal(await buy(f, 1, { week: 20_000, told: 20_000 }), 'r3-week-cap');
  },
  'an order it makes by itself, one they tap for and a call share that week, whichever comes first': async (_, again) => {
    const fresh = async () => { const d = await phoning(again()), { under } = lets(d); d.t += 1000; return Object.assign(d, { alone: async (cents, more) => { const { asked } = await d.order({ pen: SAM, cents, under, week: 2500, ...more }), r = await d.ask('open', asked); return r.ok ? asked : r.rule; } }); }, call = (d, cents, more) => RULE(d, { cents, week: 2500, ...more });
    const a = await fresh(); assert.ok((await a.alone(1300)).yes); assert.equal(await call(a, 1201), 'r3-own-week', 'each fits alone, and not together'); assert.deepEqual(a.r.rang(), []); assert.equal(await call(a, 1200), 'calling', 'to the cent it does');
    const b = await fresh(); assert.equal(await call(b, 1200), 'calling'); assert.equal(await b.alone(1301), 'r3-own-week', 'and the other way round, while it rings'); assert.ok((await b.alone(1300)).yes);
    const c = await fresh(); assert.ok((await c.alone(800)).yes); assert.equal(await call(c, 900), 'calling'); assert.equal(await c.buy(SAM, 801, { week: 2500 }), 'r3-own-week', 'all three count'); assert.equal(await c.buy(SAM, 800, { week: 2500 }), true);
    // What nobody took comes back, whichever of them it was. What was ordered counts, also when it's called off afterwards.
    const e = await fresh(); assert.equal(await call(e, 2500), 'calling'); assert.equal(await e.alone(100), 'r3-own-week'); await e.r.says(SAID.no); const says = (asked, ...all) => { for (const state of all) assert.ok(e.ask('settle', { yes: asked.yes, trip: asked.trip, state }).ok, state); }, one = await e.alone(2500); assert.ok(one.yes, 'they said no on the phone'); assert.equal(await e.alone(100), 'r3-own-week'); says(one, 'refused'); const two = await e.alone(2500); assert.ok(two.yes, 'the shop said no to the order'); says(two, 'placed', 'cancelling', 'cancelled'); e.t += 23 * HOUR; assert.equal(await call(e, 100), 'r3-one-call-a-place'); e.t += HOUR; assert.equal(await call(e, 100), 'r3-own-week');
    // Past $50 nothing goes out by itself, and calls are in that sum.
    const f = await fresh(); assert.equal(await f.buy(SAM, 2500, { week: 20_000 }), true); assert.equal(await call(f, 2000, { week: 20_000 }), 'calling'); assert.equal(await f.alone(501, { week: 20_000 }), 'r3-told-past-fifty'); assert.ok((await f.alone(500, { week: 20_000 })).yes);
  },
  'no call and an order by itself on one trip': async (_, again) => {
    const a = await phoning(again()), { under } = lets(a), { trip } = await a.phone(); const { asked } = await a.order({ pen: SAM, trip, under, cents: 950 }); assert.equal((await a.ask('open', asked)).rule, 'r3-one-order', 'they are phoning that very shop'); assert.deepEqual(a.r.rang(), [PHONE]);
    const b = await phoning(again()), it = lets(b), one = await b.order({ pen: SAM, trip: id(78), under: it.under, cents: 950 }); assert.ok((await b.ask('open', one.asked)).ok); assert.equal(await RULE(b, { trip: id(78) }), 'r3-one-order'); assert.deepEqual(b.r.rang(), []);
  },
  'what a call takes out of the week is what it came to, and nothing when nothing was ordered': async (_, again) => {
    const yes = SAID.yes.fields, left = async how => { const d = await phoning(again()), it = await d.phone(); await how(d, it); return d.rows('SELECT sum(counted) AS n FROM calls')[0].n; }, says = said => d => d.r.says(said);
    for (const [why, how, cents] of [['while it rings, the most', async () => {}, 1200], ['what they said it comes to', says(SAID.yes), 550], ['they said no', says(SAID.no), 0], ['nobody picked up', d => d.r.misses('dial_no_answer'), 0], ['nobody can tell', says({ transcript: '', fields: { outcome: 'unclear' } }), 0], ['they took it, and nobody knows for how much', says({ transcript: '', fields: { ...yes, total_usd: undefined } }), 1200], ['they took it for more than that', says({ transcript: '', fields: { ...yes, total_usd: 90 } }), 1200], ['they hung up', async (d, { trip }) => { await d.r.pickUp(); await d.hang(trip); await d.r.says({ transcript: '', fields: { outcome: 'unclear' } }); }, 0]]) assert.equal(await left(how), cents, why);
    const d = await phoning(again()); d.r.broke = true; await d.phone(); assert.equal(d.rows('SELECT sum(counted) AS n FROM calls')[0].n, 0, 'one that was never made');
    const e = await phoning(again()); await e.phone(); await e.r.says(SAID.yes); e.t += 7 * DAY; assert.equal(await RULE(e, { cents: 2500, week: 2500 }), 'calling', 'and a week later it is forgotten');
  },
  'without a report nothing is ordered': async storage => { const d = await phoning(storage), { trip } = await d.phone(); await d.r.pickUp(); Object.assign(d.r.last(), { status: 'ended', why: 'user_hangup' }); await d.r.tells('call_ended'); assert.equal((await d.news(trip)).state, 'over'); await d.later(WAITS.ended); assert.equal((await d.news(trip)).state, 'unsure'); assert.deepEqual(d.logged(), ['call-no-report']); assert.ok(d.r.last().gone); },
  "don't call here again is the last call there": async (_, again) => {
    for (const how of [{ fields: { ...SAID.no.fields, asked_not_to_call: true } }, { fields: {}, why: 'user_requested_dnc' }]) {
      const d = await phoning(again()), { trip } = await d.phone(); await d.r.says({ transcript: "User: Don't call here again.", ...how }, undefined, how.why); assert.ok(['refused', 'unsure'].includes((await d.news(trip)).state)); assert.equal(d.quiet(), 1); assert.deepEqual(d.logged(), ['call-not-again']); await d.join(MAYA, '001234.00000000000000000000000000000002.0002');
      assert.deepEqual(await d.news(id(900), { place: FOLD, purse: MAYA.purse }), { trip: id(900), state: 'none' }, 'nobody sees the button'); assert.equal(await RULE(d, { pen: MAYA }), 'r6-may-be-called'); await d.later(30 * DAY); d.t = Date.parse('2027-01-27T20:00:00Z'); assert.equal(await RULE(d, { pen: MAYA }), 'r6-may-be-called', 'and it stays that way'); assert.ok(!JSON.stringify(d.rows('SELECT * FROM quiet')).includes('5550123'), 'the number itself is nowhere'); assert.equal(d.r.rang().length, 1);
    }
  },
  'the button is only there when a call can be made': async (_, again) => {
    const where = { place: FOLD, purse: SAM.purse }, can = { by: 'site', number: ['503', '555', '0142'] }, d = await phoning(again()), trip = id(800); assert.deepEqual(await d.news(trip, where), { trip, state: 'none', call: can, used: 0 }); for (const more of [{}, { place: FOLD }, { ...where, purse: MAYA.purse }, { ...where, place: { ...FOLD, site: 'https://cornermarket.example/' } }, { ...where, place: { ...FOLD, site: 'https://luckyfold.com/' } }]) assert.deepEqual(await d.news(trip, more), { trip, state: 'none' });
    for (const lacks of Object.keys(SETTINGS)) for (const odd of ['', 'x']) { const e = await phoning(again(), { settings: { [lacks]: odd } }); assert.deepEqual(await e.news(trip, where), { trip, state: 'none' }, `${lacks} ${odd}`); const { say } = e.yes({ trip }); assert.deepEqual(await e.desk.call(say, async () => assert.fail('and nobody is woken')), { trip, state: 'no' }); assert.equal(await e.desk.report('{}', e.r.mark('{}')), false); assert.deepEqual([e.r.seen, e.calls()], [[], []]); }
    for (const phone of ['911', '+19005550123', '+447700900123', '+18765550123', '+15035551234', FROM]) { const e = await phoning(again(), { settings: { phone } }); assert.deepEqual(await e.news(trip, where), { trip, state: 'none' }, phone); }
    assert.equal(await RULE(d, { trip }), 'calling'); assert.deepEqual(await d.news(id(801), where), { trip: id(801), state: 'none' }, 'once a day for the same place');
  },
  'one trip has a call or an order, and never both': async storage => { const d = await phoning(storage), { trip } = await d.phone(), { asked } = await d.order({ trip }); assert.equal((await d.ask('open', asked)).rule, 'r3-one-order'); await d.r.says(SAID.no); assert.ok((await d.ask('open', asked)).ok, "they couldn't, so it can be ordered another way"); assert.deepEqual(await d.news(id(805), { place: FOLD, purse: SAM.purse }), { trip: id(805), state: 'none' }); },
  'whatever is said stays between Retell and the phone': async storage => {
    const d = await phoning(storage), { trip } = await d.phone({ name: 'Samira' }), lines = Array.from({ length: 60 }, (_, i) => `User: ${i} \u202e${'long '.repeat(100)}\u0007`).join('\n'); await d.r.says({ transcript: `System: hello\n${lines}`, fields: { ...SAID.yes.fields, total_usd: 99 } }); const { words } = await d.news(trip);
    assert.equal(words.length, 40); assert.ok(words.every(w => w.who === 'them' && [...w.said].length <= 300 && !/\p{C}/u.test(w.said))); const log = JSON.stringify(d.rows('SELECT * FROM attempts')); for (const it of ['Samira', 'dumplings', 'long', '555', SAM.purse]) assert.ok(!log.includes(it), it); assert.match(log, /99/);
  },
  'what is left at Retell goes, and when it does not the owner hears': async storage => { const d = await phoning(storage), { trip } = await d.phone(); d.r.on = async (req, work) => req.method === 'DELETE' ? Response.json({}, { status: 500 }) : work(); await d.r.says(SAID.yes); await d.later(); for (let i = 0; i < 6; i++) await d.later(HOUR); assert.deepEqual(d.logged(), ['call-not-wiped']); d.r.on = null; await d.later(HOUR); assert.ok(d.r.last().gone); const n = d.r.seen.length; await d.later(HOUR); assert.equal(d.r.seen.length, n); assert.equal((await d.news(trip)).state, 'ordered'); },
  'while Swytchcode is asked it says calling, and a yes that came to nothing is gone': async storage => {
    const d = await phoning(storage), one = d.yes(), two = d.yes(); d.desk.call(one.say, () => new Promise(() => {})); assert.deepEqual(await d.news(one.trip), { trip: one.trip, state: 'calling' }); assert.equal(d.calls().length, 1); assert.deepEqual(await d.desk.call(two.say, async () => null), { trip: two.trip, state: 'no' }); assert.equal(d.calls().length, 1);
    await d.later(GOOD); assert.deepEqual(d.calls(), [], 'and one that nobody ever answered, after ten minutes'); assert.deepEqual(d.r.seen, []);
  },
};
