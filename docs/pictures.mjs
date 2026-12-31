// Takes the pictures for the App Store from the app itself, at made-up places, in the two sizes Apple asks for. Needs Xcode, and nothing of yours: the simulators are its own, and the app it builds knows no server.
//   node docs/pictures.mjs COMMIT       the commit of the build that's submitted. It has to be the one that's checked out, with nothing changed
// They end up in .build/pictures/COMMIT, or under PICTURES_DIR. It's all of them or none, so nobody hands in half a set by mistake.
import { existsSync, mkdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';
import { fileURLToPath } from 'node:url';
import { deflateSync, inflateSync } from 'node:zlib';
import { Told, no, room, sim, tool } from '../test/hands.mjs';

const ROOT = fileURLToPath(new URL('..', import.meta.url)), APP = 'app.sweetwalk.ios';
/** What Apple asks for, and a simulator that has exactly that many pixels. An iPad Air of 13 inches has fewer. */
export const DEVICES = [
  { folder: 'iphone-6.9', like: 'iPhone 17 Pro Max', size: [1320, 2868] },
  { folder: 'ipad-13', like: 'iPad Pro 13-inch (M5)', size: [2064, 2752] },
];
/** The boards, in the order they stand in the App Store, and how Staged.swift is asked for each. Every place, price and friend in there is made up. */
export const PICTURES = {
  '1-suggestion': ['offer', '-want', 'dumplings'],
  '2-instead': ['named'],
  '3-phone-away': ['walking', '-want', 'dumplings'],
  '4-sweet': ['paid', '-want', 'dumplings'],
  '5-friends': ['start', '-friends', 'all', '-page', 'friends'],
  '6-month': ['start', '-page', 'calendar'],
  '7-start': ['start'],
};

// A picture from a simulator has a channel for transparency, and Apple takes none that has one.

const SIGN = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), CRC = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
export function chunk(kind, data) {
  const it = Buffer.alloc(data.length + 12); it.writeUInt32BE(data.length); it.write(kind, 4, 'latin1'); data.copy(it, 8);
  let sum = 0xffffffff; for (const b of it.subarray(4, -4)) sum = CRC[(sum ^ b) & 255] ^ (sum >>> 8); it.writeUInt32BE((sum ^ 0xffffffff) >>> 0, it.length - 4); return it;
}
/** The parts of a PNG, by what each is called. */
export function parts(png) {
  if (!png.subarray(0, 8).equals(SIGN)) no("It isn't a PNG.");
  const all = []; for (let at = 8; at < png.length;) { const long = png.readUInt32BE(at); all.push([png.toString('latin1', at + 4, at + 8), png.subarray(at + 8, at + 8 + long)]); at += long + 12; } return all;
}
/** The same picture without that channel. It says no to any other size, and to one that somebody could look through anywhere. */
export function flat(png, [wide, tall]) {
  const all = parts(png), head = all.find(([kind]) => kind === 'IHDR')[1], w = head.readUInt32BE(0), h = head.readUInt32BE(4), [bits, color, , , laced] = head.subarray(8);
  if (w !== wide || h !== tall) no(`It's ${w} x ${h}, and Apple wants ${wide} x ${tall}.`); if (color === 2) return png; if (color !== 6 || laced || ![8, 16].includes(bits)) no(`Nobody here can read a PNG of the kind ${color}, ${bits}${laced ? ', interlaced' : ''}.`);
  const deep = bits / 8, dot = 4 * deep, line = w * dot, raw = inflateSync(Buffer.concat(all.filter(([kind]) => kind === 'IDAT').map(([, data]) => data))), out = Buffer.alloc(h * (w * 3 * deep + 1)); let above = Buffer.alloc(line);
  for (let y = 0; y < h; y++) {
    const how = raw[y * (line + 1)], row = raw.subarray(y * (line + 1) + 1, (y + 1) * (line + 1)); if (how > 4) no('Something is wrong with it.');
    // Each line says how it was packed: against what's left of it, above it, both, or whichever is nearest.
    for (let i = 0; i < line; i++) {
      const a = i < dot ? 0 : row[i - dot], b = above[i], c = i < dot ? 0 : above[i - dot]; let by = 0;
      if (how === 1) by = a; else if (how === 2) by = b; else if (how === 3) by = (a + b) >> 1; else if (how === 4) { const p = a + b - c, pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c); by = pa <= pb && pa <= pc ? a : pb <= pc ? b : c; }
      row[i] = row[i] + by;
    }
    let to = y * (w * 3 * deep + 1) + 1;
    for (let x = 0; x < line; x += dot) { for (let i = 0; i < deep; i++) if (row[x + 3 * deep + i] !== 255) no(`It can be seen through at ${x / dot},${y}.`); row.copy(out, to, x, x + 3 * deep); to += 3 * deep; }
    above = row;
  }
  const said = Buffer.from(head); said[9] = 2; return Buffer.concat([SIGN, chunk('IHDR', said), ...all.filter(([kind]) => ['iCCP', 'sRGB', 'gAMA', 'cHRM'].includes(kind)).map(([kind, data]) => chunk(kind, data)), chunk('IDAT', deflateSync(out)), chunk('IEND', Buffer.alloc(0))]);
}

/** Once nothing on it moves any more, or after a while, because on some boards something always does. */
async function still(udid, file, { least, most }) {
  let was = null; for (const from = Date.now(); ;) {
    await sleep(least); await sim('io', udid, 'screenshot', '--type=png', '--mask=ignored', file); const now = readFileSync(file);
    if (was?.equals(now) || Date.now() - from > most) return now; was = now;
  }
}
/** `pace` is how long it looks at a board, in thousandths of a second. */
export async function take(commit, { pace = { least: 2500, most: 20_000 } } = {}) {
  const head = (await tool('git', '-C', ROOT, 'rev-parse', 'HEAD')).trim();
  if (!/^[\da-f]{7,40}$/.test(commit ?? '')) no('node docs/pictures.mjs COMMIT, and that\'s the commit of the build you hand in.'); if (!head.startsWith(commit)) no(`This copy is at ${head.slice(0, 8)}, not at ${commit}.`);
  if ((await tool('git', '-C', ROOT, 'status', '--porcelain')).trim()) no('Something in this copy is changed, so the pictures would be of another app.');
  await room(); const kept = resolve(process.env.PICTURES_DIR || join(ROOT, '.build/pictures')), built = join(kept, 'built'), out = join(kept, head.slice(0, 8)), half = `${out}.half`; rmSync(half, { recursive: true, force: true });
  // The staged boards are only in a copy for development. None of our addresses and keys goes into it.
  await tool('xcodebuild', 'build', '-project', join(ROOT, 'ios/SweetWalk.xcodeproj'), '-scheme', 'SweetWalk', '-configuration', 'Debug', '-destination', 'generic/platform=iOS Simulator', '-derivedDataPath', built, 'ONLY_ACTIVE_ARCH=YES', ...['HOME', 'KEY', 'SHARED', 'FRIENDS', 'RIGHTS', 'MAIL', 'RUNNER', 'RUNNER_KEY', 'COMMIT'].map(name => `SWEETWALK_${name}=`));
  for (const { folder, like, size } of DEVICES) {
    const name = `Sweet Walk pictures, ${like}`, { devices } = JSON.parse(await sim('list', '-j')), udid = Object.values(devices).flat().find(d => d.name === name && d.isAvailable !== false)?.udid ?? (await sim('create', name, like)).trim(); mkdirSync(join(half, folder), { recursive: true });
    try {
      await sim('bootstatus', udid, '-b'); await sim('ui', udid, 'appearance', 'light'); await sim('ui', udid, 'content_size', 'large');
      await sim('status_bar', udid, 'override', '--time', '9:41', '--batteryState', 'charged', '--batteryLevel', '100', '--wifiBars', '3', '--cellularBars', '4', '--dataNetwork', 'wifi');
      await sim('install', udid, join(built, 'Build/Products/Debug-iphonesimulator/SweetWalk.app'));
      for (const [picture, staged] of Object.entries(PICTURES)) {
        await sim('launch', '--terminate-running-process', udid, APP, '-staged', ...staged, '-AppleLanguages', '(en)', '-AppleLocale', 'en_US'); const file = join(half, folder, `${picture}.png`), it = await still(udid, file, pace);
        try { writeFileSync(file, flat(it, size)); } catch (e) { if (e instanceof Told) no(`${folder}, ${picture}: ${e.message}`); throw e; }
      }
    } finally { await sim('shutdown', udid).catch(() => {}); }
  }
  if (existsSync(out)) rmSync(out, { recursive: true }); renameSync(half, out); return out;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  try { const at = await take(process.argv[2]); console.log(`${Object.keys(PICTURES).length} pictures for each of ${DEVICES.length} sizes are in ${at}\nLook at each of them before Apple does.`); }
  catch (e) { if (!(e instanceof Told)) throw e; console.log(e.message); process.exitCode = 1; }
}
