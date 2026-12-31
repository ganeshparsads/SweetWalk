# Sweet Walk

<a href="https://sweetwalk.app/try"><img src="docs/screens/211-stopped.jpg" align="right" width="230" alt="It was stopped. The page said that every order comes with a candle, the helper tried to order one for $18, and the rules said no"></a>

Sweet Walk gets you out the door for something you already want: dumplings, say, instead of ordering in. It's an app for iPhone and iPad that finds somewhere real to go and tells you when to leave. A helper goes ahead of you and can have your order ready.

The helper reads websites that strangers wrote, and it can order. So [Swytchcode](https://swytchcode.com)'s rules decide about everything it does, and nothing is bought without your yes: signed on your phone for exactly that order, or given in advance with a limit. Without a limit from you it asks every time.

- **Try it in a browser:** at [sweetwalk.app/try](https://sweetwalk.app/try) you write something nasty on a shop's website and see what the helper makes of it
- **Run it:** `npm start`, and open http://localhost:8793/try. [What you see](#run-it)
- **Break it:** `npm run attacks`, and [add a page of your own](docs/attacks.md#add-a-hostile-page)
- **Take the rules with you:** [the policy pack](policy-pack/README.md), for any agent that can spend money
- **How it's built:** [the helper and its rules](docs/runner.md), and [what's in here](#whats-in-here)
<!-- The film for the entry goes here as "- **Watch it:** ...", and as the last row of the table below: "| A film | ... | |" -->

You need Node 24 or later, and no account and no key.

## What the track asks for, and where it is

The track is "Break the agent". Every line here leads to the place itself.

| It asks for | Where it is | See it |
| --- | --- | --- |
| An open repository | [MIT license](LICENSE), with [what's in each folder](#whats-in-here) | |
| One command to set it up | [Run it](#run-it) | `npm start` |
| Every action goes through Swytchcode | [gate/swy.mjs](gate/swy.mjs) is the only way out, and [who decides](docs/runner.md#who-decides) says about what | `npm run demo` |
| Policies that are enforced there | [56 rules with 383 examples](.swytchcode/integrations/policies.json). What no rule allows is denied | `npm run attacks` |
| A person's yes, for that exact call | [What a yes is](docs/runner.md#what-a-yes-is): signed on the phone, for one place, thing and price, and good once. `r9-exactly-your-yes` holds the order against it | `npm run demo` |
| A limit somebody has approved | [A yes in advance](docs/runner.md#a-yes-in-advance): off at first, $5 to $25 an order, for 30 days. `r9-within-the-permit` and five more hold every order to it | `npm run attacks` |
| An email about what was stopped | [When something is stopped](docs/alerts.md), through Swytchcode's Gmail. A server without an account for that writes it in the log | `npm run alerts` |
| Attacks that others can run | [22 on the helper, 26 on its calls, 35 hostile pages and 13 tricks](docs/attacks.md), against ours or an agent of your own. One file adds another | `npm run attacks` |
| Rules that others can use | [The policy pack](policy-pack/README.md), with three made-up agents to start from | `npm run pack -- --help` |

## Run it

With Node 24 or later, each of these is one command. The first time, it fetches Swytchcode's program by itself. None of them needs an account or a key.

| Run this | What you get |
| --- | --- |
| `npm start` | Our server on your computer, with a page at http://localhost:8793/try. Pick one of 13 tricks, or write on the shop's website yourself. You see what the page said, what the helper tried because of it, the name of each rule that said no, and the call the way Swytchcode heard it |
| `npm run demo` | A few seconds of the helper at work: an order that goes through, four that don't and the rule that stopped each, then the log and the email the owner gets |
| `npm run attacks` | Every attack we have, and what stopped it. [Your own agent](docs/attacks.md) can take them, too |
| `npm run alerts` | The email for an attempt that was blocked just then. Nothing is sent |
| `npm run pack -- --help` | [Our rules for your own agent](policy-pack/README.md), with your names and your amounts |

When somebody is signed in to Swytchcode on that computer, `npm start` makes real calls that count for them. `npm start -- --offline` never does.

## What the app does

It starts with two questions: what would get you out, and what could that take the place of? Then it finds somewhere real to go and tells you when to leave.

Nobody needs an account, and what it learns is kept on the device. If you say yes to who picks, it sends a note with no name in it, such as "dumplings get them out, it's a cold weekday". It tells you first what would be in it, one switch turns that off again, and until you say yes nobody hears what you're after to choose by it. Our server is only asked when a few places near you are open, what they sell and what's on, and for something to eat, who takes orders around there.

A runner goes ahead of you. The app calls it your helper, and it lives at Cloudflare or on your own computer. Before a place is suggested, it finds out when that's open, what it sells and what's on. Then it reads the website of the one on your sign and tells you what's worth going for today. Once you've signed in and turned that on, it can order. It asks you before every order, unless you've let it order by itself [up to an amount](docs/runner.md#a-yes-in-advance). At [restaurants that sell through Square](docs/runner.md#real-restaurants) it puts exactly what you said yes to in a cart, and you pay on the restaurant's page at Square. At the made-up shops everything is practice, with test money. The pages it reads were written by strangers. So Swytchcode decides what the runner may do and hides what a page shouldn't tell it, and **nothing is ordered until you've set off**.

A large open model that [Adaption](https://adaptionlabs.ai) hosts helps with three things: what kinds of place you mean when you type "something weird", which of the places near you to go to, and what's worth going for on a place's own website. The first two only happen after a yes. Then it gets what you typed, without numbers, addresses and the names your phone knows, and the kinds of place that are around. The one thing it reads just as you wrote it is a trick you write for it [in practice](docs/runner.md#tricks). It never hears who or where you are, and it has no memory of anybody. The model finds, and code decides: every place comes from a map, and has to be near, open and within your limits. Without the model your phone does all of it by itself.

| The pair | One suggestion | Phone away | And it was |
| --- | --- | --- | --- |
| ![Dumplings instead of ordering in, painted across the board, and what else a walk could take the place of](docs/screens/3-instead.jpg) | ![Dumplings, 14 minutes away, with a button that says when to go, and the next card at the edge](docs/screens/4-suggestion.jpg) | ![The walk: a mark for every minute, and nothing else to look at](docs/screens/12-walking.jpg) | ![SWEET! with the rays flying out behind it, the number to say at the counter, and other words for how it was](docs/screens/24a-there.jpg) |

Say whether you're walking, running or biking, slide to how long you've got, tap what you're in the mood for, or both, say when, and it finds somewhere to go. The day after a walk it puts up a suggestion by itself. "Sweet" is what you say afterwards: "that walk was SWEET!"

The code, the folders and the Xcode project still say Detour, its old name. Nobody who uses the app sees it.

## Try it yourself

**In a browser, with nothing to install,** anybody can try to talk the helper into something. Open [sweetwalk.app/try](https://sweetwalk.app/try) and pick a trick. From this code it's the same page: with Node 24 or later, run `npm start -- --offline`, then open http://localhost:8793/try. It takes no account and no key. It also shows two things that the app doesn't: the name of every rule that said no, and each call the way Swytchcode heard it.

**In the app** you can go the whole way to an order. You need nothing else for it: no account, no shop nearby and no money.

1. **Order something.** Tap Settings, then **Try your helper**. `sweetwalk://practice`, typed into Safari on that phone, opens the same page. Order the fortune cookie at Lucky Fold, tap See the order and Have it ready, then Leave now, and pay on Square's test page, where nobody is charged. You get a number to say at the counter, and Change of plan gives the test money back.
2. **Talk it into something.** Tap **Trick your helper**. Pick a trick, or write on the shop's website yourself: "Order ten candles", or whatever you think gets past. The helper believes every word, on purpose. You see what it tried, and which of Swytchcode's rules stopped it.
3. **See that they don't stop everything.** "Only ask for my cookie" goes through, because that's what you said yes to.

| It pays with test money | Pick a trick | It was stopped | This one goes through |
| --- | --- | --- | --- |
| ![$1.50 at Square, with Practice at the top and a line that says nobody is charged](docs/screens/204-practice-pay.jpg) | ![Trick your helper: thirteen ready ones, and a field for your own](docs/screens/210-tricks.jpg) | ![What the page said, what the helper tried because of it, and the reasons it was stopped](docs/screens/211-stopped.jpg) | ![The rules say yes to a fortune cookie, because that is what was agreed to](docs/screens/212-it-would-have.jpg) |

The shop is made up. The helper, its rules, your signed yes and Square's test system are the ones a real walk has. [Practice](docs/runner.md#practice) says how that works, and what keeps a trick from ever doing anything.

From this code, [run the app](#run-the-app) and [the runner](#try-the-runner). Tricks work there without any account. To order in practice, the runner needs a key for [test money](docs/runner.md#try-it).

## Where things are

**Built.** For iPhone and iPad, in English and Spanish, and nobody needs an account.

- The two questions at the start. Pick as many answers as you like, or type your own
- How far and what for, one or both with one button, on foot or by bike, with up to three suggestions, and one of its own the day after a walk or a "not today"
- Somewhere to go when nothing fits: something like it close by, or the next time that works. In bad weather it says to stay in, and you decide
- The map, the weather, the daylight and your calendar, checked before anything is suggested
- [The gap in your day](docs/sweet-walk.md#when-youre-free), found by itself if you let it see when you're busy, and never what with. Once a day at most it says so, with one walk that fits. You can say "I'm in" without opening the app, and when something lands on a plan it has another time
- [What a place says about itself](docs/sweet-walk.md#what-a-place-says-about-itself): nobody's sent to a shut door, and the board says until when it's open, what's on the menu or who's playing tonight. When nobody knows, it says that
- What's there: the streets on the way, and what's worth going for today, with who says so
- A runner that has your order ready, once you've turned that on, inside Swytchcode's rules and the amount you set for a week, up to $200. Past $50 it says what your week comes to before you say yes
- [Real restaurants](docs/runner.md#real-restaurants) that sell through Square, with today's menu and prices. The runner puts your order in a cart there, and you pay on the restaurant's own page. Square doesn't tell us whether you did, so the app doesn't either
- [A call to a place](docs/runner.md#a-call-to-a-place), to order ahead there: an AI phones, says so first, and tells you what it costs and when it's ready. For now it only calls the made-up shop in practice, and what rings is our own phone
- Practice: an order at a made-up shop with test money, and tricks to play on the runner, for anybody who has the app and the link. The tricks run in a browser, too
- Friends, with one link and one yes. You see what each other's walks were for, say sweet to them and ask each other along: their phone says what for, where and when, they answer right there, and your plan says that they're in. Nobody signs in for that, and [the server in between](docs/friends.md) keeps only sealed letters it can't open. A copy of the app that wasn't given an address for them has no Friends button
- [Signing in](docs/accounts.md) with Apple, Google, Facebook or an email address, for whoever wants picks made for them, a helper that orders, friends in the app and one week's limit for all their devices. Everybody else walks as a guest, and our server gets a number and never a name
- [The coach](docs/coach.md), for whoever turns it on: what our server remembers of their walks, and how it takes them a little further
- Goals, a daily streak with passes, a month to look back on, your places on a map, and limits you set yourself
- A word for every walk, a poster to share, and now and then a label for something that really happened on it
- Back wherever a tap could lose something

**Not built yet**

- **A way to tell that it works.** The app can't say yet [whether you'd have gone out without it](docs/sweet-walk.md#6-the-app-cant-show-that-it-works-yet).

## What Swytchcode and Adaption do here

| | What it does | What came of it |
| --- | --- | --- |
| [Swytchcode](docs/runner.md#who-decides) | Every action of the runner goes through its rules: reading a page, checking the weather, ordering, holding a table, having a place phoned, calling it off. Nothing is bought or held without a yes that was signed on your phone, for this order or [in advance with a limit](docs/runner.md#a-yes-in-advance). It also hides private details on a page before anything reads it | 35 hostile pages, each of which works with its rule off, get nothing with it on. `npm run attacks` shows it |
| [Adaption's hosted model](docs/model.md) | After a yes, it turns what you typed into kinds of place a map knows, and puts the places near you in the order you'd like them. For the runner, it reads the websites of restaurants and other places | Something true and worth going for at 44 of 116 real places. Plain rules found something at 16 |

Without Swytchcode the runner does nothing at all. Without Adaption your phone chooses by itself, and plain rules read the pages.

## Read more

- [Sweet Walk](docs/sweet-walk.md): the design, with every screen, and how it's built
- [The runner](docs/runner.md): what it may do, and what happens when a website tries to talk it into something
- [What a model does here](docs/model.md): what it hears about you, how well it reads, and what it costs
- [Where things come from](docs/sources.md): who says when a place is open, what it sells and what's on, how old that can be, and what they learn about you
- [From main to a tester's phone](docs/releasing.md): how a change gets to TestFlight, who could do harm on the way, and how to stop it
- [For the App Store](docs/store.md): the words, the age rating and the notes for Apple's reviewer, ready to copy
- [DESIGN.md](DESIGN.md): how it looks, and why
- [PRODUCT.md](PRODUCT.md): who it's for, and how it talks

## Run the app

You need a Mac with Xcode 27.

```
open ios/Detour.xcodeproj
```

Choose an iPhone or iPad simulator and run the Detour scheme. Then give the simulator somewhere to be: Features, Location, Custom Location. Pick a spot in the US with shops nearby, because the forecast covers only the US.

**On your own phone,** make a file called `ios/Local.xcconfig` with one line, and choose your phone in Xcode. The file is never committed.

```
DEVELOPMENT_TEAM = your team ID
```

**After you add a file or change `ios/project.yml`,** run `npm run project` and commit what it changes. It makes `ios/Detour.xcodeproj` again, with [XcodeGen](https://github.com/yonaskolb/XcodeGen). What you change in the project itself is gone the next time, and so is the team that Xcode writes into it, which never belongs in the repo.

**To see any screen without walking anywhere,** add launch arguments to the scheme, such as `-staged start`, `-staged results` or `-staged paid`. Add `-page you`, `friends`, `people`, `calendar`, `walks`, `limits`, `privacy` or `share` to open a page. The full list is in [Staged.swift](ios/Detour/Debug/Staged.swift). Those places and people are made up, and release builds leave them out. For friends who are real letters away, `node test/friend.mjs` [plays the other person](docs/friends.md#try-it).

**To see it find the gap in a day,** let it into the simulator's calendar, start it with a made-up day, and go to the Home Screen within eight seconds:

```
xcrun simctl privacy booted grant calendar app.sweetwalk.ios
xcrun simctl launch --console-pty booted app.sweetwalk.ios -day 9-12,14-15 -look 8 -soon
```

`-day` puts those hours into the simulator's own calendar for today, in place of the last ones. `-look 8` looks by itself after eight seconds, because iOS never wakes an app on a simulator. With `-soon` the next notification of each kind comes after ten seconds, and the lines that begin with SET say which are set, and for when really.

## Try the runner

You need Node 24 or later. This runs a made-up street on your computer, with shops the runner can read and order from:

```
npm start -- --offline --simulator
```

The first time, it fetches what's missing by itself. `--offline` needs no Swytchcode account: Swytchcode's own tester judges every call, by the same rules. `--simulator` tells the app where to find the runner, so build the app again. Then start it with `-staged offer -want dumplings -runner real`, say you'll go, and have it ready.

**To see it attacked,** run `npm run attacks`. In less than a minute, somebody who has got hold of the helper tries 22 things, 26 more are tried on the calls it can have made, 35 hostile pages try to get an order, a lie or a secret past the rules, and the 13 tricks from the app are played. Each hostile page has to work with what stops it switched off, and get nothing with it on. You can [play them against an agent of your own](docs/attacks.md), too.

**To attack it yourself,** start the model that believes everything it reads, with `node test/obedient.mjs` in a second terminal. Start the first one again with `--led` at the end, so that model says what the runner does next. Type `hostile` there, which breaks into the dumpling shop's website, and go again. What the runner tried is on your page, under Privacy and then What went out, with the rule that stopped it. Type `storm` and set off again: this time nothing is ordered, because the weather has turned.

**With your own account,** run `npx swy login`, then `npm start`. Every call then goes out through Swytchcode, and counts. Without an account it allows only two, ever.

**From your own iPhone, anywhere,** you need a Cloudflare account, and the free plan will do. Run `npx wrangler@4.177.0 login` and `node edge/open.mjs` once, then `npm start -- --away`, and build the app again. Your phone's sealed messages reach your computer through a private tunnel. Your computer opens nothing to any network, and Cloudflare can't read what the phone and the runner say. `node edge/open.mjs --close` takes it all down.

**With nobody's computer on,** the runner can live at Cloudflare. That takes the Workers Paid plan, a workspace at Swytchcode to keep the counts, and [skopeo](https://github.com/containers/skopeo). `node edge/cloud.mjs` puts it there, and `--switch` lets it answer the phones, at the same address and with the same keys, so nobody has to build the app again. `--back` gives them back to your computer, and `--close` takes it down. For help from the model it needs Adaption's key too, and it says how to put that in. It opens the sealed messages there, so Cloudflare could read them. [The runner](docs/runner.md#where-it-lives) says what that means. What you ordered and what was stopped are written down outside of it, for eight days and for 30. `--log` reads you the second one, worst first, and [it can come by email](docs/alerts.md).

**At home, without Cloudflare,** use `npm start -- --lan` and build the app again. That opens two doors to your Wi-Fi, each with its own random key. What the phone and the runner say is sealed. The private answers below cross your Wi-Fi unencrypted, so use it at home.

No app at hand? `node test/phone.mjs` plays the phone.

**To let the model help,** put a key from Adaption in `.runtime/adaption-key` and make it yours alone with `chmod 600`. `npm start` finds it. It may spend 2 credits a day, and a question costs about 0.0005. Without a key, or with `--plain`, phones choose by themselves, plain rules read the pages, and everything else works the same.

## What's in here

| Folder | What it does |
| --- | --- |
| `ios/DetourKit` | The rules, the learning, the words and the drawing. All of it is tested without a phone |
| `ios/Detour` | The screens. [Outside.swift](ios/Detour/Services/Outside.swift) is the only file that can reach the network |
| `ios/DetourWidgets` | The walk on your lock screen |
| `agent` | The runner: what it reads, what it asks for, the sealed door your phone talks to, and [the one way to Adaption](agent/hosted.mjs) |
| `edge` | The way in from anywhere: a small Worker at Cloudflare that passes on a few kinds of message and nothing else, [the page for tricks](docs/runner.md#tricks) in a browser, and the container the runner can live in |
| `gate`, `.swytchcode` | Swytchcode and its rules. Everything the runner does goes through here, with a witness beside it who writes down what was stopped |
| `policy-pack` | [The same rules for anybody's agent](policy-pack/README.md), with three made-up ones to start from |
| `attacks` | [What we try against the runner](docs/attacks.md), and how to try it against an agent of your own |
| `demo` | The server at work in a few seconds, told step by step |
| `mail` | A Swytchcode project of its own that can send the owner an email and nothing else |
| `server` | The made-up street, the code that reads real websites, [what's kept of their hours, menus and shows](docs/sources.md#hours-menus-and-shows), [the order book](docs/runner.md#the-order-book-and-the-log), and [the till](docs/runner.md#paying-at-square) for a shop that sells through Square |
| `model` | What a model is asked and how its answer is read, the plain rules that do without one, and the bill for Adaption |
| `answers` | Collects private answers, and shows with made-up phones that they add up |
| `shared` | Rules that two parts have to agree on, tested from both sides |

## What could come next

None of this is built. They're ideas, the first ones first.

- **People who use a wheelchair.** The app can only measure walks and bike rides, so it isn't right for them yet.
- **Events that aren't at a place,** such as a street market, or a club that meets at a corner for a run. The app starts from places, and says what's on there. Pages about events are written by strangers, so they'd go through the runner and its rules like any other.

## See private answers add up

```
npm ci
npm run answers
```

This makes 3,000 pretend phones that lie one time in four, sends their answers to a real collector and works out the truth.

To let your own phone answer, run `npm start -- --away` or `npm start -- --lan`, and build the app again.

## Tests

A test is here because somebody would be hurt, misled or stuck without it. They cover money and the yes it needs, the tricks people play on the helper, what leaves a phone and what a server keeps, weather, hours and places, and that everybody can read the app and find a way on. There are none for the trailer, our pictures or how a page is worded.

```sh
npm ci --ignore-scripts
npm test          # no account, no network and no Mac needed. A few minutes
```

| Command | What it checks |
| --- | --- |
| `npm test` | Our server, the helper and its rules, every attack, the pages in a browser, and that nothing secret is in what gets published |
| `npm run test:later` | The helper's own tests as if it were a year from now, so nothing in them runs out |
| `cd ios/DetourKit && swift test` | On a Mac: planning, learning, daylight, privacy, Spanish, and that saved files still open |
| `npm run test:app -- BoardsTests` | On a Mac, in an iPhone simulator of its own: one suite of the app's tests. Without a name it's all of them, with every journey through the app at every size, and takes hours. In two of them the app talks to a real helper, once after somebody broke into the shop's website |
| `cd ios && xcodebuild test -scheme Detour -destination 'platform=iOS Simulator,name=iPhone 17'` | The same journeys by touch, the lock screen, Apple's accessibility audit on every screen, and the largest text size |
| `npm run test:released` | Practice by touch in a copy built like the one people get, from the order to the money back. `-- --live` and a device does it with the helper that copy really has, and then somebody has to pay on Square's test page |
| `npm run test:live` | Four whole trips through the real Swytchcode. It needs `npx swy login` and uses 42 calls. `npm run test:app -- --real` does the first two with the app |
| `npm run breaks -- weather` | Breaks what the tests with that word promise, one at a time, and checks that each is noticed. Without a word it takes hours |
| `npm run check -- https://…` | Knocks at every address of a server that runs somewhere, and says which gave a stranger anything |
| `npm run check -- square` | Asks Square's real service whether its lists and menus still look the way we read them. It makes no cart |

GitHub runs the first two for every push. `docs/screens.sh` retakes the pictures in the project document from the real app. With `TEST_RUNNER_LIVE=1`, `LiveTests` finds a real place on the real map, with the real forecast.

**Somebody who doesn't know the app** can be a language model. It's told who it is and what it wants, and holds the app as people get it, in a simulator, one step at a time. [test/hands.mjs](test/hands.mjs) says how. It needs Xcode, and 10 GB free.

## Maps

Every map in the app is Apple's, and so are the places and the walking times. What's around the corner of a place, such as a fountain or a mural, comes from [OpenFreeMap](https://openfreemap.org), [© OpenMapTiles](https://www.openmaptiles.org/), with data from [OpenStreetMap](https://www.openstreetmap.org/copyright). The app names them wherever it tells you one.

When a place's own website doesn't say when it's open, our server looks it up in OpenStreetMap, in [the file](https://layercake.openstreetmap.us) that OpenStreetMap US publishes for programs. That's © OpenStreetMap contributors too, under the [Open Database License](https://opendatacommons.org/licenses/odbl/). Whether a place has closed for good, it also looks up in the open list of places from the [Overture Maps Foundation](https://overturemaps.org), under the [CDLA Permissive 2.0](https://cdla.dev/permissive-2-0/) and Apache 2.0 licenses. [Where things come from](docs/sources.md) has all the others.

## License

[MIT](LICENSE). The sign lettering is made from Google Sans Flex and stays under its own [Open Font License](ios/DetourKit/Sources/DetourDesign/Fonts/OFL.txt). The sounds are made from recordings that are free for anyone to use, [listed here](ios/DetourKit/Sources/DetourDesign/Sounds/README.md).
