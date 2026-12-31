# Signing in

You don't need an account. Whoever goes on without one is a guest: suggestions, walks and the streak are the same, and walks are found from what you say you like. Sign in with Apple, Google, Facebook or an email address, and the app picks walks by what you've liked before, your helper can order ahead and hold a table, you have friends in the app, and your weekly spending limit is for all your devices together.

This page is for somebody who wants to check what signing in does, and it says what it can't promise, too.

## What it's for

| | As a guest | Signed in |
| --- | --- | --- |
| Suggestions | Walks that fit what you say you like, how far, when and in what weather. The daily one too | The same, and what you've liked before counts |
| [DeepSeek](model.md), which can help to pick | Nobody asks you about it, and it hears nothing | You're asked once. Signing in is no answer, and no answer is a no |
| [A coach](coach.md) | There is none | Off until you turn it on, and only with your yes to DeepSeek |
| An order or a table | On the shop's own site | There too, or your helper does it, after your yes |
| [Friends](friends.md) in the app | You can send somebody an invite to a walk, and a walk as a picture | They see what each other's walks were for, and one tap asks them along |
| Your page | Streak, goals, labels, places and Want to go | Also your name and your photo |
| Weekly budget | | One limit for all your devices |

What your helper may spend in a week counts for [a purse](runner.md#who-decides), and every device makes its own. So without an account somebody with an iPhone and an iPad would have two weeks: twice the $200 that nobody can go over, and twice whatever they've set themselves. Once they're signed in on both, it's one. Each device keeps the amount that was set on it, and holds it against what all of them have spent. The three tables or spots a day, which is the most for anybody, count together as well.

**A guest loses nothing.** Somebody who had the app before there were guests, or who signs out, is one from then on, and nothing of theirs on the phone is deleted. Only [the coach](coach.md) ends with signing out, and forgets what that phone told it. What was learned stays there to look at and to erase, nothing goes by it, and it counts again after signing in. Walks from the time as a guest are learned from then, too. An order that's under way goes on to its end, and so does a walk that a friend is coming along on.

**Signing in turns nothing on.** The app asks whether DeepSeek may pick your walks, and it asks only people who've signed in: on the board before the last of the first screens, or once on the start board. Whatever you've said before stays as it was. Whoever has signed in finds the switch **Let DeepSeek pick** in the settings. Neither your name nor any number of yours goes along with [what it hears](model.md#what-it-hears-about-you).

A copy that can't sign anybody in has no guests. There everything is as it was, and nothing says anything about accounts. One switch, `StallModel.guestRules`, turns all of this off again.

### Where it comes up

- **The first board** has the ways to sign in, and under them **Use as a guest**. After that a board says what's the same and what a guest would miss.
- **Wherever something takes an account** there's one line and one button: under three suggestions, on a plan where the helper could order or hold a table, on the helper's own page, and on the page about friends. Whoever has signed in is back where they were, with everything on it as it was. A friend's invitation waits for whoever signs in to see it.
- **Profile and Settings** have it, and so does My data.
- **Once by itself,** on the start board: after a guest's first finished walk, or the next time the app opens for whoever has had it for longer. Any answer is the end of it.

**Only what works stands on the board.** When it comes up, the app asks our server which ways it has: Apple, Google, Facebook, email, always in that order. A server that doesn't answer, or one that's older than the question, has Apple alone. Google and Facebook also take [a way back](#what-each-way-takes) that this copy of the app was built with. The rule is one function, `shown` in [`Member.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Member.swift).

**Two ways are two accounts.** Nothing puts them together, because nobody could prove that they're one person's. So the app remembers on the device which way it was, also after signing out. Whoever takes another one then reads "An account for you exists through Google", with that way first and a new account second. It's forgotten when the account is deleted.

My account, on your profile, says since when you've been signed in, on how many devices, and what your helper has ordered on all of them in the last seven days. When nobody can say that right now, it says so.

Apple can also give the app your first name, if you let it. It's filled in where you'd give yourself one for [your friends](friends.md). You can change it there, and our server only gets it when you have [a place phoned](runner.md#a-call-to-a-place), until the call is over.

## How it goes

This is how it goes with Apple. What's different with [Google and Facebook](#google-and-facebook) and with [an email address](#an-email-address) comes after that.

Your device has a key that signs [every yes](runner.md#what-a-yes-is), or gets one now, and its purse is the print of that key's open half. Signing in ties the key to you. From then on the key says who's asking. So there's no password, and nobody is handed anything that could be stolen.

1. You tap Apple's button. First your device asks our server how it stands. If nobody can sign in there, the page says so, and you haven't shown Apple your face for nothing.
2. Apple's own sheet comes up. Your device gives Apple a print of its key, made for this and for nothing else, and Apple puts that into its answer. It asks for your name only as long as your friends wouldn't see one, and never for your email address.
3. Your device sends our server one sealed message: what you want, when, Apple's answer, and a signature made with its own key.
4. The server checks the answer and the signature. Then it writes down that this purse and that person belong together.

```json
{ "v": 1, "do": "me", "say": "{\"at\":\"2026-12-27T20:10:00Z\",\"me\":\"in\",\"v\":1}", "key": "BFx…", "sig": "k3T…", "token": "eyJ…" }
```

`say` is the text that was signed, letter by letter. `me` is one of five words: `in`, `out` for this device, `gone` for the whole account, `how` for how it stands, and `mail` for a code by email. Whoever comes in another way than through Apple also has `through` in there. Only `in` brings a token, which is the answer from Apple, Google or Facebook. `gone` can bring a code of Apple's, [so it ends at Apple too](#ending-it-at-apple). There's nothing in the text about a trip, a shop or a price, so nobody can take it for a yes, and no yes has a `me` in it. [`shared/runner.json`](../shared/runner.json) has an example of each, and of everything our server says to them.

### What has to be right

[`server/signed.mjs`](../server/signed.mjs) checks all of this, for Google and Facebook the same as for Apple, and nothing is written down before it has:

- Apple signed it, with one of the keys it shows at `https://appleid.apple.com/auth/keys`. Google shows its own at `https://www.googleapis.com/oauth2/v3/certs`, and Facebook at `https://www.facebook.com/.well-known/oauth/openid/jwks/`. A key of one is no key of another. The way it's signed is RS256, whatever the token says about that itself, and the key has at least 2,048 bits.
- It comes from Apple, it's for this app, and it hasn't run out. Apple made it in the last ten minutes, by a clock that may be two minutes ahead of ours.
- The print in it is that of the key that signed the message. For any other device it's worth nothing.
- It says who it is, and nobody has used it yet.

Apple's keys are asked for once a day. When somebody comes with a key we don't know we look again, every ten minutes at most. If Apple can't be reached, the last ones do for a week. After that nobody new can sign in, and whoever is signed in stays so. It's the same with Google's and Facebook's.

### Google and Facebook

There's no package of theirs in the app. Their own page comes up in the sheet that iOS has for that, which is Safari's, so the app sees neither a password nor anything else on it.

1. Our server is asked how it stands, as with Apple.
2. The page comes up. It's asked for `openid` and nothing else, so for a number, and not for a name, an address or a picture. Three things go along: the print of the device's key, a word by chance that has to come back, and the print of another one that only the device knows (PKCE).
3. The page comes back with a code. The app holds the first word against its own, and an answer to anything but this very visit is thrown away.
4. The app hands the code back to Google or Facebook, with the second word itself, and gets the token for it. There's no secret in that, because whatever is in an app can be read by everybody who has it. A code that somebody caught on its way is no use without the word.
5. The token goes to our server, the way Apple's does. The app reads nothing else of what came with it, and keeps none of it.

The app can't ask them later whether somebody has stopped it there. For that it would have to keep a key of theirs. So whoever takes Sweet Walk off the list in their account there stays signed in here until they sign out. And our server can't take it off that list, so after "Delete my account" the app says where to do it.

### An email address

1. You type an address, and it's written one way: nothing around it, and its domain in small letters. Your device sends it to our server in a sealed and signed message, with the language you read.
2. The server makes a code of six digits by chance and has it sent there. It answers the same whether or not anybody ever signed in with that address, because it couldn't tell.
3. iOS offers the code above the keyboard. It goes to our server with the address, sealed and signed by the same device.
4. If the two fit, the device is signed in under a number made from the address.

A code is good for ten minutes, for five tries, on the one device that asked for it, and once. All that's kept of it is a scrambled print of the code, the address and the device together. A new one takes the place of the one before.

So that nobody can have somebody else written to all day, 3 codes an hour and 6 a day go to one address, a device can ask for 5 an hour, and 500 a day go out for everybody together. What's behind a plus in an address counts for the same mailbox. On the board another one can go out after 30 seconds.

[`edge/letter.mjs`](../edge/letter.mjs) is the one place that sends anything. The message has the code, that it's good for ten minutes, and that whoever didn't ask for it can ignore it. There's no link in it, no picture, and nothing that says whether somebody has read it. The code isn't in the subject, because Cloudflare delivers it and keeps the address and the subject on a list for 31 days.

Whoever can read the messages at an address can sign in with it. That's as safe as the mailbox is, and all there is to win is what an account has: a limit for a week.

### Two that count

[The order book](runner.md#the-order-book-and-the-log) writes down which purse an order came from, and never whose that is. It adds up a week over all purses that belong to the same person at that moment. So when you sign out or delete your account, nothing in it has to be undone.

Swytchcode counts too. Once you're signed in it hears the same purse from all your devices. What they spent before that, it still has under a purse for each of them. So until those seven days are over, only our own book adds up everything.

## When it ends

| What happens | Here | On your other devices | On our server |
| --- | --- | --- | --- |
| You sign out | What this device has spent this week still counts for it | They stay signed in, without what this one has spent | This device's line goes |
| You delete your account | The same | They're signed out when they look the next time, which they do once a day | All your lines go |
| You stop it at Apple, having come through Apple, or there's another Apple Account on the device | You're signed out, at the latest when you open the app | Each hears it from Apple | The line goes as soon as the device can say so |
| The device's key can't be used any more, so it gets a new one | You're signed out, and the page says why | They stay signed in | The old key's line goes after 180 days |
| The device is lost, or the app is gone from it | | They stay signed in | The same, or at once when you delete your account |

Deleting asks once more, and then it's gone. What happens at Apple depends on [a key](#ending-it-at-apple).

There's room for 10 devices. One more takes the place of the one that has been quiet for longest.

### Ending it at Apple

Apple keeps its own list of the apps you've signed in to. With a key that Apple gives developers, our server can take this one off that list when you delete your account:

1. You tap "Delete my account". The app asks our server how it stands, and the answer says whether it can do this.
2. If so, Apple's sheet comes up once more. Apple makes a code that's good once and for five minutes, and it goes along with the words that delete your account.
3. The server deletes your lines first. Then it swaps the code for a token at `https://appleid.apple.com/auth/token`, looks whether that's about the same person, and gives the token back at once at `https://appleid.apple.com/auth/revoke`. That ends it. It keeps neither of the two, and neither is in the log.
4. The app says that nothing is left to do.

If you close the sheet, or Apple doesn't answer it, nothing is deleted yet. You can try again, or delete your account without Apple.

If Apple says no to our server or doesn't answer it, your account is gone here all the same. The app then says how to stop it yourself: in Settings, tap your name, then Sign in with Apple, then Sweet Walk. It says the same where the server has no key, and there Apple's sheet doesn't come up at all. The owner's log says why it didn't work, and not whose it was.

The key is `SIGN_KEY`, with its number in `SIGN_KEY_ID` and the team's in `APPLE_TEAM`. You get it in your Apple account under Keys, for Sign in with Apple. It's another one than the key that rings phones. `node edge/cloud.mjs` says whether they're there and how to put them in. The helper on your own computer has none, so it always goes the second way.

## What's kept

On our server, in one place with the order book, there's a line for each device that's signed in:

| What | Why | For how long |
| --- | --- | --- |
| The print of its purse | So what's ordered on it counts with the rest | Until you sign out on it or delete your account, or 180 days after it last asked |
| A scrambled number for you | So it's known which lines belong together | The same |
| The day you signed in on it, and the day it last asked | So forgotten ones go, and the quietest makes room | The same |

For everybody together it keeps how many have come along today, until tomorrow, because 1,000 a day is the most. And it keeps Apple's, Google's and Facebook's keys, which anybody can read.

Where a code went out by email there are two more:

| What | Why | For how long |
| --- | --- | --- |
| A scrambled print of the code, the address and the device together, and how many tries it had | So the code can be held against what's typed | Until it's used, or ten minutes |
| That an address, a device and everybody together got one, as scrambled numbers, to the minute | So nobody is written to all day | A day |

The number that Apple, Google or Facebook has for you isn't there, and neither is their answer, your name, an email address or, for an account, a time of day. They aren't in the log either. The number that is there was made from theirs, or from your address, with a key that only the server has. Each way has its own, so the same number at two of them is two people here. Without that key nobody can get from one to the other, not even to find out whether somebody they know is in there.

On your device, Apple's number is in the keychain, for that device alone. It doesn't sync, and a copy of the device doesn't get it. It's there for asking Apple whether you're still signed in, and to tell this device from a copy of it. Whoever came another way has the name of that way in there, and nothing else. The app also keeps which way it was, the day you signed in and the first name Apple gave it. The last two go when you sign out. An email address is on the board where you type it, and gone with that.

## What goes out

All of it is on your receipt before it goes, in these words:

| To | What | When |
| --- | --- | --- |
| Apple | "Asked for a sign-in, with a print of the key that signs your yeses", or "Asked for a sign-in and your name, with a print of the key that signs your yeses" | When you tap the button. The first one also before your account is deleted, where our server can [end it at Apple](#ending-it-at-apple) |
| Apple | "Asked if you're still signed in" | When you open the app |
| Google or Facebook | "Opened its page about signing in, with a print of the key that signs your yeses. It's asked for a number and nothing else.", and then "Handed back the code from its page, for the number it has for you" | When you tap the button, and when the page has come back |
| Your helper | "Asked which ways to sign in there are" | When a board with these ways comes up |
| Your helper | "Asked how your account stands" | Before Apple, Google or Facebook is asked, on the page about it, and once a day |
| Your helper | "Asked it to sign you in, with the number Apple has for you in this app", or "Asked it to sign you in, with the number Google has for you" | When Apple, Google or Facebook has answered |
| Cloudflare, through your helper | "Asked it to send a code to your email address" | When you tap **Send the code** |
| Your helper | "Asked it to sign you in, with your email address and the code from there" | When you've typed the code |
| Your helper | "Asked it to sign you out", "Asked it to delete your account", or "Asked it to delete your account, and to end it at Apple too" | When you tap that, and the first one also when it's over at Apple |

## Who could misuse it

| Who | What they could try | What comes of it |
| --- | --- | --- |
| Somebody with the app's own key, which is in every copy of it | Talk to our server without the app | A message about an account has to be signed by the very device it's about, and there's no way to ask about another one. Anything else gets the answer that nonsense gets |
| Somebody who gets hold of an answer from Apple, Google or Facebook on its way | Sign in as you | It's worth nothing without the key it was made for, which is in your device's chip. It's good once, and for ten minutes |
| Somebody who gets hold of the code from Apple | End somebody's sign-in at Apple | It's good for five minutes, and only together with our server's key. The server takes it only beside words that were signed on a device of the same person, and what it does is delete that person's account |
| Somebody who catches the code on its way back from Google's or Facebook's page | Swap it for a token | That takes the word that only your device knows. And the token would be for your device's key |
| Another app that says it has the same way back | Get that code instead of ours | iOS hands it to the app that opened the page. If another one got it all the same, it couldn't swap it |
| Somebody who types your address | Get in as you, by guessing | They have five tries of a million, on their device, and then they need another code. Six go to an address in a day, so that's 30 tries of a million a day at most |
| Somebody who types your address again and again | Fill your mailbox | 3 an hour and 6 a day, and then the server sends none. They could keep you from signing in by email until the next hour or day |
| Somebody who types something else for an address | Write into the message or its head, or to many at once | Only one plain address gets through, and it stands nowhere but after "to" |
| Somebody who wants us to pay for messages | Ask for them all day | 500 a day for everybody together. Whoever uses them up keeps others from signing in by email until the next day, and by nothing else |
| Somebody who reads the network | Find out about you | They see that your device talks to Apple, Google or Facebook and to our server. What about is sealed |
| Somebody who'd like more than the limit | Sign in, out, delete and switch accounts in between | What a device has spent always counts for that device, whoever is signed in on it. A test plays 2,000 made-up stories, and none gets anybody past $200 |
| Somebody who wants to fill us up | Sign in again and again | 10 devices for a person and 1,000 new ones a day for everybody. They could keep others from signing in until tomorrow. Everything else goes on |
| A website your helper reads, and the container that reads it | Sign somebody in, or find out who's asking | Neither hears that there are accounts. The container learns under which print an order counts. Somebody who took it over could tell that two trips are one person's, and not whose |
| Whoever gets hold of what our server keeps | Find out who you are | They have prints, scrambled numbers and days. With the order book beside them, they see what the devices of one person ordered in the last eight days, and not who that is. Cloudflare can bring back what was in there for up to 30 days |
| Whoever has the server's key as well | Look for somebody | For that they need the number that Apple, Google or Facebook has for this person, or guess their email address and try it out. Apple, Google and Facebook know theirs |
| Whoever has your phone in their hand, unlocked | Sign you out, or delete your account | They can, and you lose nothing but the shared limit. Signing in as somebody takes Apple's sheet, and with it a face, a finger or a code, or what Google, Facebook and your mailbox ask for |
| Apple | See what you do here | It hears that you've signed in to Sweet Walk, and when you open it. Nothing about a walk, an order or a friend |
| Google or Facebook | The same | It hears that you've signed in to Sweet Walk, and nothing after that |
| Cloudflare, which runs the server and delivers the message | Find out who you are | It could see your address and that Sweet Walk wrote there. It has that on a list for 31 days, and an address where nothing arrives, or whose owner calls it spam, for longer |

## What it can't promise

- **It doesn't hold somebody who'd rather not sign in.** Nobody has to, so a dishonest phone can still make itself many purses. What keeps it from burying a shop in orders is [the $1,000 a week](runner.md#who-decides) that all of us have together there, as before.
- Two people who share one Apple Account, one Google Account or one mailbox are one person here. One person with two of them can be two, each with a week of their own. The most for everybody together holds all the same.
- A device that was lost, or that the app is gone from, is counted among yours for up to 180 days. What was ordered on it counts for seven, like everything else.
- If the server ever gets another key, whoever is signed in stays so. But a device that comes along after that isn't put together with the ones from before, until you've signed out and in again on those.
- We can't look for your account if you ask us to, because we couldn't tell which one is yours. If all your devices are gone, sign in on a new one and delete it there.

## What we leave out

With the same key, our server could ask Apple once a day about somebody whose devices are all quiet. For that it would have to keep a token for everybody who's signed in, and that's something worth stealing. So it takes until the 180 days are over.

Apple could also send our server a word whenever somebody stops it. That takes an address that's entered with Apple, and it isn't built.

## What each way takes

Apple works as soon as the server has the owner's key. The others are off until somebody sets them up, and then their button comes up by itself, in every copy that knows the way back.

| Way | On the server | In the app, in `ios/Local.xcconfig` |
| --- | --- | --- |
| Google | `GOOGLE_CLIENT`, the number of an iOS client at Google for the app's name. It has no secret | `SWEETWALK_GOOGLE`, the same number turned round: `com.googleusercontent.apps.` and what's before `.apps.googleusercontent.com` |
| Facebook | `FACEBOOK_APP`, the app's number there | `SWEETWALK_FACEBOOK`, which is `fb` and that number |
| Email | The binding `EMAIL`, which `node edge/cloud.mjs --email on` puts in. The domain has to be set up for sending at Cloudflare first, and only the owner can do that. The message comes from `signin` at the first address of ours | Nothing |

`node edge/cloud.mjs` says which ways there are and how to put in the ones that are missing. None of the numbers is in the repo. When Xcode Cloud builds the app, the two for the app are `HELPER_GOOGLE` and `HELPER_FACEBOOK` ([Releasing](releasing.md)). Without one, that button isn't there.

**At Cloudflare,** the first 3,000 messages a month are in the paid plan. "Email preview" has to be off, because it keeps every message with its code for a week, and it's on for every new domain. A helper on your own computer sends no email.

**Facebook hasn't been tried.** Its own page about signing in without its package calls the token still in testing, and doesn't say whether it comes back to an address like `fb123456789012://authorize`. So nobody should set `FACEBOOK_APP` before somebody has signed in that way on a phone.

## Try it

Made-up accounts come without Apple, without Google or Facebook, without a keychain, without a server and without an email, in a test copy: `-staged start -page signin`. With `-account out`, `offline`, `noapple`, `nohelper`, `refused`, `full`, `old`, `device`, `exists`, `nomail` or `often` nobody is signed in yet, and that's how it ends when you press the button. The code by email is always 135790. With `-ways apple,email` the made-up server has only those. With `-account in`, `ends`, `two`, `much`, `silent`, `away`, `key`, `stopped` or `elsewhere` somebody is, and that's how it stands with them. `-page account` is the page about it, and `-page deleteaccount` the last question before it's gone. The other places that ask are `-page betterplans`, `signinhelper` and `signinfriends`, and the boards of the first screens are `-staged door`, `guest` and `picks`.

For the real thing a copy of the app has to have the right to ask Apple. That's the same line in `ios/Local.xcconfig` that lets a friend's link open it: `SWEETWALK_RIGHTS = SweetWalk/Friends.entitlements`. Then switch on Sign in with Apple for the app's ID in your Apple account. A copy without that right says nothing about accounts. Neither does one with another name, like the one the tests use, because our server takes Apple's answer for this app only. That goes for Google, Facebook and email as well: without the right to ask Apple there are no accounts at all.

`npm start` on your own computer can sign somebody in, too. The key for scrambling is made the first time and lies in `.runtime/people-key`. With `--offline` nobody can, and the app says so. At Cloudflare it's made from the owner's key, which `node edge/cloud.mjs` puts there anyway.

## Where it is

| | |
| --- | --- |
| What a device says and what it hears, with examples | [`shared/runner.json`](../shared/runner.json) |
| Which devices belong to one person | [`server/people.mjs`](../server/people.mjs) |
| Whether it's Apple, Google or Facebook who says so | [`server/signed.mjs`](../server/signed.mjs) |
| How it ends at Apple | [`server/apple.mjs`](../server/apple.mjs) |
| A code by email, and how many go out | [`server/codes.mjs`](../server/codes.mjs) |
| The message | [`edge/letter.mjs`](../edge/letter.mjs) |
| What the app keeps, and whom it asks in which order | [`Account.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Account.swift), [`AccountKeeper.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/AccountKeeper.swift) |
| Who is a guest, and what follows from that | [`Guest.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Guest.swift) |
| Which ways in stand on a board | [`Member.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Member.swift) |
| Apple's sheet | [`AppleSignIn.swift`](../ios/SweetWalk/Services/AppleSignIn.swift) |
| What Google's and Facebook's pages are asked, and the page itself | [`SignInPage.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/SignInPage.swift), [`WebSignIn.swift`](../ios/SweetWalk/Services/WebSignIn.swift) |
| The boards that ask, and what a guest reads | [`SignIn.swift`](../ios/SweetWalk/Screens/SignIn.swift), and for an email address [`ByEmail.swift`](../ios/SweetWalk/Screens/ByEmail.swift) |
| The pages about an account | [`AccountPages.swift`](../ios/SweetWalk/Screens/AccountPages.swift) |
| The tests | [`test/people.test.mjs`](../test/people.test.mjs), [`test/workerd.test.mjs`](../test/workerd.test.mjs), [`AccountTests.swift`](../ios/SweetWalkKit/Tests/SweetWalkCoreTests/AccountTests.swift) and [`WaysInTests.swift`](../ios/SweetWalkKit/Tests/SweetWalkCoreTests/WaysInTests.swift) for the engine and [one more](../ios/SweetWalkTests/AccountTests.swift) for the app, [`GuestTests.swift`](../ios/SweetWalkKit/Tests/SweetWalkCoreTests/GuestTests.swift) for guests |
