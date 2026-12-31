// Reads the key for Adaption from its file on this computer. It's never printed, and nobody else may be able to read the file.
import { existsSync, readFileSync, statSync } from 'node:fs';

/** The key, or nothing if there's none. A file others on this computer could read is refused, and so is one that holds something else. What's in it is never repeated. */
export function keyFrom(file, env = process.env) {
  const kept = !env.ADAPTION_API_KEY && existsSync(file);
  if (kept && statSync(file).mode & 0o077) throw new Error(`Others on this computer can read ${file}. First: chmod 600 ${file}`);
  const key = (kept ? readFileSync(file, 'utf8') : env.ADAPTION_API_KEY ?? '').trim();
  if ((kept || key) && !/^[\w-]{16,200}$/.test(key)) throw new Error(`${kept ? file : 'ADAPTION_API_KEY'} doesn't hold a key. Copy it once more from where you got it.`);
  return key || undefined;
}
