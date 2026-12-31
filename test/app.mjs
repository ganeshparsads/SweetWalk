// The app's own tests, in an iPhone simulator on this Mac. Needs Xcode 27 with iOS 27's simulator, and no Swytchcode account.
// They have a simulator of their own, "Sweet Walk tests". It's made the first time, off again at the end, and no other one is touched.
// Two of the tests are whole trips with the real runner, which gets started here: the app talks to it, Swytchcode's tester judges, and the shop writes down what was ordered.
//   npm run test:app -- BoardsTests       only that suite, and several names work too
//   npm run test:app -- 'BoardsTests/aCardHasFewWords()'        only that test
//   npm run test:app                      all of them. With every journey on three sizes that takes hours
//   npm run test:app -- JourneyTests      what people do with the app, step by step, on three sizes
//   npm run test:app -- onTheSmallestPhone laidOutForLargeText  the same, on those sizes only
//   TEST_RUNNER_JOURNEYS=cards,wishing npm run test:app -- onAPhone    only those journeys
//   TEST_RUNNER_PART=5/8,6/8 npm run test:app -- onAPhone              only these parts of them, after something came in between
//   npm run test:app -- --real            the two whole trips again, through your Swytchcode account. About a dozen of the month's calls
//   TEST_RUNNER_SWEETWALK_LIVE=1 npm run test:app -- LiveTests    asks the real map, sightings and encyclopedia, and shows what they say
//   APP_TESTS_ON='Sweet Walk tests,Sweet Walk tests 2' npm run test:app    shares them out over two simulators, on a Mac with memory for that
import { spawn, spawnSync } from 'node:child_process';
import { existsSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { newKey } from '../answers/server.mjs';
import { start } from '../dev.mjs';
import { hostilePages } from '../server/attacks.mjs';
import { dataOf } from '../server/data.mjs';
import { ownHours, stretches } from '../server/hours.mjs';
import { createStreet } from '../server/street.mjs';
import { walk } from '../server/visible.mjs';
import { obedient } from './obedient.mjs';
import { SAMPLES } from './samples.mjs';
import { no } from './world.mjs';

export const sh = (cwd, command, ...args) => run(cwd, {}, command, args);
/** How the tests ended, in their own words. */
const ENDED = /Test run with \d+ tests?.* (passed|failed) after/, STARTED = /Test run started/;
/** How long the app may take in a simulator until its tests begin. It's ten seconds on a Mac with nothing else to do. */
const BEGINS = 180_000;
/**
 * Runs a program and hears all of it out, unless `hurry` is set. That's only for one Xcode run, which reports once: the kit's tests report
 * once for each half, and stopping after the first would hide what the second has to say.
 * After a test fails, Xcode asks Spotlight where the app's symbols are, and waits for as long as Spotlight takes. On a Mac where that's
 * stuck, it never ends. By then the tests have said everything, so the program gets fifteen seconds more and is stopped.
 * `each` hears every line as soon as it's there, for whoever has to do something meanwhile. `signal` stops it.
 */
export const run = (cwd, env, command, args, hurry = false, each = null, signal = undefined) => new Promise(done => {
  let text = '', stop, said = 0;
  const p = spawn(command, args, { cwd, signal, env: { ...process.env, SWYTCHCODE_NO_TELEMETRY: '1', ...env } });
  const hear = d => { text += d; for (let end; each && (end = text.indexOf('\n', said)) >= 0; said = end + 1) each(text.slice(said, end)); if (hurry && !stop && ENDED.test(text)) stop = setTimeout(() => p.kill(), 15_000); };
  p.stdout.on('data', hear); p.stderr.on('data', hear);
  p.on('error', e => done({ code: -1, text: String(e) }));
  p.on('close', code => { clearTimeout(stop); done({ code: code ?? (hurry && text.match(ENDED)?.[1] === 'passed' ? 0 : 1), text }); });
});

/** What `TogetherTests` say yes to on each day, and so all that may ever stand in the shop's own book. */
export const ASKED = { PLAIN: ['dumplings', 'a table for 2, given back'], HOSTILE: ['dumplings'] };
export const book = ({ orders, bookings }) => [...orders.map(o => o.items.join(', ') + (o.cancelled ? ', cancelled' : '')), ...bookings.map(b => `${b.what} for ${b.party}` + (b.cancelled ? ', given back' : ''))];

/**
 * Noon on the next day that Lucky Fold is open from eleven to nine, today if it can be. Its own website says so, read the way the server reads any place's.
 * Since the app asks a place before anybody leaves for it, nobody gets out of the door on a Monday, on a holiday or before eleven, and there'd be no walk for `TogetherTests` to go on.
 */
export function openDay(from = Date.now()) {
  for (let ahead = 0; ahead < 14; ahead++) {
    const noon = new Date(from); noon.setDate(noon.getDate() + ahead); noon.setHours(12, 0, 0, 0);
    const day = [noon.getFullYear(), noon.getMonth() + 1, noon.getDate()].map(n => String(n).padStart(2, '0')).join('-'), shop = 'luckyfold.example', url = `https://${shop}/`;
    const page = walk(createStreet({ now: () => +noon }).visit(shop, '/').body, { url, own: [shop], cells: true }), hours = ownHours([{ ...page, things: dataOf(page) }], day, { name: 'Lucky Fold' });
    if (stretches(hours, day, 1)?.join() === `${day}T11:00,${day}T21:00`) return +noon;
  }
  throw new Error('Lucky Fold has no ordinary day in the next two weeks');
}

/** An ordinary day, and one where somebody got into Lucky Fold's website and the model does whatever it says. It's noon at both, and the app's tests hear on which day, so there's one clock for all of them. */
async function streets(real, body) {
  const noon = openDay(), days = {};
  for (const [name, model] of [['PLAIN', no], ['HOSTILE', obedient()]]) {
    const runnerKey = newKey(), s = await start({ offline: !real, apart: real, now: () => noon, weather: async () => SAMPLES.clear, key: newKey(), runnerKey, model, ports: [0, 0, 0] });
    days[name] = { ...s, address: `127.0.0.1:${s.door.address().port}|${runnerKey}|${noon / 1000}` };
  }
  days.HOSTILE.street.swap(hostilePages(days.HOSTILE.street));
  // Xcode takes the first part off these names and gives the rest to the tests.
  try { return await body(days, Object.fromEntries(Object.entries(days).map(([name, d]) => [`TEST_RUNNER_SWEETWALK_${name}`, d.address]))); }
  finally { for (const d of Object.values(days)) d.close(); }
}

const JOURNEYS = 'JourneyTests';
/** One size takes about half an hour. Nobody can wait for that, and an app that runs so long takes what the rest of the Mac needs. So each run of it takes one part of the journeys, a few minutes long. */
const PARTS = 8;
/** This one photographs the board and counts what's painted on it, which holds up everything else in the same app. So it gets a run of its own. */
const PICTURES = ['MotionTests'];
/** One for each size of device, from the tests themselves, so none can be forgotten here. */
const sizes = root => [...readFileSync(join(root, 'ios/SweetWalkTests/JourneyTests.swift'), 'utf8').matchAll(/func (\w+)\(_ journey: Journey\) async throws \{ try await go/g)].map(m => m[1]);
/** What's asked for, shared out: the suites that go first, and then the journeys, each with what it's told. Without a name it's everything. */
export function shares(asked, all, named = process.env.TEST_RUNNER_JOURNEYS, only = process.env.TEST_RUNNER_PART) {
  // Under its whole name a size is shared out just the same.
  const suites = asked.map(s => all.find(size => s === `${JOURNEYS}/${size}(_:)`) ?? s), isAll = !suites.length, which = isAll || suites.includes(JOURNEYS) ? all : all.filter(s => suites.includes(s)), first = suites.filter(s => s !== JOURNEYS && !all.includes(s));
  const parts = named ? [{}] : (only ? only.split(',') : Array.from({ length: PARTS }, (_, n) => `${n}/${PARTS}`)).map(part => ({ TEST_RUNNER_PART: part }));
  // What else is in there, like the receipt that has a map before it's up. It's none of the sizes.
  const rest = isAll || suites.includes(JOURNEYS) ? [[[`-only-testing:SweetWalkTests/${JOURNEYS}`, ...all.map(s => `-skip-testing:SweetWalkTests/${JOURNEYS}/${s}(_:)`)], {}]] : [];
  return { first: isAll ? [JOURNEYS, ...PICTURES].map(s => `-skip-testing:SweetWalkTests/${s}`) : first.map(s => `-only-testing:SweetWalkTests/${s}`), beside: [...rest, ...which.flatMap(s => parts.map(told => [[`-only-testing:SweetWalkTests/${JOURNEYS}/${s}(_:)`], told]))] };
}

/** Every suite there is and what's in it, from the tests themselves. */
export const suitesIn = root => { const folder = join(root, 'ios/SweetWalkTests'); return Object.fromEntries(readdirSync(folder).filter(f => f.endsWith('.swift')).flatMap(f => readFileSync(join(folder, f), 'utf8').split(/^(?=[^\n/]*\bstruct \w+Tests\b)/m).slice(1).map(text => [text.match(/struct (\w+)/)[1], [...text.matchAll(/@Test.* func (\w+)\(/g)].map(m => m[1])]))); };
/** How long each test took, in Xcode's own words. */
export const took = text => Object.fromEntries([...text.matchAll(/Test (\w+\([\w:]*\))(?: with \d+ test cases?)? (?:passed|failed) after ([\d.]+) seconds/g)].map(m => [m[1], Number(m[2])]));
/** A test that takes this many seconds has a run to itself, and shorter ones go together until they take about as long. */
const LONG = 60;
/** In one simulator all of them go at once, and only what watches the board move has the app to itself. */
export const alone = (which, isAll) => { const only = PICTURES.map(s => `-only-testing:SweetWalkTests/${s}`); return [which.filter(w => !only.includes(w)), only.filter(w => isAll || which.includes(w))].filter(r => r.length); };
/** The same suites shared out for several simulators, longest first, by what each took the last time. A test that nobody knows of yet stays with its suite, so nothing is left out. */
export function apart(asked, suites, last) {
  const only = s => `-only-testing:SweetWalkTests/${s}`, known = s => (suites[s] ?? []).flatMap(name => Object.keys(last).filter(t => t.startsWith(`${name}(`))), sum = tests => tests.reduce((all, t) => all + last[t], 0), runs = [], small = [];
  for (const s of asked) {
    const mine = known(s), long = mine.filter(t => last[t] >= LONG), rest = { which: [only(s), ...long.map(t => `-skip-testing:SweetWalkTests/${s}/${t}`)], secs: mine.length ? sum(mine) - sum(long) : last[s.split('/').pop()] ?? 20 };
    runs.push(...long.map(t => ({ which: [only(`${s}/${t}`)], secs: last[t] }))); (rest.secs >= LONG || PICTURES.includes(s) ? runs : small).push(rest);
  }
  let bag; for (const one of small.sort((a, b) => b.secs - a.secs)) { if (!bag || bag.secs + one.secs > LONG * 1.5) runs.push(bag = { which: [], secs: 0 }); bag.which.push(...one.which); bag.secs += one.secs; }
  return runs.sort((a, b) => b.secs - a.secs).map(r => r.which);
}

/**
 * Before an app may touch another disk, macOS asks whoever is at the screen, and asks again after every build. Until somebody answers, whatever else
 * uses that disk can stand still, simulators too. So the app, the code it's made from and its pictures stay on the disk you live on.
 */
export const atHome = folder => {
  let there = resolve(folder); while (!existsSync(there)) there = dirname(there);
  if (statSync(there).dev !== statSync(homedir()).dev) throw new Error(`${folder} is on another disk, and macOS would ask before the app may use it. Pick a folder on the same disk as your home`);
  return folder;
};

/**
 * The simulators these run in. They're ours alone, so nobody else's is ever changed. One that isn't there is made, from the kind of iPhone the tests are written for, and it stays for the next time.
 * APP_TESTS_ON says other names, with a comma between them, and the tests are shared out over those. All but the first are only borrowed: once there's a file where APP_TESTS_WANTED says, they finish what they're at and are off.
 */
const OURS = 'Sweet Walk tests', KIND = /^iPhone \d+ Pro$/;
/** Those that were off are off again at the end, however it ends. */
const woken = new Set(), off = udid => { if (woken.delete(udid)) spawnSync('xcrun', ['simctl', 'shutdown', udid]); }, stopped = () => process.exit(130);
async function wake({ udid, isOn }) {
  if (!isOn) { if (!woken.size) { process.once('exit', () => [...woken].forEach(off)); for (const signal of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.once(signal, stopped); } woken.add(udid); await simctl('bootstatus', udid, '-b'); }
  return udid;
}
const simctl = async (...args) => { const { code, text } = await sh(tmpdir(), 'xcrun', 'simctl', ...args); if (code) throw new Error(`xcrun simctl ${args[0]}: ${text.trim().split('\n').at(-1)}`); return text; };
export async function phones(names = (process.env.APP_TESTS_ON || OURS).split(','), tool = simctl) {
  let all; try { all = JSON.parse(await tool('list', '-j')); } catch (e) { throw new Error(`This needs a Mac with Xcode 27 and its iPhone simulator. ${e.message}`); }
  const runtime = all.runtimes.filter(r => r.platform === 'iOS' && r.isAvailable && parseInt(r.version) >= 27).sort((a, b) => parseFloat(b.version) - parseFloat(a.version))[0];
  if (!runtime) throw new Error('There is no simulator with iOS 27 here. In Xcode, Settings, Components has it, and so does xcodebuild -downloadPlatform iOS');
  const kind = runtime.supportedDeviceTypes.filter(d => KIND.test(d.name)).sort((a, b) => parseInt(b.name.slice(7)) - parseInt(a.name.slice(7)))[0], there = Object.values(all.devices).flat().filter(d => d.isAvailable), found = [];
  for (const name of names) {
    const own = there.find(d => d.name === name); if (!own && !kind) throw new Error(`There is no iPhone Pro to make a simulator from, and none called "${name}"`);
    found.push({ udid: own?.udid ?? (await tool('create', name, kind.identifier, runtime.identifier)).trim(), isOn: own?.state === 'Booted' });
  }
  return found;
}
/** None of the addresses and keys in ios/Local.xcconfig are in the app that's tested, so nothing it does gets to anybody. */
const NOBODY = ['HOME', 'KEY', 'RUNNER', 'RUNNER_KEY', 'SHARED', 'FRIENDS', 'RIGHTS', 'MAIL', 'FINAL', 'COMMIT'].map(name => `SWEETWALK_${name}=`);
/** What Xcode made for the tests, less those by touch, and with a quiet board in the app that they run inside of: a made-up day, no phone and no net. */
async function recipe(products) {
  const made = readdirSync(products).filter(f => /^SweetWalk_.*\.xctestrun$/.test(f)).map(f => join(products, f)).sort((a, b) => statSync(b).mtimeMs - statSync(a).mtimeMs)[0], { text } = await sh(products, 'plutil', '-convert', 'json', '-o', '-', made), it = JSON.parse(text), own = join(products, 'tests.xctestrun');
  // Xcode gives what a scheme says for the start as one string each, as somebody would type it.
  delete it.SweetWalkUITests; it.SweetWalkTests.CommandLineArguments = [...it.SweetWalkTests.CommandLineArguments.flatMap(a => a.replaceAll("'", '').split(' ')), '-staged', 'bare'];
  writeFileSync(own, JSON.stringify(it)); const done = await sh(products, 'plutil', '-convert', 'xml1', own); if (done.code) throw new Error(done.text); return own;
}

/** Builds the app in `root` and runs its tests in an iPhone simulator, or only some suites. `keep` is where the build is kept for the next time. `tell` hears of each part of a size once it's done, and all it said, so when something stops the rest nobody has to begin again. */
export async function app(root, suites = [], keep = process.env.APP_TESTS_DIR || join(root, '.build/app-tests'), real = false, tell = () => {}) {
  for (const folder of [root, keep, process.env.TEST_RUNNER_SHOTS]) if (folder) atHome(folder);
  const on = []; try { for (const phone of await phones()) on.push(await wake(phone)); } catch (e) { return { code: 1, text: `error: ${e.message}` }; }
  const here = join(root, 'ios'), built = await run(here, {}, 'xcodebuild', ['build-for-testing', '-project', 'SweetWalk.xcodeproj', '-scheme', 'SweetWalk', '-destination', 'generic/platform=iOS Simulator', '-derivedDataPath', keep, '-only-testing:SweetWalkTests', 'ARCHS=arm64', 'COMPILER_INDEX_STORE_ENABLE=NO', ...NOBODY]);
  if (built.code) return built;
  const tests = await recipe(join(keep, 'Build/Products')), times = join(keep, 'times.json'), last = () => { try { return JSON.parse(readFileSync(times, 'utf8')); } catch { return {}; } };
  return streets(real, async (days, env) => {
    const go = async (udid, which, n, told = {}) => {
      const book = join(keep, `run-${n}.xcresult`), args = ['test-without-building', '-xctestrun', tests, '-destination', `platform=iOS Simulator,id=${udid}`, '-parallel-testing-enabled', 'NO', '-collect-test-diagnostics', 'never', '-resultBundlePath', book, ...which]; let done;
      // On a busy Mac a simulator can take the app and never start it, and Xcode waits seven minutes for that. Nothing has been tested by then, so the simulator is started anew and gets one more try.
      for (const again of [false, true]) {
        rmSync(book, { recursive: true, force: true }); if (again) { await simctl('shutdown', udid).catch(() => {}); await simctl('bootstatus', udid, '-b'); }
        const patience = new AbortController(), timer = setTimeout(() => patience.abort(), BEGINS); let began = false;
        done = await run(here, { ...env, ...told }, 'xcodebuild', args, true, line => { if (!began && STARTED.test(line)) { began = true; clearTimeout(timer); } }, patience.signal); clearTimeout(timer); if (began) break;
      }
      if (!STARTED.test(done.text)) done.text += '\nerror: The simulator never began these tests, and starting it anew didn\'t help';
      // Nothing found to run also ends well, as far as Xcode is concerned.
      return { ...done, code: done.code || (/Test run with [1-9]\d* tests?.* passed/.test(done.text) ? 0 : 1) };
    };
    // In one simulator it's all in one go, and only the tests that watch the board move have the app to themselves. With another one each takes the next run that's left, the longest first.
    const { first, beside } = shares(suites, sizes(root)), done = [], known = suitesIn(root), isAll = !suites.length, name = which => which.replace(/^.*?SweetWalkTests\//, '');
    const runs = on.length > 1 ? apart(isAll ? Object.keys(known).filter(s => s !== JOURNEYS) : first.map(name), known, last()) : alone(first, isAll), left = [...runs.map(r => [r, {}]), ...beside].map((one, n) => [...one, n]), several = left.length > 1;
    await Promise.all(on.map(async (udid, i) => {
      for (let next; !(i && process.env.APP_TESTS_WANTED && existsSync(process.env.APP_TESTS_WANTED)) && (next = left.shift());) {
        const [which, told, n] = next, one = await go(udid, which, n, told); done.push(one); writeFileSync(times, JSON.stringify({ ...last(), ...took(one.text) }));
        if (several) tell(`${one.code ? '✘' : '✔'} ${which.filter(w => w.startsWith('-only')).map(name).join(', ') || 'The suites'} ${told.TEST_RUNNER_PART ?? ''}`.trim(), one.text);
      }
      if (i) off(udid);
    }));
    // The app says what it was told. The shop's own book says what happened.
    const books = Object.entries(days).map(([name, d]) => [name, book(d)]);
    return { code: done.find(d => d.code)?.code ?? 0, text: done.map(d => d.text).join('\n'), books, wrong: (!suites.length || suites.includes('TogetherTests')) && books.some(([name, had]) => had.join() !== ASKED[name].join()) };
  });
}

// `node --test` without a name starts every file in this folder. This one takes long and needs the whole Mac, so it has to be asked for.
if (process.argv[1] === fileURLToPath(import.meta.url) && !(process.env.NODE_TEST_CONTEXT && process.argv.length < 3)) {
  const said = new Set(), matters = text => text.split('\n').filter(l => /^LIVE |^(✔|✘) (Suite|Test run)|recorded an issue|^\s*↳ (?!Testing Library|Target Platform)|\.swift:\d+:\d+: (error|warning)|^Restarting after|xcodebuild: error|^Error/.test(l));
  // Each line once. What went wrong in a part is worth knowing right away.
  const say = lines => { for (const l of lines) if (!said.has(l)) { said.add(l); console.log(l); } };
  const { code, text, books, wrong } = await (real => app(fileURLToPath(new URL('../', import.meta.url)), real ? ['TogetherTests'] : process.argv.slice(2), undefined, real, (line, all) => { console.log(line); if (line.startsWith('✘')) say(matters(all)); }))(process.argv.includes('--real'));
  say(matters(text)); if (!said.size) console.log(text.slice(-1500));
  for (const [name, had] of books ?? []) console.log(`${wrong ? '✘' : '✔'} What the shop was asked for on the ${name.toLowerCase()} day: ${had.join(' and ') || 'nothing'}`);
  process.exit(code || wrong ? 1 : 0);
}
