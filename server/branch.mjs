// Whose a page is. Some websites speak for several places: a chain, a festival, or a film society with three theaters. Then what's on, the hours and the number only count here when the page is ours, or when a show says itself that it's here.
// A card that says nothing is right, and one with another branch's shows sends somebody to a theater where that film isn't on.
import { saysWhen } from '../model/make/when.mjs';
import { NEAR, isHere, sameTown, spotOf, townOn } from './data.mjs';
import { away } from './hours.mjs';

/** What a link to all of them says, and where the page of one of them is. "Venues" are mostly the halls of one house. */
const ALL = /^(?:(?:all|our|other|find|the|view|see|more|choose|select|change|theat(?:er|re)|cinema|venue) )*(?:locations|venues|theat(?:er|re)s|cinemas|branches)$/i;
const ONE = /\/(?:our-|all-)?(?:locations?|venues?|theat(?:er|re)s|cinemas|branches)\/([^/]+)\/?$/i, HALLS = /\bvenues$/i, HALL = /\/(?:our-|all-)?venues?\/[^/]+\/?$/i;
/** Whose address nobody walks to, a line about one of those, and a map, where an address can lead and still be theirs. */
const OFFICE = /^(?:\w*Organization|\w*Group|Corporation|WebSite|WebPage|Brand)$/, LETTERS = /\b(?:p\.? ?o\.? ?box|mailing|offices?|headquarters|corporate)\b/i, MAP = /(?:^|\.)(?:google|apple|mapquest|bing|waze)\.|^goo\.gl$/i;
/** What stands in anybody's links, and doesn't tell one place from another. */
const ANYBODYS = new Set('a about accessibility account all and at bar book booking box buy calendar careers cart cinema cinemas city coming concessions contact current daily day default details dining directions drink drinks event events faq faqs feed film films find finder food for form forms free from full gift grid group groups help history home hours htm html in index info information inquiries inquiry jobs list listing listings live location locations login main map maps me menu menus month monthly more movie movies near nearby news next now of office on online open order our overview page pages parking parties party past php playing policies policy private program programs rent rental rentals reservations room rooms safety schedule screening screenings search season seating series show showing shows showtimes soon special specials specs store support team technical the theater theaters theatre theatres this ticket tickets to today tomorrow tonight tour tours upcoming us venue venues view visit week weekend weekly welcome what where www your'.split(' '));
/** More of them than any website has, so that no page can make this slow. */
const BRANCHES = 300, TOWNS = 12;
const wordsOf = s => s.toLowerCase().match(/[\p{L}\p{N}]+/gu) ?? [], telling = s => wordsOf(s).filter(w => !ANYBODYS.has(w) && !/^\d{1,2}$/.test(w)), spelled = s => ` ${wordsOf(s).join(' ')} `, squashed = s => wordsOf(s).join('');
const bare = u => u.replace(/^https?:\/\/(?:www\.)?|[?#].*$|\/$/g, ''), where = u => { const { pathname, search } = new URL(u); return `${pathname} ${search}`; }, below = (u, top) => u === top || u.startsWith(`${top}/`), all = (list, test) => list.length > 0 && list.every(test);

/** The branches a page leads to, with what their links say: "Kite Hill, OR", or /locations/kite-hill. */
const branchesOn = page => page.links.flatMap(({ words, url }) => { const { pathname } = new URL(url), slug = ONE.exec(pathname)?.[1] ?? '', town = townOn(words)?.town; return town || telling(slug).length ? [{ at: bare(url), url, hall: !town && HALL.test(pathname) && slug.replace(/-/g, ' '), said: `${words} ${pathname.split('/').filter(Boolean).at(-1) ?? ''}` }] : []; });
/** The towns that stand in a page's addresses. One that leads to another website is that website's, and one beside a date is where somebody plays. */
function townsOn(page, own) {
  const others = new Set(page.leads.filter(([, to]) => { const { protocol, host } = new URL(to); return /^https?:$/.test(protocol) && !own.includes(host) && !MAP.test(host); }).map(([i]) => i)), dated = l => l.length < 90 && saysWhen(l);
  return page.lines.flatMap((l, i) => /\b\d{5}\b/.test(l) && !LETTERS.test(`${page.lines[i - 1] ?? ''} ${l}`) && !others.has(i) && !page.lines.slice(Math.max(0, i - 3), i + 4).some(dated) ? townOn(l)?.town ?? [] : []);
}
/** The town and the state in a page's title: "Movie times in Kite Hill, OR", or "The Lantern Heron Park, OR". A title is no address, so what's left without our name has to look like a town. */
function titled(title, name) {
  const at = title.split(/\s[|\u2010-\u2015\u2022\u00b7-]\s/).map(townOn).find(Boolean); if (!at?.town) return at ?? null; const mine = wordsOf(name), left = at.town.replace(/^.*\bof\s/i, '').split(' '); while (left.length && mine.includes(wordsOf(left[0])[0])) left.shift();
  return { ...at, town: left.length && left.length < 5 && left.every(w => /^\p{Lu}/u.test(w)) && telling(left.join(' ')).length === left.length ? left.join(' ') : null };
}

/** What's known of one website's branches while its pages are read. `inside` says of one of its things whether it belongs to a show or a person (cards.mjs). `townOf` knows the town and the state of an area, and is only asked when a website makes it matter. */
export function createBranches({ name, area, site, own, townOf, inside }) {
  const { pathname, search, host } = new URL(site), sub = host.startsWith('www.') || host.split('.').length < 3 ? '' : squashed(host.split('.')[0]), brand = squashed(own[0].split('.').slice(0, -1).join(' ')), called = telling(name).filter(w => !brand.includes(w)), slug = [...telling(pathname), ...telling(search).filter(w => called.includes(w))].filter(w => !brand.includes(w));
  const known = new Map(), towns = [], offices = [], points = [], sure = [], mapped = telling(pathname).length ? [bare(site)] : []; let town = null, state = null, asked = false, exact = false, list = null, halls = false, title = null, home = false;
  const add = (to, t) => { if (t && to.length < TOWNS && !to.some(o => sameTown(o, t))) to.push(t); }, branchAt = u => { for (let at = u; at.includes('/'); at = at.slice(0, at.lastIndexOf('/'))) if (known.has(at)) return known.get(at); return null; };
  // What follows from all of that, and is worked out again whenever something was added.
  let several = false, here = { area, state, towns: [] }, mine = null, clear = true; const inTown = s => here.towns.some(t => spelled(s).includes(spelled(t)));
  function settle() {
    // A house with three halls is one place, unless it's one of the halls we ask about. A hall that's called like our town is a branch.
    const them = [...known.values()], house = called.every(w => title?.includes(w)) && them.every(b => b.hall && !(town && sameTown(b.hall, town)));
    several = ((known.size > 1 || halls) && !house) || towns.length > 1 || points.length > 1 || (list !== null && !home);
    // The weather service often says the town next door. So on a website with just one address that one's town is ours, unless it knows the other one as well.
    const only = towns.length ? towns : offices; here = { area, state, towns: [...(town ? [town, ...towns.filter(t => sameTown(t, town))] : []), ...sure, ...(several || exact || only.length !== 1 ? [] : only)] };
    // Ours is the one the map leads to, or the only one in our town, or the only one with a word of our name in it.
    const near = them.filter(b => inTown(b.said)), often = new Map(); for (const b of them) for (const w of b.words) often.set(w, (often.get(w) ?? 0) + 1);
    const fit = (near.length ? near : them).filter(b => called.some(w => b.words.has(w) && often.get(w) === 1)); mine = mapped.map(branchAt).find(Boolean) ?? (near.length === 1 ? near[0] : fit.length === 1 ? fit[0] : null);
    clear = them.length < 2 || near.length === 1;   // a town doesn't tell three theaters in it from each other
  }
  /** Somewhere else by its state or its point on the map, and not just by what its town is called. */
  const wrong = spot => isHere(spot, here) === false && isHere({ ...spot, town: null }, here) === false;
  /** True for a page of ours, false for another branch's, and null for one that speaks for all of them or doesn't say. */
  function isOurs(page) {
    const at = bare(page.url), path = where(page.url), itself = inTown(path) || (slug.length > 0 && slug.every(w => wordsOf(path).includes(w)));
    // The first shop's address stands on every page of some chains. So one in another town than the page is called after says nothing about the page, and neither does one beside an address in our town.
    const doors = page.doors.filter(d => !itself || !d.town || inTown(d.town)), other = page.towns.some(inTown) && !doors.some(d => d.town && inTown(d.town)) ? null : false;
    if (all(doors, wrong)) return other; if (mapped.some(top => below(at, top))) return true;
    const it = several ? branchAt(at) : null; if (it && mine) return it === mine; if (all(doors, d => d.geo && isHere(d, { area }))) return true; if (it) return inTown(it.said) ? null : false;
    if (itself || (sub.length > 3 && [name, ...here.towns].some(w => squashed(w).includes(sub)))) return true;
    const title = isHere(page.called, here), says = doors.map(d => isHere(d, here)); if (title === false) return false; if (all(says, is => is === false)) return other; return (title || all(says, Boolean)) && clear ? true : null;
  }
  const spotAt = show => show.spot ?? townOn(show.address ?? '') ?? townOn(show.where ?? '');
  async function ask(spots) { if (asked || !spots.some(s => !isHere(s, { area }))) return; asked = true; ({ town = null, state = null } = await townOf(area).catch(() => null) ?? {}); }
  return {
    isOurs, get several() { return several; }, /** The page of ours, and where all of them are to choose from. */ get ours() { return mine?.url ?? null; }, get choice() { return list; },
    /** Whether a link leads to another branch. */
    isOther(url) { const it = several ? branchAt(bare(url)) : null; return it !== null && it !== mine && (mine !== null || !inTown(it.said)); },
    /** Whether a show is here by what it says of its place: true, false, or null when it doesn't say enough. */
    isAt(show) {
      const spot = spotAt(show), words = telling(show.where ?? '').filter(w => !brand.includes(w)), theirs = words.length > 0 && [...known.values()].some(b => b !== mine && words.every(w => b.words.has(w))) && !(mine && words.every(w => mine.words.has(w))); if (several && theirs) return mine ? false : null;
      const is = isHere(spot, here) ?? (several && show.where && inTown(show.where) ? true : null); return is && !clear && !(spot?.geo && isHere(spot, { area })) ? null : is;
    },
    /** Hears where the shows of a page are. */
    async hear(shows) { const spots = shows.map(spotAt).filter(Boolean); if (!spots.length) return; await ask(spots); exact ||= Boolean(town) && spots.some(s => s.town && sameTown(s.town, town)); settle(); },
    /** Hears of a page that was just read. */
    async learn(page) {
      if (mapped.length && page.asked === site && telling(new URL(page.url).pathname).length) mapped.push(bare(page.url));   // the map's own page for this place, where it has moved to
      const things = page.things.filter(t => (t.is.address || t.is.geo) && !inside(t)).map(t => ({ ...spotOf(t.is, page.things.find), office: all(t.types, k => OFFICE.test(k)) })).filter(s => s.town || s.state || s.geo);
      page.doors = things.filter(s => !s.office); page.towns = townsOn(page, own); page.called = titled(page.title ?? '', name);
      title ??= wordsOf(page.title ?? ''); for (const l of page.links) if (ALL.test(l.words)) { if (HALLS.test(l.words) && !/location/i.test(l.url)) halls = true; else list ??= l.url; }
      for (const b of branchesOn(page)) { const had = known.get(b.at); if (!had && known.size >= BRANCHES) continue; known.set(b.at, { at: b.at, hall: had ? had.hall && b.hall : b.hall, url: had && !had.url.includes('?') ? had.url : b.url, said: had ? `${had.said} ${b.said}`.slice(0, 500) : b.said, words: new Set([...had?.words ?? [], ...telling(b.said)]) }); }
      for (const d of page.doors) { add(towns, d.town); if (d.geo && points.length < TOWNS && !points.some(p => away(p, `${d.geo.latitude},${d.geo.longitude}`) < NEAR)) points.push(d.geo); } for (const t of page.towns) add(towns, t); for (const s of things) if (s.office) add(offices, s.town);
      settle(); await ask([...things, ...(page.called ? [page.called] : []), ...(page.towns.length || several || list || halls || known.size > 1 ? [null] : [])]); settle();
      if (isOurs(page)) { home ||= new URL(page.url).pathname === '/'; for (const d of page.doors) if (!wrong(d)) add(sure, d.town); settle(); }
    },
  };
}
