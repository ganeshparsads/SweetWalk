// The server's few small pages: what somebody sees who opens a friend's link in a browser, the file that lets Apple open it in the app instead, what we do with what we hear about people (privacy.mjs), where to write to us (support.mjs), and the poster at the address itself (front.mjs) with the files it shows (shown.mjs).
// The part of a friend's link behind the # is their secret. Browsers never send it, and that page gives it to nobody but the app: it loads nothing, asks for nothing and can't send anything, because its policy only lets the one script on it run.
import { STYLE as PLAIN, privacy } from './privacy.mjs';
import { support } from './support.mjs';
import { answer, front } from './front.mjs';
import { HOMES, ROBOTS, SITEMAP, preview } from './share.mjs';
import { FILES, cards, handed, there } from './shown.mjs';
import { ICON } from './signs.mjs';

/** What Apple calls our app, and what it calls a team or a key: ten letters and digits. Apple opens friends' links with the name, and it's whom a token is for when somebody signs in (server/apple.mjs). */
export const APP = 'app.sweetwalk.ios', TEAM = /^[A-Z\d]{10}$/;

/** It's put in the button, and only when it looks the way a secret does. Nothing from the address is ever shown. */
const SCRIPT = `
const open = document.getElementById('open'), part = document.getElementById('part');
const look = () => {
  const whole = /^#[\\w-]{43}$/.test(location.hash);
  if (whole) open.setAttribute('href', 'sweetwalk://friend' + location.hash); else open.removeAttribute('href');
  open.hidden = !whole; part.hidden = whole;
};
addEventListener('hashchange', look); look();
`;
/** The app's own two colors for friends. */
const STYLE = `
html { background: #0f3d63; color: #a9ebc6; font: 500 1.125rem/1.45 ui-rounded, system-ui, sans-serif; }
main { max-width: 30rem; margin: 0 auto; padding: 12vh 1.5rem 3rem; }
h1 { font-size: 2.75rem; font-weight: 900; line-height: 1; margin: 0 0 1.5rem; text-wrap: balance; }
p { margin: 0 0 1.25rem; }
a { display: block; background: #a9ebc6; color: #0f3d63; border-radius: 1.5rem; padding: 1rem 1.5rem; font-weight: 800; text-align: center; text-decoration: none; }
[hidden] { display: none; }
small { font-size: 0.9375rem; }
`;
const WORDS = {
  en: {
    title: 'Be friends on Sweet Walk?', open: 'Open Sweet Walk',
    what: "Sweet Walk finds you a good reason to go outside. As friends you'd see what each other's walks were for and on which day, and nothing else about them.",
    ask: 'The app shows you who this is from, and you say yes or no there. Until then nobody hears of you.',
    part: 'Some of this link is missing. Ask for it again, and open all of it.',
    still: 'This page needs JavaScript, to hand the link to the app.',
    get: 'No app yet? Look for Sweet Walk in the App Store, or ask whoever sent you this how to get it. Then open this link again.',
    note: 'The link is for one person, and works for a week at most. This page keeps nothing and sends nothing.',
  },
  es: {
    title: '¿Somos amigos en Sweet Walk?', open: 'Abrir Sweet Walk',
    what: 'Sweet Walk te encuentra una buena razón para salir. Como amigos verían para qué fueron los paseos del otro y qué día, y nada más de ellos.',
    ask: 'La app te muestra de quién es, y ahí dices que sí o que no. Hasta entonces nadie sabe de ti.',
    part: 'Falta una parte de este enlace. Pide que te lo manden otra vez, y ábrelo entero.',
    still: 'Esta página necesita JavaScript para pasarle el enlace a la app.',
    get: '¿Todavía no tienes la app? Busca Sweet Walk en la App Store, o pregúntale a quien te mandó esto cómo conseguirla. Después abre otra vez este enlace.',
    note: 'El enlace es para una sola persona, y sirve una semana como mucho. Esta página no guarda ni manda nada.',
  },
};
const page = (lang, card, w = WORDS[lang]) => `<!doctype html>
<html lang="${lang}">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${w.title}</title>
${preview('friend', lang, { card })}
<style>${STYLE}</style>
<main>
<h1>${w.title}</h1>
<p>${w.what}</p>
<p>${w.ask}</p>
<p><a id="open" hidden>${w.open}</a></p>
<p id="part" hidden>${w.part}</p>
<noscript><p>${w.still}</p></noscript>
<p>${w.get}</p>
<p><small>${w.note}</small></p>
</main>
<script>${SCRIPT}</script>
</html>
`;
/** Only this very text may run or dress the page. It's worked out from the text itself, so the two can't drift apart. */
const print = async text => `'sha256-${btoa(String.fromCharCode(...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)))))}'`;
/** A page of ours, and what goes with every one of them: nobody can put it in a frame, it says nobody where it was opened, and nobody keeps it. `may` is what its policy allows on top of its own style, and its own script if it has one.
 *  One with a form (`asks`) may send it to its own address. It also says to that address where the form was, and to nobody else, because older browsers have no other way to show that it was ours. */
export async function sent(html, { script, style, may = '', found = false, asks = false, status = 200 }) {
  const policy = `default-src 'none'; ${script ? `script-src ${await print(script)}; ` : ''}style-src ${await print(style)}; ${may}base-uri 'none'; form-action ${asks ? "'self'" : "'none'"}; frame-ancestors 'none'`;
  return new Response(html, { status, headers: {
    'content-type': 'text/html; charset=utf-8', 'content-security-policy': policy, 'referrer-policy': asks ? 'same-origin' : 'no-referrer', 'x-content-type-options': 'nosniff',
    'cross-origin-opener-policy': 'same-origin', ...(!found && { 'x-robots-tag': 'noindex' }), 'cache-control': 'no-store', vary: 'accept-language',
  } });
}
/** The language somebody's browser asks for first, if we speak it. */
export const speaks = request => /^\s*es\b/i.test(request.headers.get('accept-language') ?? '') ? 'es' : 'en';

/** The address itself in one language. It's the only page that somebody may come upon by searching. */
const home = (lang, env) => { const { html, ...how } = front(lang, env, there(env), cards(env)); return sent(html, { ...how, found: true }); };
/** Something for programs to read. */
const plain = (text, type) => () => new Response(text, { headers: { 'content-type': type, 'cache-control': 'max-age=3600', 'x-content-type-options': 'nosniff' } });

export const PAGES = {
  '/': (request, env) => home(speaks(request), env),
  /** In Spanish, whatever the browser asks for. What searches the web or shows links mostly doesn't ask for a language, so it would never see that there is one. */
  [HOMES.es]: (_, env) => home('es', env),
  '/robots.txt': plain(ROBOTS, 'text/plain; charset=utf-8'),
  '/sitemap.xml': plain(SITEMAP, 'application/xml; charset=utf-8'),
  /** Where people can write to us is a setting too, because an address of somebody's has no place in the repo. */
  '/privacy': (request, env, lang = speaks(request)) => sent(privacy(lang, { mail: env.CONTACT, gmail: Boolean(env.MAIL_TOKEN?.trim() && env.ALERT_TO?.trim()), head: preview('privacy', lang, { card: cards(env) }) }), { style: PLAIN }),
  /** Where Apple's App Store sends whoever needs help. Without a way to write it isn't there. */
  '/support': (request, env, lang = speaks(request)) => { const html = support(lang, { mail: env.CONTACT, style: PLAIN, head: preview('support', lang, { card: cards(env) }) }); return html && sent(html, { style: PLAIN }); },
  /** The logo in a browser's tab. Browsers ask for it here by themselves, so no page has to name it. */
  '/favicon.ico': () => new Response(Uint8Array.from(atob(ICON), c => c.charCodeAt(0)), { headers: { 'content-type': 'image/x-icon', 'cache-control': 'public, max-age=86400', 'x-content-type-options': 'nosniff' } }),
  '/friend': (request, env) => sent(page(speaks(request), cards(env)), { script: SCRIPT, style: STYLE }),
  /** Whose app it is, by the number Apple knows the team by. That's a setting at Cloudflare and isn't written down here. Without it a link opens the page above, and the button there opens the app. */
  async '/.well-known/apple-app-site-association'(_, { APPLE_TEAM }) {
    const team = (APPLE_TEAM ?? '').trim(); if (!TEAM.test(team)) return null;
    return new Response(JSON.stringify({ applinks: { details: [{ appIDs: [`${team}.${APP}`], components: [{ '/': '/friend', '#': '?*' }] }] } }), { headers: { 'content-type': 'application/json', 'cache-control': 'max-age=3600' } });
  },
};
/** What the page at the address itself shows. Each has an address of its own, and it's only there when the file is. */
for (const name of FILES) PAGES[`/${name}`] = (request, env) => handed(name, request, env);
/** What somebody reads who has sent the form on that page (beta.mjs), in the language of the page it was on. */
export const replied = (request, is, env) => { const { html, ...how } = answer(new URL(request.url).pathname === HOMES.es ? 'es' : speaks(request), is, env); return sent(html, { ...how, status: { done: 200, wrong: 400, later: 503 }[is] }); };
/** They're there whoever answers the rest, because every copy of the app leads to one of them, Apple to another, and people type the first. */
const ALWAYS = [...Object.values(HOMES), '/robots.txt', '/sitemap.xml', '/privacy', '/support', '/favicon.ico', ...FILES.map(name => `/${name}`)];
/** The page at this address, or nothing. Without boxes for friends their links lead nowhere, so there's no page for them either. */
export const pageAt = (path, { CLOUD_FRIENDS }) => Object.hasOwn(PAGES, path) && (ALWAYS.includes(path) || CLOUD_FRIENDS) ? PAGES[path] : null;
