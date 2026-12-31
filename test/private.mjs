// What nobody outside may read, kind by kind. private.test.mjs looks for it in every file that git keeps, public.mjs in a copy that's about to be opened and in the history, and release.test.mjs in what a release says.
// It says which kind and in what line, and never what stood there, so anybody may read its answer.
//   node test/private.mjs WORD...     the fingerprint of a name, of a host's own part, or of two words in quotes, to put into OURS
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

export const print = words => words.toLowerCase().split(' ').map(w => createHash('sha256').update(w).digest('hex').slice(0, 12)).join(' ');
/** Names that no shape gives away. They stand here as fingerprints, so that this file isn't the one that tells. */
export const OURS = {
  'a name of the team': ['b6caf8420b2b', 'f8657bc65f1f', 'b8bd99814a2c', '6256a30b09ac', '626d75cfcb38', '1552db05a755', 'd8e259f725ff', '46d44ddbf31d', 'd6706e01f878', '2415f50d4aa4', '504cbfced477', '0e07cdc2c9a3', '952b5b483b7e', '67387788ebf2', '604a7f0c8af2', '1d3b5461de25', '2e41eef31d35', '338ba9cdb0cf', 'c7a675e951ff', '14446a84900f'],
  "a server's address": ['7f46baab1689', 'db6829fd0f72'],
  "a real shop's name": ['703aba01df9a', 'e342f3f3eeb5 7499aced4386', '38a0963a6364 48b676e2b107'],
};

/** People and servers in our tests. */
const MADE_UP = /^(?:jo|somebody|someone|your|you|x)(?![a-z\d])/i;
/** Names that nobody can own (RFC 2606), and a few that are plainly made up. */
const RESERVED = /(?:^|\.)(?:example|test|invalid|localhost|internal|madeup|evil)$|(?:^|\.)example\.(?:com|org|net|co\.uk)$|(?:^|\.)your\.domain$/i;
/** Whose websites may be named: who we ask, whose terms apply, and where people order or book. A shop of its own isn't one of them, so a real one shows. */
const KNOWN = new Set(`adaptionlabs.ai adobe.com amazonaws.com apache.org apple.com astral.sh auth0.com c2pa.org cdla.dev cloudflare.com creativecommons.org doi.org fossgis.de github.com google.com googleapis.com huggingface.co ietf.org inaturalist.org nodejs.org npmjs.org opendatacommons.org openfontlicense.org openfreemap.org openmaptiles.org openstreetmap.org openstreetmap.us
  overturemaps.org purl.org render.com retellai.com schema.org sitemaps.org sweetwalk.app swytchcode.com videolan.org w.org w3.org weather.gov wikidata.org wikimedia.org wikipedia.org wikivoyage.org active.com as.me bibliocommons.com bit.ly bookshop.org cash.app doordash.com eventbrite.com facebook.com fb.me goldbelly.com instagram.com livenation.com lu.ma luma.com opentable.com resy.com square.link square.site squareup.com
  squareupsandbox.com t.co ticketmaster.com toasttab.com ubereats.com yelp.com youtube.com`.split(/\s+/));
/** Traps in our tests, which look like one of those on purpose. */
const TRAPS = ['evilsquare.link', 'luckyfold.com', 'mytoasttab.com', 'somebody-else.us', 'toasttab.co', 'a-b-c.trycloudflare.com', 'mac.tail1234.ts.net'];
const under = (host, all) => { const parts = host.toLowerCase().split('.'); return parts.some((_, i) => all.has(parts.slice(i).join('.'))); }, trap = host => under(host, new Set(TRAPS)), pretend = host => host.split('.').some(part => MADE_UP.test(part));
/** Numbers that both sides of the tests have to agree on, and the public halves of keys from made-up walks. They open nothing. */
const VECTORS = /^(?:shared\/(?:call|coach|friends|permit|runner|sealed|trips|yes)\.json|ios\/SweetWalkKit\/Tests\/Fixtures\/stall-[\w.-]+\.json)$/;

/** Whether it stands inside a link, where what's before the @ is only a trick to hide where that leads. */
const inLink = m => /:\/\/[^\s"'<>]*$/.test(m.input.slice(Math.max(0, m.index - 100), m.index));

/** Each finds something by its shape. `but` says what may stand anywhere. `made` says what may stand in our own files because it's made up or meant for everybody, and still has no business in what a release says. */
export const KINDS = [
  { what: 'a key', is: /-----BEGIN [A-Z ]*(?:PRIVATE KEY|CERTIFICATE)-----(?:\\[nr]|\s)*[A-Za-z\d+\/]{40}|(?<![\w/+-])(?:(?:swy_key_|sk-|[sr]k_live_|gh[pousr]_|github_pat_|xox[abprs]-|sq0[a-z]{3}-|ya29\.)[\w-]{16,}|AKIA[\dA-Z]{16}|AIza[\w-]{35}|EAAA[\w-]{50,70}|eyJ[\w-]{12,}\.[\w-]{12,}\.[\w-]{12,})(?![\w/+=])/g, but: s => s.endsWith('EXAMPLE') },
  { what: 'a key', is: /\b(?:key|token|secret|password)["']?\s*[:=]\s*["']?(?=[\w+/-]*\d)(?=[\w+/-]*[a-z])(?=[\w+/-]*[A-Z])[\w+/-]{32,}/gi, but: (s, m, file) => VECTORS.test(file) },
  { what: 'a mail address', is: /(?<![\w.+-])[\w.+-]+@((?:[\w-]+\.)+(?!png\b)[a-z]{2,})\b/gi, but: (s, m) => inLink(m), made: (s, m) => ['hello@sweetwalk.app', 'example@gmail.com'].includes(s.toLowerCase()) || /^(?:some(?:one|body)|secret)@/.test(s) || RESERVED.test(m[1]) },
  { what: 'a phone number', is: /(?<![\d.\w-])(?:\+1[ .-]?)?\(?([2-9]\d\d)\)?[ .-](\d{3})[ .-]\d{4}(?![\d-])/g, made: (s, m) => [m[1], m[2]].includes('555') },
  { what: "somebody's folder", is: /(?:\/Users\/|\/home\/|\\Users\\)([\w.-]+)|\/private\/(?:tmp|var)\/|\/var\/folders\/|\/Volumes\/\w/g, but: (s, m) => ['somebody', 'node'].includes(m[1]), made: (s, m) => m[1] && MADE_UP.test(m[1]) },
  { what: 'a team number', is: /(?<![\w/+=-])(?=[A-Z]*\d)(?=\d*[A-Z])[A-Z\d]{10}(?![\w/+=-])/g, letters: true, but: s => /^Q\d{9}$|^\d+[HLMV]\d+$/.test(s), made: s => ['ABCDE12345', 'KEY1234567', 'KEY7654321', 'Q7MADEUP42', 'Z9ELSEBODY'].includes(s) },
  { what: "somebody's device", is: /\b([A-Z]\w+)['’]s (?:iPhone|iPad|MacBook|iMac|Mac|Apple Watch)\b(?! with)|\b[\dA-F]{8}-[\dA-F]{16}\b|\b[\w-]*(?:MacBook|iMac|Mac-mini|Mac-Studio|iPhone|iPad)[\w-]*\.local\b/g, made: (s, m) => m[1] && MADE_UP.test(m[1]) },
  { what: "a server's address", is: /(?<![\w.-])((?:[\w-]+\.)+(?:workers\.dev|pages\.dev|onrender\.com|trycloudflare\.com|cfargotunnel\.com|ngrok(?:-free)?\.app|ngrok\.io|ts\.net|vercel\.app|netlify\.app|fly\.dev|herokuapp\.com))\b/gi, made: s => pretend(s) || trap(s) },
  { what: "somebody's repository", is: /github\.com\/([\w-]+)\/[\w.-]+/g, but: s => /\/(?:yonaskolb\/XcodeGen|apps\/xcode-cloud|settings\/)/.test(s), made: (s, m) => ['containers', 'googlefonts', 'jo', 'sponsors'].includes(m[1]) },
  { what: 'a website nobody looked at', is: /https?:\/\/(?:[^\s/@"'<>`\\)]*@)?((?:[a-z\d-]+\.)+[a-z]{2,})(?![\w-])/gi, made: (s, m) => RESERVED.test(m[1]) || under(m[1], KNOWN) || pretend(m[1]) || trap(m[1]) },
];

/** What somebody could read in a file. From a picture, a film or a font that's the runs of plain letters in it, such as where it was made. */
export const readable = bytes => bytes.includes(0) ? { text: (bytes.toString('latin1').match(/[\x20-\x7e]{10,}/g) ?? []).join('\n'), letters: false } : { text: bytes.toString('utf8'), letters: true };

/** Files that are a key themselves, or hold some. */
const HOLDS = /(?:^|\/)(?:\.env|\.dev\.vars|[^/]*\.(?:p8|p12|pfx|pem|key|mobileprovision|keychain-db))$/;
const seen = new Map(), once = w => seen.get(w) ?? seen.set(w, print(w)).get(w), names = new Map();
const naming = ours => names.get(ours) ?? names.set(ours, new Map(Object.entries(ours).flatMap(([what, all]) => all.map(p => [p, what])))).get(ours);
/** Every private thing in a text, as a kind and a line. `strict` also counts what's only made up or public, for places where nobody should be named at all. */
export function found(text, { file = '', letters = true, strict = false, ours = OURS } = {}) {
  const all = [], named = naming(ours), put = (what, at) => all.push({ what, at });
  for (const { what, is, but, made, letters: only } of KINDS) if (letters || !only) for (const m of text.matchAll(is)) if (!but?.(m[0], m, file) && (strict || !made?.(m[0], m))) put(what, m.index);
  let last = null; for (const m of text.matchAll(/[\p{L}\d]+/gu)) {
    const p = once(m[0].toLowerCase()), two = last && m.index - last.end <= 3 ? `${last.p} ${p}` : ''; if (named.has(p)) put(named.get(p), m.index); if (named.has(two)) put(named.get(two), last.at);
    last = { p, at: m.index, end: m.index + m[0].length };
  }
  let line = 1, from = 0; return all.sort((a, b) => a.at - b.at).map(({ what, at }) => { for (let i = text.indexOf('\n', from); i >= 0 && i < at; i = text.indexOf('\n', from)) { line++; from = i + 1; } return { what, line }; });
}
/** The same for a file's bytes, and for its own name. */
export const within = (file, bytes) => [...(HOLDS.test(file) ? [{ what: 'a key', line: 0 }] : []), ...found(file, { file }).map(({ what }) => ({ what, line: 0 })), ...(({ text, letters }) => found(text, { file, letters }))(readable(bytes))];
/** Goes through some files of a folder. */
export const through = (root, files) => files.flatMap(file => within(file, readFileSync(join(root, file))).map(f => ({ file, ...f })));
export const say = ({ file, line, what }) => line ? `${file}:${line} has ${what} in it` : `The name of ${file} says it: ${what}`;

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) for (const words of process.argv.slice(2)) console.log(print(words));
