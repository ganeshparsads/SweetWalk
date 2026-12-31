// Reads one page of a place's own website. Everything about it is treated as hostile: where it points, how long it is, how slowly
// it arrives and what it says. Swytchcode has judged the address before we get here, and we connect to exactly that address.
import { lookup as ask } from 'node:dns/promises';
import http from 'node:http';
import https from 'node:https';
import { BlockList, isIP, isIPv4 } from 'node:net';
import { networkInterfaces } from 'node:os';
import { full } from './address.mjs';
import { welcome } from './robots.mjs';
import { visible } from './visible.mjs';

/** What stands in for an address when a shop is on our made-up street. Only the table in street.mjs can lead to it. */
export const STREET = 'the made-up street';
const NAME = 'detour-runner', PATIENCE = 8000, LOOKUP = 3000, LONGEST = 1_500_000, LONG = 1000, HOPS = 3;
/** What there is to read on a page for people. A card (cards.mjs) also reads what a website has for programs: its calendar as a file, and WordPress's list of what's on. */
const PAGE = { accept: 'text/html, text/plain;q=0.8', kinds: /^(text\/(html|plain)|application\/xhtml\+xml)$/i }, CARD = { accept: 'text/html, text/calendar, application/json;q=0.9, text/plain;q=0.8', kinds: /^(text\/(html|plain|calendar)|application\/(xhtml\+xml|json))$/i };

/** The networks this computer is on. At home, IPv6 gives every device an address that looks public, the router too. */
export const nearby = (all = networkInterfaces()) => [...new Set(Object.values(all).flat().filter(i => !i.internal).map(i => i.family === 'IPv4' ? `${i.address.split('.').slice(0, 2).join('.')}.` : `${full(i.address).split(':').slice(0, 3).join(':')}:`))];

// The ranges in IANA's special-purpose registries. The rule in policies.json has its own list, written another way, and the tests compare the two.
const special = new BlockList(), anywhere = new BlockList();
for (const range of ['0.0.0.0/8', '10.0.0.0/8', '100.64.0.0/10', '127.0.0.0/8', '169.254.0.0/16', '172.16.0.0/12', '192.0.0.0/24', '192.0.2.0/24', '192.88.99.0/24', '192.168.0.0/16', '198.18.0.0/15', '198.51.100.0/24', '203.0.113.0/24', '224.0.0.0/3', '2001::/23', '2001:db8::/32', '2002::/16', '3fff::/16']) {
  const [net, bits] = range.split('/'); special.addSubnet(net, +bits, isIPv4(net) ? 'ipv4' : 'ipv6');
}
anywhere.addSubnet('2000::', 3, 'ipv6');
export const isPublic = address => isIPv4(address) ? !special.check(address, 'ipv4') : isIP(address) === 6 && anywhere.check(address, 'ipv6') && !special.check(address, 'ipv6');

const within = (ms, promise) => { let timer; return Promise.race([promise, new Promise((_, no) => { timer = setTimeout(no, ms, new Error('too slow')); })]).finally(() => clearTimeout(timer)); };

/** `street` is the made-up shops and the port they're on. The rest is only ever changed by tests. */
export function createReader({ street, lookup = host => ask(host, { order: 'ipv4first' }), dial = where => where, networks = nearby, lock = true, patience = PATIENCE }) {
  const robots = new Map();

  /** The rules have already looked at all of this. We look again with code of our own, so that one mistake isn't enough. */
  const locked = (u, { address, own_hosts, your_network }) => lock && !(['http:', 'https:'].includes(u.protocol) && !u.port && !u.username && !u.password && own_hosts?.includes(u.hostname)
    && (address === STREET ? street?.has(u.hostname) : isPublic(address) && Array.isArray(your_network) && !your_network.some(n => address.startsWith(n))));

  async function addressOf(host, own) {
    if (street?.has(host)) return STREET;
    if (/(^|\.)(example|internal)$/.test(host)) return '';   // nobody's public website ever ends in these, and what a cloud keeps to itself often does
    const bare = host.replace(/^\[|\]$/g, '');
    if (isIP(bare)) return full(bare);
    // A name that isn't the place's own is never looked up, because whoever runs it would hear the question.
    if (!own.includes(host)) return '';
    try { return full((await within(LOOKUP, lookup(host))).address); } catch { return ''; }
  }

  /** One request, to one address, for at most so many bytes. */
  const get = (u, address, signal, accept, longest = LONGEST) => new Promise((resolve, reject) => {
    const made = address === STREET, secure = u.protocol === 'https:' && !made;
    const { host, port } = dial(made ? { host: '127.0.0.1', port: street.port() } : { host: address, port: +u.port || (secure ? 443 : 80) });
    const request = (secure ? https : http).request({
      host, port, path: u.pathname + u.search, agent: false, signal, ...(secure && !isIP(u.hostname) ? { servername: u.hostname } : {}),
      headers: { host: u.host, 'user-agent': NAME, accept, 'accept-encoding': 'identity', 'accept-language': 'en' },
    }, res => {
      const chunks = []; let size = 0;
      const done = () => { resolve({ status: res.statusCode, headers: res.headers, body: Buffer.concat(chunks).subarray(0, longest) }); res.destroy(); };
      res.on('data', c => { chunks.push(c); size += c.length; if (size >= longest) done(); }).on('end', done).on('error', reject);
    });
    request.on('error', reject).end();
  });

  async function invited(u, address, signal) {
    const key = `${u.origin} ${address}`;
    if (!robots.has(key)) {
      const r = await get(new URL('/robots.txt', u), address, signal, 'text/plain', 100_000);
      // Their own rules say what silence means: no file is a yes, and a website in trouble is a no.
      robots.set(key, r.status >= 500 ? 'User-agent: *\nDisallow: /' : r.status === 200 ? r.body.toString('utf8') : '');
      setTimeout(() => robots.delete(key), 600_000).unref();
    }
    return welcome(robots.get(key), NAME, u.pathname + u.search);
  }

  /** What's at an address, once it's sure that we may ask: its text and what kind it is, where it moved to, or why not. */
  async function sent(u, call, signal, { accept, kinds }) {
    if (locked(u, call)) return { reason: "Not a place's own website" };
    try {
      if (!await invited(u, call.address, signal)) return { reason: 'Their website asks not to be read' };
      const { status, headers, body } = await get(u, call.address, signal, accept);
      if ([301, 302, 303, 307, 308].includes(status) && headers.location) return { moved: String(new URL(headers.location, u)) };
      if (status !== 200) return { reason: status === 404 || status === 410 ? "There's no such page" : 'Their website said no' };
      const [, kind = '', charset] = /^\s*([\w/+-]+)[^;]*(?:;.*?charset="?([\w-]+))?/i.exec(headers['content-type'] ?? 'text/html') ?? [];
      if (!kinds.test(kind) || !['', 'identity'].includes(headers['content-encoding'] ?? '')) return { reason: 'Nothing there to read' };
      return { kind: kind.toLowerCase(), text: decode(body, charset) };
    } catch { return { reason: "Their website didn't answer" }; }
  }
  const judged = address => address === STREET || isPublic(address);

  return {
    /** What the rules need to know about a page before anyone may read it. Nothing here comes from the model but the page it asked for. */
    async find({ url, base, own_hosts }) {
      const asked = typeof url === 'string' ? url : '', your_network = networks();
      let u; try { u = new URL(asked, base); } catch { return { url: asked.slice(0, LONG), address: '', your_network }; }
      u.hash = '';
      if (u.href.length > LONG) return { url: u.href.slice(0, LONG), address: '', your_network };
      return { url: u.href, address: await addressOf(u.hostname, own_hosts), your_network };
    },
    /** The words on it and where it leads, or where it moved to, or why not. A new place is a new question for the rules. */
    async read(call) {
      const u = new URL(call.url), { kind, text, ...no } = await sent(u, call, AbortSignal.timeout(patience), PAGE); if (text === undefined) return no;
      try { return visible(text, { url: u.href, own: call.own_hosts, plain: /plain/.test(kind) }); } catch { return { reason: "Their website didn't answer" }; }
    },
    /** The same facts about a few websites at once, for the cards: every name of theirs that may be read, with and without its www, and the address each leads to. `inside` are the ones that lead into somebody's network. Those are never asked, and the owner hears of it. */
    async hosts({ sites }) {
      const your_network = networks(), names = [...new Set(sites.flatMap(site => { try { const bare = new URL(site).hostname.replace(/^www\./, ''); return isIP(bare.replace(/^\[|\]$/g, '')) ? [bare] : [bare, `www.${bare}`]; } catch { return []; } }))], all = await Promise.all(names.map(async host => [host, await addressOf(host, names)]));
      const near = a => !judged(a) || your_network.some(n => a.startsWith(n)), good = all.filter(([, a]) => a && !near(a)); return { own_hosts: good.map(([host]) => host), addresses: good.map(([, a]) => a), your_network, inside: all.filter(([, a]) => a && near(a)).map(([host]) => host) };
    },
    /** A way to read one website's pages, one after another. `hosts` are the only names it goes to, each at the address that Swytchcode has judged, and it goes along when a page has moved, as long as it stays there. */
    website: ({ hosts, your_network, signal = AbortSignal.timeout(patience) }) => async url => {
      let u; try { u = new URL(url); } catch { return { reason: "Not a place's own website" }; }
      for (let hop = 0; hop <= HOPS; hop++) {
        u.hash = ''; const { moved, ...page } = await sent(u, { address: Object.hasOwn(hosts, u.hostname) ? hosts[u.hostname] : '', own_hosts: Object.keys(hosts), your_network }, signal, CARD); if (!moved) return { url: u.href, ...page };
        u = new URL(moved);
      }
      return { reason: 'It leads round in circles' };
    },
  };
}

function decode(body, named) {
  const label = named ?? /<meta[^>]{0,200}charset=["']?([\w-]+)/i.exec(body.subarray(0, 2048).toString('latin1'))?.[1] ?? 'utf-8';
  try { return new TextDecoder(label).decode(body); } catch { return new TextDecoder().decode(body); }
}
