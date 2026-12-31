// Somebody writes to our address. The letter has to get to us whatever else happens, and whoever wrote it gets the way into the beta once. A mistake here loses letters, or has two programs write to each other all night.
import assert from 'node:assert/strict';
import test from 'node:test';
import { newKey } from '../answers/server.mjs';
import front from '../edge/inside.mjs';
import { cloud } from './cloud.mjs';

const US = 'hello@sweetwalk.example', TEAM = 'team@example.com', LINK = 'https://testflight.apple.com/join/AbCd1234', JO = 'jo@example.com';
/** The server, and letters that come to it. `did` is what was done with each, in order. */
function server(vars = {}) {
  const env = { AT: 'cloud', RUNNER_KEY: newKey(), ANSWERS_KEY: newKey(), OWNER_KEY: newKey(), HELLO_TO: TEAM, BETA_URL: LINK, ...vars }, it = cloud({ env }); Object.assign(env, it.space);
  const comes = async (from = JO, { head = {}, lost, stuck } = {}) => {
    const did = [], message = { from, to: US, headers: new Headers(head), forward: async to => { if (lost) throw new Error('their mailbox is shut'); did.push({ forward: to }); }, reply: async said => { if (stuck) throw new Error('no answer to this one'); did.push({ reply: said }); } };
    const failed = await front.email(message, env, {}).then(() => null, e => e); return { did, failed, answer: did.find(d => d.reply)?.reply };
  };
  return { it, env, comes, all: () => JSON.stringify([...it.names].flatMap(([, one]) => one.storage.db.prepare("SELECT name FROM sqlite_master WHERE type = 'table'").all().flatMap(({ name }) => one.storage.db.prepare(`SELECT * FROM "${name}"`).all()))) };
}

test('hello: a letter goes to our mailbox first, and then whoever wrote it gets the way in, in both languages', async () => {
  const s = server(), { did, answer, failed } = await s.comes(); assert.equal(failed, null); assert.deepEqual(did.map(d => Object.keys(d)[0]), ['forward', 'reply']); assert.equal(did[0].forward, TEAM);
  assert.equal(answer.from.email, US); assert.equal(answer.headers['Auto-Submitted'], 'auto-replied'); assert.equal(answer.text.split(LINK).length, 3); assert.match(answer.text, /Tap Accept[^]*Toca Aceptar/); assert.doesNotMatch(answer.text, /\u2014/);
});
test('hello: somebody who writes again is only passed on, however they write their address, and after a month they are answered again', async t => {
  const s = server(); t.mock.timers.enable({ apis: ['Date'], now: Date.parse('2099-12-01T12:00:00Z') });
  assert.ok((await s.comes()).answer); for (const again of [JO, 'JO@example.com', 'jo+walks@example.com']) assert.deepEqual((await s.comes(again)).did, [{ forward: TEAM }], again); assert.ok((await s.comes('sam@example.com')).answer);
  t.mock.timers.setTime(Date.parse('2099-12-30T12:00:00Z')); assert.equal((await s.comes()).answer, undefined); t.mock.timers.setTime(Date.parse('2099-12-31T12:00:00Z')); assert.ok((await s.comes()).answer);
});
test('hello: a machine is never answered, and its letter gets to us all the same', async () => {
  const s = server(), heads = [{ 'Auto-Submitted': 'auto-replied' }, { 'Auto-Submitted': 'auto-generated' }, { Precedence: 'bulk' }, { Precedence: 'auto_reply' }, { 'List-Id': '<news.example.com>' }, { 'List-Unsubscribe': '<https://example.com/u>' }, { 'X-Auto-Response-Suppress': 'All' }];
  for (const [n, head] of heads.entries()) assert.deepEqual((await s.comes(`p${n}@example.com`, { head })).did, [{ forward: TEAM }], JSON.stringify(head));
  for (const from of ['', '<>', 'mailer-daemon@example.com', 'no-reply@example.com', 'noreply@example.com', 'bounces+17@example.com', 'postmaster@example.com', 'signin@sweetwalk.example', US]) assert.deepEqual((await s.comes(from)).did, [{ forward: TEAM }], from);
  assert.ok((await s.comes('nora@example.com', { head: { 'Auto-Submitted': 'no' } })).answer, 'and a person whose program says that nobody automated it is one');
});
test('hello: when our mailbox is out of reach the sender hears to try again, and nobody is told that we have it', async () => {
  const s = server(), r = await s.comes(JO, { lost: true }); assert.ok(r.failed); assert.deepEqual(r.did, []); assert.ok((await s.comes()).answer, 'the second try is answered like a first one');
  assert.ok((await server({ HELLO_TO: '' }).comes()).failed, 'and without a mailbox no letter is swallowed');
});
test('hello: an answer that does not get off costs nobody the letter, and the next letter is answered', async () => {
  const s = server(), r = await s.comes(JO, { stuck: true }); assert.equal(r.failed, null); assert.deepEqual(r.did, [{ forward: TEAM }]); assert.ok((await s.comes()).answer);
});
test('hello: without a way into the beta letters are only passed on, and so they are once the app is in the store', async () => {
  for (const vars of [{ BETA_URL: '' }, { BETA_URL: 'https://testflight.apple.example/join/AbCd1234' }, { STORE_URL: 'https://apps.apple.com/us/app/sweet-walk/id1234567890' }]) assert.deepEqual((await server(vars).comes()).did, [{ forward: TEAM }]);
});
test('hello: no more than two hundred are answered in a day, and nothing that is kept says who wrote', async () => {
  const s = server(); let n = 0; for (let i = 0; i < 205; i++) if ((await s.comes(`walker${i}@example.com`)).answer) n++; assert.equal(n, 200); assert.doesNotMatch(s.all(), /walker|example/);
});
