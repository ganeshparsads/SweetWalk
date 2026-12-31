// What the list of people who'd like to try the app early has to get right, wherever it's kept. The same cases run on this computer's SQLite and in Cloudflare's own runtime (beta.test.mjs, workerd.test.mjs). Everybody in here is made up.
import assert from 'node:assert/strict';
import { Beta, LIST, people } from '../edge/beta.mjs';

/** It's a day that Cloudflare's own clock never gets to. */
const DAY = 86_400_000, NOON = Date.parse('2099-12-28T12:00:00Z');
export const JO = 'jo@sweetwalk.example', SAM = 'sam@sweetwalk.example', ALEX = 'alex@sweetwalk.example';

/** The object, with a clock that only moves when it's told to. `signs` is what the form's side of it says, `owner` is the owner's, and `did` is everything it has asked its storage for since it was last looked at. */
export function list(storage, { t = NOON, most } = {}) {
  const did = [], it = { t }, one = new Beta({ storage: { sql: { exec: (q, ...more) => { did.push(q); return storage.sql.exec(q, ...more); } } } }, {}, { now: () => it.t, ...(most && { most }) }), post = async (host, say) => { const r = await one.fetch(new Request(`http://${host}/`, { method: 'POST', body: JSON.stringify(say) })); return r.ok ? r.json() : r.status; };
  return Object.assign(it, { signs: async mail => { const r = await post('detour', { mail }); return r.is ?? r; }, asks: say => post('detour', say), owner: say => post(LIST, say), did: () => did.splice(0), rows: () => storage.sql.exec('SELECT * FROM beta').toArray().map(r => ({ ...r })) });
}
const MOST = more => ({ all: 100, day: 100, page: 200, ...more });

export const CASES = {
  async 'the beta: an address is kept with its day, and nothing else is'(storage) {
    const it = list(storage); assert.equal(await it.signs(JO), 'done'); assert.deepEqual(it.rows(), [{ mail: JO, day: '2099-12-28' }]); it.t += DAY; assert.equal(await it.signs(SAM), 'done'); assert.deepEqual((await it.owner({})).rows, [{ mail: JO, day: '2099-12-28' }, { mail: SAM, day: '2099-12-29' }]);
  },
  async 'the beta: whoever is on the list hears what somebody new hears, and as much is done for it'(storage) {
    const it = list(storage); await it.signs(SAM); it.did(); const first = await it.signs(JO), did = it.did(); it.t += DAY; await it.signs(ALEX); it.did(); const again = await it.signs(JO); assert.deepEqual([again, it.did()], [first, did], 'or the quicker answer would say who is there');
    assert.equal(await it.signs(JO.toUpperCase()), 'done'); assert.deepEqual(it.rows().find(r => r.mail.toLowerCase() === JO), { mail: JO, day: '2099-12-28' }, 'and it stays the way it was'); assert.equal(it.rows().length, 3);
  },
  async 'the beta: on a full list everybody hears that it is full, whoever is there already too'(storage) {
    const it = list(storage, { most: MOST({ all: 2 }) }); await it.signs(JO); await it.signs(SAM); assert.deepEqual([await it.signs(ALEX), await it.signs(JO)], ['later', 'later']); assert.equal(it.rows().length, 2); await it.owner({ forget: SAM }); assert.equal(await it.signs(ALEX), 'done');
  },
  async 'the beta: there is a most for a day, and the next one begins again'(storage) {
    const it = list(storage, { most: MOST({ day: 2 }) }); for (const mail of [JO, JO, JO, SAM]) assert.equal(await it.signs(mail), 'done', 'the same one again takes no room'); assert.equal(await it.signs(ALEX), 'later');
    // An object that starts again counts what is there.
    assert.equal(await list(storage, { t: it.t, most: MOST({ day: 2 }) }).signs(ALEX), 'later'); it.t += DAY; assert.equal(await it.signs(ALEX), 'done');
  },
  async 'the beta: what is no address never gets in'(storage) {
    const it = list(storage), long = `${'j'.repeat(254 - '@sweetwalk.example'.length)}@sweetwalk.example`; assert.equal(long.length, 254);
    for (const wrong of ['', 'jo', 'jo@', '@sweetwalk.example', `${JO}, ${SAM}`, `Jo Madeup <${JO}>`, `${JO}?cc=${SAM}`, `"><script>alert(1)</script>${JO}`, `${JO}\n${SAM}`, `j${long}`, null, 7, [JO], { mail: JO }]) assert.equal(await it.signs(wrong), 404, JSON.stringify(wrong)); assert.deepEqual(it.rows(), []);
    assert.equal(await it.signs(` ${JO} `), 'done', 'a space beside it is nobody\'s fault'); assert.equal(await it.signs(long), 'done'); assert.deepEqual(it.rows().map(r => r.mail).sort(), [long, JO].sort());
  },
  async 'the beta: only the owner\'s side of it reads or forgets'(storage) {
    const it = list(storage); await it.signs(JO); for (const say of [{}, { after: '' }, { forget: JO }, { forget: 'all' }]) assert.equal(await it.asks(say), 404, JSON.stringify(say)); assert.deepEqual(await it.asks({ mail: SAM, forget: 'all', after: '' }), { is: 'done' }); assert.equal(it.rows().length, 2);
  },
  async 'the beta: the owner reads all of it, however long it is, and takes off one or all'(storage) {
    const it = list(storage, { most: MOST({ page: 2 }) }), ask = ({ v, do: what, ...say }) => { assert.deepEqual([v, what], [1, 'beta']); return it.owner(say); }, all = ['a', 'b', 'c', 'd', 'e'].map(n => `${n}@sweetwalk.example`); assert.equal(await people(ask), 'Nobody is on the list.');
    for (const mail of all.toReversed()) await it.signs(mail); const text = await people(ask); assert.deepEqual(text.split('\n'), ['Would like to try it early: 5', ...all.map(mail => `  2099-12-28  ${mail}`)], 'by their letters, so nobody can see who came after whom');
    assert.equal(await people(ask, ['forget', 'C@SweetWalk.example']), "It's off the list."); assert.equal(await people(ask, ['forget', all[2]]), "That one wasn't on the list."); assert.ok(!(await people(ask)).includes(all[2]));
    for (const wrong of [['forget'], ['forget', 'everybody'], ['forgot', all[0]], ['all']]) await assert.rejects(people(ask, wrong), /forget jo@sweetwalk\.example/); assert.equal(it.rows().length, 4, 'and a slip of the hand forgets nobody');
    assert.equal(await people(ask, ['forget', 'all']), 'The list is empty now. There were 4 on it.'); assert.deepEqual(it.rows(), []); await it.signs(JO); assert.equal(await people(ask, ['forget', 'all']), 'The list is empty now. There was 1 on it.'); await assert.rejects(people(async () => null), /didn't answer/);
  },
};
