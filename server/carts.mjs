// An order at a real restaurant that sells through Square: a cart that the till has made there, and the page where they pay for it. It goes through the same entry in the book as an order at the practice shop, from the same signed yes, and it stops at the same rules.
// What's different is what we get to know. The practice shop is ours, so Square tells us what became of an order. Here Square gives us a page and never another word: not whether anybody paid, not when it's ready, not that it was called off. So nothing here ever says that something was bought.
// The first apps that could pay at Square don't open the page such a cart has. One that does says so (`carts`), and for any other nobody asks Square for one: it would wait for a page that never comes, and the week would count it as spent.
// A cart costs nobody anything until they pay for it. So one that never got to a phone was never an order, and the week gets its money back. Once somebody has had the page they may have paid, and then it counts as spent.
import { isCheckout } from './sellers.mjs';

export const CART = 'cart';
/** The steps of till.mjs for such an order, by how it stands in the book. The rest are the till's own hands: what's written down, how an entry is settled, and why it's being closed. */
export function createCarts({ counter, on, rest, later, write, settle, over, why, late }) {
  return {
    async placing(e, s) {
      late(e, s); if (why(e) || !e.carts) return over(e);
      // It was asked for once, and nobody wrote down what came of it. Nobody has the page either, so there's nothing to pay for, and it's never asked for twice.
      if (s.place) return over(e, 'till-said-no', 'NO_ANSWER');
      const basket = await counter.basket(e).catch(() => null); if (!basket) return later; if (basket.no || why(e)) return over(e);   // they're shut, or it costs something else by now. That's no trouble of ours
      write(e.yes, { place: basket.unit }); const { link, no } = await counter.cart(basket).catch(() => ({ no: 'NO_ANSWER' })); if (!isCheckout(link)) return over(e, 'till-not-that', no ?? 'NO_PAGE_WE_KNOW');
      settle(e, 'unpaid', { link }); return on;
    },
    async unpaid(e, s) { late(e, s); return !why(e) ? rest : s.told ? settle(e, 'unclear', { link: '' }) : over(e); },
  };
}
/** What a phone hears of one. `theirs` is what it is from the moment nobody can pay on the page any more, or somebody who had it called it off: whether it was paid is between them and the restaurant. */
export const cartShown = (e, s) => e.state === 'placing' ? 'asking' : e.state === 'unpaid' ? s.why && !s.told ? 'off' : s.why ? 'theirs' : 'unpaid' : e.state === 'refused' ? { late: 'late', stop: 'off' }[s.why] ?? 'refused' : 'theirs';
