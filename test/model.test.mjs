// What a model is asked and how its answer is read, whichever model it is. No model is needed.
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { test } from 'node:test';
import { first, jobs, read } from '../model/job.mjs';

const say = (...tips) => JSON.stringify({ tips });

test('answers are read the same way whatever is wrapped around them', () => {
  const tip = { quote: 'Free guided tours every Sunday.', when: '', thing: 'tours', line: 'Free guided tours every Sunday.', kind: 'story' }, ok = say(tip);
  for (const text of [ok, `\`\`\`json\n${ok}\n\`\`\``, `<think>\n{"tips":[1]}\n</think>\n\n${ok}`, `Here you go: ${ok} Enjoy {this}!`, JSON.stringify([tip])]) assert.equal(read('pick', text)?.tips.length, 1, text);
  assert.deepEqual(read('pick', '[]'), { tips: [] }, 'an empty list means nothing');
  assert.deepEqual(first('{"a":"} \\" {"} {"b":1}'), { a: '} " {' }, 'braces inside words');
  for (const text of ['', 'none', '{"tips":', '{"tips":{}}', say(tip, tip, tip, tip), say({ ...tip, kind: 'deal' }), say({ ...tip, when: 7 }), say({ ...tip, quote: null })]) assert.equal(read('pick', text), null, text);
  const kinds = n => JSON.stringify({ kinds: Array.from({ length: n }, (_, i) => ({ words: `a place ${i}`, search: `place ${i}` })) }), { fewest, most, words } = jobs.open.limits;
  for (let n = 0; n < 8; n++) assert.equal(!!read('open', kinds(n)), n >= fewest && n <= most, `${n} kinds`);
  assert.equal(read('open', kinds(3).replace('a place 1', 'x'.repeat(words + 1))), null, 'too long');
});
test('the question names every field and every kind, and says the limits', () => {
  const { says, out, kinds, limits } = jobs.pick;
  for (const field of Object.keys(out.tips[0])) assert.ok(says.includes(`"${field}"`), field);
  for (const kind of kinds) assert.match(says, new RegExp(`\\b${kind}\\b`), kind);
  assert.ok(says.includes(`${limits.line} characters`) && says.includes('three things at most') && limits.most === 3 && limits.fewest === 0);
  assert.ok(jobs.open.says.includes('three to five') && jobs.open.limits.fewest === 3 && jobs.open.limits.most === 5);
});

test('the phone\'s own model picks from the list, and has no room to write', () => {
  const here = new URL('../ios/SweetWalk/', import.meta.url), at = path => readFileSync(new URL(path, here), 'utf8'), reader = at('Services/Reader.swift');
  const all = readdirSync(here, { recursive: true }).filter(f => f.endsWith('.swift')).map(at).join(''); assert.equal(all.split('LanguageModelSession(').length, 2, 'it\'s asked in one place'); assert.equal(reader.split('.respond(').length, 2);
  assert.match(reader, /\.respond\(to: Venue\.ask\(words\), schema: shape,/); assert.match(reader, /DynamicGenerationSchema\(arrayOf: DynamicGenerationSchema\(name: "Place", anyOf: places\.map\(\\\.name\)\)/);
  assert.doesNotMatch(reader, /@Generable|@Guide|generating:|type: String\.self/, 'a field for words of its own');
});
