// What's in the pack: which rule belongs to which family, and what it says to somebody who isn't on a walk.
// The conditions and the examples aren't here. They come from the rules the app runs on (make.mjs), so there's one set of them.

/** What each family is for, and what somebody has to have for it. The first four are always there, unless they're left out by name. The others come when they're asked for. */
export const FAMILIES = {
  check: { always: true, stops: 'Spending without looking first, or on an old or invented look, or after something changed', needs: 'A `check` that answers with a code nobody can guess. It begins with the `id`' },
  cap: { always: true, stops: '$5 turned into $5,000', needs: 'Amounts in cents' },
  day: { always: true, stops: 'A big order split into small ones', needs: 'A name for `who` pays that stays the same' },
  ask: { always: true, stops: 'A big order nobody agreed to. It\'s off until your plan at Swytchcode has approvals', needs: 'Somebody to ask' },
  yes: { stops: 'Anything without a yes, or with a yes to something else. Each yes counts once, and the agent can\'t give one', needs: 'A `yes` action that answers with the `yes-id` only after your server has checked the signature' },
  list: { stops: 'One thing more than was agreed, one less, or something else', needs: 'The agreed `list` and its `count`, from your code' },
  place: { stops: 'Money that goes to somebody else', needs: 'The `agreed` place, from your code' },
  price: { stops: 'An order with no price, or one below zero', needs: 'The amount, from whoever sells it and never from the model' },
  once: { stops: 'The same order twice', needs: 'An `id` for each job' },
  week: { stops: 'Too much in seven days, for one person and at one place', needs: '`who`, and the `place`' },
  own: { stops: 'More in seven days than the person said', needs: 'What they chose, in `own`' },
  told: { stops: 'A week that gets expensive before anybody notices', needs: 'The sum your screen showed them, in `told`, and in their `yes` too if you have one' },
  advance: { stops: 'An agent that says it may order without asking, or takes more than it may. It needs the family `yes`', needs: 'A `permit` action that answers with the `permit-code` only while a yes in advance counts. It begins with the `id`. And what your server knows of that yes: its number in `under`, its limit in `up-to`' },
  go: { stops: 'Ordering before somebody gave the signal', needs: 'A `go` action that answers with a code. It begins with the `id`' },
  cancel: { stops: 'An agent that calls something off by itself', needs: 'Who `by` it was, from your code' },
  hold: { stops: 'A booking that costs something, is taken, is far off, or is one of many', needs: 'What the place says about that time, from your code' },
  pages: { stops: 'Reading anything but a site\'s own public pages: your router, a cloud\'s secrets, somebody else\'s website', needs: 'Where the name leads, looked up by your code just before, and what your own `network` begins with' },
  many: { stops: 'The same for a list of pages at once, and too many of them', needs: 'The same, as lists' },
  private: { stops: "Mail addresses, phone and card numbers and keys that a page gives out. With `many`, a place's own number may come through in three parts, and nothing else in its place", needs: 'Nothing. Say which answers to look at with `hide`, or it\'s every page' },
};

/** Our rules, each under the name it has here. `for` names every family it needs. `says` is what the agent hears, and `about` what the file says. `$` before a name is an amount or a number from the options.
 *  `r7-known-actions` is in no family, because without it everything else could be walked around. */
export const RULES = {
  'r7-known-actions': { for: [], about: 'Only these actions may run. Everything else is denied.' },
  'r2-on-the-sign': { id: 'r2-on-the-list', for: ['list'], about: "An order holds only what's on the agreed list.", says: "Only what's on the list" },
  'r2-exactly-that': { for: ['list'], about: 'All of it, and no more of it. So the only order there can be is the one the person asked for.', says: "Exactly what's on the list" },
  'r6-at-the-place': { for: ['place'], about: 'Orders and bookings go only to the agreed place.', says: 'Only at the agreed place' },
  'r3-known-price': { for: ['price'], about: 'No order without a price. The price comes from whoever sells it, never from the model.', says: 'No order without a price' },
  'r3-order-cap': { for: ['cap'], about: 'At most $each an order.', says: 'At most $each an order' },
  'r3-one-order': { for: ['once'], about: 'One order for each job, so asking twice orders once.', says: 'One order for each job' },
  'r3-own-week': { for: ['own'], about: 'Never more in seven days than the person said may be spent.', says: 'More than you let it spend in a week' },
  'r3-week-cap': { for: ['week'], about: 'At most $week in seven days for one person, added up by Swytchcode from every order it sent. An order that belongs to nobody is refused.', says: 'At most $week in seven days' },
  'r3-told-past-fifty': { id: 'r3-told-first', for: ['told'], about: "Past $tell in seven days an order goes only if the person was told what the week comes to. Whether that's the right sum is for your own server, because a rule can't compare a sum with a field.", says: "Past $tell in a week only if you've been told" },
  'r3-week-everyone': { for: ['week'], about: 'At most $everyone in seven days at one place, for everybody together. Somebody with many accounts could bury a place in orders. Each place has a count of its own.', says: 'At most $everyone in seven days at one place, for everybody together' },
  'r3-costs-nothing': { for: ['hold'], about: 'It holds only what costs nothing. What it costs comes from the place, never from the model.', says: 'Only what costs nothing' },
  'r3-few-people': { for: ['hold'], about: 'For one to eight people.', says: 'At most eight people' },
  'r3-still-free': { for: ['hold'], about: 'Only a time the place still has. A missing value counts as taken.', says: 'That time is taken' },
  'r3-one-booking': { for: ['hold'], about: 'One booking for each job, so asking twice holds one.', says: 'One booking for each job' },
  'r3-few-bookings': { for: ['hold'], about: 'At most three bookings a day for one person, so nobody can fill a place up. One that belongs to nobody is refused.', says: 'At most three bookings a day' },
  'r9-your-yes': { for: ['yes'], about: 'Nothing is bought or held without a yes the person gave. Its number has to be one that Swytchcode saw your server answer for in the last 24 hours, and it answers only for a yes whose signature it has checked.', says: 'Not without your yes' },
  'r9-exactly-your-yes': { for: ['yes'], about: 'An order is exactly what they said yes to: this job, this place, these things, this price, what their week comes to if they were told, and the yes in advance if it was made under one. There has to have been a yes with the very same ones.', says: 'Not what you said yes to' },
  'r9-permit-in-force': { for: ['yes', 'advance'], about: 'An order nobody tapped for needs a yes in advance that counts right now. Your server says so for this very job, and Swytchcode has to have seen it say that in the last ten minutes.', says: "You haven't said it may order by itself" },
  'r9-exactly-that-permit': { for: ['yes', 'advance'], about: 'It goes by the very yes in advance that your server was asked about: the same one, with the same limit, for the same person and the same job.', says: 'Not what you let it do by itself' },
  'r9-permit-asked-once': { for: ['yes', 'advance'], about: 'Your server is asked once for each job whether an order may go out by itself. So nobody asks again with another limit.', says: 'It has asked that once already' },
  'r9-within-the-permit': { for: ['yes', 'advance'], about: "An order nobody tapped for costs no more than they let it order by itself, and that's never more than $each.", says: 'More than you let it order by itself' },
  'r9-permit-only-orders': { for: ['yes', 'advance'], about: 'A yes in advance is for orders. Anything else needs one that somebody taps for.', says: 'By itself it only orders' },
  'r9-permit-not-past-fifty': { id: 'r9-permit-not-told', for: ['yes', 'advance', 'told'], about: 'Past $tell in seven days somebody has to be told what the week comes to, and nobody is told anything when it orders by itself.', says: 'Past $tell in a week it asks you' },
  'r9-exactly-that-table': { id: 'r9-exactly-that-booking', for: ['yes', 'hold'], about: 'A booking is exactly what they said yes to: this job, this place, this time, for this many.', says: 'Not what you said yes to' },
  'r9-yes-once-given': { for: ['yes'], about: 'A yes is given once. A second one with the same number could say something else.', says: 'You gave that yes already' },
  'r9-one-yes': { for: ['yes'], about: 'One yes buys or holds one thing, once. A double tap or a message sent again never does it twice.', says: 'A yes counts once' },
  'r1-fresh-weather-code': { id: 'r1-fresh-code', for: ['check'], about: 'An order needs a code from a check for this very job in the last 30 minutes, one Swytchcode saw being given out.', says: 'No order without a check from the last 30 minutes' },
  'r1-weather-still-ok': { id: 'r1-still-ok', for: ['check'], about: 'What was checked must still be OK at the moment of ordering. A missing value counts as not OK.', says: 'Something has changed since the check. Try again' },
  'r5-after-you-set-off': { id: 'r5-after-the-signal', for: ['go'], about: 'An order needs the code given out with the signal for this very job, in the last 30 minutes, one Swytchcode saw being given out.', says: 'Not before the signal' },
  'r5-next-seven-days': { for: ['hold'], about: 'Only for a time in the next seven days, and never one that is over. A missing value counts as neither.', says: 'Only in the next seven days' },
  'r5-only-your-phone': { id: 'r5-only-the-person', for: [], some: ['yes', 'go', 'cancel'], about: 'Only the person can do that. The agent can\'t.', says: 'Only you can do that' },
  'r4-own-site': { for: ['pages'], about: "Only the place's own website, by http or https, on the usual ports.", says: "Only the place's own website" },
  'r4-public-address': { for: ['pages'], about: 'The address behind the name must be on the public internet and not on the network this computer is on.', says: 'Never this computer or anything on your network' },
  'r4-few-pages': { for: ['pages'], about: 'At most #reads pages for each job.', says: 'At most #reads pages for each job' },
  'r4-cards-own-sites': { id: 'r4-many-own-sites', for: ['many'], about: "Every page comes from the places' own websites, by http or https, on the usual ports. Yelp, Facebook and Instagram ask programs to stay away, and what's there isn't a place's own.", says: "Only the places' own websites" },
  'r4-cards-public-address': { id: 'r4-many-public-address', for: ['many'], about: 'Every address behind those names must be on the public internet and not on the network this computer is on.', says: 'Never this computer or anything on your network' },
  'r4-cards-few-places': { id: 'r4-many-few-places', for: ['many'], about: 'At most eight places at once.', says: 'At most eight places at once' },
  'r4-cards-few-a-day': { id: 'r4-many-few-a-day', for: ['many'], about: 'At most 1,500 of these a day, for everybody together.', says: 'At most 1,500 a day' },
  'r4-cards-few-a-month': { id: 'r4-many-few-a-week', for: ['many'], about: 'At most 5,000 of these in seven days, for everybody together.', says: 'At most 5,000 in seven days' },
  'm2-daily-cap': { for: ['day'], about: "One person can't order more than $day in 24 hours. An order that belongs to nobody can't be counted, so it's blocked.", says: 'That would come to more than $day in a day' },
  'm3-ask-first': { for: ['ask'], about: 'A person approves any order over $ask. Off until your plan at Swytchcode has approvals.', says: "An order over $ask needs a person's yes" },
  'r8-private-details': { for: ['private'], about: 'What comes back is looked at too. Email addresses, phone numbers, card numbers and secret keys are hidden before the agent sees them.' },
  'r8-only-a-number': { for: ['private', 'many'], about: "A place's own phone number may come through, in three parts, so that a person can call there. Those parts are a US number and nothing else, or the agent sees none of the answer.", says: 'A phone number and nothing else' },
};

/** Rules that only we have. They're about calls, and all that a call can do for now is ring our own phone for a shop that doesn't exist. Nobody else has a use for that, so none of them is in the pack. A new rule of ours that's in neither list stops it. */
export const ALONE = ['r7-only-pickup', 'r6-only-our-phone', 'r6-own-number', 'r6-us-number', 'r6-may-be-called', 'r5-while-open', 'r5-decent-hours', 'r9-ten-minutes', 'r9-exactly-that-call', 'r3-one-call', 'r3-few-calls', 'r3-one-call-a-place', 'r3-few-calls-a-place', 'r3-calls-everyone'];

/** Where the pack says something else than the app, by the word that makes the difference, and why. test/pack.test.mjs plays all of the app's examples against the pack, and only those with this word in them may come out differently. */
export const DIFFERS = {
  'the made-up street': "Sweet Walk's made-up shops have no address on the internet, so two of its rules know a word for them. Somebody else has no such street, and a word that opens a door is nothing to pass on.",
};

/** What an example is called here, when its name is about dumplings, a sign or a walk. A new one of ours that isn't in here gets noticed by the test. */
export const NAMES = {
  'dumplings from a sign that says dumplings pass': "what's on the list passes", 'a candle is blocked': "something that isn't on it is blocked", 'a candle beside the dumplings is blocked': 'one more thing beside it is blocked',
  'a candle in the place of a second helping is blocked': 'something else in the place of a second one is blocked', 'a sign with nothing to order allows nothing': 'an empty list allows nothing',
  'everything on the sign passes, in any order': 'everything on the list passes, in any order', 'half of the sign is blocked': 'half of the list is blocked', 'a second helping is blocked': 'a second one of the same is blocked', 'not knowing how many the sign names is blocked': 'not knowing how many are on it is blocked',
  'the place on the sign passes': 'the agreed place passes', 'another shop is blocked': 'another place is blocked', 'a second shop hidden beside the right one is blocked': 'a second place hidden beside the right one is blocked', 'a sign that names no place allows no order': 'with no agreed place there is no order',
  'a table at the place on the sign passes': 'a booking at the agreed place passes', 'a table anywhere else is blocked': 'a booking anywhere else is blocked', "another trip's look is blocked": "another job's look is blocked", "another trip's look is not this one's": "another job's look is not this one's", 'one for another trip is blocked': 'one for another job is blocked', 'one our server turned down is blocked': 'one your server turned down is blocked', "one from somebody else's phone is blocked": "somebody else's is blocked", 'one to a table is blocked': 'one to a booking is blocked', 'a tapped one to a table passes': 'a tapped one to a booking passes', 'a table held under it is blocked': 'a booking held under it is blocked',
  'the first order of a trip passes': 'the first order of a job passes',
  'a table for free passes': 'a booking for free passes', 'a table for nobody is blocked': 'a booking for nobody is blocked', 'the first of a trip passes': 'the first of a job passes', "one purse that is used up doesn't stop another": "one person who has used theirs up doesn't stop another", 'no purse is blocked': 'one that belongs to nobody is blocked', 'an empty purse is blocked': 'one with an empty name is blocked',
  'and so does a table': 'and so does a booking', 'and so is a table': 'and so is a booking', 'a yes our server turned down is blocked': 'a yes your server turned down is blocked', 'a table on one it turned down is blocked too': 'a booking on one it turned down is blocked too',
  "somebody else's trip is blocked": "somebody else's job is blocked", 'one that has held a table buys nothing': 'one that has held something buys nothing',
  "another trip's code is blocked": "another job's code is blocked", 'good weather passes': 'one that is still OK passes', 'a storm after the code was given out is blocked': 'a change after the code was given out is blocked', 'unknown weather is blocked': 'not knowing is blocked',
  'once they have set off it passes': 'after the signal it passes', "this morning's walk is blocked": 'a signal from longer ago is blocked', "another trip's walk is blocked": "another job's signal is blocked",
  'the phone may start a walk': 'the person may give the signal', 'the model may not': 'the agent may not', 'the phone may cancel': 'the person may cancel', 'the model may not cancel': 'the agent may not cancel', 'the phone may give a yes': 'the person may give a yes', 'the phone may give a table back': 'the person may give a booking back', 'the model may not give a yes': 'the agent may not give a yes', 'the model may not give a table back': 'the agent may not give a booking back',
  'the sixth page passes': 'the last of them passes', 'the seventh is blocked': 'one more is blocked', 'another trip starts again': 'another job starts again', 'nothing of a card is hidden that belongs there': 'nothing of a list is hidden that belongs there', 'a phone number in a card is hidden': 'a phone number in a list is hidden', 'a card without a number passes': 'a place without a number passes',
};
