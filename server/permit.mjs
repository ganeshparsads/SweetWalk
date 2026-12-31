// A yes given in advance: the helper may order by itself, up to so much an order, until a day that stands in it. It's signed on their phone like every yes, and shared/permit.json has some that both ends have to agree on, and some that both have to refuse.
// It isn't a yes to any order. Each order under it still has one of its own, signed for exactly that order, which names this one (`under`, yes.mjs). Nobody can read one for the other: this text has no trip, no shop and no price, and `to` says what it is.
import { EARLY, isId, isTime, purseFrom, signer, write } from './yes.mjs';

/** How long one is good for, and the least and the most it can be for, in whole dollars. Swytchcode has the two amounts in a rule of its own, and test/permit.test.mjs holds them together. */
export const STAYS = 30 * 86_400_000, EACH = { least: 500, most: 2500 };
/** One that's turned on, and the word that turns off whatever was on until then. */
const ON = { at: isTime, each: n => Number.isInteger(n) && n >= EACH.least && n <= EACH.most && n % 100 === 0, to: v => v === 'advance', until: isTime, v: v => v === 1, yes: isId }, OFF = { at: isTime, off: isId, to: v => v === 'advance', v: v => v === 1 };

/** What a signed text says about ordering in advance, or null if it's something else. There's one way to write it, and none that lasts longer than it may. */
export function read(say) {
  let said; try { said = JSON.parse(say); } catch { return null; } if (said === null || typeof said !== 'object') return null;
  const shape = Object.hasOwn(said, 'off') ? OFF : ON, lasts = shape === OFF ? 1 : Date.parse(said.until) - Date.parse(said.at);
  return Object.keys(said).length === Object.keys(shape).length && Object.entries(shape).every(([k, fits]) => fits(said[k])) && write(said) === say && lasts > 0 && lasts <= STAYS ? said : null;
}
/** What it says and whose it is, or null when nobody signed that. One is turned on right now or not at all, so an old one that somebody kept says nothing. Turned off is turned off, however long the word was on its way. */
export function check(proof, now) {
  const pub = signer(proof), said = pub && read(proof.say); if (!said) return null; const ahead = Date.parse(said.at) - now;
  return ahead > EARLY || (!said.off && ahead < -EARLY) ? null : { ...said, purse: purseFrom(pub) };
}
