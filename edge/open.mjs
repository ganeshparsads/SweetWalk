// Makes the way in from anywhere, once: a private tunnel to this computer, one service for each door, and the Worker in front of them.
//   npx wrangler@4.177.0 login     with your own Cloudflare account. The free plan is enough
//   node edge/open.mjs             makes what's missing, and puts the Worker in place
//   node edge/open.mjs --at walk.your.domain     the same, at an address on a domain of yours that's at Cloudflare. Addresses it had before go on working
//   npm start -- --away            opens the tunnel while the runner works
//   node edge/open.mjs --close     takes all of it down again
// What it made is noted in .runtime/edge, which is never committed. It never touches anything on the account that it didn't make.
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { chmodSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { FILM, SCREENS, STILL } from './front.mjs';
import { CARD, CARDS } from './share.mjs';
import { senderAt } from './letter.mjs';
import { FILES } from './shown.mjs';

/** With `--name detour-something` there can be another one beside the real one, to try things on. */
export const NAME = process.argv.includes('--name') ? process.argv[process.argv.indexOf('--name') + 1] : 'detour', folder = new URL(`../.runtime/edge${NAME === 'detour' ? '' : `-${NAME}`}/`, import.meta.url);
if (!/^detour(-[a-z\d]+)*$/.test(NAME)) throw new Error('A name starts with detour, such as detour-next');
const notes = new URL('made.json', folder), settings = new URL('wrangler.json', folder);
const UUID = /[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}/gi, quiet = { ...process.env, WRANGLER_HIDE_BANNER: 'true', WRANGLER_SEND_METRICS: 'false', CI: 'true', NO_COLOR: '1' };
const cloudflared = process.env.CLOUDFLARED_PATH ? {} : (p => p && { CLOUDFLARED_PATH: p })(spawnSync('which', ['cloudflared'], { encoding: 'utf8' }).stdout.trim()) || {};
const WRANGLER = ['--yes', 'wrangler@4.177.0'];

/** The ids and addresses say whose account it is, so they never get printed. */
export const hidden = s => (made().at ?? []).reduce((s, own) => s.replaceAll(own, '(address)'), s).replace(/[\w.%+-]+@[\w.-]+/g, '(email)').replace(/[\da-f]{32}/gi, '(id)').replace(UUID, '(id)').replace(/[\w-]+\.[\w-]+\.workers\.dev/g, '(address)');
/** `input` is for secrets: it isn't on the command line, and it isn't printed. `out` isn't either. */
export const wrangler = (args, { may = false, input } = {}) => {
  const r = spawnSync('npx', [...WRANGLER, ...args], { cwd: fileURLToPath(folder), env: quiet, encoding: 'utf8', timeout: 600_000, input }), said = r.stdout + r.stderr;
  if (r.status !== 0 && !may) throw new Error(`wrangler ${args.slice(0, 3).join(' ')} didn't work:\n${hidden(said).trim()}`);
  return { ok: r.status === 0, said, out: r.stdout };
};

export const made = () => existsSync(notes) ? JSON.parse(readFileSync(notes, 'utf8')) : {};
const write = (path, what) => { writeFileSync(path, JSON.stringify(what, null, 2) + '\n', { mode: 0o600 }); chmodSync(path, 0o600); };
export const note = it => write(notes, it);
/** Where phones knock: at a domain of your own if there is one, and otherwise at the free address. */
export const front = it => it.at?.[0] ?? it.host;
/** The domain asked for on this run, if it's a new one. */
export function moves(it) {
  const n = process.argv.indexOf('--at'), to = process.argv[n + 1]; if (n < 0) return false;
  if (!/^([a-z\d]([a-z\d-]*[a-z\d])?\.)+[a-z]{2,}$/.test(to ?? '') || to.endsWith('.workers.dev')) throw new Error('An address of your own looks like walk.your.domain');
  const fresh = it.at?.[0] !== to; it.at = [to, ...(it.at ?? []).filter(a => a !== to)]; return fresh;
}

/** What there is so far. A Worker by this name that we didn't make belongs to something else. */
export function begin() {
  mkdirSync(folder, { recursive: true });
  const it = { services: {}, ...made() };
  if (!it.host && wrangler(['deployments', 'list', '--name', NAME], { may: true }).ok) throw new Error(`There's already a Worker called "${NAME}" on this account, and it isn't ours`);
  return it;
}

export const SERVICES = { RUNNER: { name: `${NAME}-runner`, port: 8790 }, ANSWERS: { name: `${NAME}-answers`, port: 8789 } };
const OBJECTS = { CLOUD_RUNNER: 'Runner', CLOUD_ANSWERS: 'Tallies', CLOUD_FRIENDS: 'Boxes', CLOUD_BETA: 'Beta' }, each = of => Object.fromEntries(Object.values(OBJECTS).map(name => [name, { type: 'durable-object', ...of }]));
/** What Cloudflare keeps when the runner lives there. cloud.mjs makes it, and putting the Worker in place from here leaves it as it is. Without an image it's all taken down. */
const keeps = ({ image, on, since, money, shops, email }, own) => image ? {
  compatibility_flags: ['nodejs_compat'], vars: { AT: on ? 'cloud' : 'home', ...(since && { SINCE: since }), ...(own && { OWN: own }), ...(money === 'live' && { MONEY: money }), ...(['look', 'order'].includes(shops) && { SQUARE_SHOPS: shops }) }, exports: each({ storage: 'sqlite' }), durable_objects: { bindings: Object.entries(OBJECTS).map(([name, class_name]) => ({ name, class_name })) },
  // It can send from one address and no other, and only at a domain of our own.
  ...(email && own && { send_email: [{ name: 'EMAIL', allowed_sender_addresses: [senderAt(own)] }] }),
  containers: [{ name: `${NAME}-runner`, class_name: OBJECTS.CLOUD_RUNNER, scheduling_policy: 'durable_object', images: { base: { image } } }],
} : { exports: each({ state: 'deleted' }) };
/** The files that the page at the address itself shows (shown.mjs), if there are any. Our Worker always hears first who asks for one, so nothing in that folder has an address of its own. */
const files = shown => Object.keys(shown).length ? { assets: { directory: fileURLToPath(new URL('shown/', folder)), binding: 'FILES', run_worker_first: true, html_handling: 'none' } } : {};
/** Each service is one door on this computer. A Worker can reach nothing else through it, whatever address it asks for. `shown` is what there is of the files, as [how long, a print]. */
export const config = ({ services, cloud, at, shown = {} }) => { const { vars, ...kept } = cloud ? keeps(cloud, at?.[0]) : {}, told = { ...vars, ...(Object.keys(shown).length && { SHOWN: shown }) }; return {
  name: NAME, main: fileURLToPath(new URL(cloud?.image ? 'inside.mjs' : 'worker.mjs', import.meta.url)), compatibility_date: '2026-12-01', workers_dev: true, preview_urls: false, ...(at?.length && { routes: at.map(pattern => ({ pattern, custom_domain: true })) }), observability: { enabled: false },
  vpc_services: Object.entries(services).map(([binding, service_id]) => ({ binding, service_id })),
  // A phone asks once a second while the runner is out. This is room for two of them on one Wi-Fi, and no more.
  ratelimits: [{ name: 'KNOCKS', namespace_id: NAME === 'detour' ? '8790' : '8791', simple: { limit: 300, period: 60 } }], ...kept, ...(Object.keys(told).length && { vars: told }), ...files(shown),
}; };

/** One door on this computer that a Worker can reach through the tunnel. */
export function serve(it, binding, { name, port }) {
  const said = wrangler(['vpc', 'service', 'create', name, '--type', 'http', '--tunnel-id', it.tunnel, '--ipv4', '127.0.0.1', '--http-port', `${port}`]).said, id = said.match(/Created VPC service:\s*([\da-f-]{36})/i)?.[1];
  if (!id) throw new Error(`Cloudflare didn't say which service it made:\n${hidden(said)}`);
  it.services[binding] = id; note(it);
}
/** The most that Cloudflare takes of one file, the most that all pictures on the page may have together, and the most for the picture of a link, because WhatsApp leaves out larger ones. Nobody waits for them: all but the still are only fetched by whoever gets as far as them, and the page itself never shows the picture for a link to it. */
export const MOST = { file: 25 * 2 ** 20, pictures: 900_000, card: CARD.most };
/** Lays out what the page at the address itself shows: the trailer and its still, which are only on this computer, and the screens and the pictures for links (cards.mjs) the way they are in docs right now. What isn't there or is too large is left out, and the page is whole without it. */
export function lay({ to = new URL('shown/', folder), own = new URL('../.runtime/', import.meta.url), screens = new URL('../docs/screens/', import.meta.url), cards = new URL('../docs/art/share/', import.meta.url), say = console.log } = {}) {
  const shown = {}; let pictures = 0; rmSync(to, { recursive: true, force: true });
  for (const name of FILES) {
    const isCard = CARDS.includes(name), from = new URL(name, isCard ? cards : SCREENS.includes(name) ? screens : own); if (!existsSync(from) || name === STILL && !shown[FILM]) continue;
    const bytes = readFileSync(from), isPicture = name !== FILM && !isCard, most = isCard ? MOST.card : isPicture ? MOST.pictures - pictures : MOST.file; if (!bytes.length || bytes.length > most) { say(`${isCard ? 'A link to us' : 'The page at /'} goes without ${name}: it has ${bytes.length} bytes, and there's room for ${most}.`); continue; }
    if (isPicture) pictures += bytes.length; mkdirSync(to, { recursive: true }); writeFileSync(new URL(name, to), bytes); shown[name] = [bytes.length, createHash('sha256').update(bytes).digest('base64url').slice(0, 16)];
  }
  return shown;
}
/** Puts the Worker in place, the way the notes say, with the files as they are now. What comes back is which there are. */
export function deploy(it) {
  const shown = lay(); write(settings, config({ ...it, shown }));
  const { said } = wrangler(['deploy', '--config', fileURLToPath(settings)]); it.host = said.match(/https:\/\/([\w-]+\.[\w-]+\.workers\.dev)/)?.[1] ?? it.host;
  if (!it.host) throw new Error(`The Worker has no address:\n${hidden(said)}`);
  note(it); return shown;
}
export const remove = () => wrangler(['delete', '--name', NAME, '--force', '--config', fileURLToPath(settings)]);

function open() {
  const it = begin();
  if (!it.tunnel) { it.tunnel = wrangler(['tunnel', 'create', NAME]).said.match(/ID:\s*([\da-f-]{36})/i)?.[1]; if (!it.tunnel) throw new Error("Cloudflare didn't say which tunnel it made"); note(it); }
  for (const [binding, service] of Object.entries(SERVICES)) if (!it.services[binding]) serve(it, binding, service);
  moves(it); deploy(it); console.log("It's open. Run `npm start -- --away`, and build the app again.");
}
function close() {
  const it = made(); if (it.cloud) throw new Error('First take down the runner at Cloudflare: node edge/cloud.mjs --close');
  if (it.host) remove();
  for (const id of Object.values(it.services ?? {})) wrangler(['vpc', 'service', 'delete', id]);
  if (it.tunnel) wrangler(['tunnel', 'delete', it.tunnel, '--force']);
  rmSync(folder, { recursive: true, force: true }); console.log("It's closed, and nothing is left on the account.");
}

/** Keeps the tunnel up while the runner works. The key to it goes from Cloudflare to the tunnel, and neither the screen nor the command shows it. */
export function dig({ tunnel }, { log = console.error, run = spawn, again = 5000 } = {}) {
  let child, over = false, timer;
  const go = () => {
    child = run('npx', [...WRANGLER, 'tunnel', 'run', tunnel], { env: { ...quiet, ...cloudflared }, stdio: ['ignore', 'ignore', 'ignore'], detached: true });
    child.on('error', () => {}).on('close', () => { if (over) return; log(`The tunnel stopped. Trying again in ${again / 1000} seconds.`); timer = setTimeout(go, again); });
  };
  go();
  return { fill: () => { over = true; clearTimeout(timer); try { process.kill(-child.pid, 'SIGTERM'); } catch {} } };
}

if (process.argv[1]?.endsWith('edge/open.mjs')) try { process.argv.includes('--close') ? close() : open(); } catch (e) { console.error(e.message); process.exitCode = 1; }
