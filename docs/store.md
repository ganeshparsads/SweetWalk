# For the App Store

This is everything that Apple's forms ask for, ready to copy, with the reason for each answer. [How a build gets there](releasing.md#to-the-app-store) is a page of its own. `test/store.test.mjs` holds these words to Apple's lengths. Whether they say what the app does, somebody has to read before each submission.

What's marked **the owner decides** is a proposal, and only the account's owner can give the answer.

## The page in the App Store

| Field | Answer |
| --- | --- |
| Price | Free, with nothing to buy in the app |
| Availability | The United States only. That's where the weather service it asks has a forecast, and prices are in dollars |
| Category | Health & Fitness, then Lifestyle |
| Language | English. The app speaks Spanish too, and the page in the App Store can have a Spanish version later |
| Copyright | `2026 The Sweet Walk contributors`, as in [the license](../LICENSE). Apple wants the name of a person or a company here, so **the owner decides** |
| Support address | `/support` on the server's final address |
| Privacy policy | `/privacy` on the same address |
| Marketing address | None |

### Name

```text
Sweet Walk
```

### Subtitle

```text
A good reason to go outside
```

### Promotional text

```text
What would get you out, and what could that take the place of? Dumplings instead of ordering in, say. Sweet Walk finds the place and tells you when to leave.
```

### Keywords

```text
walking,nearby,places,habit,streak,weather,food,bike,friends,daily,takeout,parks,ideas,errands
```

### Description

```text
Sweet Walk gets you out the door for something you already want.

Tell it two things: what would get you out, and what a walk could take the place of. Dumplings instead of ordering in. A bookshop instead of scrolling. Then it finds somewhere real near you and tells you when to leave.

ONE GOOD SUGGESTION
• Somewhere you can walk or bike to in the time you have
• With the forecast, the daylight and your calendar looked at first
• When it's open, what's on the menu and who's playing tonight, wherever that can be found out
• Something else with one tap when it isn't for you

You don't have to say where you are. Type a street or a neighborhood instead, and it looks around there.

WHEN THE WEATHER ISN'T
It says so, and when it will be better. You decide.

A HELPER THAT GOES AHEAD
It reads the website of the place you're going to and tells you what's worth going for today. It works inside rules that nobody can talk it out of, and it never orders anything without your yes. It asks before every order, unless you let it order by itself up to an amount.

WITH FRIENDS
Send somebody a link. Once they've said yes, you see what each other's walks were for, and you can ask each other along. They never see where you started from.

WHAT STAYS WITH YOU
• You don't need an account. Sign in, if you like, for walks picked for you, a helper that orders and friends, and your weekly spending limit is for all your devices together.
• No ads, and nobody is tracked.
• Your list and your photo stay on your device. So do your walks, unless you turn on your coach.
• If you like, the walks you finish go into Apple Health, and you can see the steps and calories from them.
• An AI only picks your walks after you've said yes, and it never hears who or where you are.

For iPhone and iPad, in English and Spanish.
```

Leave this out until orders at real restaurants are switched on (`SQUARE_SHOPS` is `order`), and then put it under the helper:

```text
At many restaurants it can put your order together, too. You see what's in it and what it costs before you say yes, and you pay on the restaurant's page at Square, where tax and fees are added.
```

## Pictures

`node docs/pictures.mjs COMMIT` takes them from the app at that commit, in a few minutes, on simulators of its own. The commit is the one of the build that's submitted. Every place, price and friend in them is made up. It wants exactly 1320 x 2868 for an iPhone of 6.9 inches and 2064 x 2752 for an iPad of 13 inches, without transparency, and hands out all of them or none.

| Picture | What's on it |
| --- | --- |
| `1-suggestion` | Dumplings, 14 minutes away, with the next card at the edge |
| `2-instead` | Dumplings instead of ordering in, painted across the board |
| `3-phone-away` | The walk: phone away, eyes up |
| `4-sweet` | SWEET!, once somebody is there |
| `5-friends` | What friends went out for |
| `6-month` | A month to look back on |
| `7-start` | Get me moving, or tell me what you want |

Look at each one before Apple does. Apple's map is a real one in them, so its streets need the internet.

Leave this out until the app sells its paid plan (`SWEETWALK_PLUS` names it), and then put it after the first part. Apple wants the price and the length on the page as well, and shows them there by itself:

```text
WALKS PLANNED FOR YOU
Say how often you'd like to be out, and your walks are planned ahead, around your calendar, the weather and what's open. This is a subscription. Asking for a walk is free.
```

## Notes for the reviewer

The name, phone number and email address for the reviewer are the owner's, and they go into the form and nowhere else. Before sending these notes, somebody goes through them once with the build that's submitted, on a phone that never had the app.

A reviewer has one phone, and friends take two. So a recording of two phones goes along: one sends the link, the other says yes, one asks the other along, and then blocks them. **It still has to be made.**

```text
Sweet Walk suggests one place to walk to, in place of something people would like to do less of: dumplings 14 minutes away instead of ordering in.

START
1. Answer the few questions at the start, or skip them.
2. Tap a length, then a time. When iOS asks for the location you can say no and type a street with its city instead.
3. "I'll go" makes it a plan. Notifications are only asked for once there is one.

AN ORDER, WITHOUT ANY MONEY
Tap Settings, then Try your helper. Order the fortune cookie, say yes, tap "Leave now", and pay on Square's page for testing. The shop is made up and nobody is charged. "Trick your helper" on the same page shows what our rules stop.

ORDERS AND MONEY
Orders are for food that somebody picks up at a shop. They pay the shop on Square's own page, and the app never sees a card. Nothing digital is sold, so there are no in-app purchases.

SIGN IN WITH APPLE IS OPTIONAL
"Use as a guest" on the first board goes past it, so there is no demo account. A guest has suggestions, walks and the streak. Signing in adds walks picked by what somebody liked, a helper that orders, and friends. "Delete my account" is under "Profile", "My account", and also ends the sign-in at Apple. The practice order works for guests.

FRIENDS
These take two phones, so a recording is attached. Nobody becomes a friend without a yes, and there is no search for people and no public page. Friends see a first name or nickname, a drawn picture, what a walk was for and on which day, and what they are asked along to. Nasty words are left out on both phones. "Block or report" is on every invitation, and blocking and writing to us are on every friend's page. The messages are sealed on the phones, and our server can't read them.

THE LARGE MODEL
Only somebody who has signed in is asked about it, and signing in doesn't turn it on. "Yes, help me choose" is the yes, "Show me the note" shows all that would go, and nothing is sent before. Then what somebody types goes to DeepSeek, an open model run by Adaption, without names, numbers or addresses, and it chooses among places the map has found. "Let DeepSeek pick", in the settings under "My data", turns that off. The model also reads public websites of places, with nothing about who is going there. What the app shows from there is copied from the page and checked by our code. Nobody chats with the model or reads a text it wrote.

A COACH, OFF AT FIRST
"Coach", in the settings, is only there after that yes. Once it's on, our server remembers what kind of place each walk went to, the day and the minutes, and the model picks what's next. Turning it off deletes all of it. With the walk reminder on too, an empty push wakes the app daily to renew it.

PERMISSIONS
Location: to find places nearby. Only Apple Maps gets the exact one. Calendar: only when somebody is busy, never what with, and the walk they pick goes in there. Notifications: for a plan. Being told about other walks is off at first, under Reminders in Settings. Health: after a finished walk a board asks "Put your walks in Apple Health?". After a yes that walk goes in as a workout, unless it's very short, with Health's samples for those minutes. "Apple Health" in Settings has that switch and two more, Steps and Calories, both off at first. With one on, the app reads how many there were on walks taken with it, and shows them on the profile and after a walk. Somebody can add them to a picture they share. The app saves and sends none of it.

WHO ELSE IT ASKS
Apple Maps, the US weather service, OpenFreeMap, OpenStreetMap US, iNaturalist, Wikipedia, Ticketmaster and the places' own websites for what to suggest. Square for orders. Swytchcode checks what the helper may do. Cloudflare runs our server and delivers the code for signing in by email.

The app is for the United States. Elsewhere there is no forecast, so it asks how it looks outside, and the helper orders nothing.

"Privacy policy" and "Write to us" are at the foot of Settings.
```

When the app sells its paid plan (`SWEETWALK_PLUS` names it), "Nothing digital is sold, so there are no in-app purchases." goes, and this takes its place under ORDERS AND MONEY. The subscription goes in for review together with that version, with a picture of the board that says what it costs:

```text
"Plan my walks" (Settings, "How often", after a suggestion) opens Apple's monthly plan: price, canceling, "Restore purchases", "Terms", "Not now".
```

## App privacy

Apple shows this on the app's page. By its definition something is collected when we, or somebody we pass it on to, can still get at it once the answer is out. The app's own file for Apple, `ios/SweetWalk/PrivacyInfo.xcprivacy`, says the same, and so does [our policy](../edge/privacy.mjs). `test/privacy.test.mjs` holds the three together, and it knows every table that our server writes into.

**Nothing is used to track anybody.** Cloudflare runs our server, so all of this is on its computers.

| What it is | Apple's name for it | Linked to somebody | What for | Who else gets it | In our policy |
| --- | --- | --- | --- | --- | --- |
| Orders and tables, and what somebody said yes to | Purchase History | Yes | App Functionality | Swytchcode, Square | An order or a table; A yes that nobody has used yet |
| The area of the place those were for | Coarse Location | Yes | App Functionality | Swytchcode, Square | An order or a table |
| A call somebody had made to order ahead, and what came of it | Purchase History | Yes | App Functionality | Swytchcode, Retell | A call to a place |
| The first name they give for that call, until we know how it went | Name | Yes | App Functionality | Retell | A call to a place |
| What our rules have stopped | Other Data Types | Yes | App Functionality | Swytchcode | Something our rules have stopped |
| The number of somebody who has signed in, from Apple, Google or Facebook or made from their email address, scrambled | User ID | Yes | App Functionality | Nobody | Which devices are yours |
| The email address of somebody who signs in with it, for as long as it takes to send a code there | Email Address | No | App Functionality | Cloudflare | A code for signing in by email |
| The number that their phone made up | Device ID | Yes | App Functionality | Swytchcode | Which devices are yours |
| What Apple calls their phone, for the bells of friends and the one that wakes the app for the coach | Device ID | No | App Functionality | Apple | What Apple calls your phone |
| What a wish was taken to mean | Search History | No | App Functionality | Adaption | What a wish was taken to mean |
| Notes for help with choosing, and tricks they wrote | Other Data Types | No | App Functionality, Product Personalization | Adaption | Notes and tricks |
| What somebody's coach knows: walks they took or passed on, and what they'd like | Fitness | Yes | App Functionality, Product Personalization | Adaption | What your coach knows |
| The number a coach knows a phone by | Device ID | Yes | App Functionality | Nobody | What your coach knows |
| Answers to the weekly question | Product Interaction | No | Analytics | Nobody | Answers to the weekly question |

The email address is on the list because Cloudflare delivers the message, and has the address on its record for 31 days. Our server keeps neither the address nor a line that says whose it was, so it isn't linked to anybody.

Apple takes one answer for each of its names, and that's yes as soon as one row here says so. So a device ID is linked, because the phone's own number is kept beside whoever signed in. What Apple calls a phone isn't. It only lies beside a bell, and our server can't find out whose bell that is. The one for the coach is no different: what the coach knows lies somewhere else, under another number, and neither place has anything of the other. Nor can it find out who typed a wish.

We don't keep notes and tricks. They're on the list because Adaption reads them, and all we can do is ask it to store nothing.

This isn't on the list, and here's why:

| What | Why not | In our policy |
| --- | --- | --- |
| Names, pictures and walks of friends | They wait in sealed boxes that nobody but the two of them can open | Boxes for friends |
| Hours, menus and shows | They're about places, and nobody writes down who asked | What places say about themselves |
| Where somebody is, and a street they typed | Only Apple Maps hears it, which is a part of iOS | |
| When somebody is busy | It never leaves the phone | |
| Their list, their photo, and which places they've been to | They stay on the phone. Walks do too, until somebody turns on their coach | |
| Finished walks in Apple Health, and what was measured on the way | They go from the phone into Health, which is a part of iOS. Whoever turns on steps or calories sees them on the phone. The app keeps none of what was measured, and none of it gets to our server, to the model or to friends. So the answer for Health is no, and Fitness is only for the coach above, which never hears of these numbers | |
| A letter to us | They write it in a mail app of their own | |
| The email address of somebody who asks for the beta | They type it on our website, and the app has nothing to do with that list | Your email address |
| That somebody wrote to our address | They do that in their own mail program, and the app has no part in it | That you wrote to us |

## Age rating

Apple works out the rating from these answers. With them it comes to **13+**, and that's because of the bars.

| Apple asks about | Answer | Why |
| --- | --- | --- |
| Parental controls | No | There are none in the app |
| Age assurance | No | The app doesn't ask how old somebody is. What the law of a single state wants is a question of its own, and **the owner decides** |
| Unrestricted web access | No | A place's own page opens in Apple's browser over the app, without a field for another address. People can follow links there, so **the owner decides**. A yes makes it 16+ |
| User-generated content | No | Nothing somebody writes is published. A name and what a walk is for only go to friends who have said yes |
| Social media | No | There's no feed for everybody, and nobody can look for people |
| Messaging and chat | Yes | A friend can be asked along, with what for, where and when |
| Shared location | Yes | Asking a friend along tells them where somebody will be, and when. Where they are now is never sent |
| Dating | No | Friends are people who already know each other. A yes makes it 18+ |
| Advertising | No | There are no ads |
| Contests | None | There are none |
| Gambling | No | There is none, not even with play money |
| Loot boxes | No | There are none |
| Profanity or crude humor | None | Nasty words in names and invitations are left out |
| Horror or fear themes | None | There are none |
| Alcohol, tobacco, or drug use or references | Infrequent | Bars, breweries and wineries are among the places it can suggest. This is what makes it 13+ |
| Medical or treatment information | None | It gives no medical advice, and claims nothing about anybody's health |
| Health or wellness topics | Yes | It's about going for a walk more often |
| Mature or suggestive themes | None | There are none |
| Sexual content or nudity | None | There is none |
| Graphic sexual content and nudity | None | There is none |
| Cartoon or fantasy violence | None | There is none |
| Realistic violence | None | There is none |
| Prolonged graphic or sadistic realistic violence | None | There is none |
| Guns or other weapons | None | There are none |

Apple wants what a model can say counted as well. Ours chooses from places on a map and copies from their websites, so it adds nothing to this list.

Some of these answers go by how we read Apple's definitions on December 27, 2026. When the form asks something that isn't here, add it with a reason.

## Content rights

Apple asks whether the app shows content that belongs to others, and whether we may. **Yes to both.**

| Whose | What the app shows | Why we may |
| --- | --- | --- |
| Apple Maps | Maps, places and ways there | Apple's terms for people who make apps |
| The US weather service | The forecast and warnings | What it publishes belongs to everybody. The app names it and links to its page |
| OpenStreetMap | What's around the corner of a place, and opening hours | The Open Database License. The app names it beside each fact |
| iNaturalist | Which animal or plant was seen, and when | A fact, with a link to the page it's from. No photos |
| Wikipedia | One sentence about a place | CC BY-SA 4.0, named beside it |
| Ticketmaster | What's on, when and where | Its terms for developers. The app names it and links to its page |
| Square | A restaurant's menu and prices | It's the restaurant's own menu, shown to order from it there. The app names Square and links to its page |
| Places' own websites | Hours, dishes, prices and dates | Facts that they publish, with a link. No texts and no pictures |

[Where things come from](sources.md#whose-terms-apply) has the terms one by one.

## Encryption

The app only uses what iOS brings along, and `ITSAppUsesNonExemptEncryption` says no. Apple doesn't ask again then.
