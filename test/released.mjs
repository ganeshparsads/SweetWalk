// Practice by touch, in the app as Apple gets it: a release, with nothing staged in it. Needs Xcode and a simulator, and no account or key.
// The helper and its rules are the real ones, started here for this alone. Square is the pretend one, where somebody pays each page a few seconds after it's there.
//   npm run test:released                                                    on an iPhone 17
//   npm run test:released -- 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)'
//   npm run test:released -- --live 'platform=iOS,id=…'     on a phone, with the helper, the keys and the signing that ios/Local.xcconfig names. You pay on Square's test page when it's up. About twenty of the month's calls at Swytchcode
// TEST_RUNNER_SHOTS=<folder> keeps pictures, as with every test by touch.
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { newKey } from '../answers/server.mjs';
import { start } from '../dev.mjs';
import { run } from './app.mjs';
import { SAMPLES } from './samples.mjs';
import { TEST, square } from './square.mjs';
import { no } from './world.mjs';

const ROOT = fileURLToPath(new URL('..', import.meta.url)), PHONE = 'platform=iOS Simulator,name=iPhone 17';

/** A helper for one run. Whoever pays at the pretend Square takes `pays` milliseconds for it. */
export async function helper({ pays = 4000 } = {}) {
  const s = square(), runnerKey = newKey(), paid = new Set();
  const { door, orders, close } = await start({ offline: true, weather: async () => SAMPLES.clear, key: newKey(), runnerKey, model: no, square: { keys: { test: TEST }, send: s.send }, ports: [0, 0, 0] });
  const paying = setInterval(() => { for (const { url, created_at } of s.links()) if (!paid.has(url) && Date.now() - Date.parse(created_at) >= pays) { paid.add(url); s.pay(url); } }, 100);
  return { at: `127.0.0.1:${door.address().port}`, runnerKey, square: s, orders, close: () => { clearInterval(paying); close(); } };
}

/** What Xcode is told. A copy for the pretend helper gets its address and its key, which is another one each time, and none of those in ios/Local.xcconfig. Without a commit it isn't a release for anybody, so nothing looks at it as one. */
export const told = ({ where = PHONE, keep, at, runnerKey, todo = 'test', tests = 'ReleasedTests' }) => [todo, '-project', 'ios/SweetWalk.xcodeproj', '-scheme', 'Released', '-destination', where, '-derivedDataPath', keep, `-only-testing:SweetWalkUITests/${tests}`, 'SWEETWALK_COMMIT=',
  ...(at ? ['SWEETWALK_HOME=', 'SWEETWALK_KEY=', 'SWEETWALK_SHARED=', 'SWEETWALK_FRIENDS=', 'SWEETWALK_RIGHTS=', 'SWEETWALK_MAIL=', 'SWEETWALK_GOOGLE=', 'SWEETWALK_FACEBOOK=', 'SWEETWALK_PLUS=', 'SWEETWALK_FINAL=', `SWEETWALK_RUNNER=${at}`, `SWEETWALK_RUNNER_KEY=${runnerKey}`] : [])];
/** The lines somebody wants to see, of all that Xcode says. */
export const isNews = line => /^(NOW|TOOK) |^test case .* (passed|failed|skipped)\b|\berror: |^\*\* TEST /i.test(line);

// `node --test` without a name starts every file in this folder. This one takes long and needs the whole Mac, so it has to be asked for.
if (process.argv[1] === fileURLToPath(import.meta.url) && !(process.env.NODE_TEST_CONTEXT && process.argv.length < 3)) {
  const live = process.argv.includes('--live'), where = process.argv.slice(2).find(a => a !== '--live'), it = live ? null : await helper(), keep = process.env.RELEASED_DIR || join(ROOT, '.build/released');
  const { code, text } = await run(ROOT, { TEST_RUNNER_RELEASED: live ? 'live' : 'here' }, 'xcodebuild', told({ where, keep, ...it }), false, line => { if (isNews(line)) console.log(line); }); it?.close();
  // Nothing found to run, or all of it skipped, also ends well as far as Xcode is concerned.
  const passed = text.split('\n').filter(l => /^test case .* passed\b/i.test(l)).length; if (!code && passed < 2) console.log(`Only ${passed} of the two tests passed`);
  process.exit(code || (passed < 2 ? 1 : 0));
}
