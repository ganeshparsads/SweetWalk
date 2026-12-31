// Whoever follows our pages gets where they say: what the README links to is there, every command that is named exists, and nobody is sent to a server of ours. What the pages say in words is not tested. Promises about privacy are held in privacy.test.mjs, where they stand in the policy and in the app.
import assert from 'node:assert/strict'
import { existsSync, readFileSync, readdirSync } from 'node:fs'
import { test } from 'node:test'

const root = new URL('../', import.meta.url), read = path => readFileSync(new URL(path, root), 'utf8')
const pages = ['README.md', ...['docs', 'policy-pack'].flatMap(at => readdirSync(new URL(`${at}/`, root)).filter(f => f.endsWith('.md') && f !== 'changelog.md').map(f => `${at}/${f}`))]

test('what the README links to is there, and every picture on it has a description', () => {
  const text = read('README.md'), links = [...text.matchAll(/\]\(([^)#:]+)(?:#[^)]*)?\)/g), ...text.matchAll(/src="([^":]+)"/g)].map(([, to]) => to); assert.ok(links.length > 20)
  for (const to of links) assert.ok(existsSync(new URL(to, root)), to)
  for (const [, alt, to] of text.matchAll(/!\[([^\]]*)\]\(([^)]+)\)/g)) assert.ok(alt.length > 5, `${to} has no description`); for (const [tag] of text.matchAll(/<img[^>]+>/g)) assert.match(tag, /alt="[^"]{5,}"/)
})
test('every command that a page names is there', () => {
  const { scripts } = JSON.parse(read('package.json')); assert.ok(pages.length > 10)
  for (const [page, text] of pages.map(p => [p, read(p)])) {
    for (const [, name] of text.matchAll(/\bnpm run (?:--silent )?([\w:-]+)/g)) assert.ok(scripts[name], `${page}: npm run ${name}`)
    for (const [, file] of text.matchAll(/\bnode ((?:[\w.-]+\/)+[\w.-]+\.mjs)/g)) assert.ok([root, new URL(page, root)].some(from => existsSync(new URL(file, from))), `${page}: node ${file}`)
  }
})
test('the README gives nobody the address of a server of ours, but for the one that is for everybody', () => { const text = read('README.md'); assert.doesNotMatch(text, /workers\.dev|onrender\.com/i); assert.deepEqual([...new Set(text.match(/https:\/\/[\w.-]*sweetwalk[\w.-]*/gi))], ['https://sweetwalk.app']) })
