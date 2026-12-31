// Lets the team's own phones reach this computer, and nobody else's.
import { chmodSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { networkInterfaces } from 'node:os';
import { newKey } from './server.mjs';

const secret = (path, text) => { writeFileSync(path, text, { mode: 0o600 }); chmodSync(path, 0o600); };

/** Each key is made once and stays in `.runtime`, which is never committed. The answers and the runner have one each, because the answers' key crosses the Wi-Fi in the open. */
export function loadKey(folder, name = 'key') {
  mkdirSync(folder, { recursive: true });
  const path = new URL(name, folder);
  if (!existsSync(path)) secret(path, newKey());
  return readFileSync(path, 'utf8').trim();
}
export const address = (all = networkInterfaces()) => Object.values(all).flat().find(i => i.family === 'IPv4' && !i.internal && !i.address.startsWith('169.254.'))?.address;

/** An address Apple can look up. What's on your own network has a number and a port, and Apple never gets to see it. */
const isDomain = at => /^([a-z\d]([a-z\d-]*[a-z\d])?\.)+[a-z]{2,}$/.test(at ?? '');
/** Sets our own lines in Local.xcconfig and leaves the rest as it was. Without `friends` a copy of the app has none. With them at a domain, their links open the app by themselves, and that's a right it has to be signed with. */
export const withHome = (text, { home, key, runner, runnerKey, friends }) => {
  const kept = text.split('\n').filter(l => !/^\s*SWEETWALK_(HOME|KEY|RUNNER|RUNNER_KEY|FRIENDS|RIGHTS)\s*=/.test(l)).join('\n').trimEnd();
  const lines = { HOME: home, KEY: key, RUNNER: runner, RUNNER_KEY: runnerKey, ...(friends && { FRIENDS: friends }), ...(isDomain(friends) && { RIGHTS: 'SweetWalk/Friends.entitlements' }) };
  return `${kept ? `${kept}\n` : ''}${Object.entries(lines).map(([name, value]) => `SWEETWALK_${name} = ${value}\n`).join('')}`;
};
export function pointAppHere(path, lines) { secret(path, withHome(existsSync(path) ? readFileSync(path, 'utf8') : '', lines)); }
