// How a line on the receipt says what was asked for. The runner writes most of them and the desk a few (server/desk.mjs), and the phone has the words for all of them in its own language.
export const TABLE = 'a table';
export const dollars = cents => `$${(cents / 100).toFixed(2)}`;
/** "dumplings", "a fortune cookie twice", "dumplings and a milk bun" */
export const list = all => { const each = [...new Set(all)].map(x => { const n = all.filter(y => y === x).length; return n < 2 ? x : `${x} ${n === 2 ? 'twice' : `${n} times`}`; }); return each.length < 2 ? each.join('') : `${each.slice(0, -1).join(', ')} and ${each.at(-1)}`; };
/** "a table for 2", "a spot at Folding night" */
export const held = ({ what, party }) => what === TABLE ? `a table for ${party}` : `a spot at ${what}`;
/** "Order dumplings for $9.50", and without the price where there isn't one. */
export const ordered = (items, cents) => `Order ${list(items)}${cents ? ` for ${dollars(cents)}` : ''}`;
/** One that nobody tapped for says so, wherever it's written down. */
export const orderedAs = ({ items, cents, alone = false }) => `${ordered(items, cents)}${alone ? ' by itself' : ''}`;
