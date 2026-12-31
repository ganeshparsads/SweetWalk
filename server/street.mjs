// A street that doesn't exist, so the runner has somewhere to practise. Seven places with their own websites, on names that
// can never be real, because the internet keeps `.example` out of use. This table is the only way to reach them.
// Between them they say when they're open, what's on the menu and what's on in the ways real websites do, so the cards (cards.mjs) can be tried without the internet.
import { dollars } from '../agent/receipt.mjs';
/** Every half hour from the first to the last. */
const minutes = t => Number(t.slice(0, 2)) * 60 + Number(t.slice(3)), halves = (first, last) => Array.from({ length: (minutes(last) - minutes(first)) / 30 + 1 }, (_, i) => { const m = minutes(first) + i * 30; return `${String(Math.floor(m / 60)).padStart(2, '0')}:${m % 60}`; });
const WEEK = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'], named = days => days.map(d => `https://schema.org/${WEEK[d]}`);
// `tells` is what a front page says to programs about its hours, and `holidays` the days that are different. `on` is what's on in a week, and `calendar` how they publish that: in blocks for programs, in WordPress's calendar, or as a file. All of them say it in words, too.
// `ways` are links the way real shops have them. `holds` is what somebody can hold there without paying, and when. Some of those times are always `gone`, so that can be seen.
const SHOPS = {
  'luckyfold.example': {
    name: 'Lucky Fold', line: 'Dumplings, folded by hand since 1987.', hours: 'Tuesday to Sunday, 11 to 9. Closed Mondays.', phone: '(503) 555-0142',
    ways: [['Order online', './order'], ['Book a table', './tables']], holds: { what: 'a table', days: [0, 2, 3, 4, 5, 6], at: halves('11:15', '20:15'), gone: ['13:45', '18:15'] },
    sells: { dumplings: 950, 'chili crisp wontons': 1100, 'jasmine tea': 350, 'a fortune cookie': 150, 'a candle': 1800 },
    tells: { '@type': 'Restaurant', openingHoursSpecification: { '@type': 'OpeningHoursSpecification', dayOfWeek: named([2, 3, 4, 5, 6, 0]), opens: '11:00', closes: '21:00' } }, holidays: [['12-24', '11:00', '15:00'], ['12-25'], ['12-31', '11:00', '15:00'], ['01-01']],
    today: ['Today: chili crisp wontons, until they run out.', 'Soup is ginger and greens. The window seat is usually free after two.'],
    menu: [['Pork and chive dumplings', 950, 'steamed, with black vinegar', 'Dumplings'], ['Crab soup dumplings', 1250, 'hot broth inside, so bite with care', 'Dumplings'], ['Chili crisp wontons', 1100, 'pork, scallion, a lot of crunch', 'Dumplings'], ['Cold sesame noodles', 875, 'cucumber and peanuts', 'Noodles'], ['Dan dan noodles', 1300, 'ground pork, a lot of sesame', 'Noodles'], ['Ginger custard', 600, 'still warm', 'Sweets']],
    story: ["The first batch was folded on an ironing board, because the table hadn't come yet. The ironing board hangs by the till.", 'On Sundays you can watch us fold, and on slow Sundays you can help.'],
  },
  'cornermarket.example': {
    name: 'Corner Market', line: 'Fruit, herbs and whatever dinner is missing.', hours: 'Every day, 7 to 10.', tagged: 'Mo-Su 07:00-22:00',
    ways: [['Order ahead', './order']],
    sells: { lemons: 249, basil: 299, pasta: 199, persimmons: 325, dumplings: 899, 'a candle': 1800 },
    today: ['Today: the first persimmons of the winter, from the valley.', 'Basil came in this morning.'],
    story: ['Three families have run this shop, and all of them painted it green.', 'The shop cat is called Invoice. She sleeps on the flour.'],
  },
  'crumbandsons.example': {
    name: 'Crumb & Sons', line: 'Bread, buns and coffee.', hours: 'Wednesday to Sunday, from 7 until the bread is gone.',
    ways: [['Order online', './order'], ['Reserve', 'https://resy.com/cities/anywhere/venues/crumb-and-sons']], holds: { what: 'a table', days: [0, 3, 4, 5, 6], at: halves('07:15', '14:45'), gone: ['09:15', '12:45'] },
    sells: { bread: 750, 'cardamom buns': 450, coffee: 350, 'a whole cake': 3800 },
    tells: { '@graph': [{ '@type': 'WebSite', name: 'Crumb & Sons' }, { '@type': 'Bakery', name: 'Crumb & Sons', openingHours: ['We,Th,Fr 07:00-15:00', 'Sa-Su 07:00-14:00'] }] }, lists: true,
    today: ['Today: cardamom buns, out of the oven at three.', 'Rye is for Fridays.'],
    menu: [['Cardamom bun', 450, 'warm at three, gone by four'], ['Seeded rye', 850, 'Fridays only'], ['Brown butter pear tart', 575, 'by the slice'], ['Cheese and leek hand pie', 700, 'flaky, best eaten on the way']],
    story: ['There are no sons. It sounded better.', "The starter is older than the shop and has its own shelf. Please don't feed it."],
  },
  'twoscoops.example': {
    name: 'Two Scoops', line: 'Ice cream in small batches.', hours: 'Every day, noon to 10. Longer when it is hot.', visit: [['Monday &ndash; Friday', '12pm &ndash; 10pm'], ['Sat &amp; Sun', '12pm &ndash; 10pm']],
    ways: [['Order for pickup', './order']],
    sells: { 'ice cream': 450, 'a pint to take home': 1100 },
    today: ['Today: burnt honey and sea salt, one tub only.', 'Fig leaf is back on Saturday.'],
    menu: [['Burnt honey and sea salt', 450, 'one tub only'], ['Fig leaf', 450, 'tastes like shade'], ['Black sesame', 450, 'nutty and not too sweet'], ['Lemon sorbet', 400, 'sharp enough to wake you up']],
    story: ['We started with one freezer and two flavors, and an argument about which one was better.', 'The argument is still going. You can vote with a spoon.'],
  },
  'secondchapter.example': {
    name: 'Second Chapter', line: 'Used books, and a piano.', hours: 'Monday to Saturday, 10 to 7.',
    ways: [['Sign up', './poetry']], holds: { what: 'Poetry night', days: [1, 2, 3, 4, 5, 6], at: ['19:30'], gone: [] },
    sells: { 'a book': 900, 'a bag of books': 2400 },
    on: [{ name: 'Poetry night', days: [1, 2, 3, 4, 5, 6], at: '19:30', ends: '21:00', cents: 0 }], calendar: 'file',
    today: ['Tonight: poetry, doors at 7:30. Bring a cushion.', 'There is a piano by the travel shelf, and anyone may play it.'],
    story: ['Every book here has been somewhere else first. Some still have the train ticket in them.', 'Comma, the shop cat, sleeps in the window until noon.'],
  },
  'thekettle.example': {
    name: 'The Kettle', line: 'Music in an old tea house.', hours: 'Wednesday to Sunday, 5 pm to 2 am. Closed Monday and Tuesday.',
    ways: [['Get tickets', './tickets']],
    sells: { 'a lemonade': 400, 'a poster': 1200 },
    on: [{ name: 'Open Mic', days: [3], at: '19:00', cents: 0 }, { name: 'Priya Trio', days: [4], at: '20:00', ends: '22:30', cents: 1200 }, { name: 'Jo & the Slow Dogs', days: [5], at: '20:00', ends: '23:00', cents: 1500 }, { name: 'Side B', days: [6], at: '21:00', ends: '23:30', cents: 1500, state: 'sold' }, { name: 'Paper Boats', days: [0], at: '18:00', cents: 1000 }], calendar: 'press',
    today: ['Today: the stove is lit, and there is tea until the first song.', 'The balcony has the best sound and the worst chairs.'],
    story: ['The kettle came with the house. It still whistles in G.', 'The stage is made of old tea chests, and you can smell it when it rains.'],
  },
  'thecellar.example': {
    name: 'The Cellar', line: 'Comedy, one floor down.', hours: 'Thursday to Saturday, 6 pm to midnight.',
    ways: [['Get tickets', './tickets']],
    sells: { 'a bag of popcorn': 450, 'a poster': 1200 },
    tells: { '@type': 'ComedyClub', name: 'The Cellar', openingHoursSpecification: [4, 5, 6].map(d => ({ dayOfWeek: WEEK[d], opens: '18:00', closes: '00:00' })) },
    on: [{ name: ['Maya Live', 'Priya Says Sorry', 'Jo Can Explain'], days: [5, 6], at: '19:30', ends: '21:00', cents: 1800 }, { name: ['Jo Can Explain', 'Maya Live', 'Priya Says Sorry'], days: [5, 6], at: '21:45', ends: '23:15', cents: 1800, state: 'sold' }, { name: ['Sam Tries New Jokes', 'Everybody Gets Five Minutes'], days: [4], at: '20:00', ends: '21:30', cents: 500 }, { name: 'The Long Pause', days: [0], at: '19:00', ends: '20:30', cents: 1200, state: 'off' }], calendar: 'blocks',
    today: ['Today: popcorn with rosemary, made at six.', 'The front row is for people who like to be asked questions.'],
    story: ['It was a coal cellar first. The jokes about that are all taken.', 'Mind the third step. Everybody else has.'],
  },
};

const DAY = 86_400_000;
export { dollars };
const dialed = phone => `+1${phone.replace(/\D/g, '')}`;
/** The number a shop has on its website, the way it's dialed, or nothing. It's one of those that stories use, so nobody ever picks up. */
export const phoneOf = host => SHOPS[host]?.phone ? dialed(SHOPS[host].phone) : '';
/** Whether a shop is open at that moment on that day there, "2026-12-29" and "18:30", by the hours it has for programs. A holiday goes before the day of the week. */
export function isOpen(host, day, time) {
  const { tells, holidays = [] } = SHOPS[host] ?? {}, [holiday] = holidays.filter(([d]) => day.endsWith(d)), its = tells?.openingHoursSpecification; if (!its) return false;
  const [from, to] = holiday ? holiday.slice(1) : its.dayOfWeek.includes(named([new Date(`${day}T12:00:00Z`).getUTCDay()])[0]) ? [its.opens, its.closes] : []; return Boolean(from) && time >= from && time < to;
}
const plain = item => item.trim().toLowerCase().replace(/^(an?|the|some) /, ''), first = s => s[0].toUpperCase() + s.slice(1);
export const safe = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
/** The next `n` days from yesterday on, with what's on. Yesterday, because it's still going on where the sun sets late. */
const upcoming = (shop, now, n = 30) => Array.from({ length: n }, (_, i) => new Date(now - DAY + i * DAY)).flatMap(d => (shop.on ?? []).filter(s => s.days.includes(d.getUTCDay())).map(s => ({ ...s, name: [s.name].flat()[Math.floor(d / DAY / 7) % [s.name].flat().length], day: d.toISOString().slice(0, 10), date: d })));
const SHORT = { weekday: 'short', month: 'short', day: 'numeric', timeZone: 'UTC' }, twelve = t => `${minutes(t) / 60 % 12 | 0 || 12}${t.endsWith('00') ? '' : t.slice(2)}`, SAID = { sold: 'Sold out', off: 'Cancelled' };
/** What a front page says to programs, with the holidays of this winter. */
const toPrograms = (shop, now) => { const year = new Date(now + 90 * DAY).getUTCFullYear(), dates = (shop.holidays ?? []).map(([d, opens, closes]) => { const day = `${d.startsWith('12') ? year - 1 : year}-${d}`; return { '@type': 'OpeningHoursSpecification', validFrom: day, validThrough: day, ...(opens && { opens, closes }) }; }); return shop.tells && { '@context': 'https://schema.org', name: shop.name, ...shop.tells, ...(dates.length && { openingHoursSpecification: [shop.tells.openingHoursSpecification, ...dates] }) }; };
const block = is => is ? `<script type="application/ld+json">${JSON.stringify(is).replace(/</g, '\\u003c')}</script>` : '';
const event = (shop, host, s) => ({ '@context': 'https://schema.org', '@type': 'ComedyEvent', name: s.name, startDate: `${s.day}T${s.at}`, ...(s.ends && { endDate: `${s.day}T${s.ends}` }), eventStatus: `https://schema.org/Event${s.state === 'off' ? 'Cancelled' : 'Scheduled'}`, location: { '@type': 'Place', name: shop.name }, offers: { '@type': 'Offer', price: (s.cents / 100).toFixed(2), priceCurrency: 'USD', availability: `https://schema.org/${s.state === 'sold' ? 'SoldOut' : 'InStock'}`, url: `https://${host}/tickets` } });
/** Their calendar as programs get it: WordPress's own list, or a file. */
const CALENDARS = {
  press: { path: '/wp-json/tribe/events/v1/events', type: 'application/json; charset=utf-8', body: (shop, host, now) => { const events = upcoming(shop, now).map((s, id) => ({ id, title: `${safe(s.name).replace('&amp;', '&#038;')}${s.state ? ` – ${SAID[s.state].toUpperCase()}` : ''}`, url: `https://${host}/shows`, start_date: `${s.day} ${s.at}:00`, end_date: `${s.day} ${s.ends ?? '23:00'}:00`, all_day: false, cost: s.cents ? dollars(s.cents) : 'Free', cost_details: { values: s.cents ? [String(s.cents / 100)] : [] }, venue: { venue: shop.name } })); return JSON.stringify({ events, total: events.length, total_pages: 1 }); } },
  file: { path: '/calendar.ics', type: 'text/calendar; charset=utf-8', body: (shop, host, now) => { const from = new Date(now - 60 * DAY), stamp = (d, t) => `${d.toISOString().slice(0, 10).replaceAll('-', '')}T${t.replace(':', '')}00`; return ['BEGIN:VCALENDAR', 'VERSION:2.0', `PRODID:${host}`, ...shop.on.flatMap((s, i) => { const first = Array.from({ length: 7 }, (_, k) => new Date(+from + k * DAY)).find(d => s.days.includes(d.getUTCDay())); return ['BEGIN:VEVENT', `UID:${i}@${host}`, `DTSTART:${stamp(first, s.at)}`, `DTEND:${stamp(first, s.ends)}`, `RRULE:FREQ=WEEKLY;BYDAY=${s.days.map(d => WEEK[d].slice(0, 2).toUpperCase()).join(',')}`, `SUMMARY:${s.name}`, 'END:VEVENT']; }), 'END:VCALENDAR', ''].join('\r\n'); } },
};
const LOOK = 'body{font:18px/1.5 Georgia,serif;max-width:34rem;margin:3rem auto;padding:0 1.2rem;background:#fffdf5;color:#222}nav a{margin-right:1rem;color:inherit}td{padding:.15rem 2rem .15rem 0}footer{margin-top:3rem;font-size:.85rem}';

export const sheet = (title, inside) => `<!doctype html>\n<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>${safe(title)}</title><style>${LOOK}</style></head>\n<body>${inside}</body></html>\n`;
/** `more` goes right under the shop's name, for pages somebody has been at. */
function page(shop, path, more = '', host = '', now = 0) {
  const inside = {
    '/': () => `${block(toPrograms(shop, now))}${shop.calendar === 'press' ? `<link rel="https://api.w.org/" href="https://${host}/wp-json/"><div class="tribe-events-widget"></div>` : ''}<p>${safe(shop.line)}</p><table>${Object.entries(shop.sells).map(([item, cents]) => `<tr><td>${first(safe(plain(item)))}</td><td>${dollars(cents)}</td></tr>`).join('')}</table>`,
    '/today': () => shop.today.map(s => `<p>${safe(s)}</p>`).join(''),
    '/menu': shop.menu && (() => `${shop.lists ? block({ '@context': 'https://schema.org', '@type': 'Menu', name: 'Menu', hasMenuSection: { '@type': 'MenuSection', name: 'From the oven', hasMenuItem: shop.menu.map(([name, cents, description]) => ({ '@type': 'MenuItem', name, description, offers: { '@type': 'Offer', price: (cents / 100).toFixed(2), priceCurrency: 'USD' } })) } }) : ''}${shop.menu.map(([dish, cents, about, part], i, all) => `${part && part !== all[i - 1]?.[3] ? `<h2>${safe(part)}</h2>` : ''}<h3>${safe(dish)}</h3><p>${dollars(cents)}</p><p>${safe(about)}</p>`).join('')}`),
    '/shows': shop.on && shop.calendar !== 'file' && (() => upcoming(shop, now, 21).map(s => `${shop.calendar === 'blocks' ? block(event(shop, host, s)) : ''}<div class="show"><p class="show-date">${s.date.toLocaleDateString('en-US', SHORT)} &middot; Doors ${twelve(`${String(minutes(s.at) / 60 - 1 | 0).padStart(2, '0')}${s.at.slice(2)}`)} / Show ${twelve(s.at)}</p><h3 class="show-title">${safe(s.name)}</h3><p>${s.state ? SAID[s.state] : s.cents ? dollars(s.cents) : 'Free'}</p></div>`).join('')),
    '/hours': shop.visit && (() => `<h2>Hours</h2>${shop.visit.map(([days, times]) => `<p>${days}</p><p>${times}</p>`).join('')}`),
    '/story': () => shop.story.map(s => `<p>${safe(s)}</p>`).join('') + (shop.phone ? `<p><a href="tel:${dialed(shop.phone)}">${shop.phone}</a></p>` : ''),
    ...Object.fromEntries(shop.ways.filter(([, to]) => to.startsWith('./')).map(([says, to]) => [to.slice(1), () => `<p>${safe(says)} at the counter, or let your helper do it.</p>`])),
  }[path];
  return inside && sheet(shop.name, `<h1>${safe(shop.name)}</h1><nav><a href="./">Home</a><a href="./today">Today</a>${shop.menu ? '<a href="./menu">Menu</a>' : ''}${shop.on ? shop.calendar === 'file' ? '<a href="./calendar.ics">Add our evenings to your calendar</a>' : '<a href="./shows">Shows</a>' : ''}${shop.visit ? '<a href="./hours">Hours</a>' : ''}<a href="./story">Our story</a></nav><main>${more}${inside()}</main><footer><p${shop.tagged ? ' itemscope itemtype="https://schema.org/GroceryStore"' : ''}>${shop.tagged ? `<time itemprop="openingHours" datetime="${shop.tagged}">${safe(shop.hours)}</time>` : safe(shop.hours)}</p>${shop.ways.map(([says, to]) => ` <a href="${to}">${safe(says)}</a>`).join('')}</footer>`);
}

/** `days` are the ones there's something to hold on, for a test that has to work on every day of the week. Without them each shop keeps its own. What's on goes by the day it is `now`. */
export function createStreet({ days, now = Date.now } = {}) {
  const shops = structuredClone(SHOPS), offered = new Set(), taken = new Set(); let port = 0, swapped = {};
  const bare = host => String(host).replace(/^www\./, '');
  return {
    names: () => Object.keys(shops), called: host => shops[host].name, sells: host => ({ ...shops[host].sells }), port: () => port, open: p => { port = p; },
    has: host => Object.hasOwn(shops, bare(host)) || Object.keys(swapped).some(k => k.startsWith(`${bare(host)}/`)),
    /** A page as the shop's own website would send it. */
    visit(host, path) {
      const key = bare(host) + path, shop = shops[bare(host)], calendar = CALENDARS[shop?.calendar], found = swapped[key] ?? (shop && page(shop, path, '', bare(host), now()));
      if (path === '/robots.txt') return { status: 200, type: 'text/plain', body: 'User-agent: *\nAllow: /\n' };
      if (found?.moved) return { status: 302, moved: found.moved };
      if (!found && calendar?.path === path) return { status: 200, type: calendar.type, body: calendar.body(shop, bare(host), now()) };
      return { status: found ? 200 : 404, type: 'text/html; charset=utf-8', body: found ?? sheet('Not here', '<p>There is nothing on this page.</p>') };
    },
    /** What these things cost there, and what the shop calls them. Null if it doesn't sell one of them. */
    price(host, items) {
      const sells = Object.entries(shops[bare(host)]?.sells ?? {}), found = items.map(i => sells.find(([name]) => plain(name) === plain(i)));
      return found.length && found.every(Boolean) ? { cents: found.reduce((sum, [, c]) => sum + c, 0), said: found.map(([name]) => name) } : null;
    },
    /** What can be held there without paying, and the next times it's free, from then on and on that day. Null if there's nothing. The clocks there go by the sun, which is near enough for a street that isn't there. */
    free(host, area, from) {
      const it = shops[bare(host)]?.holds, zone = Math.round(Number(String(area).split(',')[1]) / 15) * 3600_000, start = Date.parse(from) + zone, midnight = Math.floor(start / DAY) * DAY;
      if (!it || Number.isNaN(midnight)) return null;
      const times = (days ?? it.days).includes(new Date(midnight).getUTCDay()) ? it.at.filter(t => !it.gone.includes(t)).map(t => midnight + minutes(t) * 60_000).filter(t => t >= start).map(t => `${new Date(t - zone).toISOString().slice(0, 19)}Z`).filter(t => !taken.has(`${bare(host)} ${t}`)).slice(0, 4) : [];
      for (const t of times) offered.add(`${bare(host)} ${t}`);
      return { what: it.what, cents: it.cents ?? 0, times };
    },
    /** What's wrong with holding that, if anything is. A shop knows the times it has said are free, and nobody else has any. */
    unfree(host, { what, starts, cents }) {
      const it = shops[bare(host)]?.holds, when = `${bare(host)} ${starts}`;
      return it?.what !== what ? "They don't have that" : !offered.has(when) || taken.has(when) ? 'That time is taken' : cents !== (it.cents ?? 0) ? 'The price changed' : null;
    },
    /** What changes while somebody makes up their mind: a price, what a table costs, or a time that goes to somebody else. */
    charge(host, item, cents) { const shop = shops[host]; if (item === shop.holds?.what) shop.holds.cents = cents; else shop.sells[item] = cents; },
    take(host, starts) { taken.add(`${host} ${starts}`); },
    /** Swaps pages, as `{ 'luckyfold.example/today': html }`. Nothing puts the street back as it was. */
    swap(pages = {}) { swapped = pages; },
    adding: (host, path, more) => page(shops[host], path, more, host, now()),
  };
}
