// The same three trips `npm test` runs, with real Swytchcode calls instead of its offline tester.
// Someone has to be signed in (npx swy login). It takes 29 of the month's calls, because a stopped call is never sent, and one that's sent again counts once.
// When both go well, what Swytchcode answered is kept, and `npm test` holds the offline tester to it.
import { writeFileSync } from 'node:fs';
import test, { after } from 'node:test';
import { keep } from '../test/heard.mjs';
import { SCENES } from '../test/scenes.mjs';

const trips = {};
for (const [name, scene] of Object.entries(SCENES)) test(name, async () => { const heard = []; await scene(true, heard); trips[name] = keep(heard); });
after(() => {
  if (Object.keys(trips).length === Object.keys(SCENES).length) writeFileSync(new URL('../test/fixtures/heard.json', import.meta.url), `${JSON.stringify({ day: new Date().toLocaleDateString('en-CA'), trips }, null, 1)}\n`);
});
