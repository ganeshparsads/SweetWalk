// What a place's own website says about when it's open, what it sells and what's on, for a card. Plain code reads it, three pages at most, and no model has a say in it.
// The number to ask for a table at comes from the same pages. Which three those are goes by what their links are called. This runs where strangers' pages are read, so whoever keeps a card (shelf.mjs) looks through all of it again.
import { both, count, dayOf, sameShow, showsIn } from '../agent/dated.mjs';
import { linksOf, numberOf, soldAt } from '../agent/links.mjs';
import { EATEN } from '../agent/kinds.mjs';
import { menuOn, toMenu } from '../agent/menu.mjs';
import { DAYS } from '../agent/shapes.mjs';
import { createBranches } from './branch.mjs';
import { NEAR, calendarIn, dataOf, eventsIn, needsZone, pressIn } from './data.mjs';
import { away as farFrom, awayIn, ownHours, spans } from './hours.mjs';
import { walk } from './visible.mjs';
import { shopAt } from './yes.mjs';

const PAGES = 3, SHOWS = 40, LONGEST = 300, NONE = { all: [], lost: 0, long: false, ahead: 0, many: 0, weekly: false };

const says = l => `${l.words} ${new URL(l.url).pathname}`.replace(/[-_/]+/g, ' '), bare = u => u.replace(/^https?:\/\/(?:www\.)?|[?#].*$|\/$/g, '');
const HOURS = /\bhours\b/i, VISIT = /\b(?:visit|contact|locations?|about|find us)\b/i, CALENDAR = /\b(?:calendar|shows|showtimes|what'?s on|tickets|schedule|line ?up|concerts?|performances?|programs?|exhibitions?|on view)\b/i, EVENTS = /\bevents?\b/i;
/** A restaurant's "events" are often somebody's wedding. */
const NOT = /\b(?:private|cater\w*|host|past|archives?|rentals?|part(?:y|ies)|weddings?|book (?:an|your)|gift|refunds?|groups?|submit|jobs|careers?)\b/i;
/** Where all of what's on is: "Shows", "See all events", or an address that ends in one of those words. A link to one evening has them in it too, "Tickets for Side B" at /shows/side-b, and that's not it. */
const toCalendar = links => {
  const fit = links.filter(l => !NOT.test(says(l))), all = fit.filter(l => l.words.split(' ').length < 4 || /\b(?:all|upcoming|full|our)\b/i.test(l.words)), end = l => new URL(l.url).pathname.split('/').filter(Boolean).at(-1)?.replace(/[-_]+/g, ' ') ?? '', short = fit.filter(l => end(l).split(' ').length < 4);
  return all.find(l => CALENDAR.test(l.words)) ?? all.find(l => EVENTS.test(l.words)) ?? short.find(l => CALENDAR.test(end(l))) ?? short.find(l => EVENTS.test(end(l))) ?? null;
};
const toHours = links => links.find(l => HOURS.test(says(l))) ?? links.find(l => VISIT.test(says(l))) ?? null;

const PRESS = 'tribe/events/v1/events', MONTH = 30;
/** Where the calendar many WordPress websites have answers programs, when a page was made with it. */
function pressAt(html, url) {
  if (!/\btribe-events|the-events-calendar/i.test(html)) return null; const tag = /<link\b[^>]{0,300}\bapi\.w\.org[^>]{0,300}>/i.exec(html)?.[0] ?? '';
  try { return new URL(PRESS, new URL(/\bhref=["']([^"']{1,200})["']/i.exec(tag)?.[1] ?? '/wp-json/', url)).href; } catch { return null; }
}
/** It gets a month, in order, so whether its list goes on after the days that matter can be seen. Everybody else's calendar is asked for as it is. */
const from = (url, day) => bare(url).endsWith(PRESS) ? `${url.split('?')[0]}?${new URLSearchParams({ ends_after: `${day} 00:00:00`, starts_before: `${dayOf(count(day) + MONTH)} 00:00:00`, per_page: 50 })}` : url;
/** A calendar of theirs as a file, if a page links to one. */
const fileOn = (page, own) => page.leads.map(([, to]) => to.replace(/^webcal:/, 'https:')).find(to => /\.ics(?:$|\?)|[?&](?:outlook-)?ical=1\b/i.test(to) && own.includes(new URL(to).host)) ?? null;

/** What another number on a page is for: a fax, a wedding, a present, a job, or somebody who has nothing to do with tables. */
const NOT_ASKED = /\bfax|\bcater|\bprivate\b|\bevents?\b|\bpart(?:y|ies)\b|\bwedding|\bgift|\bcareer|\bjobs?\b|\bhiring|\bpress\b|\bmedia\b|\bwholesale|\bcorporate|\bdeliver|\bemergenc|\bafter hours\b|\blost\b|\bdonat|\bpowered by\b|\bweb ?site by\b/i;
/** They say that they read texts, right beside the number. "Text JOIN to" is somebody's list. */
const TEXTS = /\b(?:call|phone) ?(?:or|and|\/|&) ?text\b|\btext ?(?:or|and|\/|&) ?call\b|\btext(?: us)?(?: at| on)?:? ?\+?[\d(]/i, NO_TEXTS = /\b(?:no|not|never|cannot|unable)\b|n['\u2019]t\b/i;
const DOORS = /^(?:all |our |other |find |the |view )*(?:locations|restaurants|shops|stores)$/i, ELSE = /^(?:Person|Offer|JobPosting|Review|ContactPoint|Festival|\w*Event)$/, isElse = t => { for (let u = t, n = 0; u && n < 20; u = u.up, n++) if (u.types.some(k => ELSE.test(k))) return true; return false; };
/** The one number somebody asks at, { number, texts }, or null. It's a link that dials, or what they tell programs. With several, or with several doors and `root` for the page of all of them, nobody knows which number is this door's, unless their data says where the door is. */
export function callOn(pages, area, root = false) {
  const linked = new Map(), told = new Map(), here = new Set(), add = (all, n, texts) => { const k = n.join('-'); all.set(k, { number: n, texts: all.get(k)?.texts || texts }); };
  for (const p of pages) {
    for (const [i, to] of p.leads) {
      const [, way, what] = /^(tel|sms):(?:\/\/)?([^?;&]*)$/i.exec(to) ?? []; if (!way) continue; let n; try { n = numberOf(decodeURIComponent(what)); } catch { continue; } if (!n) continue;
      // A bare number stands under what it's for.
      const line = p.lines[i] ?? '', about = /[a-z]{3}/i.test(line) ? line : `${p.lines[i - 1] ?? ''} ${line}`; if (NOT_ASKED.test(about.slice(0, 300))) continue;
      add(linked, n, way.toLowerCase() === 'sms' || (TEXTS.test(line) && !NO_TEXTS.test(line) && line.replace(/\D/g, '').includes(n.join(''))));
    }
    for (const t of p.things) if (typeof t.is.telephone === 'string' && !isElse(t)) { const n = numberOf(t.is.telephone), geo = p.things.find(t.is.geo); if (!n) continue; add(told, n, false); if (geo?.latitude && farFrom(geo, area) < NEAR) here.add(n.join('-')); }
  }
  const all = new Map([...told, ...linked]), many = root && pages.some(p => p.links.some(l => DOORS.test(l.words))), one = here.size === 1 ? [...here][0] : all.size === 1 && !many ? [...all.keys()][0] : null; if (!one) return null;
  const { number, texts } = all.get(one); return { number, ...(texts && { texts }) };
}

/** What was known of the calendar when it was found, on a website that speaks for several places: that all of it is ours, or that only what says it's here is. It goes along with its address, because the next day nothing else is read. */
const OURS = '#ours', SHARED = '#shared';
/** Everything one website says. `open` gets one of its pages (reader.mjs), `zoneOf` knows the zone of an area and `townOf` its town and state, and `calendar` is where what's on was found before: then nothing else is read. Null when nobody could read it.
 *  Times are minutes from the midnight that `day` begins with, on the clock of the place. */
export async function readCard({ name = '', area, site, calendar = '', day }, open, zoneOf = async () => null, days = DAYS, townOf = async () => null) {
  const { pathname } = new URL(site), shop = shopAt(site), own = [shop, `www.${shop}`], first = count(day), how = { names: [name, pathname.split('/').filter(Boolean).at(-1)?.replace(/[-_]/g, ' ')].filter(Boolean), root: pathname === '/', n: days.shows }, branches = createBranches({ name, area, site, own, townOf, inside: isElse }), [found, mark = ''] = calendar.split(/(?=#)/);
  const ours = u => { try { const to = new URL(u); return to.protocol === 'https:' && own.includes(to.host) && to.href.length <= LONGEST ? to.href : null; } catch { return null; } };
  let read = 0; const look = async url => {
    read++; const { url: at, kind, text } = await open(url); if (text === undefined) return null; if (!/html|plain/.test(kind)) return { url: at, kind, text };
    const page = walk(text, { url: at, own, plain: /plain/.test(kind), cells: true }); Object.assign(page, { asked: url, url: at, things: dataOf(page), press: pressAt(text, at), title: /<title\b[^>]{0,200}>([^<]{0,300})/i.exec(text)?.[1] }); await branches.learn(page); return page;
  };
  const elsewhere = [];   // the shows that one of their pages knows to be at another place
  let home = null, front = null;   // the first page, and the one that's read for this place, which is another one when that only leads to ours
  /** Whether all of a page or file is ours. One that doesn't say is, unless the website speaks for several. A link that's only on our own page leads to more of ours. */
  function isTied(page) {
    if (mark === SHARED) return false; const is = page.kind ? null : branches.isOurs(page); if (is !== null) return is; if (mark) return true; if (front !== home && [front, home].map(p => p.leads.some(([, to]) => to === page.asked)).join() === 'true,false') return true; return !branches.several && (!home || branches.isOurs(home) !== false);
  }
  /** What's on by one page or file of theirs. `called` says that it's all of their calendar, and not only what they put on their front page. */
  async function onIt(page, called) {
    const { n } = how, sums = page.kind ? [/calendar/.test(page.kind) ? calendarIn(page.text, day, n, { zone: await zoneOf(area) }) : pressIn(page.text, day, n), NONE] : [eventsIn(page.things, day, n, { zone: needsZone(page.things) ? await zoneOf(area) : null, own }), showsIn(page, day, n)];
    if (!sums[0] || !sums.some(s => s.many)) return null; await branches.hear(sums.flatMap(s => s.all));
    const tied = isTied(page), { all, whole, gone } = both(...sums, { ...how, where: { tied, isAt: branches.isAt } }); elsewhere.push(...gone); if (!all.length && !page.kind && branches.isOurs(page) === false) return null;
    const rows = all.slice(0, SHOWS).map(r => { const url = ours(r.url) ?? (r.url?.length <= LONGEST ? soldAt(r.url) : null), ends = r.at !== null && r.ends !== null ? r.ends + (r.ends <= r.at ? 1440 : 0) : null; return { name: r.name, day: count(r.day) - first, ...(r.at !== null && { at: r.at }), ...(ends !== null && ends - r.at < 841 && { ends }), ...(r.cents !== undefined && { cents: r.cents }), ...(url && { url }), ...(r.state && { state: r.state }) }; });
    return { all: rows, ...(whole && called && new URL(page.url).pathname !== '/' && all.length <= SHOWS && { whole }), url: page.url, mark: !tied ? SHARED : branches.several ? OURS : '' };
  }
  const told = on => ({ ...(on && (on.all.length || on.whole) && { on: { all: on.all, ...(on.whole && { whole: true }) } }), ...(on && on.url.length + on.mark.length <= LONGEST && { calendar: on.url.split(PRESS)[0] + (on.url.includes(PRESS) ? PRESS : '') + on.mark }) });
  if (found) { const page = await look(from(found, day)); return page && told(await onIt(page, true)); }

  /** Where a page leads to, and what's on by its own words. Another branch's page is no place to look for ours. */
  const plan = async page => {
    const links = page.links.filter(l => !branches.isOther(l.url)), menu = toMenu(links)?.url, shows = toCalendar(links), when = toHours(links), list = page.press ? from(page.press, day) : shows?.url ?? fileOn(page, own), seen = await onIt(page, !list);
    return { menu, shows, when, list, seen, venue: Boolean(page.press) || (shows && CALENDAR.test(says(shows))) || (seen?.all.length ?? 0) > 2 };
  };
  home = front = await look(site); if (!front?.lines) return null;
  const place = { name, area }, pages = new Map([[bare(front.url), front]]); let to = await plan(front); const early = to;
  // Where there are several, the page of ours comes before any other. Somebody who only wants to eat finds the same menu at each of them, so just for shows the list of all of them is read to find it.
  for (let u; branches.several && branches.isOurs(front) !== true && read < PAGES && (u = branches.ours ?? (to.venue && to.seen ? branches.choice : null)) && !pages.has(bare(u));) { const page = await look(u); pages.set(bare(u), page); if (page?.lines && branches.isOurs(page)) { front = page; to = await plan(front); } }
  const { shows, when, list, seen, venue } = to, menu = to.menu ?? early.menu;
  // Where people go for what's on, that comes first, and anywhere else what there is to eat. Hours come before the other one of the two, unless they're on the front page.
  const had = ownHours([front], day, place)?.week;
  const next = async (...urls) => { const fresh = [...new Set(urls.filter(u => u && !pages.has(bare(u))))].slice(0, PAGES - read); for (const u of fresh) pages.set(bare(u), null); await Promise.all(fresh.map(async u => { pages.set(bare(u), await look(u)); })); return pages.get(bare(urls[0] ?? '')) ?? null; };
  let calendarPage, on = null; const file = p => (p?.lines && fileOn(p, own)) || fileOn(front, own);
  if (venue) {
    calendarPage = await next(list, had ? null : when?.url); on = calendarPage && await onIt(calendarPage, true);
    // One that gave nothing, or no hours, may have it in another way: as a page if it was asked as a program, or as a file.
    if (!on || on.all.filter(r => r.at === undefined).length * 2 > on.all.length || !on.all.length && !on.whole) { const other = front.press && !calendarPage ? shows?.url : file(calendarPage), more = other && await next(other), better = more && await onIt(more, true); if (better && (better.all.length || better.whole)) on = better; }
    await next(menu, when?.url);
  } else { await next(menu, had ? list : when?.url, list, when && HOURS.test(says(when)) ? when.url : null); calendarPage = list && pages.get(bare(list)); on = calendarPage ? await onIt(calendarPage, true) : null; }
  // The front page may only have left out what the calendar says about where a show is.
  if (!on?.all.length && !on?.whole) { const said = (branches.several ? await onIt(front, !list) : seen) ?? (early.seen?.all.length ? early.seen : on); if (!on || !said?.all.some(r => elsewhere.some(o => sameShow(o, { ...r, day: dayOf(first + r.day) })))) on = said; }

  // What a page of another branch says is about another door. With a page of our own, so is what stands on the one for all of them.
  const isTheirs = p => branches.isOurs(p) === false || (p !== front && p === home) || (branches.isOurs(p) === null && branches.isOurs(home) === false), words = [...pages.values()].filter(p => p?.lines && !isTheirs(p)), hours = ownHours(words, day, place), open_ = hours && spans(hours, day, days.hours), eaten = menu && pages.get(bare(menu)), food = (words.includes(eaten) && menuOn(eaten, { called: true, url: eaten.url, name, asked: EATEN })) || (words.includes(front) && menuOn(front, { called: /menu/i.test(front.url), url: front.url, name, asked: EATEN })) || null, ways = linksOf(words.flatMap(p => p.ways), Boolean(food || menu)).filter(w => w.url.length <= LONGEST), call = callOn(words, area, how.root && front === home);
  // Where people go for the evening, hours that end by six and that most of the shows aren't in are the office's.
  const timed = (on?.all ?? []).filter(r => r.at !== undefined && r.state !== 'off'), outside = timed.filter(r => !open_?.some(([a, b]) => r.day * 1440 + r.at >= a && r.day * 1440 + r.at < b)), office = venue && open_?.every(([, to]) => to % 1440 > 0 && to % 1440 <= 1080) && outside.length > 1 && outside.length * 2 > timed.length;
  const away = !open_ && awayIn(hours, day, days.hours);   // the map doesn't know about their holidays
  // Somebody who still has shows ahead hasn't closed for good, whatever an old notice says.
  const gone = hours?.gone && !on?.all.length;
  // Where people find the menu and all of what's on, so that nobody has to look for it from the front page. It's never the front page itself, one that didn't open, or another branch's.
  const page = u => { const its = u && ours(u), k = its && bare(its), read_ = k && pages.get(k); return its && k !== bare(home.url) && (!pages.has(k) || read_) && !(read_?.lines && isTheirs(read_)) ? its : null; }, [eats, lists] = [page(menu), page(shows?.url ?? early.shows?.url)], leads = { ...(eats && { menu: eats }), ...(lists && { shows: lists }) };
  return { ...(open_ && !office && { hours: { open: open_ } }), ...(gone && { gone }), ...(away && { away }), ...(food && { menu: food }), ...(ways.length && { ways }), ...(Object.keys(leads).length && { pages: leads }), ...(call && { call }), ...told(on) };
}

/** Whoever is late is read to the end all the same, and comes along the next time somebody asks for it. So one slow website keeps nobody waiting, and none is opened twice. */
export const LATE = { late: true };
/** Carries out detour.cards.read for a few websites side by side. `parts` says for each whether all of it is wanted, from its front page on, or only what's `on`, and then `pages` has where that was the last time. */
export function createCards({ reader, zoneOf, townOf, patience = 6000, soon = 2500, kept = 3600_000 }) {
  const reading = new Map();
  return async ({ day, names, areas, sites, pages, parts, own_hosts, addresses, your_network }) => {
    if ([names, areas, pages, parts].some(all => all.length !== sites.length) || own_hosts.length !== addresses.length) throw new Error("That isn't how to ask for it");
    const hosts = Object.fromEntries(own_hosts.map((host, i) => [host, addresses[i]])); let timer; const pause = new Promise(ok => { timer = setTimeout(ok, soon, LATE); });
    const all = sites.map((site, i) => {
      const asked = { name: names[i], area: areas[i], site, calendar: parts[i] === 'on' ? pages[i] : '', day }, key = JSON.stringify(asked); if (reading.has(key)) return reading.get(key); const shop = shopAt(site);
      const work = readCard(asked, reader.website({ hosts: Object.fromEntries([shop, `www.${shop}`].filter(h => Object.hasOwn(hosts, h)).map(h => [h, hosts[h]])), your_network, signal: AbortSignal.timeout(patience) }), zoneOf, DAYS, townOf).catch(() => null);
      reading.set(key, work); work.then(() => setTimeout(() => reading.delete(key), kept).unref()); return work;
    });
    try { return await Promise.all(all.map(work => Promise.race([work, pause]))); } finally { clearTimeout(timer); }
  };
}
