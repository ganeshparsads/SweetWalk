# Real answers, saved

What the services the app asks really sent in December 2026, so the tests run on that and not on what somebody imagined. All of it is about public landmarks.

## `sightings/`

Answers from [iNaturalist](https://www.inaturalist.org) to the question the app asks, one find a line. The app doesn't ask who saw anything, so nobody's name was ever in them. The ids are taken out, and the times are to the hour.

- `central-park-winter.json` is the two weeks before 22 December 2026, `central-park-spring.json` the first half of May (the newest 200 of 301 finds), and `lincoln-park-autumn.json` is Lincoln Park, Chicago, in October.
- `nothing.json` is Times Square in May.
- `names.json` has 795 names the way iNaturalist writes them, each with how [Wikipedia](https://en.wikipedia.org) writes it in the middle of a sentence.

## `encyclopedia/`

From the English [Wikipedia](https://en.wikipedia.org), by its contributors, under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Each record has its article's title, so its page and its authors can be found from that. Only the page numbers and a few unused fields are left out.

- `millennium-park.json` and `public-garden.json` are whole answers from the middle of Millennium Park in Chicago and from the footbridge in Boston's Public Garden.
- `nothing.json` is a beach with no articles near it.
- `lines.json` has the start of 97 articles about landmarks, and about what's around them, in cities across the United States. With each is what the rules say about it next to somewhere else (`near`) and as the place itself (`itself`), or nothing. The rules wrote those, and each was read next to its article before it was kept.

## `squares/`

Squares of the map at zoom 14, from [OpenFreeMap](https://openfreemap.org), in the [OpenMapTiles](https://www.openmaptiles.org/) layers. Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), under the Open Database License.

- `grant-park-14-4204-6089.pbf` is Grant Park and the Loop in Chicago, whole. The names of 1,298 businesses are written over with x's of the same length, because some are named after people. Nothing else is changed, so it's as heavy as the real one.
- `central-park-14-4825-6156.pbf`, `central-park-west-14-4824-6156.pbf` (its neighbor) and `naperville-14-4180-6095.pbf` (the middle of Naperville, Illinois) have only the layers and the words the app reads.
- `few-14-4825-6156.pbf` has about a dozen features of each layer, for damaging in thousands of ways.
- `pacific-14-2000-8000.pbf` is open ocean: 65 bytes.
- `read-by-another-program.json` is how many features, lines and points each layer has and what their coordinates add up to, counted by a separate reader written in Python.
- `planet.json` is the service's description of itself, with one of its layers.

## `stall-0.1.0-*.json`

What the first version anyone installed (commit `cc599b5`) had saved after a few days in New York in May 2026, written by its own code. `KeepTests` opens them with today's code. Never make them again: their whole point is that they're old. When a new version goes on someone's phone, add files from that one next to these.

## `stall-next-*.json` and `stall-sweet-walk-app-*.json`

What the two versions had saved that became one app on December 24, 2026: `next` (commit `e8c8ddc`) with the runner, the joys and the help with choosing, and `sweet-walk-app` (commit `236ee13`) with the goals, the streak and Spanish. Each was written by that version's own code after a few made-up days. They use the same names for different things here and there, which is why they're kept. Never make these again either.

## `stall-typed-*.json`

What the app had saved on December 24, 2026 (commit `52f6997`), when a model still made up the kinds of place for something typed: "bird watching" with "a shaded area and a glance" for "forest or glade", as it said on a real phone that day, and "pottery" by the rules it had without a model. Written by that version's own code after two made-up days. Never make these again either.

## `stall-setup-*.json`

What the app had saved on December 25, 2026 (commit `f21c461`), when it was closed on each of the first screens: the name, what gets you out, instead of what, walking or biking, and better picks. The boards have another order since then, and the fourth of these asks nothing any more. Written by that version's own code. Never make these again either.

## `stall-wish-*.json`

What the app had saved on December 25, 2026 (commit `764e1f3`), before "When?" was a step of its own: dumplings by name, which had no time to say, the same after "Another time", and "Go now" at 20:17, when nothing fits. Written by that version's own code after a made-up day. Never make these again either.

## `stall-` and a number

Everything that a build which went to TestFlight by hand can have on a phone, written by its own code: every kind of day `KeepTests` knows, with every field filled in, and from the first build with friends on also what's remembered about them. All of it is made up. The number is the build's, as in `ios/ci_scripts/by-hand.txt`, and `docs/releasing.md` says how to make one. `KeepTests` opens each of them with today's code. Never make these again either.

- `stall-202612270049.json` is the build of December 27, 2026 (commit `de2495a`), with orders, tables and the next walk, and before friends, practice and opening hours.
- `stall-202612271442.json` is the second build of that day (commit `64e6b24`), with all three.
- `stall-202612290012.json` is the build of December 29, 2026 (commit `dbc9dbb9`), with the search in two halves, asking a place by phone, and what goes into Apple Health.
- `stall-202612291241.json` is the second build of that day (commit `960e4412`), with "When?" in two answers, signing in with Google or by email, live shows, goals and reminders.
