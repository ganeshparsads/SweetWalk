---
name: Sweet Walk
description: One loud thing on each screen, and quiet around it
colors:
  page: "#4A1036"
  words: "#FFB36B"
  box: "#6E2752"
  words-on-stop: "#FFEBC2"
  after-a-walk: "#FFEBC2"
  stop: "#BD2C19"
  goal-first-row: "#5E1C46"
  goal-second-row: "#6E2752"
  goal-third-row: "#7F3763"
  panel: "#2E0F24"
  pressed: "#E89A4F"
  walk-ground: "#FFEBC2"
  walk-ink: "#4A1036"
  food-ground: "#F5BE2A"
  food-ink: "#4A1C0A"
  outdoors-ground: "#6FB389"
  outdoors-ink: "#12392A"
  people-ground: "#93C4DE"
  people-ink: "#123A56"
  activity-ground: "#F0AEB6"
  activity-ink: "#7E1233"
typography:
  sign:
    fontFamily: "Detour Sign, SF Pro Rounded, sans-serif"
    fontWeight: 940
    lineHeight: 1
  number:
    fontFamily: "SF Pro Rounded, sans-serif"
    fontSize: "26px"
    fontWeight: 900
  name:
    fontFamily: "SF Pro Rounded, sans-serif"
    fontSize: "23px"
    fontWeight: 900
  heading:
    fontFamily: "SF Pro Rounded, sans-serif"
    fontSize: "20px"
    fontWeight: 900
  sentence:
    fontFamily: "SF Pro Rounded, sans-serif"
    fontSize: "18px"
    fontWeight: 600
  button:
    fontFamily: "SF Pro Rounded, sans-serif"
    fontSize: "18px"
    fontWeight: 900
  row:
    fontFamily: "SF Pro Rounded, sans-serif"
    fontSize: "17px"
    fontWeight: 800
  detail:
    fontFamily: "SF Pro Rounded, sans-serif"
    fontSize: "15px"
    fontWeight: 600
  smallest:
    fontFamily: "SF Pro Rounded, sans-serif"
    fontSize: "13px"
    fontWeight: 800
  code:
    fontFamily: "SF Mono, monospace"
    fontSize: "13px"
    fontWeight: 500
rounded:
  card: "34px"
  box: "26px"
  button: "999px"
  tile: "24%"
spacing:
  between: "12px"
  group: "18px"
  inside: "20px"
  margin: "24px"
  margin-wide: "48px"
  touch: "44px"
components:
  button-main:
    backgroundColor: "{colors.words}"
    textColor: "{colors.page}"
    rounded: "{rounded.button}"
    height: "58px"
  button-on-a-food-walk:
    backgroundColor: "{colors.food-ground}"
    textColor: "{colors.page}"
    rounded: "{rounded.button}"
    height: "58px"
  button-second:
    textColor: "{colors.words}"
    rounded: "{rounded.button}"
    height: "50px"
  button-stop:
    backgroundColor: "{colors.stop}"
    textColor: "{colors.words-on-stop}"
    rounded: "{rounded.button}"
    height: "50px"
  box:
    backgroundColor: "{colors.box}"
    textColor: "{colors.words}"
    rounded: "{rounded.box}"
---

# Design System: Sweet Walk

**New code follows this page.** The app's colors follow it already. Its layouts are older and change over screen by screen. Where the two differ, this page is right. When you touch a screen, bring it over whole, so no screen is half one and half the other. The pictures in [Sweet Walk](docs/sweet-walk.md) still show the look from before.

- [Colors, letters and space](docs/design/1-foundations.jpg)
- [Buttons, fields, rows and rays](docs/design/2-parts.jpg)
- [Kinds of screens](docs/design/3-screens.jpg)

The people, places and numbers in the pictures are made up.

### Before you open a pull request

1. Is there one loud thing on the screen, a title or a bright block?
2. Is there one main button at most?
3. Does every color do its own job, and no other?
4. Is it built from parts that are on this page?
5. Is everything somebody taps at least 44 pt high, and no text smaller than 13?
6. Is there always a word, a check or a mark beside a color that means something?
7. Does it hold up under [Accessibility](#7-accessibility)?

## 1. Overview

**Creative North Star: "The Shout"**

"That walk was SWEET!" is something people say, so the app says it loudly, and only that. Each screen has one loud thing: a title from edge to edge, or one bright block. Everything around it is quiet, so nobody has to look for what to do.

One piece of geometry runs through it. A walk of 18 minutes is 18 rays. Standing in a ring around their number, they're the price. In the ring that breathes, they're the walk. At the end they burst out from behind the word you pick. The day tiles are the same rays, all from [`Burst.swift`](ios/SweetWalkKit/Sources/SweetWalkCore/Burst.swift). The logo is a shoe print with twelve soft rays behind it: the grooves in the sole make an S and a W, and thirty small bare feet walk around its edge. Its drawings are in [`docs/art/logo`](docs/art/logo), and at 48 points and under it has a drawing of its own with wider grooves, ten rays and no feet.

**Key characteristics:**

- One loud thing on each screen
- Plum pages with peach words, the two colors of the logo, and few others
- Lists for settings and links, tiles only for picking several things
- Rays for minutes, and no other decoration
- No shadows, and no photos except your own face
- Movement that explains: ring, then walk, then burst

## 2. Colors

A color is picked by what it does. In code it's called by its job, never by its looks, so nobody uses one because a screen needs some color.

The app has them in pairs, a ground and what's written on it, in `Paint.swift`: `.page`, `.block` (what's bright or picked), `.box`, `.panel`, `.afterAWalk`, `.stop` and `.goalRows`. The color of a walk is its `purpose`, in `Purpose.swift`: `paint` with plum words, and `tile` with its own ink for a day or a label.

| Job | Color | Where | Contrast |
| --- | --- | --- | --- |
| `page` | Plum #4A1036 | Every page, and the words on anything bright | 8.4 with `words` |
| `words` | Peach #FFB36B | Words, the bright block, the main button, what's picked | 8.4 with `page` |
| `box` | Soft plum #6E2752 | Boxes with rows, fields, what isn't picked, the rays behind a label | 5.7 with `words` |
| `afterAWalk` | Pastel yellow #FFEBC2 | The page after a walk | 12.6 with `page` |
| `forThisWalk` | One of the five below | The card, title, rays and button of a walk | 6.0 to 12.6 with `page` |
| `stop` | Red #BD2C19 | Deleting, canceling, blocking, and a helper that was stopped | 5.1 with `wordsOnStop` |
| `wordsOnStop` | Pastel yellow #FFEBC2 | Words on red, because peach is too close to it (3.4) | 5.1 with `stop` |
| `goalFirstRow`, `goalSecondRow`, `goalThirdRow` | #5E1C46, #6E2752, #7F3763 | Goals that aren't picked, one shade to a row | 6.9, 5.7 and 4.5 with `words` |
| `panel` | Deep plum #2E0F24 | A panel that comes up over a page | 9.9 with `words` |
| `pressed` | #E89A4F | A main button under a finger | 6.5 with `page` |

### What a walk was for

Five colors have a meaning: they say what a walk is for. They're on everything about one walk, and on its day and its place. The calendar explains them behind the question mark at the top.

| Kind | Ground | Ink | Contrast |
| --- | --- | --- | --- |
| Just a walk | #FFEBC2 | #4A1036 | 12.6 |
| Food and drink | #F5BE2A | #4A1C0A | 8.4 |
| Parks and water | #6FB389 | #12392A | 5.2 |
| With people | #93C4DE | #123A56 | 6.3 |
| Things to do | #F0AEB6 | #7E1233 | 5.7 |

The kind comes from what the walk was for, and never from chance. When the kind isn't known, it's just a walk. A label or a friend's picture can have any of the five, and there it's only a color.

### Named Rules

**The One Job Rule.** A color does what the table says and nothing else. Something new uses a color whose job it shares. If there's none, it's plum and peach. Those two are the logo, so they're what people see most.

**The Plum Page Rule.** Every page is plum, with two exceptions. The opening and "You're ready" are peach and the page after a walk is pastel yellow, because they celebrate. Deleting everything is asked on red.

**The Picked Rule.** Peach is picked. Soft plum or an outline isn't. Only on "What gets you out" does a picked tile have the color of its kind instead.

**The Red Rule.** Red is for what can't be taken back. The button that keeps things is the filled one, and it comes first. On the red page that one is pastel yellow, and the one that deletes is outlined.

**The Color Leads Rule.** A walk keeps its color from the first card to the calendar. The card has it, front and back. "I'll go" fills the whole screen with it, from the clock to the bar at the foot, as if the card had grown: that's the plan, with "Leave now". On the way there the page is plum again, and the title, the rays and "I'm there" have it. Today's suggestion, a saved place and a friend's newest walk have it too. The words on a card and on those buttons are plum. Two food walks next to each other are both honey, because the color says something and isn't there for variety. Questions on the way, such as "Got a table?", have no walk's color. They're peach.

**The Flash Rule.** Color goes all out in three moments and nowhere else, and then it settles. See [Big moments](#big-moments).

**The One Ray Rule.** There's one shape of ray: round ends, narrower toward the middle, and long and short in turn. It's the same around a number, lying as a walk, on a day, a label, a friend's picture and the streak, and bursting from behind a word. Only its size changes. Behind a label all of them run off the screen. The logo has its own drawing.

**The Contrast Rule.** Words have at least 4.5:1 on what's behind them, and lines and marks that mean something at least 3:1.

## 3. Typography

**Sign face:** Detour Sign, made from [Google Sans Flex](https://fonts.google.com/specimen/Google+Sans+Flex) under the [Open Font License](ios/SweetWalkKit/Sources/SweetWalkDesign/Fonts/OFL.txt). SF Rounded Black steps in for scripts it doesn't cover.
**Everything else:** SF Rounded, which grows with the reader's text size.

### Hierarchy

Sizes are at the phone's usual text size, and all of them grow with it.

- **Title** (Detour Sign, weight 720 to 940, width 25 to 151): capitals, one to four words on one or two lines, from edge to edge. One to a screen.
- **Number** (black, 26 pt): what a slider is set to
- **Name** (black, 23 pt): the place on a card, or when to leave
- **Heading** (black, 20 pt): over a box or a group
- **Sentence** (semibold, 18 pt): one or two lines under a title
- **Button** (black, 18 pt), or 17 where it's outlined
- **Row** (extra bold, 17 pt), and its **detail** (semibold, 15 pt)
- **Smallest** (extra bold, 13 pt): the words in the bar and the days of the week. Nothing on a screen is smaller, except the date on a label.

### Named Rules

**The Edge-to-Edge Rule.** Letters touch both margins. A test measures this on phone and tablet boards, with short words, long words, phrases and accents. Scripts the sign face doesn't cover are scaled to fit instead.

**The Exclamation Rule.** Only the words for a walk get an exclamation mark: SWEET!, WORTH IT!, SHOUT! There's one more: on STAY IN, "Staying in today does not count against your streak!"

**The Small Word Rule.** When a sentence is broken into lines, "in", "of" or "or" never stands taller than the rest. Nobody walks for those.

## 4. Layout

**The One Margin Rule.** Everything on a board begins at the same left margin as its letters: sentences, chips, fields, buttons and cards. The margin is 24 pt, or 48 on a board wider than 600. What's on a card or in a box begins 20 pt further in. There are 12 pt between boxes and 18 over a heading.

**The Loud Rule.** A screen has one large title or one bright block. Room that's left over goes between the title and the buttons, and nothing is made larger to fill it.

**The List Rule.** Settings, and pages that lead to others, are rows in a box. Tiles are only for picking several things.

**The Decision Rule.** One solid button to a screen, or to a card. The letters give way first, and when that isn't enough the whole board scrolls.

### Kinds of screens

A new screen begins as one of these. [They're all drawn here](docs/design/3-screens.jpg).

- **Start:** one bright block with the main button in it, and one field under it.
- **Suggestion:** a card with its title, the rays, the place, one line of facts, their website, "What's there" and the yes.
- **Plan:** title, rays, when to leave, one row for what's there, "Leave now".
- **List:** title, then boxes with rows.
- **Question:** title at the top, one line and the answers at the bottom.
- **Picking:** title, what there is to pick, then one button.
- **Typing:** a panel over the page, with the field, suggestions under it and the keyboard.
- **Celebration:** rays burst from behind the word, on a bright page.
- **Loading, nothing found, broken, empty:** say what's going on in one line, and offer one way on. An empty page shows what will be there, not a blank: My places has its map, with a ring as far as somebody walks. Then it says how to start.

A page with more to say than one decision reads from the top down, in a column no wider than 640 pt.

A board that's wider than it's tall puts the decision beside the letters.

`JourneyTests` measures the margins on every board of every journey, on ten sizes of screen.

## 5. Elevation

Flat. There are no shadows or blurs. A card is a different color, and that's all that sets it off. A new board is hung over the old one from below, and that's the only depth there is.

A card that scrolls out of sight ends in round corners too, under the buttons at the top, and behind the button or the bar at the bottom. So a card that's cut there looks like a whole one. For as long as there's more behind a button that stays at the foot, there's a chevron over it, in the middle of a strip of the board's color that goes from side to side. What scrolls ends above the strip, so the chevron never lies on a word. At the end of the page the strip is gone.

Two questions come up from the foot on a card over the board they're about: what would be better, and which maps app. The first one ends in a field, "Or type what you'd like". That board stays in sight, darker. Beside the card there's only that board: no band of color, and no second mark. A tap beside the card puts it away. With the keyboard up the card scrolls as far as the buttons at the top and ends there with round corners.

Movement does the work instead. Everything eases out, stops in under a second unless it says so here, and nothing bounces.

- **Hung:** a new board slides up over the last.
- **At once:** a tap on the bar at the foot changes the page with no movement at all. Home, Friends, Profile and Settings are always there, so going to one is no news, and nobody waits for it.
- **I'll go:** the minutes light up one by one around the ring, sooner and sooner, and the number counts along. It takes a second and three quarters, and every button works all the while.
- **On the way:** the ring moves to the middle with the minutes that are left in it, and one more ray fills in each minute. It breathes eight times a minute, three breaths each time somebody looks, and then it's still, because the phone goes away on a walk. No words ask anybody to breathe along.
- **What it is:** eight tenths of a second after a suggestion is in front, its minutes turn into the thing once, a ray for each: steam over food, grass in the wind, a sun going down, books that lean on a shelf, a curtain that opens. Then they're the ring again. It takes two and a half seconds. Every kind of walk has one, and `Show.swift` lists them all. It's as wide as the card's words, wider than the ring. The ring comes first, so the minutes can be read from the start. On the very first card, the little turn waits until this is over.
- **Opening the app:** a right foot, a left foot, and the logo lands as the next right foot. Its rays begin at the edge of the foot, as in the logo itself, and grow past every corner. Two and a half seconds, each time the app starts, and when somebody comes back to it after a minute or more. A planned walk doesn't stop it. It never plays during a walk, or over something they were in the middle of. A tap skips it. The launch screen is only plum, so the logo isn't there before it lands.
- **Stopped:** the card about what was stopped comes down from the top and stops dead.
- **Burst:** the rays fly out from behind the word. On YOU'RE READY they do it one after another, with one ripple at the end. The button takes a tap all the while.
- **Back at once:** whoever goes back while a board is still coming up sees the one before it come up over that, like any other. The one they left doesn't show again.
- **The finger:** on "How it works" it plays its round twice and rests.
- **One screen, three steps:** "How it works" is one screen under one label. The words change where they stand, and the phone under them slides to the next picture. The label, the dots and the button stay still. With Reduce Motion the picture fades.
- **Turned round:** a card swings on its own upright middle, where it lies, and the way there is on its back. It never leaves its place, and nothing round it moves or changes its color. In the middle it stands on its edge.
- **One line for another:** the old words are gone before the new ones come, so nobody reads one through the other.

With Reduce Motion on, boards fade, the bar at the foot changes its colors along with them, and the finger and YOU'RE READY stand still. The ring doesn't breathe, the minutes stay minutes, and the app opens right on its board.

### Sounds

All of them are recordings of real wood being tapped, never a tune and never a note for each color. "Sweet!" is two quick taps, the second higher and louder. That's the app's own sound.

- **There are six:** opening the app, "I'll go", "I'm there", a new label, something that was stopped, and somebody saying sweet to a friend's walk. The one for something that was stopped is two low knocks without the two taps, because it's no reason to be glad.
- **A sound lands with what moves.** Its times come from the same numbers as the movement, in [`Chime.swift`](ios/SweetWalkKit/Sources/SweetWalkCore/Chime.swift).
- **Quiet everywhere else:** none while somebody walks, none halfway, and none for a button, a page or a week.
- **The phone decides:** the switch for silent mode silences them, and somebody's own music or podcast goes on. With VoiceOver on there are none.
- **Nothing is only heard.** Whatever a sound says is on the screen too.

What each file is and where it's from is in [its folder](ios/SweetWalkKit/Sources/SweetWalkDesign/Sounds/README.md).

### Big moments

Three moments open loud and settle in about two and a half seconds. A tap anywhere skips to the end. Color never flashes on and off: it grows once and goes once.

- **After every walk:** the walk's color fills the screen behind SWEET!, then shrinks into today in the week. That's how somebody learns that there's a calendar and what its colors are.
- **A new label:** rays in all five colors fly out from behind it, and turn soft plum. A label's color has no meaning, so all of them may join in.
- **Profile, the first time each day:** the week lights up day by day. If there's a walk today, the number of the streak goes up by one, with a small burst from today. Later that day the page is just there.

With Reduce Motion on, each one fades straight to how it ends.

## 6. Components

### Buttons

- **Main:** a solid pill, 58 pt high, peach on plum. On a bright block it's plum. One to a screen, or to a card. It says what happens: "Find dumplings", not "Submit".
- **Leave now** and **I'm there:** the same pill in the color of what the walk is for, with plum words.
- **Second choice:** an outlined pill, 50 pt high.
- **Can't be taken back:** a red pill, 50 pt high, under a filled "Keep it".
- **On a card:** "Their website" and "What's there" stand side by side over the yes, outlined, 46 pt high. An arrow that points out opens a website or a map, and one that turns, turns the card. Without a website the first says "See it on the map".
- **Not yet** ("Let it read that" under an empty field): the same pill in soft plum. The words stay peach, so everybody can read what it will do. Goals look like that too, once three others are picked. The arrow is a round one for a small place, beside a field.
- **With more than one line** a button keeps the corners of a card (34 pt), so large words stay inside.
- **Ways out** ("Not today"): plain words, 48 pt high, two side by side at most. A no is as easy to tap as a yes.
- **The ways to sign in:** each button has the colors and the mark its owner asks for, Apple's black, Google's white and Facebook's blue, all as large and as round as ours. The one for email is ours. They stand in one order on every board, and only the ones that work are there. The way past them is plain text right below, on the same board.
- **A code from an email** goes into one field, pale until six digits are in it. "Send another code" is plain words with the seconds left in it, so nothing moves when it can be tapped.
- **Switches:** a pill with a dot in it, drawn by us in peach and plum, because the system's are gray. VoiceOver still meets a real one.

### Chips

Outlined pills, 44 pt high. A tap fills one, and another tap empties it again. Where several can be true, several can be picked. A few of the same kind share out one row, and a longer word gets the room it needs. They wrap when the text is large.

**The Suggestion Rule.** Whatever looks like a suggestion does something when it's tapped. It fills in the field, and nothing goes off by itself.

### Fields

A pill in soft plum, 56 pt high.

- **Resting:** the one on Home shows a sample from what the person likes, and another one every few seconds. It stands still with Reduce Motion, and VoiceOver reads "What do you want?" and not the sample. Any other field says what goes in it.
- **Tapped:** it turns peach and comes up over Home with the keyboard, on a panel, with suggestions from their preferences under it. It isn't a page of its own: "Get me moving" stays in sight behind it, darker, and a tap there puts the panel away.
- **While typing:** suggestions that fit, with what they typed underlined. The first row always looks for their own words, so typing never depends on the list.
- **Filled:** peach, with a cross that clears it. The main button then says it: "Find dumplings".
- **Problem:** an outline, a mark, and what to do next, in words.

### Rows

A box in soft plum with 26 pt corners. Each row is at least 58 pt high and is one button: the name, what it's set to, and a chevron. A thin line parts them. A switch or a check stands where the chevron would. A row about a walk or a person begins with a small picture made of rays.

### Sliders

A number you can have more or less of is a slider, and there's only one kind. The track is a pill as high as a finger needs, 44 pt, and on When?, where it's what the board is about, as high as a thumb is wide, 56 pt. It's pale, and filled with peach as far as it goes, or with plum on a bright block. The handle is a round hole in that. One handle says how much at most, or from when on, and then the track is filled from the handle to its other end. Two say from here to there. The number stands over it in the largest letters on the card. A finger goes in steps, a tap on the number takes any other, and a finger that goes up or down moves the page. Which of the two it is goes by the way the finger has come in its first 24 pt, and then the handle has gone just as far as the finger has.

### Cards and Tiles

A card is bright and there's one in front at a time: "Get me moving", a suggestion, a friend's walk. A part of a page is a box in soft plum. A card has 34 pt corners that ease into the sides, a box has 26. Both have 20 pt inside, and 12 between them.

The start screen has one card, "Get me moving". On it are how far, how they go, and the button that finds a walk. It reads "Walk for up to 25 minutes each way", and with two ways picked "Walk or bike for up to". Walk, Run and Bike are pills, and more than one can be on. Under the card is one field, "Or tell me what you want". What's in the field counts for the button on the card, so there's one button for both. What somebody leaves out is filled in, and the slider says whose number it's on. For a guest it's "Our guess". The coach is one quiet line at the bottom, marked with the shoe.

When? is one question with three answers, one under the other below what they're for, and nothing else is on that board. **Right now** comes first and all of it is the button. It's peach with an arrow, and its words are larger than any others there, so whoever wants to be out of the door finds it at a glance. **Later today** and **Tomorrow** are soft plum, with nothing on them but those words. A tap opens one where it is, and then it reads as a sentence with the time in it: "Tomorrow, 9 AM at the earliest". The time is the largest thing on it, the slider under it goes from edge to edge of the card, and the arrow beside its name goes from there. A tap on the lines below does too. Opening one closes the other. On a tall board they grow until they reach what was picked, so all of them are where a thumb is and there's no hole between. On a wide board they're beside it.

The lines under the slider follow each step as it's made, and they keep the room they've needed once, so nothing moves under a finger. An answer that says what it means has room for its line about the weather before there is one, so nothing moves when it comes. What the weather service warns of stands over that line, in heavier letters and with a mark, because it's a reason to pick the other one. If it comes in while somebody's reading, the button takes no tap for half a second.

Tiles are smaller, two to a row: the six kinds of things that can get you out. A tap picks one and opens it. Once something's picked, its tile has the color of its kind: food, green places, seeing a friend, and pink for shows, books, art, games and sport. That's where people first meet the colors, before their first walk. The rest of the setup stays plum and peach. The tile comes with your picks on it and a check in its corner. Nothing moves while you're picking. It's the same page at setup, after the first walk that was worth it, and in the settings, with the same tiles, words to type and button at the foot. In the settings it only trades the setup's progress for the way back, and keeps the bar.

### Navigation

**The top row** has the mark on the right, and on the left what a page begins with: "With a friend" on Home, "Latest" and "This week" on Friends, and the name on Profile. So the title or the card under it starts equally high on every part of the app, and nothing jumps when you switch.

**The bar at the foot** has the parts of the app: **Home**, **Friends**, **Profile** and **Settings**, each a picture and its word, and each one tap away. It's plum like the page, with a line over it. The picture of the part you're in is filled, however deep in it you are. Profile is always a plain picture of a person, the way it is in other apps, also for whoever has a photo of their own on the page. It stays where it is while the boards change behind it. In a copy that has nobody to keep friends there are three. A page ends above it, so it covers nothing. It isn't there on the first screens, during a walk, over the keyboard, or where you're asked something: those have the board to themselves, and their own ways out.

**The mark** is at the top right of every board, and Back has the left end to itself. A tap goes to the start screen. What's planned is a line on it, and a suggestion that's still up is one step back from there. From a page it goes to today's board first while that's about something else, such as a walk that's under way. Where only one way out makes sense it's a picture.

**Back** is an arrow at the top left, on every board that has something before it, unless something larger on the board leads there already. It has no outline and no word, a finger gets 48 pt of it, and VoiceOver says "Back". A drag from the left edge does the same. It begins further out than any card does, so it never takes a finger that wants to push one aside. The title is across from it.

On the first screens there's a block beside the mark for each part, filled as far as you've come: a part with three boards fills up by thirds. Where a board has no button of its own to pass it, a small underlined **Skip** follows the blocks. On "How it works" it passes all three, and nothing larger does.

### Doors

**Profile** holds what's yours: your photo and name with a pencil right after it, your week with your streak in it and the ways to your walks and to the month under it, your goals, your labels, your places, your account, and last your passes. **Settings** holds what can be set, grouped the way somebody would look for it, and every page there is stands at most three taps from today's board. Where a board says at the top what it's about, those words have the corner.

Each door says what's set, so nobody has to open it to know: "Any, up to 25 minutes", "Ordering in, around dinner time". Both are lists. **What we suggest** has a row for each question from setup. On Profile the streak is the title, "13 DAYS", with "in a row" and the week under it. Then come goals, and a box with **My labels**, **My places** and **Want to go**. Before the first walk the title is "DAY ONE". A label opens on the same page as a new one: large, a little crooked, with rays behind it to every edge of the screen, then a title and a line about it. For one they have, the title is its date. One they don't have yet has no rays and no color, says "NOT YET", and how it comes.

**Never recommend me** is a page in Settings, under **What we suggest**. The app learns from what's skipped, but softly, so something skipped can still come up. What's on this list never does. A place, a food or a thing to do is typed in or picked from what keeps getting skipped, and the x takes it off again. A place that got "Never send me here again" stands there too.

**The coach** has one switch, in Settings. What comes from it is marked with the shoe. It never rings, and it's never a score.

### The Ring

Minutes inside a ring with one ray for each, long and short in turn. Part minutes count as whole ones, so the number is never better than the way there. Under "MIN" it says what they are: "WALK", "RUN" or "BIKE". "8 MIN" by itself was the whole outing to one person and the time at the place to another. On the first board it says neither while a walk and a ride are as likely.

### The Lead and the Rest

When there are several to choose from, they're cards beside each other, all of one size, each in the color of what its walk is for. One is in front, and the next one looks in at the edge. A swipe brings it, and so does a tap on its dot. Whatever is seen of a card at the side can be pulled, on an iPad as well, where that's a good part of it. Only the first 24 points from the left are for going back. Only the one in front can be touched or heard, so a yes is always about what somebody is looking at. The yes is as low on one card as on the next, and what else there is to tap stands above it. A suggestion that's by itself has the whole board. Every suggestion works this way, whether you asked for it or it came by itself.

### In Front, Hardly a Word

A suggestion says what it is, how many minutes, where, how long you're there, and when you're home. The minutes both ways and the time there always add up to the time home, because a sum that doesn't work out makes people doubt both numbers. With a show it's the show's own times that say how long: "8–10 PM". The rays fill the middle of the card. Under them, in the middle as well, is the name of the place, the second largest thing on it, and then the rest as one line. Nothing stands beside the ring, on a card or on a plan. That's about a dozen words on most days and never more than 25, and `BoardsTests` counts them in both languages. Whatever is as usual isn't said: no fair weather, no closing time, no goal, and the day only once. What isn't as usual is one line: that nobody knows their hours, that it rains, or who's on tonight. The plan shows the same few things, and one line more at a time: what isn't known, who's playing, or how the helper is getting on. Everything else is on the other side.

The big words say the minutes too, so for VoiceOver they reach over the ring. They leave out the name under it, which is a button: `BoardsTests` puts a finger on both.

After a walk there's more to say than on any other board, so it's asked one question at a time: how it was, what you found, and then your goal. Three dots beside the question say how far you are, and a swipe goes back or on. An answer brings the next question in the same place, so nothing else moves. Your week stands under the word, with today in it, and "13 days in a row". It's the same week as on Profile. The painted word is "SWEET!" until you say how it was, and then it's your answer. No question has to be answered: "Share it" and "Done" stand at the foot from the start. Where it still doesn't fit, as on the smallest phone, the rest scrolls behind them.

On a screen as low as an iPhone SE's the letters give way before a button does. A place's name has one line there if it fits in letters that are at most a third smaller, and the start board's cards and STAY IN have lower letters. That's `isShort`, and nothing on any other screen goes by it.

On an iPad the words of a walk and of an arrival are a step larger, because there's little else on those boards. "What's there?" stands between the other two choices there. On a phone it's under them, because three on one line read as one sentence. An iPad on its side gives the choices no more room than a phone, so there it's under them too, at the left like everything else.

With very large text the name stands right under the big words, then the minutes, then when you're home, each as wide as the card. A button is always as tall as its words, however many lines they need, and the board is scrolled instead. No word is broken in two: where a line can't hold one, `Whole` makes the letters as small as that word needs and no smaller. A small card gives its words the whole width then, with the rays and the chevron under them, so one that's half in sight says when and not only how far. In STAY IN the times come before how long the weather lasts. The way on through setup then stays at the bottom edge, so nobody has to guess that there's more. The last button is a yes to who picks the walks, so that sentence begins in sight above it, and the letters make room for it.

Whatever stands above a suggestion is the news on that board, so "Nothing fits right now" is a heading. A weather warning is a small sign with a mark and a few words of ours. A tap opens it in the service's own words, in normal letters. When a warning has moved a suggestion to a later time, the sign says which one and until when, and under it is **Go anyway**. It takes the place of the fourth thing on the board. The gravest is open from the start, and nobody can shut it.

### Friends

A friend is a drawn picture in a circle, one of eight, and never a photo. Their newest walk lies on the bright card, with what it was for in big letters. Earlier ones are rows. Saying sweet paints SWEET! over that from the left, or fades it in with Reduce Motion, and the card stays as tall as it was, so the button doesn't slip away from the finger. The letters turn once it has got there, never before. A question that somebody waits for, an invitation or "Come along?", has the only solid button until it's answered. Whoever said yes to your link has the bright card for that day, and then no walk gets a big one.

### What It Costs

Nobody has drawn the board about the paid plan, so it's made like the last look before an order. The price is painted across the board in the largest letters there are, the way Apple writes it, with "A MONTH" under it. What comes with it stands on one card. Right over the one solid button it says what happens and when: free until which day, the price after that, how to end it. "Not now" is a button of the same size, and the way back is there from the first moment. Where it doesn't all fit, the button stays at the foot, and what happens and when moves up under the price. No countdown, no crossed-out price, nothing that's chosen for them.

### The Message

"What it gets" shows what would be sent as a list: what each part is, and under it what it would say. The list is made from the note itself, so it can't say less than what goes. Under it stands the next message, word for word.

### The Back of a Card

"What's there?" turns the card over like a flashcard, and so does a tap anywhere on it that isn't a button. Another tap turns it back, also while it's still on its way. Only the card turns: the board, the bar at the top, the dots, the next card and the menu stay as they are. A board that's one sign and no card turns over what's between the bar and the menu, and its back is a card like the others, with corners of 34 pt and 20 pt inside, on the board's own ground. So on a phone there are 4 pt of the board on each side of it, and its words stand where the front has them. The first suggestion ever turns a little and back by itself, once, so people know there's something behind it, and its back does the same, once, so they know it turns back. It doesn't do that under a finger, with Reduce Motion or with VoiceOver. The back has the color of its front, and "Their website" is on both sides. At the foot of a suggestion's back are the yes, a line, and "Save it to Want to go". It has no button that turns it: a tap on any blank part does, and so does the arrow at the top. On a plan the foot is just what the front has, at the very same spot, with the button that turns it. So nobody turns it back to say yes. What doesn't fit above that scrolls inside the card, and the small tab says that it goes on. With very large words the foot scrolls along. The back begins with what most people turn it for, in one line: how far it is, and until when they're open, or that we couldn't find that out. Then come the way there on real streets and a banner on one line: how often you've been there, and up to two words for what's there, each only when it's sure and makes sense by itself. One that doesn't fit is left out and never cut off. A tap opens it to whole sentences without any headings, and under them who told us and when, where a tap opens the page it's from. When nothing is known it says so, and opens to a light word about finding out. What comes in while it's up never moves anything, and is read out once to whoever can't see it, without moving them. None of that is in front, so there's nothing to press there but what decides, and the name of the place, which opens it in your maps app. The arrow at the top turns an open card face up before it goes back a step.

### The Map

Every map is Apple's own, without shops on it, and the streets are as clear as in Apple Maps. What Apple's map tells an app may be shown there and nowhere else.

It loads while the front of the board is still up, so the streets are there once you turn it.

Nothing of ours lies over the streets, not even until they're in. The board's color did once, and on a real phone it stayed: names on pink, and not one street. A light board has Apple's map for the day, and a dark one the map for the night. A map has a card's corners and an outline. The way to a place is drawn as its minutes, one mark for each. Once you've been, it's painted in for good, in the color of what the walk was for. A place is a round tile with a ray for every minute, in the colors of what it was for.

Apple's logo and the link to its terms stay whole. The round corners don't cut them, and nothing of ours lies on them.

You can move the map under "My places", and two taps show everything again. The others stand still. Everything on a map is also said beside it, so VoiceOver goes from its name to Apple's link, and not through every street. Several lines that are read out as one go through `readsAsOne`, because iOS puts a comma behind each of them, also behind a full stop. Without a net the ground stays empty, and the way is on it all the same.

### The Day Tile

A day out: a small square in the color of what it was for, one of the five, with a ray for every minute. A day a pass covered, or one the weather took, is an outline with a word in it.

### The Goal Tile

Each goal is a little sign: "DAYS OUT", "LESS TAKEOUT". They're shades of plum, one to a row, and turn peach when picked. Under it is an outlined button with its number and a pencil, on every one of them, so it shows at once that the number is theirs to set. It opens a card with our slider. A check sits on the corner of the ones that are picked. With three picked, the others step back until one is let go.

### The Label

Round, in one of the five colors, which means nothing here: what happened in the sign's letters, the day under it, and a mark on the rim for every minute. A new one is laid on by hand, a little crooked, and has the board to itself. It comes up once, after a walk, and nothing says beforehand that it might.

### The Last Look

The one board where an order gets its yes is a ticket: one plain card with a thin line across. Above the line is a row for each thing, with its price at the right. Under it stands when it's ready, who takes the money, and until when it can be called off. Above it stands the total, in the largest letters on the board, and on the button the same number once more.

- What can be changed is changed on the ticket: how many of it, as chips, and something else from the same menu, as chips with their prices, once they've tapped for them. A number that isn't on offer isn't drawn.
- While today's price of something else is asked for, the letters have the one on the menu, the ticket says that it's being asked for, and the button takes no taps. Another price lands with one press. With Reduce Motion it's just there.
- What they picked instead can be sold out. Then the board says so in letters, with the rest of the menu on a card under them, so what they had before is one tap away.
- **Go without it** is as large as the yes and right under it, only outlined. Where the ticket is longer than the screen, both stay at the foot.
- A new price after a yes is the same board, in the same colors. "IT'S NOW" stands over it in the letters, one sentence under them says that nothing was ordered, and on the ticket the old price is crossed out in front of the new one.
- VoiceOver reads the total before the button, as a sentence.
- Practice looks the same, with its line about test money on the ticket.
- **Before a call** it's the same card. Above the line are the place and its number, what's ordered and for when, the name on the order with a pencil, and a slider for the most it may cost. Under the line: you pay at the counter, and what that leaves of the week. That an AI calls, that it says so, that the call is written down and who hears the name stands right under the card, never behind a tap.
- **The way to a call** is a row with words on the plan and on the walk, "Call to order ahead", never a picture of a phone by itself.
- **A yes to more than one order** ("Orders by itself") says what it covers in four rows, each with a check mark: when it orders and how much, when it still asks, who's paid, and how it ends.

### At the Counter

What's said at the counter fills the width of the board, for somebody who reads it at arm's length in the sun: the number, or what to ask for where there is none. Under it are the shop's name, what's coming, and whether it's paid. **I have it** is the solid button. This board comes before every other one about that walk, except a question that has to be answered first. Whoever has paid at Square and didn't get it keeps what to say on the board that comes after.

**I didn't get it** leads to a board that's turned around and shown: "SHOW THEM THIS", and on one card the shop's name, what was ordered and what the shop knows it by. Under it stands how it is with the money. The arrow leads back, and its two answers take no taps at first.

### Posters

Four shapes, drawn at the size they're sent, so what you see is what goes out. What you went for has the biggest letters, and where it was stands right under it. The minutes do what the thing does, one ray for each: steam over dumplings, bars of sound over a band, the sun going down behind the letters. Its color says what the walk was for, as on its card and its day on the calendar, and the other color is always plum. It can be light, plum on the walk's color, or dark, the other way round. It starts dark for a walk after dark, and a tap changes it for all four shapes. On Share it a dark one has a thin peach edge, because the page is plum too. The edge isn't in the picture that goes out. Below are the facts of this walk, a card with the one line that only fits it, and your word for it as a label, a little crooked.

A poster is only given words that are ready to be painted. The map, the streets, the time on a clock, anybody's name and what the walk took the place of aren't among them, so none of them can end up on one. What somebody types for a poster goes on that one and nowhere else. "Place" is on for a place the app found, and off to begin with for an address or a place of your own.

### The Lock Screen

What you're walking for, the minutes left, and the walk filling in. Nothing to tap.

## 7. Accessibility

Everything here is part of a screen being done.

- **Words:** at least 4.5:1 on what's behind them, large ones too. The tables under [Colors](#2-colors) say what each pair has.
- **Fingers:** at least 44 pt each way. Where something looks smaller, such as a dot, a day or the question mark, the room around it takes the tap.
- **Large text:** all text grows with the reader's setting. A row gets taller, chips wrap and the board scrolls. What has to fit its place, such as a day's number, shows large on a long press.
- **Color is never alone:** green is darker than pink, so somebody with red-green color blindness can tell them apart. A day in the calendar says its kind in words when it's tapped, and VoiceOver says it with the date. In the calendar's key each color has a plum outline, because some of them are close to peach.
- **Differentiate Without Color:** with this iPhone setting on, each colored day and the key get a small sign: a fork for food and drink, a tree for parks and water, two people, and a star for things to do. Just a walk has none. Without the setting nobody sees them.
- **Increase Contrast:** boxes, fields and tiles that aren't picked get a peach outline, because soft plum on plum is only 1.5:1. Their words are easy to read without it.
- **Reduce Motion:** big moments fade to how they end, and nothing moves by itself.
- **Changes by itself:** the sample in Home's field goes through its list once and stops. It stops at once when it's tapped.
- **VoiceOver:** rays are hidden from it, except where they say the minutes. A big moment is one sentence, "13 days in a row", and never holds up the next button. After a walk each new question is read out when it comes.

`LoopTests` runs Apple's own accessibility check on the boards. A new screen joins it.

## 8. Do's and Don'ts

### Do:

- **Do** put what they want first, in the largest letters there's room for.
- **Do** let one word be enormous, and keep the rest quiet.
- **Do** start from the parts and the kinds of screens on this page.
- **Do** put a color's name by its job in the code: `forThisWalk`, not `honey`.
- **Do** say what happened in plain words, and what comes next: "Rain is likely. Good for a walk after that: Saturday at 11:00."
- **Do** name a habit only as what a treat takes the place of: "Instead of ordering in."
- **Do** draw the icons with `swift run sweetwalk-art`, so they can't drift from the app.

### Don't:

- **Don't** bring up steps or calories by yourself. They're for whoever turns them on in Settings, only from walks with Sweet Walk, and never a goal, a streak, a reason for a suggestion or anything the coach hears of. **Don't** mention exercise, or make anyone feel bad about a day they missed. A test fails if you do.
- **Don't** rank anyone by distance or speed.
- **Don't** add a photo of food. The words are better.
- **Don't** use shadows, gradients or glass.
- **Don't** use a color because a screen looks empty. Empty is fine.
- **Don't** put a color's number into a screen. If the one you need has no name, it isn't in the system yet: talk about it first.
- **Don't** claim what nobody has said: that a shop is open, has dumplings, or that Maya is coming. When the shop says it, so do we, with who said it on the other side.
