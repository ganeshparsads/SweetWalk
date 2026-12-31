# Where things come from

What a sign says is only as good as whoever said it first. This is everything the app looks up: who says so, who's asked next, how old it can be, what it costs, whose terms apply, and what they learn about you.

| What | Who says so | If they don't | How old it can be | What asking costs |
| --- | --- | --- | --- | --- |
| Places near you, their websites, and how long it takes to get there | Apple Maps | Nobody, so nothing is suggested | Ten minutes | Nothing, for about 50 questions a minute |
| The weather, and warnings | The US weather service | Nobody. The app asks you to look outside | Ten minutes, and 30 when an order goes in | Nothing |
| The streets on a map, and the way there | Apple Maps | Nobody. The ground stays the color of the board, and whatever is ours is on it all the same | Apple's own map sees to that | Nothing |
| A court, a fountain or a mural around the corner | OpenStreetMap, in a square of the map from OpenFreeMap | The same square from before | 30 days, or older when nobody answers | Nothing |
| What's been seen alive there | iNaturalist | Nobody, so nothing is said | Seen in the last 13 days | Nothing |
| What there is to tell about it | Wikipedia | Nobody, so nothing is said | 30 days | Nothing |
| What kinds of place you mean by what you typed | [DeepSeek](model.md#where-what-you-typed-leads), after a yes | The phone's own model, then a small table of moods | 30 days | About 0.0005 of Adaption's credits, the first time anybody types it |
| What's worth going for today | The place's own website, read by [the runner](runner.md) and [a model](model.md) | The same website, read by plain rules | It's read for your trip | Four calls at Swytchcode, and about 0.0005 of Adaption's credits a question |
| Which restaurants take orders, and what's on their menus today, with prices | Square, for places that sell through it. Only when [that's switched on](runner.md#real-restaurants) | Nobody, and the look goes on without it | Six hours for who there is, and an hour for a menu. The price is looked up again before an order | Nothing |
| When it's open | The place's own website. Where Square knows today's hours, those count for today | OpenStreetMap | A week, and some weeks more when OpenStreetMap says it | One call at Swytchcode for up to eight places, for this and the next two. OpenStreetMap costs nothing |
| Whether it's still there at all | The place's own website, or you, when you stood in front of it | Overture's open list of places | A week from their website, and 30 days from the list. What you say stays until you say otherwise | Nothing more. The list costs nothing |
| What's on the menu, and what it costs | The place's own website | Nobody | A week | The same call |
| What's on there | The place's own website | Ticketmaster, once there's a key | A day | The same call. The key is free |
| Where you can book a table, a ticket or a spot | The place's own website: a page there, or its page at a service such as Resy or Eventbrite. A show has a page of its own | Ticketmaster for a show, once there's a key. Then the place's phone number, from its website or from OpenStreetMap | A week | The same call |
| What a place says on [a call](runner.md#a-call-to-a-place): the total, and when it's ready | Whoever picks up, the way Retell AI's signed report has it | Nobody. The board says "Not sure", with the number | It's from this call | About 12 cents a minute at Retell, and three calls at Swytchcode at most |
| Whether it's ready, paid, or still free at seven | The shop | Nobody, so nothing is bought or held | It's asked when it matters | A call each time |

When we couldn't find out when a place is open, the plan says that, and one tap shows the place on Apple Maps. People can see hours there that no app is given. For a movie theater it's the theater's own website, as the map lists it, because that has the times of its films.

When the sun goes down is worked out on your phone, and nobody is asked.

## Hours, menus and shows

Apple's map tells an app where a place is. It doesn't say when it's open, what it sells or what's on tonight. So your phone can ask [our server](runner.md#where-it-lives) about up to eight places at once, before it suggests one. What you're after isn't in the question. Your phone holds the answer against that by itself.

**The place comes first.** Plain code reads its website, and no model has a say in it. It opens three pages at most: the front page, and then whichever of the menu, the hours and the calendar the links there lead to. Some websites also say these things to programs, in the words of [schema.org](https://schema.org), in a calendar file, or in the calendar that many WordPress websites have. That's read first, and what's written for people after it.

**Nothing is better than wrong.** Two sets of hours that differ, such as the kitchen's and the bar's or summer's and winter's. Hours without days. A price that could be either dish's. Then it's left out, or only the hours that are in both of them count, whichever page they're on. A show without an hour on the page gets a day and no hour.

**When a place is away.** Its usual hours stay on its website while it's closed for the holidays, and somewhere else on the page is one sentence: "Back on January 5". That sentence counts for more than any hours. So does a day that's named beside the week, and a part of the year with hours of its own. People put it in many ways, and "see you in the spring", "open May through October" and "winter hours: weekends only" all count. When hours may vary on holidays, there are none here for those days. When a place says that it's closed and not until when, nobody here knows when it's open, and your phone hears just that. The map's hours don't count for those days either.

**Whose hours they are.** The cafe in a museum, the kitchen, the box office and another branch all have hours, and none of those says when this door is open. Neither do the ones beside a phone number. Only a day on which everybody there is closed counts, even when the website tells programs something else. And in a list of places, "Reopens in May" is about the one it stands under.

**What a show is.** It has the name that's on the page, without what's only said about it there, such as "sold out" or "second show". It's on the day and at the hour beside that name. When the doors open isn't when it starts, and where two hours could be meant, it has none. When a badge says one day and the text beside it another, the one that says more counts, and otherwise the show is left out. What's over, and what's on every week, isn't mixed up with what's coming.

**What a dish is.** Every menu is built its own way, so a dish is told by how the page looks: a name, a price that can only be for that name, and the heading over both. "Large" and "Two" are sizes, "Kids, 9 each" is a heading, and stars aren't money. A dish that comes in two sizes has no price here, and nor has one that's sold by the pound. When it isn't clear which heading is over a dish, it comes without one. What's under "Catering", "Classes" or "Items needed" is no dish.

**When one website is for several places.** A chain, or a film society with three theaters, often has one website for all of them. Then what's on only counts when the page is about this place, or when a show says itself that it's here: by its town and state, by its point on the map, or by a line with its address. A page of the place's own is read before any other, still within three. When nobody can tell, the card says nothing about what's on, because a show in another town is worse than none. The hours, the number and the menu on another one's page don't count either. Which town and state a place is in comes from the National Weather Service, which hears a rough area and nothing else. Its town can be the one next door, so where a website has only one address, the town in it is taken as ours.

**Then the others.** People have written down opening hours in [OpenStreetMap](https://www.openstreetmap.org/copyright), and those stand in when a place doesn't say itself. They only count when it's surely the same place: the same name or the same website, in the same square kilometer, and nobody of that name nearby who says something else. One of a chain only counts by a page of its own. Ticketmaster is asked what's on. Its list only stands in when it has more than the website, and only for the one venue of that name around there. Two lists are never mixed, so it's always clear who says what.

**OpenStreetMap comes as a file.** [OpenStreetMap US](https://openstreetmap.us) publishes all places of the world in one, as a part of [Layercake](https://layercake.openstreetmap.us). It's 4.8 GB, and it's made for programs that only need a little of it. A table of contents says which part of the Earth each block of it is about. Our server reads that once, which is 5 MB, and then a few columns of the few blocks a region is in. That's about 4 MB for most regions, and never more than 8. It believes nothing it reads: what doesn't add up to the last byte is left out as a whole, because in a list that has slipped by one, every place has its neighbor's hours.

A new file comes out from time to time, and they don't say when. The one from December 13, 2026 has what people had written down by December 3.

**Whether it's still there.** Apple's map can still show a place that has closed for good, and it tells apps nothing about that. So a place isn't suggested any more once one of three says so:

- **Its own website.** "After eleven years we have closed our doors" counts for good. "Closed for the winter" and "our downtown shop has closed" don't, and neither does a page that still has hours, or a show to come.
- **[Overture Maps Foundation](https://overturemaps.org)** publishes an open list of the world's places, and since the middle of December 2026 it says which ones have closed. It only counts for the same name at the same spot, up to 80 meters apart. When there's another row of that name or with that website nearby that isn't closed, it says nothing: it moved, or somebody took it over. A place that sells through Square that day, or has a show coming up, isn't closed whatever the list says. What it calls closed for now is shut for that day.
- **You.** "Closed for good", with the place's name in front, is one tap under "What would be better?" That stays on your phone.

Hiding a good place by mistake is just as bad. So what the first two say is good for 30 days on your phone and is then looked up again, and under **My places** you can say that one is open after all. And between two places that are as good as each other, the one that somebody has confirmed goes first: their website answers, somebody has their hours, or the list has them as open.

**The list comes as files, too.** The one from December 16, 2026 is 16 files with 13 GB in all. Which piece of them is about which square of the map is written down in `server/overture.json`, for the United States. Our server reads the pieces around one square: 3 to 5 MB in cities, and never more than 6. Around the middle of Portland that's 28,592 places, and 688 of them have closed. Of all that it keeps the closed ones and a mark for each open one, 0.2 MB there and 1.1 in the middle of Manhattan. It believes nothing it reads, as with OpenStreetMap's.

A new list comes out every month, and only the last two stay up. `npm run places` looks which one is newest and writes that file again. It reads the tables of contents and no list. `node edge/cloud.mjs` says how old ours is whenever it puts the server up, and asks for a new one after 45 days, because soon after that there's nothing left to read.

**Who's never read.** For 34 of 278 places, Apple's map had a page at Yelp, Facebook or Instagram as the website. Those three ask programs to stay away, so we do. And on every website, `robots.txt` says what we may open.

**How often.** A website is read once a week for everybody, and once a day only the page that has what's on. One that nobody could read is tried again the next day. OpenStreetMap's file is read for a square of the map once a week, one square at a time and 100 squares a day at most. After a no it's left alone for 15 minutes. Overture's list is read for a square of the map once in 30 days, one square at a time and 100 squares a day at most. Ticketmaster hears about a square once a day, and 300 squares a day at most. When one of the three has had nothing for anybody since the day before yesterday, there's a line about it in [the log](alerts.md), once a day.

**What's kept** is what a place publishes, by its website, with the day it was read. Not who asked, not when, and not what else they asked about.

**Nobody waits long.** An answer takes four seconds at most, whatever the websites do. What isn't there by then comes along the next time your phone asks. When the answer about the nearest eight takes longer than a second, your phone asks about the next eight meanwhile. And a second and a half after your tap, one good place that's surely open is enough, or three when you've named what you're after. It still reads what the others say, and that counts when you ask for others.

**The rules.** Reading all of them is one action, `detour.cards.read`, and [Swytchcode](runner.md#who-decides) decides about it like about everything else: only places' own websites, never anything on somebody's network, eight places at a time, 1,500 times a day and 5,000 times in seven days. Of the month's calls this is [one of the shares](runner.md#when-the-months-calls-are-used-up), so there are always enough left to order something.

## Tables, tickets and spots

At a real place you book it yourself. The runner finds the way, and the phone asks what came of it. We looked for a service that lets a program book for somebody else on December 28, 2026, and found none that a place without a contract with us is on:

| | Why nobody can book there for you |
| --- | --- |
| OpenTable, Resy, Tock, SevenRooms, Toast Tables | Only for partners with a contract, or with the restaurant's own key. OpenTable and Resy don't allow bots on their pages |
| Eventbrite, Luma | An organizer's key reads and runs the organizer's own events. Nobody can sign somebody else up with it |
| Ticketmaster | Its open interface says what's on and leads to the page. Buying is on that page, or for partners |
| Cal.com | Anybody may book there with a program. Hardly any place that somebody walks to is on it |

So no service is ever visited for you, nobody logs in anywhere, and no form is filled in. What the plan offers is the first of these that there is:

1. **The show's own page,** if you're going for one: on the place's website, or where the place sells it.
2. **The place's own link,** as we found it on its website: a page there, or its page at a service from [our list](../agent/links.mjs). We never put one together from a name.
3. **Ticketmaster's link** to a show it sells there.
4. **A phone number.** It's only offered where people sit down to eat, or for a class or a show. Not at a counter, a shop or a park.

A link is https, and the place's own or one of those services'. Our server checks that, and your phone once more.

**A number is the place's own.** It's the one on its website that dials when you tap it, or the one the website tells to programs. When there are several, there's none, unless one of them surely belongs to that door. One for faxes, catering, parties or jobs doesn't count. After that comes the one in OpenStreetMap, for the same place whose hours count. Only ten digits get through, from the United States: no extension, no star, no pause, nothing that's dear to call. It travels in three parts, and a [rule at Swytchcode](runner.md#who-decides) lets nothing else through in its place. We don't take Apple's number for a place, because what we could do with it there isn't clear.

**How often there's a way.** We counted it on websites in ten cities that were saved on December 27, 2026, and only the numbers are here:

| | Places | A page to book on | No page, and a number to ask at | Neither |
| --- | --- | --- | --- | --- |
| Where people sit down to eat | 166 | 18 | 55 | 93 |
| Music venues, comedy clubs and theaters | 95 | 28 | 11 | 56 |

48 of those numbers are from the places' own websites and 18 from OpenStreetMap. 46 of 76 shows with an hour had a page of their own. Where there's neither, it's mostly because the website can't be read, or is somebody else's. For a table the plan then says "Just walk in". None of this counts Ticketmaster, because there's no key yet.

## Restaurants that take orders

Some restaurants sell through Square, and Square tells programs which ones there are around a point, and what's on their menus. When you're after something to eat or drink, your phone asks [our server](runner.md#real-restaurants) who takes orders around there. It sends a rough area and the day, and nothing else. What comes back is a list of names and addresses with the kinds of thing they sell, and your phone holds your wish against that by itself.

**They're places like any other.** The app never takes a restaurant's word for where it is. It looks for the name and the address on Apple's map, and the pin, the way and the minutes come from there. One that the map doesn't know there isn't shown. Two such places are looked for at most, in the first round and out of the questions that round has anyway.

**The same place isn't there twice.** A place from the map and one from Square are one when the name and the address are the same: the number, the street, and its direction when both say it. "12 W. Elm Street, Suite 2" and "12 West Elm St" are. Everybody in a food hall has one address, and some go by the hall's name at Square and by their own on the map. When it could be either of two, it's neither, because an order must never end up at the counter next door.

**What counts more.** When two suggestions are as good as each other, the one where the runner can have something ready goes first. It never goes ahead of one that's better.

**Who's left out.** Places that are closed today, caterers, canteens for people who work or live somewhere, trucks, stalls that come and go, people who bake at home, and anybody without a street and a number.

**What a menu says.** The name, the size, the price to the cent, and whether something has to be chosen first. What's sold out isn't there, and neither is anything with alcohol in it. What a restaurant says about itself is only used to find out what kind of place it is. The app never shows it.

**Nobody waits for it.** Your phone goes on after half a second, and leaves Square alone for a minute when nothing came. Our server asks it 400 times for places and 3,000 times for menus a day at most, a few at a time, and leaves it alone for 15 minutes after a no.

On December 27, 2026 we asked it about six cities, 93 times in all. It never names more than 25 restaurants around a point. Of 127 it named, 115 were places somebody can walk to. Every menu came from the right branch, 14 of 14, when we asked with the street and the town. 17 whole menus were read, and every price came out to the cent. That was read by the same code as on our server. The restaurants are other people's, so only these numbers are here.

## How well that goes

On December 27, 2026 we asked Apple's map for 16 kinds of thing in five cities, and saved what those places' websites said that day. Then the same code as in the app's server read the saved pages. The websites are other people's, so only the numbers are here.

| | |
| --- | --- |
| Places with a website on Apple's map | 264 of 278 |
| And it's really their own | 230 of 278. Some share one, so that's 198 websites |
| Websites our code could read | 139 of 198 |
| Places to eat among those, with their hours | 44 of 71 |
| With four dishes or more from their menu | 19 of 71 |
| Music venues and comedy clubs that have dates on their website, with something on in the next two weeks | 11 of 14 |
| Shows that came with an hour | 97 of 106 |
| Pages opened for all of it | 303, never more than three on one website |

**How right it is.** 18 of those websites say their hours twice, once for people and once for programs. For 5,894 of 6,048 half hours of a week, both come out the same. That's 97.5%.

For 47 places in five other cities, somebody read the websites by hand. The code never says that one of them is open when it's shut. 39 come out right. About three it says nothing, because their website leaves it open. About three more it says nothing although a person can tell, and two are open a little longer than it says. It was repaired with those pages at hand, so on others it will do less well.

How much less, we counted on 350 websites that it had never seen. Of 106 places, 102 were never said to be open when they're shut. 50 of 61 shows had the right name, day and hour. 116 of 129 dishes were something they sell. The mistakes were of seventeen kinds, and each has a rule and a test now. So that count is from before the repair, and the next one needs websites that nobody has looked at.

**What it can't promise.** A website can be out of date, and then so are we. There will always be one more way to say "closed" that the code doesn't know yet. What's only in a picture or a file isn't read. Where one of several branches is closed and it isn't clear which, nothing is said about any of them. One day that a place says something unclear about counts as closed. A menu on which names, descriptions and prices all look the same isn't read. And a dish without a price is left out when the others have one, because it could just as well be a remark.

**OpenStreetMap** has hours for 2,846 of the 12,579 places with a name in the squares of the map around them. It was sure about 49 of our 278, and all 49 were the right place. 30 of them gave us no hours on their own website. For the others it says the same as their website in 6,104 of 6,384 half hours, which is 95.6%. That's why it comes second. We also asked it about 9,733 places that it has no hours for, and 13 would have got somebody else's.

**How many places are proven open.** Since December 28, 2026 the app only suggests a place with a door when somebody says that it's open then. So we counted the same 278 places again, up to four for each of the 16 kinds in each of the five cities.

| | Places | Their website says when | Only OpenStreetMap does | Only by a show with a time | Proven, in all |
| --- | --- | --- | --- | --- | --- |
| To eat and drink | 143 | 46 | 17 | 0 | 44% |
| To browse and look at | 71 | 17 | 10 | 1 | 39% |
| For an evening out | 64 | 7 | 1 | 8 | 25% |
| All of them | 278 | 70 | 28 | 9 | 38% |

So before, about six suggestions in ten could have been one that nobody says is open. Now none is. What that leaves goes by the time of day. This is how often at least one of the up to four was open, for a kind in a city:

| | 9 AM | Noon | 3 PM | 6 PM | 8 PM |
| --- | --- | --- | --- | --- | --- |
| To eat and drink, on a Wednesday | 13 of 39 | 32 | 31 | 28 | 22 |
| And on a Saturday | 11 of 39 | 34 | 33 | 32 | 27 |
| To browse and look at, on a Wednesday | 3 of 20 | 16 | 16 | 2 | 0 |
| And on a Saturday | 2 of 20 | 16 | 16 | 4 | 0 |
| For an evening out, on a Wednesday | 1 of 20 | 3 | 3 | 5 | 7 |
| And on a Saturday | 1 of 20 | 2 | 2 | 6 | 8 |

Restaurants that sell through Square aren't in there. Their hours come from Square, and these pages were saved without it. The app used to go through three places for each thing somebody wants. Now it goes through everything the map found, eight at a time and sixteen at most.

**All The Places** collects the shops of chains from their own websites, free for everybody to use. It would help with 11 of the 278 at most, which is 4 in 100, if it had the right hours for every one of them. We only took the list of chains it has, and held the names of our places against that. The way in would be 5, so it isn't built.

## Whose terms apply

- **Apple Maps.** Apple's, for people who make apps. A place or a way from there may be shown on Apple's own map and on no other. So every map in the app is Apple's, with its logo and the link to its terms on it. What it says "may not be cached, pre-fetched, or stored", except "on a temporary and limited basis". So what a search found counts for ten minutes, and then it's asked again. Your phone does keep the names of the places you went to and the ways you took. That's your own diary, and you can erase one place from it, or all of it.
- **The US weather service.** What it publishes belongs to everybody. It wants every program to say what it's called. The app names it, and on the other side of a plan a tap opens its page.
- **Google Maps and Waze.** Nothing comes from them. If one of them is on your phone, a tap on a place can open it there, and **Show the way** opens the way there. Apple's name and point for a place may go to Apple's map only. So the app looks whether OpenStreetMap has a place of the same name within 150 meters, in the squares your phone has already, and hands over that name and that point. When it hasn't, the place opens on Apple Maps, whatever you've picked.
- **OpenFreeMap.** The squares are free for everybody, without a key and without a limit. Nothing is drawn from them any more, and the app only reads what's around the corner of a place. It asks to be named as "OpenFreeMap © OpenMapTiles Data from OpenStreetMap", and it is, wherever the app tells you something from a square.
- **OpenStreetMap.** © OpenStreetMap contributors, under the [Open Database License](https://opendatacommons.org/licenses/odbl/). Whoever shows any of it has to say whose it is. The app does, beside whatever comes from there. In front of a suggestion or a plan it's only named, and on the other side a tap opens the page about it. The file with the hours has the same license, so it may be kept and shared. There's also a public server that answers questions about the map one by one. [FOSSGIS](https://www.fossgis.de) runs it for people who work on the map and asks apps to stay away, so we don't use it.
- **Overture Maps Foundation.** "Places is published under the CDLA Permissive 2.0 and Apache 2.0 licenses, depending on the source." The [first](https://cdla.dev/permissive-2-0/) and the [second](https://www.apache.org/licenses/LICENSE-2.0) both let anybody use, keep and share it. We don't pass on any of its rows, only whether a place that your phone names has closed. The app names Overture beside that, and under **My places**.
- **iNaturalist.** What somebody saw is theirs, and they choose the license. We take what it was, which day that was and the number of its page. No photo, and never who saw it. A tap opens that page, and there they're named the way they want to be.
- **Wikipedia.** Its texts are under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The app takes one sentence and names the license with it. A tap opens its article, and that leads to everybody who wrote it.
- **Places' own websites.** What's on them is theirs. For hours, menus and shows we take facts that they tell everybody: times, names, prices and days. No text and no pictures. A tap on one of them leads to their website.
- **Square.** Theirs. Its service is made for assistants that help people order, and it takes no key. Square's own people ask whoever makes an app that people pay for to talk to them before it goes live. So all of this is off until the owner has done that and switches it on. We take facts: names, addresses, hours, dishes and prices. They're kept for hours or a few days, and not for weeks.
- **Ticketmaster.** Theirs, for developers. Whoever puts in a key agrees to them, so read them first. They allow 5,000 calls a day. Answers may only be kept "for reasonable periods", and something goes within 24 hours when its owner asks for that. An app needs a privacy policy, and it may not take the place of Ticketmaster's own page. So we keep shows for a day, the app names Ticketmaster beside them in front and behind, and a tap opens the show's own page there. Whoever wants to go is sent to that page to buy.
- **Square.** A menu there is the restaurant's own. The app says that it's from Square, and a tap opens Square's page.

## Why not the big place databases

Google, Foursquare, Mapbox and TomTom have opening hours for apps, too. We read their terms on December 27, 2026, and none of them fits. Google allows its hours only on its own map, and nobody may keep them. Foursquare and Mapbox don't allow keeping them either. TomTom allows it only on the phone itself, and never for several people. And all of them would learn what each person looks for, one ask at a time.

A place's own website is where it changes its hours first. What's in OpenStreetMap may be kept and shared, so one look is enough for everybody around there.

## What they learn about you

| Who | What they hear | Who asks, and how often |
| --- | --- | --- |
| Apple Maps | What you're after, where you are, or the street you've typed instead, and where you might go. A place's name, when you tap it, or to see its hours there. Which part of town is on a map | Your phone, whenever it looks for somewhere, and for the map behind a suggestion once that has been up for a moment |
| Google Maps or Waze, if you've picked one | Which place, by the name and the point OpenStreetMap has for it. For the way there, the point alone, and in Google Maps also where you start if you've typed that. Not where you are | Your phone, when you tap a place's name, the map or **Show the way** |
| The US weather service | The area, to about a kilometer | Your phone, and our server before an order. Our server also asks which time zone a place is in, once, when its calendar could mean another one |
| OpenFreeMap | Which square of the map the place on your sign is in, about a mile wide | Your phone, once a month for each |
| iNaturalist and Wikipedia | Where the place on your sign is | Your phone, for each sign |
| Our server | The names, the websites and the areas of up to eight places your phone is choosing between, and which day it is. When you're after something to eat or drink, also the area you're in, to about a kilometer. Not what you're after, not when you'd go, and not which one it takes. It could guess the part of town you're in, and no closer | Your phone, before it suggests something |
| Our server again, for whoever turns on [the coach](coach.md) | The kind of place, the minutes, the day and part of it for each walk they took or passed on, and what they'd like. Not which place, and not where they are | Your phone, when there's something new, when you open the app, and before it looks for a walk while it's closed |
| A place's website | That a server looked, for everybody who asks that week. Not who, not how many, and not from where | Our server: three pages once a week, and one page once a day |
| Apple's notifications | That a knock came for one of our phones, and when. It's sealed, and as big as any other, so not who it's from and not what it says | Our server, when a friend asks you along, moves it, calls it off or answers you |
| OpenStreetMap US, who publish OpenStreetMap's places as a file | Which parts of the file are read, and from that which region somebody asked about, about fifty kilometers wide. Nothing smaller | Our server, once a week at most for each square of the map |
| Square | An area, to about a kilometer, that somebody would like something to eat or drink in. Which restaurants' menus are read. Not who, and not how many. If you order at one, [a little more](runner.md#who-else-we-thought-about) | Our server: once in six hours for each area, and once an hour for each menu somebody could need. Two more times right before an order |
| Overture Maps Foundation, whose files lie at Amazon | Which parts of the files are read, and from that which square of the map somebody asked about: about five kilometers wide, and two in the middle of Manhattan. Not which place in it | Our server, once in 30 days for each square |
| Ticketmaster | A square of the map, about five kilometers wide, and our key. Not which place in it | Our server, once a day for each square |
| Apple, for whoever likes to [sign in](accounts.md) | That you're signing in to Sweet Walk, with a print of the key that signs your yeses, and later whether that still holds. Nothing about a walk | Your phone, when you tap Sign in with Apple, and after that whenever you open the app |
| Apple again, for its keys | That a server looked. Nothing about who | Our server, once a day while people sign in, and every ten minutes at most when somebody comes with a key it doesn't know |
| Google or Facebook, for whoever signs in with one of them | That you're signing in to Sweet Walk, with a print of the key that signs your yeses. Nothing about a walk | Your phone, when you tap that button and once more when the page comes back |
| Google and Facebook again, for their keys | That a server looked. Nothing about who | Our server, like Apple's |
| Cloudflare, for whoever [signs in by email](accounts.md#an-email-address) | The address, and a message with a code | Our server, each time you ask for a code |
| Swytchcode | The names, the websites and the areas of places that somebody has to read, and the beginning of what they say. Not who asks | Our server, in one call for all of them, and in none for what's known already |

When you tap who said something, that page opens in Apple's browser over the app. It learns what any page learns about a visitor, and nothing from us.

Whatever your phone asks is on the receipt in the app, and it's written down there before it goes.

If you've let the app see when you're busy, it also looks [while it's closed](sweet-walk.md#when-youre-free). Then the same ones hear the same things, but from about where you last looked, to about a kilometer, instead of from where you are. Nobody hears that you're busy, or when.

What Adaption, Square and Cloudflare hear is on [the page about the runner](runner.md#who-else-we-thought-about). All of it in plain words, for whoever uses the app, is [our privacy policy](../edge/privacy.mjs): at `/privacy` on the server's address, and one tap from the page in the app about what it knows. When the runner lives on your own computer, that computer asks instead of our server. It never asks Ticketmaster, and with `--offline` it asks nobody.

## What it can't promise

- A website can be out of date about itself. We say what it says, and that it said so.
- A place that lists its days and leaves one out counts as closed on that one. On Thanksgiving and Christmas Day it only counts as open when it says so.
- When two places share one website, only the one that was asked about first gets its hours from there that week. The other one has what OpenStreetMap knows.
- A dish or a show whose name sounds like an order to somebody, or has a phone number in it, is left out. So is an honest one now and then.
- What somebody changed on OpenStreetMap in the last weeks isn't in its file yet.
- Of real places, only restaurants that sell through Square can take an order from here, and many don't sell through it.
- No table, ticket or spot at a real place is ever booked from here. You do that, and what the plan says about it is what you've told it.
- A phone number can be out of date like anything else on a website, and somebody has to pick up.
- A restaurant that goes by one name at Square and by another on Apple's map isn't recognized, and then it's a place like any other. How often that happens we haven't counted yet.
- Overture's list doesn't know about every place that has closed, and it's a few weeks behind. Until somebody has said so, such a place can still come up.
- Some websites turn away visitors from a cloud. Then only OpenStreetMap and Ticketmaster can help.
- Shows come from whoever sells them or puts them on. Neither says that you'd still get in.
