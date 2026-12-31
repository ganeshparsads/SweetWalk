// Makes the image the container starts from: the official Node one, pinned by its digest, and one layer of ours on top. It takes skopeo, and no Docker.
// The layer has exactly the files edge/start.mjs and edge/post.mjs lead to, and Swytchcode's program for Linux. The same files always make the same image.
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gunzipSync, gzipSync } from 'node:zlib';

const ROOT = fileURLToPath(new URL('..', import.meta.url)), START = 'edge/start.mjs', POST = 'edge/post.mjs', RULES = '.swytchcode/', MAIL = `mail/${RULES}`, PROGRAM = 'node_modules/swytchcode-cli-linux-x64', HOME = '/home/node', US = 1000;
/** node:24-slim for linux/amd64, as it was on December 23, 2026. */
export const BASE = 'docker.io/library/node@sha256:1e2a191da7ef812346099744c3eabe9206ad21fdde53e9c2f5d2eaa76aeb60e0';
const LAYER = 'application/vnd.oci.image.layer.v1.tar+gzip', MANIFEST = 'application/vnd.oci.image.manifest.v1+json';
const sha256 = bytes => createHash('sha256').update(bytes).digest('hex');

/** Everything a file imports or reads from beside it, and everything that leads to. Nobody has to keep a list, so nothing gets in by accident. */
export function leads(start = START, root = ROOT) {
  const found = new Set([start]);
  for (const file of found) if (file.endsWith('.mjs')) {
    const text = readFileSync(join(root, file), 'utf8'), at = new URL(file, 'file:///');
    for (const [, to] of text.matchAll(/(?:^(?:import|export)\b[^'\n]*?|\bnew URL\()'(\.{1,2}\/[\w./-]+\.\w+)'/gm)) found.add(new URL(to, at).pathname.slice(1));
  }
  return [...found].sort();
}
/** The rules and what Swytchcode needs to know about the twelve actions, or about sending an email. What it keeps there about you stays out. */
const rules = at => ['tooling.json', ...readdirSync(join(ROOT, at, 'integrations'), { recursive: true }).map(f => `integrations/${f}`)].filter(f => /(^tooling|\/(manifest|policies|methods))\.json$|\/wrekenfile\.yaml$/.test(f)).map(f => at + f).sort();

/** Every file of ours the container needs, by name. */
export const ours = () => Object.fromEntries([...new Set([...leads(), ...leads(POST), ...rules(RULES), ...rules(MAIL), 'package.json'])].map(f => [f, readFileSync(join(ROOT, f))]));
/** What goes into the layer, by name. */
export const files = program => ({ ...ours(), [`${PROGRAM}/bin/swytchcode`]: program });

/** A tar file with nothing in it that changes from one time to the next: names in order, no dates, no user names. Swytchcode writes beside its rules, so those are the runner's own. Everything else is root's. */
export function tar(all, top = 'app/') {
  const parts = [], entry = (name, bytes, { mode, dir = false, uid = 0 }) => {
    if (name.length > 100) throw new Error(`${name} is too long a name`);
    const h = Buffer.alloc(512), octal = (n, at, size) => h.write(`${n.toString(8).padStart(size - 1, '0')}\0`, at, 'latin1');
    h.write(name, 0, 'latin1'); octal(mode, 100, 8); octal(uid, 108, 8); octal(uid, 116, 8); octal(bytes.length, 124, 12); octal(0, 136, 12); h.write('        ', 148); h.write(dir ? '5' : '0', 156); h.write('ustar\x0000', 257, 'latin1');
    h.write(`${h.reduce((sum, b) => sum + b, 0).toString(8).padStart(6, '0')}\0 `, 148, 'latin1'); parts.push(h, bytes, Buffer.alloc((512 - bytes.length % 512) % 512));
  };
  const under = Object.keys(all).map(f => top + f).sort(), dirs = new Set(under.flatMap(f => f.split('/').slice(0, -1).map((_, i, path) => `${path.slice(0, i + 1).join('/')}/`)));
  const uid = name => [RULES, MAIL].some(at => name.startsWith(top + at)) ? US : 0;
  for (const d of [...dirs].sort()) entry(d, Buffer.alloc(0), { mode: 0o755, dir: true, uid: uid(d) });
  for (const f of under) entry(f, all[f.slice(top.length)], { mode: f.includes('/bin/') ? 0o755 : 0o644, uid: uid(f) });
  return Buffer.concat([...parts, Buffer.alloc(1024)]);
}
/** What's in a tar file, by name. */
export function untar(bytes) {
  const all = {}, word = (at, size) => bytes.subarray(at, at + size).toString('latin1').replace(/\0.*$/s, '');
  for (let at = 0; bytes[at];) { const size = parseInt(word(at + 124, 12), 8); all[word(at, 100)] = bytes.subarray(at + 512, at + 512 + size); at += 512 + Math.ceil(size / 512) * 512; }
  return all;
}

/** Swytchcode's own program for Linux, from npm, and only if it's the very one package-lock.json names. */
export async function program({ keep, get = fetch }) {
  const { resolved, integrity } = JSON.parse(readFileSync(join(ROOT, 'package-lock.json'), 'utf8')).packages[PROGRAM], path = join(keep, resolved.split('/').at(-1));
  const bytes = existsSync(path) ? readFileSync(path) : Buffer.from(await (await get(resolved)).arrayBuffer());
  if (`sha512-${createHash('sha512').update(bytes).digest('base64')}` !== integrity) { rmSync(path, { force: true }); throw new Error("Swytchcode's program isn't the one package-lock.json names"); }
  if (!existsSync(path)) writeFileSync(path, bytes);
  return untar(gunzipSync(bytes))['package/bin/swytchcode'];
}

/** Puts our layer on the base. `base` is the base's own manifest and settings. */
export function image(base, all) {
  const layer = tar(all), packed = gzipSync(layer, { level: 9 }), about = bytes => ({ digest: `sha256:${sha256(bytes)}`, size: bytes.length }), json = what => Buffer.from(JSON.stringify(what));
  const { config: was, rootfs, history = [], ...rest } = base.config;
  const config = json({ ...rest, config: { ...was, User: `${US}:${US}`, WorkingDir: '/app', Entrypoint: ['node', START], Cmd: [], Env: [...was.Env, `HOME=${HOME}`, `SSL_CERT_FILE=${HOME}/roots.pem`] }, rootfs: { ...rootfs, diff_ids: [...rootfs.diff_ids, `sha256:${sha256(layer)}`] }, history: [...history, { created_by: 'edge/image.mjs' }] });
  const manifest = json({ schemaVersion: 2, mediaType: MANIFEST, config: { mediaType: 'application/vnd.oci.image.config.v1+json', ...about(config) }, layers: [...base.manifest.layers, { mediaType: LAYER, ...about(packed) }] });
  return { digest: about(manifest).digest, manifest, blobs: [packed, config, manifest] };
}

const skopeo = (...args) => { const r = spawnSync('skopeo', args, { encoding: 'utf8', timeout: 600_000 }); if (r.status !== 0) throw new Error(r.error?.code === 'ENOENT' ? 'This takes skopeo. Get it with: brew install skopeo' : `skopeo ${args[0]} didn't work:\n${r.stderr}`); };
/** Makes the whole image in a folder, and says what its digest is. The base is only fetched once. */
export async function make({ keep }) {
  mkdirSync(keep, { recursive: true }); const at = join(keep, 'image'), blob = digest => join(at, 'blobs/sha256', digest.replace('sha256:', '')), read = digest => JSON.parse(readFileSync(blob(digest), 'utf8')), pinned = BASE.split('@')[1];
  if (!existsSync(blob(pinned))) { rmSync(at, { recursive: true, force: true }); skopeo('copy', '--override-os', 'linux', '--override-arch', 'amd64', '--preserve-digests', `docker://${BASE}`, `oci:${at}:base`); }
  const manifest = read(pinned), made = image({ manifest, config: read(manifest.config.digest) }, files(await program({ keep })));
  for (const bytes of made.blobs) writeFileSync(blob(sha256(bytes)), bytes);
  writeFileSync(join(at, 'index.json'), JSON.stringify({ schemaVersion: 2, manifests: [{ mediaType: MANIFEST, digest: made.digest, size: made.manifest.length, annotations: { 'org.opencontainers.image.ref.name': 'ours' } }] }));
  return { digest: made.digest, from: `oci:${at}:ours` };
}
/** `sign` is a file with a key that works for a few minutes. It never goes on a command line. */
export const push = (from, to, sign) => skopeo('copy', '--preserve-digests', '--authfile', sign, from, `docker://${to}`);
