// What somebody typed never leaves this program. When a model is asked about a place, it hears what kind of thing they're after, in one of the kinds in shared/note.json.
// This is the only list that turns typed words into a kind. What isn't on it is something to eat or somewhere, and that's all anybody hears.
import note from '../shared/note.json' with { type: 'json' };
import { namesFood } from './menu.mjs';

export const EATING = 'something to eat', GOING = 'somewhere', SEEING = 'seeing someone';
/** What the phone says instead of a person's name. */
const VISIT = 'a visit';
/** Each kind is called by its own name too, and an s at the end makes no difference. */
const ALSO = {
  bakery: 'bakeries, bun, pastry, pastries, croissant, cake, pie, bread, donut, doughnut, cookie, scone, muffin, bagel, something sweet', coffee: 'espresso, latte, cappuccino, cortado, flat white, cold brew', tea: 'chai, matcha, boba', breakfast: 'brunch, pancake, waffle, omelet, omelette',
  sandwiches: 'sandwich, panini, banh mi, hoagie', soup: 'broth, chowder, something warm', noodles: 'noodle, ramen, pho, udon, soba, lo mein, pad thai', dumplings: 'dumpling, gyoza, wonton, bao, pierogi, momo', pizza: 'calzone', tacos: 'taco, burrito, quesadilla', burgers: 'burger, cheeseburger, hamburger',
  sushi: 'sashimi, nigiri', curry: 'curries, masala, tikka, biryani', 'ice cream': 'gelato, sorbet, frozen yogurt, frozen custard, something cold', chocolate: 'truffles, cocoa', groceries: 'grocery, supermarket, corner store', 'farmers market': 'farm stand',
  park: 'picnic', garden: 'arboretum', trail: 'hike, hiking, woods, forest', water: 'river, lake, pond, creek, canal, harbor, waterfront', view: 'overlook, lookout, sunset, skyline', beach: 'shore', playground: 'swings', 'dog park': 'dog run',
  climbing: 'climb, climbing wall, bouldering', yoga: 'pilates', dancing: 'dance, ballet', swimming: 'swim, pool', skating: 'skate, skatepark, ice rink', 'ball games': 'ball game, basketball, soccer, football, tennis, pickleball, baseball, volleyball', 'live music': 'music, jazz, concert, gig, band',
  movies: 'movie, film, cinema', theater: 'theatre, comedy, improv, opera, musical', art: 'gallery, galleries, painting, mural, sculpture, exhibition', museum: 'planetarium, aquarium', library: 'libraries', bookshop: 'book, bookstore, comics', 'record shop': 'record, record store, vinyl', 'plant shop': 'plant, succulents',
  flowers: 'flower, florist, bouquet', pottery: 'ceramics, clay', arcade: 'pinball, board games', shop: 'store, thrift, clothes, shoes', market: 'bazaar',
};
const plain = s => ` ${s.toLowerCase().normalize('NFD').replace(/\p{M}/gu, '').replace(/[^\p{L}]+/gu, ' ').trim()} `;
/** Longer names first, so the dog park is found before the park. */
const NAMES = note.kinds.flatMap(kind => [kind, ...(ALSO[kind] ?? '').split(', ').filter(Boolean)].map(name => ({ kind, name }))).sort((a, b) => b.name.length - a.name.length);

/** All of them that somebody eats or drinks. */
export const EATEN = NAMES.filter(({ kind }) => kind !== EATING && namesFood(kind)).map(({ name }) => name);

/** The kind that's named first in what they typed. */
export function kindOf(want) {
  if (want === VISIT) return SEEING;
  const words = plain(want), at = ({ name }) => { const i = words.indexOf(` ${name} `); return i < 0 ? words.indexOf(` ${name}s `) : i; };
  const found = NAMES.filter(n => at(n) >= 0).reduce((a, b) => a && at(a) <= at(b) ? a : b, null);
  return found?.kind ?? (namesFood(want) ? EATING : GOING);
}
