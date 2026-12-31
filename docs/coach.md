# The coach

Turn it on, and Sweet Walk learns what gets you out and takes you a little further, a small bit at a time. **It's off until you do, under Settings, Coach.** The switch is there once you've [signed in](accounts.md) and let DeepSeek pick, so a guest has no coach. With it off, nothing on this page happens, and nobody but your phone knows your walks.

## One model for everybody, and a memory for each

There's no model of your own. Everybody gets the same one, DeepSeek at [Adaption](model.md), and what makes it yours is what it's told each time: what you like, what you went for, what you passed on and why, in order. Nothing is trained for that. A walk you finish now counts for the next question.

| | Who does it | Where |
| --- | --- | --- |
| Remembers your walks | Our server, in its own storage at Cloudflare | [`server/coach.mjs`](../server/coach.mjs) |
| Works out what gets you out | Code: a chance for each kind of place, hour, distance, company and way. Older walks count less | `beliefs` in [`agent/coach.mjs`](../agent/coach.mjs) |
| Says how much this week | Code, and never the model | `aimOf` |
| Makes a short list for next time | Code. What it hardly knows gets its turn now and then | `ideas` |
| Picks one from the list, and says why | The model. Without an answer it's the first on the list | `told`, `heard` |
| Decides what goes on your sign | Your phone, which still checks that it's near, open and dry | `coached` in [`Coach.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Coach.swift) |

## A little further, and never too much

Everybody begins with two days a week and ten minutes each way, or less if that's what you've set. Then each week is worked out from the one before:

- **It went well.** A little more: one day, or a tenth more minutes and three at most. They take turns.
- **You did more than that by yourself.** It goes on from there.
- **It was too far, twice.** The next ones are shorter.
- **It didn't work out.** It gets easier, and nobody mentions it.
- **You're where you want to be.** It stays. It never goes past the minutes and days you've set yourself.

A test plays five hundred made-up years and holds every week to that.

## What it remembers

For each time you went or passed: the kind of place, the minutes, the day and the part of it, whether it was new, with somebody or by bike, the weather, what it took the place of, whether something was ordered, whether it was worth it, or why not. Then how far you'd go, how many days a week, what gets you out and which goals you've picked. And what it suggested.

**Never which place it was, where you are, what you typed, what you're called, or anything about your body.** That goes for the [steps and calories](sweet-walk.md) the app can show you, too: they never leave your phone. There's no field for that, and a message with one gets no answer.

A walk stays for a year, a suggestion for 60 days. After 180 days without a word from your phone everything goes. Turn the coach off, take back your yes to DeepSeek, erase what the app learned or delete your account, and it all goes at once. Sign out, and the coach goes off on that phone and forgets what that phone told it. Without a signal your phone tells our server as soon as there is one.

## How it shows in the app

A running shoe marks whatever comes from the coach, and nothing else has one.

- **Hearing of it.** From the second day somebody opens the app, a line on Home asks "Want a coach for your walks?" It goes once it's answered, or after a week, and it never stands over a walk that's planned.
- **Turning it on.** That line and the switch in Settings both lead to one page that says what our server would hear, and the yes is there. Turning it off is one tap. While it's on, **My data** has one line about what it knows, and an arrow to the rest.
- **What it picked.** Your page says "You have a suggestion from coach!" until you've said yes or "Not today". The suggestion is called "Suggestion from coach", and the walk keeps the shoe in every list, before and after. The reminder "When there's time for a walk, once a day at most" says so as well.
- **How much it aims for.** Nobody sees that. The only number for a week is your own goal. After a walk from the coach the board says how far that has got, such as "3 of 5 days this week, 2 with coach". The first time you get there with the coach's help, there's a label for it.

Which walks came from the coach is kept on your phone. Our server doesn't hear which of them you were on.

## How it reaches you

With the coach on, and "When there's time for a walk" under Reminders as well, that one reminder says "Suggestion from coach" when the walk in it is the one the coach had in mind. It's the same reminder as without a coach: once a day at most, only when you're free, never on a day with a walk planned, and quiet after four that you didn't answer.

So that it's from today and not from the last time you opened the app, our server wakes the app once a day at most, about two hours before. It's woken without a word. Your phone asks the coach, looks at the weather, your calendar and what's open, and writes the reminder itself. For that the app has to be allowed to send notifications and to see when you're busy. [What the server keeps for that](friends.md#and-one-for-the-coach) is no more than how to wake the phone, and it lies apart from everything on this page.

iOS decides whether the app is woken, and sometimes it isn't. Then the reminder is the one your phone set the last time you had it open.

## Whose it is

Every message is signed with the key your phone signs [its yeses](runner.md#what-a-yes-is) with, and what's kept lies under a scrambled print of that key. So nobody can read, add to or erase what belongs to another phone. All the phones you're signed in on share one coach.

The model hears the last 20 times as plain lines, and what they add up to. It never hears that number, or a date. The container that reads strangers' websites never hears that there is a coach.

What a phone and the server say to each other is in [`shared/coach.json`](../shared/coach.json), and both are tested against it.

## What we don't know

- **Whether it gets anybody out more often.** No real person has used it yet. All tests are with made-up ones.
- **How good the model's pick is.** Nobody has compared it with the first on our own list.
- **It isn't live** until somebody puts this server up: `node edge/cloud.mjs`. An older one doesn't answer, and then the app goes on without a coach.
