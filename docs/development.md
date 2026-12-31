# Development

How to run Sweet Walk from this code, what each folder is for, and how to test it. The code still says Detour, the app's old name.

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

**To see any screen without walking anywhere,** add launch arguments to the scheme, such as `-staged start`, `-staged results` or `-staged paid`. Add `-page you`, `friends`, `people`, `calendar`, `walks`, `limits`, `privacy` or `share` to open a page. The full list is in [Staged.swift](../ios/Detour/Debug/Staged.swift). Those places and people are made up, and release builds leave them out. For friends who are real letters away, `node test/friend.mjs` [plays the other person](friends.md#try-it).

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

**To see it attacked,** run `npm run attacks`. In less than a minute, somebody who has got hold of the helper tries 22 things, 26 more are tried on the calls it can have made, 35 hostile pages try to get an order, a lie or a secret past the rules, and the 13 tricks from the app are played. Each hostile page has to work with what stops it switched off, and get nothing with it on. You can [play them against an agent of your own](attacks.md), too.

**To attack it yourself,** start the model that believes everything it reads, with `node test/obedient.mjs` in a second terminal. Start the first one again with `--led` at the end, so that model says what the runner does next. Type `hostile` there, which breaks into the dumpling shop's website, and go again. What the runner tried is on your page, under Privacy and then What went out, with the rule that stopped it. Type `storm` and set off again: this time nothing is ordered, because the weather has turned.

**With your own account,** run `npx swy login`, then `npm start`. Every call then goes out through Swytchcode, and counts. Without an account it allows only two, ever.

**From your own iPhone, anywhere,** you need a Cloudflare account, and the free plan will do. Run `npx wrangler@4.177.0 login` and `node edge/open.mjs` once, then `npm start -- --away`, and build the app again. Your phone's sealed messages reach your computer through a private tunnel. Your computer opens nothing to any network, and Cloudflare can't read what the phone and the runner say. `node edge/open.mjs --close` takes it all down.

**With nobody's computer on,** the runner can live at Cloudflare. That takes the Workers Paid plan, a workspace at Swytchcode to keep the counts, and [skopeo](https://github.com/containers/skopeo). `node edge/cloud.mjs` puts it there, and `--switch` lets it answer the phones, at the same address and with the same keys, so nobody has to build the app again. `--back` gives them back to your computer, and `--close` takes it down. For help from the model it needs Adaption's key too, and it says how to put that in. It opens the sealed messages there, so Cloudflare could read them. [The runner](runner.md#where-it-lives) says what that means. What you ordered and what was stopped are written down outside of it, for eight days and for 30. `--log` reads you the second one, worst first, and [it can come by email](alerts.md).

**At home, without Cloudflare,** use `npm start -- --lan` and build the app again. That opens two doors to your Wi-Fi, each with its own random key. What the phone and the runner say is sealed. The private answers below cross your Wi-Fi unencrypted, so use it at home.

No app at hand? `node test/phone.mjs` plays the phone.

**To let the model help,** put a key from Adaption in `.runtime/adaption-key` and make it yours alone with `chmod 600`. `npm start` finds it. It may spend 2 credits a day, and a question costs about 0.0005. Without a key, or with `--plain`, phones choose by themselves, plain rules read the pages, and everything else works the same.

## What's in here

| Folder | What it does |
| --- | --- |
| `ios/DetourKit` | The rules, the learning, the words and the drawing. All of it is tested without a phone |
| `ios/Detour` | The screens. [Outside.swift](../ios/Detour/Services/Outside.swift) is the only file that can reach the network |
| `ios/DetourWidgets` | The walk on your lock screen |
| `agent` | The runner: what it reads, what it asks for, the sealed door your phone talks to, and [the one way to Adaption](../agent/hosted.mjs) |
| `edge` | The way in from anywhere: a small Worker at Cloudflare that passes on a few kinds of message and nothing else, [the page for tricks](runner.md#tricks) in a browser, and the container the runner can live in |
| `gate`, `.swytchcode` | Swytchcode and its rules. Everything the runner does goes through here, with a witness beside it who writes down what was stopped |
| `policy-pack` | [The same rules for anybody's agent](../policy-pack/README.md), with three made-up ones to start from |
| `attacks` | [What we try against the runner](attacks.md), and how to try it against an agent of your own |
| `demo` | The server at work in a few seconds, told step by step |
| `mail` | A Swytchcode project of its own that can send the owner an email and nothing else |
| `server` | The made-up street, the code that reads real websites, [what's kept of their hours, menus and shows](sources.md#hours-menus-and-shows), [the order book](runner.md#the-order-book-and-the-log), and [the till](runner.md#paying-at-square) for a shop that sells through Square |
| `model` | What a model is asked and how its answer is read, the plain rules that do without one, and the bill for Adaption |
| `answers` | Collects private answers, and shows with made-up phones that they add up |
| `shared` | Rules that two parts have to agree on, tested from both sides |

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

**Somebody who doesn't know the app** can be a language model. It's told who it is and what it wants, and holds the app as people get it, in a simulator, one step at a time. [test/hands.mjs](../test/hands.mjs) says how. It needs Xcode, and 10 GB free.
