// The same way to a SQLite that an object at Cloudflare has, with a file or this computer's memory under it. So the order book is one book, wherever it's kept.
import { chmodSync } from 'node:fs';
import { DatabaseSync } from 'node:sqlite';

/** `sync` is how sure it has to be that something is on the disk before it goes on: NORMAL outlives this program, FULL outlives the whole computer. */
export function createDisk(path = ':memory:', sync = 'NORMAL') {
  const db = new DatabaseSync(path); let deep = 0; if (path !== ':memory:') { chmodSync(path, 0o600); db.exec(`PRAGMA journal_mode = WAL; PRAGMA synchronous = ${sync}`); }
  return {
    sql: { exec: (q, ...v) => { const rows = db.prepare(q).all(...v); return { toArray: () => rows }; } },
    /** All of it or nothing. One inside another counts on its own, as it does at Cloudflare. */
    transactionSync(work) {
      const mark = `step${deep}`; db.exec(deep++ ? `SAVEPOINT ${mark}` : 'BEGIN IMMEDIATE');
      try { const r = work(); db.exec(--deep ? `RELEASE ${mark}` : 'COMMIT'); return r; } catch (e) { db.exec(--deep ? `ROLLBACK TO ${mark}; RELEASE ${mark}` : 'ROLLBACK'); throw e; }
    },
    db, close: () => db.close(),
  };
}
