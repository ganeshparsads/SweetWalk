// How a sign-in ends at Apple when somebody deletes their account. Whether it was Apple who said who they are, signed.mjs finds out.
// Apple's code, and what it's swapped for, go nowhere from here. Nothing here writes them down or says what was in them.
import { APP, TEAM } from '../edge/page.mjs';
import { passFor } from '../edge/push.mjs';
import { upTo } from '../edge/worker.mjs';
import { LONGEST, MAKERS, MOST, plain, read, word } from './signed.mjs';

export const [ISSUER] = MAKERS.apple.from, SWAP = `${ISSUER}/auth/token`, REVOKE = `${ISSUER}/auth/revoke`;

/** What Apple says is wrong, in our words. Whatever else it says could have somebody's code in it. */
const NOT = { invalid_client: "Apple doesn't take our key for that", invalid_grant: "Apple doesn't know the code, or it was used before", unauthorized_client: "our key isn't for this app" };
/** Ends a sign-in at Apple for somebody who deletes their account. Apple has just made a code for them that's good once. It's swapped for a token here, and that's given back at once, which ends it. Nobody keeps either of them, not even for a moment longer.
 *  `sign` is the key Apple gave us for this: `{ key, id, team }`. Without all three of them this is null, and then nobody is asked for a code. What comes back is `{ ended }`, or `{ why }` it isn't. `isTheirs` says whether whoever made the code is the one whose account goes. */
export function createEnder({ sign, send = fetch, now = Date.now }) {
  const [own, kid, iss] = [sign?.key, sign?.id, sign?.team].map(said => (said ?? '').trim()); if (!own || !TEAM.test(kid) || !TEAM.test(iss)) return null;
  /** A phone waits for both of these, so neither gets as long as the keys do. */
  async function ask(where, words) {
    const at = Math.floor(now() / 1000), secret = await passFor(own, kid, { iss, iat: at, exp: at + 300, aud: ISSUER, sub: APP });
    const r = await send(where, { method: 'POST', redirect: 'manual', signal: AbortSignal.timeout(4000), headers: { 'content-type': 'application/x-www-form-urlencoded', accept: 'application/json', 'user-agent': 'detour-account' }, body: `${new URLSearchParams({ client_id: APP, client_secret: secret, ...words })}` });
    const text = new TextDecoder().decode(await upTo(MOST, r.body ?? new Blob([]).stream())); let said; try { said = JSON.parse(text); } catch {}
    return { ok: r.status === 200, said: plain(said) ? said : {} };
  }
  const no = ({ said }) => ({ why: Object.hasOwn(NOT, said.error ?? '') ? NOT[said.error] : 'Apple said no' });
  return async function end(code, isTheirs) {
    try {
      const got = await ask(SWAP, { grant_type: 'authorization_code', code }); if (!got.ok) return no(got);
      // This came straight from Apple, so nobody has to look at who signed it. It says whose code that was.
      const { refresh_token: token, id_token: about } = got.said, claims = word(about, LONGEST) && about.split('.').length === 3 && read(Buffer.from(about.split('.')[1], 'base64url')); if (!word(token, LONGEST) || !claims) return { why: 'Apple said something else' };
      if (!word(claims.sub, 255) || !isTheirs(claims.sub)) return { why: "it's another person's" };
      const gone = await ask(REVOKE, { token, token_type_hint: 'refresh_token' }); return gone.ok ? { ended: true } : no(gone);
    } catch { return { why: "Apple didn't answer" }; }
  };
}
