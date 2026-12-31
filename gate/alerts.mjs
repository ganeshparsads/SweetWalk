// Writes down every attempt that was stopped, and tells the owner. It sits beside the gate and the order book, never inside the helper, so a helper that's been tricked can't skip it, switch it off or see it.
import { attempt, level } from './attempt.mjs';
import { compose, due, kindOf, sample } from './report.mjs';
import { WHY, whyOf } from './unsent.mjs';

const ROOM = 500;   // lines waiting to be written while the log is out of reach
const MINUTE = 60_000, HOUR = 60 * MINUTE, DAY = 24 * HOUR, same = (a, b) => a.rule === b.rule && a.what === b.what;

/** `send` takes { subject, text } and throws if it didn't go. Without one, attempts are still written down, and wait. */
export function createAlerts({ journal, send = null, now = Date.now }) {
  let waiting = [], sending = null, reported = null, looked = -Infinity, trial = null;
  const write = () => { while (waiting.length) { try { journal.write(waiting[0], level); } catch { return false; } waiting.shift(); } return true; };
  /** The log is the queue: an email covers every line since the last one that really went. So nothing is lost while it can't be sent, and if we stop between sending and remembering, the owner hears twice and not never. */
  async function deliver() {
    if (!send) return false;
    try {
      const { failures, until } = journal.mailing(), { lines, at } = next(); if (now() < Math.max(until, at)) return false;
      try { await send(compose(lines)); } catch (e) { journal.failed(failures + 1, now() + Math.min(60, 2 ** failures) * MINUTE, whyOf(e)); return false; }   // again in 1, 2, 4 minutes, up to an hour
      journal.emailed({ at: now(), through: lines.at(-1).seq, kinds: [...new Set(lines.map(kindOf))] }); return true;
    } catch { return false; }
  }
  const next = () => { const emails = journal.emails(now() - 30 * DAY), lines = journal.since(emails.at(-1)?.through ?? 0, 1e6); return { lines, at: due(lines, emails, now()) }; };

  /** One email at a time, because each has the container for itself. */
  const alone = work => sending ??= work().finally(() => { sending = null; });
  const attempted = async it => { while (sending) await sending; await alone(async () => { try { await send(sample(now())); it.state = 'went'; try { journal.works(); } catch {} } catch (e) { it.state = 'stuck'; it.why = whyOf(e); } }); };

  const alerts = {
    /** Never throws and never waits, so a broken log can't get in the way of saying no. */
    note(tried) {
      const line = attempt(tried, now()), like = waiting.length >= ROOM ? waiting.findLast(w => same(w, line)) : null;
      // When there's no room, it's counted with one like it. Something new still gets a line of its own.
      if (like) like.times += line.times; else waiting.push(line);
      write();
    },
    /** Sends an email if it's time for one. Only one at a time, however often it's asked. */
    deliver: () => alone(deliver),
    /** Sends a made-up alert right away, to see whether one arrives. The first ask with an `id` begins it, and every ask with the same one hears how far it is. Once it went, what's in the log has no reason to wait any longer. `later` keeps us here until it's over. */
    tries(id, later = () => {}) {
      if (!send) return { state: 'off' }; if (typeof id !== 'string' || !id || id.length > 64) return null;
      if (trial?.id !== id) { if (trial?.state === 'trying') return { state: 'busy' }; trial = { id, state: 'trying' }; later(attempted(trial)); }
      const { state, why } = trial; return { state, ...(why && { why }) };
    },
    waiting: () => waiting.length,
    /** Reads the log back, and says in the log itself when somebody has changed it, once for each place. True when it's whole, and null when it can't be read. */
    check() { try { const bad = journal.inspect(); if (bad && bad !== reported) alerts.note({ what: 'The log of attempts', rule: 'log-changed', input: `Line ${bad} isn't as we wrote it` }); reported = bad; return !bad; } catch { return null; } },
    /** Whether anybody is told, how often in a row that didn't work, and why the last time, if that's known. */
    how() { try { const { failures } = journal.mailing(), why = failures ? journal.unsent() : null; return { on: Boolean(send), failures, ...(Object.hasOwn(WHY, why ?? '') && why !== 'other' && { why }) }; } catch { return { on: Boolean(send), failures: 0 }; } },
    /** Does what's due, and says when there's something to do again. */
    async wake() {
      write(); if (now() - looked >= HOUR) { looked = now(); alerts.check(); } await alerts.deliver();
      const tidied = journal.tidy(level), mail = send ? Math.max(journal.mailing().until, next().at) : Infinity, soonest = Math.min(tidied ?? Infinity, mail, waiting.length ? now() + MINUTE : Infinity); return soonest === Infinity ? null : soonest;
    },
  };
  return alerts;
}
