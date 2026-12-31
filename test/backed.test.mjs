// The same cases the phone is tested on.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { objection } from '../agent/backed.mjs';

const { cases } = JSON.parse(readFileSync(new URL('../shared/backed-cases.json', import.meta.url), 'utf8'));
for (const c of cases) test(`a sentence about a place: ${c.name}`, () => assert.equal(objection(c), c.no ?? null));
