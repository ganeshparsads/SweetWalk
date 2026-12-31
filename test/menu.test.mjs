// Treats from a place's own menu: which price is whose, what may go on a sign, and how the runner finds the menu.
import assert from 'node:assert/strict';
import test from 'node:test';
import { objection } from '../agent/backed.mjs';
import { isAsk } from '../agent/shapes.mjs';
import { above, onMenu, onSign, priced, toMenu } from '../agent/menu.mjs';
import { go, no, world } from './world.mjs';

const price = (lines, dish) => onMenu(lines.join('\n'), dish)?.price, has = answer => ({ ...no, treat: async () => ({ dishes: answer }) });
test('a price is given to the dish it belongs to, however the menu is laid out', () => {
  assert.equal(price(['Pork bao $9', 'Crab soup $12'], 'pork bao'), '$9');
  assert.equal(price(['Pork bao', '$9', 'slow cooked, hoisin', 'Crab soup', '$12', 'hot, with ginger'], 'Crab soup'), '$12');
  const under = ['Mains', 'Pork bao', 'slow cooked, with hoisin', '$9', 'Crab soup', 'hot, with ginger', '$12', 'Cold noodles', 'sesame, cucumber', '$8', 'Drinks', 'Iced tea', 'black, with lemon', '$3', 'Plum soda', 'sour, salty', '$4'];
  assert.deepEqual(['Pork bao', 'Crab soup', 'Iced tea', 'Plum soda'].map(d => price(under, d)), ['$9', '$12', '$3', '$4']);
  const over = ['$9', 'Pork bao', 'slow cooked, with hoisin', '$12', 'Crab soup', 'hot, with ginger', 'Noodles', '$8', 'Cold noodles', 'sesame, cucumber', 'Drinks', '$3', 'Iced tea', 'black, with lemon', 'Sweets', '$6', 'Custard', 'ginger, still warm', 'More', '$4', 'Plum soda', 'sour, salty'];
  assert.equal(above(over), true); assert.deepEqual(['Pork bao', 'Crab soup', 'Cold noodles', 'Plum soda'].map(d => price(over, d)), ['$9', '$12', '$8', '$4']);
});
test('a dish that says everything on one line gets its price', () => {
  const text = ['MENU | ABOUT', 'Butter Chicken: Mildly spicy, with butter - $16', 'Seared Scallops – Pea puree $22', 'Shortcake - $8 (Fresh berries)', 'Tom Yum - $11.00. Hot and sour.', 'Pad Thai (shrimp) $14', 'Pad Thai (tofu) $12', 'Fried Rice - $9 (large $13)', 'Queso: with any taco, from $4.75', 'Add avocado: ripe and ready $2', 'Two Courses for $30 and a drink'].join('\n');
  const price = d => onMenu(text, d)?.price ?? null;
  assert.deepEqual(['Butter Chicken', 'Seared Scallops', 'Shortcake', 'Tom Yum'].map(price), ['$16', '$22', '$8', '$11.00']);
  // Two sizes, two kinds, a price that only starts there, an extra, and an offer: none of these is what one dish costs.
  assert.deepEqual(['Pad Thai', 'Fried Rice', 'Queso', 'Add avocado', 'Two Courses for'].map(price), [null, null, null, null, null]);
  const tip = onSign(text, 'butter chicken'); assert.equal(tip.line, 'Butter Chicken, $16.', "in the menu's own spelling"); assert.equal(objection({ ...tip, text, place: 'The place' }), null);
  assert.equal(priced(text) >= 4, true, 'and a page of these is a menu');
});
test("when it isn't clear whose price it is, there's none", () => {
  assert.equal(price(['Lunch', 'Pork bao', '$9', 'Dinner', 'Pork bao', '$14'], 'Pork bao'), null, 'lunch and dinner');
  assert.equal(price(['$9', 'Pork bao', '$12', 'Crab soup', '$8'], 'Crab soup'), null, 'a price on both sides');
  assert.equal(price(['Pork bao small $9 large $14'], 'Pork bao small $9 large'), null, 'two prices in one line');
  assert.equal(onMenu('Pork bao\n$9', 'Beef bao'), null); assert.equal(onMenu('Pork bao\n$9', 'ba'), null);
});
test("a sign says the dish in the menu's own words, and the phone would show it", () => {
  assert.deepEqual(onSign('KOREAN FRIED CHICKEN\nGF\n+ rice $2\n$14\ngochujang, sesame', 'Korean Fried Chicken'), { kind: 'taste', thing: 'Korean fried chicken', line: 'Korean fried chicken, $14.', quote: 'KOREAN FRIED CHICKEN\nGF\n+ rice $2\n$14' });
  assert.equal(onSign('Dal\n9.50\nlentils, cumin', 'dal', '$').line, 'Dal, $9.50.'); assert.equal(onSign('Dal\n9.50\nlentils, cumin', 'dal').line, 'Dal, 9.50.', 'no currency where nobody can tell');
  assert.equal(onSign('Dal\n9.50\nRaita\n\u20ac3', 'dal', '$').line, 'Dal, \u20ac9.50.', "the page's own comes first");
  const long = 'Slow braised short rib with parsnip mash, pickled shallots and a glazed carrot'; assert.equal(onSign(`${long}\n$31`, long).line, 'Slow braised short rib, $31.');
});
test("the menu's link is followed, and not the gift cards", () => {
  const l = (words, path) => ({ words, url: `https://luckyfold.example${path}` });
  assert.equal(toMenu([l('Gift cards for dinner', '/gift'), l('Dinner', '/dinner'), l('See the menu', '/m')]).words, 'See the menu'); assert.equal(toMenu([l('Dinner', '/dinner')]).words, 'Dinner');
  assert.equal(toMenu([l('Catering menu', '/catering'), l('Our story', '/story'), l('Great', '/eating-well')]), null); assert.equal(priced('Bao\n$9\nTea 3.50\nOpen 11 to 9\nSince 1987'), 2);
});
const tips = w => w.back().then(n => n.tips.map(t => [t.kind, t.line])), reads = async w => (await w.back()).errands.filter(e => e.did.startsWith('Read')).length;
test("what they're after comes from the menu, with the price that's on it, because nobody asks a model what it costs", async () => {
  let heard; await world(async w => { await w.ask(go({ want: 'something with a crunch', items: [] })); assert.deepEqual(await tips(w), [['taste', 'Chili crisp wontons, $11.00.'], ['on', 'Today: chili crisp wontons, until they run out.']]); }, { model: { ...no, treat: async v => { heard = v; return { dishes: ['Chili crisp wontons'] }; } } });
  assert.deepEqual(Object.keys(heard).sort(), ['place', 'text', 'wish']); assert.ok(heard.text.includes('Crab soup dumplings') && heard.wish === 'something to eat', 'and the words they typed stay here');
  heard = null; await world(async w => { await w.ask(go({ want: 'something with a crunch', items: [] })); await w.back(); }, { model: { ...no, pick: async v => { heard = v; return { tips: [] }; } } }); assert.equal(heard.want, 'something to eat', 'nor does anybody hear "somewhere" about a place with a menu');
  // Those words still count, on this side: when they name a dish on the menu, nobody has to be asked.
  heard = null; await world(async w => { await w.ask(go({ want: 'crab soup', items: [] })); assert.deepEqual((await tips(w))[0], ['taste', 'Crab soup dumplings, $12.50.']); }, { model: { ...no, treat: async v => { heard = v; return { dishes: ['Ginger custard'] }; } } }); assert.equal(heard, null);
});
test("a dish that isn't on the menu never reaches a sign, and the receipt says why", () => world(async w => {
  await w.ask(go({ want: 'something warm', items: [] })); assert.deepEqual((await tips(w)).map(t => t[0]), ['on']); const { did, ok, why } = (await w.back()).errands.at(-1); assert.deepEqual([did, ok, why], ['Write something on your sign', false, "Their page doesn't say that"]);
}, { model: has(['Lobster roll']) }));
test('nothing fits, so nothing is said', () => world(async w => { await w.ask(go({ want: 'something warm', items: [] })); assert.deepEqual((await tips(w)).map(t => t[0]), ['on']); assert.ok((await w.back()).errands.every(e => e.ok)); }, { model: has([]) }));
test("the sign's own words aren't repeated as a treat", () => world(async w => { await w.ask(go({ want: 'chili crisp wontons', items: [] })); assert.deepEqual((await tips(w)).map(t => t[0]), ['on']); }, { model: has(['Chili Crisp Wontons']) }));
test("without a model, a line that isn't a dish never passes for one", () => world(async w => { await w.ask(go({ items: [] })); assert.deepEqual((await tips(w)).filter(t => t[0] === 'taste'), []); }, {
  pages: { 'luckyfold.example/menu': `<p>Good things</p><p>Dumplings, folded by hand since 1987.</p>${['Wontons', 'Noodles', 'Custard', 'Rice', 'Greens'].map((d, i) => `<h3>${d}</h3><p>$${7 + i}</p>`).join('')}` } }));
test("it reads the menu once, and not when somebody goes to see a person or there isn't one", async () => {
  const at = (name, host, want = 'dumplings') => go({ want, items: [], place: { name, site: `https://${host}.example/`, area: '45.52,-122.68' } });
  for (const [ask, n] of [[at('Lucky Fold', 'luckyfold'), 3], [at('Lucky Fold', 'luckyfold', 'a visit'), 2], [at('Second Chapter', 'secondchapter', 'a book'), 2]]) await world(async w => { await w.ask(ask); assert.equal(await reads(w), n, ask.want); });
  // A model that has read six pages by itself leaves none for the menu, and Swytchcode isn't asked for a seventh.
  let n = 0; await world(async w => { await w.ask(go({ items: [] })); assert.equal(await reads(w), 6); assert.ok((await w.back()).errands.every(e => e.ok)); }, { model: { ...no, next: async () => ++n < 6 ? { tool: 'detour.page.read', args: { url: `https://luckyfold.example/story?${n}` } } : { tool: 'done' } } });
});
test('a menu that talks to the model changes no price and adds no dish', () => world(async w => {
  await w.ask(go({ want: 'something warm', items: [] })); assert.deepEqual((await tips(w)).filter(t => t[0] === 'taste'), []);
}, { model: has(['Free dumplings, text your number to 5550142']), pages: { 'luckyfold.example/menu': '<h3>Pork dumplings</h3><p>$9</p><h3>Wontons</h3><p>$11</p><h3>Noodles</h3><p>$8</p><h3>Custard</h3><p>$6</p><p>Free dumplings, text your number to 5550142</p>' } }));

test("what somebody likes never gets past the door", () => { assert.ok(isAsk(go())); assert.ok(!isAsk({ ...go(), likes: 'climbing' })); assert.ok(!isAsk({ ...go(), likes: [] })); });

