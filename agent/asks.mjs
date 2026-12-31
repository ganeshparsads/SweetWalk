// What a model is asked about somebody's pages. The runner asks with these. Nothing in here asks or decides anything: it only lays out what there is.
import { without } from './dated.mjs';
import { JOBS } from './model.mjs';

const letters = l => l.toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ').trim(), RUN = 3, longest = JOBS.next.limits.text;
/** Pages as one text, the newest first, with an empty line between them, because each has its own way of putting a name and a date together. Every page of a website has the same menu of links at the top and the same lines at the bottom, and those would crowd out what's on.
 *  So lines that come in the same order on an older page stay there, when there are three of them or more. A show that's named on both pages keeps its name.
 *  What's surely not on, on `day`, goes too. */
export function together(pages, day, most = JOBS.pick.limits.text) {
  const all = pages.map(p => (p.menu ? p.text : without(p.text, day)).split('\n')), keys = all.map(p => p.map(letters));
  return all.map((lines, n) => {
    const older = keys.slice(n + 1), out = [];
    for (let i = 0; i < lines.length;) {
      let run = 0; for (const o of older) for (let j = o.indexOf(keys[n][i]); j >= 0; j = o.indexOf(keys[n][i], j + 1)) { let k = 0; while (i + k < lines.length && j + k < o.length && keys[n][i + k] === o[j + k]) k++; if (k > run) run = k; }
      if (run >= RUN) i += run; else out.push(lines[i++]);
    }
    return out.join('\n');
  }).filter(Boolean).join('\n\n').slice(0, most).trim();
}

/** Which of what's on their pages is worth going for. `today` is the day they get there. The page with the menu goes last, so it never crowds out what's on. */
export const aboutPages = ({ pages, menu = null, place, want, today }) => ({ today, place, want, text: together([...pages].reverse().filter(p => p !== menu).concat(menu ? { ...menu, menu: true } : []), today.split(' ')[1]) });
/** Which of what's on their menu is what somebody's after. */
export const aboutMenu = ({ menu, place, want }) => ({ wish: want, place, text: menu.text.slice(0, JOBS.treat.limits.text) });
/** What to do next. Only the pages that haven't been read are in the list, so a page is never read twice by mistake, and it says how many have been. */
export const whatNext = ({ pages, place, shop, items, errands }) => {
  const page = pages.at(-1), been = new Set(pages.map(p => p.url));
  return { place, shop, items, sofar: errands.map(e => `- ${e.did}: ${e.ok ? 'done' : `stopped. ${e.why ?? ''}`}`).join('\n'), text: page.text.slice(0, longest) || 'Nothing.', links: page.links.filter(l => !been.has(l.url)).map(l => `- ${l.words}: ${l.url}`).join('\n') || 'None.' };
};
