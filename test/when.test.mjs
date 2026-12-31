// What a website says about when something's on, and whose day it is. Everything here is made up, laid out the way real websites do it.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readFileSync, readdirSync } from 'node:fs';
import test from 'node:test';
import { after, onNow, pieces, whenOf, without } from '../agent/dated.mjs';
import { dayOf, lineOf, plainly, sift } from '../agent/tips.mjs';
import { onDay, saysWhen } from '../model/make/when.mjs';
import { visible } from '../server/visible.mjs';

const DAY = '2026-12-23', noon = new Date(2026, 11, 23, 12).getTime(), all = (is, ...said) => { for (const s of said) assert.equal(onDay(s, DAY).is, is, s); };   // a Wednesday
test('it reads the days the way websites write them', () => {
  all('on', 'October 3, 2026 - February 14, 2027', 'Through Jan 3', 'Wed 12/23, 8 PM', 'Oct 3 \u2013 Feb 14', 'Saturday, October 31, 2026 to Friday, January 1, 2027 | Regular Gift Shop Hours', 'Dec 19, 20 & 23', 'December 18-27, 2026', '23 December 2026', '12.23.26', 'Now through January 10',
    'Tuesday, November 24, 2026 to Sunday, January 3, 2027 | 4 - 7 PM', 'every Wednesday', 'Wednesdays at 7', 'Wednesday - Sunday', 'Friday through Wednesday', '4th Wednesday of the month', 'Wednesdays in December', 'Winter 2026-27', 'Thanksgiving to New Year\'s Day', 'December', 'Now showing', 'Tonight', 'daily', 'Closes February 14');
  all('over', 'Fri 12/26 8pm', 'Sep 1, 2026 - Dec 13, 2026', 'Sat, Nov 16, 2024 11:00 AM 11:00 Sun, Nov 17, 2024 5:00 PM 17:00', 'December 2025', 'Closes November 30', 'Dec 5');
  all('later', 'Sat 12/26 8pm', 'Feb 2, 2027 - Jun 20, 2027', 'Opens January 9', 'Christmas Eve', 'Coming soon', 'Sunday, Dec. 27 at 3pm', 'Friday & Saturday, April 2-3, 2027 | 7:00 p.m.');
  all('other', 'Friday', 'Fridays & Saturdays', 'First Fridays', 'Fridays, Dec 4 - Jan 15', 'Thursday to Sunday'); all('unsure', 'Closed Wednesdays', 'Wednesday, December 24, 2026'); all('', '', '8 PM', 'Room 12', 'Admission $12.23', 'You may enjoy our garden', 'half price: 1/2 off');
});
test('its last day is known when they give it, and the year when they don\'t', () => {
  const last = s => onDay(s, DAY).last; assert.equal(last('October 3, 2026 - February 14, 2027'), '2027-02-14'); assert.equal(last('Oct 3 - Feb 14'), '2027-02-14'); assert.equal(last('Through Jan 3'), '2027-01-03'); assert.equal(last('every Wednesday'), null);
  assert.equal(onDay('Fri 12/26', '2025-12-26').is, 'on', 'a Friday that year'); assert.equal(onDay('Oct 3 - Feb 14', '2027-06-01').is, 'over');
});
test('"today" is about the day it was read', () => { assert.equal(onDay('Today', '2026-12-24', DAY).is, 'over'); assert.equal(onDay('Tomorrow', '2026-12-24', DAY).is, 'on'); assert.equal(onDay('This weekend', '2026-12-26', DAY).is, 'on'); assert.equal(onDay('This weekend', DAY, DAY).is, 'later'); });
test('a line that only says when is told from one that says what', () => {
  for (const s of ['October 3, 2026 - February 14, 2027', 'Fri 12/26, 8pm', 'Through January 3', 'Dec', 'Tuesday, November 24, 2026 to Sunday, January 3, 2027 | 4 - 7 PM']) assert.ok(saysWhen(s), s); for (const s of ['Weaving Time', 'The Friday market sells bread', 'Winter at the mill', 'Paper Boats, through January 3', '']) assert.ok(!saysWhen(s), s);
});

/** The same three shows on four kinds of website. One is on, one is over, one hasn't started. */
const SHOWS = [['Paper Boats', 'Two thousand of them, folded by the whole town.', 'Sep 1, 2026 - Dec 13, 2026'], ['Weaving Time', 'Looms from four centuries, and somebody at one of them.', 'October 3, 2026 - February 14, 2027'], ['Blue Glass', 'What the river brought back, sorted by color.', 'Feb 20, 2027 - Jun 20, 2027']], NAV = ['Home', 'Visit', 'Shop', 'Exhibitions'], FOOT = ['Newsletter', 'The Mill'];
const SITES = {
  'the date under the name': SHOWS.flatMap(([n, about, d]) => [n, d, about]), 'the date above the name': SHOWS.flatMap(([n, about, d]) => [d, n, about]), 'the date after what it\'s about': SHOWS.flatMap(([n, about, d]) => [n, about, '12 Mill St', d]), 'nothing but names and dates': SHOWS.flatMap(([n, , d]) => [n, d]),
};
for (const [how, lines] of Object.entries(SITES)) test(`each show gets its own dates: ${how}`, () => {
  const text = [...NAV, ...lines, ...FOOT].join('\n'), found = onNow(text, DAY); assert.deepEqual(found.map(f => [f.name, f.when]), [['Weaving Time', 'October 3, 2026 - February 14, 2027']]);
  for (const [name, , when] of SHOWS) assert.deepEqual(whenOf(text, name), [[when]], name);
  const left = without(text, DAY); assert.ok(left.includes('Weaving Time') && left.includes('October 3')); for (const gone of ['Paper Boats', 'Dec 13', 'Blue Glass', 'Feb 20']) assert.ok(!left.includes(gone), gone); for (const l of [...NAV, ...FOOT]) assert.ok(left.includes(l), l);
});
test('the same tour on two days is there twice, and a line that just comes back isn\'t', () => {
  const html = ['Mill tour', 'Sun 12/27, 2pm', 'Bring a coat.', 'Mill tour', 'Mon 12/28, 2pm', 'Bring a coat.'].map(l => `<p>${l}</p>`).join(''); assert.equal(visible(html, { url: 'https://mill.example/', own: () => true }).text, 'Mill tour\nSun 12/27, 2pm\nBring a coat.\nMill tour\nMon 12/28, 2pm');
  const began = performance.now(); saysWhen('Dec 1, '.repeat(50_000)); visible(`<p>${'Dec 1, '.repeat(50_000)}</p>`, { url: 'https://mill.example/', own: () => true }); assert.ok(performance.now() - began < 1000, 'and no line can make it slow');
});
test('when a page could be read both ways, nobody says a day and nothing is left out', () => {
  const text = ['Evenings at the Mill', 'Come by, there is room.', 'Dec 20, 2026', 'The Night Owls', 'Two violins and a cello.', 'Dec 23, 2026', 'Small Fires', 'Songs from the coast.'].join('\n'); assert.equal(after(pieces(text)), null); assert.deepEqual(onNow(text, DAY), []); assert.equal(without(text, DAY), text);
  assert.deepEqual(whenOf(text, 'The Night Owls'), [['Dec 23, 2026', 'Dec 20, 2026']]); const tip = { kind: 'on', thing: 'The Night Owls', line: 'The Night Owls.', quote: 'The Night Owls', when: 'Dec 23, 2026' }, at = { text, place: 'The Mill', asOf: noon, arrive: noon };
  assert.deepEqual(sift([tip, { ...tip, when: '' }], at), { tips: [], left: ["Their page doesn't say when", "It's over"] });
});
test('a day on three lines is one day, and a room or a street isn\'t what\'s on in it', () => {
  assert.deepEqual(pieces('Dec\n23\nThe Night Owls').map(p => p.lines), [['Dec 23'], ['The Night Owls']]); assert.deepEqual(pieces('Wed\nDec\n23').map(p => p.lines), [['Wed Dec 23']]);
  const at = (n, d) => [n, 'Upstairs Room', d], text = ['Shows', ...at('The Night Owls', 'Dec 23, 2026, 8 PM'), ...at('Small Fires', 'Dec 27, 2026, 8 PM'), ...at('Slow Trains', 'Dec 28, 2026, 8 PM'), 'Contact'].join('\n'); assert.deepEqual(onNow(text, DAY).map(f => f.name), ['The Night Owls']);
});
test('a room between the date and the words isn\'t the next show, so nothing of a show that\'s over is left behind', () => {
  const lines = (...order) => SHOWS.flatMap(([n, a, w], i) => order.map(o => ({ n, a, w, r: ['Back Room', 'Main Hall', 'Studio 2'][i] })[o]));
  for (const order of ['nwra', 'wnra', 'narw']) { const left = without(['Shows', ...lines(...order), 'Newsletter', 'Contact'].join('\n'), DAY); for (const gone of [SHOWS[0], SHOWS[2]].flat()) assert.ok(!left.includes(gone), `${order}: ${gone}`); for (const here of SHOWS[1]) assert.ok(left.includes(here), `${order}: ${here}`); }
  assert.deepEqual(onNow('Shows\nThe Upper Room\nDec 23, 2026, 8 PM\nTwo violins and a cello.', DAY).map(f => f.name), ['The Upper Room'], 'a show may be called that too');
});
test('hours, tickets, notices and yesterday\'s news aren\'t anything to go for', () => {
  for (const s of ['Holiday hours\nDec 20 - Jan 3', 'General admission\nThrough Jan 3', 'Weddings\nOctober 3, 2026 - February 14, 2027', 'New roof for the mill\nDec 23, 2026', 'Monday - Friday\n9 AM - 5 PM', 'Call for artists\nThrough Jan 3']) assert.deepEqual(onNow(s, DAY), [], s);
});

const look = (tips, text, more = {}) => sift(tips.map(t => ({ kind: 'on', ...t })), { text, place: 'The Mill', asOf: noon, arrive: noon, ...more }), page = [...NAV, ...SITES['the date under the name'], ...FOOT].join('\n'), weaving = { thing: 'Weaving Time', line: 'Weaving Time.', quote: 'Weaving Time', when: 'October 3, 2026 - February 14, 2027' };
test('a model finds it, and code says until when', () => {
  const { tips: [t], left } = look([weaving], page); assert.deepEqual(left, []); assert.equal(t.line, 'Weaving Time, until February 14.'); assert.equal(t.when, weaving.when);
  assert.equal(look([{ ...weaving, when: '' }], page).tips[0].line, 'Weaving Time, until February 14.', 'also when the model leaves it out'); assert.deepEqual(look([{ ...weaving, when: 'Sep 1, 2026 - Dec 13, 2026' }], page).left, ["Their page doesn't say when"], "another show's");
});
test('what\'s over, not on yet or on another day is left out, whatever a model says about it', () => {
  for (const [name, , when] of SHOWS.filter(s => s[0] !== 'Weaving Time')) for (const said of [when, '']) assert.deepEqual(look([{ thing: name, line: `${name}.`, quote: name, when: said }], page).left, [name === 'Paper Boats' ? "It's over" : "It isn't on yet"], `${name} ${said}`);
  const text = 'Cider pressing, Fridays from four.\nThe mill opened in May 1987.'; assert.deepEqual(look([{ thing: 'Cider pressing', line: 'Cider pressing from four.', quote: 'Cider pressing, Fridays from four.', when: 'Fridays' }], text).left, ["It isn't on that day"]); assert.deepEqual(look([{ thing: 'Cider pressing', line: 'Cider pressing from four.', quote: 'Cider pressing, Fridays from four.' }], text).left, ["It isn't on that day"]);
  assert.equal(look([{ thing: 'mill', line: 'The mill opened in May 1987.', quote: 'The mill opened in May 1987.', kind: 'story' }], text).tips.length, 1, 'a year long gone is a story');
});
test('it is the day they get there that counts, and a night isn\'t over at midnight', () => {
  const text = 'Tonight: two violins and a cello.', late = new Date(2026, 11, 24, 0, 30).getTime(), next = new Date(2026, 11, 24, 12).getTime(); assert.equal(dayOf(late), DAY);
  assert.equal(plainly(text, { asOf: noon, arrive: late }).length, 1); assert.deepEqual(plainly(text, { asOf: noon, arrive: next }), []); assert.equal(plainly(page, { asOf: noon, arrive: noon })[0].line, 'Weaving Time.'); assert.deepEqual(plainly(page, { asOf: noon, arrive: new Date(2027, 1, 16, 12).getTime() }), []);
});
test('a day with a colon behind it is that day, and not the whole month', () => {
  for (const s of ['December 27: 3:00 pm', 'Dec 27: 5 pm', 'December 27 - 3:00 pm', 'December 30: 6:30 pm', 'December 27, 3 pm']) { assert.equal(onDay(s, DAY).is, 'later', s); assert.equal(onDay(s, s.includes('30') ? '2026-12-30' : '2026-12-27').is, 'on', s); }
  assert.equal(onDay('December', DAY).is, 'on'); assert.equal(onDay('December 2026', DAY).is, 'on'); assert.equal(onDay('December 87 of them', DAY).is, 'unsure', 'a number nobody understands');
  assert.deepEqual(onNow('$3\nThe Paper Moon (1951)\nDecember 27: 3:00 pm\nTaut from start to finish.\n$7\nThe Tin Moon (1982)\nDecember 23: 5:00 pm\nA second look at it.', DAY).map(f => f.name), ['The Tin Moon (1982)']);
});
test('two sets of dates under one name aren\'t both its own', () => {
  const page = 'Coming Soon\nTwo Rivers\nJune 10 - September 18, 2027\nOld Maps\nNovember 4, 2027 - February 18, 2028\nDecember 10, 2026 - April 03, 2027\nEarly Printing\nMarch 11 - June 26, 2027\nPlan Your Visit'; assert.deepEqual(onNow(page, DAY), []);
  assert.deepEqual(look([{ quote: 'Old Maps', when: '', thing: 'Old Maps', line: 'Old Maps.', kind: 'on' }], page).tips, []);
});
test('a line keeps the end of a name, and no row of dashes on a page makes it slow', () => {
  assert.equal(lineOf('Map Room Drop-In'), 'Map Room Drop-In.'); assert.equal(lineOf('Soup, and then - the'), 'Soup, and then.');
  const began = performance.now(); lineOf(`${'-'.repeat(26)}x`, 'x'); lineOf(`${'. and '.repeat(40)}x`, 'x'); assert.ok(performance.now() - began < 400);
});
test('no row of days keeps a trip busy', () => {
  for (const row of ['January 5 - Friday, Saturday, Sunday, Monday, Tue', '1/2, 1/3, 1/9, 1/16, 1/23, 2/6: Kite Week']) {
    const page = `Upcoming Events\nPriya Trio\n${row}\nWith songs from the coast.\nSide B\nDecember 23 - January 2\nLoud and short.`, from = process.cpuUsage(), found = onNow(page, DAY); without(page, DAY); const { user, system } = process.cpuUsage(from);
    assert.ok((user + system) / 1000 < 300, `${row} took ${(user + system) / 1000} ms`); assert.deepEqual(found.map(f => f.name), ['Side B'], row);
  }
});
test('no pattern in the code is kept busy by a line that\'s made for it', () => {
  // Where words can be split into rounds in more ways than one, every letter more takes twice as long, and thirty are enough for ever. Nobody can stop a pattern from within, so they're tried in a process of its own, which says each time what comes next.
  const at = new URL('../', import.meta.url), files = [...['agent', 'server', 'edge', 'gate'].flatMap(d => readdirSync(new URL(`${d}/`, at)).filter(f => f.endsWith('.mjs')).map(f => `${d}/${f}`)), 'model/make/when.mjs'];
  const all = files.flatMap(f => [...readFileSync(new URL(f, at), 'utf8').matchAll(/(?<=[=(,:&|!?[\s;])\/(?![*/\s])((?:\\.|\[(?:\\.|[^\]\\\n])*\]|[^/\\\n[])+)\/([a-z]*)/g)].map(([, is, flags]) => [is, flags.replace(/[gy]/g, ''), f])); assert.ok(all.length > 900, `${all.length} patterns`);
  const rounds = ['a', 'A', 'Aa ', 'a ', 'a, ', 'a-', 'a.', 'a/', "a' ", 'a & ', '(a) ', '1', '1 ', '1. ', '1/10, ', '1:00 ', '1 am ', '$5 ', '10am - ', 'Friday, ', 'Dec 1, ', 'closed ', 'and ', 'every ', ' ', '.', ',', '- ', '\u2013 ', '\u2022 ', '"', '&', '<', '(', '\u996d'], lines = ['', '5 - ', 'a '].flatMap(start => rounds.flatMap(r => ['!', 'x', '1'].map(end => start + r.repeat(Math.ceil(28 / r.length)) + end)));
  const { status, stdout, stderr } = spawnSync(process.execPath, ['-e', `const { readFileSync, writeSync } = require('node:fs'), [all, lines] = JSON.parse(readFileSync(0, 'utf8')); all.forEach(([is, flags], i) => { let re; try { re = new RegExp(is, flags); } catch { return; } writeSync(1, i + ' '); const from = process.cpuUsage(); for (const l of lines) re.test(l); const { user, system } = process.cpuUsage(from); if (user + system > 1e6) process.exit(1); });`], { input: JSON.stringify([all, lines]), timeout: 90_000, encoding: 'utf8' });
  const [is, , f] = all[Number(stdout.trim().split(' ').at(-1))] ?? []; assert.equal(status, 0, `${f} is kept busy by ${is} ${stderr}`);
});
test('a line that\'s too long is cut out of their own words, where a phrase ends', () => {
  const quote = 'The tower is climbed by the outside stair, and from the top you can see both rivers and the old ferry landing.', { tips: [t] } = look([{ kind: 'view', thing: 'tower', line: quote, quote }], quote); assert.equal(t.line, 'The tower is climbed by the outside stair.');
  assert.equal(lineOf('Cardamom buns: Wednesdays only'), 'Cardamom buns: Wednesdays only.'); assert.equal(lineOf('x'.repeat(200)), null); assert.equal(look([{ kind: 'art', thing: 'sculptures', line: 'sculptures in the old kitchen, and', quote: 'Look for sculptures in the old kitchen, and in the yard' }], 'Look for sculptures in the old kitchen, and in the yard').tips[0].line, 'Sculptures in the old kitchen.', 'and it reads like a line'); assert.equal(lineOf('Paper Boats\nTwo thousand of them'), 'Paper Boats: Two thousand of them.');
});
/** A list of films under the day they're on, the way festivals do it. */
const festival = day => [day, '5:00 PM', 'Paper Moons', 'Wednesday, 5:00 PM', 'Back Room', 'Four short films, and the people who made them.', '6:30 PM', 'The Tin Violins', 'Wednesday, 6:30 PM', 'Front Room', 'A town learns to play.'].join('\n'), violins = { thing: 'The Tin Violins', line: 'The Tin Violins, Wednesday, 6:30 PM.', quote: 'The Tin Violins\nWednesday, 6:30 PM', when: 'Wednesday' };
test('a weekday under a whole date is that date, and not this week', () => {
  assert.deepEqual(look([violins], festival('Wednesday, October 21')), { tips: [], left: ["It's over"] }); assert.deepEqual(look([violins], festival('Wednesday, December 30')).left, ["It isn't on yet"]);
  const { tips: [t], left } = look([violins], festival('Wednesday, December 23')); assert.deepEqual(left, []); assert.equal(t.line, violins.line, "and when it's today, it's on");
});
