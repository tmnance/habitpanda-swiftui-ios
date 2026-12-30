# HabitPanda UX: Screens and Flows

**Status:** agreed by the owner on 2026-12-15, and brought to the new look, which the owner settled on 2026-12-23. Every screen is built, and so is all of the new look, which "What the New Look Changes" lists.

**What this covers:** which screens exist, what each is for, what each must always show, and how many taps each task may take. It says what the app does, not how it looks: the colors, type, marks, and art are in `docs/THEME-GUIDELINES.md`. Where that differs from the app as it is, the change is listed under "What Changes from the App as It Is".

**Evidence:** the screens as they are, from `make screens` at e87a187 (light, dark, and the largest text), and the code at that commit. For the new look, the last of its four rounds of drawings, `Design/Wireframes/2026-12-23-converge-4/`, and the code at cb60001.

---

## Decisions

The owner took every recommendation on 2026-12-15, and the rest of this file follows them. Q1 to Q11 came before this file and are built into it. Q17 to Q20 came from judging the grid's wireframes, the same day, Q21 from the owner's use of the app, Q22 to Q24 from judging habit details' wireframes, Q25 and Q26 from the forms', and Q27 to Q29 from Current Focus's and the day options', all on 2026-12-15. Q30 to Q32 came from judging the smaller screens' wireframes, on 2026-12-17. Q33 to Q38 are about the look, so they're in `docs/THEME-GUIDELINES.md`. Q39, Q41, Q45, Q46, Q48, and Q49 to Q52 are from 2026-12-20: Q45, Q46, and Q48 from judging a longer view of a habit's history, Q41 and Q49 to Q52 from judging a priority's marks, and Q53 to Q58 from judging a habit tracked with a number. Q63, Q64, and Q70 are from judging the grid's columns and the days before a habit starts, on 2026-12-20, which changed Q18; Q65 to Q69, about how the columns look, are in `docs/THEME-GUIDELINES.md`.

| # | Question | Decided | Not chosen |
| :---- | :---- | :---- | :---- |
| **Q12** | Should checking in work the same way everywhere? | Yes. The grid's rule (a tap checks in, with Undo) also holds on Current Focus and habit details, and both open the grid's day options for anything else. It takes Current Focus from 2 taps a habit to 1 | Keep the Check In! menu on those two screens (flows 1 to 4) |
| **Q13** | How is habit details organized? | One scrolling page with no tabs: today, progress, recent days, reminders, then Delete Habit at the end. Delete is then on the page itself, not behind Edit and not under the chart. The full check-in history opens from it | Keep three tabs and fix what's in them (Habit Details, flows 6 to 8) |
| **Q14** | Should progress show beside the target? | Yes, on the grid, Current Focus, and details: "4 of 5" for the last 7 days, where the first two now show only "5x/wk". This is the one new thing in this file. The grid already loads the days it needs; Current Focus has to load five more | The target alone, as now |
| **Q15** | Should About become Settings? | Yes: the same place and the same contents, under a gear. Backup is in there, and nobody looks for a backup under About | Keep About |
| **Q16** | One name for a day off? | "Day Off" everywhere. Now the same thing is "Snooze for today" in two menus, "Day off" in the day's options, and "Day off 💤 (override)" in the history | Keep "Snooze for Today" for today's |
| **Q17** | Should the grid say how many habits are left today? | Yes, as "7 left today". It counts as Current Focus does: nothing recorded today, on a day the habit is active, and out of its cooldown | Only the marks in today's column |
| **Q18** | How do an empty past day and a day before the first check-in look? | A dot, and faint stripes, as one pattern across the row, so a habit's history starts where its stripes end. Changed by the owner on 2026-12-20: nothing at all, chosen first, read as missed | Blank; the stripes only for a habit never checked in; a faint fill; "Not started" in words |
| **Q19** | What does progress say past the target? | The real count: "8 of 7" | Stop at "7 of 7" |
| **Q20** | What is a target for a grade or mood habit? | Still times a week, plus an optional lowest value that counts: "5 a week, B or better", or "Good or better" for a mood. A lower one is recorded but doesn't count toward the target | An average grade over the last 7 days |
| **Q21** | Can a day hold several check-ins? | Only for a plain habit, where doing it twice is real. A grade, a mood, or a pass or miss is the day's one answer: a new one replaces it, with Undo. Since 2026-12-20, only a plain habit aiming above 7 a week: one aiming at 7 or fewer is done or not, and a second tap takes its check-in back, with Undo | Several for every type, as now |
| **Q22** | Where are a grade or mood habit's values on details? | On the page itself, so recording one takes one tap there. The grid and Current Focus still open the day's options | Behind Check In |
| **Q23** | Does a grade or mood too low to count look different? | A grade doesn't: it has the same mark as any other, on the grid and on details. A mood's face is gray. Changed with the new look on 2026-12-23: at first, neither did | Fainter, with a dotted line |
| **Q24** | What shows on details once a pass or fail habit has today's answer? | One button, Change, which opens the day's options | Change, with Day Options beside it |
| **Q25** | Where is the lowest grade or mood that counts set? | In a row of its own, What Counts, right under Tracking | With the target, which would move Tracking above it |
| **Q26** | What if a habit's days can't reach its target? | The habit form says so, and still saves. It can happen only to a habit that takes one answer a day, such as 5 a week on weekends only | Limit the target to the days; say nothing, as now |
| **Q27** | Do rows on Current Focus show which times of day a habit is in? | No. Every row is already in the time of day at the top | Show them, as now |
| **Q28** | What if every time of day is finished, but habits are left? | Current Focus says how many, with a button to All Habits, so it agrees with the grid's "2 left today" | Only say the day is finished |
| **Q29** | Does Remove close the day's options? | Yes, as every other action there does, so Undo is always on the screen behind | Leave them open, with Undo inside, as now |
| **Q30** | Does Delete Check-Ins ask once more? | Yes. Its button opens one last question with the number in it, since it can delete hundreds at once and has no Undo | Delete at once, as now |
| **Q31** | Does Settings show the date of the last backup? | Yes, at the end of the Backup row, or "None yet". Copies are made only when asked, so it's easy to forget for months | No date |
| **Q32** | How does Contact Us reach the owner? | Through the website: its home page, as now, until the site has a contact page (the owner, 2026-12-17) | A new email |
| **Q39** | Can a habit say what each grade or mood means? | Yes: one line for each, all optional, shown beside the grade or mood wherever one is chosen | One note for the whole habit; nothing |
| **Q41** | How many habits can be today's priorities? | As many as the owner likes. Each is set for today alone, by hand | Up to three |
| **Q45** | Where does a habit's longer history go on details? | In a card of its own, right under Recent Days. All Check-Ins stays a list | Under the chart; in place of All Check-Ins' list |
| **Q46** | When does its week start? | On the iPhone's first day of the week | Always Sunday; always Monday |
| **Q48** | When does it first show? | From the first check-in | Once there's a month of them |
| **Q49** | How long does a priority's mark stay? | Until midnight, done or not. Once it's done it changes, so the two differ | It goes once it's done |
| **Q50** | Does a past day show that it was a priority? | Yes, faintly | Only today does |
| **Q51** | Does Current Focus show it? | Yes, on the habit's ring, as the grid does | Only the grid |
| **Q52** | Which past days show it? | Every day it was a priority, done or not | Only the days it was done |
| **Q53** | What is a number habit's unit? | Whatever is typed, such as pages. It follows the number on the grid's count, the day's options, and details | Picked from a list; no unit |
| **Q54** | Are decimals allowed? | Yes, to one place, for every number habit. A whole number shows without one: "20", "7.5" | Whole numbers only; a setting for each habit |
| **Q55** | What does a second number on the same day do? | It replaces the day's number, with Undo, as a grade does (Q21) | It adds to the day's total; each habit chooses |
| **Q56** | Can an amount count by staying under it? | Yes: "or fewer" beside "or more", for an amount a day. A weekly total counts up only | Not in the first build |
| **Q57** | What does a reminder offer? | A field to type the amount in the notification | A button that adds the usual amount; both; neither |
| **Q58** | What does the Last 7 Days chart show? | Progress toward the target, as for every habit: the amounts added up for a weekly total, and the days that reach the amount for an amount a day | Each day's amount as a bar |
| **Q63** | Where do the stripes before a first check-in show? | Everywhere the grid's marks are: the grid, Recent Days, and By Month | On All Habits only |
| **Q64** | What does today look like before the first check-in? | The ring alone, as on any empty today | The ring over the stripes |
| **Q70** | While a day's options are open, is its date marked too? | Yes, with the border its cell has, on the grid and in Recent Days | No |

### From the New Look

The owner judged the whole look over four rounds of drawings on 2026-12-23. These are the answers that change what a screen shows or does. The rest, about how it looks, are in `docs/THEME-GUIDELINES.md`.

| Question | Decided | Not chosen |
| :---- | :---- | :---- |
| Do the screens change with the time of day? | Only their background: a morning, an afternoon, and an evening sky. Nothing else follows the hour | A plain page; one background that never changes |
| Where are the controls on All Habits? | In the top bar, as now, with the grid from edge to edge | At the bottom, beside the tabs |
| Is there room above the grid? | 32 points, where the panda rests on today. It folds away as the habits scroll | None, as before; 12, 22, 44, or 88 points |
| How tall is a habit's row? | As now up to eight habits, and closer from nine. The habit's line gets shorter, and a cell stays 44 high | One height, however many there are |
| Does today's ring say what a tap does? | Yes, for every kind of habit | An empty ring, as before; only where a tap asks for more than a tap |
| Does a habit have a picture? | Yes, an emoji beside its name, or none. Drawn pictures are for later | No picture, as before; a tile or a circle behind it |
| Where is the picture chosen? | At the start of the name's field, suggested from the name | A card of its own in the form; a button that suggests nothing |
| When is it suggested? | At the end of each word, and on leaving the field. It follows the name until one is chosen by hand | With every letter; after a pause; keeping the first one |
| How is it changed by hand? | With a few to tap under the name, None, and a button for any emoji. That turns suggesting off, and Suggest Again turns it back on | A menu; the emoji keyboard at once; each tap the next one |
| What does a name that matches nothing get? | No picture, with the picture's room kept on the lists | A general picture; the name's first letter |
| What's at the top of Current Focus? | The day's three stops, and no panda | The time of day and the count alone, as before; the sun on an arc; the panda on the way |
| What happens when a check-in lands? | Sparks around its mark, a badge for the week, and the panda cheering on the toast | The toast alone, as before; one or two of the three |
| Where does the toast show? | Above the tabs, one width, and centered, on every screen | At the top; in place of the tab bar; short of today's column, as the grid's was |

### Decided for the Build

Four things the drawings didn't settle, confirmed by the owner on 2026-12-23.

1. **A saved habit's picture counts as chosen by hand,** and so does its having none, since nothing kept with the habit says how it was chosen. That's why a new name never changes it.
2. **A name's own emoji becomes its picture.** A name that starts with an emoji gives it up to the picture, with the space after it: once for the habits already on the phone, in a backup from before pictures as it's restored, and in the form as it's typed, where it counts as chosen by hand. A saved name that is nothing but emoji stays a name, since a habit has to have one.
3. **Outside the app a habit is its picture, a space, and its name,** as in a notification's title. Inside, the picture is beside the name and never part of its words.
4. **Editing a habit opens with suggesting off,** and Suggest One under the field when it has no picture. A new habit's form opens with suggesting on.

### Left Open

The drawings didn't say these either, and the owner hasn't been asked. Each is filled in as simply as the rest of the app allows:

* **The sky:** the hours it changes at, and which screens have it: the grid, Current Focus, a habit's page, and All Check-Ins, but not Settings, Backup, or a sheet.
* **All Habits:** what a number habit's ring says, and that a habit with some of its day's share isn't counted as left. The New tag and the count on Current Focus's tab were in every drawing, and are built, though no question asked about them.
* **Current Focus:** that "Now" is the time of day the walk is at, not the clock's; the stops with more or fewer than three times of day, while wrapping up yesterday, and once the day is finished; how many of the next habits are named; that the toast stays above Finish Up; and the small rules of a time of day that finishes itself, under "A Time of Day That's Cleared".
* **Outside the app:** that the check-ins exported as CSV have the picture before the name, so a name there reads as it did before.
* **The form:** which few pictures are offered, what Save does with a last word that hasn't been looked up, when a picture that no longer fits goes away, what an answer does when it comes while the choices are open, and the line under the field once None is chosen.
* **The celebration:** which check-ins have one, how long each piece stays, and what's left of it with Reduce Motion.
* **The panda:** that at the accessibility text sizes only the one resting on today stays, and that on a habit's page it looks over the first card alone. The choice said cards and buttons, and the drawing has the one card.

---

## What the Design Has to Serve

* **Checking in is the app.** It happens several times a day, in seconds, often with one hand. Everything else is rare.
* **Two questions bring the owner to the app:** "What's left to do now?" (Current Focus) and "How am I doing?" (the grid). Each is answered without a tap.
* **A wrong tap costs one tap.** Checking in never asks first, so it always offers Undo.
* **Nothing is found only by holding.** A hold is a shortcut, and the same action is also somewhere visible.
* **Nothing scolds.** A missed day, a low week, and an empty day are stated, not judged.
* **A check-in is worth a cheer, and nothing waits for it.** What celebrates never takes a tap, and never delays the next one.

Settled earlier and not reopened here: what a tap and a hold on a grid cell do, several check-ins a day, Current Focus as a manual walk through the time windows, the grid's sideways scroll, and the rule that a delete either asks first or offers Undo.

---

## Navigation Map

Two tabs. Forms are sheets that swipe down. Current Focus's tab has a count on it: how many habits are left in the time of day it's on, the same number the screen says, and nothing once none is.

```
All Habits ─┬─ Day options (sheet)                tap a past day, or a graded or number habit's today; hold any day
            ├─ Habit actions (menu)               hold a habit's name
            ├─ Habit details ─┬─ Day options (sheet)
            │                 ├─ All check-ins ── Delete check-ins (sheet)
            │                 ├─ Why (sheet)
            │                 ├─ Reminder (sheet)
            │                 ├─ Apple Health (sheet)
            │                 └─ Edit Habit (sheet)
            ├─ Add Habit (sheet)
            ├─ Set Aside ── Habit details         only while a habit is set aside
            ├─ Reorder Habits (sheet)
            └─ Settings ─┬─ Backup
                         └─ Admin (debug builds)

Current Focus ─┬─ Day options (sheet)
               └─ Habit details (pushed on this tab)

A tap on All Habits while it shows ──► closes what's open over the grid. With nothing open, back to today and the first habit.

A tapped reminder ──► Habit details on All Habits, from anywhere. A form being filled in stays open over it.
```

---

## Screens

Each screen also follows "Rules for Every Screen" below, which hold the touch targets, large text, and VoiceOver. Only what's particular to a screen is repeated here.

### What the Screens Share

**The sky** is behind four screens: All Habits, Current Focus, a habit's page, and All Check-Ins. It's the sky of the hour, over far peaks. Settings and Backup have the page's plain color, as a sheet does.
* It's morning from 5 AM, afternoon from noon, and evening from 6 PM until 5 AM, by the iPhone's clock where it is.
* Only the background follows the hour. No mark, button, count, or word changes with it, and nothing is said by the sky alone. VoiceOver skips it.
* It isn't Current Focus's time of day, which moves as the habits are answered or by hand: finish the afternoon at 3 PM, and the sky is still the afternoon's.
* While a screen is up, one sky fades into the next as its hour comes. After time away, or a change to the iPhone's clock or time zone, the right one is there at once.
* It stays still while a screen scrolls over it. The screen for data the app can't open has the page's plain color too.
* The grid, or the first card, stands on its horizon. With neither, as with no habits, the land fades into mist there.

**The panda** keeps to one place on each screen. It's never a button, it takes no taps, so what's behind it can still be tapped, and VoiceOver skips it.

| Where | What it does |
| :---- | :---- |
| All Habits | Rests on today, in the room above the grid |
| Current Focus | Stands beside what's next, above Finish Up |
| Habit details | Looks over the top edge of today's card, at the right |
| Add Habit | Stands under the last card, once the habit is ready to save |
| A toast, after a check-in | Stands on it and cheers ("The Celebration") |

Its face is also beside the app's name on All Habits, and a mood's five marks are its faces. At the accessibility text sizes, words need its room, so it steps aside everywhere but on today.

**A habit's picture** is one emoji, or none, right before the habit's name: on the grid, on Current Focus, in Reorder Habits, on the habit's own page, and in a day's options.
* **On a list, a habit with none keeps its room,** so every name starts on one line. That's the grid, Current Focus, and Reorder Habits. On its own page and in a day's options there's nothing to line up with, so the name starts where the picture would.
* **At the accessibility text sizes the name needs the width.** The picture is above it on Current Focus, on the habit's own page, and in a day's options, and at the start of its first line in Reorder Habits, and no room is kept for one that isn't there, except on Current Focus, whose line also holds the ring. Only the grid keeps it beside the name.
* **It isn't part of the name.** A toast, a question, and VoiceOver say the name alone.
* **Outside the app it goes with the name:** a notification's title is the picture, a space, and the name, and one that lists several habits lists each that way. The check-ins exported as CSV have it too. Built.
* It's chosen in the habit form, where it's suggested from the name ("The Picture in the Name's Field").

### All Habits (the Grid)

**For:** seeing how every habit is going, and checking in today.

**Always shows, at every text size and scroll position**
* The habit's name, on every row, with its picture.
* Today's column, when the screen opens, and which column is today.
* What a tap on today will do, for each habit whose day is still open.
* The date of every column, pinned while the rows scroll: the weekday over the day's number, with "Today" for today. The 1st, and the first day shown, have the month in place of the weekday.
* What each visible day holds, without opening it.
* Add Habit.

**Arrangement:** chosen by the owner from six wireframes on 2026-12-15 (Name Above).
* The grid runs from edge to edge, under a top bar: Settings at the left, the app's name with the panda's face in the middle, and Reorder and Add Habit at the right.
* 32 points of sky are between the top bar and the dates, and the panda rests there on today's column. As the habits scroll, the room folds away: the dates rise over the panda, which stays where it is behind them, and then stay under the top bar. Back at the top of the list, it's there again. The panda goes with today's column when the days scroll sideways.
* Each habit is two lines: its name on a line of its own, above a full-width strip of days.
* The habit's picture and name start at the left edge. A habit never checked in has a small "New" after its name, until its first check-in. Its time windows and progress ("4 of 5") are at the right end of the same line. The line stays in view while the days scroll sideways.
* Days run from the oldest to today, at the right edge. At the default text size 8 show. Today scrolls away with the rest.
* A cell is 44 high, always. The habit's line above it is 44 high up to eight habits, and 34 from nine on, so another habit fits. The ninth habit brings every row closer, and going back to eight opens them again. The name takes a second line when it needs one, and the line grows with it, and with larger text.
* Habits are in the owner's order, with no sections.
* How many are left today (Q17) shows under the title, in the top bar, so it takes no room from the rows and stays while they scroll: "7 left today", then "All done today" at none. With no habits it isn't there. The iPhone limits how large text in the bar gets, and that's accepted here, since the rings show the same at full size.
* With few habits the grid ends at the last one, and the sky shows below it.
* The grid stops at its edges, on all four sides: at the first day, at today, with the room above the dates open, and at the last habit. A pull or a flick past one doesn't move it and nothing springs back, so nothing past the grid ever shows. Habits that all fit on the screen don't move up or down at all.
* A tap on All Habits in the tab bar, while the grid shows, scrolls it back to where it starts: today, and the first habit. With a habit's page or Settings open, the tap closes that and the grid stays where it was. So does coming back from Current Focus.

**Also holds:** the last 30 days, scrolling sideways; progress against the target (Q14); the habit's time windows; Reorder; Settings. Holding a habit's name opens its actions: Make Priority or Remove Priority, Day Off, Edit Habit, and Reminders.

**What a day's cell can be.** The wireframes draw all of these, since they're what makes this the hardest screen:

| State | Notes |
| :---- | :---- |
| Done | Plain, and pass or fail habits |
| Some of the day's share | Today only, for a plain habit aiming above 7 a week: its target over its days, rounded up, so 14 a week is 2 a day. The ring is part filled, and still says "+1". From the full share on, it's done |
| Done more than once | Plain habits aiming above 7 a week only (Q21). A small number beside the mark says how many. On a past day the two are centered together, and today's mark stays in the middle, where its ring was. A day of any type from before Q21 can still hold several, and shows the number too |
| Missed | Pass or fail habits only |
| A grade, A to F | One a day (Q21). One too low to count looks the same (Q23) |
| A mood, one of five | One a day. The panda's face, five ways. One too low to count is the same face in gray (Q23) |
| A number | One a day (Q55). Today's is a filled capsule with the amount in it, and a past day's is the amount alone. Thousands are shortened, "8.4k", so it fits the cell. One that doesn't reach the amount looks the same |
| Day off | Taken by hand, a weekday the habit isn't active on, or a cooldown day after a check-in. All three look the same. Today is one on such a weekday even for a habit never checked in, so the rings agree with "left today" |
| Empty, today | The one to act on: a ring that says what a tap does, for every type of habit, including one never checked in, on a day it's active |
| Empty, a past day | A dot. Not done, and not marked as missed |
| Before the habit's first check-in | Faint stripes on a past day, as one pattern across the row, and "not started" to VoiceOver, never missed (Q18, Q63). Today keeps its ring (Q64), and a past priority's star shows without them. Built |
| A priority, today | Three stars over the ring's shoulder, hollow until the day has its answer and filled once it does. On any of the states above, a day off included. Built |
| A priority, a past day | One faint star beside the mark, done or not (Q50, Q52). Built |
| Pressed, and open | While a finger is on it, and while its options are open, with a border. The open day's date has it too (Q70). Built |

**What today's ring says, and what a tap on it does.** The words are inside the ring, small, and go once the day has its answer.

| Habit | The ring says | A tap | A tap once it's answered |
| :---- | :---- | :---- | :---- |
| Plain, aiming at 7 a week or fewer | A faint check | Checks in | Takes the check-in back |
| Plain, aiming above 7 | "+1" | Checks in | Checks in again |
| Pass or fail | A faint check | Checks in, as a pass | Opens the day's options |
| Grade | "A–F" | Opens the day's options, on its grades | The same |
| Mood | A small face | Opens them, on its moods | The same |
| Number | Its unit, when that's short: "min" for minutes, "hr" for hours, or any unit of 3 characters or fewer. "#" for a longer one, or none | Opens them, on its amounts | The same |

The rest is as now. A tap on a past day opens its options, and so does a hold of 0.6 seconds on any day. A tap on a habit's line opens its page, and a hold on it opens its actions.

One check-in is enough for a habit to leave "7 left today", as now, so a habit with some of its day's share isn't counted there, though its ring still offers more.

**What a row can be:** with a picture, and with none; a one-word name; a name that needs two lines; no time window, one, or three; a target of 1 and of 14 a week; never checked in.

**Other states**
* **No habits:** says "No Habits Yet", with an Add Habit button right there, not a pointer to the toolbar. Nothing explains what the grid will show once there is one. There's no today to rest on, so there's no room for the panda either. Reorder is dimmed until there are two habits.
* **Habits set aside:** one line after the last habit, "2 Set Aside", which opens them. It's as wide as the screen and stays in view as the days scroll sideways, as a habit's line does. With none, it isn't there. Built.
* **Every habit set aside:** "No Habits Right Now", with Add Habit, and "2 Set Aside" under it. Current Focus says the same. Built.
* **Many habits:** 10 fill more than a screen and 25 scroll without losing the dates or the names. At the default text size, when their names fit on one line, 7 whole rows show above the tab bar from nine habits on, and 8 once the room above the grid has folded away. Up to eight habits, 6 do, and then 7. With several long names, one fewer does.
* **Can't read the data:** keeps what it showed and says so.

**Large text:** fewer days show, and the text stays its full size. The arrangement stays the same: about 6 days at the largest standard size, and 3 at the largest accessibility size, where progress and the time windows go on a line under the name. The picture grows with the name, and what the ring says grows with the ring. The room above the grid doesn't grow.

**VoiceOver:** each habit is one heading, so a swipe with the headings rotor goes from habit to habit. It reads the name, "new" for a habit never checked in, today's state, "priority" when it's one, progress, and its times of day, and it has Check In, Make Priority, Day Options, Edit, and Reminders as actions. Check In is Remove Check-In once a done-or-not habit is done today. What the ring says is read as the hint on today: "Checks in", or "Opens the grades". Some of the day's share is read as "checked in, 1 of 2". The days follow as their own stops, a day before the first check-in as "not started". Now every habit is about 32 stops, with today's the last.

### Day Options (Sheet)

**For:** anything about one habit on one day that a tap doesn't do.

**Always shows:** the habit, with its picture, the date, and the actions for its type.

| Type | Actions |
| :---- | :---- |
| Plain | Check In, Day Off |
| Pass or fail | Check In, Missed, Day Off |
| Grade | A, B, C, D, F, each with its line if the habit has any (Q39), and Day Off |
| Mood | Five moods, the same, and Day Off |
| Number | Its quick amounts, Other Amount, and Day Off. With no quick amounts, the field to type one in |

Today's also has Make Priority, or Remove Priority for one that is, for every type. Built.

**Arrangement:** chosen by the owner from three wireframes on 2026-12-15 (Tiles). Built, with a day off's reasons and Remove closing the sheet.
* A sheet only as tall as what it holds, with the screen it came from behind it. The habit's picture is at the top left, beside its name with the date under it, and a close button is at the top right. The sheet has the page's plain color, and no panda.
* Each action is a tile, side by side, with the mark it leaves on the grid above its name. The tiles are 86 high at the default text size.
* A grade or mood habit has its five values in a row, with a word under each mood, and Day Off across the sheet under them. The moods are the panda's five faces, none of them gray here, since gray would look like one that can't be chosen.
* One with a line on what any of them means (Q39) has a row for each value instead, all five, with the line beside its letter or under its mood's word. Built.
* A number habit has its quick amounts as tiles, up to four, with the unit under each, and Other Amount across the sheet under them. Other Amount, or a habit with none, shows one large field with the number pad already up, the unit beside it, and Save, which can't be tapped until there's a number. When the day has an amount, the sheet says the new one replaces it: "Replaces today's 30 pages." Built.
* The day's answer is a filled tile with a ring around it.
* The day's check-ins are last, under This Day, or Today.
* Make Priority is a tile across the sheet, under Day Off. It isn't an answer, so it's never the filled one.
* Every action closes the sheet, Remove included (Q29), and its toast shows on the screen behind. Make Priority and Remove Priority have no toast: the stars show what was done, and the same button takes it back.

**Also holds:** that day's check-ins, each with Remove. For a grade, mood, number, or pass or fail habit, the day's answer is marked among the actions, and another one replaces it (Q21, as now). Day Off can't be tapped when the day has a check-in or is a day off already, and the sheet says which. For a day off it says why: taken by hand, not one of the habit's days, or cooling down until a date. One taken by hand is listed with the day's check-ins, so it can be removed too.

**States:** nothing that day; one check-in; several, for a plain habit or an older day; a day off taken by hand; a scheduled or cooldown day off.

**Large text:** the sheet grows with the text. At the accessibility sizes every tile is a row, with its mark beside its name, and the sheet scrolls. The picture and Close are on the first row, and the name and the date are under them, at the sheet's width, with the weekday and the month shortened.

**VoiceOver:** moods are read as words ("Great", "Good", "Okay", "Bad", "Awful"), not as the emoji's description. A grade or mood with a line is read with it: "B, two hours, with a break".

### Habit Details

One page, without tabs (Q13).

**For:** one habit: where it stands, its recent days, its reminders, and changing or deleting it.

**Always shows on the first screen, without scrolling, at the default text size**
* The habit's picture and name, as the title.
* Today's state, and Check In, the values of a grade or mood habit, or a number habit's quick amounts.
* Progress against the target over the last 7 days.
* Edit.

**Arrangement:** chosen by the owner from five wireframes on 2026-12-15 (Grouped List).
* The system's grouped list, with a card for each part below. Last 7 Days, Why, Recent Days, By Month, Reminders, and Apple Health have a heading above their card.
* The picture and the name are above the first card, on the sky. The name takes a second line when it needs one, so it ends before the sky's sun or moon at the right, and its time windows are under it. One that would take a third is set smaller, by as little as fits it in two, down to three quarters of its size. One too long even for that takes the lines it needs and is never cut short. At the accessibility sizes it keeps its size. Once they scroll away, the top bar shows them, without the time windows.
* The panda looks over the top edge of today's card, at the right. The words beside it, the time windows or a name with none under it, wrap before they reach it. No other card or button on the page has one, though the choice said cards and buttons ("Left Open").
* Recent Days is the grid's strip, with today at the right edge. At the default text size 7 whole days show, the ones the progress counts.
* By Month was chosen from three drawings on 2026-12-20 (Month). The others, six months of small squares and a bar a week, were only to look at. Built.
* All Check-Ins is in a card of its own, and so are Set Aside and Delete Habit together, with a larger space above them.
* Built, as a scrolling page of cards in the grouped list's shape. Check In and a value record at once, with Undo, and Day Options and Change open the grid's day options. The recent days are the grid's cells, with its taps. Last 7 Days says "4 of 5" and "3 the week before", over the chart, or "B or better, 3 the week before" for a habit with a lowest grade. When that doesn't fit beside the count, it goes whole under it. A reminder's row opens its form, which now has Remove Reminder. All Check-Ins opens the history, a screen of its own.

**Holds, in this order**
1. **Today:** today's mark, what today holds, in words, then the buttons its type needs. The mark is the grid's, ring and all, but it isn't a button here: what it offers is in the buttons under it. A priority has its stars on it.
   * Plain: Check In and Day Options. One aiming at 7 a week or fewer is done or not, so once today is done it has Remove Check-In in place of Check In, which takes the check-in back, with Undo. Built.
   * Pass or fail: Check In and Day Options, then only Change once today has its answer (Q24).
   * Grade or mood: the five values in a row, with today's marked, and Day Options under them (Q22). A mood's faces are never gray on these buttons, as in the day's options. With a line on what any of them means, a row for each, as in the day's options (Q39).
   * Number: what today holds ("7.5 hours today"), the quick amounts, each a button that records it, then Other Amount and Day Options. With no quick amounts, Enter Amount is the filled button. Both open the day's options on the field. Built.
2. **Progress:** the last 7 days against the target, over time. The chart keeps its 14 days and its way back and forward. Its name says what it counts ("Last 7 days"), not "7-Day Rolling Sum".
3. **Why:** why the habit matters, in the owner's words, in the size of any other text and on as many lines as they wrote. A tap opens it to change or remove, in a sheet of its own ("Add or Edit a Why"). Without one, the card has Add a Why. It comes after progress, so what's tapped every day and how it's going stay first. Built.
4. **Recent days:** the habit's own days, with the grid's cells and the grid's taps, so a past day is filled in here as it is there.
5. **By Month:** one calendar month of the habit's days, with the grid's marks and the grid's taps, so a day from long ago is fixed here too (Q45). It's there from the first check-in (Q48).
   * The month's name is at the top, with a way back as far as the first check-in's month and forward as far as this one.
   * Every week is whole, so the first and the last can hold days of the months beside it, with their numbers in gray. Days after today have a number and no mark.
   * Each week ends with how many count toward the target, and the target is under the weeks: "The target is 5 a week, B or better." A week before the first check-in, or after today, has no count.
6. **Reminders:** each reminder's time and days. Tap one to change it. Add Reminder. A note, such as what a reminder does, or that they won't arrive, is inside the card, at its foot.
7. **Apple Health:** when the habit checks itself in, "Running, 20 minutes or more", over "Checks in by itself". A tap opens it to change or remove, in a sheet of its own ("Apple Health"). Without a rule, the card has Check In by Itself. Only a plain or a pass or fail habit has this part: a grade, a mood, or an amount is the owner's to give. Built.
8. **All check-ins:** the count, and the way to the full history.
9. **Set Aside:** takes the habit off the grid, Current Focus, and the reminders, and keeps all it recorded. It doesn't ask, since nothing is lost, and its toast has Undo. The page stays. Built.
10. **Delete Habit:** at the end of the page, visible without opening Edit. It asks first.

**States**
* **Never checked in:** progress says there's nothing to show yet, without a chart; Check In, or the values, are still first.
* **Just checked in:** today's mark and its words change at once, and the count under Last 7 Days goes up, with the week's badge on that card's corner ("The Celebration"). Two buttons in a row on today's card keep one height, with their words on one line, so Remove Check-In takes Check In's place without the card growing. When they don't fit side by side, one goes under the other. Built.
* **Each type:** tapping a grade or mood records it at once, with Undo, and tapping another replaces it. A grade or mood counts as one toward the target, unless it's below the habit's lowest that counts (Q20). Progress then names it: "4 of 5, B or better". One below it says that it's saved, and what counts: "Saved. B or better counts toward the target." Built.
* **Only grades or moods too low to count:** the chart shows, at 0, with "None that count in these days." It isn't a habit never checked in.
* **A number habit:** an amount a day counts a day that reaches it, "7 hours or more" or "2 coffees or fewer" (Q56), and one that doesn't says it's saved and what counts, as a grade does. A weekly total adds up its amounts: progress is "60 of 100 pages", the chart's line is the last 7 days' amounts added up (Q58), and By Month's weeks end with their totals. Built.
* **Done today:** says so. A plain habit aiming above 7 a week keeps Check In, since it can be done more than once a day, and one aiming at 7 or fewer offers Remove Check-In. The other types can change the day's answer (Q21).
* **Day off today:** says so and why (taken, not a day for this habit, or cooling down until a date).
* **Set aside:** today's card says "Set Aside", over "Since December 29", with Bring Back in place of the check-in's buttons, and the end of the page has only Delete Habit. The rest is as it was, so an old day can still be fixed. Bring Back puts it where it was in the order, with its reminders as they were, and has Undo. The days it was away look like any other empty days. Built.
* **No reminders:** Add Reminder and one line on what a reminder does.
* **Notifications off for the app:** the reminders stay listed, with a line that they won't arrive and a button to the iPhone's settings.

**Large text:** one column. At the accessibility sizes the picture is above the name, which has the page's width and stays above the sun or moon, and there's no panda and no birds in the sky. The buttons stack, and the five values take two lines. Recent Days shows 5 whole days at the largest standard size, and 2 at the largest accessibility size. By Month has a row a week at the accessibility sizes, the latest first ("This week", "Dec 6 to 12", each over "4 of 5"), and a row opens its days in place. Days of a reminder are words ("Weekdays", "Mon, Wed, Fri") that wrap. Built.

**VoiceOver:** the values are read as in Day Options, with today's as selected. The chart has a one-sentence summary ("5 in the last 7 days, target 5, up from 3 the week before"), which names the lowest that counts, and can be explored by day. In By Month each day reads as a grid cell does, and each count says its week: "Dec 6 to 12, 4 of 5". A why is read as a button under its heading, with what a tap does as its hint. A reminder reads as "7 AM, every day", with Edit and Remove as actions.

### All Check-Ins

**For:** finding one check-in and removing it, or clearing out old ones.

**Always shows:** for each, the day and what was recorded, newest first. The time it was added, and that it was added later, when it was.

**Arrangement:** chosen by the owner from three wireframes on 2026-12-17 (By Month).
* The grouped list chosen for details, with one card a month, headed by the month and its count: "December 2026", then "17 check-ins", on one line that ends before the sky's sun or moon. At the accessibility sizes the count is under the month.
* It has the sky, a habit's page's without the birds, since its title is where they'd fly. The first month's card stands on the horizon.
* Two lines a check-in: the day, then the mark with its word beside it, so nothing has to be decoded. A mood's mark is the panda's face, gray when it's too low to count, as on the grid. The second line holds the time it was added and, when it was, "Added 2 days later".
* Delete Check-Ins is in the top bar, in reach however long the list.

**Holds:** a swipe shows Remove, which removes one at once, with Undo. Delete Check-Ins opens one sheet, in place of today's menu and then a date sheet: all of them, or all through a date, with the chosen day always included. It says how many will stay, its button has the number ("Delete 284 Check-Ins"), and it asks once more with the number in the question (Q30). The system's calendar there keeps its text small at every size, so the chosen date is repeated under it.

**States:** none yet; hundreds, with no wait to scroll; several in one day, each on its own row; days off among them.

**Built**, as a grouped list of months, with the habit's name and count under the title ("Meditate, 284"). Each check-in has the grid's mark at its start, above its words at the accessibility sizes, then its day ("Yesterday", "Sat, Dec 12") and "Done, 7:05 AM" or "Done, added 2 days later at 9:12 PM". VoiceOver reads a check-in as one line, with Remove as an action, and a month's heading with its count. Delete Check-Ins starts on Through a Date at the first check-in's day, which deletes the least, and its question names what stays ("The 21 after November 14 stay. It can't be undone."). With none, it says "No Check-Ins Yet", over "Each check-in shows here, newest first.", and Delete is dimmed.

### Add or Edit Habit (Sheet)

**For:** naming a habit and saying how often.

**Always shows:** Cancel, Save, and the field being typed in, above the keyboard. When Save can't be tapped, what's missing.

**Arrangement:** chosen by the owner from three wireframes on 2026-12-15 (One Row Each).
* A grouped form in cards, as habit details is, in a full-height sheet. Each field is one row that says what's chosen now, so the whole habit is on one screen at the default text size.
* Built. Typing a target replaces its number, and a target brought down to 7 by the type comes back if the type is changed back.
* Cancel and Save are the system's buttons in the top bar. What's missing is under the title: "Needs a name".
* Name and Target have a card each, with a heading. Tracking, What Counts, and What Grades Mean share a card, and so do Days, Time of Day, and Cooldown.
* Target has a stepper, whose halves are each at least 50 × 44. Tapping its number opens the number pad, for a target far from the one shown.
* Tracking, What Counts, and Cooldown open a menu. What Grades Mean, Days, and Time of Day open in place, under their row.

| Field | Now | Rule |
| :---- | :---- | :---- |
| **Name** | Habit Activity / Behavior | Required. Has the keyboard when adding. A long one wraps, and its row grows. Its picture is at the start of its field, and is never required |
| **Target** | Habit Target Frequency | 1 to 99 times a week for a plain habit, and 1 to 7 for the other types, which hold one answer a day (Q21). Starts at 1. A number habit's is A Weekly Total or An Amount a Day, chosen with two chips, then the amount: "100 pages a week", or "7 hours" with "or more" or "or fewer" (Q56) beside it and the times a week under it. A weekly total needs more than 0 |
| **Tracking** | Tracking Type | Plain, pass or fail, grade, mood, or number |
| **Unit** | None | Number habits only (Q53). Optional, up to 20 characters, such as pages |
| **Quick Amounts** | None | Number habits only. Up to four amounts, each a tile in the day's options, so one tap records it. Opens in place. Its row lists them, or says "None" |
| **What Counts** | None | Grade and mood habits only (Q20, Q25). Any grade, D or better, C or better, B or better, or only A, and the same for moods. Starts at any |
| **What Grades Mean** | None | Grade and mood habits only (Q39), as What Moods Mean for a mood. A line for each value, all optional. A long one wraps. Its row says how many there are. Return goes to the next line |
| **Days** | Days Active | At least one. Starts with every day |
| **Time of Day** | Applicable Time Windows | Any of the time windows. None chosen means all day |
| **Cooldown** | Check In Cooldown | Off, or 1 to 6 days off after a check-in |

Name and Target are enough to save. The rest have defaults and come after.

**The picture in the name's field.** The picture has a place at the start of the field, before the name: a dashed outline with small arrows while there's none, and the picture once there is one. The outline is as wide as a picture, so the name doesn't move when one comes. The line under the field says what's going on. It keeps the room of the tallest it can be, so nothing below it moves as it changes. Only the choices move what's below.

| When | The place | The line under the field |
| :---- | :---- | :---- |
| A new habit's form opens, or the name is emptied | Dashed | "A picture is suggested from the name." |
| A picture is suggested | The picture | "Suggested from the name. Tap it to change." |
| Nothing matches the name | Dashed | "No picture matches this name. Tap to choose one." |
| The choices are open | As it was | The choices, in the line's place |
| A saved habit has one, untouched | The picture | "Tap the picture to change it." |
| One was chosen by hand | The picture | "Tap the picture to change it.", with Suggest Again |
| None was chosen by hand, or a saved habit has none | Dashed | "No picture. Tap to choose one.", with Suggest Again |

*Suggesting* is on when a new habit's form opens, and off when a saved habit's does. While it's on:
* **It looks the name up at the end of each word,** which is when a space is typed after it, and when the field is left: Return, another field, the keyboard put away, or Save. Never with each letter. Text that comes with a space in it, pasted or chosen above the keyboard, is looked up at once. Return ends the typing even when it comes in one change with the letters before it, and lines pasted in go on one line.
* **The app's own list of words answers first, at once.** It's in English. When it finds nothing, or two or more fit as well as each other, the iPhone's own language model is asked for one emoji, which takes about half a second and sends the name nowhere. The simulator never asks it.
* **The model may give no answer:** it's off, refuses, fails, or says something that isn't one emoji. An answer that is a weapon, a drink, smoking, gambling, death, or a rude emoji counts as no answer, since for a habit it's likelier a bad guess than a good one. A name about giving something up (not drinking, not gambling) gets no picture, and the model isn't asked. When words tied, the first of the tied is taken. When the list found nothing, it's a name that nothing matches.
* **Nothing shows that it's being looked up.** The place and the line stay as they were until there's an answer. Only the answer for the newest name is used, and none is once a picture was chosen by hand. One that comes while the choices are open goes into the place, and if it isn't among them it takes the last one's spot, so none of the others moves.
* **The picture pops into its place.** With Reduce Motion it's just there. The keyboard stays up, and so does the typing.
* **It follows the name.** "Water" gets a drop, and "Water the plants" a plant. When the name comes to match nothing, its picture goes, and when the name is emptied, so is the place.
* **Save never waits for it.** The habit gets the picture the list of words finds for the name as it stands. When the list can't decide, it gets the one in the place, or none if that's empty.

*Choosing by hand* starts with a tap on the place, which is a button, and at least 44 × 44 to touch.
* A row opens under the field, in the line's place, and what's below moves down. It has four pictures, then None, then a button for any emoji. The keyboard stays up if it was.
* The four are the ones the list of words has for this name, the likeliest first, then ones like them, and then general ones, so there are always four. The one in the place is marked. When it isn't among them, it takes the first spot.
* A tap on one puts it in the place and closes the row. So does a tap on the marked one, which keeps it. None is the marked one after it was chosen. A second tap on the place, or typing in the name, closes the row and chooses nothing.
* The button for any emoji opens the iPhone's emoji keyboard. With that keyboard turned off in the iPhone's Settings, the button isn't there, and None takes its room. An emoji tapped there takes the place, the row closes, and the name has its keyboard again. Anything else typed there is ignored.
* None empties the place, and it stays empty: it's a choice like any other.
* An emoji typed at the start of the name moves into the place at once, out of the name with any space after it, and counts as chosen by hand. It does so typed alone, too, before there's a name, and the form still says "Needs a name". It takes the place of one already there. Only the first one moves: a second right after it stays, and so does one further along. A saved name that's nothing but emoji keeps it until words are typed after it.
* Any of these turns suggesting off, so what's typed next changes nothing.

*Suggest Again* says "Suggest One" until a picture has been suggested since the form opened, since there's no "again" before that. It is after the line, or under it when the two don't fit side by side, and at least 44 × 44 to touch. It empties the place first, then looks up the name as it stands, and suggesting is on again, so the picture follows the name. The place is dashed until there's an answer, which the list of words gives at once. The line goes back to what the table says.

*Editing a saved habit,* a new name leaves its picture alone, or its having none, until Suggest One is tapped or another is chosen. An emoji typed at the start of the name is a choice.

The picture is part of the form like any field: changing it is a change that Cancel asks about, and a failed save keeps it.

**Ready to save:** when a new habit can be saved and the keyboard is down, the panda stands under the last card, beside "Ready when you are" and "Save it, and it starts today." When today isn't one of its days, it names the day: "Save it, and it starts Monday." It isn't there while editing.

**States:** adding; editing; nothing changed (a swipe closes it); something changed (a swipe or Cancel asks "Discard Changes?"); can't save (the form stays, with everything typed).

**Notes under Target, in plain words**
* The type was changed and the target came down to 7: "Was 14. A grade habit takes one answer a day, so 7 is the most."
* The days can't reach the target (Q26): "It has 2 days a week, so 5 can't be reached."

**Large text:** scrolls, and no label is longer than two lines. At the accessibility sizes each value goes on a line under its label, and the stepper under the target. The picture grows with the name and stays at the start of its first line, None and the button for any emoji go on a line under the four pictures, Suggest Again goes under its line, and the panda and its words aren't there.

**VoiceOver:** the place is a button, "Choose a picture" while it's empty and "Change the picture" once it has one, with the picture as its value. It opens the choices, each a button, with the marked one as selected. A suggestion isn't announced while the name is typed. It's heard on the place.

### Add or Edit Reminder (Sheet)

**For:** choosing a time and days.

**Always shows:** the time, the days, Cancel, and Save.

**Arrangement:** chosen by the owner from three wireframes on 2026-12-15 (Short Sheet).
* A sheet only as tall as what it holds, with the habit's details behind it.
* The time wheel is open, with the time repeated in its heading. The days are under it: Every Day, Weekdays, and Weekends, then the seven days. The heading says the choice in words.
* Remove Reminder is last.
* Built. A new reminder's time starts at the time it is now, to the 5 minutes before.

**Holds:** Time, in steps of 5 minutes. Days, which start as the habit's own days, so a new reminder can be saved at once. Remove Reminder, when editing.

**States:** as the habit form's.

**Large text:** the sheet grows with the text, and at the accessibility sizes it's full height and scrolls, with a row for each day. The system's wheel keeps its text small, which the time in the heading makes up for.

### Add or Edit a Why (Sheet)

**For:** writing down why a habit matters, and choosing whether its reminders say it.

**Always shows:** the words, the switch, who can see them, Cancel, and Save.

**Arrangement:** the reminder form's short sheet, with the habit's page behind it. Built.
* The words come first, in a field three lines high that grows as they do. Return goes to the next line. Adding one opens with the keyboard up.
* Show in Reminders is a switch under them, off until it's turned on, since a why can be private. The line under it says who can see the why now:

| Show in Reminders | The iPhone's Show Previews | The line |
| :---- | :---- | :---- |
| Off | Any | "Only the habit's page shows it." |
| On | When Unlocked | "The habit's reminders say it, but not while your iPhone is locked." |
| On | Always | "Your iPhone shows what notifications say while it's locked, so the habit's reminders leave this out.", with Change in Settings |
| On | Never | "Your iPhone never shows what notifications say, so it won't show in the habit's reminders." |

* Remove Why is last. It closes the sheet and says so in a toast on the page, with Undo. One written after that starts with the switch off.
* The habit form has no row for it: naming a habit and saying how often asks for nothing more.

**States:** adding; editing; empty (Save can't be tapped, and "Needs a few words" is under the title); nothing changed (a swipe closes it); something changed (a swipe or Cancel asks "Discard Changes?"); can't save (the form stays, with everything typed).

**Large text:** scrolls. The switch stays beside its label, which wraps.

### Apple Health (Sheet)

**For:** having a habit check itself in, on a day with a workout or enough steps.

**Always shows:** what it takes, when it starts, Cancel, and Save.

**Arrangement:** the reminder form's short sheet, with the habit's page behind it. Built.
* A Workout and Steps are two chips. A workout has its kind, or any, and at least how many minutes, or any length. Steps have at least how many. It opens on any workout, which can be saved as it is.
* The line under them says when: "Checks in once a day, from today on. A day you've already answered stays as it is." On one that's set, it adds where to look if it never checks in, since the iPhone doesn't tell the app that it may not read something.
* Stop Checking In by Itself is last, once there's a rule. It closes the sheet and says so in a toast on the page, with Undo. What it recorded stays.

**States:** adding; editing; nothing changed (a swipe closes it); something changed (a swipe or Cancel asks "Discard Changes?"); can't save (the form stays, with everything chosen).

**Large text:** scrolls.

### Set Aside

**For:** finding a habit that was set aside, to look at or to bring back.

**Always shows:** each one's picture and name, over "Since December 29", in a card, with one line under it: they keep what was recorded, and have no reminders until they're brought back. A tap opens the habit's page, which has Bring Back. With none left, it says "Nothing is set aside." Built.

### Reorder Habits (Sheet)

**For:** changing the order on the grid and Current Focus.

**Always shows:** every habit's picture and name, with its handle. Cancel and Save. A habit with no picture keeps its room, as on the grid.

**Arrangement:** as drawn on 2026-12-15, and good as drawn (owner, 2026-12-17): the system's list with handles, in a sheet. A habit's times of day are at the right of its name, where the grid has them, and under it at the accessibility sizes, where the picture is at the start of the name's first line. A swipe down closes it, and a change asks first. Its button on the grid is dimmed until there are two habits.

**VoiceOver:** each row is one stop: the name and its times of day. Move Up and Move Down are its actions, and each says the habit's new place ("2 of 10").

Built.

### Current Focus

**For:** what's left to do in this part of the day.

**Always shows:** which time window this is, and for which day; the habits left in it; a way to check each one in; Finish Up.

**Arrangement:** chosen by the owner from three wireframes on 2026-12-15 (Rings), with its top chosen on 2026-12-23 (Three Stops).
* The day's three stops are at the top of the page, on the sky, in place of a title in the top bar. They stay there while the habits scroll under them. A page that fits on the screen doesn't move at all.
* The habits are in one card, as on details. Each row has the picture and the name, with progress under it, and the grid's ring at the right edge, larger. The ring says what a tap does, as on the grid, and a tap does it. A habit never checked in has the grid's small "New" after its name.
* A priority has its stars around its ring (Q51), in the owner's order with the rest. Wrapping up yesterday, yesterday's has the one faint star. Built.
* What's next is under that, with the panda beside it.
* The count on the tab is how many habits are left in the time of day the walk is at, yesterday's while that's being wrapped up. It's right before the screen is opened, and after a check-in anywhere.
* Finish Up names the time of day ("Finish Up Morning") and stays above the tab bar while the rest scrolls under it. What scrolls goes behind the button and doesn't show again below it. It's filled once nothing is left. It's there to leave a time of day with habits still open: one whose last habit is answered here finishes itself.
* On the day's last time of day the button says what it does, "End the Day" (the owner, 2026-12-26).
* Built. A habit's name opens its details on this tab, so Back comes back, and a hold on its row opens the grid's day options (the same sheet). Wrapping up yesterday, the title is "Yesterday", with "3 left" under it, and Finish Up says "Finish Up Yesterday".

**The stops** are the times of day that today has, in their order, with a line from each to the next.

| Stop | What it shows |
| :---- | :---- |
| Finished | Its sign, with a small check on it, and its name. The line after it is solid |
| The one you're in | Its sign, larger and filled, over its name as the page's title, and "Now, 5 left", or "Now, none left" |
| Still to come | Its sign, in an outline, and its name. The line before it is dotted |

* **"Now" is where the walk is,** the one after the last finished, not where the clock is. The last habit's answer moves it on, or Finish Up does, and Undo, or a tap on a finished stop, moves it back. Finishing the morning at 9 AM makes it the afternoon's.
* **Each keeps its place.** With three, the first is at the left, the second in the middle, and the third at the right, whichever one you're in. Two are at the left and the right, and one is in the middle. With more than three, three show: the one you're in and the ones beside it.
* **A finished one is a button** (the owner, 2026-12-26). A tap makes its time of day now again, at any time later that day, over what's left in it, and says so: "Back to Morning", over "2 left" or "None left", with Undo. It can be touched across the room its name has, and from its sign to the foot of its name. The one you're in and those ahead aren't buttons: only finishing moves the day on. With more than three times of day, only those that show can be tapped, and going back brings the one before into view.
* **The sign is drawn** for a time of day whose emoji is the one Morning, Afternoon, or Evening came with. One with any other emoji shows that emoji, and its name is always the owner's.
* **They stay put.** The habits scroll under them, cut off at the tree line, as the grid's are at the dates. At the accessibility sizes they'd leave the habits too little of the screen, so there they scroll with the page. Once the name of the one you're in has gone under the top bar, the bar shows it and the count in its place: "Afternoon", over "5 left". So one of the two can always be read.
* **Wrapping up yesterday there are no stops,** since today hasn't started: only the title, "Yesterday", and "3 left".
* **Once every time of day is finished,** every stop has its check, and none is larger. The top bar then says "Today".
* With no habits there are none, and none on a day that has no times of day.

**What's next** says where Finish Up goes, above it: "Evening is next:", over the habits that are due then and aren't already in the list above, in the owner's order.
* Two are named, "Read before bed and Journal". With more, the rest are a number: "Read before bed, Journal, and 2 more". Words that need another line grow upward, so they stay clear of the trees on the hills.
* With none, it's "Evening is next." On the day's last there are no words, since the button says what it does, and the panda is there alone. Wrapping up yesterday, it's today's first time of day.
* It's at the bottom of the page, just above Finish Up, when the list is short. When it's long, it comes after the list and scrolls with it.
* The panda beside it steps aside while a toast shows, since the toast is over its place. It fades out and its room is kept, so nothing moves.
* Once every time of day is finished, or with no habits at all, neither the words nor the panda is there.

#### A Time of Day That's Cleared

When the last open habit gets its answer here, a check-in, a miss, or a day off, its time of day finishes itself: the stop gets its check, and the next one is now, with nothing to tap (the owner, 2026-12-26). The day's last ends the day, as End the Day does. Built.

* **The message says so,** in place of the check-in's own: "Afternoon Cleared", a mark for each of that time of day's habits, and how many met their target, "2 of 3 targets met", with Undo.
* **The marks** are today's, drawn as the rows draw them, in the owner's order: every habit due in that time of day, those answered earlier or on another screen among them, and those with no time of day, which are due in each. So there can be more marks than there were habits in the list.
* **A target is met** when the row's own progress reaches it: 5 of 5 in the last 7 days, not today's answer alone.
* **Undo takes back that last answer,** which opens the time of day again with the habit in it.
* **The habit still stays its second,** with its mark, before the list changes. Finish Up, tapped in that second, only moves on at once.
* **It's celebrated as its last check-in is,** when that one counts. When the save or the read after it fails, nothing is finished, and the message is the error's.
* **An answer given elsewhere doesn't finish it,** on the grid, on a habit's page, or in a notification, where nobody would see it said. Current Focus then says that nothing is left, over Finish Up.
* **A time of day with nothing left isn't passed over.** When the next one has no open habit, it says so, over Finish Up.
* **Gone back to,** it says that nothing is left too, and it isn't finished again by itself until a habit in it is answered again.
* **Yesterday isn't cleared:** its last answer goes on to today, as before, and its message is the check-in's.

**Also holds:** progress against the target on each row (Q14), without the habit's times of day (Q27). Tapping a habit's name opens its details.

**States**

| State | What it says |
| :---- | :---- |
| Habits left | The stops, the habits, in the owner's order, and what's next |
| Nothing left in this window | "Nothing Left This Morning", in the list's place, with "Now, none left" in the stops. Where Finish Up goes is under it, in what's next's own place: "Afternoon is next:". It's there when its last habit was answered on another screen, when none is due, and after going back to one that was cleared |
| Wrapping up yesterday | That these are yesterday's. A check-in here goes to yesterday, and its toast says so |
| Every window finished | That the day is finished, and either that everything is done or how many habits are left, with a button to All Habits (Q28): "2 Habits Are Left Today", over "Every time of day is finished. What's left is on All Habits.", or "All Done Today" |
| No habits at all | The same as the empty grid: "No Habits Yet", with Add Habit, and nothing explaining what will show here |
| Can't read the data | Keeps what it showed and says so |

**Each type:** plain and pass or fail habits check in with one tap, and a pass or fail habit's tap is a pass. Grade and mood habits open their values, and a number habit its quick amounts or its field. Missed and Day Off are in the day's options, reached by holding the row or from details. A habit with only some of its day's share leaves the list too, as now: the rest of it is on the grid.

**Large text:** at the standard sizes the ring stays beside the name, which wraps. At the accessibility sizes it's at the end of the picture's line, and the name has the row's width under it. There the stops' signs stay in one row, and only the one you're in has its name: it and the count go under the signs, across the page. Wrapping up yesterday, "Yesterday" and its count are there too, since the top bar's text stops growing. Each habit's picture is above its name, and its New under it. A finished stop is a button there too, as large as its sign. What's next has the page's width, without the panda, and the button says only "Finish Up", or "End the Day". The marks in a cleared message grow no further than the first of the accessibility sizes, so a row of them fits.

**VoiceOver:** the stops are one heading: "Afternoon, now, 5 left. Morning is finished. Evening is next." After it, each finished one is a button: "Morning, Finished", with "Goes back to this time of day" as its hint. The cleared message is read without its marks: "Afternoon Cleared, 2 of 3 targets met". Each row is one stop: name, "New" for a habit never checked in, progress, "not checked in", or "checked in, 1 of 2" with some of the day's share, and "priority" when it's one. What the ring says is its hint, as on the grid. Check In is its main action, with Day Options and Details as the others.

### Settings

**For:** backups, and the links.

**Arrangement:** About's order, kept by the owner on 2026-12-17 over the wireframe that put Backup first. Website, Privacy Policy, and Contact Us, each with an arrow for leaving the app; then Backup, fourth; then Admin, in debug builds; and the version, centered at the end.
* Backup's row ends with the date of the last copy, or "None yet" (Q31), with the year once it isn't this one. The copy a restore keeps, `Before restore.json`, doesn't count, since nobody asked for it.
* Built.
* Contact Us opens the website's home page, https://habitpanda.app, as now (Q32). A contact page there can take its place once the site has one.

**Backup** stays as it was built on 2026-12-15, apart from its words (good as drawn, owner, 2026-12-17). Back Up Now, Restore from a File, and Export Check-Ins as CSV are in title case. A copy's swipe button says Delete, since it deletes a file, and still offers Undo. The note under Back Up Now is shorter: where the copies are, and that deleting the app deletes them, without "so share one somewhere else now and then". Built.

### When the App Can't Open Its Data

As now: it says nothing was changed and offers Try Again.

---

## Flows

Taps are counted from the tab's first screen. Typing, scrolling, and setting a time aren't counted. A hold counts as one.

### Tap Budgets

| # | Task | From | Now | Budget |
| :---- | :---- | :---- | :---- | :---- |
| 1 | Check in today, plain habit | Grid | 1 | **1** |
| | | Current Focus | 2 | **1** |
| | | Grid, through details | 3 | **2** |
| 1 | Check in today, pass or fail habit | Grid | 1 | **1** |
| | | Current Focus | 3 | **1** |
| 2 | Check in today, grade or mood | Grid | 2 | **2** |
| | | Current Focus | 3 | **2** |
| | | Grid, through details | 4 | **2** |
| 2 | Check in today, a number's quick amount | Grid, or Current Focus | None | **2** |
| | | Grid, through details | None | **2** |
| 2 | Check in today, another number | Grid, or Current Focus | None | **3**, with Other Amount and Save, or **2** for a habit with no quick amounts |
| 3 | Fill in yesterday | Grid | 2 | **2** |
| | | Grid, through details | 3 | **3** |
| 4 | Take today off | Grid, with a hold | 2 | **2** |
| | | Grid, without a hold | 3 | **3** |
| | | Current Focus | 2 | **2** with a hold, **3** without |
| 4 | Record a miss today | Grid, with a hold | 2 | **2** |
| | | Grid, without a hold | 4 | **3** |
| | | Current Focus | 3 | **2** with a hold, **3** without |
| 5 | Undo what was just done | Anywhere | 1, but not after a check-in from Current Focus or details | **1** |
| 5 | Take back today's check-in, a habit aiming at 7 a week or fewer | Grid | 2, with a hold and Remove | **1** |
| 6 | See progress against the target | Grid | 1 | **0** |
| | Finish a window of 4 plain habits | Current Focus | 9 | **4** |
| | Go back to a finished one | Current Focus | 1 for each | **1** |
| 7 | Add a habit with a name only | Grid | 2 | **2** |
| 8 | Add a reminder for the habit's own days | Grid | 5 | **3** |
| 8 | Change a reminder's time | Grid | 4 | **3** |
| | Edit a habit | Grid | 2 | **2** |
| 9 | Make a habit today's priority | Grid, or Current Focus, with a hold | None | **2** |
| | | Grid, without a hold | None | **3** |
| 10 | Delete a habit | Grid | 3 | **3** |
| 14 | Set a habit aside | Grid | None | **2** |
| 14 | Bring one back | Grid | None | **3** |
| 15 | Have a habit check itself in after any workout | Grid | None | **3**, and the iPhone's own question the first time |
| | Back up | Grid | 3 | **3** |
| 13 | Give a new habit the picture suggested | Add Habit | None | **0** |
| 13 | Give it one of the few offered, or none | Add Habit | None | **2** |
| 13 | Give it any other emoji | Add Habit | None | **3**, with the emoji |
| 13 | Change a saved habit's picture | Grid, with a hold | None | **5**, with Edit Habit and Save |

### 1. Check In Today

1. Tap today's cell on the grid, or Check In on Current Focus or details.
2. The check-in is saved and shows at once. A toast names the habit and the day, with Undo. One that counts is celebrated, with sparks, the week's badge, and the panda cheering on the toast ("The Celebration").
3. On Current Focus the row shows its mark for about a second, then leaves the list. Until it does, another tap on it does nothing, so a quick second tap can't check in the habit that takes its place. Undo brings it back to its place. Built: its name fades while it waits, and the week's badge beside its progress doesn't. When it was the last of yesterday's habits, all of yesterday waits with it before Current Focus moves on to today; when it was the last of a window today, the window finishes itself, and its message says so ("A Time of Day That's Cleared"). With VoiceOver, the focus goes to the habit that takes its place.

Tapping a plain habit again takes its check-in back, with Undo, when it aims at 7 a week or fewer, since a day is done or not. One aiming higher adds another check-in, since it can be done more than once a day. Built. Tapping a pass or fail habit that already has today's answer opens the day's options, to change it (Q21, as now).

### 2. Check In with a Grade or Mood

1. On the grid and Current Focus, the same tap opens the day's options, with the values first.
2. Tap a value. The sheet closes, and the toast says what was recorded. One that counts is celebrated once the sheet is out of the way ("The Celebration").

On details the values are on the page, so it's one tap there (Q22).

A number habit works the same way: the tap opens its quick amounts, and one tap on one records it. Other Amount opens the field, with the number pad up, and Save records what was typed. A second number on the same day replaces the first (Q55), and the toast names it: "Read, today: 30 pages". On details the quick amounts are on the page.

### 3. Fill In a Past Day

1. Tap the day, on the grid or among the recent days on details.
2. Its options open. Tap Check In, or a value.

A past day always takes the second tap, so scrolling through history can't change it.

### 4. A Miss, or a Day Off

1. Hold today's cell, or a row on Current Focus. Without a hold: tap the habit's name, then Day Options.
2. Tap Missed or Day Off. The toast has Undo.

A later check-in the same day ends a day off, and Undo of that check-in brings the day off back (as now).

### 5. Fix a Mistake

* **Just now:** Undo in the toast.
* **Later:** open the day's options and tap Remove, which closes them, or swipe it on All Check-Ins. Both offer Undo.

### 6. See How a Habit Is Going

1. The grid already says how it stands: the days and the progress.
2. Tap the name for the trend, the recent days, a month at a time, and the history.

### 7. Add the First Habit

1. The first launch opens the empty grid. Nothing is asked: no permission, no tour. Built.
2. Add Habit, type a name, Save. Its picture comes from the name, with nothing to tap.
3. The habit is on the grid with today's cell ready to tap, and what a tap does inside it. The panda is there, resting on today.

### 8. Set a Reminder

1. On details, Add Reminder. The habit's days are already chosen.
2. Set the time and Save.
3. The first time, the iPhone asks for permission to send notifications, after the reminder is saved and with its reason on the screen behind it.
4. If the answer is no, the reminder is kept, and the Reminders section says notifications are off, with a button to the iPhone's settings.

Restoring a backup that has reminders onto a phone that was never asked also asks, after the restore. Built, all of it.

**When a reminder arrives:** it names the habit, after its picture, with "Time to check in. Your target is 5 times a week, B or better." under it. Built.

* **The habit's why is there instead** only when its switch is on, and only on an iPhone that hides what notifications say while it's locked. On one that shows them, the reminder says the target, whatever the switch says. A change to the why, the switch, or that setting is in the reminders already waiting, the last once the app has been opened, and takes away any already sent that say what they no longer may. Built.

* **A tap** opens the habit's details, with Check In or the values on the first screen, so a check-in is two taps from the lock screen, for every type.
* **A hold** shows its buttons, which answer without opening the app: Check In for a plain habit, and Check In and Missed for a pass or fail one. A grade or mood has none, since its values are on the screen a tap opens. A number habit has Enter Amount, a field to type the amount in, with Save (Q57). "7.5 hours" is read as 7.5, and something that isn't a number comes back as a notification saying so. Day Off is in the app only.
* **An answer goes to the reminder's own day,** so last night's, answered this morning, is yesterday's. It does nothing once that day is done.
* **There's no Undo,** since no screen of the app is there to show it. The day's options remove it, as any check-in.
* **One that can't be saved** comes back as a notification that says so.
* **A reminder leaves Notification Center** once its day is done, wherever it was done, once its habit or the reminder is deleted, and two days after it was sent. What was just done in the app takes it away as the app is left, so Undo leaves it there.

### 9. Make a Habit Today's Priority

1. Hold the habit's name, or open today's options: a hold on today's cell, a hold on its row on Current Focus, or Day Options on details.
2. Tap Make Priority. Three hollow stars spring in on today's cell. There's no limit (Q41), and Remove Priority is in the same places.
3. Once the day has its answer, by a check-in or a day off taken by hand, the stars are filled. A check-in also throws stars out of its mark, in place of the sparks other check-ins have. A miss and a day off don't.
4. At midnight the day is a past day like any other, with its one faint star, and the new day starts with no priorities.

A weekday the habit skips can be a priority too. Its stars stay hollow until something is recorded, since it was asked for.

**At 8 PM,** one notification goes out if a priority still has nothing recorded:

* **For one,** it's the habit's picture and name over "Today's priority is still open.", or "One of today's priorities is still open." when the others are done. It has a reminder's buttons, and a tap opens the habit.
* **For several,** it's still one: "2 Priorities Are Still Open", over their pictures and names. It has no buttons, and a tap opens All Habits.
* **It leaves Notification Center** as a reminder does, and at midnight.
* **Setting a priority never asks for permission.** The iPhone asks after the first reminder is saved, as before, so without it this one doesn't arrive.

Built.

### 10. Delete a Habit

1. On details, scroll to the end and tap Delete Habit.
2. The alert names the habit and says what goes with it ("284 check-ins and 2 reminders"). Its buttons are Cancel and Delete Habit. Built.
3. The grid shows, without it.

### 11. Walk Through the Day

1. Current Focus opens on the window after the last one finished, or on yesterday if habits were left open there. Yesterday is over once today has a check-in or a day off, from anywhere: someone who has started today isn't asked about yesterday. Built.
2. Check in each habit. The last one's answer finishes the window: its stop gets a check, the next one is now, and the message says that it's cleared, with Undo. Built.
3. Finish Up leaves a window with habits still open. It never asks, and its toast offers Undo. On the day's last window it's End the Day.
4. A tap on a finished stop goes back to it at any time later that day, and its message says where you are now, "Back to Morning", with Undo.

### 12. Change a Form and Back Out

A swipe down or Cancel closes a form that wasn't changed. One that was asks "Discard Changes?", with Discard Changes and Keep Editing. Built on the habit form, the reminder form, and Reorder Habits.

### 13. Choose a Habit's Picture

1. Type the name in Add Habit. The picture comes at the end of a word that matches one, and follows the name as it grows. Nothing has to be tapped.
2. For another, tap the picture, or its dashed place, and tap one of the few, or None. For any other, tap the last button there, and the emoji.
3. To hand it back to the name, tap Suggest Again, or Suggest One.

For a habit already there, open Edit Habit and start at 2.

### 14. Set a Habit Aside, and Bring It Back

1. On details, scroll to the end and tap Set Aside. The toast has Undo.
2. The grid shows, without it, with a line at its end that says how many are set aside. It's off Current Focus and its tab's count, it has no reminders, it's no longer one of today's priorities that the 8 PM notification waits for, and Apple Health leaves it alone.
3. To bring it back, tap that line, then the habit, then Bring Back.

Built.

### 15. Have a Habit Check Itself In

1. On details, tap Check In by Itself, under Apple Health.
2. Choose a workout or steps, and Save. The first time, the iPhone asks to read Apple Health, with the habit's page behind it. It asks again only for a kind it was never asked about. The app only reads, and nothing leaves the iPhone.
3. From that day on, a day that meets it is checked in, once, when the app opens. A day since the last time counts on its own day, up to a week back. Apple Health never wakes the app. The background refresh that keeps the reminders going, about once a day, reads it too.
4. The next time the app is open, a toast says so, with Undo: "Checked In", over "Run, today, from Apple Health".

* **What the owner answered stays,** a miss and a day off included.
* **One taken back stays away,** by Undo, a tap, or Remove.
* **It says where it came from** in the day's options and in All Check-Ins: "Done, from Apple Health".
* **There's no celebration,** since nobody is there for it.
* **A day it filled needs no reminder,** so that day's goes, as after any check-in. Until the app has been opened, one can still come for a day that's done.

Restoring a backup that has rules onto a phone that was never asked also asks, after the restore. Built, all of it.

---

## Rules for Every Screen

They hold for any theme. Sizes are in points on the owner's screen, 402 × 874.

### Touch

1. **Every control can be touched over at least 44 × 44,** however small it's drawn. Now the reminder rows' Edit and Remove are as small as their text.
2. **Separate controls are at least 8 apart.** The grid is the exception to these two rules. Its cells touch, at 50 × 44 now, and Undo covers a near miss. From nine habits on, a habit's line is 34 high, as wide as the screen, and a near miss there is one tap to undo or to go back.
3. **A delete is never next to something tapped daily.**
4. **A hold has a visible way to do the same thing.** A hold on a cell takes 0.6 seconds, longer than the two-finger feedback hold.
5. **Every control shows when it's pressed.**

### Toasts, Undo, and Confirmations

1. **Every check-in, day off, miss, and swipe or tap that deletes** says what it did and offers Undo, from any screen. So do Finish Up, and a tap on a finished stop.
2. **What asks first, and has no Undo:** deleting a habit, deleting several check-ins, and restoring a backup. The question says what will be lost, with numbers, and the button names the action.
3. **A toast shows just above the tab bar,** for 4.5 seconds, or until it's tapped. It's as wide as a card, 16 from each side, and centered, on every screen. It's 30 above the tab bar. On Current Focus it's 8 above Finish Up, which stays in reach, and stays there as the day's last answer takes the button away. In a form's sheet it's 16 above the foot, or above the keyboard while that's up. On All Habits it covers part of today's column while it shows, so a habit under it takes a scroll, or a tap that closes it, first (chosen by the owner on 2026-12-23, for one place everywhere). With VoiceOver on, one with Undo stays until it's closed. Built.
4. **A toast is a card** (chosen by the owner from two wireframes on 2026-12-17, Card): the mark that was recorded, as the grid draws it; what happened, in bold; the habit and the day under it; and Undo. It takes the color of what it shows, a check-in's for a check-in, so it stands out from the screen behind it (the owner's note). The colors are in `docs/THEME-GUIDELINES.md`, where a miss's is neutral, so it doesn't scold. A mood's mark is the panda's face, gray when the mood is too low to count. Built, on every screen: "Checked In", "B", "Great", "Missed", "Day Off", or "Removed", over "Meditate, today", "yesterday", or "Dec 12".
5. **An error stays until it's closed,** says what happened in plain words, and that nothing was changed. Built: "Couldn't Save" with "Nothing was changed. Try again.", and "Couldn't Load" when a screen keeps what it showed. When the read after a save fails, it says "Your change was saved. What's shown may be out of date."

### The Celebration

A check-in that adds to the habit's last 7 days is celebrated, wherever it was made: All Habits, Current Focus, or details. It has three pieces. None of them takes a tap, or any room, so a check-in moves nothing. Built.

| Piece | What it is | Where | How long |
| :---- | :---- | :---- | :---- |
| **Sparks** | Six, thrown out of the mark that was just made | Around the day's mark. On details, around today's in its card, or around the recent day's or the month's that was tapped. A habit's page can show today three times, and only the mark that was tapped has them | Once, in under a second |
| **The week's badge** | What it added: "+1 this week", or "+30 this week" for a weekly total | On the habit's line on the grid, before its times of day and count, or under a name too long to share the line with it. On details, on the Last 7 Days card's top right corner. On Current Focus, by the row's progress | As long as the toast, and on Current Focus until the row leaves |
| **The panda** | Standing on the toast, cheering | On the toast's top edge, toward the right, clear of today's column on the grid. On Current Focus it's where the panda beside what's next stood, unless the list goes on under the toast | As long as the toast. Closing it or Undo takes both away |

1. **What's celebrated:** a check-in that counts, on today or any other of the last 7 days, past the target too, and each one of a habit done several times a day.
2. **What isn't, and has the toast alone:** a miss, a day off, a grade or mood too low to count, a day's amount that doesn't reach its target, a new answer that adds nothing to the week, a day older than the last 7, anything removed or undone, a check-in whose save, or the read after it, failed, yesterday's last check-in on today's row of Current Focus, and Finish Up. A cleared time of day has what its last check-in has.
3. **One made in the day's options** waits 0.3 seconds for the sheet to close, and its toast waits with it, so all of it is seen.
4. **The next check-in takes over at once.** Its toast, badge, and panda take the last one's place, and nothing has to finish first.
5. **A priority** has its own stars in place of the sparks. The badge and the panda are the same.
6. **The panda in its usual place stays there,** but for Current Focus's, which steps aside while a toast shows.
7. **An answer in a notification** isn't celebrated, since no screen of the app is there to show it.
8. **With Reduce Motion** there are no sparks, and the badge and the panda fade in and out. At the accessibility text sizes the panda isn't there, and the badge grows no larger than at the first of them.
9. **VoiceOver** hears the toast, and none of this. The progress it reads has the new count.

### Large Text

1. **No text has a fixed size,** including the chart's labels and text inside buttons.
2. **Nothing is cut off, squashed, or split mid-word** at the largest size. Side by side becomes stacked.
3. **Every screen scrolls when it has to,** forms included.
4. **The habit's name is never smaller than its details.**
5. **Checked at three sizes:** the default, the largest standard size, and the largest accessibility size.

### VoiceOver, Color, and Motion

1. **Everything that can be tapped has a name that says what it does,** and marks are read as words: "target 5 a week", not "direct hit".
2. **Color is never the only sign.** Days off, misses, weekends, and a reminder's days also differ in shape or words. Now a reminder's days differ only in how faint they are.
3. **Text has a contrast of at least 4.5 to 1,** and marks and borders at least 3 to 1, in light and dark.
4. **A check-in is announced,** and the focus stays where it was.
5. **With Reduce Motion, things fade** instead of moving.
6. **Little moves for show,** and each thing once, in under a second, and never in the way of the next tap: a priority's stars, as one is set and as it's done; a check-in's mark, sparks, and badge, as it lands; and a picture as it comes into its place in the form. Nothing moves while it waits, the panda and the clouds included.
7. **The sky is only a background.** Nothing is said by it alone, and what's on it is as easy to read at every hour.

### Words

Title case for titles, buttons, and menu items. Sentences for everything else, with no exclamation marks and no parentheses.

| Say | For | Not |
| :---- | :---- | :---- |
| **Check In** | The button | Check In!, Check in |
| **check-in** | What it makes | Check In, check in |
| **Missed** | A fail, on a pass or fail habit | Failure |
| **Day Off** | A day that doesn't count (Q16) | Snooze, override |
| **Priority** | A habit set apart for today. Make Priority and Remove Priority are the buttons | Focus, flag, importance |
| **Target** | How many times a week, or for a weekly total, how much | Target Frequency, aim |
| **Amount** | What a number habit records, and what its target asks for. Other Amount and Enter Amount are the buttons | Value, quantity |
| **Unit** | What a number habit counts in, such as pages | Measure, label |
| **Quick Amounts** | A number habit's amounts that one tap records | Presets, shortcuts |
| **What Counts** | The lowest grade or mood that counts | Minimum, threshold |
| **What Grades Mean**, **What Moods Mean** | The habit's own line on what earns each one | Description, rubric, criteria |
| **Last 7 days** | The count held against the target | 7-Day Rolling Sum |
| **Time of Day** | The windows, as a whole | Applicable Time Windows |
| **Why** | The owner's words on why a habit matters | Motivation, reason, notes |
| **Check In by Itself** | A habit that Apple Health checks in | Auto check-in, sync, automation |
| **Set Aside**, **Bring Back** | A habit off the grid for now, with all it recorded kept | Archive, pause, hide |
| **Picture** | The emoji beside a habit's name. None is the choice to have none | Icon, emoji, image |
| **Suggest One**, **Suggest Again** | The button that lets the name choose the picture: "Again" once one was suggested in this form | Reset, automatic |
| **New** | A habit never checked in | Not started, which is a day |
| **Remove** | One check-in or reminder, with Undo | Delete, on the same thing |
| **Delete** | A habit, or many check-ins, after asking. A backup copy, which is a file, with Undo | Confirm, Confirm Delete |

---

## What Changes from the App as It Is

In the order they'd be noticed. Anything not listed stays.

1. Current Focus and details check in with one tap and Undo, not through a menu (Q12). Built.
2. Habit details is one page, as a grouped list. Delete Habit is at its end, the history is a screen of its own (Q13), and a grade or mood is recorded on the page itself (Q22). Built.
3. Progress shows beside the target (Q14). Built.
4. About becomes Settings (Q15), and "Snooze for today" becomes "Day Off" (Q16). Built.
5. Forms are sheets, and ask before discarding a change. The habit form is one row for each field, on one screen, and the reminder form is a short sheet. Built.
6. A new reminder starts with the habit's days. Built.
7. The first launch asks nothing. The permission comes with the first reminder, and a refusal is explained where it matters. Built.
8. Current Focus checks in with the grid's ring, and Finish Up stays above the tab bar. Its rows open the habit, and its empty states say what's true, including how many habits are left once the day is finished (Q28). Built.
9. An empty today is a ring, an empty past day a dot, and the days before a habit's first check-in have faint stripes again, now as one pattern across the row (Q18, changed on 2026-12-20). The grid says how many are left today (Q17). Built.
10. All text grows, and nothing breaks at the largest size. Built.
11. VoiceOver goes habit by habit, with actions on each. Built on the grid, Current Focus, details, and Reorder.
12. A grade or mood habit can set the lowest value that counts toward its target (Q20), under Tracking (Q25). One below it still answers the day: the habit isn't left today, and its reminders stop. Each grade or mood can have a line on what it means, shown where one is chosen (Q39). Built.
13. A grade, a mood, or a pass or miss replaces what its day has instead of adding to it (Q21). Built: the grid, Current Focus, and details all replace, with Undo, and the habit form limits these types to 7 a week.
14. All Check-Ins is one card a month, with the mark and its word on each check-in. Delete Check-Ins is one sheet with the number on its button, and it asks once more (Q30). Built.
15. A toast is a card with the mark it recorded, in that mark's color. Built.
16. Settings keeps About's order and adds the date of the last backup (Q31). Backup's buttons are in title case, and its note is shorter. Built.
17. With no habits, the grid and Current Focus say only "No Habits Yet", over Add Habit, and Reorder is dimmed until there are two habits. Built.
18. A reminder can be answered without opening the app, and it leaves Notification Center once its day is done. Built.
19. Current Focus leaves yesterday once today has a check-in or a day off. Built.
20. A habit can be one of today's priorities, with stars on its cell (Q41, Q49 to Q52), and one notification at 8 PM for any still open. Built.
21. Details shows a month at a time, with each week's count (Q45, Q46, Q48). Built.
22. A habit can be tracked with a number, such as pages or hours, toward a weekly total or an amount a day, with "or more" or "or fewer" (Q53 to Q58). Its quick amounts record with one tap, and a reminder takes one typed in. Built.
23. A plain habit aiming at 7 a week or fewer is done or not: a tap on today, once it's done, takes the check-in back, with Undo, in place of adding another (Q21). A past day still opens its options. Built.
24. A habit can say why it matters, in the owner's words, in a section of its page that has its own sheet to write it in. It's private: its reminders say it only when a switch there is on, and never while the iPhone is locked. Built.
25. A plain or a pass or fail habit can check itself in from Apple Health, on a day with a workout or enough steps, by a rule set in a section of its page. Built.
26. A habit can be set aside: off the grid, Current Focus, and the reminders, with all it recorded kept, until it's brought back. Built.

## What the New Look Changes

Settled on 2026-12-23. All of it is built. The colors, type, sky, and art are in `docs/THEME-GUIDELINES.md`.

1. The sky of the hour is behind All Habits, Current Focus, a habit's page, and All Check-Ins. Built.
2. All Habits has 32 points of room above the grid, where the panda rests on today, and it folds away as the habits scroll. Built.
3. From nine habits on, the grid's rows are closer. A cell is still 44 high. Built.
4. Today's ring says what a tap will do, for every kind of habit, on the grid and Current Focus. A habit done several times a day fills its ring as the day's share is reached. Built.
5. A mood's marks are the panda's faces, and one too low to count is gray (Q23). Built.
6. A habit can have a picture beside its name: on the grid, Current Focus, its own page, a day's options, Reorder Habits, and in notifications. A name that starts with an emoji gives it to the picture. Built.
7. The habit form suggests a picture as the name is typed, at the start of the name's field, with a few to choose from, None, any emoji, and Suggest Again. Built.
8. Current Focus starts with the day's three stops, and says what's next above Finish Up, with the panda beside it, which steps aside for a toast. A time of day finishes itself with its last answer, and a tap on a finished stop goes back to it. Built.
9. A habit's page has its picture beside its name, and the panda looks over today's card. Built.
10. A habit never checked in has a small "New" after its name, and Current Focus's tab has a count of what's left there. Built.
11. A toast is one width and centered on every screen, and on All Habits covers part of today's column. Built.
12. A check-in that counts is celebrated: sparks, the week's badge, and the panda cheering on the toast. Built.
13. Add Habit says when the habit is ready to save, with the panda. Built.

## What the Grid's Wireframes Were Scored On

Six were drawn on 2026-12-15, and Name Above was chosen. It passes all but check 6, which it passes only while names fit on one line. The built grid must pass these in every cell and row state above, in light and dark, at the three text sizes.

| # | Check | Pass |
| :---- | :---- | :---- |
| 1 | Check in today | 1 tap, with no scroll to reach today |
| 2 | Whose row and which day | Both readable for any cell, wherever it's scrolled |
| 3 | What's left today | Found at a glance, without reading each row |
| 4 | Each habit against its target | Readable without a tap |
| 5 | The ten cell states | Told apart without color |
| 6 | Habits on the first screen | At least 7 at the default size. With the room above the grid, 6 up to eight habits, and 7 once it has folded away |
| 7 | The largest text | Name, today, and yesterday whole; nothing clipped |
| 8 | Touch | Every cell at least 44 × 44 |
| 9 | A long name | Two lines without hiding a day |
| 10 | 25 habits, 30 days | Scrolls both ways without losing the dates or names |

## What Habit Details' Wireframes Were Scored On

Five were drawn on 2026-12-15, and Grouped List was chosen. It passes all ten. The built page must pass these in every state above, in light and dark, at the three text sizes.

| # | Check | Pass |
| :---- | :---- | :---- |
| 1 | The first screen | Name, today, Check In or the values, progress, and Edit, at the default size |
| 2 | Taps on the page | Check in or a value 1, yesterday 2, Day Off 2 |
| 3 | Today | In words for every type, with the reason for a day off |
| 4 | The 7 days progress counts | In view together, at the default size |
| 5 | The trend | 14 days, and a way back |
| 6 | A past day | The grid's cells and taps |
| 7 | Order | Today, progress, why, days, the month, reminders, history, delete |
| 8 | Delete Habit | On the page, away from anything tapped daily |
| 9 | The largest text | Stacked; nothing cut or squashed |
| 10 | Touch | Every control at least 44 × 44, and 8 apart |

## What the Forms' Wireframes Were Scored On

Three of each were drawn on 2026-12-15. The built forms must pass these in every state above, in light and dark, at the three text sizes.

One Row Each, the habit form, passes all but check 10 as drawn: the system's stepper needs a larger touch area than it comes with. The built one has a stepper of its own for that.

| # | Check | Pass |
| :---- | :---- | :---- |
| 1 | Adding | Name and Target above the keyboard, and only a name to type |
| 2 | Cancel, Save, and what's missing | In view at any scroll |
| 3 | Every choice as it stands | On one screen, at the default size |
| 4 | Order | Name, Target, then the rest |
| 5 | Target | 1 to 99 for a plain habit, 1 to 7 for the others |
| 6 | What counts | In words, and only for grades and moods |
| 7 | Days and times of day | Told apart without color |
| 8 | Nothing lost | A change asks first, and a failed save keeps the form |
| 9 | The largest text | Scrolls; no label over two lines, and nothing cut |
| 10 | Touch | Every control at least 44 × 44, and 8 apart |

Short Sheet, the reminder form, passes all but check 7, for the wheel's small text.

| # | Check | Pass |
| :---- | :---- | :---- |
| 1 | Time, days, Cancel, and Save | Together, without scrolling, at the default size |
| 2 | A new reminder | Can be saved at once, with the habit's days |
| 3 | Time | In steps of 5 minutes |
| 4 | Days | In words, and told apart without color |
| 5 | Remove Reminder | On the form, away from Save |
| 6 | Nothing lost | A change asks first, and a failed save keeps the form |
| 7 | The largest text | Scrolls; nothing cut, and nothing small |
| 8 | Touch | Every control at least 44 × 44, and 8 apart |

## What Current Focus's and Day Options' Wireframes Were Scored On

Three of each were drawn on 2026-12-15. The built screens must pass these in every state above, in light and dark, at the three text sizes.

Rings, for Current Focus, passes all nine.

| # | Check | Pass |
| :---- | :---- | :---- |
| 1 | Which time of day, and which day | In view at any scroll: in the stops, and at the accessibility sizes then in the top bar |
| 2 | Finish Up, or End the Day | In view at any scroll |
| 3 | Taps | 1 to check in, 2 for a grade or mood, 4 for a window of four |
| 4 | Progress against the target | On every row |
| 5 | A row | The name opens details, and a hold opens the day's options |
| 6 | The way back to a finished time of day | A tap on its stop, there once it's finished |
| 7 | Every state | Says what's true, yesterday's included |
| 8 | The largest text | Names larger than details, and nothing cut |
| 9 | Touch | Every control at least 44 × 44, and 8 apart |

Tiles, for the day options, passes all seven.

| # | Check | Pass |
| :---- | :---- | :---- |
| 1 | The habit, the date, and its actions | Together, without scrolling, at the default size |
| 2 | A grade or mood | First, and one tap records it |
| 3 | The day's answer | Marked, without color |
| 4 | Day Off | Says why when it can't be tapped |
| 5 | The day's check-ins | Each with Remove |
| 6 | The largest text | Values wrap or stack, and nothing is cut |
| 7 | Touch | Every control at least 44 × 44, and 8 apart |

## What the Smaller Screens' Wireframes Were Scored On

Drawn on 2026-12-15 and judged by the owner on 2026-12-17: three layouts of All Check-Ins, two of the toast, and six screens drawn once each. The built screens must pass these in every state above, in light and dark, at the three text sizes.

By Month, for All Check-Ins, passes all seven.

| # | Check | Pass |
| :---- | :---- | :---- |
| 1 | Each check-in | The day, and what was recorded, newest first |
| 2 | When it was added | The time, and "Added 2 days later" when it was, both on the second line |
| 3 | A swipe | Removes one, with Undo |
| 4 | Delete Check-Ins | In reach however long the list: in the top bar |
| 5 | None yet, several in one day, and days off | All read right, each check-in on its own row |
| 6 | The largest text | Nothing cut |
| 7 | Touch | Every control at least 44 × 44, and 8 apart |

Card, for the toast, passes all six.

| # | Check | Pass |
| :---- | :---- | :---- |
| 1 | What it says | What it did, to which habit, on which day, in two lines |
| 2 | Undo | On every check-in, miss, day off, and removal |
| 3 | Where it shows | Just above the tab bar or Finish Up, clear of both, and one width on every screen. On the grid it covers part of today's column |
| 4 | An error | Stays until it's closed, in plain words |
| 5 | Text | Grows with the iPhone's setting |
| 6 | Touch | Undo and Close at least 44 × 44 |

The screens drawn once, each good as drawn unless it says otherwise:

* **First launch:** nothing is asked; Add Habit is on the empty screen, on both tabs; the first habit's today is ready to tap; the iPhone asks after the first reminder is saved, with the reminder behind the question; a refusal is explained, with Open Settings; and nothing is cut at the largest text. Both empty screens lose the line under "No Habits Yet": the grid's "Add one, and its days show here", and Current Focus's "Add one, and what's left to do shows here".
* **Settings:** changed by the owner. Backup stays fourth, and Contact Us goes to the website. With those, it shows Backup, the links, and the version; nothing is cut at the largest text, since it scrolls; and every control is at least 44 × 44.
* **Backup:** as built, apart from the words; Restore says what the copy holds and what's lost, and asks first; deleting a copy has Undo; a file that can't be read says nothing was changed; and nothing is cut at the largest text. The note under Back Up Now loses "so share one somewhere else now and then".
* **Reorder:** every name with its handle; Cancel and Save in view at any scroll; a change asks before it's lost, and a failed save keeps the order; times of day go under the name at the largest text; and every handle is at least 44 × 44.
* **Delete Check-Ins:** all of them, or all through a date; the number on the button and again in the question; it asks first, and the button names the action (Q30); every control is at least 44 × 44. The calendar's text stays small, so the chosen date is repeated under it.
* **Alerts:** the system's own. Each says what's lost, with numbers; the button names the action; there are no exclamation marks and no parentheses; and the alert scrolls at the largest text.
