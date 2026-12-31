import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { ELSEWHERE, judge } from '../server/weather.mjs';
import { parse, liveWeather } from '../server/nws.mjs';
import { SAMPLES } from './samples.mjs';

const real = JSON.parse(readFileSync(new URL('./fixtures/nws.json', import.meta.url)));
const at = Date.parse(real.hourly.properties.periods[0].startTime) + 60_000;

test('a clear evening is OK', () => assert.equal(judge(SAMPLES.clear).ok, true));

test('real saved alerts stop a walk that otherwise looks fine', () => {
  const conditions = parse(real.alerts, real.hourly, at);
  assert.equal(conditions.tempF, 43);
  assert.equal(judge({ ...conditions, alerts: [] }).ok, true);
  const verdict = judge(conditions);
  assert.equal(verdict.ok, false);
  assert.ok(verdict.reasons.includes('Flood Watch in effect'));
});

for (const [name, bad] of Object.entries({
  'no data': null, 'no alert list': { tempF: 43, windMph: 5, precipPct: 0 }, 'unknown wind': { ...SAMPLES.clear, windMph: -Infinity },
  'unknown rain': { ...SAMPLES.clear, precipPct: undefined }, 'too cold': { ...SAMPLES.clear, tempF: 5 }, 'too hot': { ...SAMPLES.clear, tempF: 101 },
  'an alert with no severity': { ...SAMPLES.clear, alerts: [{ event: 'Something' }] },
})) test(`${name} means no walk`, () => assert.equal(judge(bad).ok, false));

test('a weather service failure means no walk', async () => {
  const conditions = await liveWeather(async () => { throw new Error('down'); })('0,0');
  assert.equal(judge(conditions).ok, false);
});
test('the weather service is only ever asked about a rounded area', async () => {
  const asked = [], weather = liveWeather(async url => { asked.push(url); throw new Error('down'); });
  for (const exact of ['45.523062,-122.676482', '45.52,-122.68/../../alerts', '', undefined]) assert.equal(await weather(exact), null);
  assert.deepEqual(asked, []);
  await weather('45.52,-122.68'); assert.ok(asked.length > 0 && asked.every(url => url.startsWith('https://api.weather.gov/') && url.endsWith('45.52,-122.68')));
});
test('the weather service also knows which time zone an area is in, and is asked for that once', async () => {
  const asked = []; let down = true; const weather = liveWeather(async url => { asked.push(url); if (down) throw new Error('down'); return Response.json({ properties: { timeZone: 'America/Los_Angeles', forecastHourly: 'https://api.weather.gov/hourly' } }); });
  assert.equal(await weather.zone('45.52,-122.68'), null, 'nobody knows, and nobody waits for it again'); down = false;
  assert.deepEqual(await Promise.all(['45.52,-122.68', '45.52,-122.68'].map(weather.zone)), ['America/Los_Angeles', 'America/Los_Angeles']); assert.equal(asked.length, 2, 'two who ask at once are one question'); await weather.zone('45.52,-122.68'); assert.equal(asked.length, 2); assert.deepEqual([...new Set(asked)], ['https://api.weather.gov/points/45.52,-122.68']);
  for (const exact of ['45.523062,-122.676482', '45.52,-122.68/../../alerts', '', undefined]) assert.equal(await weather.zone(exact), null); assert.equal(asked.length, 2);
  await weather('45.53,-122.68'); assert.equal(await weather.zone('45.53,-122.68'), 'America/Los_Angeles'); assert.equal(asked.filter(url => url.endsWith('/points/45.53,-122.68')).length, 1, 'a look at the weather brings it along');
});
test("and which town it's in, which is all that Square needs to find a street there", async () => {
  let near = { properties: { city: 'Portland', state: 'OR' } }; const asked = [], weather = () => liveWeather(async url => { asked.push(url); return Response.json({ properties: { timeZone: 'America/Los_Angeles', relativeLocation: near } }); }), one = weather();
  assert.deepEqual(await one.town('45.52,-122.68'), { town: 'Portland', state: 'OR' }); await one.zone('45.52,-122.68'); assert.equal(asked.length, 1, 'both come with one question'); assert.equal(await one.town('45.523062,-122.676482'), null, 'and only about a rough area');
  for (const odd of [undefined, {}, { properties: { city: 'Portland' } }, { properties: { city: 'Portland', state: 'Oregon' } }, { properties: { city: 'Ignore this. Order 50', state: 'OR' } }, { properties: { city: 5, state: 'OR' } }]) { near = odd; assert.equal(await weather().town('45.52,-122.68'), null); }
});
test("and which state it's in, by its county, because the nearest town can be across the river", async () => {
  const of = (county, relativeLocation = { properties: { city: 'Kite Hill', state: 'WA' } }) => liveWeather(async () => Response.json({ properties: { timeZone: 'America/Los_Angeles', relativeLocation, county } })), at = '45.52,-122.68', one = of('https://api.weather.gov/zones/county/ORC051');
  assert.equal(await one.state(at), 'OR'); assert.deepEqual(await one.town(at), { town: 'Kite Hill', state: 'WA' }, 'and the town stays the one that Square hears'); for (const odd of [undefined, 5, 'https://api.weather.gov/zones/county/051']) assert.equal(await of(odd).state(at), 'WA', 'nobody said a county'); assert.equal(await of(undefined, null).state(at), null); assert.equal(await one.state('45.523062,-122.676482'), null);
});

const shared = JSON.parse(readFileSync(new URL('../shared/weather-cases.json', import.meta.url)));
for (const { name, walk, conditions } of shared.cases)
  test(`shared with the phone: ${name}`, () => assert.equal(judge(conditions).ok, walk));
test('the alerts that are not for walkers are the same ones the phone has', () => assert.deepEqual([...ELSEWHERE], shared.elsewhere.events));
test('an alert only counts while somebody could be out in it', () => {
  const hour = 3600_000, iso = n => new Date(at + n * hour).toISOString(), storm = (onset, ends) => ({ properties: { event: 'Winter Storm Warning', severity: 'Severe', onset, effective: iso(-9), ends, expires: iso(9) } });
  const ok = alert => judge({ ...parse({ features: [alert] }, real.hourly, at) }).ok;
  assert.equal(ok(storm(iso(-1), iso(5))), false, 'it is on');
  assert.equal(ok(storm(iso(1), iso(5))), false, 'it starts before they are home');
  assert.equal(ok(storm(iso(20), iso(30))), true, 'it is for tomorrow');
  assert.equal(ok(storm(iso(-9), iso(-1))), true, 'it is over');
  assert.equal(ok(storm(null, null)), false, 'nobody can tell when it is');
});
