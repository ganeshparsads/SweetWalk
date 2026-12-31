// That nobody outside can read anything private here, in any file that git keeps. private.mjs knows the kinds, and public.mjs looks for the same in a copy that's about to be opened.
// What's planted stands in pieces, because this file is looked through as well.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import test from 'node:test';
import { files } from './apple.mjs';
import { KINDS, OURS, found, print, say, through, within } from './private.mjs';

const ROOT = fileURLToPath(new URL('..', import.meta.url)), mail = (who, where) => `${who}@${where}`, folder = '/' + ['Users', 'maria', 'work'].join('/');
/** One of each kind, and more where a kind has several shapes. */
const PLANTED = [
  ['a key', `the key is ${'swy_key_' + '0a1b2c3d'.repeat(4)}`], ['a key', `ADAPTION_KEY=${'sk-' + 'Ab3'.repeat(9)}`], ['a key', '-----BEGIN ' + `PRIVATE KEY-----\n${'MIGTAgEA'.repeat(8)}\n`], ['a key', `{"token": "${'aB3dE5gH'.repeat(5)}"}`], ['a key', ['eyJhbGciOiJFUzI1NiJ9', 'eyJzdWIiOiIxMjM0NTYifQ', 'c2lnbmF0dXJlLWhlcmU'].join('.')],
  ['a mail address', `write to ${mail('maria.lopez', 'gmail.com')}`], ['a mail address', `(${mail('team', 'sweetwalk.app')})`], ['a phone number', `call ${['415', '867', '5309'].join('-')}`],
  ["somebody's folder", `see ${folder}`], ["somebody's folder", '/private' + '/tmp/claude'], ["somebody's folder", '/Volumes' + '/Disk one'], ['a team number', `DEVELOPMENT_TEAM = ${'8K3F' + 'Q2Z7LM'};`],
  ["somebody's device", 'on Maria’s ' + 'iPhone'], ["somebody's device", "Maria's " + 'MacBook Pro'], ["somebody's device", `id ${'00008130' + '-000A1B2C3D4E5F60'}`],
  ["a server's address", 'https://walk-7x2q' + '.onrender.com/today'], ["a server's address", 'helper.maria-lopez' + '.workers.dev'], ["a server's address", 'quiet-lake' + '.trycloudflare.com'], ["somebody's repository", 'github.com' + '/maria-lopez/walks'], ['a website nobody looked at', 'their menu, https://' + 'mariasbakery.com/menu'],
];
const kinds = (...args) => [...new Set(found(...args).map(f => f.what))];

test('there is nothing private in any file that git keeps', () => {
  const all = files(); assert.ok(all.length > 500, 'every file is looked at');
  assert.deepEqual([...new Set(through(ROOT, all).map(say))], []);
});
test('each kind of private thing is noticed where it is planted, and what is found is never repeated', () => {
  for (const [what, text] of PLANTED) { const all = found(`one\ntwo ${text}`); assert.ok(all.some(f => f.what === what), `${what} in: ${text}`); for (const f of all) assert.deepEqual(Object.keys(f), ['what', 'line']); assert.ok(all.some(f => f.line === 2)); }
  assert.deepEqual([...new Set(PLANTED.map(([what]) => what))].sort(), [...new Set(KINDS.map(k => k.what))].sort(), 'none of the kinds goes without an example');
  const [, secret] = PLANTED[0], [one] = through(ROOT, ['README.md']).concat(found(secret).map(f => ({ file: 'README.md', ...f }))); assert.equal(say(one), 'README.md:1 has a key in it');
});
test('names that no shape gives away are known by their fingerprint, alone or in twos, however they are written', () => {
  const ours = { 'a name of the team': [print('Zebulon'), print('Quincy Vandermeer')], "a real shop's name": [print('crumb lane')] }, is = text => kinds(text, { ours });
  for (const text of ["Zebulon's drawing", 'const ZEBULON = 1', 'zebulon.example', '"quincy  vandermeer"', 'quincy-vandermeer/walks']) assert.deepEqual(is(text).filter(w => w === 'a name of the team'), ['a name of the team'], text);
  assert.deepEqual(is('at Crumb Lane'), ["a real shop's name"]); assert.deepEqual(is('Quincy went. Vandermeer stayed.\nA crumb in the lane'), []);
  for (const [what, all] of Object.entries(OURS)) { assert.ok(all.length, what); for (const p of all) assert.match(p, /^[\da-f]{12}(?: [\da-f]{12})?$/, 'only ever as a fingerprint'); }
  assert.equal(spawnSync(process.execPath, [fileURLToPath(new URL('private.mjs', import.meta.url)), 'Quincy Vandermeer'], { encoding: 'utf8' }).stdout.trim(), print('quincy vandermeer'));
});
test("it's also found in a picture, in a file's own name, and in a file that is a key", () => {
  const picture = Buffer.concat([Buffer.from([0x89, 0x50, 0, 1, 2, 0xff]), Buffer.from(`made in ${folder}/film`), Buffer.from([0, 0xfe, 3])]); assert.deepEqual(within('docs/art/one.png', picture), [{ what: "somebody's folder", line: 1 }]);
  assert.deepEqual(within(`docs/${mail('maria', 'gmail.com')}.md`, Buffer.from('fine')).map(f => f.what), ['a mail address']); for (const f of ['.env', 'edge/.dev.vars', 'ios/AuthKey.p8', 'ios/dist.p12', 'a.mobileprovision']) assert.deepEqual(within(f, Buffer.from('fine')), [{ what: 'a key', line: 0 }], f);
});
test("our made-up people, the public addresses and the numbers in our tests aren't taken for somebody's", () => {
  for (const text of ['hello@sweetwalk.app', 'jo@nowhere.madeup', 'write to somebody@example.com', '/Users/somebody/walks', '/Users/jo/x', '(503) 555-0142', 'https://luckyfold.example/menu', 'https://your-server.onrender.com/today', 'https://sweetwalk.app/try', 'https://square.link/u/x', 'https://secret@square.link/u/x', 'icon@2x.png', 'https://www.wikidata.org/wiki/Q123456789', 'M250 44V2703303V350', "'BEGIN PRIVATE KEY'", 'swy_key_…', "Jo's iPhone"]) assert.deepEqual(kinds(text), [], text);
  assert.deepEqual(kinds("Jo's iPhone, jo@nowhere.madeup", { strict: true }), ["somebody's device", 'a mail address'], 'only what a release says may not even name those');
});
