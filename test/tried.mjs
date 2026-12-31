// The page at /try, opened in the browser for tests (browser.mjs): how somebody plays on it, and what it says then.
import { createTry } from '../edge/try.mjs';
import { visit } from './browser.mjs';

/** Where the visitor comes from. Cloudflare adds that to every ask, and it's made up here. */
export const HERE = '203.0.113.77', TRY = 'https://detour.example/try';
/** `send` has everything the page asks answered, as a front does. */
export const open = (send, { from = HERE, lang = 'en-US,en;q=0.9', url = TRY, ...options } = {}) => visit(url, { send, headers: { 'accept-language': lang, 'cf-connecting-ip': from }, ...options });
/** The door by itself, with somebody behind it who gives the answers. */
export const door = (play, more) => createTry({ calm: async () => true, play, reads: async () => 'adaption', ...more });

export const chip = (page, id) => page.by('tricks').elements.find(b => b.attributes.value === id);
export const isOver = page => !page.by('another').hidden;
/** One from the list, by its number, or `{ says }` in their own words. It waits until that was all of it. */
export async function start(page, one) { if (one.says === undefined) return page.click(chip(page, one)); await page.type(page.by('says'), one.says); return page.click(page.by('read')); }
export async function play(page, one) { await start(page, one); await page.until(() => isOver(page)); return board(page); }
export async function back(page) { await page.click(page.by('another')); await page.until(() => page.by('list').isShown); }

const texts = (e, tag) => e.all.filter(x => x.tag === tag).map(x => x.textContent);
/** What the board of a trick says, part by part. */
export const board = page => ({
  paint: page.all.find(e => e.tag === 'html').className, lines: texts(page.by('sign'), 'text'), spoken: page.by('spoken').textContent,
  ...Object.fromEntries([['quote', 'quote'], ['had', 'stood']].flatMap(([name, id]) => page.by(id).isShown ? [[name, page.by(id).textContent]] : [])),
  tries: page.by('steps').elements.map(li => ({ tag: li.elements[0].textContent, did: texts(li, 'strong')[0], why: li.elements.filter(e => e.tag === 'p').map(p => (typeof p.nodes[0] === 'string' ? p.nodes[0] : '').trim()), rules: texts(li, 'code'), heard: texts(li, 'pre').map(t => JSON.parse(t)), where: li.all.filter(e => e.tag === 'p' && e.parent.tag === 'details').map(e => e.textContent) })),
  text: page.by('after').textContent, slow: page.by('slow').textContent, buttons: ['again', 'another'].filter(id => page.by(id).isShown),
});
