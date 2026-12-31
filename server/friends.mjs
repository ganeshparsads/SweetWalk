// The boxes friends leave each other letters in, on this computer, for tries: the very front and the very object that Cloudflare runs, with this computer's memory under them. When the program ends they're gone, and phones that know each other fill them again the next time they look.
// It has no key for ringing phones at Apple, so from here none ever rings. `tell` hears how much would have gone out.
import { Boxes } from '../edge/friends.mjs';
import front from '../edge/worker.mjs';
import { createDisk } from './disk.mjs';
import { createFront } from './front.mjs';

/** `now` is for tests, and so are `most`, `push` with a key for Apple, and `send`, which is Apple then. `ring` is what Cloudflare does at the start of a day. */
export function createFriends({ key, now, most, team, push, send, tell } = {}) {
  const disk = createDisk(), alarm = { at: null }, storage = { ...disk, getAlarm: async () => alarm.at, setAlarm: async at => { alarm.at = Number(at); } };
  const boxes = new Boxes({ storage }, { ANSWERS_KEY: key, APPLE_TEAM: team, PUSH_KEY: push?.key, PUSH_KEY_ID: push?.id }, { now, most, send, tell }), one = { fetch: (url, init) => boxes.fetch(new Request(url, init)) };
  const env = { KNOCKS: { limit: async () => ({ success: true }) }, CLOUD_FRIENDS: { getByName: () => one }, APPLE_TEAM: team };
  return { server: createFront(request => front.fetch(request, env)), env, disk, alarm, ring: () => { alarm.at = null; return boxes.alarm(); } };
}
