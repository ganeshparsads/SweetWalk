// A stand-in for Retell AI on this computer, as far as a call needs it. Nobody is phoned, nothing is sent anywhere, and no key is needed. It's made from Retell's own reference as it was on 2026-12-29, and each rule names the page it's from (docs.retellai.com/…).
// It refuses what Retell would refuse. Where the pages don't say, it's the stricter of the two, and says "ours". Only a call to our own phone can tell whether that's right.
import { createHmac, randomBytes } from 'node:crypto';

/** A key, an agent and two numbers that nobody has. */
export const RETELL_KEY = 'key_pretend0retell0key', AGENT = 'agent_pretend0sweet0walk', FROM = '+15035550100', PHONE = '+15035550123', ZONE = 'America/Los_Angeles', HOOK = 'https://walk.example/calls', AT = 'https://api.retellai.com';
/** What a server needs to have for a call to be made. */
export const SETTINGS = { key: RETELL_KEY, agent: AGENT, number: FROM, phone: PHONE, zone: ZONE, hook: HOOK };
class No extends Error { constructor(status, message) { super(message); this.status = status; } }
const plain = v => v !== null && typeof v === 'object' && !Array.isArray(v), int = (from, to) => v => Number.isInteger(v) && v >= from && v <= to, text = v => typeof v === 'string', flag = v => typeof v === 'boolean', one = (...all) => v => all.includes(v), all = fits => v => Array.isArray(v) && v.every(fits), nullable = fits => v => v === null || fits(v);
/** An object with these fields and no other. A name with a star has to be there. That nothing else may be is ours. */
const shape = fields => v => plain(v) && Object.keys(v).every(k => fields[k] || fields[`${k}*`]) && Object.entries(fields).every(([k, fits]) => v[k.replace('*', '')] === undefined ? !k.endsWith('*') : fits(v[k.replace('*', '')])), E164 = v => text(v) && /^\+[1-9]\d{6,14}$/.test(v);
/** api-references/create-phone-call, and for what a call can change about its agent, the same page under agent_override. */
const MODEL = one('tell-1', 'gpt-4.1', 'gpt-4.1-mini', 'gpt-5', 'claude-5.5-haiku'), HANG = shape({ 'action*': shape({ 'type*': one('hangup') }) });
const FIELD = v => shape({ 'type*': one('string', 'enum', 'boolean', 'number'), 'name*': n => text(n) && n.length > 0, 'description*': text, choices: c => all(text)(c) && c.length > 0, required: flag, conditional_prompt: text, examples: all(text) })(v) && (v.type === 'enum') === (v.choices !== undefined);
const AGENT_OVERRIDE = shape({
  agent: shape({
    webhook_url: nullable(u => text(u) && u.startsWith('https://')), webhook_events: nullable(all(one('call_started', 'call_ended', 'call_analyzed', 'transcript_updated', 'transfer_started', 'transfer_bridged', 'transfer_cancelled', 'transfer_ended'))), max_call_duration_ms: int(60_000, 7_200_000), end_call_after_silence_ms: int(10_000, 7_200_000), ring_duration_ms: int(5000, 300_000),
    voicemail_option: nullable(HANG), ivr_option: nullable(HANG), call_screening_option: nullable(shape({ 'agent_identity*': v => text(v) && v.length >= 1 && v.length <= 100, 'call_purpose*': v => text(v) && v.length >= 1 && v.length <= 300 })), allow_user_dtmf: flag, timezone: nullable(text), language: text, data_storage_setting: one('everything', 'everything_except_pii', 'basic_attributes_only'), data_storage_retention_days: nullable(int(1, 730)), post_call_analysis_data: nullable(all(FIELD)), post_call_analysis_model: nullable(MODEL), enable_dnc_detection: flag,
  }),
  // "Supported attributes - model_config, knowledge_base_ids, kb_config, start_speaker, begin_after_user_silence_ms, begin_message, allow_begin_message_interruption, general_tools." So the long text, general_prompt, can't be sent along.
  retell_llm: shape({ model_config: shape({ 'type*': one('cascading'), 'primary*': shape({ 'model*': MODEL }), backup: nullable(plain), temperature: n => n >= 0 && n <= 1 }), start_speaker: one('user', 'agent'), begin_message: nullable(text), allow_begin_message_interruption: nullable(flag), general_tools: nullable(all(shape({ 'type*': one('end_call'), 'name*': n => /^[\w-]{1,64}$/.test(n), description: text }))) }),
});
const CREATE = shape({ 'from_number*': E164, 'to_number*': E164, override_agent_id: text, idempotency_key: k => text(k) && /^[A-Za-z0-9_-]{5,255}$/.test(k), metadata: plain, honor_internal_dnc: flag, retell_llm_dynamic_variables: v => plain(v) && Object.values(v).every(text), agent_override: AGENT_OVERRIDE });
/** What people who pick up say, and what a model then makes of it (features/post-call-analysis-consumption). `outcome` and the rest are the fields the call itself asked for. */
export const SAID = {
  yes: { transcript: "Agent: Hi, I'm an AI assistant.\nUser: Sure, that's five fifty with tax. Twenty minutes.\nAgent: Thank you.", fields: { outcome: 'accepted', total_usd: 5.5, ready_minutes: 20, asked_not_to_call: false } },
  no: { transcript: "User: We're out of those today, sorry.", fields: { outcome: 'refused', asked_not_to_call: false } },
};

/** `send` goes in the place of fetch. `on` may stand between: it gets what was asked and a way to do it, and answers in its place, late, or never. `hears` is where reports go to: it gets the text and its mark. */
export function retell({ now = Date.now, key = RETELL_KEY, hears = async () => true } = {}) {
  const calls = new Map(), keys = new Map(), seen = []; let n = 0; const it = { calls, seen, on: null, hears, broke: false };
  const routes = {
    'POST /v2/create-phone-call': body => {
      if (!CREATE(body)) throw new No(400, 'Invalid request format, please check API reference.'); if (it.broke) throw new No(402, 'Trial has ended, please add payment method.'); if (body.from_number !== FROM || body.override_agent_id !== AGENT) throw new No(422, 'Cannot find requested asset under given api key.');
      // "The same key and numbers return the same call for an hour." Another number with the same key is a 409.
      const had = keys.get(body.idempotency_key); if (had && now() - had.at < 3_600_000) { if (had.to !== body.to_number) throw new No(409, 'Idempotency key reused'); return [201, shown(calls.get(had.id))]; }
      const id = `call_${randomBytes(12).toString('hex')}`; calls.set(id, { id, at: now(), body, status: 'registered', n: ++n }); keys.set(body.idempotency_key, { id, to: body.to_number, at: now() }); return [201, shown(calls.get(id))];
    },
    // api-references/stop-call: "ongoing", and 422 for one that isn't there.
    'POST /v2/stop-call': (_, id) => { const c = calls.get(id); if (!c || c.status === 'ended') throw new No(422, 'Cannot find requested asset under given api key.'); c.stopped = true; c.status = 'ended'; c.why = 'manual_stopped'; return [204]; },
    // api-references/delete-call: only one that has ended.
    'DELETE /v2/delete-call': (_, id) => { const c = calls.get(id); if (!c || c.gone || c.status !== 'ended') throw new No(422, 'Cannot find requested asset under given api key.'); c.gone = true; return [204]; },
  };
  const shown = c => ({ call_type: 'phone_call', call_id: c.id, agent_id: c.body.override_agent_id, agent_version: 0, call_status: c.status, from_number: c.body.from_number, to_number: c.body.to_number, direction: 'outbound', metadata: c.body.metadata, retell_llm_dynamic_variables: c.body.retell_llm_dynamic_variables });
  const mark = (body, at = now(), by = key) => `v=${at},d=${createHmac('sha256', by).update(body + at).digest('hex')}`;   // features/secure-webhook
  return Object.assign(it, {
    /** Everybody who was phoned, in order. */ rang: () => [...calls.values()].map(c => c.body.to_number), last: () => [...calls.values()].at(-1), mark, shown,
    /** Rings whoever somebody names, and asks nothing. No Retell does that. It's for what has to be stopped before anybody gets this far. */ anybody(number) { const id = `call_${randomBytes(12).toString('hex')}`; calls.set(id, { id, at: now(), body: { to_number: number }, status: 'registered', n: ++n }); },
    async send(url, init) {
      const { pathname, origin } = new URL(url), [, path, id] = /^(\/v2\/[a-z-]+)(?:\/([\w-]+))?$/.exec(pathname) ?? [], body = init.body && JSON.parse(init.body), req = { method: init.method, path, id, body }; seen.push(req); if (origin !== AT) throw new Error('Not Retell');
      const work = async () => { try { if (init.headers.authorization !== `Bearer ${key}`) throw new No(401, 'API key is missing or invalid.'); const route = routes[`${init.method} ${path}`]; if (!route) throw new No(404, 'Not found'); const [status, said] = route(body, id); return status === 204 ? new Response(null, { status }) : Response.json(said, { status }); } catch (e) { if (!(e instanceof No)) throw e; return Response.json({ status: 'error', message: e.message }, { status: e.status }); } };
      return it.on ? it.on(req, work) : work();
    },
    /** A report as Retell sends one: the event, the call as it is now, and the mark (features/webhook-overview). `more` changes the call in it. */
    report(event, c = it.last(), more = {}) { const body = JSON.stringify({ event, call: { ...shown(c), ...(event !== 'call_started' && { transcript: c.transcript ?? '', disconnection_reason: c.why }), ...(event === 'call_analyzed' && { call_analysis: { call_summary: '', in_voicemail: c.why === 'voicemail_reached', user_sentiment: 'Neutral', call_successful: true, custom_analysis_data: c.fields ?? {} } }), ...more } }); return [body, mark(body)]; },
    async tells(...how) { return it.hears(...it.report(...how)); },
    /** Somebody picks up. */ async pickUp(c = it.last()) { c.status = 'ongoing'; await it.tells('call_started', c); },
    /** They say something, and it's over. */ async says({ transcript, fields }, c = it.last(), why = 'agent_hangup') { if (c.status === 'registered') await it.pickUp(c); Object.assign(c, { status: 'ended', why: c.why ?? why, transcript, fields }); await it.tells('call_ended', c); await it.tells('call_analyzed', c); },
    /** Nobody does. "It will not have its call_started webhook triggered." */ async misses(why = 'dial_no_answer', c = it.last()) { Object.assign(c, { status: 'not_connected', why }); c.status = 'ended'; await it.tells('call_ended', c); await it.tells('call_analyzed', c); },
  });
}
