<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/art/logo/name-dark.svg">
    <img src="docs/art/logo/name.svg" width="320" alt="Sweet Walk">
  </picture>
</h1>

**Other apps count your steps. Sweet Walk gives you a reason to take them.**

Sweet Walk is an app for iPhone and iPad that swaps a habit for a walk to something you actually want.

[![Watch the demo: walk to dumplings instead of ordering in](docs/media/watch-the-demo.jpg)](https://www.youtube.com/watch?v=Xcm0CnquWkU)

[Watch the demo](https://www.youtube.com/watch?v=Xcm0CnquWkU) · [Website](https://sweetwalk.app) · [Try to trick our AI](https://sweetwalk.app/try)

## The problem

Most people who promise to move more soon stop. Willpower isn't the problem. Time is: the plan asked for an hour nobody has.

## The solution

Sweet Walk doesn't ask for more time. It takes back time you're already losing.

Tell it what would get you out the door, such as dumplings, a friend or a pond you've never seen. Then tell it what a walk could replace: ordering in, scrolling or another night of TV. Around the time that habit usually starts, it offers something real, open and nearby: **dumplings, 14 minutes away, instead of ordering in.**

| Pick a trade | Get a suggestion | Go | Arrive |
| --- | --- | --- | --- |
| ![Dumplings instead of ordering in, painted across the board](docs/screens/3-instead.jpg) | ![Dumplings, a 14 minute walk away, with a button that says let's go](docs/screens/4-suggestion.jpg) | ![The walk: phone away, eyes up, and the order is ready at 11:21](docs/screens/24-ready.jpg) | ![There: say D42 at the counter and the dumplings are yours](docs/screens/24a-there.jpg) |

## What it does

- **Fits your day.** Weather, daylight, opening hours, your calendar and your limits are checked before it suggests anything.
- **Orders ahead.** An AI helper reads the shop's website and can have your order waiting. Nothing is ordered until you've said yes and set off.
- **Coaches you, if you want.** [The coach](docs/coach.md) learns what gets you out and takes you a little further each week.
- **Brings you back.** Walk with friends, keep a wish list, build a streak and share a poster.
- **Respects your privacy.** You don't need an account, and [the AI never hears](docs/model.md#what-it-hears-about-you) who or where you are.

## How it works

| Part | Built with |
| --- | --- |
| **App** | Swift and SwiftUI. Finds places with Apple's maps and plans on the phone |
| **AI** | DeepSeek V4.1 Flash, hosted by [Adaption](https://adaptionlabs.ai). Helps choose the walk, reads menus and powers the coach |
| **Safety** | [Swytchcode](https://swytchcode.com) checks every action the helper takes against [56 rules](docs/runner.md#who-decides) |
| **Server** | Node.js on Cloudflare Workers, Durable Objects and Containers |

**An AI that can spend money has to be safe.** We run [97 attacks](docs/attacks.md) against ours, from hostile web pages to a hijacked helper. None gets through. You can run them yourself with the command below.

## Status

The app and its server work from the first suggestion to the pickup number. Orders and calls run at made-up shops with test money for now. At real restaurants that sell through Square, the helper is built to fill the cart and leave the paying to you.

## Quick start

You need Node 24 or later. No account or key is needed.

```sh
npm start -- --offline   # then open http://localhost:8793/try
npm run demo             # one good order, and four that get stopped
npm run attacks          # every attack against the helper
```

For the app, open `ios/SweetWalk.xcodeproj` in Xcode 27 and run the SweetWalk scheme.

## Learn more

- [Development](docs/development.md): setup, folders and tests
- [The helper and its rules](docs/runner.md)
- [Attack your own agent](docs/attacks.md), and [use our rules](policy-pack/README.md) for it
- [Where the data comes from](docs/sources.md)
- [Contributing](CONTRIBUTING.md), [security](SECURITY.md) and [what's new](CHANGELOG.md)

## License

[MIT](LICENSE). Fonts, sounds and map data have [their own licenses](THIRD_PARTY_NOTICES.md).
