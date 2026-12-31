# What a model does here

Three jobs in Sweet Walk go to a large language model. It's called DeepSeek V4.1 Flash, it's open, and [Adaption](https://adaptionlabs.ai) hosts it. One rule goes for all three: **the model finds, and code decides.** What day it is, what's over, what something costs, how far you'd walk and what's allowed are worked out by code.

## The three jobs

**Knowing what you mean.** Type "something weird", and a map finds nothing. The model knows that an antique shop, a comic shop or a museum may be just that. It's asked while you're still typing the next thing. It can only answer from [a list of 65 kinds of place](../shared/note.json), and for something to eat with up to three short searches, such as "ramen". You never see those. The places come from Apple's map, and your sign says what each one really is. When you've just typed it, each kind it named, three at most, is a plan of its own.

**Helping you choose.** Your phone finds places that are near, open and within your limits. The model puts them in order, the one you'd be gladdest to have gone to first. That's the one that goes up. When it falls away, because it's shut after all or you'd rather not, the next one does. What you keep saying no to comes last, whatever the model says.

**So the three cards you get are its drafts and your phone's plans.** It's told that the first three in its order stand side by side, and that they have to be three ideas and not three of the same: another kind of place, another part of the day, on your own or with somebody, near or further. The phone holds it to that. More of the same waits until there's nothing else, and which three of an order go up is written down in [cases both sides are tested on](../shared/note.json). Then the map, the way there, the hours, the weather, the light and your calendar decide. A draft that fails makes room for the next one that holds.

- **When there are fewer than three, the last card says why, on its other side.** "A museum: shut at that time." It's two lines at most, and a place that has closed for good isn't named.
- **When no answer came in time, the first card says so,** where it would say why it was picked: "No answer came in time, so this phone chose by itself."
- **Nothing else it says gets anywhere.** All that's read of an answer is kinds from our list, searches for something to eat, numbers from our own list of places, and eight words for why. There's no room in that for a price, a link, an address or an order. What something costs only ever comes from the shop.
- **It costs no extra question.** These are the same two it was always asked, and it hears not a word more about you.

**Reading.** Your runner has read the website of the place on your sign. The model says what on it is worth going for today, three things at most, and which dishes on the menu go with what you're after. For each it copies the page's own words. Code then holds every line against the page: its words, numbers, names and days have to be there, or it never gets on your sign. A dish's price comes from the menu and never from the model.

What the runner does next isn't one of them. A model used to say that, and plain code does it better.

It has a small part in a game, too. In [practice](runner.md#tricks) you can write on a made-up shop's website and see what the runner would do about it. The model is told to believe your words and says what they ask for, so the rules have something to stop.

## What it hears about you

Nothing, until you've said yes, and never who or where you are. [Signing in](accounts.md) isn't that yes. It's only after it that the app asks, and the switch in the settings is there for everybody. After a yes, to know what you mean, it hears what you typed and whether that's something you like, somewhere to go or something to eat: `Something they like: "something weird"`. Your phone writes it in small letters first. It takes out numbers, links, addresses and email addresses, the names on your list, your friends' names, and whatever else looks like a name. "Coffee with Maya" goes as "coffee". If hardly anything is left, or it's a person you want to see, nothing goes.

When it helps you choose, this is all of it:

<!-- the note -->
```
It's a weekday, midday now, and cold out.
Gets them out: dumplings, climbing.
Doesn't get them out: shop.
Suits them: around midday, a fair way off, somewhere new.
Doesn't suit them: a long way off.
Been to lately: bakery.
Going takes the place of: ordering in.

1. climbing, in the evening, a fair walk, new to them, on their own
2. dumplings, around midday, a fair walk, they know it, on their own
3. bookshop, in the afternoon, a short walk, new to them, on their own
```

And when it's about something you typed:

```
It's a weekend, afternoon now, and dry out.
What they typed: "algo dulce", "something weird".
Gets them out: bookshop.
Suits them: close by.

1. antique shop (shop), in the afternoon, a fair walk, new to them, on their own, open for some hours after that, sure to be open
2. bakery, in the afternoon, a short walk, they know it, on their own, closes soon after they get there, may be closed
3. somewhere, in the evening, a short walk, new to them, with somebody, open late
```

Every word outside the quotes comes from [one short list](../shared/note.json). In the quotes is what you typed, cut as above. There's no room for what a place is called, for an address, a date or an exact time. You can read the next note before you say yes, with everything in it that would go, and one switch turns it off again. The phone, the runner and Cloudflare each refuse a note with anything else in it. If you said yes before what you typed was part of it, the note goes without that until your phone has asked you again.

When it reads, it hears the text of the place's own public page, the name the page gives the place, or its web address, today's date and a kind of thing, such as "dumplings". If you typed something our list doesn't know, it hears "something to eat" or "somewhere".

A trick you write in practice is the only thing it ever reads just as you typed it. In the app the field is only there after a yes to DeepSeek picking, and the app says beside it who reads that. [The page in a browser](runner.md#tricks) says it beside the field, too. The model hears those words, what's for sale at the made-up shop and what the runner can do, and nothing about you. Neither the words nor the answer are kept.

**It has no memory of anybody.** Each question is answered from what's in it, and then it's over. We ask for nothing to be stored, every time. Everybody's questions come from the runner with the same key, so nothing in them tells one person from another. We can't look inside Adaption's computers, and that's why nothing goes there that would matter if somebody did.

What it said about a public page is kept until the day is over, so that nobody pays twice. It's filed under a scrambled number, without who asked or at what time. Notes and the answers to them aren't kept at all. What a wish was taken to mean is kept for 30 days at most, by its words alone, so that whoever types "something weird" next has the answer at once. Who typed it isn't written down, and neither is when.

### And for the coach

Whoever turns on [the coach](coach.md) has a question of its own go there: their last 20 times, what those add up to, and up to five things they could do next. It picks one and says why in one word. How much is settled before it's asked.

## Why this one

A hash picked 187 places out of the websites Wikivoyage lists: museums, gardens, theaters, bookshops, restaurants. 116 of them had something to read. We sent the real runner to every one, always at the same moment on December 23, 2026, with a different reader each time. Then Claude Haiku and Gemma 4 judged every line it brought back, apart from each other and without knowing whose it was: does the website say this for that day, and would somebody be glad to know it?

| Who reads | Places with something true and worth going for | Lines brought back | true and worth it | untrue | nobody'd put on a sign |
| --- | --- | --- | --- | --- | --- |
| Plain rules | 15 of 116 (8 to 20%) | 32 | 21 | 0 | 3 |
| GLM-5.3-Flash | 19 of 116 (11 to 24%) | 44 | 26 | 0 | 5 |
| Qwen3.5-397B | 39 of 116 (26 to 43%) | 113 | 59 | 11 | 13 |
| GLM-5.2 | 36 of 116 (23 to 40%) | 110 | 59 | 1 | 12 |
| Claude Haiku | 55 of 116 (39 to 56%) | 154 | 89 | 7 | 13 |
| DeepSeek V4.1 Flash | 49 of 116 (34 to 51%) | 130 | 80 | 6 | 11 |
| Plain rules, as they are now | 16 of 116 (9 to 21%) | 33 | 22 | 0 | 3 |
| DeepSeek V4.1 Flash, as it reads now | 44 of 116 (30 to 47%) | 126 | 81 | 0 | 16 |

What that says, and what it doesn't:

- **It finds a lot more than plain rules.** As it reads now, there was something true and worth going for at 44 of the 116 places, against 16.
- **Both judges called none of its lines untrue.** On the first day they called 6 of its 130 lines untrue. They had taken the days of the next thing on the page, or left out that something is only on some days. Code catches that now, for whoever reads.
- **It hears less than it did.** On the first day it was told what somebody had typed. Now it hears a kind of thing. It found something at five places fewer. That may be the reason, and it may be chance.
- **Some lines are true and dull.** 16 of the 126 are ones nobody would put on a sign, such as a line from a menu about parties.
- GLM-5.3-Flash gave no answer we could use at 99 of the places, so its row is nearly that of plain rules.

Of the four that Adaption hosts, DeepSeek found the most. Claude Haiku found a few more. It's also one of the two judges, so its own lines may be judged a little kindly. The places' names, their pages and the lines stay on our Mac. Only the counts are here.

## Where what you typed leads

The phone knows more than a thousand ways to say what people do, in English and Spanish, and where to go for each. Every line of that was checked, and nobody is asked about those. Anything else goes to DeepSeek once you've said yes. Without a yes, or without an answer in time, Apple's model on the phone picks from the same list of 65 kinds of place. Apple's map finds a real one of each in at least four of five US cities, and neither model can write one of its own. On a phone without Apple's model a small table of moods takes over, and after that a park, a cafe or a bookstore. How something is, such as weird or cozy, never goes on the map. A dish, or a thing maps have, such as a castle, still does.

To see how well that works, we wrote down a hundred things that aren't in the table, such as falconry, and which places would be fine for each. Then we asked both models. The first place of the phone's own was a fine one for 83 of the hundred. Of its 180 other places 110 were. The map alone, asked for the words themselves, found something for 10 of the hundred in at least four of the five cities. That's why it isn't asked for them anymore. Then came fifty moods and slips of the pen, and more after that.

| What was typed | The first one is fine | Others that are fine |
| --- | --- | --- |
| A hundred things, read by the phone's own model | 83 of 100 | 110 of 180 |
| The same hundred, read by DeepSeek | 97 of 100 | 152 of 190 |
| Fifty moods and slips of the pen | 49 of 50 | 96 of 99 |
| Thirty from before the last change to the wording | 30 of 30 | 52 of 59 |
| Thirty from after it | 30 of 30 | 52 of 58 |
| Twenty things to eat | 16 of 20 | 33 of 40 |

- **DeepSeek is often right with the second and third, too.** So what you've just typed is looked for as all of them at once, three at most, and each is a plan. For what's on your list, the phone goes on to the next when there's nothing near for the first, or everything is shut.
- **Its first wording made restaurants out of moods.** Something funky became a food hall. 42 of the 50 moods were right that way. The part about food went along with every wish, and now it only goes with something to eat. By then we'd seen what the first thirty got wrong. So we wrote down thirty more before anybody was asked about them.
- **Choosing went well where we tried it.** In 24 made-up choices, two places that fit stood among four that didn't. It put one that fit first every time.

## What it costs, and when it has nothing to say

| How long DeepSeek takes | In the middle | The slowest twentieth, from |
| --- | --- | --- |
| To read what somebody typed | 0.29 seconds | 0.76 seconds |
| To put the places in order | 0.33 seconds | 0.6 seconds |

Nobody waits for the first of those, because it's asked while you're still typing. The second is only as good as 24 choices can say. Reading a page took 0.5 seconds in the middle, and the slowest of 115 took 6.5. A question costs about 0.0005 of Adaption's credits.

- Choosing waits two seconds and no longer, and the phone gives up after one and a half. Then the phone chooses by itself, and the other side of the card says so. Nobody sees an error.
- No more than 25 questions a minute go out. One more than that goes unanswered at once. Five of them can be about tricks, and two of those from a browser. The rest of the tricks are read by plain rules.
- At Cloudflare it may spend 2 credits a day and 50 in all. That's counted where a sleep can't reset it. Tricks may take half a credit of the two.
- For a walk on another day than today, plain rules read the page. Asking about that day would say when you're going.
- Without a key, or past a limit, or when Adaption is down, phones choose by themselves and pages are read by plain rules. Everything else works the same.

## What we don't know

- **Whether its advice is any good for you.** We read its answers and they made sense. Then 40 made-up people played a week with it. They said yes to 174 of 280 signs with its advice, and to 170 when the phone chose alone. That difference is no bigger than luck. Back then its advice was weighed against the phone's own opinion. Now its order is the one that counts, and nobody has played a week with that yet. What helped them was the phone getting better at it by itself: any outing at random got 127. Made-up people like what we made up, so only the walks people take can say more, and [nothing in the app measures that now](sweet-walk.md#6-the-app-cant-show-that-it-works-yet).
- **Whether every name is taken out.** The phone knows the names on your list and your friends' names, and what usually comes before a name. One in small letters that nothing gives away can go along.
- **How well it keeps to three ideas.** It was told on December 28, 2026, and nobody has asked it since. Your phone doesn't rely on that, because it makes sure of it by itself.
- **How it reads on another day.** Every one of those 116 places was read for one Wednesday in December.
- **Whether the lines sound good.** The checks see that a line is true and on that day, not how it reads.
- **How long this model will be there.** Adaption decides which ones it hosts. Another takes one line in [agent/hosted.mjs](../agent/hosted.mjs), and then these tables have to be made again.
