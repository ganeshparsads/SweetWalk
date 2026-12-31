// The page for tricks (edge/try.mjs) on this computer: the same door and the same page as at Cloudflare, with the runner that's here behind them. Whoever sits here can play without an account. Nobody else gets to it, because it never listens to the network.
import { BROWSER } from '../agent/sealed.mjs';
import { createTry } from '../edge/try.mjs';
import { nothing } from '../edge/worker.mjs';
import { createFront } from './front.mjs';

const HERE = '127.0.0.1';

/** `desk` counts and `runner` plays, as they do for a phone. `reads` says who reads what somebody writes (edge/board.mjs). */
export function createTries({ desk, runner, reads, now }) {
  const door = createTry({ calm: async () => true, play: (say, from) => desk.visits(say, from, ask => runner.ask(ask, BROWSER)), reads, now });
  return createFront(async request => {
    // Any website can have a name of its own lead to this computer. Then its page would count as this one's, so only the computer's own names do.
    const { host, hostname } = new URL(request.url); if (!['localhost', HERE].includes(hostname)) return nothing();
    // What never leaves the computer has no lock on it, so the browser says http where the door goes by https.
    const headers = new Headers(request.headers); headers.set('cf-connecting-ip', HERE); if (headers.get('origin') === `http://${host}`) headers.set('origin', `https://${host}`);
    return door(new Request(request, { headers }));
  });
}
