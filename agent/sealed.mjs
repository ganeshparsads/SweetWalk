// What a phone and the runner say to each other. Both ends have the same random key, and the key never travels.
// shared/sealed.json has messages both ends have to agree on, and some that both have to refuse. The phone's end is ios/SweetWalk/Services/Sealed.swift.
import { createCipheriv, createDecipheriv, createHmac, hkdfSync, randomBytes, randomUUID } from 'node:crypto';

export const ASKS = 'detour runner 1 phone to runner', ANSWERS = 'detour runner 1 runner to phone', PURSES = 'detour runner 1 purses', FRESH = 60_000;
const KIND = 'chacha20-poly1305', TAG = { authTagLength: 16 }, UUID = /^[\da-f]{8}(-[\da-f]{4}){3}-[\da-f]{12}$/i;

/** Each direction gets a key of its own, so nothing can be sent back the way it came. */
export function keyFor(direction, key) {
  const bytes = Buffer.from(key ?? '', 'base64url');
  if (!/^[\w-]{43}$/.test(key ?? '') || bytes.length !== 32) throw new Error('The link needs a random key of 256 bits');
  return Buffer.from(hkdfSync('sha256', bytes, '', direction, 32));
}
/** Spaces at the end, so the length doesn't say what kind of message it is. */
export const padded = (json, to) => { const text = Buffer.from(json); return Buffer.concat([text, Buffer.alloc((to - text.length % to) % to, ' ')]); };

/** 12 random bytes, the sealed text, then 16 bytes that show nothing was changed. `about` isn't sent, but both ends have to mean the same thing by it. */
export function seal(key, text, about = '', nonce = randomBytes(12)) {
  const c = createCipheriv(KIND, key, nonce, TAG).setAAD(Buffer.from(about), { plaintextLength: text.length });
  return Buffer.concat([nonce, c.update(text), c.final(), c.getAuthTag()]);
}
export function unseal(key, bytes, about = '') {
  if (bytes.length < 28) return null;
  try {
    const d = createDecipheriv(KIND, key, bytes.subarray(0, 12), TAG).setAAD(Buffer.from(about), { plaintextLength: bytes.length - 28 }).setAuthTag(bytes.subarray(-16));
    return Buffer.concat([d.update(bytes.subarray(12, -16)), d.final()]).toString('utf8');
  } catch { return null; }
}

/** Who's asking, when it's somebody in a browser. They have no phone, and what the runner hears of them is only that. */
export const BROWSER = '00000000-0000-0000-0000-000000000000';
/** What the rules know a phone's purse by. It's the same every time, and nobody can work back from it. Phones that don't have a purse share one, so having none is no way around a limit. */
export function createPurse(key) { const secret = keyFor(PURSES, key); return (purse = '') => createHmac('sha256', secret).update(purse.toUpperCase()).digest('base64url'); }

/** The runner's end. An ask counts once, and only within a minute of being made. `remembered` is for a runner that sleeps: whoever passes the asks on remembers which ones it let through, so an ask that woke it counts. */
export function createLink(key, { now = Date.now, remembered = false } = {}) {
  const asks = keyFor(ASKS, key), answers = keyFor(ANSWERS, key), since = now(), used = new Map();
  return {
    open(bytes) {
      const text = unseal(asks, bytes), t = now();
      let ask; try { ask = JSON.parse(text); } catch { return null; }
      const { at, id, phone, say } = ask ?? {};
      if (!Number.isInteger(at) || !UUID.test(id) || !UUID.test(phone)) return null;
      // What was opened before this door was isn't remembered, so nothing from before then counts.
      if ((!remembered && at < since) || Math.abs(t - at) > FRESH || used.has(id)) return null;
      for (const [old, made] of used) if (t - made > FRESH) used.delete(old);
      used.set(id, at);
      return { id, phone, say };
    },
    answer: (id, say) => seal(answers, padded(JSON.stringify(say), 2048), id),
  };
}
/** The phone's end, for whoever asks as a phone does and isn't one: the object at Cloudflare, when it wants the container to read something or passes on what's asked in a browser (edge/inside.mjs), and a phone in a test. */
export function createAsker(key, { now = Date.now, phone = randomUUID().toUpperCase() } = {}) {
  const asks = keyFor(ASKS, key), answers = keyFor(ANSWERS, key);
  return {
    sealed: (say, { at = now(), id = randomUUID().toUpperCase() } = {}) => ({ id, bytes: seal(asks, padded(JSON.stringify({ at, id, phone, say }), 1024)) }),
    /** What the answer to that ask says, or null when it isn't one. */
    opened: (bytes, id) => { const text = unseal(answers, bytes, id); return text && JSON.parse(text); },
  };
}
