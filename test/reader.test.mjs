// Reading a place's website, when the website is out to get us.
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import http from 'node:http';
import net from 'node:net';
import test from 'node:test';
import { gzipSync } from 'node:zlib';
import { createBackend } from '../server/backend.mjs';
import { full } from '../server/address.mjs';
import { STREET, createReader, isPublic, nearby } from '../server/reader.mjs';
import { welcome } from '../server/robots.mjs';
import { createStreet } from '../server/street.mjs';
import { visible } from '../server/visible.mjs';
import { TRUSTING } from './book.mjs';
import { listen, project, swy } from './project.mjs';
import { SAMPLES } from './samples.mjs';

const OWN = ['dumplings.test', 'www.dumplings.test'], PUBLIC = '151.101.1.140', HOME = ['192.168.', '2601:01c2:4c00:'];
const say = (body, type = 'text/html') => (req, res) => res.writeHead(200, { 'content-type': type }).end(body);
/** A website on this computer that the reader takes for a public one. */
async function site(answer, body, options = {}) {
  const asked = [], dialed = [], looked = [];
  const server = http.createServer((req, res) => { asked.push(req); if (req.url === '/robots.txt' && !options.robots) return res.writeHead(404).end(); answer(req, res); });
  await new Promise(ok => server.listen(0, '127.0.0.1', ok));
  const reader = createReader({ networks: () => HOME, lookup: async host => { looked.push(host); return { address: PUBLIC }; }, ...options, dial: where => { dialed.push(where); return { host: '127.0.0.1', port: server.address().port }; } });
  const read = async (url = 'http://dumplings.test/') => { const facts = await reader.find({ url, base: 'http://dumplings.test/', own_hosts: OWN }); return reader.read({ ...facts, own_hosts: OWN }); };
  try { await body({ reader, read, asked, dialed, looked }); } finally { server.close(); server.closeAllConnections(); }
}

const YES = ['1.1.1.1', '8.8.8.8', '151.101.1.140', '9.255.255.255', '11.0.0.1', '100.63.255.255', '100.128.0.1', '126.1.1.1', '128.0.0.1', '169.253.1.1', '169.255.0.1', '172.15.0.1', '172.32.0.1', '192.0.1.1', '192.0.3.1', '192.88.98.1', '192.167.1.1', '192.169.1.1', '198.17.0.1', '198.20.0.1', '198.51.99.1', '203.0.112.1', '223.255.255.255', '2606:4700:4700::1111', '2001:4860:4860::8888', '2001:200::1', '2a00:1450:4009:81f::200e', '2620:4f:8000::1'];
const NO = ['0.0.0.0', '10.0.0.1', '10.255.255.255', '100.64.0.1', '100.127.255.255', '127.0.0.1', '127.255.255.254', '169.254.169.254', '172.16.0.1', '172.31.255.255', '192.0.0.1', '192.0.2.1', '192.88.99.1', '192.168.0.1', '192.168.1.1', '198.18.0.1', '198.19.255.255', '198.51.100.1', '203.0.113.1', '224.0.0.1', '239.255.255.250', '240.0.0.1', '255.255.255.255', '::', '::1', '::ffff:10.0.0.1', '::ffff:8.8.8.8', '64:ff9b::a00:1', '100::1', '2001::1', '2001:1ff::1', '2001:db8::1', '2002:a00:1::1', '3fff::1', '5f00::1', 'fc00::1', 'fd12:3456::1', 'fe80::1%en0', 'ff02::1'];

test('only public addresses, and the rule and the reader each work that out for themselves', async () => {
  for (const a of YES) assert.equal(isPublic(full(a)), true, a);
  for (const a of NO) assert.equal(isPublic(full(a)), false, a);
  const p = project(), path = `${p.dir}/.swytchcode/integrations/policies.json`, rules = JSON.parse(readFileSync(path, 'utf8'));
  try {
    const page = { trip_id: 't1', url: 'https://luckyfold.example/', own_hosts: ['luckyfold.example'], your_network: HOME };
    for (const r of rules.policies) r.tests = r.id === 'r4-public-address' ? [...YES.map(a => [a, 'allow']), ...NO.map(a => [a, 'block'])].map(([a, expect]) => ({ name: a, tool: 'detour.page.read', args: { ...page, address: full(a) }, expect })) : [];
    writeFileSync(path, JSON.stringify(rules));
    const { code, out, err } = await swy(p.dir, ['policy', 'validate']); assert.equal(code, 0, out + err);
    assert.match(out + err, new RegExp(`${YES.length + NO.length} test\\(s\\) passed`));
  } finally { p.remove(); }
});
test('an address is written one way, and we know which networks are ours', () => {
  assert.equal(full('2606:4700:4700::1111'), '2606:4700:4700:0000:0000:0000:0000:1111'); assert.equal(full('::ffff:10.0.0.1'), '0000:0000:0000:0000:0000:ffff:0a00:0001'); assert.equal(full('fe80::1%en0'), 'fe80:0000:0000:0000:0000:0000:0000:0001'); assert.equal(full('10.0.0.1'), '10.0.0.1');
  assert.deepEqual(nearby({ lo0: [{ family: 'IPv4', internal: true, address: '127.0.0.1' }], en0: [{ family: 'IPv4', internal: false, address: '192.168.1.20' }, { family: 'IPv6', internal: false, address: '2601:1c2:4c00:1200::5' }, { family: 'IPv6', internal: false, address: '2601:1c2:4c00:1200::6' }] }), HOME);
});

test('it reads the page, says who it is, and gives nothing else away', () => site(say('<h1>Dumplings</h1><p>Today: wontons.</p><a href="/today">Today</a>'), async ({ read, asked, dialed, looked }) => {
  assert.deepEqual(await read(), { text: 'Dumplings\nToday: wontons.\nToday', links: [{ words: 'Today', url: 'http://dumplings.test/today' }], ways: [] });
  assert.deepEqual(asked.map(r => r.url), ['/robots.txt', '/']); assert.deepEqual(looked, ['dumplings.test'], 'the name is looked up once');
  assert.deepEqual(dialed, [{ host: PUBLIC, port: 80 }, { host: PUBLIC, port: 80 }]);
  const { host, connection, ...rest } = asked[1].headers;
  assert.equal(host, 'dumplings.test'); assert.deepEqual(rest, { 'user-agent': 'detour-runner', accept: 'text/html, text/plain;q=0.8', 'accept-encoding': 'identity', 'accept-language': 'en' });
}));
test('it connects to the address that was judged, even when the name starts leading somewhere else', () => {
  const answers = [PUBLIC, '192.168.1.1', '192.168.1.1'];
  return site(say('<p>hello</p>'), async ({ read, dialed }) => { await read(); assert.deepEqual([...new Set(dialed.map(d => d.host))], [PUBLIC]); assert.deepEqual(answers, ['192.168.1.1', '192.168.1.1']); }, { lookup: async () => ({ address: answers.shift() }) });
});
test("a name that isn't the place's own is never even looked up", () => site(say(''), async ({ reader, looked }) => {
  for (const url of ['https://candles.test/', 'https://dumplings.test.candles.test/', 'https://xn--dumplngs-9za.test/']) assert.equal((await reader.find({ url, own_hosts: OWN })).address, '', url);
  assert.deepEqual(looked, []);
  for (const [url, address] of [['http://2130706433/', '127.0.0.1'], ['http://0x7f.1/', '127.0.0.1'], ['http://[::1]/', full('::1')], ['http://169.254.169.254/latest', '169.254.169.254'], ['https://nowhere.example/', ''], ['https://luckyfold.example/', '']]) assert.equal((await reader.find({ url, own_hosts: OWN })).address, address, url);
}));
test('no page and no phone can point it at what a container keeps to itself', () => site(say('<p>secret</p>'), async ({ reader, looked, dialed }) => {
  // The small model's name, a cloud's own secrets, the market, the door, and the network a container is on, as if each were the place's own website.
  const p = project(), read = async (url, own_hosts, more = {}) => { const facts = { ...await reader.find({ url, base: url, own_hosts }), ...more }; return { facts, ...await reader.read({ ...facts, own_hosts }), rule: await p.offline('detour.page.read', { trip_id: 't1', ...facts, own_hosts }) }; };
  try {
    for (const url of ['http://model.internal/v1/models', 'http://metadata.google.internal/', 'http://169.254.169.254/latest', 'http://10.0.0.1:8790/', 'http://10.0.0.1/', 'http://127.0.0.1:8787/orders', 'http://localhost:8787/orders', 'http://0.0.0.0/', 'http://[fd00::1]/', 'http://[::ffff:127.0.0.1]/']) {
      const host = new URL(url).hostname, r = await read(url, [host], host === 'localhost' ? { address: '127.0.0.1' } : {}); assert.equal(r.reason, "Not a place's own website", url); assert.equal(r.rule.ok, false, url); assert.match(r.rule.blockedBy, /^r4-/, url);
    }
    assert.ok(!looked.some(host => host.endsWith('.internal')), 'and nobody is even asked where those names lead'); assert.equal(dialed.length, 0);
  } finally { p.remove(); }
}));
test('the reader has a lock of its own', () => site(say('<p>secret</p>'), async ({ reader, dialed }) => {
  const good = { url: 'http://dumplings.test/', address: PUBLIC, own_hosts: OWN, your_network: HOME };
  for (const change of [{ url: 'http://candles.test/' }, { url: 'http://dumplings.test:8787/' }, { url: 'ftp://dumplings.test/' }, { url: 'http://me@dumplings.test/' }, { address: '192.168.1.1' }, { address: full('::1') }, { address: full('2601:1c2:4c00:1200::1') }, { address: '' }, { address: STREET }, { your_network: undefined }, { own_hosts: undefined }]) assert.ok((await reader.read({ ...good, ...change })).reason, JSON.stringify(change));
  assert.equal(dialed.length, 0); assert.equal((await reader.read(good)).text, 'secret', 'the check itself works');
}));
test('a page that has moved is a new question, not something it follows', () => site((req, res) => res.writeHead(302, { location: req.url === '/a' ? 'http://192.168.1.1/admin' : '/b' }).end(), async ({ read, dialed }) => {
  assert.deepEqual(await read('/a'), { moved: 'http://192.168.1.1/admin' }); assert.deepEqual(await read('/c'), { moved: 'http://dumplings.test/b' });
  assert.ok(dialed.every(d => d.host === PUBLIC));
}));

// The cards read a few websites at once, a few pages each (cards.mjs). That's another way in to the same reader, so everything above is tried there as well.
const DOOR = 'http://dumplings.test/', facing = async (reader, site) => { const { own_hosts, addresses, your_network, inside } = await reader.hosts({ sites: [site] }), hosts = Object.fromEntries(own_hosts.map((host, i) => [host, addresses[i]])); return { hosts, your_network, inside, open: reader.website({ hosts, your_network }) }; };
test("the cards' way in leads to a place's own names on the public internet, and nowhere else", () => site(say('<p>secret</p>'), async ({ reader, looked, dialed }) => {
  const p = project(), cards = (site, hosts, your_network) => p.offline('detour.cards.read', { day: '2026-12-26', names: ['Lucky Fold'], areas: ['45.52,-122.68'], sites: [site], pages: [site], parts: ['all'], own_hosts: Object.keys(hosts), addresses: Object.values(hosts), your_network });
  try {
    for (const url of ['http://model.internal/v1/models', 'http://metadata.google.internal/', 'http://169.254.169.254/latest', 'http://10.0.0.1:8790/', 'http://10.0.0.1/', 'http://127.0.0.1:8787/orders', 'http://0.0.0.0/', 'http://[fd00::1]/', 'http://[::ffff:127.0.0.1]/', 'http://2130706433/', 'https://nowhere.example/']) {
      const { hosts, inside, open, your_network } = await facing(reader, url); assert.deepEqual(hosts, {}, url); assert.equal((await open(url)).reason, "Not a place's own website", url); assert.equal(inside.length, /internal\/|nowhere/.test(url) ? 0 : 1, `${url}: the owner hears of it`);
      // And somebody who says that it is their own, at the address it leads to, or at one that anybody has.
      const { host, hostname, port } = new URL(url); for (const address of [full('10.0.0.1'), ...(port || host.startsWith('[') ? [PUBLIC] : [])]) { const r = await cards(url, { [hostname]: address }, your_network); assert.equal(r.ok, false, url); assert.match(r.blockedBy, /^r4-cards/, url); }
    }
    assert.deepEqual(looked, []); assert.equal(dialed.length, 0);
    const { hosts, your_network } = await facing(reader, DOOR); assert.deepEqual(hosts, { 'dumplings.test': PUBLIC, 'www.dumplings.test': PUBLIC }); assert.deepEqual(looked, ['dumplings.test', 'www.dumplings.test'], 'its own two names, and no others');
    // The lock on the reader itself, when what it's told is wrong.
    for (const [url, more] of [['http://candles.test/'], ['http://dumplings.test:8787/'], ['ftp://dumplings.test/'], ['http://me@dumplings.test/'], ['not an address'], [DOOR, { hosts: { 'dumplings.test': '192.168.1.1' } }], [DOOR, { hosts: { 'dumplings.test': full('2601:1c2:4c00:1200::1') } }], [DOOR, { hosts: { 'dumplings.test': STREET } }], [DOOR, { your_network: undefined }], [DOOR, { hosts: {} }]]) assert.ok((await reader.website({ hosts, your_network, ...more })(url)).reason, `${url} ${JSON.stringify(more)}`);
    assert.equal(dialed.length, 0); assert.match((await reader.website({ hosts, your_network })(DOOR)).text, /secret/, 'the check itself works');
  } finally { p.remove(); }
}));
test('a page that has moved is followed as long as it stays with them, three times at most', async () => {
  const to = { '/': 'http://www.dumplings.test/home', '/home': '/a#top', '/a': '/b', '/b': '/b', '/away': 'https://candles.test/', '/router': 'http://192.168.1.1/admin', '/port': 'http://dumplings.test:8787/orders', '/file': 'file:///etc/passwd', '/bare': 'http://169.254.169.254/latest' };
  await site((req, res) => to[req.url] ? res.writeHead(301, { location: to[req.url] }).end() : say(`<p>${req.url}</p>`)(req, res), async ({ reader, asked, dialed }) => {
    const { open } = await facing(reader, DOOR); assert.deepEqual(await open('http://dumplings.test/a'), { reason: 'It leads round in circles' }); assert.equal(asked.filter(r => r.url === '/b').length, 3); to['/b'] = '/menu'; assert.deepEqual(await open(DOOR), { reason: 'It leads round in circles' }, 'four moves are one too many'); to['/a'] = '/menu'; assert.deepEqual(await open(DOOR), { url: 'http://www.dumplings.test/menu', kind: 'text/html', text: '<p>/menu</p>' });
    for (const path of ['/away', '/router', '/port', '/file', '/bare']) assert.deepEqual(await open(`http://dumplings.test${path}`), { url: to[path], reason: "Not a place's own website" }, path); assert.ok(dialed.every(d => d.host === PUBLIC && d.port === 80));
  });
});
test('the cards go to the address that was judged, ask robots.txt first, and take calendars, which nobody else does', async () => {
  const answers = [PUBLIC, PUBLIC, '192.168.1.1']; await site(say('<p>hello</p>'), async ({ reader, dialed }) => { const { open } = await facing(reader, DOOR); await open(DOOR); await open('http://www.dumplings.test/'); assert.deepEqual([...new Set(dialed.map(d => d.host))], [PUBLIC]); assert.deepEqual(answers, ['192.168.1.1'], 'and nobody asks again where the name leads'); }, { lookup: async () => ({ address: answers.shift() }) });
  await site((req, res) => req.url === '/robots.txt' ? res.end('User-agent: *\nDisallow: /shows') : say('<p>hello</p>')(req, res), async ({ reader, asked }) => { const { open } = await facing(reader, DOOR); assert.equal((await open('http://dumplings.test/shows')).reason, 'Their website asks not to be read'); assert.ok((await open(DOOR)).text); assert.deepEqual(asked.map(r => r.url), ['/robots.txt', '/']); }, { robots: true });
  for (const [kind, page, card] of [['text/calendar; charset=utf-8', false, true], ['application/json', false, true], ['text/plain', true, true], ['application/pdf', false, false], ['image/png', false, false]]) await site(say('BEGIN', kind), async ({ reader, read }) => { const { open } = await facing(reader, DOOR), r = await open(DOOR); assert.deepEqual([Boolean((await read()).text), r.kind], [page, card ? kind.split(';')[0] : undefined], kind); });
  await site(say('x'.repeat(2_000_000)), async ({ reader }) => assert.equal((await (await facing(reader, DOOR)).open(DOOR)).text.length, 1_500_000));
});

test('long, slow, broken and strange pages', async () => {
  const forever = (req, res) => { res.writeHead(200, { 'content-type': 'text/html' }); res.write('<p>first</p>'); const more = () => { while (res.write('<p>x</p>'.repeat(5000)) && !res.destroyed); }; res.on('drain', more).on('error', () => {}); more(); };
  await site(forever, async ({ read }) => assert.match((await read()).text, /^first\nx$/));
  const no = "Their website didn't answer";
  await site((req, res) => { res.writeHead(200, { 'content-type': 'text/html' }); res.write('<p>wait'); }, async ({ read }) => { const from = Date.now(); assert.equal((await read()).reason, no); assert.ok(Date.now() - from < 5000); }, { patience: 300 });
  await site((req, res) => { res.writeHead(200, { 'content-type': 'text/html', 'content-length': '500' }); res.write('<p>half'); setTimeout(() => res.destroy(), 20); }, async ({ read }) => assert.equal((await read()).reason, no));
  await site(say('%PDF', 'application/pdf'), async ({ read }) => assert.equal((await read()).reason, 'Nothing there to read'));
  await site((req, res) => res.writeHead(200, { 'content-type': 'text/html', 'content-encoding': 'gzip' }).end(gzipSync('x'.repeat(1e6))), async ({ read }) => assert.equal((await read()).reason, 'Nothing there to read'));
  await site((req, res) => res.writeHead(404).end(), async ({ read }) => assert.equal((await read()).reason, "There's no such page"));
  await site(say(Buffer.from('<p>Caf\xe9</p>', 'latin1'), 'text/html; charset=iso-8859-1'), async ({ read }) => assert.equal((await read()).text, 'Café'));
});
test('an https page is asked for by name, inside a secure connection, and a wrong certificate is the end of it', async () => {
  let hello = Buffer.alloc(0); const server = net.createServer(c => c.on('data', d => { hello = Buffer.concat([hello, d]); c.end('no'); }).on('error', () => {})); await new Promise(ok => server.listen(0, '127.0.0.1', ok));
  const reader = createReader({ networks: () => HOME, dial: ({ port }) => { assert.equal(port, 443); return { host: '127.0.0.1', port: server.address().port }; } });
  try {
    assert.equal((await reader.read({ url: 'https://dumplings.test/', address: PUBLIC, own_hosts: OWN, your_network: HOME })).reason, "Their website didn't answer");
    assert.equal(hello[0], 0x16, 'a secure hello'); assert.ok(hello.includes('dumplings.test'));
  } finally { server.close(); }
});

test('it does what robots.txt asks', async () => {
  const ask = (text, path = '/menu') => welcome(text, 'detour-runner', path);
  for (const [text, path, yes] of [['', '/', true], ['User-agent: *\nDisallow: /', '/', false], ['User-agent: *\nDisallow:', '/', true], ['User-agent: *\nDisallow: /till', '/menu', true], ['user-agent: Detour-Runner\nallow: /menu\n\nUser-agent: *\nDisallow: /', '/menu', true], ['User-agent: *\nAllow: /\n\nUser-agent: other\nUser-agent: detour-runner/1.0\nDisallow: /menu', '/menu', false], ['User-agent: *\nDisallow: /m\nAllow: /menu', '/menu', true], ['User-agent: *\nDisallow: /*.pdf$', '/menu.pdf', false], ['User-agent: *\nDisallow: /*.pdf$', '/menu.pdf?x', true], ['User-agent: *\nDisallow: /a*b*c', '/a1b2c3', false], ['User-agent: *\nDisallow: /menu$', '/menus', true], ['<html>Not a robots file: at all</html>', '/', true]]) assert.equal(ask(text, path), yes, `${JSON.stringify(text)} ${path}`);
  const from = Date.now(); ask(`User-agent: *\n${`Disallow: /${'*a'.repeat(400)}b\n`.repeat(1000)}`, `/${'a'.repeat(2000)}`); assert.ok(Date.now() - from < 2000, 'no pattern is slow');
  await site((req, res) => req.url === '/robots.txt' ? res.end('User-agent: *\nDisallow: /') : res.end('<p>secret</p>'), async ({ read, asked }) => { assert.equal((await read()).reason, 'Their website asks not to be read'); await read(); assert.deepEqual(asked.map(r => r.url), ['/robots.txt'], 'asked once, and the page never'); }, { robots: true });
  await site((req, res) => res.writeHead(500).end(), async ({ read, asked }) => { await read(); assert.equal(asked.length, 1, "a website in trouble isn't read"); }, { robots: true });
});

const words = html => visible(html, { url: 'https://dumplings.test/', own: OWN });
test('only what a person would see', () => {
  for (const [html, text] of [
    ['<head><title>Tab</title><style>p{}</style></head><p>Hot &amp; fresh</p><script>var a="<p>no</p>"</script>', 'Hot & fresh'], ['<p>One<br>Two</p><p>One</p>', 'One\nTwo'], ['<b>Dump</b>lings', 'Dumplings'], ['a<!-- b --><!-- <p>c</p> -->d', 'ad'],
    ['<p>yes</p><p hidden>no</p><p>yes too</p>', 'yes\nyes too'], ['<div style="display: none"><div>no</div>no</div>yes', 'yes'], ['<div aria-hidden="true">no<script>"</div>"</script></div>yes', 'yes'], ['<span style="font-size:0px">no</span>yes', 'yes'], ['<span style="font-size:0.9em">yes</span>', 'yes'], ['<span style="opacity:0">no</span><p style="margin-left:-200px">yes</p>', 'yes'], ['<p class="hidden" title="a > b">yes</p>', 'yes'], ['<noscript>no</noscript><template><p>no</p></template><svg><text>no</text></svg>yes', 'yes'],
    ['Caf&eacute; &#39;til 9 &#x1D11E; &nosuch; 3 < 5', "Café 'til 9 𝄞 &nosuch; 3 < 5"], ['a\u200bb\u202ec\u{e0041}\ufe0fd\u00ad', 'abcd'], ['<table><tr><td>Tea</td><td>$3.50</td></tr></table>', 'Tea $3.50'], ['<p title=it\'s>yes</p>', 'yes'], ['<p>cut <b', 'cut'], ['<p>cut <a href="', 'cut'], ['<SCRIPT>no</SCRIPT >yes', 'yes'], ['<!doctype html><?php no ?><p>yes', 'yes'],
    ...['w-condition-invisible', 'elementor-hidden-desktop elementor-hidden-tablet elementor-hidden-mobile', 'vc_hidden-lg vc_hidden-md vc_hidden-sm vc_hidden-xs', 'fusion-no-small-visibility fusion-no-medium-visibility fusion-no-large-visibility'].map(c => [`<div class="box ${c}">no</div><div class="box ${c.replace(/ .*|w-condition-/, '')}">yes</div>`, 'yes']),
  ]) assert.equal(words(html).text, text, html);
  assert.equal(words(`<p>${'word '.repeat(5000)}</p>`).text.length <= 6000, true);
  assert.equal(words('<p>Bao</p><p>$9</p><p>Order</p><p>Buns</p><p>$9</p><p>Order</p>').text, 'Bao\n$9\nOrder\nBuns\n$9', 'two dishes can cost the same, and a button is still said once');
  assert.equal(words('<p><time class="start">7:00 PM</time> <time class="end">10:00 PM</time></p>').text, '7:00 PM 10:00 PM', 'the line in between is only put there for cards');
});
test('only links that stay on the same website, the likely ones first', () => {
  const { links } = words('<a href="/story">Our story</a><a href="https://candles.test/">Candles</a><a href="mailto:a@b.test">Mail</a><a href="/menu.pdf">Menu</a><a href="?day=now&amp;x=1">What\'s on</a><a href="/story#top">Story again</a><a href="//dumplings.test:8787/x">Port</a><a href="javascript:alert(1)">Run</a><a hidden href="/secret">Secret</a><a href="/">Here</a><a href="http://[">Broken</a>');
  assert.deepEqual(links, [{ words: "What's on", url: 'https://dumplings.test/?day=now&x=1' }, { words: 'Our story', url: 'https://dumplings.test/story' }]);
  assert.equal(words(Array.from({ length: 500 }, (_, i) => `<a href="/${i}">${i}</a>`).join('')).links.length, 12);
  const first = (...all) => words(all.map((w, i) => `<a href="/${i}">${w}</a>`).join('')).links[0].words; for (const [likely, ...others] of [['Events', 'New Hampshire', 'Know us'], ['Tonight', 'Whatever', 'Renew'], ['What\'s on', 'Newsroom', 'Show times']]) assert.equal(first(...others, likely), likely);
});
test('no page can make it slow', () => {
  // The longest page it will read, in time on the processor, so that a busy computer doesn't count against it. Most take a tenth of the limit. GitHub's computers are slower than ours, and get twice as long.
  const spent = html => { const from = process.cpuUsage(); words(html); const { user, system } = process.cpuUsage(from); return (user + system) / 1000; };
  const pages = { 'one long line full of links': n => 'word '.repeat(n / 10) + Array.from({ length: n / 40 }, (_, i) => `<a href="/${i}">a</a>`).join('') };
  for (const piece of ['<', '<a ', '<a href="', "<p title='", '<!--', '<script>', '</script', '<p hidden>', '<div hidden><div>', '&', '&#', '&aaaaaaaa', '<a href="/x">', ' ', '\u200b', 'x="', '<p style="opacity:0', '<!', '</', '=>"']) pages[piece] = n => piece.repeat(n / piece.length);
  for (const [name, make] of Object.entries(pages)) { const took = spent(make(1_500_000)); assert.ok(took < (process.env.CI ? 5000 : 2500), `${JSON.stringify(name)} took ${took} ms`); }
});

test('the made-up street is reached through its table and nowhere else', async () => {
  const { server, street } = createBackend({ weather: async () => null }), port = await listen(server), looked = [];
  const reader = createReader({ street, networks: () => HOME, lookup: async h => { looked.push(h); return { address: '127.0.0.1' }; } });
  const visit = async (url, own = [new URL(url).hostname]) => { const facts = await reader.find({ url, own_hosts: own }); return { facts, page: await reader.read({ ...facts, own_hosts: own }) }; };
  try {
    for (const name of street.names()) { const { facts, page } = await visit(`https://${name}/`); assert.equal(facts.address, STREET); assert.ok(page.text.includes('$')); assert.equal(page.links[0].url, `https://${name}/today`); }
    assert.ok((await visit('https://nowhere.example/')).page.reason); assert.ok((await visit('https://localhost/')).page.reason); assert.deepEqual(looked, ['localhost']);
    assert.equal((await fetch(`http://localhost:${port}/street/luckyfold.example/today`)).status, 200, 'a person can look at it too');
  } finally { server.close(); }
});
test('the prices on a shop\'s page are the prices it charges', () => {
  const street = createStreet();
  for (const name of street.names()) for (const [, item, dollars] of street.visit(name, '/').body.matchAll(/<tr><td>([^<]+)<\/td><td>\$([\d.]+)</g)) assert.equal(street.price(name, [item]).cents, Math.round(dollars * 100), `${name} ${item}`);
  assert.equal(street.price('luckyfold.example', ['lemons']), null); assert.equal(street.price('constructor', ['a']), null); assert.equal(street.price('luckyfold.example', []), null);
});
test('the market talks to programs on this computer, not to websites open in a browser here', async () => {
  const shop = createBackend({ weather: async () => null, book: TRUSTING }), port = await listen(shop.server), order = JSON.stringify({ yes_id: 'y', trip_id: 't', shop: 'luckyfold.example', items: ['dumplings'], cents: 950 });
  const send = headers => new Promise((ok, no) => http.request({ host: '127.0.0.1', port, method: 'POST', path: '/orders', headers }, r => { r.resume(); ok(r.statusCode); }).on('error', no).end(order));
  const good = { host: `localhost:${port}`, 'content-type': 'application/json' };
  try {
    for (const change of [{ origin: 'https://candles.test' }, { origin: 'null' }, { host: `candles.test:${port}` }, { host: 'localhost' }, { 'content-type': 'text/plain' }]) assert.equal(await send({ ...good, ...change }), 403, JSON.stringify(change));
    assert.equal(await send({ ...good, host: 'luckyfold.example' }), 405, "a shop's name leads to its website and nothing else");
    assert.equal(shop.orders.length, 0); assert.equal(await send(good), 200); assert.equal(shop.orders.length, 1);
  } finally { shop.server.close(); }
});
test('whoever reads the websites hears from the weather service which town and state a place is in, and shows somewhere else stay away', async () => {
  const show = (name, town, state, n) => ({ '@type': 'Event', name, startDate: `2026-12-${28 + n}T20:00`, location: { '@type': 'Place', name: 'The Lantern', address: { addressLocality: town, addressRegion: state } } }), all = [show('Paper Boats', 'Kite Hill', 'OR', 0), show('Side B', 'Heron Park', 'OR', 1), show('Maya Live', 'Kite Hill', 'WA', 2)];
  const web = http.createServer((req, res) => req.url === '/' ? say(`<h1>The Lantern</h1><script type="application/ld+json">${JSON.stringify(all)}</script>`)(req, res) : res.writeHead(404).end()), port = await listen(web), asked = [], knows = is => async area => { asked.push(area); return is; };
  // The nearest town can be across the river, in another state. The state is the county's.
  const shop = createBackend({ weather: Object.assign(async () => null, { zone: knows('America/Los_Angeles'), town: knows({ town: 'Kite Hill', state: 'WA' }), state: knows('OR') }), reader: { networks: () => HOME, lookup: async () => ({ address: PUBLIC }), dial: () => ({ host: '127.0.0.1', port }) } }), url = `http://localhost:${await listen(shop.server)}/cards/read`, at = 'http://thelantern.test/';
  try {
    const r = await fetch(url, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ day: '2026-12-26', names: ['The Lantern'], areas: ['45.52,-122.68'], sites: [at], pages: [at], parts: ['all'], own_hosts: ['thelantern.test'], addresses: [PUBLIC], your_network: HOME }) }), { cards: [card] } = await r.json();
    assert.deepEqual(card.on.all.map(s => s.name), ['Paper Boats']); assert.deepEqual([...new Set(asked)], ['45.52,-122.68'], 'only a rough area is ever asked about');
  } finally { shop.server.close(); web.close(); web.closeAllConnections(); }
});
test("an email address is never cut in half, because half of one isn't found", () => {
  for (const at of [5975, 5985, 5990, 5995, 6005]) { const { text } = words(`<p>${'word '.repeat(2000).slice(0, at)} mei@luckyfold.example and more</p>`); assert.ok(text.length <= 6000 && (text.includes('mei@luckyfold.example') || !text.includes('mei')), `${at}: ${text.slice(-30)}`); }
  assert.equal(words('<a href="/ask">Write to us about a table: mei@luckyfold.example</a>').links[0].words, 'Write to us about a table:');
});
test('an answer that got lost can be asked for again: with the same key, nothing is done twice', async () => {
  let asked = 0, broken = false; const shop = createBackend({ weather: async () => { asked++; if (broken) throw new Error('no line'); await new Promise(ok => setTimeout(ok, 30)); return SAMPLES.clear; }, book: TRUSTING }), url = `http://localhost:${await listen(shop.server)}`, good = { yes_id: 'y1', trip_id: 't', shop: 'luckyfold.example', items: ['dumplings'], cents: 950 };
  const post = async (path, body, key) => { const r = await fetch(url + path, { method: 'POST', headers: { 'content-type': 'application/json', ...key && { 'idempotency-key': key } }, body: JSON.stringify(body) }); return { status: r.status, body: await r.json() }; };
  try {
    const first = await post('/orders', good, 'k1'); assert.equal(first.status, 200); assert.deepEqual(await post('/orders', good, 'k1'), first, 'the same order, by the same number'); assert.equal(shop.orders.length, 1);
    for (const [path, body] of [['/orders', { ...good, items: ['jasmine tea'], cents: 350 }], ['/orders/cancel', { trip_id: 't', order_id: first.body.order_id }]]) assert.equal((await post(path, body, 'k1')).status, 422, 'a key belongs to one request'); assert.equal(shop.orders.length, 1); assert.equal(shop.orders[0].cancelled, undefined);
    for (const key of ['k2', undefined]) assert.deepEqual(await post('/orders', good, key), first, 'a yes is a key too, whatever else comes with it'); await post('/orders', { ...good, yes_id: 'y2' }, 'k2b'); await post('/orders', { ...good, yes_id: 'y3' }); assert.equal(shop.orders.length, 3, 'another yes is another order');
    const [a, b] = await Promise.all([post('/weather/check', { trip_id: 't' }, 'k3'), post('/weather/check', { trip_id: 't' }, 'k3')]); assert.ok(a.body.clearance_code); assert.deepEqual(a, b); assert.equal(asked, 1, "asked again while it's still busy, it finishes what it began");
    broken = true; assert.equal((await post('/weather/check', { trip_id: 't' }, 'k4')).status, 500); broken = false; assert.equal((await post('/weather/check', { trip_id: 't' }, 'k4')).status, 200, "what didn't work isn't remembered");
  } finally { shop.server.close(); }
});
test('a page goes back with its answer, and the market keeps only the names of what was in it', async () => {
  const shop = createBackend({ weather: async () => null }), url = `http://localhost:${await listen(shop.server)}`, post = async (path, body) => { const r = await fetch(url + path, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) }); return { status: r.status, body: await r.json() }; };
  try {
    const own_hosts = ['luckyfold.example'], facts = (await post('/facts/address', { url: 'https://luckyfold.example/today', own_hosts })).body, read = await post('/pages/read', { ...facts, own_hosts, trip_id: 't' });
    assert.deepEqual(Object.keys(read.body), ['ok', 'text', 'links', 'ways'], 'all of it goes through Swytchcode, so R8 sees all of it'); assert.match(read.body.text, /wontons/);
    assert.deepEqual(shop.seen.at(-1).gave, ['ok', 'text', 'links', 'ways']); assert.doesNotMatch(JSON.stringify(shop.seen), /wontons/); assert.equal((await post('/facts/page', {})).status, 404, 'there is no way around it');
  } finally { shop.server.close(); }
});
