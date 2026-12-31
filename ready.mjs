// Fetches what's missing before a command starts, so that a fresh copy of this needs one command and not two. npm runs it by itself ahead of `npm start`, `npm run demo` and `npm run attacks` (package.json).
// All there is to fetch is Swytchcode's own program, in the version package-lock.json names, and npm compares it with the fingerprint in there. When it's here already, this says nothing and takes no time.
import { spawnSync } from 'node:child_process';
import { existsSync, lstatSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const at = name => fileURLToPath(new URL(name, import.meta.url)), read = name => JSON.parse(readFileSync(at(name), 'utf8'));
const stop = why => { console.error(why); process.exit(1); };

if (Number(process.versions.node.split('.')[0]) < 24) stop(`This needs Node 24 or later, and here it's ${process.versions.node}. You get it at https://nodejs.org`);
const wanted = Object.entries(read('package-lock.json').packages).filter(([path, p]) => path && !p.optional || path.endsWith(`-${process.platform}-${process.arch}`));
const missing = () => wanted.filter(([path, { version }]) => !existsSync(at(`${path}/package.json`)) || read(`${path}/package.json`).version !== version).map(([path, { version }]) => `${path.replace('node_modules/', '')} ${version}`);
const lacks = missing();
if (lacks.length) {
  // npm empties the folder first. One that's only linked to belongs to another copy of this, too.
  if (lstatSync(at('node_modules'), { throwIfNoEntry: false })?.isSymbolicLink()) stop(`Not here yet: ${lacks.join(' and ')}. node_modules is a link to another folder, so run \`npm ci --ignore-scripts\` where it leads`);
  console.log(`Not here yet: ${lacks.join(' and ')}. Fetching with npm, just this once.`);
  const { status, error } = spawnSync('npm', ['ci', '--ignore-scripts', '--no-audit', '--no-fund', '--loglevel=error'], { cwd: at('.'), stdio: ['ignore', 'ignore', 'inherit'], shell: process.platform === 'win32' });
  if (error || status !== 0 || missing().length) stop("npm couldn't fetch it. Are you connected? Then try `npm ci --ignore-scripts`, which says more.");
  console.log('Got it.\n');
}
