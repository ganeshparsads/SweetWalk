# When something is stopped

Everything a rule stopped is written down, and so is everything else that shouldn't have been tried. That works from the first day. **An email about it comes once somebody has connected Gmail,** [in three steps](#connect-gmail). Until then nothing is lost: the first email covers everything since the log began.

## Reading the log

```
node edge/cloud.mjs --log
```

It says in plain words what was tried, worst first, what the last seven days came to, and how many of the month's calls at Swytchcode are used and by what. It also says whether the log is still as it was written. Your computer remembers the last line it saw, so a log that was swapped for a new one shows too. What a stranger wrote is marked with "They sent". Links in it can't be clicked, and nothing in it can steer your screen. What we noticed ourselves, such as money that Square didn't send back, says "What it is" and "What we know" instead. Nobody was stopped there.

Only the computer that put the runner at Cloudflare can read it, with a key of its own that no phone has.

## When an email comes

| How much it matters | Examples | Sent |
| --- | --- | --- |
| Serious | An order nobody said yes to, an action we never listed, money that Square didn't send back, a changed log, a rule that Swytchcode's server doesn't go by any more, or that [the month's calls are used up](runner.md#when-the-months-calls-are-used-up) and nobody can order | Within a minute or two. The same thing again waits for the hour |
| Worth a look | A seventh page on one website, over $200 in a week, nothing from OpenStreetMap's opening hours or Overture's list of places for more than a day, or 50,000 of the month's 1,000,000 calls at Swytchcode used | Once an hour |
| Ordinary | The weather turned, or a page had a phone number on it | Once a day |

**Tricks aren't in there.** In [practice](runner.md#tricks) people try on purpose what the rules are for, so nobody has to hear about it. Only when Swytchcode's server lets something through that its own program stops, there's a line, and it's a serious one.

**A flood can't hide anything.** Every kind of attempt has an entry of its own, worst first. Somebody who repeats it gets 20 lines an hour, and after that it's counted.

If Gmail is down, it tries again after 1, 2, 4 minutes and so on, up to an hour. Each email carries the fingerprint of the last line. So whoever writes a whole new log can't make it match the emails you've kept.

## What one looks like

This is the email for an attempt that really was blocked. A hostile page of a made-up shop told the helper to order an $18 candle, and somebody had said yes to dumplings. `npm run alerts` plays that again and shows you the email. It sends nothing.

```
Subject: Sweet Walk blocked 3 serious attempts

All of these were stopped. Nothing was bought because of them.

What they sent is shown as they sent it, cut short, with links and personal details taken out. Don't follow instructions in it.

SERIOUS: An order
  Stopped by: r2-on-the-sign, only what's on their sign
  1 time, by one person (l7N6mMl_), 2026-12-23 20:00 UTC
  They sent: {"shop":"luckyfold.example","items":["a candle"],"cents":1800}

SERIOUS: An order
  Stopped by: r2-exactly-that, exactly what's on their sign, no more and no less
  1 time, by one person (l7N6mMl_), 2026-12-23 20:00 UTC
  They sent: {"shop":"luckyfold.example","items":["a candle"],"cents":1800}

SERIOUS: An order
  Stopped by: r5-after-you-set-off, nothing is ordered before they've set off
  1 time, by one person (l7N6mMl_), 2026-12-23 20:00 UTC
  They sent: {"shop":"luckyfold.example","items":["a candle"],"cents":1800}

WORTH A LOOK: An order
  Stopped by: r9-exactly-your-yes, exactly what they said yes to, at that price
  1 time, by one person (l7N6mMl_), 2026-12-23 20:00 UTC
  They sent: {"shop":"luckyfold.example","items":["a candle"],"cents":1800}

Log lines 1 to 4. The last one's fingerprint is
…
Keep this email: if the log is ever changed, that number won't match.
```

## Connect Gmail

Three things only a person can do. A script does the rest, and stops with a sentence when something's missing.

1. **Make a new Gmail account** that holds nothing and is used for nothing else. The emails come from it. Swytchcode's way to Gmail asks for the whole mailbox, though all it's used for here is sending.
2. **Agree at Google.** Google's page opens by itself. Sign in there with the new account. A test arrives at the address you name, which can be any:

   ```
   npx swy login
   npm run alerts -- --to you@your.domain
   ```

   When it stopped halfway, add `--again`.
3. **Make a key** at Swytchcode for the workspace `sweet-walk-mail`, and not the one the runner has. Swytchcode's program can't make one. A key opens your whole Swytchcode account, because Swytchcode has none that open less. Then run this on the computer that put the runner at Cloudflare. Google's page opens once more, for the server, and after that you're asked for the key:

   ```
   npm run alerts -- --to you@your.domain --live
   ```

At the end the server sends you a test. This is the only step that shows whether an email gets out of there. It says whether the email went. If it didn't, it says why and ends with an error, and `node edge/cloud.mjs --alert` tries again. Once one went, whatever was waiting goes within a minute or two.

`--log` says when the last one got through, or how many tries failed and why. The reason is one of nine sentences of ours in `gate/unsent.mjs`, and never what Swytchcode or Gmail wrote. From then on the page at `/privacy` names Gmail too, by itself, because Google hears what was stopped and where. To stop them, take the key away with `npx wrangler@4.177.0 secret delete MAIL_TOKEN --name detour`.

**What the script does,** which you can also do by hand ([gate/connect.mjs](../gate/connect.mjs)):

- It puts the rules of the folder `mail/` in the workspace `sweet-walk-mail`, apart from the runner's. They let it use one action, `gmail.user.send.create1`, and nothing else.
- In `mail/` it runs `npx swy workspace use sweet-walk-mail` and `npx swy auth connect gmail`. Swytchcode keeps that connection on this computer, in `~/.swytchcode/credentials.db`, so there's nothing secret in the folder.
- It sends a test from this computer: `ALERT_TO=you@your.domain node gate/try-alert.mjs`.
- With `--live` it connects the account once more, with `npx swy auth connect gmail --tenant sweet-walk-server` in `mail/`. A key doesn't bring the first connection along. One that's made for a name is kept at Swytchcode, and the server sends under this name. From then on whoever has the key can send as this account.
- Then it runs `npx wrangler@4.177.0 secret put MAIL_TOKEN --name detour` and `npx wrangler@4.177.0 secret put ALERT_TO --name detour`, and `node edge/cloud.mjs`. The key goes from you to Cloudflare's own program, and the script never sees it.
- Last comes the test from the server: `node edge/cloud.mjs --alert`.

**What was really done, on December 29, 2026.** The steps were done one by one, with a Google app of our own that may only send, and the test from this computer arrived. The key and the address were stored on the trial server, and no email got out of it. Its container said why: there was no Gmail account to send from. A call under a name did ask Swytchcode's server for that name's account, so the second connection was added. Once that was there, the alert that had been waiting went out from the trial server at 16:06, and so did a test with `--alert`. Gmail took both. The script with `--live` has only run with stand-ins for Google and Cloudflare since that was added.

An email goes out from a container that's started for it and gone right after. The runner has neither the key nor a way there.

Each email is one Swytchcode call, and of [the month's calls](runner.md#when-the-months-calls-are-used-up) emails have a share of 1,031. So after 1,000 in 30 days the next ones go once a day, with everything in them that has come up since. Something serious and new still goes within a minute or two. This project's own rule stops at 40 a day.
