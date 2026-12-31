// Whole trips to places that aren't restaurants, on made-up websites laid out like real ones: the show's name, its dates and what it's about are lines of their own.
import assert from 'node:assert/strict';
import test from 'node:test';
import { aboutPages, together, whatNext } from '../agent/asks.mjs';
import { isFood, isMenu } from '../agent/menu.mjs';
import { JOBS } from '../agent/model.mjs';
import { go, no, world } from './world.mjs';

const p = (...lines) => lines.map(l => `<p>${l}</p>`).join(''), nav = '<nav><a href="/">Home</a><a href="/visit">Hours and admission</a><a href="/exhibitions">Exhibitions</a><a href="/shop">Shop</a><a href="/weddings">Weddings</a></nav>', foot = p('Newsletter', 'Heron Park, by the pond');
const PARK = {
  'heronpark.example/': `${nav}<h1>Heron Park</h1>${p('The house by the pond, and the garden around it.')}${foot}`,
  'heronpark.example/exhibitions': `${nav}<h2>Exhibitions</h2>${[['Paper Boats', 'Sep 1, 2026 - Dec 13, 2026', 'Two thousand of them, folded by the whole town.'], ['Weaving Time', 'October 3, 2026 - February 14, 2027', 'Looms from four centuries, and somebody at one of them.'], ['Blue Glass', 'Feb 20, 2027 - Jun 20, 2027', 'What the river brought back, sorted by color.']].map(([n, d, a]) => `<h3>${n}</h3><p>${d}</p><p>${a}</p><a href="/more/${n.length}">Learn more</a>`).join('')}${foot}`,
  'heronpark.example/visit': `${nav}<h2>Admission</h2><table>${[['Adult', '$22.50'], ['Senior (65+)', '$19.50'], ['Student with ID', '$17.50'], ['Youth, 6 to 17', '$12.50'], ['Members', '$0'], ['Watercolor class', '$45.00'], ['Garden mug', '$14.00']].map(([a, b]) => `<tr><td>${a}</td></tr><tr><td>${b}</td></tr>`).join('')}</table>${foot}`,
};
const to = (want, more = {}) => go({ want, items: [], place: { name: 'Heron Park', site: 'https://heronpark.example/', area: '45.52,-122.68' }, ...more }), trip = async (want, options) => { let out; await world(async w => { await w.ask(to(want)); out = await w.back(); }, { pages: PARK, ...options }); return out; };

test("an empty seat still finds the show that's on, and not the ones that aren't", async () => {
  const { tips, errands } = await trip('a garden'); assert.deepEqual(tips.map(t => [t.kind, t.line, t.when]), [['on', 'Weaving Time, until February 14.', 'October 3, 2026 - February 14, 2027']]); assert.ok(errands.every(e => e.ok), JSON.stringify(errands));
});
test('what it costs to get in, a class and a mug are never a treat', async () => {
  const asked = [], model = { ...no, next: async v => /visit/.test(v.links) ? { tool: 'detour.page.read', args: { url: 'https://heronpark.example/visit' } } : { tool: 'done' }, treat: async v => { asked.push(v); return { dishes: ['Adult'] }; } };
  for (const want of ['a garden', 'something quiet', 'soup']) { const { tips, errands } = await trip(want, { model }); assert.deepEqual(tips.filter(t => t.kind === 'taste'), [], want); assert.ok(errands.some(e => e.did === 'Read a second page there' && e.ok), 'it did read the prices'); }
  assert.deepEqual(asked, [], 'nobody is asked what on a price list is good to eat');
});
test('what somebody came for says whether a menu matters', async () => {
  const food = '<h3>Leek soup</h3><p>$9</p><p>with rye bread</p><h3>Cheese toast</h3><p>$8</p><p>cheddar and onions</p><h3>Apple cake</h3><p>$6</p><p>warm, with cream</p><h3>Coffee</h3><p>$3</p>', pages = { ...PARK, 'heronpark.example/': `${nav}${food}${foot}` }; let asked = 0; const model = { ...no, treat: async () => { asked++; return { dishes: ['Apple cake', 'Leek soup'] }; } };
  assert.deepEqual((await trip('something warm', { pages, model })).tips.filter(t => t.kind === 'taste').map(t => t.line), ['Leek soup, $9.', 'Apple cake, $6.'], "in the order of the menu, whatever order a model gives"); assert.equal(asked, 1);
  await trip('the exhibitions', { pages, model }); assert.equal(asked, 1, "the café isn't why they came");
  for (const w of ['something warm', 'dumplings', 'coffee and a book', 'dinner before the show', 'Need something cold after the gym']) assert.ok(isFood(w), w); for (const w of ['a visit', 'live music', 'a museum', 'climbing', 'a bookshop', 'pottery']) assert.ok(!isFood(w), w);
});
test('a dish the menu gave already isn\'t said again in other words', async () => {
  const pages = { ...PARK, 'heronpark.example/': `${nav}<h3>Leek soup</h3><p>$9</p><p>with rye bread</p><h3>Cheese toast</h3><p>$8</p><h3>Apple cake</h3><p>$6</p><h3>Coffee</h3><p>$3</p><p>The cat sleeps on the oven.</p>${foot}` }, tip = (quote, thing, kind) => ({ quote, when: '', thing, line: `${quote.split('\n').join(', ').replace(/[.]$/, '')}.`, kind });
  const model = { ...no, treat: async () => ({ dishes: ['Leek soup'] }), pick: async () => ({ tips: [tip('Leek soup\n$9\nwith rye bread', 'soup', 'taste'), tip('The cat sleeps on the oven.', 'cat', 'alive')] }) };
  assert.deepEqual((await trip('something warm', { pages, model })).tips.map(t => t.line), ['Leek soup, $9.', 'The cat sleeps on the oven.']);
});
test('a menu is a page that prices food, and not one with a lot of numbers on it', () => {
  assert.ok(isMenu('Pork bao\n$9\nslow cooked\nCrab soup\n$12\nMilk tea\n$5\nCustard\n$6')); assert.ok(isMenu('Milk tea 3.50\nGreen tea 3.00\nCustard bun 2.50\nEgg tart 2.75'));
  for (const t of ['Sun\n1\n2\n3\n4\n5\n6\n7\nFish fry night', 'Adults (16+)\n$12.00\nSeniors\n$9.00\nChildren\n$8.00\nFamily membership\n$120.00\nCafé tea room', 'Doors: 7 pm\n$27 to $33\nDoors: 8 pm\n$31\nDoors: 9 pm\n$35\nDoors: 6 pm\n$20', 'Slide 1 of 4\nSlide 2 of 4\nSlide 3 of 4\nSlide 4 of 4\nTry our soup']) assert.ok(!isMenu(t), t);
});

test('what every page has on it is only said once, and a show named on two pages keeps its name', () => {
  const nav = ['Home', 'Visit', 'Shop', 'Weddings'], a = { text: [...nav, 'Heron Park', 'Weaving Time', 'Now open', 'Newsletter', 'By the pond', 'Contact'].join('\n') }, b = { text: [...nav, 'Exhibitions', 'Weaving Time', 'Looms from four centuries', 'Newsletter', 'By the pond', 'Contact'].join('\n') };
  assert.equal(together([b, a], '2026-12-23'), `Exhibitions\nWeaving Time\nLooms from four centuries\n\n${a.text}`); assert.equal(together([{ text: 'x'.repeat(9000) }], '2026-12-23').length, JOBS.pick.limits.text);
});
test('nobody is asked about what\'s over, and the menu stays whole', () => {
  const shows = ['Exhibitions', 'Paper Boats', 'Sep 1, 2026 - Dec 13, 2026', 'Folded by the whole town.', 'Weaving Time', 'October 3, 2026 - February 14, 2027', 'Looms from four centuries.'].join('\n'), menu = { text: 'Lunch\nMon - Tue\nLeek soup\n$9', url: 'm' }, v = aboutPages({ pages: [{ text: shows, url: 's' }, menu], menu, place: 'Heron Park', want: 'soup', today: 'Wednesday 2026-12-23' });
  assert.equal(v.text, `Exhibitions\nWeaving Time\nOctober 3, 2026 - February 14, 2027\nLooms from four centuries.\n\n${menu.text}`);
});
test('only pages that haven\'t been read are offered, so what to do next can be told from the question', () => {
  const page = (url, ...links) => ({ url, text: 'Heron Park', links: links.map(l => ({ words: l, url: `https://heronpark.example/${l}` })) }), v = whatNext({ pages: [page('https://heronpark.example/', 'today', 'visit'), page('https://heronpark.example/today', 'visit', 'today')], place: 'Heron Park', shop: 'heronpark.example', items: 'nothing', errands: [{ did: 'Read heronpark.example', ok: true }, { did: 'Read a second page there', ok: false, why: "It didn't answer" }] });
  assert.equal(v.links, '- visit: https://heronpark.example/visit'); assert.equal(v.sofar, "- Read heronpark.example: done\n- Read a second page there: stopped. It didn't answer");
});

test('everything a model is asked to give is used, and nothing else is asked for', async () => {
  const tip = { quote: 'Weaving Time', when: 'October 3, 2026 - February 14, 2027', thing: 'Weaving', line: 'Weaving time.', kind: 'art' }, pages = { ...PARK, 'heronpark.example/': `${nav}<h3>Leek soup</h3><p>$9</p><p>rye bread</p><h3>Onion tart</h3><p>$8</p><h3>Apple cake</h3><p>$6</p><h3>Coffee</h3><p>$3</p>${foot}` }, calls = [];
  let asked = false, news; const model = { next: async () => { if (asked) return { tool: 'done', args: {} }; asked = true; return { tool: 'detour.page.read', args: { url: 'https://heronpark.example/exhibitions' } }; }, treat: async () => ({ dishes: ['Onion tart'] }), pick: async () => ({ tips: [tip] }) };
  await world(async w => { await w.ask(to('something warm')); news = await w.back(); calls.push(...w.asked); }, { pages, model });
  const got = news.tips.find(t => t.kind === 'art'), used = { pick: { quote: got.quote === tip.quote, when: got.when === tip.when && got.line.includes('February 14'), thing: got.thing === tip.thing, line: got.line.startsWith('Weaving time'), kind: got.kind === tip.kind }, treat: { dishes: news.tips.some(t => t.thing === 'Onion tart') }, next: { tool: true, args: calls.some(c => c.args.url === 'https://heronpark.example/exhibitions') }, trick: { actions: true } };   // what a trick asks for is in tricks.test.mjs
  const fields = { pick: JOBS.pick.out.tips[0], treat: JOBS.treat.out, next: JOBS.next.out, trick: JOBS.trick.out }; for (const [job, shape] of Object.entries(fields)) { assert.deepEqual(Object.keys(used[job]), Object.keys(shape), job); for (const [f, yes] of Object.entries(used[job])) assert.ok(yes, `${job}: ${f}`); }
  assert.deepEqual(Object.keys(JOBS).filter(j => !['about', 'open'].includes(j)).sort(), Object.keys(used).sort(), 'all but opening a joy, which the phone does'); assert.equal(Object.keys(JOBS.pick.out.tips[0])[0], 'quote', 'what it rests on comes before what it says');
});
test("a line is held against the page as it is, and not against what was left of it for the question", async () => {
  // What's asked about has days cut out of it, and here that takes the date off a whole list. What's left says "Wednesday", and they get there on one.
  const page = `${nav}${p('Wednesday, October 21', '5:00 PM', 'Paper Moons', 'Wednesday, 5:00 PM', 'Back Room', 'Four short films, and the people who made them.', '6:30 PM', 'The Tin Violins', 'Wednesday, 6:30 PM', 'Front Room', 'A town learns to play.')}${foot}`, seen = [], quote = 'The Tin Violins\nWednesday, 6:30 PM';
  const model = { ...no, pick: async v => { seen.push(v.text); return { tips: [{ kind: 'on', thing: 'The Tin Violins', line: 'The Tin Violins, Wednesday, 6:30 PM.', quote, when: 'Wednesday' }] }; } }, { tips, errands } = await trip('a movie', { pages: { 'heronpark.example/': page }, model });
  assert.ok(!seen[0].includes('October') && seen[0].includes(quote), 'the question had lost the day'); assert.deepEqual(tips, []); assert.deepEqual(errands.filter(e => e.rule === 'backed').map(e => e.why), ["It's over"]);
});
