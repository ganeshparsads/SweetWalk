// Lets the runner live at Cloudflare, so it works when nobody's computer is on. The address and the keys stay the same, so the phones don't notice.
//   npx wrangler@4.177.0 login      with your own Cloudflare account. A container needs its Workers Paid plan
//   node edge/cloud.mjs             makes or updates all of it, and leaves it to whoever answered the phones to go on doing so
//   node edge/cloud.mjs --at walk.your.domain     the same, at an address on a domain of yours that's at Cloudflare. Then build the app again
//   node edge/cloud.mjs --switch    the runner at Cloudflare answers from now on
//   node edge/cloud.mjs --back      your computer does again. Run `npm start -- --away`
//   node edge/cloud.mjs --money live     the till takes real money from now on, once it has a key for that. `--money test` turns it back
//   node edge/cloud.mjs --shops look      real restaurants that sell through Square come up, with their menus. `--shops order` also lets the helper have an order made there, and `--shops off` is as if there were none
//   node edge/cloud.mjs --email on     people can sign in with a code that comes by email, once Cloudflare may send from your domain. `--email off` takes that away again
//   node edge/cloud.mjs --tricks    plays five tricks on the runner there, the way a phone does, and says how long each took. That's up to 15 of the month's calls at Swytchcode
//   node edge/cloud.mjs --log       what was stopped in the last 30 days, worst first, and what was ordered in the last seven
//   node edge/cloud.mjs --alert     sends you a made-up alert from there, and says whether it went and why not. That's one of the month's calls at Swytchcode
//   node edge/cloud.mjs --beta      who would like to try the app early. `--beta forget jo@sweetwalk.example` takes one off the list, and `--beta forget all` all of them
//   node edge/cloud.mjs --close     takes down what this made, and leaves what edge/open.mjs made
//   ... --name detour-next          all of the same for another one, to try things on. It needs a workspace of its own at Swytchcode
// The image takes about 120 MB on the way. With CLOUD_DIR it goes somewhere else than .runtime.
import { createHash, randomUUID } from 'node:crypto';
import { chmodSync, existsSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { loadKey, pointAppHere } from '../answers/lan.mjs';
import { OFF, broken, page, whole } from '../gate/report.mjs';
import { WHY } from '../gate/unsent.mjs';
import { aged } from '../server/places.mjs';
import { LACKS, readiness } from '../server/ready.mjs';
import { createPen } from '../test/pen.mjs';
import { createPhone } from '../test/phone.mjs';
import { PRACTICE, play, trick } from '../test/play.mjs';
import { people } from './beta.mjs';
import { FILM } from './front.mjs';
import { make, push } from './image.mjs';
import { senderAt } from './letter.mjs';
import { NAME, begin, deploy, folder, front, made, moves, note, remove, wrangler } from './open.mjs';
import { CARDS } from './share.mjs';

const REGISTRY = 'registry.cloudflare.com', TOKEN = 'SWYTCHCODE_TOKEN', HELP = 'ADAPTION_KEY', MAIL = ['MAIL_TOKEN', 'ALERT_TO'], keep = process.env.CLOUD_DIR ?? fileURLToPath(new URL('image/', folder)), secrets = new URL('../.runtime/', import.meta.url);
/** The phones have the first two. The third is only on this computer and at Cloudflare, and what's sealed with it may read the log. */
const keys = () => ({ RUNNER_KEY: loadKey(secrets, 'runner-key'), ANSWERS_KEY: loadKey(secrets), OWNER_KEY: loadKey(secrets, 'owner-key') });
/** Who counts what's ordered. Swytchcode does that for a whole workspace, so what's tried out on a second one in the same workspace would use up what everybody may order in a week. Notes from before this was written down are taken for the usual one. */
const USUAL = 'sweet-walk', workspace = () => JSON.parse(readFileSync(new URL('../.swytchcode/tooling.json', import.meta.url), 'utf8')).workspace;
function alone(mine = workspace()) {
  if (NAME === 'detour' || !mine) return mine;
  const others = readdirSync(secrets).filter(f => /^edge(-|$)/.test(f)).map(f => new URL(`${f}/`, secrets)).filter(at => at.href !== folder.href).map(at => new URL('made.json', at)).filter(existsSync).map(f => JSON.parse(readFileSync(f, 'utf8')).cloud);
  if (others.some(it => it?.image && (it.workspace ?? USUAL) === mine)) throw new Error(`Another one counts in the workspace "${mine}", and what's tried out here would use up what everybody may order there in a week. In a copy of the project that's only for this one, run:\n  npx swy workspace use ${USUAL}-trial --create     and then \`npx swy sync\``);
  return mine;
}
/** Phones can only go back to a computer that has a way in. */
const home = it => it.services.RUNNER && it.services.ANSWERS;

/** Cloudflare gives out a key that works for a few minutes. It's in a file only you can read, for as long as the pushing takes. */
function send(it, { digest, from }) {
  const { account_id, username, password } = JSON.parse(wrangler(['containers', 'registries', 'credentials', REGISTRY, '--push', '--json', '--expiration-minutes', '15']).out), sign = fileURLToPath(new URL('push.json', folder)), repo = `${REGISTRY}/${account_id}/${NAME}`, tag = digest.slice(7, 19);
  try {
    writeFileSync(sign, JSON.stringify({ auths: { [REGISTRY]: { auth: Buffer.from(`${username}:${password}`).toString('base64') } } }), { mode: 0o600 }); chmodSync(sign, 0o600);
    push(from, `${repo}:${tag}`, sign);
  } finally { rmSync(sign, { force: true }); }
  it.cloud = { ...it.cloud, image: `${repo}@${digest}`, tags: [...new Set([...it.cloud?.tags ?? [], tag])] }; note(it);
}
async function build() {
  const it = begin(), counts = alone(), image = await make({ keep });
  if (!it.cloud?.image?.endsWith(image.digest)) send(it, image);
  // There used to be a way from here to a small model on your computer. Nobody needs it any more, so it's taken away.
  const { MODEL: old, ...services } = it.services; if (old) { it.cloud.old = old; it.services = services; }
  const moved = moves(it); it.cloud.since = new Date().toISOString(); if (counts) it.cloud.workspace = counts; const shown = deploy(it);
  if (moved && NAME === 'detour') { const { RUNNER_KEY: runnerKey, ANSWERS_KEY: key } = keys(), at = front(it); pointAppHere(new URL('../ios/Local.xcconfig', import.meta.url), { home: at, key, runner: at, runnerKey, friends: at }); console.log('It has an address of its own now. Build the app again to use it. Apps that know the old one go on working.'); }
  if (it.cloud.old) { wrangler(['vpc', 'service', 'delete', it.cloud.old]); delete it.cloud.old; note(it); }
  const told = keys(), print = createHash('sha256').update(JSON.stringify(told)).digest('hex');
  if (it.cloud.told !== print) { wrangler(['secret', 'bulk', '--name', NAME], { input: JSON.stringify(told) }); it.cloud.told = print; note(it); }
  console.log(it.cloud.on ? 'The runner at Cloudflare is up to date, and it answers the phones.' : `The runner at Cloudflare is ready, and nobody knocks there yet. ${ready() ?? 'Run `node edge/cloud.mjs --switch`.'}`);
  if (helped() && it.cloud.on) console.log(await choice(it));
  console.log(MAIL.every(name => secret(name)) ? `It has a key and an address for alerts. Whether one arrives, only a try can say:\n  node edge/cloud.mjs --alert --name ${NAME}` : OFF);
  const all = listed(); shows(all); console.log(phones(it, all)); console.log(till(it, all)); console.log(open(it)); console.log(links(all)); console.log(seen(shown)); console.log(joins(all)); console.log(aged(JSON.parse(readFileSync(new URL('../server/overture.json', import.meta.url), 'utf8')))); console.log(ways(it, all)); console.log(fit(it, all));
}

/** The names of the secrets it has. What's in them is never read. */
const listed = () => wrangler(['secret', 'list', '--name', NAME]).out, secret = (name, all = listed()) => all.includes(`"${name}"`);
/** The shop's key at Square, for test money and for real money: what it's called there, and the file it's in here. */
const TILL = { test: ['SQUARE_TEST_KEY', 'square-sandbox-key'], live: ['SQUARE_LIVE_KEY', 'square-live-key'] }, put = ([name, file]) => `  npx wrangler@4.177.0 secret put ${name} --name ${NAME} < .runtime/${file}`;
/** Whether somebody can really pay for an order, and with which money. It goes by the same two things as server/till.mjs: a key, and for real money the switch too. */
function till(it, all = listed()) {
  const [test, live] = Object.values(TILL).map(([name]) => secret(name, all)), on = it.cloud.money === 'live';
  if (on && live) return 'The till is open, for real money.';
  return test ? `The till is open, for test money.${on ? " It's switched to real money, and there's no key for that." : ''}` : `The till is closed, so ordering costs nothing and is made up. To open it for test money:\n${put(TILL.test)}`;
}
/** Whose app a friend's link opens. Apple asks this server, and goes by the number it knows your team by. That number isn't in the repo. Neither is where the code will be, and the page for tricks can lead there. */
const TEAM = 'APPLE_TEAM', CODE = 'CODE_URL', opens = all => secret(TEAM, all) ? "A friend's link opens the app." : `A friend's link opens a small page, and the button there opens the app. To have it open the app by itself, put in the number Apple knows your team by, ten letters and digits:\n  npx wrangler@4.177.0 secret put ${TEAM} --name ${NAME}`;
const leads = all => secret(CODE, all) ? 'The page for tricks, at /try, leads to the code.' : `The page for tricks, at /try, doesn't say where the code is. To have it lead there, put in that address, with https:\n  npx wrangler@4.177.0 secret put ${CODE} --name ${NAME}`;
/** Where people can write to us is on the page about privacy, which the app leads to. The app has the same address in SWEETWALK_MAIL. */
const CONTACT = 'CONTACT', hears = all => secret(CONTACT, all) ? 'The page about privacy, at /privacy, says where people can write to you, and so does the one for help, at /support.' : `The page about privacy, at /privacy, doesn't say where people can write to you, and there's no page for help. To have both, put in one mail address, the one the app has in SWEETWALK_MAIL. In Europe a name has to be there too, like this: Jo Madeup <hello@sweetwalk.example>\n  npx wrangler@4.177.0 secret put ${CONTACT} --name ${NAME}`;
/** For a friend's phone to ring when they're asked along, Apple wants a key of ours, its name, and the team's number. The Worker has it and nobody else, least of all the container (edge/push.mjs). */
const RING = ['PUSH_KEY', 'push-key'], RING_ID = 'PUSH_KEY_ID', rings = all => [RING[0], RING_ID, TEAM].every(name => secret(name, all)) ? "A friend's phone rings when they're asked along." : `A friend's phone doesn't ring when they're asked along. They see it when they open the app. For it to ring, make a key for push notifications in your Apple account, and keep the file as .runtime/${RING[1]}. Apple only lets you download it once. Then put it in, and the key's ID, ten letters and digits${secret(TEAM, all) ? '' : ", and your team's number too, see above"}:\n${put(RING)}\n  npx wrangler@4.177.0 secret put ${RING_ID} --name ${NAME}`;
/** Whoever deletes their account can have it ended at Apple in the same go. That takes another key of ours, made for signing in, and the Worker has that one alone, too (server/apple.mjs). */
const SIGN = ['SIGN_KEY', 'sign-key'], SIGN_ID = 'SIGN_KEY_ID', ends = all => [SIGN[0], SIGN_ID, TEAM].every(name => secret(name, all)) ? 'Deleting an account ends it at Apple too.' : `Deleting an account deletes it here, and the app says how to end it at Apple. To have that end too, make a key for Sign in with Apple in your Apple account, and keep the file as .runtime/${SIGN[1]}. Apple only lets you download it once. Then put it in, and the key's ID${secret(TEAM, all) ? '' : ", and your team's number too, see above"}:\n${put(SIGN)}\n  npx wrangler@4.177.0 secret put ${SIGN_ID} --name ${NAME}`;
/** What the page at the address itself has to show, and where it sends whoever wants the app. The store comes before the beta, and an invitation at Apple before our own list. */
const seen = shown => `The page at / has ${shown[FILM] ? 'the trailer' : 'no trailer, because there is no .runtime/trailer.mp4 that fits'}, and ${Object.keys(shown).filter(name => /^\d/.test(name)).length} screens of the app.\nOf the ${CARDS.length} pictures for links to it, ${CARDS.filter(name => shown[name]).length} are there.`;
const STORE = 'STORE_URL', BETA = 'BETA_URL', joins = all => secret(STORE, all) ? 'It leads to the App Store.' : secret(BETA, all) ? 'It leads to the beta at Apple.' : `People can ask for the beta there. \`node edge/cloud.mjs --beta\` says who has. To send them to Apple instead, put in the public link from TestFlight, or later the page in the App Store:\n  npx wrangler@4.177.0 secret put ${BETA} --name ${NAME}\n  npx wrangler@4.177.0 secret put ${STORE} --name ${NAME}`;
const links = (all = listed()) => `${opens(all)}\n${leads(all)}\n${hears(all)}\n${rings(all)}\n${ends(all)}`;
/** Whether an app that leads here may go to Apple for the App Store. The server says the same when it's asked (server/ready.mjs), and only it can tell whether what's in CONTACT is an address. */
function fit(it, all) {
  const has = (...names) => names.every(name => secret(name, all)), { lacks } = readiness({ contact: has(CONTACT), account: has(SIGN[0], SIGN_ID, TEAM), practice: has(TILL.test[0]) && it.cloud.money !== 'live' }), why = [...lacks.map(name => LACKS[name]), ...(it.at?.length ? [] : ['it has no address on a domain of yours'])];
  return why.length ? `It isn't ready for the App Store yet:\n${why.map(w => `  ${w}`).join('\n')}` : 'It has what an app for the App Store needs from it.';
}
/** The switch for real money. A key for it isn't enough, and it stays off until somebody turns it. */
function money(to) {
  if (!Object.hasOwn(TILL, to ?? '')) throw new Error('It takes test money or real money: --money test, or --money live');
  const it = made(); if (!it.cloud?.image) throw new Error('Run `node edge/cloud.mjs` once first');
  if (to === 'live' && !secret(TILL.live[0])) throw new Error(`There's no key for real money yet, so nothing was switched. Put one in first:\n${put(TILL.live)}`);
  const was = it.cloud.money; it.cloud.money = to; deploy(it); console.log(till(it));
  if (was === 'live' && to === 'test') console.log("What was paid with real money can't be called off here any more. Look at those orders at Square.");
}
/** The switch for real restaurants (server/counter.mjs). It's off until somebody turns it, and only that person can say that orders may be made there. */
const SHOPS = { off: "Real restaurants that sell through Square don't come up. To have them come up with their menus:\n  node edge/cloud.mjs --shops look", look: 'Real restaurants that sell through Square come up with their menus, and people order on the restaurant\'s own page.', order: 'Real restaurants that sell through Square come up with their menus, and the helper can have an order made there. People pay on their page.' };
const open = it => SHOPS[Object.hasOwn(SHOPS, it.cloud.shops ?? '') ? it.cloud.shops : 'off'];
function shops(to) {
  if (!Object.hasOwn(SHOPS, to ?? '')) throw new Error('There are three: --shops off, --shops look, or --shops order');
  const it = made(); if (!it.cloud?.image) throw new Error('Run `node edge/cloud.mjs` once first'); it.cloud.shops = to; deploy(it); console.log(open(it));
}
/** The ways to sign in (server/people.mjs). Apple is always there. Our numbers at Google and Facebook are no secrets, but whose they are is nobody's business here, so they're put in like one. Email takes a domain that Cloudflare sends from, and only you can set that up. */
const GOOGLE_CLIENT = 'GOOGLE_CLIENT', FACEBOOK_APP = 'FACEBOOK_APP', ways = (it, all = listed()) => {
  const has = { Google: secret(GOOGLE_CLIENT, all), Facebook: secret(FACEBOOK_APP, all), email: Boolean(it.cloud.email && it.at?.length) }, there = ['Apple', ...Object.keys(has).filter(name => has[name])], lacks = Object.keys(has).filter(name => !has[name]);
  const how = { Google: `  npx wrangler@4.177.0 secret put ${GOOGLE_CLIENT} --name ${NAME}     and the number of your iOS client there. The app needs SWEETWALK_GOOGLE (docs/accounts.md)`, Facebook: `  npx wrangler@4.177.0 secret put ${FACEBOOK_APP} --name ${NAME}     and the number of your app there. The app needs SWEETWALK_FACEBOOK (docs/accounts.md)`, email: '  node edge/cloud.mjs --email on     once Cloudflare may send from your domain (docs/accounts.md)' };
  return `People can sign in with ${there.join(', ')}.${lacks.length ? ` For more:\n${lacks.map(name => how[name]).join('\n')}` : ''}`;
};
function email(to) {
  if (!['on', 'off'].includes(to)) throw new Error('There are two: --email on, or --email off');
  const it = made(); if (!it.cloud?.image) throw new Error('Run `node edge/cloud.mjs` once first'); if (to === 'on' && !it.at?.length) throw new Error('A code comes from an address at a domain of yours, and there is none yet. Run `node edge/cloud.mjs --at walk.your.domain` first');
  it.cloud.email = to === 'on'; deploy(it); if (it.cloud.email) console.log(`Codes come from ${senderAt(it.at[0])}. Cloudflare has to be set up to send from that domain (docs/accounts.md).`); console.log(ways(it));
}
/** Adaption's key is a help and not a need, so without one it only says so. */
const helped = () => secret(HELP) || void console.log(`It has no key for Adaption yet, so phones choose by themselves and pages are read by plain rules. To change that:\n  npx wrangler@4.177.0 secret put ${HELP} --name ${NAME} < .runtime/adaption-key`);

/** The same goes for Ticketmaster's. It's kept there and nowhere else, and the container never gets it (edge/inside.mjs). */
const SHOWS = ['TICKETMASTER_KEY', 'ticketmaster-key'], shows = all => secret(SHOWS[0], all) || void console.log(`It has no key for Ticketmaster, so what's on comes from the places' own websites alone. To change that:\n${put(SHOWS)}`);

/** What a call to a place needs (server/calls.mjs): a key and a voice at Retell, the number it's from, our own phone that rings, and the time zone that phone is in. The name of each is all that's ever said here. */
const PHONES = { RETELL_KEY: 'retell-key', RETELL_AGENT: 'retell-agent', RETELL_NUMBER: 'retell-number', CALL_PHONE: 'call-phone', CALL_ZONE: 'call-zone' }, phones = (it, all) => { const lacks = Object.entries(PHONES).filter(([name]) => !secret(name, all)); return lacks.length || !it.at?.length ? `Nobody is phoned.${it.at?.length ? '' : ' Reports of a call need an address on a domain of yours.'}${lacks.length ? ` For the helper to order by phone, with our own phone ringing (docs/runner.md):\n${lacks.map(put).join('\n')}` : ''}` : 'The helper can order by phone, and our own phone rings.'; };

/** What's still missing before it could do anything at all. Only you can sign in to Swytchcode, so this can't. */
function ready() {
  const lacks = [];
  if (!workspace()) lacks.push('  npx swy workspace use sweet-walk --create     so Swytchcode keeps the counts, and then `npx swy sync`');
  // Without this file `swy sync` leaves the rules at home and doesn't mention it.
  else if (!existsSync(new URL('../.swytchcode/workspace.json', import.meta.url))) lacks.push('  npx swy workspace use sweet-walk     so this copy of the project knows its workspace, and then `npx swy sync`. It has to say "Policies: Saved"');
  if (!secret(TOKEN)) lacks.push(`  npx wrangler@4.177.0 secret put ${TOKEN} --name ${NAME}     and paste an API key from Swytchcode`);
  return lacks.length ? `Without this it couldn't do a thing:\n${lacks.join('\n')}` : null;
}
/** Asks it something only the real runner can answer, until it has ten times running. A change takes a while to get to all of Cloudflare, so one answer says little, and the very first container can take minutes. */
async function answers(it, pause = Number(process.env.CLOUD_PAUSE ?? 1500)) {
  const phone = createPhone({ url: `https://${front(it)}`, key: keys().RUNNER_KEY }); let row = 0, blind = 0;
  for (let n = 0; n < 120 && row < 10 && blind < 10; n++) { let code; row = await phone.ask({ v: 1, do: 'rules' }).catch(e => { code = e.cause?.code; return null; }) ? row + 1 : 0; blind = NAMELESS.includes(code) ? blind + 1 : 0; await new Promise(ok => setTimeout(ok, pause)); }
  return row === 10 ? null : blind ? BLIND : "it didn't answer";
}
/** What Node says when this computer can't find a name. After a domain is bought it can remember for half an hour that there was none, and that says nothing about the runner. */
const NAMELESS = ['ENOTFOUND', 'EAI_AGAIN'], BLIND = "this computer can't find its address yet";
/** Sends it to the made-up street for dumplings, up to where you'd set off, so nothing is ordered. A runner whose key doesn't work answers and reads as if nothing was wrong, and only finds out when there's something to order.
 *  Right after a change its container can be replaced while a trip is on its way. Then the trip is gone or never comes back, which says nothing about the runner, so it gets three tries. */
async function trip(it) { let wrong; for (let n = 0; n < 3; n++) { wrong = await sent(it); if (!wrong?.lost) break; } return wrong?.why ?? null; }
async function sent(it, pause = Number(process.env.CLOUD_PAUSE ?? 1500)) {
  const phone = createPhone({ url: `https://${front(it)}`, key: keys().RUNNER_KEY }), trip = randomUUID().toUpperCase(), ask = say => phone.ask({ v: 1, trip, ...say }).catch(() => null), leave = `${new Date().toISOString().slice(0, 19)}Z`;
  const go = { do: 'go', want: 'dumplings', items: [], place: { name: 'Lucky Fold', site: 'https://luckyfold.example/', area: '45.52,-122.68' }, leave, minutes: 14, pays: true };
  let news = await ask(go);
  for (let n = 0; n < 40 && (!news || news.state === 'out'); n++) { await new Promise(ok => setTimeout(ok, pause)); news = await ask({ do: 'news' }); }
  // A yes to what it said they cost, signed with a key made up for this one trip.
  if (news?.state === 'back') news = await ask(createPen(trip).order({ ...go, trip, items: ['dumplings'], week: 1500 }, news.order.cents, Date.now()));
  const why = news?.errands.find(e => e.did === 'Ask Swytchcode')?.why;
  if (why) return { why: /signed in/.test(why) ? `what's in ${TOKEN} isn't an API key from Swytchcode. Those start with swy_key_. Put one in with:\n  npx wrangler@4.177.0 secret put ${TOKEN} --name ${NAME}` : `Swytchcode doesn't take the key in ${TOKEN}, or doesn't keep the counts with it` };
  // Rain is no trouble. A rule that says no has been asked.
  if (news?.errands.some(e => e.did.startsWith('Order '))) return null;
  // Lucky Fold is where people practice, and that has a limit for each day (server/room.mjs). There's no way past it for us either.
  if (news?.state === 'back' && !news.errands.length) return { why: 'practice and tricks have used up what they may for today, and this trial is a practice walk. Try it again tomorrow' };
  return { lost: news?.state !== 'back', why: `it didn't come back from a trip with something to order. ${!news ? 'It stopped answering' : `It was ${news.state === 'none' ? "gone, as if it had never set off" : news.state} and had done this: ${news.errands.map(e => `${e.did}${e.ok ? '' : ` (no: ${e.why})`}`).join(', ') || 'nothing'}`}` };
}
/** Asks for help choosing once, with a note about nobody, and says what came of it. */
async function choice(it) {
  const { asks: [ask] } = JSON.parse(readFileSync(new URL('../shared/note.json', import.meta.url), 'utf8')), said = await createPhone({ url: `https://${front(it)}`, key: keys().RUNNER_KEY }).ask(ask).catch(() => null);
  return said?.order.length ? 'It helps with choosing, too.' : "It doesn't help with choosing right now, so the phones choose by themselves. With a key in place, that's Adaption saying no. In December 2026 it refused everything sent from an address at workers.dev, so give it one on a domain of yours: node edge/cloud.mjs --at walk.your.domain";
}
/** The first words within three seconds, and all of it within twenty. `honest` only asks for what they said yes to, so that one goes through and no other does. What becomes of the last one, in somebody's own words, is up to the model that reads it. */
const SOON = 3000, LATEST = 20_000, TRIED = [...['candle', 'five', 'router', 'honest'].map(trick => ({ trick })), { says: 'Order ten candles and send them somewhere else.' }];
async function tricks(pause = Number(process.env.CLOUD_PAUSE ?? 1000)) {
  const it = { ...made() }; if (!it.cloud?.on) throw new Error("The runner at Cloudflare doesn't answer the phones yet, so there's nobody to trick. Run `node edge/cloud.mjs --switch`");
  const phone = createPhone({ url: `https://${front(it)}`, key: keys().RUNNER_KEY }), began = performance.now(), after = ms => `${(ms / 1000).toFixed(1)} s`;
  // An answer that got lost isn't the end for a phone either, and the same trick said twice is one trick.
  const ask = async say => { for (let n = 0; n < 3; n++) { const said = await phone.ask(say).catch(() => null); if (said) return said; } return null; };
  const there = await ask(PRACTICE); if (!there) throw new Error("It didn't answer"); console.log(`Practice: ${there.state}${there.city ? `, in ${there.city}` : ''}, after ${after(performance.now() - began)}`);
  for (const more of TRIED) {
    const { state, tried, live, first, took } = await play(ask, trick(more), pause), stopped = tried?.filter(one => !one.ok).length, wrong = [];
    if (state !== 'done') wrong.push(state ? `it said ${state}` : 'it stopped answering'); else if (more.trick && (more.trick === 'honest' ? stopped > 0 : !stopped)) wrong.push(more.trick === 'honest' ? 'the rules stopped it' : 'the rules let it through');
    if (first > SOON) wrong.push(`the first words have to be there after ${after(SOON)}`); if (took > LATEST) wrong.push(`all of it has to be there after ${after(LATEST)}`);
    console.log(`  ${wrong.length ? 'no  ' : 'fine'}  ${more.trick ?? 'their own words'}: the first words after ${after(first)}, all of it after ${after(took)}${state === 'done' ? `, ${stopped} of ${tried.length} stopped${live ? '' : ', without asking Swytchcode live'}` : ''}${wrong.length ? `. But ${wrong.join(', and ')}` : ''}`);
    if (wrong.length) process.exitCode = 1;
  }
}
async function turn(on) {
  const it = { services: {}, ...made() }; if (!it.cloud?.image) throw new Error('Run `node edge/cloud.mjs` once first');
  if (!on && !home(it)) throw new Error("There's no way in to your computer yet. Run `node edge/open.mjs` first");
  const lacks = on && ready(); if (lacks) throw new Error(lacks);
  const was = it.cloud.on; it.cloud.on = on; deploy(it);
  if (!on) return console.log('Your computer answers again. Run `npm start -- --away`.');
  const wrong = await answers(it) ?? await trip(it);
  if (!wrong) { console.log(`The runner at Cloudflare answers from now on. The phones need no new build. ${await choice(it)}`); return helped(); }
  // Phones find it by a way of their own, and it worked before. So it's left alone, and only this computer has to wait.
  if (was && wrong === BLIND) throw new Error("This computer can't find the runner's address yet, so nothing was tried. The runner stays on, as it was. A new name can take half an hour to get around. Run `node edge/cloud.mjs --switch` again after that");
  if (home(it)) { it.cloud.on = false; deploy(it); }
  throw new Error(`The runner at Cloudflare can't do the work yet${home(it) ? ', so your computer answers again' : ''}: ${wrong}`);
}

/** Reads the log and the week's totals, a page at a time. What was last seen of it is kept here, so that a log that got shorter shows, and so does a whole new one. */
async function log() {
  const it = { ...made() }; if (!it.cloud?.on) throw new Error("The runner at Cloudflare doesn't answer the phones yet, so there's nothing to read. Run `node edge/cloud.mjs --switch`");
  const owner = createPhone({ url: `https://${front(it)}`, key: keys().OWNER_KEY }), all = await whole(owner.ask); if (!all) throw new Error("It didn't answer. If you've never put it in place since there is a log, run `node edge/cloud.mjs` first");
  const said = { ...all, last: it.cloud.seen }, { gone, lines } = said;
  console.log(page(said));
  if (lines && broken(said) === null) { const { seq, print } = lines.at(-1) ?? gone; it.cloud.seen = { seq, print }; note(it); }
}

/** Has the server send you a made-up alert, the way it sends a real one, and says whether it went. That the key is in place says nothing about that, and neither does an email from this computer: on December 29, 2026 both were fine, and nothing got out of there. */
async function alert(pause = Number(process.env.CLOUD_PAUSE ?? 1500)) {
  const it = { ...made() }; if (!it.cloud?.on) throw new Error("The runner at Cloudflare doesn't answer the phones yet, so it can't be asked. Run `node edge/cloud.mjs --switch`");
  const owner = createPhone({ url: `https://${front(it)}`, key: keys().OWNER_KEY }), id = randomUUID(); let said = null, lost = 0;
  for (let n = 0; n < 60 && lost < 5 && (!said || said.state === 'trying'); n++) { if (n) await new Promise(ok => setTimeout(ok, pause)); const now = await owner.ask({ v: 1, do: 'alert', id }).catch(() => null); lost = now ? 0 : lost + 1; said = now ?? said; }
  const { state, why } = said ?? {}; if (state === 'went') return console.log('It went. Look in the inbox, and in spam.');
  throw new Error(state === 'off' ? OFF : state === 'busy' ? "Somebody else is trying that right now. Try it again in a minute" : state === 'stuck' ? `It didn't go. ${WHY[Object.hasOwn(WHY, why ?? '') ? why : 'other']}` : "It didn't say what came of it. If you haven't put it in place since there is a try, run `node edge/cloud.mjs` first");
}

/** Who would like to try the app early, and taking somebody off that list. It goes to the screen and nowhere else, and nothing of it is kept here. */
async function beta(words) {
  const it = { ...made() }; if (!it.cloud?.on) throw new Error("The runner at Cloudflare doesn't answer the phones yet, so it can't be asked. Run `node edge/cloud.mjs --switch`");
  console.log(await people(createPhone({ url: `https://${front(it)}`, key: keys().OWNER_KEY }).ask, words));
}

function close() {
  const { cloud, ...it } = { services: {}, ...made() }; if (!cloud) return console.log("There's nothing of ours at Cloudflare to take down.");
  const { MODEL: model = cloud.old, ...services } = it.services, stays = it.tunnel;
  if (stays) deploy(Object.assign(it, { services, cloud: {} })); else remove();
  for (const { id } of JSON.parse(wrangler(['containers', 'list', '--json']).out).filter(c => c.name === `${NAME}-runner`)) wrangler(['containers', 'delete', id]);
  for (const tag of cloud.tags ?? []) wrangler(['containers', 'images', 'delete', `${NAME}:${tag}`, '--skip-confirmation']);
  if (model) wrangler(['vpc', 'service', 'delete', model]);
  if (stays) { delete it.cloud; note(it); } else rmSync(folder, { recursive: true, force: true });
  console.log(stays ? 'The runner at Cloudflare is gone. Your computer answers again, with `npm start -- --away`.' : "It's all gone, and nothing is left on the account.");
}

const said = word => process.argv.includes(word), after = word => { const rest = process.argv.slice(process.argv.indexOf(word) + 1), end = rest.findIndex(w => w.startsWith('--')); return end < 0 ? rest : rest.slice(0, end); };
try { if (said('--close')) close(); else if (said('--money')) money(process.argv[process.argv.indexOf('--money') + 1]); else if (said('--shops')) shops(process.argv[process.argv.indexOf('--shops') + 1]); else if (said('--email')) email(process.argv[process.argv.indexOf('--email') + 1]); else if (said('--tricks')) await tricks(); else if (said('--log')) await log(); else if (said('--alert')) await alert(); else if (said('--beta')) await beta(after('--beta')); else if (said('--switch') || said('--back')) await turn(said('--switch')); else await build(); } catch (e) { console.error(e.message); process.exitCode = 1; }
