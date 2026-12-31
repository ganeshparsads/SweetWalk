// Does the helper that's live understand everything this version of the app can say to it? If not, the app isn't released (docs/releasing.md).
// An older helper says nothing to what it doesn't know, and then the app goes on without it, so otherwise nobody would notice.
//   node ios/ci_scripts/understood.mjs by-hand     the same for an app that's made by hand, with the settings in ios/Local.xcconfig
//   node ios/ci_scripts/understood.mjs for-review  the same for one that goes to Apple for the App Store, and whether the helper is ready for that (docs/releasing.md)
// In a release the settings come in through the input: where the helper is, the key to it, and where friends' letters go, if they go anywhere. None of them is ever said.
// The helper only says yes or no to each example. Nothing is looked at, ordered or kept.
import { existsSync, readFileSync } from 'node:fs';
import { createAsker } from '../../agent/sealed.mjs';

const at = name => new URL(`../../${name}`, import.meta.url), shared = name => JSON.parse(readFileSync(at(`shared/${name}.json`), 'utf8')), stop = why => { console.error(`error: ${why}`); process.exit(1); };
/** A yes in advance travels with the text that was signed beside it, so its examples are put together here. */
const inAdvance = () => { const { ask, good } = shared('permit'); return good.map(signed => ({ ...ask, ...signed })); };
/** What the app says, one example of each kind and more. Its own tests hold it to the same files. */
const { asks, calls, paying, practice, tricks, account } = shared('runner'), note = shared('note'), all = [asks, calls.asks, paying.asks, practice.asks, tricks.asks, account.asks, account.ways.asks, note.asks, note.wishes.asks, shared('cards').asks, shared('sellers').asks, shared('coach').asks, inAdvance()].flat();

const forReview = process.argv[2] === 'for-review', byHand = forReview || process.argv[2] === 'by-hand', file = at('ios/Local.xcconfig'); if (byHand && !existsSync(file)) stop('There is no ios/Local.xcconfig, so nobody knows which helper this app will have.');
const lines = byHand ? readFileSync(file, 'utf8') : readFileSync(0, 'utf8'), set = name => new RegExp(`^${name} *= *(.*?) *$`, 'm').exec(lines)?.[1] ?? '';
const [runner, key, friends] = byHand ? ['SWEETWALK_RUNNER', 'SWEETWALK_RUNNER_KEY', 'SWEETWALK_FRIENDS'].map(set) : lines.split('\n'); if (!runner || !key) stop('This app has no helper, so there is nobody to ask.');

const near = /^(\d+(\.\d+){3}|localhost)(:\d+)?$/, page = (host, path) => `${near.test(host) ? 'http' : 'https'}://${host}${path}`; let asker; try { asker = createAsker(key); } catch { stop("The key to the helper isn't one."); }
/** It may be asleep, or the line may be bad, so it's asked three times. What went wrong could name the address, so only its code is said. */
async function get(url, options = {}) {
  for (let left = 2; ; left--) try { const r = await fetch(url, { ...options, redirect: 'error', signal: AbortSignal.timeout(20_000) }); if (r.status < 500) return r; throw Object.assign(new Error(), { code: r.status }); } catch (e) {
    if (!left) stop(`Nobody answers where the helper should be (${e.code ?? e.cause?.code ?? e.name}), so nobody knows what it understands.`); await new Promise(ok => setTimeout(ok, 1500));
  }
}
/** What it answers, or null from one that doesn't even know this question. */
async function told(ask) { const { id, bytes } = asker.sealed({ v: 1, ...ask }), r = await get(page(runner, '/runner'), { method: 'POST', headers: { 'content-type': 'application/octet-stream' }, body: bytes }); return r.ok ? asker.opened(Buffer.from(await r.arrayBuffer()), id) : null; }
/** Yes or no, or null. */
async function can(ask) { const said = await told({ do: 'can', ask }); return typeof said?.can === 'boolean' ? said.can : null; }

const FIRST = 'Put the new helper live before the app: node edge/cloud.mjs.';
if (await can(all[0]) === null) stop(`The helper is older than this app, or it has another key. ${FIRST}`);
const lost = [...new Set((await Promise.all(all.map(async ask => await can(ask) ? null : ask.do))).filter(Boolean))]; if (lost.length) stop(`The helper doesn't understand everything this app says: ${lost.join(', ')}. ${FIRST}`);
/** Every copy of the app leads to our privacy policy, at the address where friends' letters go, or else at the helper's. On your own network the helper has no pages, and then the app has no button for one. */
const front = friends || (near.test(runner) ? '' : runner), policy = front && await get(page(front, '/privacy')); if (front && !(policy.ok && /<h1>Privacy policy<\/h1>/.test(await policy.text()))) stop(`The app leads to a privacy policy that isn't there. ${FIRST}`);
if (friends) {
  const opens = await get(page(friends, '/.well-known/apple-app-site-association')), letter = await get(page(friends, '/friend'));
  if (!letter.ok || !opens.ok || !(await opens.json().catch(() => null))?.applinks?.details?.length) stop(`The helper can't take friends' letters yet, or doesn't say which app opens their links. ${FIRST}`);
}
// Apple reads the page for help, and so does everybody the App Store sends there. It has to have the very address that's in the app.
if (forReview) {
  const mail = set('SWEETWALK_MAIL'), said = await told({ do: 'ready' }), help = mail && front && await get(page(front, '/support')); if (!mail) stop('This app has no address where people can write to us (SWEETWALK_MAIL), and Apple wants one.');
  if (said?.ready !== true) stop(`The helper says it isn't ready for the App Store${Array.isArray(said?.lacks) && said.lacks.length ? `. It lacks ${said.lacks.map(w => String(w).replace(/[^a-z]/g, '')).join(', ')}` : ''}. \`node edge/cloud.mjs\` says how to put in what's missing.`);
  if (!help?.ok || !(await help.text()).includes(`href="mailto:${mail}"`)) stop("The page for help, at /support, isn't there or has another address than the app.");
  console.log('The helper is ready for the App Store.');
}
console.log(`The helper understands all ${all.length} examples of what this app says${friends ? ', and has a place for letters from friends' : ''}.`);
