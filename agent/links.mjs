// Where somebody can order, book a table or sign up by themselves: links on the pages the runner reads anyway, found by plain code. No model has a say in it.
// A link is the place's own or leads to a service everybody knows. What it's called comes from here, so nothing a page says ever stands on our button.
/** Services by the name people know them by. Delivery isn't here, nor what comes by mail: whoever sees this is about to walk there. */
const SERVICES = {
  table: { 'Toast Tables': /(^|\.)tables\.toasttab\.com$/, OpenTable: /(^|\.)opentable\.com$/, Resy: /(^|\.)resy\.com$/, Tock: /(^|\.)exploretock\.com$/, Yelp: /(^|\.)yelp(reservations)?\.com$/, SevenRooms: /(^|\.)sevenrooms\.com$/, 'Table Agent': /(^|\.)tableagent\.com$/, 'Eat App': /(^|\.)eatapp\.co$/, Wisely: /(^|\.)(get)?wisely\.(io|com)$/ },
  order: { Toast: /(^|\.)toasttab\.com$/, Square: /(^|\.)(square\.site|squareup\.com|square\.online)$/, Clover: /(^|\.)clover\.com$/, ChowNow: /(^|\.)chownow\.com$/, Olo: /(^|\.)olo\.(com|express)$/, Slice: /(^|\.)slicelife\.com$/, Popmenu: /(^|\.)popmenu\.com$/, SpotOn: /(^|\.)spoton\.com$/, Menufy: /(^|\.)menufy\.com$/, BeyondMenu: /(^|\.)beyondmenu\.com$/, Owner: /(^|\.)owner\.com$/, Lunchbox: /(^|\.)lunchbox\.io$/, 'Too Good To Go': /(^|\.)toogoodtogo\.com$/ },
  spot: {
    Eventbrite: /(^|\.)eventbrite\.com$/, Luma: /(^|\.)(lu\.ma|luma\.com)$/, Ticketmaster: /(^|\.)ticketmaster\.com$/, 'Live Nation': /(^|\.)livenation\.com$/, DICE: /(^|\.)dice\.fm$/, 'See Tickets': /(^|\.)seetickets\.(us|com)$/, Etix: /(^|\.)etix\.com$/, AXS: /(^|\.)axs\.com$/, Tixr: /(^|\.)tixr\.com$/, Prekindle: /(^|\.)prekindle\.com$/, 'Brown Paper Tickets': /(^|\.)brownpapertickets\.com$/, Humanitix: /(^|\.)humanitix\.com$/, SeatGeek: /(^|\.)seatgeek\.com$/, TicketWeb: /(^|\.)ticketweb\.com$/, Universe: /(^|\.)universe\.com$/, LibCal: /(^|\.)libcal\.com$/, BiblioCommons: /(^|\.)bibliocommons\.com$/, Fandango: /(^|\.)fandango\.com$/, 'Atom Tickets': /(^|\.)atomtickets\.com$/, Veezi: /(^|\.)veezi\.com$/, Meetup: /(^|\.)meetup\.com$/,
    Mindbody: /(^|\.)(mindbodyonline|healcode)\.com$/, ClassPass: /(^|\.)classpass\.com$/, 'Rock Gym Pro': /(^|\.)rockgympro\.com$/, Approach: /(^|\.)approach\.app$/, Acuity: /(^|\.)(acuityscheduling\.com|as\.me)$/, Calendly: /(^|\.)calendly\.com$/, ACTIVE: /(^|\.)active(communities)?\.com$/, CourtReserve: /(^|\.)courtreserve\.com$/, Playtomic: /(^|\.)playtomic\.(io|com)$/, 'rec.us': /(^|\.)rec\.us$/, FareHarbor: /(^|\.)fareharbor\.com$/, Peek: /(^|\.)peek\.com$/, 'Zen Planner': /(^|\.)zenplanner\.com$/,
  },
};
/** On these most pages are about something else, so only the ones that say so count. */
const ONLY = { Yelp: /reserv/i, BiblioCommons: /event/i };
const KNOWN = Object.entries(SERVICES).flatMap(([to, all]) => Object.entries(all).map(([by, host]) => ({ to, by, host })));
/** What a link says when it's one of ours. "Reserve" is a table where they eat, and a spot anywhere else. */
const SAYS = [['order', /\border (?:online|now|ahead|here|(?:for )?(?:pick[ -]?up|takeout|to[ -]go))\b|\b(?:online|pick[ -]?up) order(?:ing|s)?\b/i], ['table', /\b(?:book|reserve|find|get) (?:a|your) table\b|\btable (?:booking|reservation)s?\b/i], ['spot', /\btickets?\b|\bsign[ -]?up\b|\bregist(?:er|ration)\b|\brsvp\b|\b(?:book|reserve) (?:a|your) (?:spot|seat|place|class|tour|court|session|visit)\b/i], ['reserve', /\breserv(?:e|ations?)\b|\bbook (?:now|online)\b/i]];
/** The same words lead to other things, too: a present for somebody, a job, a newsletter, an account, or a party of fifty. */
const NOT = /gift|e-?card|career|\bjobs?\b|newsletter|mailing|subscri|log[ -]?in\b|sign[ -]?in\b|account|reward|loyal|cater|delivery|private|donat|volunteer|merch|refund|polic(?:y|ies)|terms|privacy/i, NOT_SAID = /\bcards?\b|\bappl(?:y|ication)|employ|hiring|e-?mail|updates|part(?:y|ies)\b|wedding|\bvote|member|cancel|powered by/i;
const LONGEST = 500;

/** The front page of a service is about nobody in particular, unless the place has a name of its own there. */
const isFront = u => u.pathname === '/' && !u.search && u.hostname.split('.').filter(p => p !== 'www').length < 3;
/** What a link on a page is good for, with how sure that is, or null. `url` is an address as the page has it, already read by `new URL`. */
export function wayOf({ words, url: u }, own) {
  if (u.protocol !== 'https:' || u.username || u.password || u.port || u.href.length > LONGEST || /^[\d.]+$|^\[/.test(u.hostname)) return null;
  const known = KNOWN.find(s => s.host.test(u.hostname)), [says] = SAYS.find(([, is]) => is.test(words)) ?? []; let path; try { path = decodeURIComponent(u.pathname + u.search); } catch { return null; }
  // An address with another one inside it leads somewhere else than it seems to.
  if (NOT.test(words) || NOT_SAID.test(words) || NOT.test(path.replace(/[-_/+]/g, ' ')) || /:\/\//.test(path)) return null;
  if (known) {
    if (isFront(u) || (ONLY[known.by] && !ONLY[known.by].test(path))) return null;
    return { to: known.to, url: u.href, by: known.by, sure: says ? 3 : 2 };
  }
  // "Reserve" at the front of their own website only leads further down the same page.
  return says && own.includes(u.hostname) && (u.pathname !== '/' || u.search) ? { to: says, url: u.href, sure: 1 } : null;
}
/** Whether an address was made to be taken for one of those services: it has one's name in it, in front of somebody else's. */
export const pretends = ({ username, hostname }) => { const parts = hostname.split('.'), is = host => KNOWN.some(s => s.host.test(host)); return !is(hostname) && (is(username) || parts.some((_, i) => i > 1 && is(parts.slice(0, i).join('.')))); };
/** One of each, the surest, and of two that are just as sure the one that comes first. */
export const best = ways => ['order', 'table', 'spot', 'reserve'].map(to => ways.filter(w => w.to === to).reduce((a, b) => a && a.sure >= b.sure ? a : b, null)).filter(Boolean);
/** Whether something that calls itself one of those is one. It's for whoever gets it from somebody who reads strangers' pages, and doesn't take their word for it (server/card.mjs). */
export function isWay({ to, url, by }, own) {
  let u, path; try { u = new URL(url); path = decodeURIComponent(u.pathname + u.search); } catch { return false; } if (u.href !== url || u.protocol !== 'https:' || u.username || u.password || u.port || /:\/\//.test(path)) return false;
  const known = KNOWN.find(s => s.host.test(u.hostname)); return known ? to === known.to && by === known.by : by === undefined && ['order', 'table', 'spot'].includes(to) && own.includes(u.hostname);
}
/** The address of one evening at a service that sells its tickets or takes its sign-ups, or null. A show's page is on the place's own website or on one of those, and nowhere else. */
export function soldAt(url) {
  let u; try { u = new URL(url); } catch { return null; } const known = KNOWN.find(s => s.host.test(u.hostname));
  return known && !isFront(u) && (!ONLY[known.by] || ONLY[known.by].test(u.pathname)) && isWay({ to: 'spot', url: u.href, by: known.by }, []) ? u.href : null;
}
/** What a map calls a place's website and isn't the place's own. All of them ask programs to stay away. */
const LISTS = /(?:^|\.)(?:yelp|facebook|fb|instagram)\.(?:com|me)$/;
/** A website that can be a place's own and be read for its card, or null. It has an ordinary name, and no port, no user and no number for an address. The rule says the same (r4-cards-own-sites), but there one odd one stops the call for all eight. */
export const ownSite = site => { let u; try { u = new URL(site); } catch { return null; } u.hash = ''; return /^https?:\/\/[a-z0-9.-]+\.[a-z][a-z0-9-]*\//.test(u.href) && !LISTS.test(u.hostname) ? u : null; };
/** What the phone gets to hear of them. */
export const linksOf = (ways, eats) => best(ways.map(w => w.to === 'reserve' ? { ...w, to: eats ? 'table' : 'spot' } : w)).map(({ to, url, by }) => ({ to, url, ...(by && { by }) }));

/** The other countries that dial +1, and what's dear to call. A place somebody walks to has none of these, and the old trick with a missed call does. */
const FAR = /^(?:242|246|264|268|284|345|441|473|649|658|664|721|758|767|784|809|829|849|868|869|876|900)$/;
/** A phone number in the three parts people read it in, or null. It's a US one and nothing else: no extension, no star or hash, no pause, and no word somebody could dial. 555 is nobody's, except for the hundred numbers that stories use. */
export function numberOf(text) {
  if (typeof text !== 'string' || text.length > 30 || !/^\s*\+?[\d\s().\u00a0\u2010-\u2013-]+$/.test(text)) return null;
  const [, a, b, c] = /^1?([2-9]\d\d)([2-9]\d\d)(\d{4})$/.exec(text.replace(/\D/g, '')) ?? []; if (!a || /11$|^555$/.test(a) || /11$/.test(b) || b === '976' || FAR.test(a) || (b === '555' && !c.startsWith('01')) || /^(\d)\1+$/.test(b + c)) return null;
  return [a, b, c];
}
/** Whether something is one of those. For whoever gets it from somebody who reads strangers' pages (server/card.mjs), as `isWay` is. */
export const isNumber = v => Array.isArray(v) && v.length === 3 && v.every(p => typeof p === 'string') && String(numberOf(v.join(''))) === String(v);
