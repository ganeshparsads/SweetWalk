// What goes into Apple's forms is in docs/store.md. Apple cuts off or refuses what's too long.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const root = new URL('../', import.meta.url), read = path => readFileSync(new URL(path, root), 'utf8'), page = read('docs/store.md');
const part = (title, from = page) => { const at = from.indexOf(`\n${title}\n`); assert.ok(at >= 0, title); const rest = from.slice(at + title.length + 2), level = title.match(/^#+/)[0].length, end = rest.search(new RegExp(`\\n#{1,${level}} `)); return end < 0 ? rest : rest.slice(0, end); };
const blocks = text => [...text.matchAll(/```text\n([\s\S]*?)\n```/g)].map(m => m[1]), first = title => blocks(part(title))[0];
const FIELDS = { name: first('### Name'), subtitle: first('### Subtitle'), promo: first('### Promotional text'), keywords: first('### Keywords'), description: first('### Description'), notes: first('## Notes for the reviewer') };

test('every field is as long as Apple takes it, and no longer, and the name is the one on the phone', () => {
  const most = { name: 30, subtitle: 30, promo: 170, keywords: 100, description: 4000, notes: 4000 };
  for (const [field, text] of Object.entries(FIELDS)) { assert.ok(text?.trim(), field); assert.ok(Buffer.byteLength(text) <= most[field], `${field} is ${Buffer.byteLength(text)} of ${most[field]} bytes`); }
  const later = blocks(part('### Description'))[1]; assert.match(later, /Square/); assert.ok(Buffer.byteLength(FIELDS.description) + Buffer.byteLength(later) + 2 <= most.description, 'and so it is with the lines for later in it'); assert.match(read('ios/project.yml'), new RegExp(`CFBundleDisplayName: ${FIELDS.name}\\n`));
});
