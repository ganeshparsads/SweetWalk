// Hands and eyes for somebody who has never seen the app: a language model that's being a person, one step at a time. It says one thing to do, and gets a picture and what VoiceOver would read.
// It's the app as Apple gets it, in a simulator of its own, and nothing is put into it: language, text size and place are the simulator's. Needs Xcode.
//   node test/hands.mjs build                    first, and after every change. It's the copy that test:released makes, with the servers that ios/Local.xcconfig names
//   node test/hands.mjs maya start --place 45.52,-122.68
//   node test/hands.mjs maya see
//   node test/hands.mjs maya tap "Good food"     or a place in the picture: tap 210,640
//   node test/hands.mjs maya type "dumplings"    "dumplings\n" also presses Return
//   node test/hands.mjs maya swipe up            or down, left and right. That's where the finger goes. swipe left "Good food" begins there
//   node test/hands.mjs maya back                and leave (to the Home Screen), open (back to the app), wait 5, end
//   node test/hands.mjs maya hear                the board as the real VoiceOver reads it. Slow, and to compare with what `see` says
// More for start: --language es, --text largest, --ears (only what's read aloud, and no picture), --like "iPad mini (A20 Pro)", --on "Sweet Walk hands 2" for a second one at the same time,
// and --again, for somebody who comes back. Without it, it's a phone that has never had the app.
// It wants 10 GB free. HANDS_ROOM says another number, never under 5, for a Mac that builds on a second disk.
// Every step is written down as it happens, in .build/hands or HANDS_DIR. That's for whoever judges the walk, and never goes into the repo.
import { execFile, spawn } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { appendFileSync, existsSync, mkdirSync, openSync, readFileSync, readdirSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { join, relative, resolve } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url)), APP = 'app.sweetwalk.ios', OURS = 'Sweet Walk hands', ROOM = Math.max(5, Number(process.env.HANDS_ROOM) || 10);
const BUILT = process.env.RELEASED_DIR || join(ROOT, '.build/released'), PRODUCTS = join(BUILT, 'Build/Products/Release-iphonesimulator'), KEPT = resolve(process.env.HANDS_DIR || join(ROOT, '.build/hands'));
/** Something to tell whoever asked. Anything else that's thrown is a mistake in here. */
export class Told extends Error {}
export const no = words => { throw new Told(words); };

// What a person could see

export const NAMELESS = 'something without a name';
/** What a finger or VoiceOver can do something with. */
const CAN = new Set(['button', 'link', 'switch', 'slider', 'stepper', 'icon', 'key', 'menu item', 'tab', 'wheel', 'row', 'field']);
export const BACK = ['Back', 'Atrás'], TABS = ['Home', 'Inicio', 'Friends', 'Amigos', 'Profile', 'Perfil', 'Settings', 'Ajustes'];
const end = at => at[1] + at[3], every = it => [it, ...it.inside.flatMap(every)];
/** The same places as in LoopTests: the buttons that stay at the bottom, one or two of them, while the page goes on behind. Only this mark tells them from others, and nobody is shown it. */
const pinned = (all, last) => all.filter(t => t.mark === 'shows-large' && t.kind === 'button' && t.at[2] > 150).sort((a, b) => end(b.at) - end(a.at)).reduce((foot, t) => end(t.at) > (foot.length ? Math.min(...foot.map(f => f.at[1])) - 16 : last - 60) ? [...foot, t] : foot, []);

/**
 * Everything on the screen, in the order VoiceOver goes: words, kind, whether it can be tapped, and where. `look` is all that HandsTests found, and most of the work here is leaving things out:
 * what's off the screen, behind the keyboard, behind the buttons at the top and the bottom, or under a question; and the names that only the code has.
 */
export function sight({ front, screen: [wide, tall], tree, above }) {
  const question = above.findLast(t => t.kind === 'alert'), all = tree ? every(tree) : [], sheet = question ?? all.findLast(t => ['alert', 'sheet', 'popover'].includes(t.kind) && t.at[2] && t.at[3]);
  const keys = question ? null : all.find(t => t.kind === 'keyboard' && t.at[1] < tall && t.at[3] > 0), last = keys?.at[1] ?? tall, ours = front === 'app' && !sheet;
  // The bar with the parts of the app is at the foot of most boards, and a button that stays there is above it.
  const tabs = ours && !keys ? all.filter(t => t.kind === 'button' && t.mark === 'shows-large' && TABS.includes(t.words) && end(t.at) > last - 80) : [], floor = tabs.length > 2 ? Math.min(...tabs.map(t => t.at[1])) - 4 : last;
  const foot = ours ? [...pinned(all.filter(t => !tabs.includes(t)), floor), ...tabs] : [], bar = ours ? all.find(t => t.kind === 'button' && [...BACK, 'Sweet Walk'].includes(t.words) && end(t.at) < 160)?.at : null;
  /** The part of it that shows. A sliver is nothing anybody could read. */
  const shown = (it, on, isKey) => {
    const [x, y, w, h] = it.at; if (!(w > 0 && h > 0)) return null;
    let top = 0, stop = on !== 'front' || isKey ? tall : last;
    if (on === 'front' && !isKey) {
      // A title beside the button may be a little taller than it.
      const more = CAN.has(it.kind) ? 4 : 16; if (bar && !(y >= bar[1] - more && end(it.at) <= end(bar) + more)) top = end(bar);
      if (floor < last && !tabs.includes(it)) stop = floor;
      for (const f of foot) if (!foot.includes(it) && x < f.at[0] + f.at[2] && x + w > f.at[0]) stop = Math.min(stop, f.at[1] - 10);
    }
    const l = Math.max(x, 0), r = Math.min(x + w, wide), t = Math.max(y, top), b = Math.min(y + h, stop);
    return r - l >= Math.min(20, w / 2) && b - t >= Math.min(20, h / 2) ? [Math.round((l + r) / 2), Math.round((t + b) / 2)] : null;
  };
  const say = (it, on, isKey, kind = it.kind) => {
    // The label of a switch does nothing when a finger is on it, so it's the switch in it that counts.
    const at = shown(it, on, isKey) && shown(it.kind === 'switch' && it.inside.find(t => t.kind === 'switch') || it, on, isKey); if (!at) return [];
    const field = kind === 'field', on01 = /^[01]$/.test(it.value), value = field || kind === 'switch' || on01 || it.value === it.words ? '' : it.value;
    const state = [kind === 'switch' && on01 && (it.value === '1' ? 'on' : 'off'), field && (it.value && it.value !== it.hint ? `has "${flat(it.value)}" in it` : 'empty'), it.isChosen && 'chosen', CAN.has(kind) && !it.isOn && "can't be tapped right now"].filter(Boolean);
    return [{ words: flat([it.words || (field ? it.hint : ''), value].filter(Boolean).join(', ')), kind, can: CAN.has(kind) && it.isOn, state, at, on }];
  };
  const read = (it, on, isKey = false) => {
    if (it.kind === 'status bar' || /scroll bar|barra de desplazamiento/i.test(it.words)) return [];
    // VoiceOver has every letter of it. Nobody needs to be told those.
    if (it.kind === 'keyboard') return [...say({ ...it, words: 'The keyboard is up', value: '' }, on, true, 'keyboard'), ...every(it).filter(t => t.kind === 'button').flatMap(t => say(t, on, true))];
    const within = () => it.inside.flatMap(t => read(t, on, isKey));
    if (CAN.has(it.kind) && (it.kind !== 'row' || it.words)) return [...say(it, on, isKey), ...(it.kind === 'switch' ? [] : within().filter(t => CAN.has(t.kind)))];
    // A picture nobody has named is one that VoiceOver passes over. In the app those are hidden from it on purpose.
    if (it.kind === 'text' || it.kind === 'picture') return it.words || it.value ? say(it, on, isKey) : [];
    const inside = within(); if (!inside.length) return it.words || (it.kind === 'other' && it.value) ? say(it, on, isKey, 'text') : [];
    return it.words && it.kind === 'other' && !inside.some(t => t.words.includes(flat(it.words))) ? [...say(it, on, isKey, 'group'), ...inside] : inside;
  };
  const things = question ? question.inside.flatMap(t => read(t, 'alert')) : [...(front === 'home' ? [] : above).flatMap(t => read(t, 'home')), ...(sheet ?? tree)?.inside.flatMap(t => read(t, 'front')) ?? [], ...(sheet && keys && !every(sheet).includes(keys) ? read(keys, 'front') : [])];
  return { things: question && question.words && !things.some(t => t.words === flat(question.words)) ? [...say(question, 'alert', false, 'text'), ...things] : things, screen: [wide, tall], last: Math.min(last, ...foot.map(f => f.at[1])), hasKeys: !!keys, over: question ? 'alert' : 'front' };
}
const flat = words => words.replace(/\s+/g, ' ').trim(), plain = words => flat(words).toLowerCase().replace(/[\u2018\u2019]/g, "'").replace(/[\u201c\u201d]/g, '"');
/** What somebody means by these words: the thing that's called that, or else one that begins or goes on like that. Something to tap comes before something to read. */
export function find(words, things) {
  const want = plain(words), named = things.filter(t => !['group', 'keyboard'].includes(t.kind)).map(t => [plain(t.words || NAMELESS), t]);
  for (const is of [w => w === want, w => w.startsWith(want), w => w.includes(want)]) { const all = named.filter(([w]) => is(w)).map(([, t]) => t), can = all.filter(t => t.can); if (all.length) return can.length ? can : all; }
  return [];
}
export const lines = (things, ears) => things.map((t, i) => `${i + 1}. ${[t.words ? `"${t.words}"` : NAMELESS, t.kind, ...t.state, t.can && 'can be tapped', !ears && `at ${t.at}`].filter(Boolean).join(', ')}`);

// One step

const PLACE = /^\s*(\d+(?:\.\d+)?)\s*,\s*(\d+(?:\.\d+)?)\s*$/;
/** Where somebody wants their finger. */
function spot(words, { things, screen, over }, ears) {
  const place = PLACE.exec(words)?.slice(1).map(Number);
  if (place) {
    if (ears) no('Whoever only listens knows no places. Say what it\'s called.');
    if (place[0] >= screen[0] || place[1] >= screen[1]) no(`That's not on the screen. It's ${screen.join(' wide and ')} high.`);
    // A note at the top is iOS's own, whatever is behind it.
    const note = things.find(t => t.on === 'home' && Math.abs(t.at[1] - place[1]) < 30); return { at: place, on: over === 'alert' ? 'alert' : note?.on ?? 'front', name: words };
  }
  const all = find(words, things); if (!all.length) no(`Nothing on the screen says "${words}".`);
  if (all.length > 1) no(ears ? `${all.length} things here are called that: ${all.map(t => `"${t.words || NAMELESS}"`).join(', ')}.` : `${all.length} things here are called that. Say which by its place: ${all.map(t => t.at.join(',')).join(' or ')}.`);
  return { at: all[0].at, on: all[0].on, name: all[0].words || NAMELESS };
}
/** What each step takes, from what's on the screen. `said` is how it's told afterwards. */
const STEPS = {
  see: () => ({ act: 'look', said: '' }),
  tap: (args, seen, ears) => { const words = args.join(' '); if (!words) no('Tap what?'); const { name, ...it } = spot(words, seen, ears); return { act: 'tap', ...it, said: `Tapped ${PLACE.test(name) ? name : `"${name}"`}.` }; },
  type: (args, seen) => { const words = args.join(' ').replaceAll('\\n', '\n'); if (!words) no('Type what?'); if (!seen.hasKeys && seen.over !== 'alert') no('There\'s no keyboard up. Tap where the words should go first.'); return { act: 'type', words, on: seen.over, said: `Typed "${words}".` }; },
  swipe: ([way, ...rest], seen, ears) => {
    const from = rest.join(' '), [x, y] = { up: [0, -1], down: [0, 1], left: [-1, 0], right: [1, 0] }[way] ?? no('Swipe up, down, left or right?'), [wide, tall] = seen.screen, start = from ? spot(from, seen, ears).at : null;
    // Clear of the edges, where a swipe belongs to iOS.
    const top = 110, far = [wide * 0.6, (seen.last - top) * 0.6], clear = (at, most, least = 24) => Math.round(Math.min(Math.max(at, least), most)), middle = start ?? [wide / 2, (top + seen.last) / 2];
    const at = start ?? [middle[0] - x * far[0] / 2, middle[1] - y * far[1] / 2], place = ([a, b]) => [clear(a, wide - 24), clear(b, tall - 40, 60)];
    return { act: 'drag', at: place(at), to: place([at[0] + x * far[0], at[1] + y * far[1]]), on: seen.over, said: `Swiped ${way}${from ? ` from ${PLACE.test(from) ? from : `"${from}"`}` : ''}.` };
  },
  /** The button for it, then the way back that iOS puts beside the clock, and else a finger from the left edge. */
  back: (_, seen) => {
    const it = seen.things.find(t => t.can && t.on === 'front' && BACK.includes(t.words) && t.at[1] < 160) ?? seen.things.find(t => t.on === 'home' && t.at[0] < 140 && t.at[1] < 70);
    return it ? { act: 'tap', at: it.at, on: it.on, said: `Tapped "${it.words}".` } : { act: 'drag', at: [1, Math.round(seen.screen[1] / 2)], to: [Math.round(seen.screen[0] * 0.8), Math.round(seen.screen[1] / 2)], on: 'front', said: 'Swiped in from the left edge.' };
  },
  wait: ([seconds]) => { const s = Number(seconds); if (!(s > 0 && s <= 120)) no('Wait how many seconds? 120 at most.'); return { act: 'wait', seconds: s, said: `Waited ${s} s.` }; },
  leave: () => ({ act: 'leave', said: 'Went to the Home Screen.' }),
  open: () => ({ act: 'open', said: 'Opened Sweet Walk.' }),
  hear: () => ({ act: 'hear', said: 'Listened to VoiceOver.' }),
  end: () => ({ act: 'end', said: '' }),
};
/** Which of them depend on what's there right now. */
const LOOKS_FIRST = ['tap', 'type', 'swipe', 'back'];

const json = file => { try { return JSON.parse(readFileSync(file, 'utf8')); } catch { return null; } };
const isAlive = pid => { try { process.kill(pid, 0); return true; } catch { return false; } };
const book = at => join(at, 'record.jsonl'), note = (at, line) => appendFileSync(book(at), `${JSON.stringify(line)}\n`), now = () => new Date().toISOString();
/** The record of a session, line by line. One that was cut off in the middle of a line is still good up to there. */
export const record = at => readFileSync(book(at), 'utf8').split('\n').flatMap(l => { try { return [JSON.parse(l)]; } catch { return []; } });
class Over extends Error {}

/** Leaves one thing to do where HandsTests looks, and waits for its answer. */
async function ask(at, pid, what, patience = 60) {
  const id = randomUUID(), to = join(at, 'ask.json'), answer = join(at, 'answer.json'), until = Date.now() + patience * 1000, got = () => { const it = json(answer); if (it?.id !== id) return null; rmSync(answer); return it; };
  rmSync(answer, { force: true }); writeFileSync(`${to}.new`, JSON.stringify({ id, ...what })); renameSync(`${to}.new`, to);
  for (;;) { const it = got(); if (it) return it; if (!isAlive(pid)) { const late = got(); if (late) return late; throw new Over(); } if (Date.now() > until) no('The simulator doesn\'t answer.'); await sleep(15); }
}
/** One thing at a time. Whoever died with it in their hand doesn't have it any more. */
function alone(at) {
  const file = join(at, 'busy');
  for (const again of [true, false]) try { writeFileSync(file, String(process.pid), { flag: 'wx' }); return () => rmSync(file, { force: true }); } catch (e) { if (e.code !== 'EEXIST') throw e; if (!again || isAlive(Number(readFileSync(file, 'utf8')) || process.pid)) no('One thing at a time: the last one isn\'t done yet.'); rmSync(file, { force: true }); }
}

/** Does one thing, writes down what came of it, and says it. */
export async function step(at, command, args, patience) {
  const { pid, ears } = json(join(at, 'session.json')) ?? no('Nobody has started that one. start does.'), free = alone(at), began = Date.now();
  try {
    const known = record(at), n = known.filter(l => l.did).length + 1, over = () => { if (!record(at).at(-1).over) note(at, { at: now(), over: 'it ended by itself' }); };
    if (!Object.hasOwn(STEPS, command)) no(`Nobody knows how to ${command}. There's ${Object.keys(STEPS).join(', ')}.`);
    if (!isAlive(pid)) { over(); no(`This one is over. What happened is in ${book(at)}`); }
    note(at, { step: n, at: now(), did: command, ...args.length && { with: args } });
    try {
      let what, seen = null;
      if (LOOKS_FIRST.includes(command)) seen = sight((await ask(at, pid, { step: n, act: 'look' })).look);
      try { what = STEPS[command](args, seen, ears); } catch (e) {
        if (!(e instanceof Told)) throw e; if (!seen) { note(at, { step: n, at: now(), refused: e.message }); throw e; }
        note(at, { step: n, at: now(), refused: e.message, sees: lines(seen.things) }); no([e.message, 'So nothing was done. What\'s there:', ...lines(seen.things, ears)].join('\n'));
      }
      const { said, ...todo } = what, picture = todo.act === 'end' ? null : `${String(n).padStart(4, '0')}.png`, got = await ask(at, pid, { step: n, ...todo, ...picture && { picture } }, patience ?? 60 + (todo.seconds ?? 0));
      const { things, screen } = sight(got.look), changed = got.changed == null ? null : Math.round(got.changed * 10) / 10;
      note(at, { step: n, at: now(), took: (Date.now() - began) / 1000, changed, front: got.look.front, ...picture && { picture }, sees: lines(things), ...got.heard.length && { heard: got.heard }, ...got.trouble.length && { trouble: got.trouble } });
      if (todo.act === 'end') return '';
      return [
        `Step ${n}. ${said}${['look', 'hear'].includes(todo.act) ? '' : changed == null ? ' Nothing on the screen has changed so far.' : ` The screen changed after ${changed} s.`}`.trimEnd(),
        ...got.trouble.length ? ['The simulator had trouble with that.'] : [], ...ears ? [] : [`Picture: ${join(at, picture)} (${screen.join(' x ')}, and a place in it is the place to tap)`],
        ...got.heard.length ? got.heard.map((w, i) => `${i + 1}. ${w}`) : things.length ? lines(things, ears) : ['Nothing here can be read aloud.'],
      ].join('\n');
    } catch (e) { if (!(e instanceof Over)) throw e; over(); no(`It ended in the middle of that. What happened until then is in ${book(at)}`); }
  } finally { free(); }
}

// From the beginning to the end of a session

export const tool = (command, ...args) => new Promise((done, fail) => execFile(command, args, { maxBuffer: 1 << 26 }, (e, out, err) => e ? fail(new Told(`${command} ${args.slice(0, 3).join(' ')}: ${flat(err || String(e))}`)) : done(out)));
export const sim = (...args) => tool('xcrun', 'simctl', ...args), maybe = it => it.catch(() => '');
/** On this Mac a simulator that runs out of disk takes everybody else's down with it. */
export async function room() {
  const free = Number((await tool('df', '-k', homedir())).trim().split('\n').at(-1).split(/\s+/)[3]) * 1024 / 1e9;
  if (!(free >= ROOM)) no(`There are ${free.toFixed(1)} GB free on this disk, and it takes ${ROOM}. Nothing was started.`);
}
/** Whom this copy asks for help, without saying where that is. */
const helps = at => !at ? 'nobody' : /^(127\.|10\.|192\.168\.|localhost|[^/]*\.local\b)/.test(at.replace(/^https?:\/\//, '')) ? 'a helper on this network' : 'a helper on the internet';
const SIZES = { largest: 'accessibility-extra-extra-extra-large', smallest: 'extra-small' };

function options(args) {
  const it = {}, flags = ['ears', 'again'], more = ['place', 'language', 'text', 'like', 'on'];
  for (let i = 0; i < args.length; i++) { const name = args[i].replace(/^--/, ''); if (flags.includes(name)) it[name] = true; else if (more.includes(name) && args[i + 1]) it[name] = args[++i]; else no(`Start doesn't know ${args[i]}.`); }
  if (it.place && !/^-?\d+(\.\d+)?,-?\d+(\.\d+)?$/.test(it.place)) no('A place is two numbers, like 45.52,-122.68.');
  if (it.language && !/^[a-z]{2}(-[A-Z]{2})?$/.test(it.language)) no('A language is es or es-MX.');
  // Other projects have simulators here too.
  if (it.on && !it.on.startsWith(OURS)) no(`Only simulators called "${OURS}…" are ours.`);
  return { ears: false, again: false, text: 'large', ...it, language: it.language?.includes('-') ? it.language : `${it.language ?? 'en'}-US`, on: it.on ?? (it.like ? `${OURS}, ${it.like}` : OURS) };
}

async function start(name, args) {
  const at = join(KEPT, name), it = options(args), before = json(join(at, 'session.json')), inside = relative(ROOT, KEPT);
  if (existsSync(at)) no(before && isAlive(before.pid) ? `${name} is on the way already.` : `There's a record called ${name} already, and it stays. Take another name.`);
  if (!/^(\.\.|\.build)(\/|$)/.test(inside)) no('The record can\'t be where the repo would keep it.');
  if (process.platform === 'darwin') (await import('./app.mjs')).atHome(KEPT);
  await room(); if (!existsSync(join(PRODUCTS, 'SweetWalk.app/Info.plist'))) no('There\'s no app yet. node test/hands.mjs build makes it.');
  const { devices, devicetypes } = JSON.parse(await sim('list', '-j')), named = Object.values(devices).flat().find(d => d.name === it.on && d.isAvailable !== false), kind = devicetypes.find(t => t.identifier === named?.deviceTypeIdentifier)?.name;
  if (kind && it.like && kind !== it.like) no(`${it.on} is an ${kind} already. Give the other one a name with --on.`);
  it.like = kind ?? it.like ?? 'iPhone 17'; const udid = named?.udid ?? (await sim('create', it.on, it.like)).trim();
  const others = existsSync(KEPT) ? readdirSync(KEPT).map(f => [f, json(join(KEPT, f, 'session.json'))]).filter(([, s]) => s?.udid === udid && isAlive(s.pid)) : [];
  if (others.length) no(`${others[0][0]} is using ${it.on}. For a second one at the same time: --on "${OURS} 2"`);
  // All of this is the simulator's own, as if somebody had set it in Settings. The app is told nothing.
  await sim('bootstatus', udid, '-b');
  const speaks = await maybe(sim('spawn', udid, 'defaults', 'read', '-g', 'AppleLanguages')); if (!speaks.includes(`"${it.language}"`)) {
    await sim('spawn', udid, 'defaults', 'write', '-g', 'AppleLanguages', '-array', it.language); await sim('spawn', udid, 'defaults', 'write', '-g', 'AppleLocale', it.language.replace('-', '_')); await sim('shutdown', udid); await sim('bootstatus', udid, '-b');
  }
  await sim('ui', udid, 'content_size', SIZES[it.text] ?? it.text); await (it.place ? sim('location', udid, 'set', it.place) : sim('location', udid, 'clear'));
  // What an app has put into the keychain outlives it, and so does what somebody allowed it.
  if (!it.again) { await maybe(sim('uninstall', udid, APP)); await sim('keychain', udid, 'reset'); await maybe(sim('privacy', udid, 'reset', 'all', APP)); }
  const { told } = await import('./released.mjs'), log = (mkdirSync(at, { recursive: true }), openSync(join(at, 'run.log'), 'a'));
  const run = [...told({ todo: 'test-without-building', tests: 'HandsTests', where: `platform=iOS Simulator,id=${udid}`, keep: BUILT }), '-parallel-testing-enabled', 'NO', '-collect-test-diagnostics', 'never', '-resultBundlePath', join(at, 'run.xcresult')];
  // However it ends, the simulator goes off with it.
  const child = spawn('/bin/sh', ['-c', 'udid=$1; shift; "$@"; exec xcrun simctl shutdown "$udid"', 'hands', udid, 'xcodebuild', ...run], { cwd: ROOT, detached: true, stdio: ['ignore', log, log], env: { ...process.env, TEST_RUNNER_HANDS: at } }); child.unref();
  const helper = helps((await maybe(tool('plutil', '-extract', 'SweetWalkRunner', 'raw', '-o', '-', join(PRODUCTS, 'SweetWalk.app/Info.plist')))).trim());
  note(at, { session: name, at: now(), ...it, helper, built: statSync(join(PRODUCTS, 'SweetWalk.app/Info.plist')).mtime.toISOString() }); writeFileSync(join(at, 'session.json'), JSON.stringify({ udid, pid: child.pid, ears: it.ears }));
  try { return `It's ${it.on}, and the app knows ${helper}. The record is in ${at}\n${await step(at, 'open', [], 300)}`; }
  catch (e) { const why = readFileSync(join(at, 'run.log'), 'utf8').split('\n').filter(l => /\berror: |^\*\* TEST /.test(l)).slice(0, 5); if (e instanceof Told && why.length) no([e.message, ...why].join('\n')); throw e; }
}

async function finish(at) {
  const { pid, udid } = json(join(at, 'session.json')) ?? no('Nobody has started that one.');
  if (isAlive(pid)) await step(at, 'end', []);
  for (const until = Date.now() + 60_000; isAlive(pid);) { if (Date.now() > until) no(`It doesn't stop by itself. Process ${pid} runs ${udid}.`); await sleep(100); }
  // Apple's own log of it says nothing that the record doesn't, and is larger than all the pictures.
  rmSync(join(at, 'run.xcresult'), { recursive: true, force: true }); return `That was it. The record is in ${at}`;
}

async function build() {
  await room(); const { told } = await import('./released.mjs'), { run } = await import('./app.mjs');
  const { code, text } = await run(ROOT, {}, 'xcodebuild', [...told({ todo: 'build-for-testing', tests: 'HandsTests', keep: BUILT }), 'ONLY_ACTIVE_ARCH=YES']);
  if (code) no(text.split('\n').filter(l => /\berror: /.test(l)).slice(0, 12).join('\n') || text.slice(-1500)); return 'Built.';
}

// `node --test` without a name starts every file in this folder. This one takes long and needs the whole Mac, so it has to be asked for.
if (process.argv[1] === fileURLToPath(import.meta.url) && !(process.env.NODE_TEST_CONTEXT && process.argv.length < 3)) {
  const [name, command, ...args] = process.argv.slice(2);
  try {
    if (name === 'build' && !command) console.log(await build());
    else { if (!/^[\w-]+$/.test(name ?? '') || !command) no('node test/hands.mjs NAME start, and then see, tap, type, swipe, back, wait, leave, open and end. The top of test/hands.mjs has all of it.'); const at = join(KEPT, name); console.log(await (command === 'start' ? start(name, args) : command === 'end' ? finish(at) : step(at, command, args))); }
  } catch (e) { if (!(e instanceof Told)) throw e; console.log(e.message); process.exitCode = 1; }
}
