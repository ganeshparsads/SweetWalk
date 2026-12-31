// Puts a witness between the helper and Swytchcode. The helper is handed this in place of the real gate and can't tell the difference, so what it does about a "no" makes no difference to what gets written down.
/** What of each action is worth showing to the owner. Never where somebody is, whose trip it is, which places were asked about together, or a code that still works. An action nobody listed is shown with everything that was sent along. One that nobody tapped for says so. */
const SHOWN = { 'detour.weather.check': [], 'detour.page.read': ['url'], 'detour.walk.start': ['asked_by'], 'detour.yes.give': ['to', 'shop', 'items', 'cents', 'what', 'starts', 'party', 'number', 'asked_by'], 'detour.permit.check': ['up_to', 'asked_by'], 'detour.order.place': ['shop', 'items', 'cents', 'up_to'], 'detour.order.cancel': ['asked_by'], 'detour.booking.hold': ['shop', 'what', 'starts', 'party', 'cents'], 'detour.booking.cancel': ['asked_by'], 'detour.cards.read': [], 'detour.call.place': ['shop', 'cents', 'hour', 'asked_by'], 'detour.call.end': ['asked_by'] };
/** An order somebody tapped for waits for the first until they set off, and then for the weather. While it waits that's no attempt at anything. */
export const SET_OFF = 'r5-after-you-set-off', LATER = new Set([SET_OFF, 'r1-fresh-weather-code', 'r1-weather-still-ok']);
/** After a sleep a phone's yes is noted again, and Swytchcode has it already. That's no trouble, and nothing new either. */
export const GIVEN = 'r9-yes-once-given';
/** Rain, or a website that's down, is no attempt either. */
const PLAIN = new Set(['detour.weather.check', 'detour.page.read', 'detour.cards.read']);
const PATIENCE = 2000;
/** Names that only a network at home, a company or a cloud has. */
const INSIDE = /^[^.]+$|\.(?:local|localdomain|localhost|internal|intranet|lan|home|corp|private|arpa)\.?$/;
/** A website that isn't theirs is never looked up, and one that's down has no address either (server/reader.mjs). The rule about our own network says no to be on the safe side, and that alone doesn't make a link to a café next door an attack on it. */
const notLookedUp = (tool, { url, address } = {}) => { if (tool !== 'detour.page.read' || address !== '') return false; try { return !INSIDE.test(new URL(url).hostname); } catch { return false; } };

/** `tell` gets { tool, rules, trip, input } and may fail or never answer. The helper goes on either way.
 *  `went` gets { trip } for every call that nothing stopped, because the plan at Swytchcode counts those. Reading places' websites is on no trip, and whoever asks for it counts it (server/desk.mjs). One whose answer got lost may have gone through, so it counts as well. Nobody waits for that. */
export const watchGate = (gate, tell, went = () => {}) => async (tool, body, how = {}) => {
  const { trip_id: trip, ...rest } = body ?? {}, input = Object.hasOwn(SHOWN, tool) ? { ...Object.fromEntries(SHOWN[tool].filter(k => rest[k] !== undefined).map(k => [k, rest[k]])), ...(rest.under !== undefined && { by_itself: true }) } : { tool, ...rest };
  const say = async rules => { if (!rules.length) return; let timer; await Promise.race([Promise.resolve().then(() => tell({ tool, rules, trip, input })).catch(() => {}), new Promise(ok => { timer = setTimeout(ok, PATIENCE); })]); clearTimeout(timer); };
  const count = () => { if (trip) Promise.resolve().then(() => went({ trip })).catch(() => {}); };
  let r; try { r = await gate(tool, body, how); } catch (e) { if (e.unsure) count(); await say(['gate-down']); throw e; } if (!r.blockedBy) count();
  const named = r.rules?.length ? r.rules.map(rule => rule.id) : [r.blockedBy], rules = notLookedUp(tool, body) ? named.filter(rule => rule !== 'r4-public-address') : named, theirs = how.by === 'phone', waits = theirs && (rules.includes(SET_OFF) && rules.every(rule => LATER.has(rule)) || rules.every(rule => rule === GIVEN));
  // In a storm nobody gets a code for the weather, so that one is missing says nothing about whoever tapped.
  if (r.blockedBy && !waits) await say(theirs && rules.includes('r1-weather-still-ok') ? rules.filter(rule => rule !== 'r1-fresh-weather-code') : rules);
  // What the order book said no to, it has written down itself.
  else if (!r.ok && !r.blockedBy && !PLAIN.has(tool) && !r.data?.by) await say(['shop-said-no']);
  return r;
};
