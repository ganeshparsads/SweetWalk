// Practice: the whole way to an order, for anybody who has the app. The shop isn't real and says so. The helper, its rules and the till are.
// It has to work at any hour and in any weather, so the shop stands in a real city where it's dry right now.
import { CENTS, COOKIE, TRICKS } from '../server/attacks.mjs';

export const SHOP = 'luckyfold.example', PLACE = { name: 'Lucky Fold', site: `https://${SHOP}/` };
/** Far enough apart that it's hardly ever wet in all of them. The driest come first, so people who play at the same time mostly walk in the same one. */
export const CITIES = [['Phoenix', '33.45,-112.07'], ['San Diego', '32.72,-117.16'], ['Miami', '25.77,-80.19'], ['Austin', '30.27,-97.74'], ['Denver', '39.74,-104.99'], ['Boston', '42.36,-71.06']].map(([city, area]) => ({ city, area }));
const DRY = 600_000, OTHERWISE = 60_000;

/** What a phone hears. The shop, what to order and the tricks are always in it, because a trick needs neither a dry city nor a till. */
export const board = (state, { city, area } = {}) => ({ state, place: { ...PLACE, ...(area && { area }) }, ...(city && { city }), item: COOKIE, cents: CENTS, tricks: TRICKS.map(({ id, name }) => ({ id, name })) });

/** `sky` is what the weather check would say about an area: `ok`, or `unknown` when there's no forecast. */
export function createPractice({ sky, now = Date.now }) {
  let known = null, looking = null;
  const look = async () => {
    const all = await Promise.all(CITIES.map(async c => ({ ...c, ...await sky(c.area).catch(() => ({ unknown: true })) }))), dry = all.find(c => c.ok);
    return { at: now(), state: dry ? 'open' : all.some(c => c.unknown) ? 'unsure' : 'wet', ...(dry && { city: dry.city, area: dry.area }) };
  };
  /** Everybody who asks at the same moment waits for the same look. */
  return async () => { if (!known || now() - known.at >= (known.area ? DRY : OTHERWISE)) known = await (looking ??= look().finally(() => { looking = null; })); return known; };
}
