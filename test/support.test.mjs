// The page for help, which Apple's App Store leads to, and what our server says when it's asked whether an app may go there.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { isAsk, isReady } from '../agent/shapes.mjs';
import { STYLE } from '../edge/privacy.mjs';
import { WORDS } from '../edge/support.mjs';
import front from '../edge/worker.mjs';
import { LACKS, areMadeUp, readiness } from '../server/ready.mjs';
import { SHOPS } from '../server/till.mjs';
import { kept } from './kept.mjs';

const read = name => readFileSync(new URL(`../${name}`, import.meta.url), 'utf8'), LANGS = Object.keys(WORDS), MAIL = 'hello@sweetwalk.example';
const get = (more = {}, lang = 'en', method = 'GET') => front.fetch(new Request('https://detour.example/support', { method, headers: { 'accept-language': lang } }), { KNOCKS: { limit: async () => ({ success: true }) }, ...more });

test('the page for help says where to write to us, and without that it is not there at all', async () => {
  for (const lang of LANGS) {
    const r = await get({ CONTACT: MAIL }, lang), html = await r.text(); assert.equal(r.status, 200); assert.ok(html.includes(`<html lang="${lang}">`) && html.includes(`<h1>${WORDS[lang].title}</h1>`) && html.includes(STYLE)); assert.deepEqual([...html.matchAll(/href="([^"]*)"/g)].map(m => m[1]), [`mailto:${MAIL}`, '/privacy']); assert.doesNotMatch(html, /%|undefined/);
    assert.match(r.headers.get('content-security-policy'), /^default-src 'none'; style-src 'sha256-[\w+/]{43}='; base-uri 'none'; form-action 'none'; frame-ancestors 'none'$/); assert.ok((await (await get({ CONTACT: `Jo Madeup <${MAIL}>` }, lang)).text()).includes(WORDS[lang].who.replace('%', 'Jo Madeup')));
  }
  for (const wrong of [undefined, '', 'madeup', 'https://sweetwalk.example', `<b>Jo</b> <${MAIL}>`]) for (const method of ['GET', 'HEAD']) { const r = await get({ CONTACT: wrong }, 'en', method); assert.equal(r.status, 404, `${wrong}`); assert.equal(await r.text(), ''); }
});
test('what it says somebody can tap is called that in the app, and both languages say the same', () => {
  const app = ['YouPages', 'Around', 'FriendsPage', 'FriendScreens', 'AccountPages'].map(f => read(`ios/SweetWalk/Screens/${f}.swift`)).join('\n'), spanish = read('ios/SweetWalkKit/Sources/SweetWalkCore/Spanish.swift'), names = lang => [...JSON.stringify(WORDS[lang]).matchAll(/“([^”]+)”/g)].map(m => m[1]), es = names('es'); assert.equal(names('en').length, 6);
  names('en').forEach((name, i) => { assert.ok(app.includes(`"${name}"`), name); assert.ok(spanish.includes(`"${name}": "${es[i]}"`), es[i]); }); assert.deepEqual(WORDS.en.parts.map(([, t]) => t.includes('%')), WORDS.es.parts.map(([, t]) => t.includes('%')));
});
test('a server is only ready for the App Store with a way to write to us, an end to accounts at Apple, open practice, and no real shop for test money', () => {
  const all = { contact: true, account: true, practice: true }; assert.deepEqual(readiness(all), { ready: true, lacks: [] }); for (const one of Object.keys(all)) for (const no of [false, undefined, '']) assert.deepEqual(readiness({ ...all, [one]: no }), { ready: false, lacks: [one] });
  assert.deepEqual(readiness({ ...all, shops: ['luckyfold.example', 'luckyfold.com'] }), { ready: false, lacks: ['shops'] }); assert.ok(areMadeUp(SHOPS) && SHOPS.size); for (const shop of ['luckyfold.com', 'example.com', 'luckyfold.example.com', 'example', '.example', 'https://luckyfold.example', 'a..example']) assert.ok(!areMadeUp([shop]), shop); assert.deepEqual(Object.keys(LACKS), ['contact', 'account', 'practice', 'shops']);
  // No app asks that, so it's no ask that a phone could need an answer to.
  assert.ok(isReady({ v: 1, do: 'ready' })); for (const wrong of [{ v: 2, do: 'ready' }, { v: 1, do: 'ready', x: 1 }, { v: 1, do: 'rules' }, null]) assert.ok(!isReady(wrong)); assert.ok(!isAsk({ v: 1, do: 'ready' }));
});
const SET = { CONTACT: `Jo Madeup <${MAIL}>`, SIGN_KEY: 'x', SIGN_KEY_ID: 'KEY1234567', APPLE_TEAM: 'ABCDE12345', SQUARE_TEST_KEY: 'x' };
test('the server says so itself, without waking anybody, and never what a setting is', () => kept(async ({ env, ask, starts }) => {
  const says = () => ask({ v: 1, do: 'ready' }); assert.deepEqual(await says(), { ready: true, lacks: [] }); assert.equal(starts(), 0);
  for (const [change, lacks] of [[{ CONTACT: undefined }, ['contact']], [{ CONTACT: 'nobody' }, ['contact']], [{ SIGN_KEY: ' ' }, ['account']], [{ SQUARE_TEST_KEY: undefined }, ['practice']], [{ MONEY: 'live' }, ['practice']], [{ CONTACT: '', APPLE_TEAM: '' }, ['contact', 'account']]]) { const was = { ...env }; Object.assign(env, change); assert.deepEqual(await says(), { ready: false, lacks }, JSON.stringify(change)); for (const name of Object.keys(change)) env[name] = was[name]; }
}, { vars: SET }));
