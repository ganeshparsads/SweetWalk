// The page Apple's App Store leads to when somebody needs help. Whoever opens it wants to write to a person, so it's only there when somebody has set where to.
// What it says somebody can tap is held to the app's own words by a test, the way our privacy policy is.
import { link, written } from './privacy.mjs';

export const WORDS = {
  en: {
    title: 'Help with Sweet Walk', write: 'Write to us: %.', who: 'You reach %.',
    how: 'Say what you tapped, what came up, and whether you have an iPhone or an iPad. A picture of the screen helps. Leave out anything about you that we don\'t need to know.',
    parts: [
      ['An order', "You pay on Square's own page. Its receipt has the restaurant's name and how to reach it. Once it's paid, only the restaurant can cancel it or give the money back. If your helper did something you never said yes to, tell us the shop, the day, and the number you say at the counter."],
      ['Somebody you don\'t want to hear from', "Tap “Friends” at the bottom, then “My friends”, then their name, and block them there. If they've only sent you a link, tap “Block or report” where it asks whether you want to be friends. Friends' names and invitations are sealed, so we can't look at them. If something in there was wrong, tell us what it said."],
      ['Your account', "You only have one if you've signed in. To delete it, tap “Profile” at the bottom, then “My account”, then “Delete my account”."],
      ['What we know about you', 'All of it is in our %.'],
    ],
    policy: 'privacy policy',
  },
  es: {
    title: 'Ayuda con Sweet Walk', write: 'Escríbenos: %.', who: 'Te responde %.',
    how: 'Cuéntanos qué tocaste, qué salió y si tienes un iPhone o un iPad. Una foto de la pantalla ayuda. No pongas nada sobre ti que no necesitemos saber.',
    parts: [
      ['Un pedido', 'Pagas en la propia página de Square. En su recibo está el nombre del restaurante y cómo contactarlo. Cuando ya está pagado, solo el restaurante puede cancelarlo o devolverte el dinero. Si tu ayudante hizo algo a lo que nunca dijiste que sí, dinos la tienda, el día y el número que dices en el mostrador.'],
      ['Alguien de quien no quieres saber', 'Toca “Amigos” abajo, luego “Mis amigos”, luego su nombre, y bloquéalo ahí. Si solo te mandó un enlace, toca “Bloquear o reportar” donde te pregunta si quieren ser amigos. Los nombres y las invitaciones de los amigos van sellados, así que no podemos verlos. Si algo de eso estaba mal, dinos qué decía.'],
      ['Tu cuenta', 'Solo tienes una si iniciaste sesión. Para borrarla, toca “Perfil” abajo, luego “Mi cuenta”, luego “Borrar mi cuenta”.'],
      ['Lo que sabemos de ti', 'Todo está en nuestra %.'],
    ],
    policy: 'política de privacidad',
  },
};

/** The whole page, or nothing without a way to write. `style` is the one the page about privacy has. */
export function support(lang, { mail, style, head = '' }) {
  const w = WORDS[lang], us = written(mail); if (!us) return null;
  return `<!doctype html>
<html lang="${lang}">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${w.title}</title>
${head}
<style>${style}</style>
<main>
<h1>${w.title}</h1>
<p>${w.write.replace('%', () => link(`mailto:${us.to}`, us.to))}${us.name ? ` ${w.who.replace('%', () => us.name)}` : ''}</p>
<p>${w.how}</p>
${w.parts.map(([title, text]) => `<h2>${title}</h2>\n<p>${text.replace('%', () => link('/privacy', w.policy))}</p>`).join('\n')}
</main>
</html>
`;
}
