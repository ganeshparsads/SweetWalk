# Friends

You give somebody your link. They open it, see your name and say yes. From then on each of you sees what the other's finished walks were for, can say sweet to one, and can [ask the other along](#asking-somebody-along): their phone says what for, where and when, and they answer right there.

**It takes no account, and the server in between knows neither of you.** It keeps sealed letters in boxes without a name, and it [rings a bell](#the-bells) when there's something new in one. It can't open a letter, and nothing it keeps says whose it is or who is friends with whom. This page is for somebody who wants to check that, and it says what it can't promise, too.

Nobody needs friends to go for a walk. Until you've given yourself a name for friends or opened a friend's link, there's no key, nobody is asked anything, and nothing about it is on your phone.

## What a friend sees

Four things about a walk you've shown them: what you call yourself, one of eight drawn pictures, what kind of thing it was for, and the day. Nothing about where, at what time or for how long, and nothing about a day without a walk. After five weeks a walk is gone from there again.

They also see when you've said sweet to a walk of theirs, and what you've asked them along to. Those are between the two of you. None of your other friends hears of it.

There's room for 20 friends.

## Asking somebody along

You have dumplings with Maya on the sign, and Maya is a friend in here. Then the button says "I'm in, ask Maya", and that's what it does. No other button tells her anything, and a test presses them all in every order and counts.

- **When nobody's in it yet:** once you've said it's with a friend, "Invite a friend" is on a suggestion, on a plan and on the way there. While it's a suggestion, picking a friend tells them nothing, and the yes gets their name on it. With a plan up the tap that picks them asks them, and it says so.
- **When you know who, before you know where:** under **With a friend** on the start board you can tick one friend or several. They're on every suggestion of that walk, and the yes names each of them: "I'm in, ask Maya and Sam". Until then nobody hears of it, and neither does the helper: what's looked for is the same with a tick as without, and a test compares the two byte for byte. The ticks are for one walk. They're gone after a yes to something new, and when the app has been closed without a suggestion up.
- **When it's several:** each gets an invitation of their own, and nobody reads there who else was asked. Your plan says how it stands with each: "Maya's in. Sam can't." Whoever can't isn't on the sign any more. One button tells all of them when it moves or when you call it off, and it has their names on it. Somebody who isn't a friend any more isn't asked, and it says so.
- **What she reads:** what for, the place, and when to meet, on her own clock and in her own language. That's when you get there, not when you leave. Nothing says where you set out from, how far it is for you, or what else is on your plan.
- **What she can say:** "I'm in" or "Can't", right on the notification or on a board in the app. "Can't" needs no opening of the app, and nobody asks her why. "I'm in" makes it a plan of her own, beside any other she has, with her own way there and her own time to leave, so that you're both there at the same time. When it's too far for her to walk, the app says how far it is, and she can come all the same. If something of her own is on then, the board says that before she answers. With another walk of hers at that time, she's asked which of the two she keeps.
- **What you hear:** "Asked Maya", then "Maya's in" or "Maya can't". Nobody hears that somebody has seen something, is typing, or hasn't answered.
- **When it moves:** up to ten minutes only change her plan. More than that, or another place, and your plan says that she still goes by the old one, with a button that tells her. Then she's asked again. The same goes for calling it off: before you drop a plan that she goes by, the board says that she'd hear of it, and one tap does both.
- **When it's over:** once the time to meet has passed, nothing about it is sent, shown or kept.

A typed name counts, too: "maya", "with Maya" and "Maya" are all her. Two friends with the same name are asked about and never guessed. Somebody who isn't in here is asked the way it always worked: you send them the sign yourself.

## Your key

The first time you give yourself a name for friends, or open somebody's link, your phone makes a key. It has two halves. Friends get the open one. The other one stays in your keychain and does one thing: it works out secrets that only you and one friend can know. That's X25519, in Apple's own CryptoKit.

Your keychain syncs, so your iPad has the same key and with it the same friends. On the way Apple can't read it. If iCloud Keychain is off, the key stays on that one phone, and so do your friends.

On the start board, **With a friend** says how to add one if nobody is a friend yet. Your phone finds that out by itself: without a key there can't be any. If there's a key and it hasn't looked for your friends yet, or the keychain doesn't answer, it says nothing about it.

The key is on [your receipt](#what-goes-out) before it goes anywhere. It's never in the app's own files, in a log or in a backup outside the keychain.

## The boxes

A box has an address, the print of a word, one sealed letter, a number that only goes up, and the day it's thrown away. That's all the server has. The finest time it knows is a day.

| Box | What's in it | Who can open it | How long |
| --- | --- | --- | --- |
| The first one of a link | The name, the picture and the open half of the key of whoever made it | Whoever has the link | 7 days, or until somebody says yes |
| The second one of a link | The same, of whoever says yes | Only whoever made the link | 7 days |
| From you to a friend | All that you show this friend right now: your name and picture, the walks of five weeks, what you've said sweet to, what you've asked them along to, and what you've answered them | This friend | 60 days after it was last written |
| From this friend to you | The same the other way round | You | The same |
| Your own | Your friends, the walks you've shown, your open links, and whom you've blocked | Your own devices | The same |

Where a box is, its word, and the key to its letter are all worked out from one secret, with HKDF and SHA-256 and a line for each that says what it's for and in which direction. For a link, that secret is the 32 random bytes behind its #. For two friends it's what their two keys agree on, together with that link, so every friendship has its own. For your own box it's what your key agrees on with itself.

So an address is 128 bits that look like chance. Nobody can guess one, nobody can ask for a list, and nothing in the server ties one box to another. A box that isn't there, one that's empty and one whose day has come get the same answer, byte for byte.

Reading takes the address. Writing and emptying take the word, too. The server keeps only the print of that word, and comparing takes the same time however close somebody was.

## The bells

A letter lies in its box until somebody looks. So that nobody has to, a bell hangs beside each of the two boxes that friends share. Your phone hangs itself on the bell beside the box it reads. A friend who has left you a letter rings that bell, and then your phone says so.

A bell has an address, the print of a word, and the phones that hang on it: what Apple calls each of them, which of Apple's two services it's from, how often the bell rang today, and the day it's taken down. That's 60 days after your phone last said that it's still there. The address and the word are worked out from what the two of you share, the way those of a box are. So nobody else can ring it, and a wrong word, a bell that isn't there and one that was taken down all get the same answer.

**A knock says what the letter says, only sooner.** It's what for, where and when, and whether that's a question or an answer. It's sealed with the bell's own key, filled up to 1,024 bytes, and nothing around it differs from one knock to the next but 16 bytes that say which knocks take each other's place. Our server hands it to Apple, and Apple hands it to the phone. Neither can open it. What they could show is one sentence for everybody: "A friend asked you along".

**On your phone a small part of the app opens it**, before you see anything, and puts our own sentence there: "Maya: Dumplings at Lucky Fold, tomorrow at 12:10. Coming?" That part knows nothing but this: for each of your friends a name and the key of that one bell. The app leaves those in a place in the keychain that the two of them share, on this phone only. They can be read from the first time you unlock the phone after a restart, because a friend may well ask while it's locked. They're gone as soon as a friend is, and at once when you erase everything. It can't get at the key that everything else hangs on, at the app's files or at the network. A knock it can't open stays the one sentence. When you've told iOS to hide what notifications say, that hides this too.

**A knock never does anything.** The app acts on letters only. So a knock from long ago that somebody sends once more shows nothing new and changes nothing.

A bell rings 12 times a day at most, and four phones can hang on it. Every text in a knock is cut to the length the app allows, cleaned of whatever nobody can see, and never has a link in it.

Your phone hangs up its bells once you have a friend and notifications are allowed. iOS asks for that once: when you tap "Tell me" on the page about friends, which is what a new friend sees there first, or when you pick a reminder on the board that comes up after a yes to a walk. Both times a sentence says before that what it's for. It never asks when the app starts. Without it, without a connection, and with a friend whose app is older, nothing is lost: the letter is there, and a board shows it when the app is opened. Whoever asked reads "Maya sees it when they open the app", and never that Maya was told.

### And one for the coach

One more bell is your phone's own, and nobody rings it. With [the coach](coach.md) on, and "When there's time for a walk" as well, your phone hangs itself there and says at which half hour of the day it wants to be woken. Around then, once a day at most, our server has Apple wake the app. There's nothing in that: no words, no sound, nothing about you, and it's the same for everybody. The app asks the coach, looks at the weather, at your calendar and at what's open, and writes its one reminder for that day anew. What you read is always what your own phone wrote.

For that the server keeps what Apple calls your phone, an address and the print of a word that your phone made up, the half hour, from when it may wake it again, and until when. It doesn't keep whose phone that is, an account, a signature or a kind of walk.

The bell comes down as soon as you turn off the coach, that reminder or notifications, sign out, delete your account or erase everything. Without a connection it comes down once there is one. When you don't open the app for 14 days, our server takes it down by itself, and a phone that Apple doesn't know any more goes at once. Between two wakes there are 20 hours, whatever a phone asks for.

**iOS doesn't promise that a wake comes.** With a low battery, or after you've swiped the app away, it mostly doesn't. So your phone sets its reminders ahead all the same, and they stay until it has found something better.

These bells have 5,000 places of their own and 5,000 wakes a day, so the coach never takes anything from your friends.

## What's in a letter, and what isn't believed

Every letter is filled up to 12,288 bytes and then sealed, with ChaCha20-Poly1305 and a fresh random start. So its length says nothing. The fullest one there can be still fits, and a test makes that one.

The address of the box, the version and the letter's number are sealed in with it. A letter that somebody changed, put in another box, turned around or gave another number doesn't open. The number is in the letter as well, and your phone never goes back to a lower one than it has seen. So a server that puts back an old letter gets nowhere.

What does open is still read like something from a stranger. A name has to be one the app would have taken: a letter in it, 16 characters at most, nothing hidden, and [nothing nasty](#nasty-words). Walks go back five weeks and no further, there are 60 at most, and none is later than tomorrow. Of what somebody asks you along to there are three at most, none more than eight days ahead, and what it's for and the place are words without an address in them. Whatever doesn't fit is left out, and the rest stays.

### Nasty words

A name, what somebody is asked along to and what the place is called are the only words that get from one phone to another. [`Manners.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Manners.swift) looks at each of them twice: when it's written, and again when it arrives. Our server can't do that, because it can't read any of them.

It has a short list of slurs and swear words in English and Spanish, and knows how people write around one: longer, spelled out, with signs, or with letters of another alphabet. A name like that can't be picked, and the page says so. A friend who takes one later keeps the name you know. A link from somebody with one leads nowhere. What for and where are left out, and the rest of the plan stays.

Words that are also people's or places' names aren't on the list, and no list finds everything. For that there's blocking, and a mail to us.

[`shared/friends.json`](../shared/friends.json) says all of this once more for a program, with examples from given keys to addresses, words, sealed letters and knocks. Node's crypto and Apple's CryptoKit both have to come to the same bytes. [`test/friend.mjs`](../test/friend.mjs) was written from that file and shares no line with the app, and the two become friends in our tests.

## One link, one yes

1. Your phone leaves your first letter in a box and gives you the link. The part behind the # is the secret. No browser sends that part to anybody, and neither does the app.
2. Somebody opens it. The app shows them your name and asks. You hear nothing of that, and nothing of a no either.
3. They say yes, and their answer goes into the second box. That one can be written once and never again, so the first yes counts, also when two come at the same moment. Then your first letter is emptied. From here on the link is dead, for reading too.
4. The next time you look, your phone finds the answer. It tells you who said yes, by the name they gave, and you can undo it right there, after one question.

A link that nobody uses is dead after seven days. Until somebody has used it, you get the same one again for the first few of them.

In a message the link opens the app. In a browser it opens a small page that says what this is and how to get the app. That page loads nothing, asks for nothing and doesn't show what came with the link. Its one button hands the link to the app.

## On an iPhone and an iPad

Both have your key, so both find your own box. When both write at once, the later one hears that something newer is there. It reads that, puts both together and writes again. That never loses a walk, and never brings back somebody you've let go.

## Letting go

- **Removing somebody.** Both boxes are emptied, their bell is taken down, and the secret is forgotten. Neither of you sees the other's walks after that. Nobody is told. To them it looks as if you hadn't shown a walk for a while.
- **Blocking somebody.** The same, and the print of their key is remembered. A link from that key looks used up to you, and their yes to a link of yours counts for nothing. Somebody who has only given you their link can be blocked too, right on the board that says so.
- **Telling us about somebody.** On that board, and on a friend's page, there's a mail to us that names them. You read and send it in your own mail app. We can't see names or pictures, so blocking is what helps at once. It's only there in a copy that was built with an address for it.
- **Erasing everything it learned.** It's over on this phone at once. The boxes are emptied, what you've left your friends included, the bells are taken down, and the key is thrown away on all of your devices. Your own box gets a last word, so they know. Whatever can't be reached right then is done the next time you open the app.

## When something goes wrong

- **No connection.** Nothing has happened, and the app says so. If a letter did get through and only the answer was lost, your phone finds that out the next time it looks and puts it right. One thing counts all the same: a yes that did arrive.
- **An answer that got lost.** The very same letter goes out once more, and twice is as good as once.
- **A server that has lost everything.** Your phone and your friends' phones still have what they show, so the boxes fill again when each of them looks.
- **A clock that's wrong.** A number is always higher than the one before it, whatever the clock says. The server counts the days by its own.
- **A friend with an older app.** What only a newer app knows, an older one leaves out. Asked along, it says that you asked, and not what to.
- **No notifications.** Apple can be slow with one, and a phone that's off for more than 12 hours never gets it. The letter is there all the same.
- **Your key is gone,** because the phone was lost and iCloud Keychain was off. Then your friends are gone with it, and there's no getting them back. You start again with new links.

## What goes out

Every request is on your receipt before it goes, in words: "Looked for letters from your friends", "Left a letter only Maya can open: your name, your picture, 1 walk", or "Told Maya's phone that there's something new". You find it under What went out.

The app looks when you open one of the pages about friends. It also looks when you open the app and have at least one friend, and when iOS wakes it for a moment to look at the day ahead. It used to look only on the pages about friends, but then somebody who was asked along heard of it by chance. Whoever has no friends still asks nobody anything, except that while a link of yours is out, it looks once a day whether somebody has said yes.

For the bells our server has to know what Apple calls your phone. So it knows that some bells ring at the same phone, though not whose phone that is or whose bells they are. Whoever doesn't want that turns off notifications for Sweet Walk, and the next time the app is opened, the bells come down. The coach's bell is on the receipt too: "Let our server wake the app for your coach, once a day at 10:00".

The helper has nothing to do with friends and never hears of them.

## Why nobody signs in for a letter

Three ways were held against the same small job: get in, become friends, see what a friend's walk was for.

| | A link, as it is now | Sign in with Apple | A sign-in service, such as Auth0 |
| --- | --- | --- | --- |
| Before your first friend | You give yourself a name | The same, and Apple's sheet | The same, and a web page that takes an email address and a password |
| Becoming friends | The link and a yes | The same | The same |
| What our server knows | Boxes without a name | A number for each of you, and who is friends with whom | The same |
| Who else hears about you | Nobody | Apple | The service, and it keeps your email address |
| On a new phone | Your keychain brings the key | You sign in again | You sign in again |
| After a lost phone, with iCloud Keychain off | Your friends are gone | You sign in again | You sign in again |
| What Apple asks of the app then | Nothing more | That the account can be deleted in the app | The same, and another way in that hides your email address, once people can come in with Google or the like |

So an account would give back one thing: your friends, after a lost phone without iCloud Keychain. For that, everybody would have one more step, and our server would know who is friends with whom. That's why no letter between friends carries an account.

The app does have accounts since the end of December: whoever likes can [sign in](accounts.md), and then their weekly spending limit is for all their devices together. In a copy that can sign somebody in, the pages about friends open once you have, and an invitation waits until then. That's a rule of the app and nothing the letters need. They still go the way this page says: our server doesn't hear that somebody has any, and no box says which device it's from. If you let Apple give the app your name, it's filled in where you'd give yourself one, and it goes to your friends the way any other would.

## Who else we thought about

- **Apple.** It learns that a knock came for a phone, at what moment, and that one of ours sent it. All of them are the same size and say the same sentence. Apple can't tell who rang, or whether it was a question or an answer. Knocks about the same walk in the same direction carry the same 16 bytes, so Apple and our server can tell that two of them belong together.
- **Whoever runs the server.** For our test copies, that's us. While it runs, one could see that some address on the internet asked for some boxes at some moment, and which ones. Somebody who wrote that down for a while could work out that two addresses share a box, so that two people there are friends. The bells say a bit more: which of them ring at the same phone is something the server has to keep. So it can count how many friends some phone has, up to those that never hung up a bell, and see that a phone is woken for the coach, and at which half hour. We don't write down who asked for what. The one thing this part of the server counts is how many wakes for the coach went out on each of the last seven days, how many Apple took and how many phones were gone. Those are three numbers, with nothing about any phone. Cloudflare counts the knocks from one address for a minute, to turn away a flood, and like any host it could see where a request comes from.
- **Whoever gets hold of what the server keeps.** They have random addresses, letters of one size, numbers and days, and for the bells what Apple calls some phones. With that and our key for Apple they could make those phones show the one sentence, or wake the app, and nothing else. For up to an hour the pass that our server shows Apple lies there too. A number says on which day its box was first written, and about how often since. Cloudflare can bring back what was in there for up to 30 days. What comes back are the same sealed letters.
- **Somebody who reads the network.** They see that your phone talks to our server, and how much. From that they could guess how many boxes it asked for, and so about how many friends you have.
- **Somebody who found your link.** Before it's used, they can see your name and picture and say yes in your friend's place. That's why you hear who it was. After it's used there's nothing to see.
- **Somebody you've removed or blocked.** They know what you showed them until then. The boxes are empty, and nothing new comes. Their phone may go on leaving its own letter where nobody looks, and that's thrown away 60 days after it stops.
- **A friend with a changed app.** Both of you know the word to both of your boxes. So they could write a letter in your name, but it goes to nobody but themselves. At most it looks as if you'd said sweet to a walk of theirs, or asked them along. They could also spoil the two boxes you share, and ring your bell 12 times a day, with words of up to 48 characters in our own sentence and under the name you know. Removing them ends that at once. Your other friends don't notice any of it.
- **Somebody with the app's key.** Every copy of the app has it. It keeps out noise and protects nothing. What protects a letter is that nobody can work out where it is or open it. Somebody with that key could use up the 5,000 new boxes there are in a day, or the 200,000 there are in all. Then nobody new could become friends for a while, and everybody who is would go on as before. They could also take the 5,000 places for the coach's bells. Then other phones write their reminder without being woken, as they do without a signal. To have a phone woken they'd need to know what Apple calls it, and nobody can find that out from here: a phone that Apple knows and one it doesn't get the same answer.
- **Us, changing the page.** The small page in the browser comes from our server. Somebody who took that over could make it read what's behind the #. When the app is there and the link opens it, that page is never loaded.

## What it can't promise

- Nobody checks a name. Somebody who calls themselves Sam may not be Sam. Ask the person you gave the link to.
- Somebody who starts over with a new key can't be recognized, not even if you've blocked them. But nobody becomes your friend without a yes: either yours, or one to a link that you gave away.
- What a friend has seen, they've seen. Letting go doesn't take it back, and they can tell others.
- "Asked Maya" means that Apple took the notification for Maya's phone. Nobody can promise that it was shown, or read.
- Your keychain outlives the app. If you delete Sweet Walk and get it again, your friends are back. To let go of them for good, erase everything first.
- Two people who share one Apple Account are one person here.
- Setting off is a button, so a walk is what somebody says it was.

## Try it

`npm start -- --simulator` has the boxes too, in memory, for a simulator on the same Mac, and `npm start -- --lan` for a phone on the same Wi-Fi. Both write the address into your `ios/Local.xcconfig`, so build the app again. Let Xcode sign it, for a simulator too: an app without a signature can't use the keychain, and then the pages about friends say that there's no signal. Then let the other person be a program:

```sh
node test/friend.mjs                   # makes a link, for you to open on the phone
node test/friend.mjs 'http://…#…'      # says yes to a link from the phone
```

It has a name, a picture and a key of its own. Type `food` and it shows your phone a walk, `sweet` and it likes yours, `look` and it tells you what it sees of you, `remove` and it's gone. `along` asks you along to dumplings tomorrow, `move 20` makes that 20 minutes later, and `off` calls it off. When you ask it along, it says so within ten seconds, and `in` or `cant` answers. With `--at https://walk.your.domain` it does the same at Cloudflare. To try it with two devices, they need two Apple Accounts.

At Cloudflare a phone with the app from TestFlight rings, once [Apple's key](#a-key-from-apple) is there. One that got it from Xcode doesn't, and sees the question when the app is opened. A server on your own Mac can't ring anybody and says so, but a simulator can: type `push`, and the last knock is written into a file, ready for `xcrun simctl push booted app.sweetwalk.ios`. The program tells you the whole line.

A wake for the coach needs no server at all. Write `{"aps":{"content-available":1}}` into a file, and `xcrun simctl push booted app.sweetwalk.ios` with that file wakes the app on a simulator, the way our server does. `simctl` says that the notification has no user visible content, or waits for ever. The app is woken all the same, and the simulator's log has a line for it, with `SBBackgroundFetchTask` and what the app answered.

Made-up friends come without any server: `-staged start -page friends`, with `-friends nobody`, `invited`, `asked`, `joined`, `away` or `drops`, and `-link sams` for a friend's link that has opened the app. In the town called `today` she asks for a quarter to one today, which is when the walk on `going` is. In the town called `asked` a friend asks you along to dumplings. In `eager` whoever you ask is in at once, and in `busy` nobody can. `-far` puts every friend's place too far away to walk, `-staged together` is a plan that a friend was asked along to, and `-staged going -page bring` is the page for picking one.

## Put it live

1. `node edge/cloud.mjs` puts the boxes up beside [the runner](runner.md#where-it-lives), in an object of their own. It writes the address into your `ios/Local.xcconfig`. A copy of the app without that address has no friends at all: no page, no button, no door.
2. For a link to open the app by itself, Apple has to know that this address is yours. Put in the number Apple knows your team by, ten letters and digits: `npx wrangler@4.177.0 secret put APPLE_TEAM --name detour`. Then switch on Associated Domains for the app's ID in your Apple account. Until then the link opens the small page, and the button there opens the app.
3. For the copies in TestFlight, `HELPER_FRIENDS` goes into the workflow, see [From main to a tester's phone](releasing.md#the-apple-accounts-owner).
4. For the bells, [a key from Apple](#a-key-from-apple). Without it everything else works, and whoever asks somebody along reads "Maya sees it when they open the app".

The app's privacy manifest says that we keep a device ID, and one of the two reasons is what Apple calls your phone. That one is tied to nobody, see [App privacy](store.md#app-privacy). The letters aren't in there. By Apple's definition data is collected when somebody other than you can get at it, and nobody but the two of you can open those.

On a computer at home the link starts with `http://` and an address made of numbers. iOS doesn't open an app for those by itself, so there you go by the small page.

### A key from Apple

The owner of the Apple account does this once.

1. At [developer.apple.com](https://developer.apple.com/account), open Certificates, Identifiers & Profiles, then Identifiers, then the app's ID `app.sweetwalk.ios`. Switch on Push Notifications and save. The part that opens knocks has an ID of its own, `app.sweetwalk.ios.knock`, and needs nothing switched on. Xcode makes that ID when it signs the app for the first time.
2. Under Keys, click +, name it Sweet Walk, and check Apple Push Notifications service. For its environment choose Production, and limit it to the topic `app.sweetwalk.ios`. Then nobody could do anything else with it. Continue, Register, Download. Apple hands out that file once and never again. Beside it stands the Key ID, ten letters and digits.
3. Move the file to `.runtime/push-key`, which git ignores. Then, in the repo's folder:

   ```sh
   npx wrangler@4.177.0 secret put PUSH_KEY --name detour < .runtime/push-key
   npx wrangler@4.177.0 secret put PUSH_KEY_ID --name detour
   ```

   The second one asks for the Key ID. The server also needs `APPLE_TEAM`, the one from step 2 above.

**It rings copies from TestFlight and the App Store, and no others.** A copy that Xcode put on a phone belongs to another service of Apple's, for trying things out, and this key is refused there. The app says which of the two its phone belongs to, and the server doesn't even try the other one. Such a phone stays on its bells, and whoever asks reads "Maya sees it when they open the app".

The key is a secret of the part of our server that keeps the boxes. The container that reads strangers' websites never gets it, and neither does the app. Whoever had it could ring the phones whose names at Apple they know, with any words they like. So if it gets out, revoke it under Keys at Apple, make a new one and put that in its place. Nothing else changes.

## Where it is

| | |
| --- | --- |
| What both ends say, with examples | [`shared/friends.json`](../shared/friends.json) |
| The boxes, and their door | [`edge/friends.mjs`](../edge/friends.mjs), and [`server/friends.mjs`](../server/friends.mjs) for a computer at home |
| Ringing a phone at Apple | [`edge/push.mjs`](../edge/push.mjs) |
| The small page, and the file for Apple | [`edge/page.mjs`](../edge/page.mjs) |
| What any way of keeping friends has to promise | `Crew` in [`Friends.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Friends.swift). Another one could take the place of this one, and no page would change |
| Letters, and what they're put together from | [`Letters.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Letters.swift), [`Book.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Book.swift), [`Boxes.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Boxes.swift) |
| What a friend is asked along to, and what a knock says | [`Along.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Along.swift) |
| Who is ticked for a walk, and what a suggestion says about them | [`Party.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Party.swift) |
| What a plan knows about whoever comes along | [`Together.swift`](../ios/SweetWalkKit/Sources/SweetWalkCore/Together.swift) |
| The boards for it, and the one button that asks | [`AlongScreens.swift`](../ios/SweetWalk/Screens/AlongScreens.swift), and "With a friend" in [`StallModel.swift`](../ios/SweetWalk/StallModel.swift) |
| The part that opens a knock | [`Knock.swift`](../ios/SweetWalkKnock/Knock.swift). What it says is decided at `Rung` in `Along.swift` |
| The keychain, the names beside the bells, and the one file on the phone | [`Keyring.swift`](../ios/SweetWalk/Services/Keyring.swift) |
| The tests, which run against the server's own code | [`LettersTests.swift`](../ios/SweetWalkKit/Tests/SweetWalkCoreTests/LettersTests.swift), [`AskingTests.swift`](../ios/SweetWalkKit/Tests/SweetWalkCoreTests/AskingTests.swift), [`WalkTogetherTests.swift`](../ios/SweetWalkKit/Tests/SweetWalkCoreTests/WalkTogetherTests.swift), [`PartyTests.swift`](../ios/SweetWalkKit/Tests/SweetWalkCoreTests/PartyTests.swift), [`test/friends.test.mjs`](../test/friends.test.mjs) |
| The tests on what a tap says, and on what that part can read | [`test/screen.test.mjs`](../test/screen.test.mjs), [`test/knock.test.mjs`](../test/knock.test.mjs), [`WithFriendsTests.swift`](../ios/SweetWalkTests/WithFriendsTests.swift) |
