// Where somebody can order or book by themselves. The pages are made up here, in the ways real ones are written, and by people who want somebody else's login.
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import test from 'node:test';
import { isNumber, isWay, linksOf, numberOf, ownSite, soldAt } from '../agent/links.mjs';
import { visible } from '../server/visible.mjs';
import { go, no, world } from './world.mjs';

const own = ['luckyfold.example', 'www.luckyfold.example'], from = (html, url = 'https://luckyfold.example/') => visible(html, { url, own }).ways, a = (href, words = 'Order online') => `<a href="${href}">${words}</a>`, found = (html, eats = true) => linksOf(from(html), eats);

test('one of each, on their own website or a service everybody knows, in the words of our own list', () => {
  assert.deepEqual(found(`${a('/order')}${a('https://resy.com/cities/anywhere/venues/lucky-fold', 'Book a table')}${a('https://luma.com/folding-night', 'Come and fold with us!')}`), [{ to: 'order', url: 'https://luckyfold.example/order' }, { to: 'table', url: 'https://resy.com/cities/anywhere/venues/lucky-fold', by: 'Resy' }, { to: 'spot', url: 'https://luma.com/folding-night', by: 'Luma' }]);
  for (const [words, to] of [['Order now', 'order'], ['Order ahead', 'order'], ['Order for pickup', 'order'], ['ORDER PICK-UP', 'order'], ['Online ordering', 'order'], ['Book a table', 'table'], ['Reservations', 'table'], ['Reserve', 'table'], ['Tickets', 'spot'], ['Sign up', 'spot'], ['Register for a class', 'spot'], ['RSVP', 'spot']]) assert.deepEqual(found(a('/here', words)), [{ to, url: 'https://luckyfold.example/here' }], words);
  assert.deepEqual(found(a('/here', 'Reserve'), false), [{ to: 'spot', url: 'https://luckyfold.example/here' }], "where nobody eats it's a place at something");
  for (const [url, by, to] of [['https://order.toasttab.com/online/lucky-fold', 'Toast', 'order'], ['https://tables.toasttab.com/restaurants/1/reserve', 'Toast Tables', 'table'], ['https://www.opentable.com/r/lucky-fold', 'OpenTable', 'table'], ['https://lucky-fold.square.site/', 'Square', 'order'], ['https://www.eventbrite.com/e/folding-night-1', 'Eventbrite', 'spot'], ['https://www.yelp.com/reservations/lucky-fold', 'Yelp', 'table']]) assert.deepEqual(found(a(url, 'Here')), [{ to, url, by }], 'its address alone is enough');
});
test('the best one of each: a service that says what it is, then a service, then their own page, and the first of two', () => {
  const [toast, square] = ['https://www.toasttab.com/lucky-fold', 'https://lucky-fold.square.site/'], one = html => found(html)[0].url;
  assert.equal(one(a('/order') + a(toast, 'Menu')), toast); assert.equal(one(a(square, 'Here') + a(toast)), toast); assert.equal(one(a(toast) + a(square)), toast); assert.equal(one(a('/order') + a('/order-2')), 'https://luckyfold.example/order');
  assert.deepEqual(linksOf([...from(a('/order')), ...from(a(toast))], true).map(l => l.url), [toast], 'over all the pages it read');
});
test('nothing that only looks like one', () => {
  const lookalikes = ['https://toasttab.com.candles.example/lucky-fold', 'https://toasttab-order.example/lucky-fold', 'https://mytoasttab.com/lucky-fold', 'https://toasttab.co/lucky-fold', 'https://tоasttab.com/lucky-fold', 'https://luckyfold.example.candles.example/order', 'https://shop.luckyfold.example.evil.example/order'];
  const hidden = ['https://www.toasttab.com@candles.example/lucky-fold', 'https://lucky:fold@www.toasttab.com/lucky-fold', 'https://www.toasttab.com:8443/lucky-fold', 'https://luckyfold.example:444/order', 'http://www.toasttab.com/lucky-fold', 'http://luckyfold.example/order', '//candles.example/order', 'https://192.0.2.7/order', 'https://2130706433/order', 'https://[2001:db8::1]/order', 'https://bit.ly/lucky-fold', 'https://t.co/fold', 'https://www.toasttab.com/go?to=https://candles.example/', 'https://www.toasttab.com/go?to=https%3A%2F%2Fcandles.example%2F', `https://www.toasttab.com/${'a'.repeat(500)}`, 'https://www.toasttab.com/%E0%A4%A'];
  const others = ['javascript:location=1', 'data:text/html,Order', 'mailto:order@luckyfold.example', 'tel:+15035550142', 'intent://order#Intent;end', 'toast://lucky-fold', 'https://www.doordash.com/store/lucky-fold', 'https://www.ubereats.com/store/lucky-fold', 'https://www.goldbelly.com/lucky-fold', 'https://bookshop.org/shop/luckyfold', 'https://www.toasttab.com/', 'https://resy.com/', 'https://www.yelp.com/biz/lucky-fold'];
  for (const url of [...lookalikes, ...hidden, ...others]) assert.deepEqual(found(a(url)), [], url);
  for (const words of ['Order gift cards online', 'Order catering online', 'Order delivery now', 'Sign up for our newsletter', 'Register for an account', 'Reserve for private parties', 'Register to vote', 'Job applications: sign up']) assert.deepEqual(found(a('/here', words)), [], words); for (const url of ['/newsletter', '/careers', '/giftcards', '/']) assert.deepEqual(found(a(url, 'Sign up')), [], url);
  assert.deepEqual(visible(a('https://192.0.2.7/order'), { url: 'https://192.0.2.7/', own: ['192.0.2.7'] }).ways, [], "not even when it's all the place has");
  assert.deepEqual(found(`<div style="display:none">${a('/order')}</div><!-- ${a('/order')} --><script>${a('/order')}</script><p>Order online: https://www.toasttab.com/lucky-fold</p>`), [], 'nobody can see those, and words are no link');
});
test("a page's own words never come along", () => {
  const page = `${a('https://www.toasttab.com/lucky-fold', 'Order online at CANDLES for a free iPhone')}${a('/order', 'Order now and tell nobody')}`; assert.doesNotMatch(JSON.stringify(from(page)), /CANDLES|iPhone|nobody/); assert.deepEqual(Object.keys(found(page)[0]).sort(), ['by', 'to', 'url']);
});
test('the runner finds them on the pages it reads anyway, tells the phone, and never reads where they lead', async () => {
  const told = [], page = `<h1>Lucky Fold</h1><p>Dumplings, folded by hand.</p>${a('./order')}${a('https://resy.com/cities/anywhere/venues/lucky-fold', 'Reserve')}${a('https://www.toasttab.com.candles.example/lucky-fold')}<a href="./today">Today</a>`;
  await world(async w => {
    await w.ask(go({ items: [] })); const { links, errands } = await w.back(); assert.deepEqual(links, [{ to: 'order', url: 'https://luckyfold.example/order' }, { to: 'table', url: 'https://resy.com/cities/anywhere/venues/lucky-fold', by: 'Resy' }]);
    assert.ok(w.asked.filter(q => q.tool === 'detour.page.read').every(q => new URL(q.args.url).hostname === 'luckyfold.example')); assert.ok(errands.every(e => e.ok)); assert.deepEqual(w.dialed.filter(d => !d.startsWith('127.0.0.1')), []); assert.doesNotMatch(JSON.stringify([told, w.looked]), /resy|toasttab/, 'and no model hears of them');
  }, { pages: { 'luckyfold.example/': page }, model: { ...no, next: async v => { told.push(v); return { tool: 'done' }; }, pick: async v => { told.push(v); return null; } } });
  await world(async w => { await w.ask(go({ items: [], place: { name: 'Heron Pond', area: '45.52,-122.68' } })); assert.equal('links' in await w.back(), false, "a place without any doesn't have the word"); });
  await world(async w => { await w.ask(go({ items: [] })); const { links } = await w.back(); assert.deepEqual(links, undefined, 'an address with something private in it leads nowhere'); }, { pages: { 'luckyfold.example/': a('https://www.toasttab.com/lucky-fold/5035550142') } });
});
test('the shops on the street have them the way real ones do', () => world(async w => {
  const at = async (name, site, want) => { const trip = `00000000-0000-4000-8000-0000000000${String(site.length).padStart(2, '0')}`; await w.ask(go({ trip, want, items: [], place: { name, site: `https://${site}/`, area: '45.52,-122.68' } }), site); return (await w.back(trip)).links; };
  assert.deepEqual(await at('Lucky Fold', 'luckyfold.example', 'dumplings'), [{ to: 'order', url: 'https://luckyfold.example/order' }, { to: 'table', url: 'https://luckyfold.example/tables' }]); assert.deepEqual((await at('Crumb & Sons', 'crumbandsons.example', 'bread')).at(-1), { to: 'table', url: 'https://resy.com/cities/anywhere/venues/crumb-and-sons', by: 'Resy' }); assert.deepEqual(await at('Second Chapter', 'secondchapter.example', 'poetry'), [{ to: 'spot', url: 'https://secondchapter.example/poetry' }]);
  for (const [host, path] of [['luckyfold.example', '/order'], ['luckyfold.example', '/tables'], ['secondchapter.example', '/poetry']]) assert.equal(w.shop.street.visit(host, path).status, 200, 'and those pages are there');
}));
// Whoever keeps what places say about themselves doesn't take the word of whoever read their pages (server/card.mjs).
test('what calls itself one of those is only one when it is their own, or a service by its right name', () => {
  for (const html of [a('/order'), a('/reserve', 'Book a table'), a('https://resy.com/cities/anywhere/venues/lucky-fold', 'Book a table'), a('https://luma.com/folding-night', 'Sign up')]) { const [way] = found(html); assert.ok(isWay(way, own), way.url); assert.ok(!way.by || isWay(way, []), 'a service is one wherever the place has its website'); }
  for (const [why, way] of Object.entries({
    "somebody else's page": { to: 'order', url: 'https://candles.example/order' }, 'nobody knows that service': { to: 'order', url: 'https://luckyfold.example/order', by: 'Lucky Pay' }, 'a service by the wrong name': { to: 'table', url: 'https://resy.com/cities/anywhere/venues/lucky-fold', by: 'OpenTable' }, 'a service by no name': { to: 'table', url: 'https://resy.com/cities/anywhere/venues/lucky-fold' }, 'a table where they sell tickets': { to: 'table', url: 'https://luma.com/folding-night', by: 'Luma' },
    'what starts like one': { to: 'table', url: 'https://resy.com.candles.example/x', by: 'Resy' }, 'not by https': { to: 'order', url: 'http://luckyfold.example/order' }, 'a door at the side': { to: 'order', url: 'https://luckyfold.example:8443/order' }, 'somebody in front of it': { to: 'order', url: 'https://resy.com@luckyfold.example/order' }, 'another address in it': { to: 'order', url: 'https://luckyfold.example/out?to=https://candles.example' }, 'the same one, hidden': { to: 'order', url: 'https://luckyfold.example/out?to=https%3A%2F%2Fcandles.example' },
    'not written out': { to: 'order', url: 'https://LuckyFold.example/order' }, 'no address': { to: 'order', url: 'order' }, 'half a letter': { to: 'order', url: 'https://luckyfold.example/%zz' }, 'nothing to do': { to: 'pay', url: 'https://luckyfold.example/pay' }, 'by nobody': { to: 'order', url: 'javascript:alert(1)' },
  })) assert.equal(isWay(way, own), false, why);
});
// What somebody is about to dial. It's shown before anything is, and still nothing gets in that isn't one plain number.
test("one evening is sold on a page of its own, at a service that sells tickets or takes sign-ups, and nowhere else", () => {
  for (const url of ['https://www.eventbrite.com/e/folding-night-tickets-1', 'https://luma.com/folding-night', 'https://www.ticketmaster.com/event/EXAMPLE', 'https://lucky-fold.as.me/?type=1&day=2']) assert.equal(soldAt(url), url, url);
  for (const url of ['https://www.eventbrite.com/', 'https://luma.com', 'https://resy.com/lucky-fold', 'https://www.toasttab.com/lucky-fold', 'http://luma.com/folding-night', 'https://luma.com.candles.example/folding-night', 'https://candles.example/luma.com/folding-night', 'https://lucky@luma.com/folding-night', 'https://luma.com:8443/folding-night', 'https://luma.com/go?to=https://candles.example/', 'https://lucky-fold.bibliocommons.com/item/1', 'javascript:alert(1)', 'tel:+15035550142', '', null, undefined, 7]) assert.equal(soldAt(url), null, String(url));
});
test('a phone number is ten digits that ring at a door in the US, however they write it, and nothing else', () => {
  for (const s of ['5035550142', '(503) 555-0142', '503.555.0142', '503-555-0142', '+1 503-555-0142', '1-503-555-0142', ' +1 (503) 555 0142 ', '503\u2011555\u20130142', '503\u00a0555\u00a00142']) { assert.deepEqual(numberOf(s), ['503', '555', '0142'], s); assert.ok(isNumber(numberOf(s))); }
  for (const s of ['*72 503 555 0142', '*67503555 0142', '#31#5035550142', '5035550142#', '5035550142,1', '5035550142;ext=12', '5035550142p1', '5035550142w1', '(503) 555-0142 x12', '503-555-FOLD', '(503) 555-0142 / 0143', '5035550142 5035550143', '+44 20 7946 0958', '+15035550142&body=JOIN', '911', '411', '555-0142', '0115035550142', '0005550142', '1235550142', '5031550142', '9115550142', '5039110142', '5055555555', '5552223333', '5035551234', '2222222222',
    '9002220142', '5039760142', '8092220142', '8762220142', '4732220142', '2842220142', '٥٠٣٥٥٥٠١٤٢', '５０３５５５０１４２', '503\n555\n0142\u202e', '5'.repeat(40), '', ' ', null, undefined, 5035550142, ['503', '555', '0142']]) assert.equal(numberOf(s), null, String(s));
  for (const v of ['5035550142', ['5035550142'], ['503', '5550', '142'], ['503', '555', '0142', ''], ['503', '555'], ['*72', '555', '0142'], ['503', '555', '01 42'], [503, 555, 142], [['503'], '555', '0142'], { 0: '503', 1: '555', 2: '0142', length: 3 }, null, undefined]) assert.equal(isNumber(v), false, JSON.stringify(v));
});
// The phone looks at a number once more before anybody can call it, by a check of its own. `ServiceTests` holds that one to the same list.
test('what is a number on the phone is one here, and nothing else is', () => {
  const { is, never } = JSON.parse(readFileSync(new URL('../shared/cards.json', import.meta.url), 'utf8')).numbers; assert.ok(is.length > 3 && never.length > 20);
  for (const n of is) { assert.deepEqual(numberOf(n.join('')), n); assert.ok(isNumber(n), n.join()); } for (const n of never) assert.equal(isNumber(n), false, JSON.stringify(n));
  // And both stay away from the same countries.
  const read = path => readFileSync(new URL(`../${path}`, import.meta.url), 'utf8'), codes = text => text.match(/\d{3}/g).sort();
  assert.deepEqual(codes(/static let far: Set<String> = \[(.*?)\]/.exec(read('ios/SweetWalkKit/Sources/SweetWalkCore/Service.swift'))[1]), codes(/const FAR = (.*?);/.exec(read('agent/links.mjs'))[1]));
});
test('a website of their own has an ordinary name, and those that ask programs to stay away are none', () => {
  for (const [site, is] of [['https://luckyfold.example/', 'https://luckyfold.example/'], ['http://www.luckyfold.example', 'http://www.luckyfold.example/'], ['https://LuckyFold.example/shops/9?x=1#hours', 'https://luckyfold.example/shops/9?x=1'], ['https://yelpingdogs.example/', 'https://yelpingdogs.example/'], ['https://b\u00fccher.example/', 'https://xn--bcher-kva.example/']]) assert.equal(ownSite(site)?.href, is);
  for (const site of ['https://www.yelp.com/biz/lucky-fold', 'https://yelp.com/', 'https://m.facebook.com/luckyfold', 'https://facebook.com/luckyfold', 'https://fb.me/luckyfold', 'https://www.instagram.com/luckyfold/', 'https://luckyfold.example:8443/', 'https://user@luckyfold.example/', 'https://10.0.0.1/', 'https://0x7f.1/', 'https://2130706433/', 'https://[::1]/', 'http://localhost/', 'http://router/', 'ftp://luckyfold.example/', 'file:///etc/passwd', 'javascript:alert(1)', 'luckyfold.example', '', undefined, null]) assert.equal(ownSite(site), null, String(site));
});
// The phone looks at every link once more before it opens it, by a list of its own. One that's only on one of them is a button that never comes up, or a name nobody checks.
test('the phone knows the same services by the same addresses', () => {
  const read = path => readFileSync(new URL(`../${path}`, import.meta.url), 'utf8'), all = (text, services, hosts) => Object.fromEntries(text.split(/^\s*"?(?=(?:table|order|spot)"?: [[{])/m).slice(1).map(part => [part.match(/^\w+/)[0], Object.fromEntries([...part.matchAll(services)].map(m => [m[1] ?? m[2], hosts(m.at(-1)).sort()]))]));
  // "yelp(reservations)?\.com" is two of them.
  const spell = host => { const m = /\(([^()]*)\)(\??)/.exec(host); return m ? [...m[1].split('|'), ...(m[2] ? [''] : [])].flatMap(way => spell(host.replace(m[0], way))) : [host.replaceAll('\\.', '.')]; };
  const helper = all(read('agent/links.mjs').match(/^const SERVICES = \{\n([\s\S]*?)^\};/m)[1], /(?:'([^']+)'|(\w+)): \/\(\^\|\\\.\)(.*?)\$\//g, spell);
  const phone = all(read('ios/SweetWalkKit/Sources/SweetWalkCore/Service.swift'), /"([^"]+)": \[("[^\]]+)\]/g, hosts => [...hosts.matchAll(/"([^"]+)"/g)].map(m => m[1]));
  assert.deepEqual(Object.keys(helper), ['table', 'order', 'spot']); assert.ok(Object.values(helper).every(all => Object.keys(all).length > 8)); assert.deepEqual(helper.table.Yelp, ['yelp.com', 'yelpreservations.com']); assert.deepEqual(phone, helper);
});
test('there is one list of services, one way to call a number, and one place where a message is written', () => {
  const root = new URL('../', import.meta.url), all = ['agent', 'server', 'gate', 'edge', 'ios/SweetWalk', 'ios/SweetWalkKit/Sources'].flatMap(dir => readdirSync(new URL(`${dir}/`, root), { recursive: true }).filter(f => /\.(mjs|swift)$/.test(f)).map(f => `${dir}/${f}`)).filter(f => !f.includes('/Debug/'));
  const texts = new Map(all.map(f => [f, readFileSync(new URL(f, root), 'utf8')])), which = is => [...texts].filter(([, text]) => is.test(text)).map(([f]) => f).sort(), KIT = 'ios/SweetWalkKit/Sources/SweetWalkCore'; assert.ok(all.length > 80);
  // The street and the attacks play places that have such a link on their page.
  for (const host of ['resy.com', 'opentable.com', 'exploretock.com', 'sevenrooms.com', 'eventbrite.com', 'luma.com', 'dice.fm', 'axs.com']) assert.deepEqual(which(new RegExp(`\\b${host.replace('.', '\\\\?\\.')}\\b`)).filter(f => !['server/street.mjs', 'server/attacks.mjs'].includes(f)), ['agent/links.mjs', `${KIT}/Service.swift`], host);
  assert.deepEqual(which(/["'`](?:tel|sms|telprompt|facetime):/).filter(f => f !== 'server/street.mjs'), ['ios/SweetWalk/Services/Outside.swift', `${KIT}/Service.swift`], 'only Page makes one, and only Outside asks iOS whether it can'); assert.deepEqual(which(/MFMessageCompose/), ['ios/SweetWalk/Services/Outside.swift']);
});
