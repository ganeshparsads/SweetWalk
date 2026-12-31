# Sweet Walk

**Walk to something you already want.** Sweet Walk is an app for iPhone and iPad. Tell it what you're in the mood for, such as dumplings instead of ordering in. It finds somewhere real to go and tells you when to leave.

[Website](https://sweetwalk.app) · [Try to trick the helper](https://sweetwalk.app/try) · [Docs](docs/development.md)

| Pick a trade | Get a suggestion | Go | Done |
| --- | --- | --- | --- |
| ![Dumplings instead of ordering in, painted across the board](docs/screens/3-instead.jpg) | ![Dumplings, 14 minutes away, with a button that says when to go](docs/screens/4-suggestion.jpg) | ![The walk: a mark for every minute, and nothing else to look at](docs/screens/12-walking.jpg) | ![SWEET! with rays flying out behind it](docs/screens/24a-there.jpg) |

## Demo

[![The coach suggests dumplings, and the app puts up a place 14 minutes away](docs/media/coach.jpg)](docs/media/coach.mp4)

[Watch the coach learn from ten walks](docs/media/coach.mp4) (1:42, no sound). The person and the places are made up. The server code and the model's answers are real.

## What it does

- **Finds a walk that fits.** It checks the map, opening hours, weather, daylight and your limits first.
- **Coaches you, if you turn it on.** It learns what gets you out and takes you [a little further](docs/coach.md) each week.
- **Has your order ready.** A helper reads the place's website and can order, but only with [your signed yes](docs/runner.md#what-a-yes-is).
- **Keeps your life private.** You don't need an account, and [the model](docs/model.md#what-it-hears-about-you) never hears who or where you are.

For now, orders and calls run at made-up shops with test money. At restaurants that sell through Square, the helper is built to fill a cart and leave the paying to you.

## How it works

| Part | Built with |
| --- | --- |
| App | Swift and SwiftUI, with Apple's maps |
| Server | Node.js on Cloudflare Workers, Durable Objects and Containers |
| Rules for the helper | [Swytchcode](https://swytchcode.com) checks every action. [56 rules](docs/runner.md#who-decides) decide what may run |
| Model | DeepSeek V4.1 Flash, hosted by [Adaption](https://adaptionlabs.ai) |

## Quick start

You need Node 24 or later. No account or key is needed. In a copy of this repository, run:

```sh
npm start -- --offline
```

Then open http://localhost:8793/try and try to trick the helper.

| Command | What it does |
| --- | --- |
| `npm run demo` | Plays one good order and four that get stopped |
| `npm run attacks` | Runs every attack we have against the helper |
| `npm test` | Runs the server's tests, after `npm ci --ignore-scripts` |

For the app, open `ios/Detour.xcodeproj` in Xcode 27 and run the Detour scheme. [Development](docs/development.md) has the rest.

## Docs

- [Development](docs/development.md): running, folders and tests
- [The helper and its rules](docs/runner.md)
- [Attack your own agent](docs/attacks.md), and [use our rules](policy-pack/README.md) for it
- [Where the data comes from](docs/sources.md)
- [Hackathon track](docs/hackathon.md)

## License

[MIT](LICENSE). Fonts, sounds and map data have [their own licenses](THIRD_PARTY_NOTICES.md).
