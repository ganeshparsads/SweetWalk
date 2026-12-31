// Sends the owner one made-up alert from this computer, to see that email works. docs/alerts.md says what it needs first. It says nothing about the server, which has an account of its own to send from: node edge/cloud.mjs --alert
//   ALERT_TO=you@your.domain node gate/try-alert.mjs
import { fromEnv } from './email.mjs';
import { sample } from './report.mjs';
import { WHY, whyOf } from './unsent.mjs';

const send = fromEnv(process.env); if (!send) { console.log('Set ALERT_TO to the address alerts should go to.'); process.exit(1); }
try { await send(sample(Date.now())); console.log('Gmail took it. Look in the inbox, and in spam.'); } catch (e) { console.log(`It didn't go. ${WHY[whyOf(e)]}`); process.exit(1); }
