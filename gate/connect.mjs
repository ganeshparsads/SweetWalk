// Connects the emails about what was stopped, as far as a program can. Two things only a person can do: make a Gmail account that holds nothing, and agree at Google. docs/alerts.md has all of it.
//   npm run alerts                             shows the email for an attempt that really was blocked, and what's left to do. It sends nothing and asks nobody
//   npm run alerts -- --to ADDRESS             puts the rules for sending in a workspace of their own, opens Google's page, and sends ADDRESS a test. --again when it has been tried before
//   npm run alerts -- --to ADDRESS --live      connects the account for the server too, gives the server at Cloudflare its key and the address, puts it in place again, and has it send a test
// It stops at the first thing that's missing, and says what that is. No key passes through here: you paste it into Cloudflare's own program.
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { ATTACKS } from '../server/attacks.mjs';
import { attack } from '../test/attacks.mjs';
import { SERVER, address } from './email.mjs';
import { compose } from './report.mjs';
import { putRules, signedIn } from './rules.mjs';
import { BIN, ROOT } from './swy.mjs';

export const WORKSPACE = 'sweet-walk-mail', MAIL = `${ROOT}mail`;
const USE = 'npm run alerts                            shows the email, and sends nothing\nnpm run alerts -- --to ADDRESS            connects Gmail and sends a test. Add --again when it has been tried before\nnpm run alerts -- --to ADDRESS --live     lets the server send, and has it send a test';
/** What's left for a person, in order. */
export const STEPS = [
  "Make a new Gmail account that holds nothing and is used for nothing else. The emails come from it. Swytchcode's way to Gmail asks for the whole mailbox, though all it's used for here is sending.",
  'Run `npx swy login`, and then `npm run alerts -- --to ADDRESS`, with the address the emails should go to. Google\'s page opens: sign in there with the new account, and agree. A test arrives.',
  `Make a key at Swytchcode for the workspace ${WORKSPACE}, and run \`npm run alerts -- --to ADDRESS --live\`. Google's page opens once more, for the server this time, and then it asks for the key. This has to be the computer that put the server at Cloudflare.`,
];

/** The email for an attempt that really was blocked: a hostile page asks for an $18 candle, the rules we ship say no, and this is what the log says of it. Nothing of it leaves this computer. */
export async function sample() { const [candle] = ATTACKS, { log, did } = await attack(candle); if (did.length || !log.length) throw new Error("That attempt wasn't blocked, so there's nothing to show"); return compose(log); }

/** Runs another program where somebody can see it and answer it. */
const beside = (program, args, { cwd = ROOT, env = process.env } = {}) => spawnSync(program, args, { cwd, env, stdio: 'inherit' }).status === 0;

/** Connects the account and sends the test. Answers with what's missing, or with nothing. */
export function connect({ to, again = false, say = console.log, run = beside, rules = putRules }) {
  const put = rules({ name: WORKSPACE, again, root: MAIL, say }); if (!put.ok) return put.why; say(`The workspace "${WORKSPACE}" may send an email and nothing else.`);
  if (!run(BIN, ['workspace', 'use', WORKSPACE], { cwd: MAIL, env: signedIn })) return `The folder mail/ couldn't be joined to the workspace "${WORKSPACE}". Run this again with --again.`;
  say("\nGoogle's page opens now. Sign in there with the new, empty account. It will say that Swytchcode may read and change everything in that mailbox, which is why nothing else should be in it.\n");
  if (!run(BIN, ['auth', 'connect', 'gmail'], { cwd: MAIL, env: signedIn })) return "Gmail isn't connected: Google's page didn't end with a yes. Run this again with --again when you're ready to.";
  if (!run(process.execPath, ['--no-warnings', `${ROOT}gate/try-alert.mjs`], { env: { ...signedIn, ALERT_TO: to } })) return "Gmail is connected, but the test didn't go. `npx swy auth status` in mail/ says how the connection is.";
  return null;
}
/** Gives the server what it needs to send, and has it try. The account that was connected for the test before is only on this computer, so the server gets one that's connected under its own name (email.mjs). `cloud` is edge/open.mjs, which knows whose server it is. */
export async function live({ to, say = console.log, run = beside, cloud = () => import('../edge/open.mjs') }) {
  const { NAME, made, wrangler } = await cloud(); if (!made().cloud) return "There's no server at Cloudflare that was put there from here. Run this on the computer that did.";
  say("Google's page opens once more. Agree with the same account: this one is for the server, because the first is only on this computer.\n");
  if (!run(BIN, ['auth', 'connect', 'gmail', '--tenant', SERVER], { cwd: MAIL, env: signedIn })) return "The server has no Gmail account to send from: Google's page didn't end with a yes. Run this again when you're ready to.";
  say(`Paste the key for the workspace ${WORKSPACE}, and not the one the runner has. Nobody sees it but Cloudflare.\n`);
  if (!run('npx', ['--yes', 'wrangler@4.177.0', 'secret', 'put', 'MAIL_TOKEN', '--name', NAME])) return "Cloudflare didn't take the key. Is somebody signed in there? `npx wrangler@4.177.0 login`, and then this again.";
  if (!wrangler(['secret', 'put', 'ALERT_TO', '--name', NAME], { may: true, input: to }).ok) return "Cloudflare has the key and didn't take the address. Run this again.";
  if (!run(process.execPath, ['--no-warnings', `${ROOT}edge/cloud.mjs`])) return 'Cloudflare has both, and the server that runs there is still the one from before. `node edge/cloud.mjs` says why.';
  if (!run(process.execPath, ['--no-warnings', `${ROOT}edge/cloud.mjs`, '--alert'])) return "The server has everything, and its test didn't go. It says why above. `node edge/cloud.mjs --alert` tries again.";
  return null;
}

export async function main(args, { say = console.log, ...how } = {}) {
  const at = args.indexOf('--to'), to = at < 0 ? null : args[at + 1], rest = args.filter((_, i) => at < 0 || (i !== at && i !== at + 1)); if (rest.some(a => !['--again', '--live'].includes(a)) || (rest.length && at < 0)) { say(USE); return 2; }
  if (at < 0) {
    const { subject, text } = await sample(); say(`This is the email for an attempt that was blocked just now. A made-up shop's website told the helper to order an $18 candle. Nothing was sent.\n\nSubject: ${subject}\n\n${text}\nTo get them for real:\n\n${STEPS.map((s, i) => `${i + 1}. ${s}`).join('\n')}`); return 0;
  }
  try { address(to); } catch { say(`${to ? `"${to}"` : 'Nothing'} is no email address. Put yours behind --to.`); return 2; }
  const wrong = rest.includes('--live') ? await live({ to, say, ...how }) : connect({ to, again: rest.includes('--again'), say, ...how }); if (wrong) { say(wrong); return 1; }
  say(rest.includes('--live') ? '\nEmails are on: the server sent one just now. `node edge/cloud.mjs --log` says whether the last one got through.' : `\nLook in the inbox, and in spam. When the test is there, one thing is left:\n${STEPS[2]}`); return 0;
}
if (process.argv[1] === fileURLToPath(import.meta.url)) process.exitCode = await main(process.argv.slice(2));
