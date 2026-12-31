// What a link to one of our pages looks like before anybody opens it: in a message, in a post, and in a search. Each page says it in its head, and whoever shows the link reads it there. Without that they take any picture they find on the page, and cut it anywhere.
// The words are in copy.mjs. The pictures are drawn by cards.mjs, lie beside the Worker like the trailer (shown.mjs), and are the only files of ours that another website may show.
// There's one real address, whichever of ours somebody came by. The page at it answers in the language of the browser, and what shows links or searches the web mostly doesn't say one. So Spanish has an address of its own.
import { COPY, LINKS } from './copy.mjs';

export const HOME = 'https://sweetwalk.app', NAME = 'Sweet Walk', HOMES = { en: '/', es: '/es' };
/** The pictures, one for each kind of page that has its own, in both languages. The page about privacy and the one for help have the one of the front page. */
export const KINDS = ['home', 'friend', 'try'], CARD = { size: [1200, 630], most: 300_000 }, cardOf = (kind, lang) => `card${kind === 'home' ? '' : `-${kind}`}-${lang}.png`, CARDS = KINDS.flatMap(kind => Object.keys(HOMES).map(lang => cardOf(kind, lang)));
/** Everything that's painted on one, from the top down. The name is on each of them: as the two big lines, or at the foot. */
export const painting = (kind, lang) => { const { big = NAME.toUpperCase().split(' '), stripes } = LINKS[lang][kind]; return { big, stripes: kind === 'home' ? stripes : [...stripes, NAME.toUpperCase()] }; };
/** What it's called for whoever can't see it. */
export const spoken = (kind, lang) => { const { big, stripes } = painting(kind, lang); return LINKS[lang][kind].alt.replace('%', () => [big.join(' '), ...stripes].join(', ')); };

/** What Apple calls the app in its store, in the address it has there. */
const number = store => /\/id(\d+)$/.exec(store ?? '')?.[1];
/** The app in the words that search engines share (schema.org). It has only what's true today: no stars, because nobody has given any, and no way to get it before there is one. It's in a block that no browser runs, so the page's policy has nothing to allow for it. */
const about = (lang, store, picture) => JSON.stringify({
  '@context': 'https://schema.org', '@type': 'MobileApplication', name: NAME, url: `${HOME}${HOMES[lang]}`, description: COPY[lang].about, inLanguage: Object.keys(HOMES), operatingSystem: 'iOS 27, iPadOS 27', availableOnDevice: 'iPhone, iPad', applicationCategory: 'HealthApplication', countriesSupported: 'US', isAccessibleForFree: true,
  ...(picture && { image: picture }), ...(store && { installUrl: store }),
}).replaceAll('<', '\\u003c');

/** What goes into the head of a page, before its style, because whoever shows links only reads the beginning of a page. `card` says where a picture is, or that there's none. `store` is the app's page at Apple once it has one.
 *  A friend's link has a secret behind its #, and nobody who shows links ever gets that. Some of them send people to the address the page calls its own, though, and there it would be missing. So that page doesn't name one. */
export function preview(page, lang, { card = () => null, store = null } = {}) {
  const isHome = page === 'home', { title, about: says } = isHome ? COPY[lang] : LINKS[lang][page], kind = KINDS.includes(page) ? page : 'home', at = `${HOME}${isHome ? HOMES[lang] : `/${page}`}`, file = card(cardOf(kind, lang)), picture = file && `${HOME}${file}`;
  const of = (name, content) => `<meta property="og:${name}" content="${content}">`, named = (name, content) => `<meta name="${name}" content="${content}">`, others = Object.keys(HOMES).filter(one => one !== lang), app = number(store);
  return [
    ...(isHome ? [`<link rel="canonical" href="${at}">`, ...Object.entries({ ...HOMES, 'x-default': '/' }).map(([one, path]) => `<link rel="alternate" hreflang="${one}" href="${HOME}${path}">`)] : []),
    named('description', says), of('type', 'website'), of('site_name', NAME), of('title', title), of('description', says), ...(page === 'friend' ? [] : [of('url', at)]), of('locale', `${lang}_US`), ...others.map(one => of('locale:alternate', `${one}_US`)),
    ...(picture ? [of('image', picture), of('image:type', 'image/png'), of('image:width', CARD.size[0]), of('image:height', CARD.size[1]), of('image:alt', spoken(kind, lang))] : []), named('twitter:card', picture ? 'summary_large_image' : 'summary'),
    ...(isHome && app ? [named('apple-itunes-app', `app-id=${app}`)] : []), ...(isHome ? [`<script type="application/ld+json">${about(lang, store, picture)}</script>`] : []),
  ].join('\n');
}

/** What search engines may read: all there is. Which pages they may show is said on each page itself, and they only find that out when they may read it. Cloudflare puts remarks of its own above this. */
export const ROBOTS = `User-agent: *\nAllow: /\n\nSitemap: ${HOME}/sitemap.xml\n`;
/** The pages that somebody may come upon by searching, each with its other language. */
export const SITEMAP = `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">
${Object.values(HOMES).map(path => `<url><loc>${HOME}${path}</loc>${Object.entries({ ...HOMES, 'x-default': '/' }).map(([lang, to]) => `<xhtml:link rel="alternate" hreflang="${lang}" href="${HOME}${to}"/>`).join('')}</url>`).join('\n')}
</urlset>
`;
