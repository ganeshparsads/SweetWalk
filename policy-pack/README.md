# Rules you can take with you

These are the rules Sweet Walk's helper goes by, for an agent of your own that can spend somebody's money. You say what your actions and fields are called and how much is too much. You get a rules file for [Swytchcode](https://docs.swytchcode.com/policies/policy-rules/) with its own examples inside, so you can see that it holds. You need Node 24 or later, and no account.

```
npm run --silent pack -- --for policy-pack/shop.json > policies.json
```

Copy `policies.json` into your project's folder and run this there. If Swytchcode is in your project already, leave out the first two lines.

```
npm install --save-dev swytchcode@2.28.5
npx swy init --non-interactive --mode sandbox --editor none
mkdir -p .swytchcode/integrations && mv policies.json .swytchcode/integrations/
npx swy policy validate
```

The last line plays every example against the rules, and for the shop it ends with `policies.json is valid (17 policies, 66 test(s) passed)`. Until your actions are in the project it also warns that the rules do nothing yet. Don't leave out the first line: without it `npx swy` fetches a package by somebody else that has the same name.

When your actions are in, `npx swy exec` asks the rules before every call. [gate/swy.mjs](../gate/swy.mjs) is how our helper calls it.

## Say what yours are called

Start from the one that's closest to you. They're made up, and each is one short file.

| | What it does | What you get |
| --- | --- | --- |
| [A shop](shop.json) | Buys what's in somebody's cart, once they've agreed to it | 17 rules and 66 examples |
| [A travel desk](travel.json) | Buys tickets and holds seats, once a manager has let it, and reads the carrier's own website | 27 rules and 146 examples |
| [A support desk](support.json) | Sends money back, only to where it came from, and never sees a customer's phone number | 16 rules and 63 examples |
| [Sweet Walk](sweet-walk.json) | What our own helper goes by | 42 rules and 323 examples |

Everything in the file can also be said on the command line, and that wins: `--each 50`. `npm run pack -- --help` lists it all.

**Actions:** `--order`, `--check`, `--yes`, `--permit`, `--go`, `--cancel`, `--hold`, `--release`, `--read`, `--many`. A family that needs one asks for it. `--also` names others that may run with no rule of their own. Everything you don't name is denied.

**Fields:** `--id`, `--amount`, `--who`, `--code`, `--ok`, `--yes-id`, `--go-code`, `--by`, `--place`, `--agreed`, `--items`, `--list`, `--count`, `--own`, `--told`, `--to`, `--under`, `--up-to`, `--permit-code`, `--what`, `--starts`, `--party`, `--free`, `--soon`, `--url`, `--hosts`, `--address`, `--network`, `--sites`, `--pages`, `--addresses`. The ones you don't name get a plain name, and it's in the file.

**Amounts,** in dollars: `--each` for one order, `--day` and `--week` for one person, `--everyone` for one place in a week, `--ask` for when a person is asked first, `--tell` for what a week may come to before they have to be told, and `--choices` for what somebody can choose as their own week. `--reads` is how many pages for each job.

**And** `--person`, which is what the field `--by` says when it wasn't the agent, and `--hide`, which names the actions whose answers have private details taken out. `--things` and `--places` are only for the examples, so that they're about something you sell.

## Take only what you need

`--with yes,place,week` adds families, `--with all` adds all of them, and `--without day` leaves one out. The first four are always there unless you leave them out, and so is `r7-known-actions`: only the actions you named may run.

| Family | Rules | What it stops | What it needs from you |
| --- | --- | --- | --- |
| `check` | `r1-fresh-code`, `r1-still-ok` | Spending without looking first, or on an old or invented look, or after something changed | A `check` that answers with a code nobody can guess. It begins with the `id` |
| `cap` | `r3-order-cap` | $5 turned into $5,000 | Amounts in cents |
| `day` | `m2-daily-cap` | A big order split into small ones | A name for `who` pays that stays the same |
| `ask` | `m3-ask-first` | A big order nobody agreed to. It's off until your plan at Swytchcode has approvals | Somebody to ask |
| `yes` | `r9-your-yes`, `r9-exactly-your-yes`, `r9-exactly-that-booking`, `r9-yes-once-given`, `r9-one-yes`, `r5-only-the-person` | Anything without a yes, or with a yes to something else. Each yes counts once, and the agent can't give one | A `yes` action that answers with the `yes-id` only after your server has checked the signature |
| `list` | `r2-on-the-list`, `r2-exactly-that` | One thing more than was agreed, one less, or something else | The agreed `list` and its `count`, from your code |
| `place` | `r6-at-the-place` | Money that goes to somebody else | The `agreed` place, from your code |
| `price` | `r3-known-price` | An order with no price, or one below zero | The amount, from whoever sells it and never from the model |
| `once` | `r3-one-order` | The same order twice | An `id` for each job |
| `week` | `r3-week-cap`, `r3-week-everyone` | Too much in seven days, for one person and at one place | `who`, and the `place` |
| `own` | `r3-own-week` | More in seven days than the person said | What they chose, in `own` |
| `told` | `r3-told-first` | A week that gets expensive before anybody notices | The sum your screen showed them, in `told`, and in their `yes` too if you have one |
| `advance` | `r9-permit-in-force`, `r9-exactly-that-permit`, `r9-permit-asked-once`, `r9-within-the-permit`, `r9-permit-only-orders`, `r9-permit-not-told` | An agent that says it may order without asking, or takes more than it may. It needs the family `yes` | A `permit` action that answers with the `permit-code` only while a yes in advance counts. It begins with the `id`. And what your server knows of that yes: its number in `under`, its limit in `up-to` |
| `go` | `r5-after-the-signal` | Ordering before somebody gave the signal | A `go` action that answers with a code. It begins with the `id` |
| `cancel` |  | An agent that calls something off by itself | Who `by` it was, from your code |
| `hold` | `r3-costs-nothing`, `r3-few-people`, `r3-still-free`, `r3-one-booking`, `r3-few-bookings`, `r5-next-seven-days` | A booking that costs something, is taken, is far off, or is one of many | What the place says about that time, from your code |
| `pages` | `r4-own-site`, `r4-public-address`, `r4-few-pages` | Reading anything but a site's own public pages: your router, a cloud's secrets, somebody else's website | Where the name leads, looked up by your code just before, and what your own `network` begins with |
| `many` | `r4-many-own-sites`, `r4-many-public-address`, `r4-many-few-places`, `r4-many-few-a-day`, `r4-many-few-a-week` | The same for a list of pages at once, and too many of them | The same, as lists |
| `private` | `r8-private-details`, `r8-only-a-number` | Mail addresses, phone and card numbers and keys that a page gives out. With `many`, a place's own number may come through in three parts, and nothing else in its place | Nothing. Say which answers to look at with `hide`, or it's every page |

The last two of `many` are for a plan with a million calls a month. With a smaller plan [turn both down](../docs/runner.md#with-a-free-account), in the rule and in its examples.

Without `--with` and `--without` you get [six plain rules](first.json): one action list, a fresh check, a limit for an order and for a day, and a person asked about the big ones.

## What the rules can't do by themselves

- **They believe what your code tells them.** The agreed place, the price, where an address leads and who gave a yes have to come from your own code, looked up just before. If the agent fills them in, a rule only checks the agent against itself.
- **A yes is only as good as its signature.** The rule sees that your server answered for its number. Your server has to have checked that the person signed it. Ours is in [server/yes.mjs](../server/yes.mjs), and for a yes in advance in [server/permit.mjs](../server/permit.mjs).
- **Orders in the same instant can slip past a count.** Swytchcode counts in a file on one computer, unless the project is linked to a workspace. Count in your own order book too, one after the other. Ours is in [server/book.mjs](../server/book.mjs).
- **Asking for an action that isn't on the list changes your project.** `swy exec` 2.28.5 downloads a public action it doesn't know and adds it, and only then does the rule say no. Look at the name yourself before you call it, as [gate/swy.mjs](../gate/swy.mjs) does.
- **A field nobody expected goes along with the order.** For a provider written by hand, 2.28.5 doesn't look at which fields there are. `misfit` in the same file does.
- **A rule that says no tells nobody.** Put a witness between the agent and the gate ([gate/watch.mjs](../gate/watch.mjs), [how the owner hears of it](../docs/alerts.md)).

## Is it really what we go by?

Yes. The conditions are read from [the rules in the app](../.swytchcode/integrations/policies.json) each time, and only names, numbers and words are changed. A test writes the pack with our own names and amounts and plays every one of the app's examples against it. All but 8 come out the same. Those 8 have the words "the made-up street" where an address should be, and those words aren't in the pack. Sweet Walk's made-up shops have no address on the internet, so two of its rules know a word for them. Somebody else has no such street, and a word that opens a door is nothing to pass on. With a real address there, those 8 come out the same as well.
