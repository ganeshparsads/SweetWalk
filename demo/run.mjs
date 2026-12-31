// npm run demo              our whole server in about ten seconds, on this computer only. No key and no network
// npm run demo -- --slow    waits between the steps, to film it or talk over it
import { setTimeout as wait } from 'node:timers/promises';
import { show } from './show.mjs';

const slow = process.argv.includes('--slow'), wrong = await show({ say: line => console.log(line), slowly: () => slow ? wait(2500) : null });
console.log(wrong ? `✖ ${wrong} of the steps didn't go as they should` : '✔ Everything went as it should. The shop sold only what somebody said yes to.'); process.exitCode = wrong ? 1 : 0;
