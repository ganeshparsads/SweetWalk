// When a place is open, as our own code reads it. The table has the shapes real websites have, with days, times and names that are made up.
import assert from 'node:assert/strict';
import test from 'node:test';
import { dataOf } from '../server/data.mjs';
import { fromData, fromMap, fromWords, marksOf, ownHours, stretches } from '../server/hours.mjs';
import { walk } from '../server/visible.mjs';

const DAYS = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'], SUNDAY = '2026-12-27', at = t => { const [h, m = 0] = t.split(':').map(Number); return h * 60 + m; };
/** "Mo-Fr 8-18, Sa 9-14, Su x" as a week. A day nobody said anything about is null, x is shut, and 17-26 ends at two the next morning. */
const week = s => { if (s === null) return null; const all = Array(7).fill(null); for (const part of s.split(', ')) { const [days, times] = part.split(' '), [a, b = a] = days.split('-').map(d => DAYS.indexOf(d)); for (let d = a; ; d = (d + 1) % 7) { all[d] = times === 'x' ? [] : times.split('+').map(t => t.split('-').map(at)); if (d === b) break; } } return all; };
const words = (lines, name = 'Lucky Fold') => fromWords([lines], SUNDAY, name)?.week ?? null;

/** What a website says in words, and the week it means. Null is where it's better to say nothing. */
const TABLE = [
  ['a day and its times on one line', ['Monday 8am - 6pm', 'Tuesday 8am - 6pm', 'Wednesday 8am - 6pm', 'Thursday 8am - 9pm', 'Friday 8am - 9pm', 'Saturday 9am - 3pm', 'Sunday closed'], 'Mo-We 8-18, Th-Fr 8-21, Sa 9-15, Su x'],
  ['short days in capitals, with a long dash', ['MON–FRI 7am–4pm', 'SAT–SUN 8am–2pm'], 'Mo-Fr 7-16, Sa-Su 8-14'],
  ['the time below its day', ['Monday', '11:00 am – 8:00 pm', 'Tuesday', '11:00 am – 8:00 pm', 'Wednesday', 'Closed', 'Thursday', '11:00 am – 8:00 pm', 'Friday', '11:00 am – 10:00 pm', 'Saturday', '12:00 pm – 10:00 pm', 'Sunday', '12:00 pm – 6:00 pm'], 'Mo-Tu 11-20, We x, Th 11-20, Fr 11-22, Sa 12-22, Su 12-18'],
  ['every piece of the time on a line of its own', ['Hours', 'Mon', '9:00', 'am', '-', '5:00', 'pm', 'Tue', '9:00', 'am', '-', '5:00', 'pm', 'Wed', 'Closed'], 'Mo-Tu 9-17, We x'],
  ['days in one column and times in the next', ['Hours', 'Mon - Thu', 'Fri - Sat', 'Sunday', '11am - 9pm', '11am - 11pm', '12pm - 8pm'], 'Mo-Th 11-21, Fr-Sa 11-23, Su 12-20'],
  ['two columns, and one day has lunch and dinner', ['Hours', 'Mon - Thu', 'Fri - Sat', 'Sunday', '11am - 2pm', '5pm - 9pm', '11am - 10pm', '12pm - 8pm'], 'Mo-Th 11-14+17-21, Fr-Sa 11-22, Su 12-20'],
  ['two columns that could be dealt out in two ways', ['Hours', 'Mon - Fri', 'Saturday', '9am - 11am', '1pm - 3pm', '4pm - 6pm'], null],
  ['two columns, and a day off that nobody wrote down', ['Hours', 'Monday', 'Tuesday', '9am - 12pm', '1pm - 5pm'], null],
  ['the time before the day', ['10am-6pm Tuesday-Friday', '10am-4pm Saturday', 'Closed Sunday & Monday'], 'Tu-Fr 10-18, Sa 10-16, Su-Mo x'],
  ['all week, in a word', ['Open daily 11am - 10pm'], 'Mo-Su 11-22'],
  ['seven days a week', ['Open 7 days a week from 6:30am to 3pm'], 'Mo-Su 6:30-15'],
  ['every day but one', ['Open 11am-9pm', 'Closed Mondays'], 'Mo x, Tu-Su 11-21'],
  ['every day but one, the other way round', ['Closed Tuesdays', 'Open 8am - 2pm'], 'Tu x, We-Mo 8-14'],
  ['all days, and one that differs', ['Tuesday - Saturday 10am - 5pm', 'Thursday 10am - 8pm'], 'Tu-We 10-17, Th 10-20, Fr-Sa 10-17'],
  ['no am or pm, and only one thing it can mean', ['Tuesday - Sunday 11 - 9'], 'Tu-Su 11-21'],
  ['"11 to 9"', ['Every day 11 to 9'], 'Mo-Su 11-21'],
  ['no am or pm, and two things it can mean', ['Monday - Saturday 7 - 11'], null],
  ['an evening that could be a morning', ['Thursday - Saturday 6 - 10'], null],
  ['pm said once, for an evening', ['Hours', 'Wed - Sat 5-10pm'], 'We-Sa 17-22'],
  ['pm said once, for a whole day', ['Hours', 'Wed - Sat 11-10pm'], 'We-Sa 11-22'],
  ['a clock with 24 hours', ['Mo-Fr 08:00-18:30', 'Sa 09:00-14:00'], 'Mo-Fr 8-18:30, Sa 9-14'],
  ['until late at night', ['Hours', 'Thu - Sat 5pm - 2am', 'Sun 5pm - midnight'], 'Th-Sa 17-26, Su 17-24'],
  ['from noon', ['Daily noon - 8pm'], 'Mo-Su 12-20'],
  ['all day and all night', ['Open 24 hours, 7 days a week'], 'Mo-Su 0-24'],
  ['24/7', ['Open 24/7'], null],   // no day and nothing else, so it could be the website's own shop
  ['lunch and dinner on one line', ['Tuesday - Saturday 11:30am - 2:30pm, 5pm - 9pm'], 'Tu-Sa 11:30-14:30+17-21'],
  ['lunch and dinner under names of their own', ['Lunch', 'Tuesday - Friday 11am - 2pm', 'Dinner', 'Tuesday - Saturday 5pm - 9pm'], 'Tu-Fr 11-14+17-21, Sa 17-21'],
  ['lunch and dinner without am or pm', ['Lunch: Mon-Fri 11-2', 'Dinner: Mon-Fri 5-9'], 'Mo-Fr 11-14+17-21'],
  ['weekdays and weekends', ['Weekdays 7am - 7pm', 'Weekends 8am - 5pm'], 'Mo-Fr 7-19, Sa-Su 8-17'],
  ['days in a row with commas', ['Mon, Wed, Fri: 10am - 4pm', 'Tue, Thu: 12pm - 6pm'], 'Mo 10-16, Tu 12-18, We 10-16, Th 12-18, Fr 10-16'],
  ['a line that goes on with the next', ['Monday to', 'Friday', '8am to 5pm'], 'Mo-Fr 8-17'],
  ['a happy hour is not when it opens', ['Tuesday - Sunday 4pm - 11pm', 'Happy hour', 'Tuesday - Friday 4pm - 6pm'], 'Tu-Su 16-23'],
  ['only a happy hour', ['Happy Hour Monday - Friday 3-6pm'], null],
  ['a kitchen that closes before the bar', ['Bar', 'Wed - Sun 4pm - 1am', 'Kitchen hours', 'Wed - Sun 4pm - 10pm'], null],   // "Bar" could be next door
  ['a kitchen that closes before the house', ['Hours', 'Wed - Sun 4pm - 1am', 'Kitchen hours', 'Wed - Sun 4pm - 10pm'], 'We-Su 16-22'],
  ['two shops', ['Pine Street', 'Mon - Sun 7am - 6pm', 'Harbor Road', 'Mon - Sun 9am - 9pm'], 'Mo-Su 9-18'],
  ['two shops that have hardly an hour together', ['Pine Street', 'Mon - Sun 7am - 1pm', 'Harbor Road', 'Mon - Sun 12pm - 9pm'], null],
  ['summer and winter', ['Summer Hours', 'Mon - Sun 9am - 9pm', 'Winter Hours', 'Mon - Sun 11am - 7pm'], null],   // and nobody says when one ends
  ['the same twice, at the top and at the bottom', ['Hours', 'Mon - Fri 9am - 5pm', 'Our story', 'Hours', 'Mon - Fri 9am - 5pm'], 'Mo-Fr 9-17'],
  ['a few evenings and nothing that says whose', ['Thu - Sat 7pm - 10pm'], null],
  ['a contradiction', ['Hours', 'Monday 9am - 5pm', 'Monday 11am - 8pm', 'Tuesday 9am - 5pm'], null],
  ['hours without days', ['Hours', '11am - 9pm'], null],
  ['only days', ['Open Tuesday through Saturday'], null],
  ['events every week', ['Trivia every Tuesday 7pm - 9pm', 'Karaoke Fridays 9pm - 1am', 'Live music Saturday 8pm - 11pm'], null],
  ['the hours of the telephone', ['Customer support', 'Monday - Friday 9am - 5pm'], null],
  ['a street and a phone number', ['120 W 12th St', 'Call 555 0100 ext 11-9'], null],
  ['the first Friday of the month', ['First Fridays 6pm - 9pm'], null],
  ['taco night', ['Taco Tuesday 4pm - 9pm', 'Wing Wednesday 4pm - 9pm'], null],
  ['days in Spanish', ['Horario', 'Lunes a Viernes 9am - 6pm', 'Sábado 10am - 3pm', 'Domingo cerrado'], 'Mo-Fr 9-18, Sa 10-15, Su x'],
  ['a sentence out of a paragraph', ['We bake everything by hand in the back of the shop. Our hours are 8am-4pm Tuesday thru Friday and 9am-2pm on Saturday. Come and say hello to the cat.'], 'Tu-Fr 8-16, Sa 9-14'],
  ['a week that is only for a party', ['Join us for the big winter market in the yard. The shop will be open 10am-10pm Thursday thru Sunday. Bring a friend and a warm hat.'], null],
  ['daytime, evening, and the whole house above both', ['The house', 'Fri - Sun 8am - 3pm, 5pm - 9pm', 'Tue - Thu 8am - 3pm', 'Hours', 'Tue - Sun 8am - 3pm', 'Hours', 'Fri - Sun 5pm - 9pm'], 'Tu-Th 8-15, Fr-Su 8-15+17-21'],
  ['brackets with an aside', ['Monday - Friday 8am - 4pm (kitchen closes a bit earlier)', 'Saturday 9am - 1pm (rain or shine)'], 'Mo-Fr 8-16, Sa 9-13'],
  ['the state of Missouri is no Monday', ['12 Elm Street, Smallville, MO 64999', 'Open daily 9am - 5pm'], 'Mo-Su 9-17'],
];
test('the table of what websites say, and what it means', () => {
  assert.ok(TABLE.length > 45, `${TABLE.length} rows`); const wrong = [];
  for (const [what, lines, is] of TABLE) try { assert.deepEqual(words(lines), week(is)); } catch { wrong.push(`${what}: ${JSON.stringify(words(lines))}`); }
  assert.deepEqual(wrong, []);
});

/** What a phone gets: every stretch of the eight days, without the year. */
const said = (hours, day = SUNDAY, many = 8) => stretches(hours, day, many)?.map(s => s.map(t => t.slice(5)).join(' to ')) ?? null, from = (...lines) => fromWords([lines], SUNDAY, 'Lucky Fold');
test('eight days, with what is said about some of them', () => {
  assert.deepEqual(said(from('Open daily 11am - 9pm', 'Closed New Year\'s Day')), ['12-27T11:00 to 12-27T21:00', '12-28T11:00 to 12-28T21:00', '12-29T11:00 to 12-29T21:00', '12-30T11:00 to 12-30T21:00', '12-31T11:00 to 12-31T21:00', '01-02T11:00 to 01-02T21:00', '01-03T11:00 to 01-03T21:00']);
  const holidays = (...lines) => said(from('Hours', 'Mon - Sun 11am - 9pm', ...lines)).filter(s => /^(?:12-31|01-0[12])/.test(s));
  assert.deepEqual(holidays("New Year's Eve 11am - 3pm", "New Year's Day closed"), ['12-31T11:00 to 12-31T15:00', '01-02T11:00 to 01-02T21:00']); assert.deepEqual(holidays('Holiday hours', 'Dec 31: 11am - 3pm', 'Jan 1: closed'), ['12-31T11:00 to 12-31T15:00', '01-02T11:00 to 01-02T21:00']);
  assert.deepEqual(holidays('Thursday, December 31 11am - 3pm', 'Friday, January 1 closed'), ['12-31T11:00 to 12-31T15:00', '01-02T11:00 to 01-02T21:00']); assert.deepEqual(holidays('Closed 12/31 & 1/1'), ['01-02T11:00 to 01-02T21:00']); assert.deepEqual(holidays('Closed December 30 - January 2'), [], 'from one date to another, over the end of the year');
  assert.deepEqual(holidays('Wednesday, December 31 closed').length, 3, "a date that isn't that weekday is from another year"); assert.deepEqual(holidays('Closed December 31, 2024').length, 3, 'and so is one that says so'); assert.deepEqual(holidays('Closed Easter Sunday').length, 3);
  assert.deepEqual(holidays('We are closed on these days', 'December 31', "New Year's Day"), ['01-02T11:00 to 01-02T21:00']); assert.deepEqual(holidays('Closed for the holidays', 'December 31 - January 1'), ['01-02T11:00 to 01-02T21:00']);
  assert.deepEqual(holidays('Holiday hours', 'December 30', 'Closed', 'December 31', '11am - 3pm'), ['12-31T11:00 to 12-31T15:00', '01-01T11:00 to 01-01T21:00', '01-02T11:00 to 01-02T21:00'], 'and what is closed is the day before it');
  assert.equal(holidays('Closed on Christmas Day', "Regular hours on New Year's Eve and New Year's Day").length, 3); assert.equal(holidays('Closed for the holidays', "Normal hours on New Year's Eve").length, 3);
});
test('two days a year nearly nobody opens, so only somebody who says so does', () => {
  const day = '2026-12-22', on = (...lines) => stretches(fromWords([['Open daily 11am - 9pm', ...lines]], day, ''), day, 8).filter(([f]) => f.startsWith('2026-12-25')); assert.deepEqual(on(), []); assert.deepEqual(on('Christmas Day 10am - 2pm'), [['2026-12-25T10:00', '2026-12-25T14:00']]); assert.equal(stretches(from('Open daily 11am - 9pm'), '2026-11-24', 8).filter(([f]) => f.startsWith('2026-11-26')).length, 0);
});
test('past midnight, all night, and what touches is one', () => {
  assert.deepEqual(said(from('Hours', 'Sat - Sun 5pm - 2am')), ['12-27T00:00 to 12-27T02:00', '12-27T17:00 to 12-28T02:00', '01-02T17:00 to 01-03T02:00', '01-03T17:00 to 01-04T02:00'], 'the night before today is part of today');
  assert.deepEqual(said(from('Open 24 hours, 7 days a week')), ['12-27T00:00 to 01-04T00:00']); assert.deepEqual(said(from('Hours', 'Mon - Sun 11am - midnight', 'Fri 11am - 3am'), '2026-12-28', 5).slice(-2), ['12-31T11:00 to 01-01T00:00', '01-01T11:00 to 01-02T03:00']); assert.equal(said(null), null); assert.equal(said({ week: null, days: { '2026-12-31': [] } }), null, 'one day off says nothing about the others');
  assert.deepEqual(said({ week: Array(7).fill([]), days: {} }), []);
});
test('the days of a clock change have the hours of any other day, on the clock on the wall', () => {
  // Clocks go back on November 1, 2026 and forward on March 14, 2027. One of those days has 25 hours and the other 23, and a sign on a door doesn't care.
  for (const [day, on, next] of [['2026-10-28', '2026-11-01', '2026-11-02'], ['2027-03-10', '2027-03-14', '2027-03-15']]) {
    const all = stretches(from('Hours', 'Mon - Sun 8am - 1am'), day, 8); assert.equal(all.length, 9); assert.deepEqual(all[0], [`${day}T00:00`, `${day}T01:00`]); assert.ok(all.slice(1).every(([f, t]) => f.endsWith('T08:00') && t.endsWith('T01:00'))); assert.deepEqual(all.find(([f]) => f.startsWith(on)), [`${on}T08:00`, `${next}T01:00`]);
  }
});

const page = html => { const p = walk(html, { url: 'https://luckyfold.example/', own: ['luckyfold.example'], cells: true }); return { ...p, things: dataOf(p) }; }, ld = data => `<script type="application/ld+json">${typeof data === 'string' ? data : JSON.stringify(data)}</script>`, told = (html, place = { name: 'Lucky Fold' }) => fromData(page(html).things, SUNDAY, place);
const place = more => ({ '@context': 'https://schema.org', '@type': 'Restaurant', name: 'Lucky Fold', ...more }), hours = (dayOfWeek, opens, closes, more) => ({ '@type': 'OpeningHoursSpecification', dayOfWeek, opens, closes, ...more }), ALL = 'Monday Tuesday Wednesday Thursday Friday Saturday Sunday'.split(' ');
/** What a website says to programs, in the shapes there are, and the week it means. */
const DATA = [
  ['days as words, times with seconds', ld(place({ openingHoursSpecification: [hours(ALL.slice(0, 5), '11:00:00', '21:00:00'), hours('Saturday', '12:00', '22:00')] })), 'Mo-Fr 11-21, Sa 12-22'],
  ['days as addresses at schema.org', ld(place({ openingHoursSpecification: ALL.slice(1).map(d => hours(`https://schema.org/${d}`, '8am', '3pm')) })), 'Tu-Su 8-15'],
  ['both times in one', ld(place({ openingHoursSpecification: hours(ALL, '11am - 11pm') })), 'Mo-Su 11-23'],
  ['past midnight, until midnight, and a minute before it', ld(place({ openingHoursSpecification: [hours(['Friday', 'Saturday'], '17:00', '02:00'), hours('Sunday', '17:00', '00:00'), hours('Thursday', '17:00', '23:59')] })), 'Th 17-24, Fr-Sa 17-26, Su 17-24'],
  ['a day off, written as midnight to midnight or without times', ld(place({ openingHoursSpecification: [hours('Monday', '00:00', '00:00'), hours('Tuesday'), hours(ALL.slice(2), '10:00', '18:00')] })), 'Mo-Tu x, We-Su 10-18'],
  ['lunch and dinner', ld(place({ openingHoursSpecification: [hours(ALL.slice(0, 5), '11:00', '14:00', { description: 'Lunch' }), hours(ALL.slice(0, 5), '11:00', '14:00')].concat(hours(ALL.slice(0, 5), '17:00', '21:00')) })), 'Mo-Fr 11-14+17-21'],
  ['the hours of the dining room beside those for delivery', ld(place({ openingHoursSpecification: [hours(ALL, '11:00', '21:00', { description: 'Dine-In' }), hours(ALL, '11:00', '23:00', { description: 'Delivery' })] })), 'Mo-Su 11-21'],
  ['one text', ld(place({ openingHours: 'Mo,Tu,We 11:30-14:00' })), 'Mo-We 11:30-14'],
  ['a list of texts', ld(place({ openingHours: ['Mo-Sa 11:00-14:30', 'Mo-Th 17:00-21:30', 'Fr-Sa 17:00-22:00'] })), 'Mo-Th 11-14:30+17-21:30, Fr-Sa 11-14:30+17-22'],
  ['deep inside, in a graph', ld({ '@graph': [{ '@type': 'WebSite', name: 'x' }, { '@type': 'WebPage', about: [[place({ openingHours: 'Mo-Su 09:00-20:00' })]] }] }), 'Mo-Su 9-20'],
  ['somewhere else on the page, by its number', ld({ '@graph': [place({ openingHoursSpecification: { '@id': '#hours' } }), { '@id': '#hours', ...hours(ALL, '07:00', '13:00') }] }), 'Mo-Su 7-13'],
  ['written into the tags', '<div itemscope itemtype="https://schema.org/CafeOrCoffeeShop"><b itemprop="name">Lucky Fold</b><meta itemprop="openingHours" content="Mo-Fr 07:00-16:00"><meta itemprop="openingHours" content="Sa 08:00-14:00"></div>', 'Mo-Fr 7-16, Sa 8-14'],
  ['the same with entries', `<div itemscope itemtype="http://schema.org/Restaurant">${['Monday', 'Tuesday'].map(d => `<p itemprop="openingHoursSpecification" itemscope itemtype="http://schema.org/OpeningHoursSpecification"><link itemprop="dayOfWeek" href="http://schema.org/${d}">${d} <time itemprop="opens" content="10:00">10 am</time> to <time itemprop="closes" content="19:00">7 pm</time></p>`).join('')}</div>`, 'Mo-Tu 10-19'],
  ['broken: a line break inside a text, a comma too many, a comment around it', ld(`//<![CDATA[\n{"@type":"Bakery","name":"Lucky\nFold","openingHours":["Mo-Su 07:00-15:00",],}\n//]]>`), 'Mo-Su 7-15'],
  ['broken past help', ld('{"@type":"Bakery","openingHours":"Mo-Su 07:00-15:00"'), null],
  ['nobody has filled it in', ld(place({ openingHours: '' })), null],
  ['what the website builder puts there', ld(place({ openingHoursSpecification: ALL.map(d => hours(d, '09:00', '17:00')) })), null],
  ['of two shops, this one', ld([place({ openingHours: 'Mo-Su 10:00-20:00' }), { '@type': 'Store', name: 'Corner Market', openingHours: 'Mo-Su 06:00-23:00' }]), 'Mo-Su 10-20'],
  ['two branches with the same name', ld([place({ openingHours: 'Mo-Su 10:00-20:00' }), place({ openingHours: 'Mo-Fr 08:00-18:00' })]), 'Mo-Fr 10-18, Sa-Su x'],
  ['a branch in another town', ld([place({ geo: { latitude: 45.51, longitude: -122.67 }, openingHours: 'Mo-Su 10:00-20:00' }), place({ geo: { latitude: 44.05, longitude: -123.09 }, openingHours: 'Mo-Fr 08:00-18:00' })]), 'Mo-Su 10-20'],
  ['the hours of the telephone, a shop inside, and a show', ld(place({ contactPoint: { '@type': 'ContactPoint', hoursAvailable: hours(ALL, '08:00', '20:00') }, department: { '@type': 'Store', openingHours: 'Mo-Su 12:00-14:00' }, event: { '@type': 'Event', location: { '@type': 'Place', openingHours: 'Mo-Su 01:00-02:00' } } })), null],
  ['until the next morning, in a shop that opens at eleven', ld(place({ openingHoursSpecification: [hours(ALL.slice(0, 5), '11:00', '09:00'), hours('Saturday', '11:00', '21:00')] })), null],
  ['a day nobody knows', ld(place({ openingHoursSpecification: hours('Someday', '10:00', '20:00') })), null],
];
test('what websites say to programs, in every shape there is', () => {
  const wrong = []; for (const [what, html, is] of DATA) try { assert.deepEqual(told(html, { name: 'Lucky Fold', area: '45.52,-122.68' })?.week ?? null, week(is)); } catch { wrong.push(`${what}: ${JSON.stringify(told(html))}`); } assert.deepEqual(wrong, []);
});
test('special days for programs: with dates, and shut without times', () => {
  const h = told(ld(place({ openingHoursSpecification: [hours(ALL, '11:00', '21:00'), { validFrom: '2026-12-31', validThrough: '2026-12-31', opens: '11:00', closes: '15:00' }, { validFrom: '2027-01-01', validThrough: '2027-01-02', opens: '00:00', closes: '00:00' }, hours('Monday', '01:00', '02:00', { validFrom: '2025-01-01', validThrough: '2025-12-31' })] })));
  assert.deepEqual(said(h).slice(1), ['12-28T11:00 to 12-28T21:00', '12-29T11:00 to 12-29T21:00', '12-30T11:00 to 12-30T21:00', '12-31T11:00 to 12-31T15:00', '01-03T11:00 to 01-03T21:00']);
});

/** OpenStreetMap's own language, and the days from Thursday, December 24, 2026 on. */
const MAP = [
  ['Mo-Fr 08:00-18:00; Sa 09:00-14:00; Su off', ['24T08:00-18:00', '26T09:00-14:00', '28T08:00-18:00', '29T08:00-18:00']], ['Mo-Fr 08:00-18:00, Sa 09:00-14:00', ['24T08:00-18:00', '26T09:00-14:00', '28T08:00-18:00', '29T08:00-18:00']], ['We-Th 11:30-14:00,17:00-21:00', ['24T11:30-14:00', '24T17:00-21:00']],
  ['Th-Fr 17:00-02:00', ['24T17:00-02:00']], ['Mo-Su 10:00-20:00; Dec 24 10:00-13:00; Dec 25-27 off', ['24T10:00-13:00', '28T10:00-20:00', '29T10:00-20:00']], ['Dec 25-28 off; Mo-Su 10:00-20:00', ['24T10:00-20:00', '29T10:00-20:00']], ['Mo-Su,PH 10:00-20:00', ['24T10:00-20:00', '25T10:00-20:00', '26T10:00-20:00', '27T10:00-20:00', '28T10:00-20:00', '29T10:00-20:00']],
  ['Apr-Oct Mo-Su 08:00-20:00; Nov-Mar Mo-Su 10:00-16:00', ['24T10:00-16:00', '26T10:00-16:00', '27T10:00-16:00', '28T10:00-16:00', '29T10:00-16:00']], ['24/7', ['24T00:00-00:00', '26T00:00-00:00']], ['Mo,Su 12:00-17:00', ['27T12:00-17:00', '28T12:00-17:00']],
  ['Mo-Su sunrise-sunset', null], ['Mo-Fr 10:00-18:00 "by appointment"', null], ['week 1-20 Mo-Fr 08:00-12:00', null], ['Mo-Fr 08:00+', null], ['closed "for good"', null], ['', null], ['whenever', null], ['Mo-Fr 25:99-26:00', null], [undefined, null], ['Mo-Fr 08:00-18:00 || "ask"', null], ['Mo[1] 10:00-12:00', null], ['Mo-Fr 08:00-18:00; easter off', null], ['Mo-Fr 08:00-18:00; 2026 Dec 28 off', null], ['Mo-Fr 08:00-18:00 unknown', null],
];
test('what OpenStreetMap says, in its own language', () => {
  const day = '2026-12-24', short = ([f, t]) => `${f.slice(8)}-${t.slice(11)}`, wrong = []; for (const [rule, is] of MAP) { const got = stretches(fromMap(rule, day), day, 6)?.map(short) ?? null; try { assert.deepEqual(got, is); } catch { wrong.push(`${rule}: ${JSON.stringify(got)}`); } } assert.deepEqual(wrong, []);
  // January 18, 2027 is a public holiday on which nearly everybody opens.
  const king = rule => stretches(fromMap(rule, '2027-01-16'), '2027-01-16', 4).map(short), all = ['16T10:00-20:00', '17T10:00-20:00', '18T10:00-20:00', '19T10:00-20:00'], W = 'Mo-Su 10:00-20:00';
  assert.deepEqual(king(W), all); assert.deepEqual(king(`${W}; PH off`), all.toSpliced(2, 1)); assert.deepEqual(king(`PH off; ${W}`), all, 'the last one counts'); assert.deepEqual(king(`${W}; PH 12:00-16:00`), all.with(2, '18T12:00-16:00')); assert.deepEqual(king(`${W}; SH off`), all, 'nobody here knows when schools are out');
});

test('programs and people hear the same, or only what is in both counts', () => {
  const both = (data, ...lines) => ownHours([page(`${ld(place({ openingHours: data }))}${lines.map(l => `<p>${l}</p>`).join('')}`)], SUNDAY, { name: 'Lucky Fold' })?.week ?? null;
  assert.deepEqual(both('Mo-Fr 08:00-18:00', 'Hours', 'Mon - Fri 8am - 6pm'), week('Mo-Fr 8-18')); assert.deepEqual(both('Mo-Su 08:00-20:00', 'Hours', 'Mon - Sat 9am - 8pm'), week('Mo-Sa 9-20, Su x')); assert.equal(both('Mo-Su 08:00-20:00', 'Hours', 'Fri - Sun 6pm - 11pm'), null, 'and when hardly anything is, nothing does'); assert.deepEqual(both('Mo-Fr 08:00-18:00', 'We bake bread.'), week('Mo-Fr 8-18')); assert.deepEqual(both('Mo-Su 09:00-17:00', 'Hours', 'Mon - Fri 11am - 8pm'), week('Mo-Fr 11-20'), "what the website builder put there isn't theirs");
  assert.equal(both('Mo-Su 11:00-21:00', 'Open May through October, daily 11am - 9pm'), null, 'and in December it would be shut'); assert.deepEqual(both('Mo-Su 11:00-21:00', 'Patio season', 'May through October, daily 5pm - 9pm'), week('Mo-Su 11-21'));
  const hill = html => ownHours([page(`${ld(place({ openingHours: ['Tu-Sa 10:00-17:00', 'Su 11:00-15:00'] }))}${html}`)], SUNDAY, { name: 'Kite Hill Arts' })?.week ?? null, of = (who, ...lines) => `<h3>${who}</h3>${lines.map(l => `<p>${l}</p>`).join('')}`, OPEN = 'Tuesday-Saturday: 10am-5pm', OFF = 'Closed Sundays and Mondays';
  assert.deepEqual(hill(of('The Shop at Kite Hill', OFF, OPEN) + of('Main Gallery', OFF, OPEN)), week('Tu-Sa 10-17, Su-Mo x'), 'a day that is closed for the shop and for the gallery is closed');
  assert.deepEqual(hill(of('The Shop at Kite Hill', OPEN) + of('Main Gallery', OPEN)), week('Tu-Sa 10-17, Su 11-15'), 'nobody says anything about Sunday');
  assert.deepEqual(hill(of('The Shop at Kite Hill', OFF, OPEN) + of('Main Gallery', OPEN, 'Sunday: 11am-3pm')), week('Tu-Sa 10-17, Su 11-15, Mo x'), 'the gallery is open on the Sunday that the shop is not');
});
test('the kitchen, the last people they let in, and a place that is gone', () => {
  const own = (...lines) => ownHours([page(lines.map(l => `<p>${l}</p>`).join(''))], SUNDAY, { name: 'Lucky Fold' }), H = ['Hours', 'Wed - Sun 4pm - 1am'];
  assert.deepEqual(own(...H, 'Kitchen closes at 10pm').week, week('Mo-Tu x, We-Su 16-22').map((d, i) => i < 2 ? null : d)); assert.deepEqual(own(...H, 'Last seating 9:30 pm').week, week('We-Su 16-21:30')); assert.deepEqual(own(...H, 'The kitchen is where it all started, 9 years ago').week, week('We-Su 16-25'));
  for (const gone of ['We are permanently closed', 'Temporarily closed for renovations', 'Closed for the season', 'We are closed until further notice']) assert.deepEqual(said(own(...H, gone)), [], gone); assert.deepEqual(own(...H, 'Closed for the holidays'), { week: null, days: {}, unsure: true }, 'and when nobody says how long, nobody knows'); assert.deepEqual(own(...H, 'The patio is closed for the season').week, week('We-Su 16-25'));
  assert.equal(own('Nothing here says when'), null);
});

test('a place that has closed for good is told from one that is only shut, and from a part of it or a neighbor that has', () => {
  const own = (...lines) => ownHours([page(lines.map(l => /^</.test(l) ? l : `<p>${l}</p>`).join(''))], SUNDAY, { name: 'Lucky Fold' }), H = ['Hours', 'Wed - Sun 4pm - 1am'], good = l => own(l)?.gone ?? false;
  for (const l of ['We are permanently closed', 'PERMANENTLY CLOSED', 'Lucky Fold has permanently closed', 'Sadly, Lucky Fold is now permanently closed. Thank you!', '<h1>Lucky Fold</h1><p>Permanently closed</p>', 'This location is permanently closed', 'We have closed for good.', 'After 12 years we have closed our doors.', 'We have closed.', 'Closed for good on December 1, 2026', 'Cerrado permanentemente']) { assert.equal(good(l), true, l); assert.deepEqual(own(l).week, week('Mo-Su x'), l); }
  for (const l of ['Temporarily closed for renovations', 'Closed for the season', 'Closed until further notice', 'We are closed indefinitely', 'Our Pearl District location is permanently closed', '<h3>Harbor Road</h3><p>Permanently closed</p>', 'We have permanently closed our Elm Street store', 'Our ballroom has permanently closed', 'The kitchen has closed', 'The shop next door has permanently closed', 'The old mill closed its doors in 1987', 'The patio is permanently closed', 'Permanently closed on Mondays', 'Closed for Good Friday', 'We will close for good on January 15', 'Sorry, we have closed for the day']) assert.equal(good(l), false, l);
  assert.equal(own(...H, 'We are permanently closed').gone, true, 'what was there before can still stand there'); assert.equal(own(...H, 'We have closed.').gone, undefined, 'but this could be about tonight, when they say when they are open'); assert.equal(own(...H).gone, undefined);
});
test("the last link of a website's menu is no heading for what comes after it", () => {
  const nav = (...links) => `<ul>${links.map(l => `<li><a href="/${l}">${l}</a></li>`).join('')}</ul>`, own = html => ownHours([page(html)], SUNDAY, { name: 'Lucky Fold' })?.week ?? null, H = '<p>Mon - Sun 11am - 9pm</p>', all = week('Mo-Su 11-21');
  for (const last of ['Events', 'Gift shop', 'Catering', 'Happy Hour']) { assert.deepEqual(own(nav('Menu', 'Our story', last) + H), all, last); assert.equal(own(`<h3>${last}</h3>${H}`), null, `${last}, and a heading`); }
  assert.equal(own(`<h3><a href="/catering">Catering</a></h3>${H}`), null, 'one link alone can be a heading'); assert.deepEqual(own(nav('Menu', 'Our story', 'Catering').replaceAll('</li>', '') + H), all, 'however old the website is');
});

const SIXTEEN = Array.from({ length: 16 }, (_, i) => new Date(Date.UTC(2026, 11, 27 + i)).toISOString().slice(0, 10)), H = ['Hours', 'Mon - Sun 11am - 9pm'], DAILY = 'Mo-Su 11-21', DESK = 'At the box office you get seats for whatever is on here and in the hall next door, and for a few of the matches.';
/** "12-31 11-15, 01-01..01-03 x": the dates that aren't like their week, one by one or from one to another. */
const dates = s => Object.fromEntries(s.split(', ').flatMap(part => { const [when, times] = part.split(' '), [a, b = a] = when.split('..').map(d => SIXTEEN.findIndex(x => x.endsWith(d))); return SIXTEEN.slice(a, b + 1).map(d => [d, times === 'x' ? [] : times.split('+').map(t => t.split('-').map(at))]); }));
const table = (...rows) => `<table>${rows.map(r => `<tr>${r.map(c => `<td>${c}</td>`).join('')}</tr>`).join('')}</table>`, cell = (a, b) => `<div><div>${a}</div><div>${b}</div></div>`;
/** The kinds of things a person reads right away and a program gets wrong, with words made up in the shape real websites have: the lines, or all of the page where it matters how it's built, the week they mean, and the dates of the next sixteen that aren't like it. Null is when nobody can know. */
const KINDS = {
  'a break they take': [
    [[...H, 'Lucky Fold will be closed December 22 through January 5. It will be good to see you back on Wednesday, January 6.'], DAILY, '12-27..01-05 x'], [[...H, 'Closed until January 11'], DAILY, '12-27..01-10 x'], [[...H, 'Winter Break 12/21/26 to 1/15/27'], DAILY, '12-27..01-11 x'], [[...H, 'Winter Break12/21/26 to 1/8/27'], DAILY, '12-27..01-08 x'],
    [[...H, 'OUR WINTER CLOSURE', 'DEC 22, 2026–JAN 8, 2027'], DAILY, '12-27..01-08 x'], [[...H, 'Closed for the season'], 'Mo-Su x'], [[...H, 'Closed for the winter. Reopening March 1.'], DAILY, '12-27..01-11 x'], [[...H, "We're taking a little break! Back January 6."], DAILY, '12-27..01-05 x'], [[...H, 'Lucky Fold is closed at the moment and will reopen Thursday, January 7.'], DAILY, '12-27..01-06 x'],
    [[...H, 'Closed Dec 24 – Jan 1. Back to normal hours January 2.'], DAILY, '12-27..01-01 x'], [[...H, 'Closed December 31 and January 1. We reopen January 4.'], DAILY, '12-31..01-03 x'], [[...H, 'Closed for the month of January'], DAILY, '01-01..01-11 x'], [[...H, "We close at 5pm on New Year's Eve and will be closed New Year's Day."], DAILY, '12-31 11-17, 01-01 x'], [[...H, "We're open until 1am on New Year's Eve"], DAILY],
    [[...H, 'Closed December 20, 2025 through January 3, 2026'], DAILY], [[...H, 'Closed July 1 through July 14'], DAILY], [[...H, 'The patio is closed until March 1'], DAILY], [[...H, 'Orders are closed until January 5'], DAILY], [[...H, 'This exhibition closes January 3'], DAILY], [[...H, 'Winter Break Camp: December 28 – January 1, 9am–3pm'], DAILY], [[...H, 'We are close to the park'], DAILY], [[...H, "Starting in February 2027, we're back at the old mill on Harbor Road."], DAILY], [[...H, 'Is Lucky Fold closed for the holidays?'], DAILY],
    [['Kite Hill History Center', 'Mon - Sun 10am - 5pm', 'Heron Sports Museum', 'Mon - Sun 10am - 5pm', 'Stonebridge Village', "REOPENS JUNE'27"], 'Mo-Su 10-17', '', 'Kite Hill History Center'], [['Kite Hill History Center', 'Mon - Sun 10am - 5pm', 'Heron Sports Museum', 'Mon - Sun 10am - 5pm', 'Stonebridge Village', 'Holiday hours Dec. 23 to Jan. 2'], 'Mo-Su 10-17', '', 'Kite Hill History Center'], [['Kite Hill History Center', 'Mon - Sun 10am - 5pm', 'Heron Sports Museum', 'Mon - Sun 10am - 5pm', 'Stonebridge Village', "REOPENS JUNE'27"], 'Mo-Su 10-17', '12-27..01-11 x', 'Stonebridge Village'], [['Kite Hill History Center', 'Mon - Sun 10am - 5pm', 'Heron Sports Museum', 'Mon - Sun 10am - 5pm', 'Stonebridge Village', 'Temporarily closed'], 'Mo-Su x', '', 'Stonebridge Village'],
  ],
  'a break, and nobody says how long': [
    [[...H, 'We are closed for the holidays'], null], [[...H, 'Happy holidays! We will be closed Dec'], null], [[...H, 'Closed for winter break. See you in January!'], null], [[...H, 'Over the Holidays – NO EVENTS!'], null], [[...H, 'Holiday hours Dec. 23 to Jan. 2', '555 0100'], null], [[...H, 'Opening times are show-dependent'], null], [[...H, 'We are closing our doors for good on December 31.'], null],
    [['Pine Street', 'Mon - Sun 7am - 6pm', 'Harbor Road', 'Mon - Sun 9am - 9pm', 'Harbor Road is closed until January 11'], null], [['Pine Street', 'Mon - Sun 7am - 6pm', 'Harbor Road', 'Mon - Sun 9am - 9pm', 'Mill Lane', 'Temporarily closed'], null],
    [['Pine Street', '7am - 6pm', 'Harbor Road', 'Mon - Sun 9am - 9pm', 'Mill Lane', 'Temporarily closed'], null], [['Pine Street', '7am - 6pm', 'Harbor Road', 'Mon - Sun 9am - 9pm', 'Mill Lane', 'Reopens in June 2027'], null], [['Pine Street', '7am - 6pm', 'Harbor Road', 'Mon - Sun 9am - 9pm', 'Mill Lane', "Reopens June '27"], null],
  ],
  'a break, in other words': [
    [[...H, "We won't be open on New Year's Day"], DAILY, '01-01 x'], [[...H, 'We will not be open December 28 or 29'], DAILY, '12-28..12-29 x'], [[...H, "We're on holiday until January 6"], DAILY, '12-27..01-05 x'], [[...H, 'Gone fishing until January 9'], DAILY, '12-27..01-08 x'], [[...H, 'Closed until the new year'], DAILY, '12-27..01-01 x'], [[...H, 'Closed between Christmas and New Year'], DAILY, '12-27..01-01 x'],
    [[...H, 'Due to the holidays we are closed until Tuesday'], DAILY, '12-27..12-28 x'], [[...H, 'Reopening Tuesday'], DAILY, '12-27..12-28 x'], [[...H, 'Closed tomorrow'], DAILY, '12-28 x'], [[...H, 'We will be closed the week of January 4'], DAILY, '01-04..01-10 x'], [[...H, 'We will return January 5'], DAILY, '12-27..01-04 x'], [[...H, 'We open January 15'], DAILY, '12-27..01-11 x'], [[...H, 'Our last day of business will be January 2'], DAILY, '01-03..01-11 x'], [[...H, 'This location has closed'], 'Mo-Su x'],
    [[...H, 'Closing at 3 on NYE, closed NYD'], DAILY, '12-31 11-15, 01-01 x'], [[...H, "Open New Year's Day at noon"], DAILY, '01-01 12-21'], [[...H, 'Dec 31 open until 3'], DAILY, '12-31 11-15'], [[...H, '12/31: 11-3 1/1: Closed'], DAILY, '12-31 11-15, 01-01 x'], [[...H, 'Closed December 23 – January 5', 'Closed this week while we try out a new oven'], DAILY, '12-27..01-05 x'],
    [[...H, 'We open January 15 at 7pm with a new show'], DAILY], [[...H, 'We open early on December 31'], DAILY], [[...H, 'The Heron Band returns January 5'], DAILY], [[...H, 'Back in January we moved to Mill Lane'], DAILY], [[...H, 'One more evening with the play we wrote back in March!'], DAILY], [[...H, 'We may be closed due to weather'], DAILY], [[...H, 'Last day of the exhibition is January 3'], DAILY], [[...H, 'Our new store opens January 15'], DAILY],
    ...['Closed this week', 'Closed until next week', 'We are closed due to a fire', 'Reopening mid-January', 'Closed until January', 'Back in January!', 'We will reopen soon', 'Happy holidays, see you in the new year!', 'Limited hours December 28 – 31', 'We will be closing permanently on January 2', 'Grand opening January 15'].map(l => [[...H, l], null]),
  ],
  'open for a part of the year': [
    [[...H, 'Open May through October'], DAILY, '12-27..01-11 x'], [[...H, 'Season: May 1 - October 31'], DAILY, '12-27..01-11 x'], [[...H, 'Open for the season April 1'], DAILY, '12-27..01-11 x'], [[...H, 'Closed in the winter'], 'Mo-Su x'], [[...H, 'We are now closed for the 2026 season'], 'Mo-Su x'], [[...H, "We'll be back in the spring!"], 'Mo-Su x'], [[...H, 'Reopening Spring 2027'], 'Mo-Su x'], [[...H, 'Our season has ended'], null],
    [[...H, 'Winter hours: weekends only'], DAILY, '12-28..01-01 x, 01-04..01-08 x, 01-11 x'], [[...H, 'In January we are open Thursday to Sunday'], DAILY, '01-04..01-06 x, 01-11 x'], [[...H, 'In winter we close at 6pm'], DAILY, '12-27..01-11 11-18'],
    [['Open May - October, Wed - Sun 11am - 9pm'], null], [['Open daily May through October 11am-9pm'], null], [['Open April - December, daily 11am - 9pm'], null], [['Summer: daily 11am - 9pm', 'Winter: Fri - Sun 11am - 5pm'], null], [['Winter hours: daily 11am - 5pm', 'Summer hours: Fri - Sun 11am - 9pm'], null], [['Winter hours: Fri - Sun 11am - 5pm'], 'Fr-Su 11-17'],
    [[...H, "We're open for the season!"], DAILY], [[...H, 'The garden is open May through October'], DAILY], [[...H, 'Patio season: May - October'], DAILY], [[...H, 'Oyster season is September through April'], DAILY], [[...H, 'Summer hours: weekends only'], DAILY], [[...H, 'Closed in the summer'], DAILY], [[...H, 'See you this winter!'], DAILY], [[...H, 'Our famous plum cake is back!'], DAILY], [[...H, 'In winter we close the kitchen window'], DAILY],
  ],
  'a closed day beside open ones': [
    [['Closed Monday & Tuesday. Open 9am - 5pm'], 'Mo-Tu x, We-Su 9-17'], [['Open Thursday to Monday, closed Tuesday and Wednesday, 8am - 3pm'], 'Th-Mo 8-15, Tu-We x'], [['Closed Tuesday, open Wednesday - Monday 11am - 9pm'], 'Tu x, We-Mo 11-21'], [['Closed Monday, Tue - Sun 11am - 9pm'], 'Mo x, Tu-Su 11-21'], [['Closed Sunday & Monday, Tuesday to Saturday 10 - 6'], 'Su-Mo x, Tu-Sa 10-18'], [['Mon & Tue closed, Wed 9am - 5pm, Thu - Sun 9am - 7pm'], 'Mo-Tu x, We 9-17, Th-Su 9-19'], [['9am - 5pm, closed Tues & Wed'], 'Tu-We x, Th-Mo 9-17'],
    ...['Closed Monday & Tuesday 9am - 5pm', 'Closed Sun, Mon 11am - 9pm', 'Closed on Sunday, Monday & Tuesday 11am - 9pm', '9am - 5pm Tues, Wed closed', '9am - 5pm Thu - Mon, Tue, Wed closed'].map(l => [['Hours', l], null]),
    [[...H, 'Our story', 'We are closed on Mondays'], 'Mo x, Tu-Su 11-21'], [[...H, 'Come by for a slice of cake whenever you like. We are closed on Mondays. We have been baking here for years.'], 'Mo x, Tu-Su 11-21'], [[...H, 'Come by for a slice of cake whenever you like. The gift shop next door is closed on Mondays. We have been baking here for years.'], DAILY],
  ],
  'what else stands on the line': [
    [['123 Elm Street, Smallville, OH 00100 Mon-Tue Closed, Wed-Fri 9am-2pm, Sat-Sun 7am-1pm. (555) 555-0100'], 'Mo-Tu x, We-Fr 9-14, Sa-Su 7-13'], [['Open daily 11am - 9pm • 123 Elm Street • (555) 555-0100'], DAILY], [['(555) 555-0100 Mon-Sat 8am-6pm'], 'Mo-Sa 8-18'], [['Call (555) 555-0100 Mon-Fri 9am-5pm'], null],
    [['Open daily 10am - 5pm, last admission 4:15pm'], 'Mo-Su 10-16:15'], [['Tue - Sun 10am - 5pm (last entry 4:30pm)'], 'Tu-Su 10-16:30'], [['Monday - Saturday 10am - 5pm with last tour at 4pm'], 'Mo-Sa 10-16'], [[...H, 'Last tour at 4pm'], DAILY],
    [['Hours', 'Open', 'Closed', 'Monday', 'CLOSED', 'Tuesday', '9 a.m.', '4 p.m.', 'Wednesday', '9 a.m.', '4 p.m.', 'Thursday', '9 a.m.', '4 p.m.', 'Friday', '9 a.m.', '4 p.m.'], 'Mo x, Tu-Fr 9-16'], [['Hours', 'Closed', 'Tuesday', '9 a.m. - 4 p.m.', 'Wednesday', '9 a.m. - 4 p.m.', 'Thursday', '9 a.m. - 4 p.m.'], 'Tu-Th 9-16'], [['Hours', 'Monday', 'Closed', 'Tuesday', '9 a.m. - 4 p.m.'], 'Mo x, Tu 9-16'],
  ],
  'another part of the year': [
    [['Hours', 'Monday - Sunday: Closed', 'Hours Spring 2027', '1/20/27 to 5/14/27', 'Monday - Friday: 10:00 am-8:00 pm'], 'Mo-Su x'], [['Hours', 'Tue - Sun 10am - 5pm', 'Summer Hours (June 1 – Labor Day)', 'Mon - Sun 9am - 8pm'], 'Tu-Su 10-17'], [['Hours', 'Tue - Sun 10am - 5pm', 'Spring hours from March 1', 'Mon - Sun 9am - 8pm'], 'Tu-Su 10-17'],
    [['Winter Hours (November 1 – March 31)', 'Fri - Sun 10am - 4pm', 'Summer Hours (April 1 – October 31)', 'Mon - Sun 9am - 8pm'], 'Fr-Su 10-16'], [['Hours', 'Nov – Mar: Fri–Sun 10am–4pm', 'Apr – Oct: Daily 10am–6pm'], 'Fr-Su 10-16'], [[...H, 'Starting January 5', 'Wed - Sun 11am - 8pm'], DAILY, '01-05 x, 01-06..01-10 11-20, 01-11 x'],
    [['Hours Spring 2027', '1/20/27 to 5/14/27', 'Monday - Friday: 10:00 am-8:00 pm'], null], [['We are open daily from 10am to 5pm, May 1 through October 31.'], null], [['Hours', 'Tue - Sun 10am - 5pm', 'Summer Hours', 'Mon - Sun 9am - 8pm'], null], [['Summer Hours', 'Tue - Sun 10am - 5pm'], null], [['Winter Hours', 'Tue - Sun 10am - 5pm'], 'Tu-Su 10-17'], [['Spring Street', 'Mon - Sun 7am - 6pm'], 'Mo-Su 7-18'],
  ],
  'the same words, typed another way': [
    [[...H, 'New Year’s Eve | 10 AM - 2 PM', 'New Year’s Day', '1 PM - 5 PM'], DAILY, '12-31 10-14, 01-01 13-17'], [[...H, 'New Year‘s Eve: 11am - 3pm', 'New Year´s Day: closed'], DAILY, '12-31 11-15, 01-01 x'], [["New Year's Eve/Day: Closed", ...H], DAILY, '12-31..01-01 x'], [[...H, 'Closed DEC-31-2026'], DAILY, '12-31 x'],
    [['Hours', 'Mon – Fri 8 am − 6 pm', 'Fri + Sat 5pm - 1am'], null], [['Hours', 'Mon – Thu 8 am − 6 pm', 'Fri + Sat 5pm - 1am'], 'Mo-Th 8-18, Fr-Sa 17-25'], [['Hours', 'Tuesday–Friday: 7:30a.m.–6 p.m.'], 'Tu-Fr 7:30-18'], [['Hours', 'MondayClosed', 'Tue11:00 am – 8:00 pmWed11:00 am – 8:00 pm'], 'Mo x, Tu-We 11-20'],
  ],
  'the hours of something else': [
    [['Box Office', 'Hours', 'Mon - Fri 10am - 5pm'], null], [['The box office is open Tuesday through Friday from 1pm to 4pm, and you can collect your seats there.'], null], [['BOX OFFICE', 'Phone Calls: Mon - Thu 9 AM - 4 PM', 'In-person: Wed - Sat noon - 4 PM'], null], [['The phone lines here are open Monday - Thursday 8am - 4pm. At any other time you can leave a message.'], null], [['Phone: 555 555 0100', 'Mon - Sun: 10:00 am - 9:00 pm'], 'Mo-Su 10-21'],
    [['Hours', 'Tue - Sun 10am - 9pm', 'Hall Tickets @ Box Office', DESK, 'Hours*', 'Monday – Friday: 1 pm–5 pm'], 'Tu-Su 10-21'], [['Hall Tickets @ Box Office', DESK, 'Hours*', 'Monday – Friday: 1 pm–5 pm'], null], [['Box Office', DESK, 'The Kettle', 'Hours', 'Mon - Fri 1pm - 5pm'], 'Mo-Fr 13-17'],
    [['Stay for Happy Hour', '3pm – 6pm Daily', 'Located in Smallville', '10am – Midnight Sunday to Thursday', '10am-2am Friday & Saturday'], 'Su-Th 10-24, Fr-Sa 10-26'], [['MON-SUN, 4PM-7PM', 'happy hour', 'Sit with us by the window.'], null], [['Happy Hour', 'Mon - Fri 4pm - 7pm', 'Open Daily 11am - 10pm'], 'Mo-Su 11-22'], [['Hours', 'Sunday', 'Happy Hour: 4:00-6:00pm', 'Dinner: 6:00-9:00pm', 'Monday', 'Closed', 'Tuesday', 'Dinner: 6:00-10:00pm'], 'Mo x, Tu 18-22, Su 18-21'],
    [['7 Elm Street', 'Mon – Thur 10am – 9pm', 'Fri & Sat 10am – 10pm', 'Sun 10am – 8pm', 'For Lunch | Mondays - Friday 10AM - 2:30PM'], 'Mo-Th 10-21, Fr-Sa 10-22, Su 10-20'], [['Hours', 'Mon - Sat 11am - 9pm', 'Brunch', 'Sunday 10am - 2pm'], 'Mo-Sa 11-21, Su 10-14'], [[...H, 'Catering', 'Mon - Fri 8am - 4pm'], DAILY], [['Pickup Hours', 'Wed - Sat 10am - 2pm'], null], [[...H, 'Kitchen opens at 4pm'], DAILY], [[...H, 'Kitchen closes at 8pm'], 'Mo-Su 11-20'], [[...H, 'Final entry 45 minutes before closing'], 'Mo-Su 11-20:15'],
    [['Hours', 'Wed - Sun 10am - 2pm', 'Something else', 'Museum Hours:', 'Wednesday – Sunday,', '10 am – 5 pm'], 'We-Su 10-17', '', 'Heron Museum of Art'], [['Cafe Hours', 'Tue - Sun 9am - 3pm'], null, '', 'Heron Museum of Art'], [['Cafe Hours', 'Tue - Sun 9am - 3pm'], 'Tu-Su 9-15', '', 'The Kettle'],
  ],
  "what's on, among the events": [
    [['Daily', '6:00 pm – 8:00 pm', 'Music in the Yard', 'January 9', '2:00 pm – 5:00 pm', 'Open Studio'], null], [['Daily 10am - 4pm', 'January 9', 'Gallery Talk'], null], [['Pottery for beginners', 'Mon - Fri 6pm - 8pm', 'Tickets'], null], [['January 8', 'Side B', 'Hours: Daily 10am - 4pm', 'January 9', 'Gallery Talk'], 'Mo-Su 10-16'], [['12 Elm Street, Smallville', 'Daily 10am - 4pm', 'January 9', 'Gallery Talk'], 'Mo-Su 10-16'], [['January 8', 'Side B', 'Mon - Thu 11am - 9pm', 'Fri - Sun 11am - 11pm', 'January 9'], 'Mo-Th 11-21, Fr-Su 11-23'],
  ],
  'a day that somebody named': [
    [['Open Hours: Sun | Mon | Wed | Thurs', '10am - 8pm', 'Tuesday: 3pm-8pm', 'Weekend Hours: | Fri & Sat |', '10am - 9pm'], 'Mo 10-20, Tu 15-20, We-Th 10-20, Fr-Sa 10-21, Su 10-20'], [['Weekday Hours', '9am - 5pm', 'Weekend Hours', '10am - 4pm'], 'Mo-Fr 9-17, Sa-Su 10-16'], [['Dinner', 'Monday - Thursday | 5pm - 9pm', 'Friday & Saturday', 'Dining Room | 5pm – 10pm', 'Bar | Open until 1am', 'Sunday | 5pm - 8pm'], 'Mo-Th 17-21, Fr-Sa 17-22, Su 17-20'],
    [['Hours', 'Mon - Thu 11am - 9pm', 'Friday 5pm - late', 'Saturday 11am - 11pm'], null], [['Hours', 'Wed - Sat 8am - 2pm', 'Sunday 8am until sold out'], null], [['Hours', 'Mon - Fri 9am - 5pm', 'Saturday', 'We love Saturdays', 'Sunday 10am - 2pm'], null], [['Hours', 'Tue - Sat 10am - 5pm', 'Sunday & Monday by appointment only'], 'Tu-Sa 10-17'], [['Hours', 'Tue - Sat 10am - 5pm or by appointment'], 'Tu-Sa 10-17'], [['Hours', 'Tue - Sat 10am - 5pm by appointment only'], null],
  ],
  'all days but some': [
    [['Open daily (except Tuesday)', '3pm - 12am'], 'Mo 15-24, Tu x, We-Su 15-24'], [['Open daily 10am - 5pm except Mondays'], 'Mo x, Tu-Su 10-17'], [['Open every day but Monday, 10am - 5pm'], 'Mo x, Tu-Su 10-17'], [[...H, 'Closed every Monday'], 'Mo x, Tu-Su 11-21'], [[...H, 'Closed the first Monday of each month'], DAILY, '01-04 x'], [[...H, 'Closed the last Monday of every month.'], DAILY, '12-28 x'], [[...H, 'Closed every other Tuesday'], DAILY, '12-29 x, 01-05 x'], [[...H, 'Closed on major holidays'], DAILY, '01-01 x'], [['Hours', 'Open Tuesday - Saturday, closed Sunday & Monday', '10am - 5pm'], 'Tu-Sa 10-17, Su-Mo x'], [[...H, 'Open December 28-30, closed December 31 - January 1'], DAILY, '12-31..01-01 x'],
    [['Mon - Fri 9am - 5pm (closed for lunch 12pm - 1pm)'], 'Mo-Fr 9-12+13-17'], [[...H, 'We close between 3pm and 5pm Monday - Friday'], 'Mo-Fr 11-15+17-21, Sa-Su 11-21'], [[...H, 'Our story', 'We started small.', 'Closed Mondays'], 'Mo x, Tu-Su 11-21'],
  ],
  'every day, and a sentence after it that takes some of them back': [
    ['<div><h3>Museum Hours:</h3></div><div>Open daily 11am–6pm. Closed Mondays and Tuesdays. Tickets bought before are welcome; tickets at the door are also available.</div>', 'Mo-Tu x, We-Su 11-18'], ...['We are open 11am - 6pm daily, closed Mondays & Tuesdays', 'Open every day 11am - 6pm (closed Mon and Tue)', 'Daily 11–6. Closed on Mondays and Tuesdays'].map(l => [['Hours', l], 'Mo-Tu x, We-Su 11-18']),
    [['Hours', 'Seven days a week, 8am to 3pm', 'Except Wednesdays'], 'Mo-Tu 8-15, We x, Th-Su 8-15'], [['Hours', 'Open daily from noon till 8pm. Mondays we rest.'], 'Mo x, Tu-Su 12-20'], [['Opening hours', 'Open 7 days a week, 9am–5pm!', '(Shut on Sundays in winter)'], 'Mo-Sa 9-17, Su x'],
    [['Hours:', 'Open daily 11am-9pm. Walk-ins are always welcome. Tuesdays: closed.'], 'Mo 11-21, Tu x, We-Su 11-21'], [['Hours', 'Daily 11 – 6', '(no Tuesdays)'], 'Mo 11-18, Tu x, We-Su 11-18'],
    [['Hours', 'Open daily 9am to 5pm. Kitchen closes at 3pm. Fridays 9am to 9pm.'], 'Mo-Th 9-17, Fr 9-21, Sa-Su 9-17'], [['Hours', 'Monday - Friday 10am - 6pm, weekends by appointment'], 'Mo-Fr 10-18, Sa-Su x'], [['Hours', 'Brunch Saturday & Sunday 10am - 2pm', 'Open daily 10am - 6pm'], 'Mo-Su 10-18'],
    ...['Closed Mondays.', 'Mondays closed.', 'No Mondays.'].map(l => [['Open daily 10am - 6pm', `Lucky Fold is a small room with a big stove, run by two sisters and a cat. ${l} Come by and say hello, there is always soup on.`], 'Mo x, Tu-Su 10-18']), [['Open daily 10am - 6pm', 'Trivia Tuesdays 5pm - 6pm', 'Closed Mondays'], 'Mo x, Tu-Su 10-18'],
    [['Lucky Fold is a small room with a big stove, run by two sisters. Open daily 10am - 6pm. Trivia is on Tuesdays 5pm - 6pm. Wednesdays 4pm - 5pm. Closed Mondays. Come by and say hello.'], 'Mo x, Tu-Su 10-18'],
    [['Hours', 'Monday - Thursday 11am - 9am', 'Friday - Sunday 11am - 10pm'], null], [['Hours', 'Friday - Saturday 9pm - 4am', 'Sunday 6pm - 2am'], 'Fr-Sa 21-28, Su 18-26'],
  ],
  'every day, and one that begins or ends at another time': [
    ...Object.entries({
      'Mo-Su 10-18': ['Thursdays until 8pm', 'Thursdays till 8', 'open until 8pm on Thursdays', 'on Thursdays we stay open until 8pm', 'Thu until 8pm, Fri until 9pm', 'Fridays until midnight', 'vinyl Thursdays', 'fresh bread on Saturdays'], 'Mo-Sa 10-18, Su 10-16': ['Sundays until 4pm', 'Sundays we close at 4pm', 'closes at 4pm on Sundays'],
      'Mo-Sa 10-18, Su 12-18': ['Sundays from noon', 'on Sundays we open at noon'], 'Mo-Sa 10-18, Su x': ['we close early on Sundays', 'Sunday 11am until sold out'], 'Mo x, Tu-Su 10-18': ['Mondays by appointment only', 'Mondays by appointment', 'closed Mondays, Thursdays until 8pm'],
    }).flatMap(([is, all]) => all.flatMap(say => [[`Open daily 10am - 6pm, ${say}`], [`Open daily 10am - 6pm. ${say}.`], [`Open daily 10am - 6pm (${say})`], ['Open daily 10am - 6pm', say], [`Lucky Fold is a small room with a big stove, run by two sisters and a cat. Open daily 10am - 6pm. ${say[0].toUpperCase()}${say.slice(1)}. Come by and say hello, there is always soup on.`]].map(lines => [['Hours', ...lines], is]))),
    [['Hours', 'Open daily 10am - 6pm (9pm Fri & Sat)'], 'Mo-Su 10-18'], [['Hours', 'Open daily 10am - 6pm, 4pm Fri & Sat'], 'Mo-Th 10-18, Fr-Sa x, Su 10-18'], [['Mon-Wed 10-6, Thursday until 8pm, Fri-Sun 10-6'], 'Mo-Su 10-18'], [['Tuesday–Sunday 10am–6pm, Thursdays until 8pm, closed Mondays'], 'Mo x, Tu-Su 10-18'], [['Hours', 'Sundays until 4pm. Open daily 10am - 6pm.'], 'Mo-Sa 10-18, Su 10-16'], [['Tuesday - Sunday 10am - 6pm, closes at 4pm on Sundays'], 'Tu-Sa 10-18, Su 10-16'], [['Open daily 10am - 6pm, Sundays until 9am'], 'Mo-Sa 10-18, Su x'], [['Monday to Friday from 9am, Saturday 10am - 2pm'], null],
  ],
  'a few dates at the end of the week': [
    [`<h2>Museum Hours</h2>${table(['Tue', '10am - 5pm'], ['Wed', '10am - 5pm'], ['Thu', '10am - 5pm'], ['', '(First Thursday, 10am - 7pm)'], ['Fri', '10am - 5pm'], ['Sat', '10am - 5pm'], ['Sun', 'Noon - 5pm'], ['Mon', 'Closed'], ['12/24', '10am - 3pm'], ['12/25', 'Closed - Holiday'], ['12/31', '10am - 3pm'], ['1/1', 'Closed - Holiday'])}`, 'Mo x, Tu-Sa 10-17, Su 12-17', '12-31 10-15, 01-01 x'],
    ["<p>Tuesday - Friday: 10am to 6pm<br>Every second Friday: 10am to 9pm<br>Saturday - Sunday: 11am to 5pm<br>New Year's Eve: 10am to 2pm<br>New Year's Day: closed</p>", 'Tu-Fr 10-18, Sa-Su 11-17', '12-31 10-14, 01-01 x'],
    [`<h4>Visit</h4>${table(['10am-5pm', 'Wednesday - Sunday'], ['9am-10am, members only', 'First Sunday of the month'], ['10am-2pm', 'Thursday 12/31'], ['Closed', 'Friday 1/1'])}`, 'We-Su 10-17', '12-31 10-14, 01-01 x'],
    [`<h2>Hours</h2><section>${cell('Wed', '10am - 5pm')}${cell('Third Wednesday', 'Free, 4 - 8pm')}${cell('Thu', '10am - 5pm')}${cell('Fri', '10am - 5pm')}${cell('Sat', '10am - 5pm')}${cell('Sun', 'Closed')}${cell('Thursday, December 31', '10am - 1pm')}${cell('Friday, January 1', 'Closed')}</section>`, 'We-Sa 10-17, Su x', '12-31 10-13, 01-01 x'],
    [['Hours', '10am - 5pm', 'Tuesday - Saturday', '12pm - 4pm', 'First Sunday of the month'], 'Tu-Sa 10-17'],
    ['<h3>Hours</h3><p>Mon-Sat 10am-6pm</p><p>Sunday 12-5pm</p><h4>Over the holidays</h4><p>12/31 10am-3pm</p><p>1/1 closed</p>', 'Mo-Sa 10-18, Su 12-17', '12-31 10-15, 01-01 x'],
  ],
  'shut on holidays, however they put it': ['The Kettle closes to the public on federal holidays and between exhibitions – visit our Exhibitions page for dates.', 'We are closed on all federal holidays.', 'Closed on public holidays.', 'Closed major holidays', 'We close for national holidays.', 'Not open on holidays.', 'The shop takes all bank holidays off.', 'No public hours on national holidays', 'We observe all major holidays', 'Holiday hours may vary, so please call ahead.', 'Our doors stay shut on legal holidays and while we hang a new show.', 'Closed Mondays, Thanksgiving, Christmas, and New Year’s Day.', 'Open every day except major holidays', 'The Kettle is closed for all U.S. holidays', 'Hours differ on holidays']
    .flatMap(say => [[`<h4>Hours + Location</h4><p>Open 11am – 5pm Tuesday through Saturday</p><p>${say}</p>`, 'Tu-Sa 11-17', '01-01 x', 'The Kettle'], [`<h3>Hours</h3><p>Wed - Sun 10am - 6pm</p><small>${say}</small>`, 'We-Su 10-18', '01-01 x', 'The Kettle']]),
  'what is shut, and is not the place itself': [
    ...['Our patio is closed on Mondays while we water the plants.', 'Our pickup window is closed on Mondays.', "In summer our bakers rest on Mondays, so it's the oven that takes a break.", 'Happy hour every day except holidays.', 'We ship every day except weekends and public holidays, when the post office is closed.', 'Are you closed on public holidays?', 'Holidays: closed on Thanksgiving and Christmas'].map(say => [['Open daily 10am - 6pm', say], 'Mo-Su 10-18']),
    ...['Box Office', 'Office hours', 'Will call'].map(head => [`<p>Open daily 10am - 6pm</p><h3>${head}</h3><p>Monday closed</p><p>Tue - Fri 12pm - 5pm</p>`, 'Mo-Su 10-18']),
  ],
  'the hours of a desk where somebody picks up the phone': [
    ['<h1>Contact</h1><p><strong>The Kettle Patron Services</strong><br>PHONE: 555-0100<br>EMAIL: hello@thekettle.example<br>HOURS: Monday-Friday 9am-5pm<br>We also check and return messages 2 hours before concerts.</p><p><strong>The Kettle Administration</strong><br>PHONE: 555-0101<br>MAILING ADDRESS:<br>12 Elm Street</p>', null, '', 'The Kettle'],
    ...['Box Office', 'Administrative Offices', 'Customer Service', 'Call us', 'Office Hours'].map(who => [`<h3>${who}</h3><p>Phone: 555-0100</p><p>Monday-Friday 9am-5pm</p>`, null]), [table(['General inquiries', 'hello@luckyfold.example', 'Mon-Fri 9am-5pm'], ['Press', 'press@luckyfold.example', '']), null], ['<div><h4>Membership</h4><p>Priya Madeup, Membership Manager</p><p>555-555-0100</p><p>Tue-Sat, 10am to 4pm</p></div>', null],
    [['Our staff is happy to help you by phone Monday through Friday, 9am to 5pm. Email or call 555 555 0100.'], null], [['For group bookings: 555-555-0100, weekdays 10am–4pm'], null], ['<h3>Questions about your tickets?</h3><p>Reach us at tickets@luckyfold.example<br>Monday to Friday, 10am - 5pm</p>', null],
    ['<h4>Say hello</h4><p>555-555-0100</p><p>Monday-Friday 9am-5pm</p>', null], ['<h4>Say hello</h4><p>555-555-0100</p><p>Shop hours: Monday-Friday 9am-5pm</p>', 'Mo-Fr 9-17'], ['<h4>Lucky Fold Bar</h4><p>hello@luckyfold.example</p><p>Monday-Friday 9am-5pm</p>', 'Mo-Fr 9-17'], ['<h4>Find us</h4><p>12 Elm Street</p><h4>Say hello</h4><p>555-555-0100</p><p>Monday-Friday 9am-5pm</p>', 'Mo-Fr 9-17'], ['<h3>Visit us</h3><p>12 Elm Street<br>Portland, OR 97205<br>555-555-0100<br>Monday-Friday 9am-5pm</p>', 'Mo-Fr 9-17'], ['<p>Lucky Fold<br>12 Elm Street<br>hello@luckyfold.example<br>Hours: Monday-Friday 9am-5pm</p>', 'Mo-Fr 9-17'], ['<h1>Contact</h1><h3>Phone</h3><p>555-555-0100</p><h3>Address</h3><p>12 Elm Street</p><h3>Hours</h3><p>Monday-Friday 9am-5pm</p>', 'Mo-Fr 9-17'],
    // An address doesn't make them the place's when it's an office's.
    ...['Offices', 'Office', 'Our Offices', 'Administrative Offices', 'Office Hours', 'Box Office'].flatMap(who => [`<h3>${who}</h3><p>12 Elm Street<br>Portland, OR 97201</p><p>Mon - Fri 9am - 5pm</p><p>office@luckyfold.example</p>`, `<ul><li>${who}</li><li>12 Elm Street</li><li>Portland, Oregon</li><li>Mon - Fri 9am - 5pm</li></ul>`, `<h3>${who}</h3><p>12 Elm Street</p><p>Portland, OR 97201</p><h4>Hours</h4><p>Mon - Fri 9am - 5pm</p>`].map(l => [l, null])),
    ['<h3>Offices</h3><p>Portland</p><p>12 Elm Street</p><p>Mon - Fri 9am - 5pm</p><p>Salem</p><p>9 Oak Street</p><p>Mon - Fri 9am - 5pm</p>', null],
    ...['<h3>Visit us</h3><p>12 Elm Street</p><p>Tue - Sun 11am - 9pm</p>'].flatMap(shop => { const office = '<h3>Offices</h3><p>12 Elm Street</p><p>Mon - Fri 9am - 5pm</p>'; return [shop + office, office + shop].map(l => [l, 'Mo x, Tu-Su 11-21']); }),
    ...['The Office', 'The Old Post Office', 'The Box Office Bar'].map(n => [`<h1>${n}</h1><p>12 Elm Street</p><p>Mon - Fri 9am - 5pm</p>`, 'Mo-Fr 9-17', '', n]),
  ],
};
for (const [kind, rows] of Object.entries(KINDS)) test(`${kind}, as real websites say it`, () => {
  const day = (week, days, i) => days?.[SIXTEEN[i]] ?? week[(i + 6) % 7] ?? [], wrong = [];
  for (const [lines, is, differs, name = 'Lucky Fold'] of rows) {
    const got = ownHours([page(typeof lines === 'string' ? lines : lines.map(l => `<p>${l}</p>`).join(''))], SUNDAY, { name }), want = week(is), days = differs ? dates(differs) : {}, show = got?.week && SIXTEEN.map((_, i) => day(got.week, got.days, i));
    try { assert.deepEqual(show ?? null, want && SIXTEEN.map((_, i) => day(want, days, i))); if (!want) assert.equal(stretches(got, SUNDAY, 8), null); } catch { wrong.push(`${[lines].flat().join(' / ')}: ${JSON.stringify(got)}`); }
  }
  assert.deepEqual(wrong, []);
});

test('two weeks that differ are only sure of what both of them say, however many pages say one of them', () => {
  const own = (...pages) => ownHours(pages.map(page), SUNDAY, { name: 'The Kettle' })?.week ?? null, foot = html => `<footer>${html}</footer>`, list = (...rows) => `<ul>${rows.map(r => `<li><p>${r}</p></li>`).join('')}</ul>`;
  const late = foot(`<div>Hours</div>${['Mon', 'Tue', 'Wed', 'Thu'].map(d => `<div>${d} 3pm - 2am</div>`).join('')}${['Fri', 'Sat', 'Sun'].map(d => `<div>${d} 12pm - 2am</div>`).join('')}`), low = foot('<h3>HOURS</h3><p><em>The Kettle</em></p><p>12 Elm Street</p><p><strong><em>Monday </em></strong>:&nbsp;Closed<br><strong><em>Tues - Thurs</em></strong> : 6pm - 12:30am<br><strong><em>Friday</em></strong><em>&nbsp;</em><strong><em>- Saturday : 5</em></strong>pm - 1:30am<br><strong><em>Sunday</em></strong> :&nbsp; Closed</p>');
  assert.deepEqual(own(`<h2>- Hours -</h2><p>Mon - Thu | 4p - 1a+</p><p>Fri - Sun | 3p - 2a</p><h2>- Happy Hour -</h2><p>Monday - Saturday | open - 6p</p>${late}`, `<h2>Cocktails</h2><p>Side Car</p><p>$9</p>${late}`, `<h2>Events</h2>${late}`), week('Mo-Th 16-25, Fr-Su 15-26'), 'the later one of the two begins it, and the same footer on three pages is one of them');
  assert.deepEqual(own(`<h3>Happy hour hours</h3><p>Tuesday-Thurs 6:00pm-8:00pm</p><h3>The Kettle's Hours&nbsp;</h3>${list('Closed Monday', 'Tuesday 6pm-12:00am', 'Wednesday 6pm-12:00am', 'Thursday 6pm -12:00am', 'Friday 5pm-1:30am', 'Saturday 5pm-1:30am', 'Closed Sunday')}${low}`, `<h2>Bourbon</h2><p>Old Kettle</p>${low}`, `<h2>Events</h2>${low}`), week('Mo x, Tu-Th 18-24, Fr-Sa 17-25:30, Su x'), 'and the earlier one ends it');
  assert.deepEqual(own('<p>Open Tue-Sun 11am-9pm</p>', '<h3>Hours</h3><p>Tuesday to Sunday, 11am to 10pm</p>'), week('Tu-Su 11-21'), 'the front says nine, and the contact page ten'); assert.deepEqual(own(`<h4>Hours</h4><p>M-F 7–3, Sa 8–3</p>${foot('Weekdays 7am till 4pm<br>Saturday 9am till 4pm')}`), week('Mo-Fr 7-15, Sa 9-15'), 'written in two ways');
  assert.deepEqual(own(`<h2>~ Hours ~</h2><p>Sun - Thu ~ 5p - 10p*</p><p>Fri + Sat ~ 5p - 12a*</p><p>*or later</p>${foot('<h4>Hours</h4><p>Daily 4pm - 1am</p>')}`), week('Mo-Th 17-22, Fr-Sa 17-24, Su 17-22'), 'with a star'); assert.deepEqual(own(`<h3>Hours</h3><p>Sunday-Thursday 5pm-9pm</p><p>Friday-Saturday 5pm-late</p>${foot('<b>Open</b> Sun-Thu 4pm-9pm, Fri-Sat 4pm-12am')}`), week('Mo-Th 17-21, Fr-Sa 17-24, Su 17-21'), 'only one of them says when "late" is, and only the other one that it begins at five');
  const all = foot('<p>Mon-Sun 8am - 6pm</p>'); assert.deepEqual(own(`<h1>Welcome</h1>${all}`, `<h1>Hours</h1>${list('Monday – Friday • 8a – 4p', 'Saturday, Sunday • 9a – 4p')}${all}`, `<h2>Menu</h2>${all}`), week('Mo-Fr 8-16, Sa-Su 9-16'), 'three footers against one page about it');
});

test('no website has so much to say about closing that it keeps us busy', () => {
  const own = n => ownHours([page([...H, ...Array.from({ length: n }, (_, i) => `We will be closed until January 5, says note ${i}`)].map(l => `<p>${l}</p>`).join(''))], SUNDAY, { name: 'Lucky Fold' });
  assert.deepEqual([own(100).week, own(100).days['2027-01-04']], [week(DAILY), []]); assert.deepEqual(own(2000), { week: null, days: {}, unsure: true }, 'after so many letters nobody knows');
});

test('what is remembered of a line stays as it was, whoever reads it', () => {
  for (const line of ['Monday 24 hours, 9am-5pm', 'Open 24 hours, closed 2am-4am', 'Mon-Fri 9am-5pm, closed for lunch 12-1', 'Closed December 28 and 29', 'Daily 11am-9pm except Wednesday']) {
    const on = () => JSON.stringify(marksOf(line, SUNDAY)), before = on(), once = fromWords([[line]], SUNDAY); assert.equal(on(), before, line); assert.deepEqual(fromWords([[line]], SUNDAY), once, `${line}, read again`);
  }
});
