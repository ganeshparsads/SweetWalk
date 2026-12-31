// What the last look before an order takes from the rules, and that it stays the only place where somebody says yes to one.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { LIMITS } from '../server/book.mjs';

const read = f => readFileSync(new URL(`../ios/${f}`, import.meta.url), 'utf8').replace(/^\s*\/\/.*$/gm, ''), core = read('SweetWalkKit/Sources/SweetWalkCore/LastLook.swift'), board = read('SweetWalk/Screens/LastLook.swift');
const screens = readdirSync(new URL('../ios/SweetWalk/Screens/', import.meta.url)).filter(f => f.endsWith('.swift')).map(f => [f, read(`SweetWalk/Screens/${f}`)]);

// More than that is stopped by the rules on the way, so a board that offered it would ask for a yes that comes to nothing.
test('it never offers more of a thing than one order may come to', () => { assert.equal(Number(core.match(/static let order = ([\d_]+)/)[1].replaceAll('_', '')), LIMITS['r3-order-cap']); });
// The words and the sums are the core's, where they have tests of their own. A number put together on the board could be another one than the one that's signed.
test('the board adds nothing up by itself', () => { assert.doesNotMatch(board, /\bcents\b|\bprice\(|\.formatted\(/); assert.match(board, /model\.haveItReady\(it\.deal\)/); });
// Going back, time going by and a page that opens by itself are no yes. Only a finger on that one button is.
test('nothing but a tap says yes to an order', () => {
  const yes = screens.flatMap(([f, code]) => code.split('\n').filter(l => /haveItReady\(/.test(l)).map(l => [f, l.trim()])); assert.equal(yes.length, 1); assert.equal(yes[0][0], 'LastLook.swift'); assert.match(yes[0][1], /^if let button = it\.says\.button \{ Button\(button\) \{ model\.haveItReady\(it\.deal\)/);
  for (const [f, code] of screens) for (const line of code.split('\n').filter(l => /haveItReady/.test(l))) assert.doesNotMatch(line, /onAppear|onChange|\.task|onDisappear|Gesture|swipe/, f);
});
// The app never asks for a card: whoever pays does that on Square's own page. That one opens over the app, so there's nothing of ours to type it into.
test('no board asks for a card', () => { for (const [f, code] of screens) assert.doesNotMatch(code, /creditCard|cardNumber|"(Card number|CVV|CVC|Expiry)|STPPayment|PKPayment/i, f); });
