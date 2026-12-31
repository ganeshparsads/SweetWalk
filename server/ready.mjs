// What our server still lacks before an app that leads to it may go to Apple for the App Store. The server says it itself (edge/inside.mjs), and so does whoever puts it in place (edge/cloud.mjs), so nobody has to remember it.
// Nobody hears what a setting is, only which one is missing.
import { SHOPS } from './till.mjs';

/** A name on the web that nobody can own, so a shop there is a made-up one. */
export const isMadeUp = shop => /^[a-z\d-]+(\.[a-z\d-]+)*\.example$/.test(shop);
/** Every shop that's paid with test money has to be a made-up one, where people practice. At a real one somebody would be told that they've paid, and nobody would make their food. */
export const areMadeUp = (shops = SHOPS) => [...shops].every(isMadeUp);
export const LACKS = {
  contact: 'nobody can write to us, so there is no page at /support (CONTACT)',
  account: "deleting an account doesn't end it at Apple (SIGN_KEY, SIGN_KEY_ID and APPLE_TEAM)",
  practice: "practice is closed, and that's how Apple's reviewer sees an order through (SQUARE_TEST_KEY, with MONEY on test money)",
  shops: 'test money is taken at a shop that is not a made-up one (server/till.mjs)',
};
/** `contact`, `account` and `practice` are whether those are in place. */
export function readiness({ contact, account, practice, shops = SHOPS }) {
  const fine = { contact, account, practice, shops: areMadeUp(shops) }, lacks = Object.keys(LACKS).filter(name => fine[name] !== true); return { ready: !lacks.length, lacks };
}
