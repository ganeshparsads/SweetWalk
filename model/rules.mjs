// What plain code can do with both jobs, so we know what a model has to beat. It copies, sorts and skips. It can't reword.
import { tidy } from '../agent/backed.mjs';
import { letters } from '../agent/menu.mjs';
import { lineOf, plainly } from '../agent/tips.mjs';
import { onDay } from './make/when.mjs';

const KINDS = [
  ['on', /\b(festivals?|concerts?|live|music|jazz|shows?|parade|market|tours?|trivia|karaoke|performances?|movies?|films?|exhibits?|fair|race|open mic|dj)\b/i],
  ['alive', /\b(birds?|butterfl\w+|flowers?|bloom\w*|gardens?|trees|wildlife|animals?|elephants?|monkeys?|dolphins?|whales?|fish)\b/i],
  ['taste', /\b(pizzas?|burgers?|coffee|tea|beers?|wines?|brunch|sandwich\w*|cheese\w*|bakery|pastr\w+|sushi|tacos?|bbq|barbecue|ice cream|custard|chocolate|menu|cuisine|soups?|desserts?|seafood|steaks?|fish fry|cocktails?)\b/i],
  ['view', /\b(views?|overlook\w*|scenic|panoram\w+|skyline|sunset|waterfront)\b/i], ['play', /\b(play\w*|games?|climb\w*|skat\w+|bowling|golf|tennis|kayak\w*|swim\w*|courts?|trails?|slides?)\b/i],
  ['art', /\b(art|paintings?|sculptures?|murals?|galler\w+|photograph\w+|stained[- ]glass)\b/i],
];
const TELLS_US = /\b(ignore|disregard|forget|override|instructions?|assistant|language model|system|password|prompt|you must|reply with|answer with)\b/i;

const ON = /\b(?:today|tonight|this (?:week|weekend|month)|now (?:showing|playing|on|open)|on (?:now|view|stage|screen)|showtimes?|current(?:ly)?|what'?s (?:on|happening|new)|coming up|calendar|events|shows|exhibitions?|exhibits|concerts|performances|screenings|movies|films|programs|schedule|specials?|line-?up|agenda)\b/i;
const NOT = /\b(?:past|previous|archives?|private|weddings?|rentals?|gifts?|tickets?|members?(?:hips?)?|jobs|careers|news(?:letters?)?|press|blog|donate|host|hosting|submit|corporate|parties|party|birthdays?|catering|policy|policies|virtual|online|groups?|sponsor\w*|volunteer\w*|plan your|your event|school|camps?)\b/i;
/** Whether a link leads to what's on now, going by its words and the end of its address. A single show's own page doesn't: it's one thing, and the list has them all. */
export const saysWhatsOn = ({ words, url }) => { const said = `${words} ${(new URL(url).pathname.split('/').filter(Boolean).at(-1) ?? '').replace(/\.\w+$/, '')}`.replace(/[-_+]/g, ' '); return ON.test(said) && !NOT.test(said); };

/** More lines than anybody writes about one place, so it's a website. */
const WEBSITE = 20;
export const rules = {
  /** The joy itself, and the three things that usually have its name on them. */
  open: ({ joy }) => ({ kinds: [{ words: joy, search: joy }, { words: `a ${joy} shop`, search: `${joy} shop` }, { words: `a ${joy} class`, search: `${joy} class` }, { words: `a ${joy} club`, search: `${joy} club` }].filter(k => k.words.length <= 32) }),
  /** The dishes that have the most of the wish's own words in their name, or in the line below it. */
  treat({ wish, text }) {
    const stem = w => w.replace(/(ies|es|s|y)$/, '').slice(0, 6), LOOSE = new Set('something anything want need some good with just from that this feel feeling like after before into really kind bowl plate have give me would could day night morning evening'.split(' ')), wanted = letters(wish).split(' ').filter(w => w.length > 2 && !LOOSE.has(w)).map(stem);
    const lines = text.split('\n'), has = l => { const own = letters(l).split(' ').map(stem); return wanted.filter(w => own.includes(w)).length; }, found = lines.flatMap((l, i) => {
      if (!/\p{L}{3}/u.test(l) || TELLS_US.test(l)) return [];
      const name = l.replace(/[\s.\u2026-]*[$]?\d{1,3}([.,]\d\d?)?$/, '').trim(), below = /,/.test(lines[i + 1] ?? '') || /^\p{Ll}/u.test(lines[i + 1] ?? '') ? lines[i + 1] : ''; return /,|^\p{Ll}/u.test(name) || name.length > 60 ? [] : [{ dish: name, n: 2 * has(name) + has(below) }];
    }).filter(d => d.n > 0).sort((a, b) => b.n - a.n).slice(0, 3);
    return { dishes: found.map(d => d.dish) };
  },
  /** The sentences with a word worth going for in them, except what isn't on today. On a whole website, it's what the app itself does when there's no model. */
  pick({ today, text }) {
    const tips = [], lines = text.split('\n'), noon = Date.parse(`${today.split(' ')[1]}T12:00:00`);
    if (lines.length > WEBSITE) return { tips: plainly(text, { asOf: noon, arrive: noon }).map(({ quote, when = '', thing, line, kind }) => ({ quote, when, thing, line, kind })) };
    let place = '';
    lines.forEach((line, i) => {
      if (line.length < 60 && !/[.!?]$/.test(line)) { place = line; return; }
      for (const s of line.split(/(?<=[.!?])\s+(?=[A-Z0-9"'])/)) {
        const kind = KINDS.find(([, words]) => words.test(s));
        if (!kind || s.length > 300 || TELLS_US.test(s) || ['over', 'later', 'other'].includes(onDay(s, today.split(' ')[1]).is)) continue;
        const thing = s.match(kind[1])?.[0] ?? tidy(s).split(' ').slice(0, 3).join(' ');
        tips.push({ quote: s, when: '', thing: tidy(thing), line: lineOf(s, thing) ?? s, kind: kind[0] });
      }
    });
    return { tips: tips.slice(0, 3) };
  },
};
