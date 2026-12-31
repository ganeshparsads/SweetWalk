// The copy of the app that `npm run test:released` tries, which is built like the one Apple gets: whom it knows, and which address opens it.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { told } from './released.mjs';

const read = file => readFileSync(new URL(`../${file}`, import.meta.url), 'utf8');

test('the copy of the app that is tried knows no real address, so nothing real can be ordered with it', () => {
  // Every setting there is in the app's own list gets a word, so none of the real ones in ios/Local.xcconfig is left in it.
  const words = told({ keep: '/somewhere', at: '127.0.0.1:1234', runnerKey: 'A KEY' }), settings = [...read('ios/SweetWalk.xcconfig').matchAll(/^(SWEETWALK_\w+) =/gm)].map(m => m[1]); assert.ok(settings.length > 4);
  assert.deepEqual(words.filter(w => w.startsWith('SWEETWALK_')).sort(), settings.map(s => `${s}=${{ SWEETWALK_RUNNER: '127.0.0.1:1234', SWEETWALK_RUNNER_KEY: 'A KEY' }[s] ?? ''}`).sort());
});
test('sweetwalk://practice finds the app, which is the only address that does', () => {
  const [, all] = /<key>CFBundleURLTypes<\/key>\s*<array>([^]*?)<\/array>\s*<key>CFBundleVersion/.exec(read('ios/SweetWalk/Info.plist')); assert.deepEqual([...all.matchAll(/<key>CFBundleURLSchemes<\/key>\s*<array>([^]*?)<\/array>/g)].map(m => m[1].trim()), ['<string>sweetwalk</string>']);
  assert.match(read('ios/SweetWalk/Screens/RootView.swift'), /\.onOpenURL \{.*Stall\.isPractice\(/); assert.ok(read('ios/SweetWalkUITests/ReleasedTests.swift').includes('"sweetwalk://practice"'));
});
