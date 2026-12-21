# HabitPanda Theme Guidelines

**Status:** agreed by the owner on 2026-12-18. Built so far: the color roles, AccentColor, SF Rounded, the shared button and chip styles, the contrast test, the grid, with its marks and its sizes at every text size, the day's options, with their tiles, the toasts, Current Focus, with the grid's ring on each row and Finish Up floating above the tab bar, habit details, with its cards, today's values as tiles, and the chart, All Check-Ins, with a card a month and the grid's mark on each check-in, the habit form and the reminder form, with their chips and stepper, Settings, Backup, and Reorder Habits, as the system's grouped lists on the page's color, and the app icon. That's every screen. Admin, in debug builds only, keeps the system's look. On 2026-12-20 the grid's columns were redrawn from the old app's and built: Tuesday and Thursday shaded, the weekend in slate, each habit's line see-through, and stripes on the days before a habit's first check-in, chosen from three judging pages in `Design/Wireframes/`.

**What this covers:** how the app looks. First the rules that hold for any theme, then Bamboo, the one theme the app has: its colors, type, shapes, and marks. `docs/UX.md` says what each screen holds and does, and this file never changes that. A theme changes only what's listed under "What a Theme May Change".

**Evidence:** three judging pages, 2026-12-17 to 2026-12-18. Six themes were drawn on the grid, the day's options, habit details, and Current Focus, and Bamboo was the owner's one strong like. Bamboo was then drawn on every screen (23 drawings), in light and dark, and on the five most used screens at the two largest text sizes. Eight typefaces were drawn on it, and SF Rounded for everything was the one strong like. No screen's drawing got a verdict of its own, so the drawings are the reference, not a sign-off screen by screen. They're in `Design/Wireframes/2026-12-18-bamboo/`, which is gitignored, so only on the owner's Mac; open `index.html` in Safari, since no other browser draws SF Rounded on a web page.

---

## Decisions

| # | Question | Decided | Not chosen |
| :---- | :---- | :---- | :---- |
| **Q33** | Light, dark, or both? | Both, following the iPhone. There's no switch in the app | Dark only; light only |
| **Q34** | Does a miss get a color of its own? | No. A miss is a gray cross, and its toast is neutral, since nothing scolds | A warm color for misses |
| **Q35** | May a theme bundle a font? | No. Only the faces the iPhone has: SF Pro, SF Rounded, New York, and SF Mono. Nunito, Fredoka, and Fraunces were drawn and cut | A bundled font |
| **Q36** | The panda in the grid's title? | The emoji, as now | Drawn to match the icon; none |
| **Q37** | How far does the rounded type go? | Everything the app draws itself. Chosen twice: left at this answer, then as the one strong like among eight typefaces | Rounded for titles, names, numbers, and buttons only; a step heavier; SF Pro for everything; New York for titles |
| **Q38** | Does Bamboo take anything from Ledger, the other theme liked? | Nothing. No ruled cells and no typewriter numbers | Either, or both |
| | Which theme? | Bamboo, from six | Ink, System, Quilt, Foil, and Ledger |
| | How do the grid's days stay apart? | Alternating columns, as the old app had them, with each habit's line see-through so they run from top to bottom. Chosen 2026-12-20 | Lines between the cells |
| **Q65** | Do the shaded columns run through the dates? | Yes, from the top | From the first habit down |
| **Q66** | Which weekdays are shaded? | Tuesday and Thursday, as the old app had them, so the days beside a weekend aren't | Monday, Wednesday, and Friday |
| **Q67** | Does Recent Days on details have the shades? | Yes, the same as the grid | Only a weekend's fill |
| **Q68** | Does By Month shade its columns? | No, since a month reads by its weeks | The same weekdays' columns |
| | How see-through is a habit's line? | The grid's color at 60 percent, as the old app's was | 75, 88, and 40 percent |
| | What fills a weekend? | Slate, a cool gray apart from today's green, since the green tint before it was too close to today's column. Chosen after a review of the whole approach | The shade, with a bar under the date; teal; straw; the green tint, as before |
| | How are the stripes before a first check-in drawn? | Rising to the right, 3.5 wide every 8, in the text color at 4 percent | Pinstripes, broad, or falling; at 7 or 11 percent; green; the hairline's color |
| | How does a pressed cell show? | A control's fill, with a border in the tint, as an open day has | The fill alone, at 9 or 14 percent |
| **Q69** | With Increase Contrast on, are the shades and stripes stronger? | Yes: the shade at 9 percent in light and 11 in dark, the stripes at 11 | The same either way |

The app icon was chosen the same day, after four more pages of drawings: today's icon, redrawn in Bamboo's green. It's under "App Icon".

---

## Rules for Any Theme

They hold for Bamboo and for any theme after it. The rules in `docs/UX.md` under "Rules for Every Screen" (touch, toasts, large text, VoiceOver, words) come first, and nothing here loosens them.

### What a Theme May Change

1. **Colors,** as values for the roles under "Color Roles".
2. **The typeface and its weights,** from the faces the iPhone has (Q35).
3. **Corners and borders:** how round, and how thick.
4. **How a mark is drawn:** its line, and whether today's is filled.

Nothing else. A theme never changes what a screen holds, its order, its words, how large a touch target is, or which mark stands for which state.

### Color

1. **Every color is a named role.** No view names a color value, or one of the system's colors, by itself. The roles are colors in the asset catalog, each with a light and a dark value, used through the symbols Xcode generates for them, never looked up by a string.
2. **A role is kept apart from the others even when two share a value.** Bamboo fills the tint, the main button, today's ring, and the check-in toast with one green. Another theme may split them without touching a layout.
3. **Text has a contrast of at least 4.5 to 1, and marks and borders at least 3 to 1,** in light and dark (`docs/UX.md`). Every pair a role is drawn on is listed under "Contrast", and a test holds them, so a changed value that falls under its floor fails the build.
4. **Color is never the only sign.** Each state under "Marks" has a shape of its own, and a chosen control is filled where an unchosen one is outlined.
5. **The done color means done, and the main thing to do.** A check-in's toast takes it, since a toast takes the color of the mark it shows.
6. **Nothing scolds.** A miss, an empty day, and a day off are in grays. The delete color is never on a miss.
7. **Light and dark are each designed,** not one turned inside out. Each is checked against the contrast floors on its own.

### Type

1. **Text styles only,** so every size follows the iPhone's text setting. No text has a fixed size (`docs/UX.md`).
2. **The theme's face is set once,** for the whole app, as a font design, not view by view.
3. **Counts and dates use digits of one width,** so "10 of 14" doesn't shift as it changes.
4. **What the iPhone draws stays the iPhone's.** The alert, the time wheel, the calendar, the keyboard, menus, and the status bar keep SF Pro and take only the tint.

### Shape, Size, and Depth

1. **The system's components keep their own shape:** the grouped list's cards, sheets, the top bar's buttons, the tab bar, alerts, and menus. A theme styles what the app draws itself: the grid, the marks, the tiles, the buttons, the chips, the stepper, the toast, and the chart.
2. **Sizes that sit beside text grow with it:** a mark, the ring, the dot, a cell, a button's height, a tile. The sizes drawn are under "Sizes at the Three Text Sizes".
3. **Only what floats has a shadow:** the toast, Finish Up, and the system's bars. A card has none.
4. **A theme adds no motion of its own.** What moves is in `docs/UX.md`: only a priority's stars do it for show. With Reduce Motion, things fade instead of moving.

---

## Bamboo

The panda's green on a pale green-gray page, with rounded type. Green means done and the main thing to do, everywhere: today's mark, a past check, Check In, Save, a chosen day, and a check-in's toast. Everything not done is gray. Gold is for today's priorities, and for nothing else. One brick red is for deleting and for errors.

### Color Roles

| Role | Used for | Light | Dark |
| :---- | :---- | :---- | :---- |
| Page | Behind the cards on details, Current Focus, Settings, and every sheet | `#EEF2EA` | `#0D120E` |
| Card | A card, a row, and a tile | `#FFFFFF` | `#182019` |
| Grid | Behind the grid's rows | `#FFFFFF` | `#0D120E` |
| Text | Names, values, and a grade's letter | `#17211A` | `#E9F0E8` |
| Small text | Dates, counts, footers, and a row's current choice | `#556259` | `#A2B0A4` |
| Hairline | Between rows, in the grid and in a card | `#DCE4DA` | `#2A352C` |
| Control border | An unchosen day, an unchosen grade, and Finish Up before it's filled | `#748378` | `#6E7D71` |
| Weekend | A weekend's column on the grid, from its date down, and in Recent Days on details | `#EEF1F6` | `#1A2028` |
| Shaded day | Tuesday's and Thursday's columns, the same way | The text at 5 percent, or 9 with Increase Contrast | The text at 7 percent, or 11 with Increase Contrast |
| Not started | The stripes on a day before a habit's first check-in | The text at 4 percent, or 11 with Increase Contrast | The same |
| Today's column | Today's cells, on the grid and on details | `#DDEEDD` | `#1D3323` |
| Today's date | The chip behind "Today" above its column, and the text on it | `#1F6B3A`, `#FFFFFF` on it | `#7FD494`, `#0B1A0F` on it |
| Tint | Text that acts, the selected tab, and the iPhone's own controls. It's the app's `AccentColor` | `#1F6B3A` | `#7FD494` |
| Main button | Check In, Save, Add Habit, a chosen day, and the text on them | `#1F6B3A`, `#FFFFFF` on it | `#7FD494`, `#0B1A0F` on it |
| Done, filled | Today's done mark, the day's answer among the tiles and the values, and the mark on it | `#23803F`, `#FFFFFF` on it | `#7FD494`, `#0B1A0F` on it |
| Done, drawn | A past day's check, and the chart's line | `#23803F` | `#7FD494` |
| Ring | Today, when it's empty | `#1F6B3A` | `#7FD494` |
| Missed | A miss's cross, and today's miss mark | `#556259` | `#A2B0A4` |
| Day off | The Z's | `#748378` | `#7C8B7F` |
| Dot | An empty past day | `#748378` | `#6E7D71`, or `#7C8B7F` with Increase Contrast |
| Check-in toast | Behind a check-in, a grade, or a mood, and the text on it | `#1F6B3A`, `#FFFFFF` on it | `#7FD494`, `#0B1A0F` on it |
| Miss toast | Behind a miss or a removal, and the text on it. Neutral | `#2B352D`, `#FFFFFF` on it | `#E9F0E8`, `#17211A` on it |
| Day off toast | Behind a day off, and the text on it | `#4B5A50`, `#FFFFFF` on it | `#B6C2B8`, `#17211A` on it |
| Delete and error | Delete Habit, Remove Reminder, Delete Check-Ins, an error's toast, and the text on it | `#8A2F1B`, `#FFFFFF` on it | `#FFB4A1`, `#3A0D03` on it |
| Delete, in a swipe | Behind a swipe's Remove or Delete, whose text the iPhone always draws in white | `#8A2F1B`, `#FFFFFF` on it | `#B8452D`, `#FFFFFF` on it |
| Chart fill | Under the chart's line | `#DDEEDD` | `#1D3323` |
| Priority | Inside the stars of a priority that's done, and what they throw out | `#FFC531` | `#FFD35C` |
| Priority's edge | The line of today's stars, hollow or filled | `#8A5C00` | `#FFD35C` |
| Past priority | The one star on a past day | `#748378` | `#6E7D71`, or `#7C8B7F` with Increase Contrast |

Two fills are mixed from roles, and aren't roles themselves:

| Fill | Made of | On a card, light | On a card, dark |
| :---- | :---- | :---- | :---- |
| A tinted button's | The tint at 14 percent | `#E0EAE3` | `#26392A` |
| A control's: the stepper and a segment | The text at 9 percent | `#EAEBEA` | `#2B332C` |

A habit's line on the grid is the grid's color at 60 percent, over the columns' fills, so they carry on faintly behind the name and today's column runs from top to bottom. With Reduce Transparency it's solid.

### Contrast

All 43 pairs checked on the judging page pass in light and in dark, and so do the twenty added since: two for a swipe's button, five for a priority's stars, and thirteen for the shaded days and a habit's line. Each is checked again with Increase Contrast, where the shaded days are stronger. The gold itself is too light to stand out on a light cell, so the stars' edge is what's held to the floor. The closest are a dot or a past priority's star on a shaded day in Recent Days' card, at 3.2 to 1 in dark against a floor of 3, a day off on today's column, at 3.3 to 1 in light, and a tinted button's words on its fill, at 5.3 in light against a floor of 4.5. With Increase Contrast that dot and star take a lighter gray in dark, since on the stronger shade the usual one falls to 2.8; they're 3.4 there. The lowest text pair in dark is 6.1, small text on a shaded day in Recent Days' card, and 5.4 with Increase Contrast. Nothing is drawn on the stripes: a day with a star has none.

The pairs the test holds, each as what's drawn on what:

* **Text, at 4.5 to 1**
  * Text on the grid, a card, the page, a weekend, and today's column.
  * Small text on the grid, a card, the page, and a weekend.
  * The tint on the grid, a card, the page, and a tinted button's fill.
  * The text on the main button, and on today's date.
  * The text on the day's answer among the tiles.
  * The delete color on a card, and on a control's fill, where the iPhone's alert puts it. The text on the delete color.
  * White, as the iPhone draws it, on a swipe's button.
  * Text on a control's fill, on a card and on the page.
  * The text on each of the four toasts.
  * Text and small text on a shaded day, and small text on one in a card.
  * Text and small text on a habit's line, over today's column.
* **Marks and borders, at 3 to 1**
  * The mark on today's done mark. Today's done mark on today's column, and on the page, where it's the day's answer among the tiles.
  * A past check on the grid, a weekend, and a card.
  * The ring on today's column, and on a card, where Current Focus has it.
  * A miss, and a day off, each on the grid, a weekend, and today's column.
  * A dot on the grid and a weekend.
  * A swipe's button on the page.
  * A control's border on a card and on the grid.
  * A priority's edge on today's column and on a card.
  * A past priority on the grid, a weekend, and a card.
  * A past check, a miss, a day off, a dot, and a past priority on a shaded day, and a day off, a dot, and a past priority on one in a card.

Two pairs weren't on the judging page and belong in the test. The cross on today's miss mark, which is the grid's color on the miss's gray, is 6.4 to 1 in light and 8.4 in dark. The text on the day's answer among the tiles, such as Check In or a mood's word, is 4.96 to 1 in light and 10.1 in dark: the judging page held its mark to 3 to 1, but its words are text.

### Type

SF Rounded, for everything the app draws itself: titles, names, numbers, buttons, rows, and small print. No font is bundled (Q35).

| Text | Style | Weight |
| :---- | :---- | :---- |
| A habit's name as a page's title, and the large count beside the chart ("4 of 5") | Title | Bold |
| "No Habits Yet" | Title 2 | Bold |
| A day's number above its column | Body | Semibold |
| A month's name on details | Title 3 | Bold |
| A day's number, a weekday's letter, and "Week" in a month | Caption | Regular, with today's number in bold |
| A week's count in a month | Subheadline | Semibold |
| A grade's letter in a cell | Body | Regular |
| A grade's letter on a value button or a tile | Title 2 | Bold |
| A grade's letter in a row with its line | Title 3 | Bold, with the line in Subheadline |
| An amount on a past day's cell | Subheadline | Medium |
| An amount on a tile or a button, with its unit under it | Title 3, with the unit in Caption 2 | Bold, with the unit in medium |
| The amount being typed in the day's options, with its unit beside it | Large Title, with the unit in Title 3 | Bold, with the unit regular, in the small text color |
| A habit's name on the grid and on Current Focus; a heading above a card; a button | Body | Semibold |
| A row, and what it holds | Body | Regular |
| A chip, Remove, Undo Last Finish, and a tile's name | Subheadline | Semibold |
| The line under a name: times of day, a reminder's days, progress on Current Focus | Subheadline | Regular |
| A toast: what happened, then the habit and the day | Subheadline, then footnote | Bold, then regular |
| A footer, a note under a field, and the version | Footnote | Regular |
| The weekday above a day's number, and progress at the end of a habit's line | Caption | Regular, with the month and the count in semibold |

* **Small print is in the small text color.** Progress on the grid has its count in the text color, and the dates have their number and their month in it.
* **Counts and dates use digits of one width.**
* **The top bar's title and the tab bar's labels** are drawn rounded, but the iPhone draws them, and the root's rounded design doesn't reach them. A screen's title is made rounded by that screen, with a title toolbar item beside its navigation title, which still names the screen for VoiceOver and the back button. The tab bar's labels stay in SF Pro: the only setting is UIKit's, at a fixed size that doesn't follow the text size.
* **Emoji stay where they're data:** a mood, a time of day's emoji, and the panda in the grid's title (Q36). The app's own marks are SF Symbols.

### Marks

A mark is drawn with a round-ended line about an eighth as thick as the mark is wide. Today's column fills its mark, so today stands out by shape as well as by its column's color.

| State | On a past day | On today |
| :---- | :---- | :---- |
| Done | A check, in done, drawn | A check on a filled disc, in done, filled |
| Done more than once | The same, with the count beside it, small and bold, in the text color | The same |
| Missed | A cross, in missed | A cross on a filled disc, in missed |
| A grade | Its letter, in the text color | Its letter on a filled disc, in done, filled |
| A mood | Its emoji | Its emoji, with no disc |
| A number | The amount, in the text color | The amount on a filled capsule, in done, filled, as high as today's disc and at least as wide. Its digits are bold, about half the disc's height, in the color of text on it |
| Day off | Three Z's, in day off | The same |
| Empty | A dot, in the dot's color | A ring, in the ring's color. Its line is about a tenth of its width |
| Before the first check-in | Stripes, unless it was a priority, whose star stands on the column alone | A ring, as for any empty today, or a day off's Z's on a weekday the habit skips |

**A priority's stars** are added to any of these, and change none of them. They're drawn around the mark and take no room.

| Where | Drawn as |
| :---- | :---- |
| Today, still to do | Three five-pointed stars in an arc over the ring's upper left shoulder, the middle one larger. Hollow, in a line of the priority's edge |
| Today, with its answer | The same three, filled with gold, with a thinner edge |
| A past day | The middle star alone, filled with past priority |

* **As one is set,** the stars spring in one after another, and five small sparkles leave the middle one. **As it's done,** they spring in filled, the mark swells and settles, and twelve stars and sparkles fly out over the cells beside it. Each takes 0.8 seconds. Set off in the day's options, it waits 0.3 seconds for the sheet to close. With Reduce Motion, new stars fade in and nothing else moves.
* **In a month on details** a day is its number over its mark, at 85 percent of the grid's size, stars included, with a hairline above each week. Today has today's fill, with the two lower corners rounded, and a bold number. A number is in the text color, or in the small text color for a day of the month before or after. A weekend has no fill, and no day is shaded (Q68). The days before the first check-in have the stripes, lined up from week to week. At the accessibility sizes the marks are the grid's size, one to a row.
* **They grow with the cell,** and stay clear of the ring at every text size.

* **An amount fits its cell.** From 1,000 it's in thousands, "8.4k", and from 10,000 with no decimal, "12k". Today's capsule hugs the number and stops 4 points short of the cell's width, and the number gets smaller before the capsule would outgrow it. The unit is never in a cell.

* **The columns' fills** run from the dates through the last habit, behind each habit's line too, with square corners, in Recent Days as well: a weekend's has the weekend's fill, and Tuesday's and Thursday's are shaded, so a cell lines up with its date without lines between the days. Below the last habit is the grid's own color. The hairline between habits stays.
* **Before a habit's first check-in** each past day has the stripes, rising to the right, 3.5 wide every 8, laid over the whole row, so they line up from day to day and read as one block. They're on the grid, in Recent Days, and in By Month, over the column's fill. Today never has them, and neither does a day with a past priority's star, which they'd fade.
* **Today's column** has today's fill, and its date is "Today" over its number, in bold on a filled chip.
* **The same marks are used everywhere:** in Recent Days and By Month on details, on a tile in the day's options, beside a check-in on All Check-Ins, and in a toast.
* **The day's answer among the tiles** is a tile filled with done, filled, with a ring around it. Among the values on details it's a filled value button.

### Buttons and Controls

| Control | Drawn as |
| :---- | :---- |
| The main button: Check In, Add Habit, and Finish Up once nothing is left | A capsule filled with the main button's color, 50 high |
| The second button: Day Options, Change, Remove Check-In on details, and Remove in the day's options | A capsule in the tinted button's fill, with its words in the tint |
| Finish Up while habits are left | A capsule in the card's color with a control border, floating above the tab bar with a shadow |
| A text button: Undo Last Finish, Add Reminder | The tint, in semibold, with a 44 high target |
| Save, in a form's top bar | The system's round button, filled with the main button's color, with a check in the color of text on it |
| The other top bar buttons, and the tab bar | The system's, with the tint on the selected tab |
| A day's chip, and a time of day's, on the forms | A capsule 44 high: a control border when unchosen, filled with the main button's color when chosen. Seven days fit a line at the default text size, as circles, and take two at the largest standard size |
| The stepper, on the habit form | A capsule in a control's fill, its halves 50 × 44 with a line between them, and larger with the text. The system's is smaller, and stays small |
| A step back or forward in time, on the chart and in a month | A chevron in the text color on a circle of a control's fill, 34 across with a 44 square to touch, and at most 60 across as the text grows |
| A value button, on details | A rounded rectangle with a control border; today's is filled with done, filled |
| A tile, in the day's options | A rounded rectangle in the card's color with a hairline border, 86 high |
| Make Priority and Remove Priority, in today's options | A tile across the sheet, as Day Off is for a grade, with a star or a struck-out star in the text color |
| A quick amount, in the day's options and on details | A tile, or on details a value button, with the amount over its unit. The day's amount is the filled one. Other Amount is a tile across the sheet, under them |
| The amount field, in the day's options | A rounded rectangle in the card's color, as high as a tile, with the number pad already up, and Save, a main button, under it |
| A number habit's target, on the habit form | Two chips, A Weekly Total and An Amount a Day, over the amount typed in place, with "or more" or "or fewer" beside it on a capsule in a control's fill that opens a menu |
| A value with its line, in the day's options and on details | A tile as a row, at least as high as a grid cell, in the same border and fill: the letter or face at the leading edge, and the line beside it |
| Delete Habit, and Remove Reminder | A row of its own, with its words in the delete color, in semibold |
| Delete Check-Ins' button | Filled with the delete color |
| A swipe's Remove or Delete | The system's, filled with the swipe's delete color. The iPhone draws its text in white and takes no other color |
| A segmented control, the time wheel, the calendar, and an alert | The system's, with the tint. An alert's Delete is in the delete color |

Save, a chosen day, and the day's answer are all filled green. They're told apart by where they are and by their shape.

### Corners, Lines, and Shadows

As drawn at the default text size, in points.

| What | Corner |
| :---- | :---- |
| A card | The grouped list's own, drawn at 26 |
| A sheet | The system's, drawn at 34 |
| A button and a chip | A capsule |
| A tile, and a toast | 20. A toast is 28 at the accessibility sizes |
| A value button | 16 |
| The chip behind "Today" | 9. On the Recent Days card it has 8 more of room above it, clear of the card's corner |

* **A hairline** is 1 thick. **A control's border** is 1.5.
* **A toast** is 12 from the screen's sides, with a shadow and a faint edge in the text color.
* **The chart:** its line is 2.4 thick, in done, drawn, over the chart fill. The target is a dashed line in the small text color. The last point is a dot with an edge in the card's color. Its labels are captions in the small text color.

### Toasts

A toast is a card in the color of what it shows (`docs/UX.md`).

| After | Toast | Its mark |
| :---- | :---- | :---- |
| A check-in, a grade, a mood, or an amount | Check-in toast | The check, the letter, or the emoji. An amount has the check |
| A miss, or a removal | Miss toast | The cross |
| A day off | Day off toast | The Z's |
| Something else done: a backup, or Finish Up | Check-in toast | The check |
| Something else removed or deleted: a reminder, a backup copy, or several check-ins | Miss toast | The cross |
| Undo Last Finish, which isn't a toast's Undo | Miss toast | An arrow turning back |
| An error | Delete and error | A warning sign |

The mark is on a circle of the toast's text color at 20 percent, a little larger than today's ring. Undo is bold and underlined, with a 44 high target; an error has Close in its place. At the accessibility text sizes the words go under the mark and Undo, so they have the toast's width.

### Sizes at the Three Text Sizes

As drawn, in points. The text sizes are the iPhone's own for each style; the rest grow with them. Between two drawn sizes, a size follows the body text's size in proportion, and a cell is never under 44 either way.

| | Default | Largest standard | Largest accessibility |
| :---- | :---- | :---- | :---- |
| Body text | 17 | 23 | 53 |
| A grid cell, wide by high | 50 by 44 | 67 by 54 | 134 by 88 |
| A mark | 21 | 27 | 54 |
| Today's ring and disc | 27 | 35 | 68 |
| A dot | 5 | 6 | 10 |
| A priority's middle star, across | 9 | 11 | 18 |
| A button's height | 50 | 60 | 88 |
| A row's least height | 52 | 64 | 88 |
| A tile's height | 86 | 104 | 88, as a row |

### App Icon

Today's icon, redrawn: the panda's face in a black outline, with a check box over its lower right corner, on the pale green of today's column. The outline, the cat's mouth, and the box are what make it the icon the App Store app has, so they stay. The face is new: round ears, tilted eye patches with round eyes, and an oval nose.

The icon is `HabitPandaSwiftUI/SupportFiles/AppIcon.icon`, an Icon Composer file, and it's the master: change it in Icon Composer (Xcode, Open Developer Tool). It holds two layers: the face (the ears, the head and its outline, the eye patches, the eyes, the nose, and the mouth) in front of the background, and the check box with its check in front of the face. Each layer is a square SVG of 1,024 points with no rounded corners, since the iPhone cuts the shape, drawn once for each look: default, dark, and tinted, which the iPhone also uses for clear. Icon Composer adds the glass, the shine, and the shadow, and makes every size from the one file.

| Part | Color |
| :---- | :---- |
| Background | `#DDEEDD` at the top to `#B5D3BA` at the bottom |
| Ears, eye patches, nose, mouth, and both outlines | `#14201A` |
| Head, eyes, and the check | `#FFFFFF` |
| Check box | `#1F8A43` |

1. **One line weight.** The head's outline and the box's are the same, 3.2 of the drawing's 120 units. The mouth's line is 2.6.
2. **The box is square,** 40 units with corners of 10.8, and the check is centered in it.
3. **The dark look:** a background of `#1D2C21` to `#0B120D`, the ears and both outlines `#4B6152`, the head, the eyes, and the check `#E9F0E8`, the eye patches, the nose, and the mouth `#0B120D`, and the box as it is.
4. **The tinted and clear looks** are drawn in grays, which the iPhone turns into its tint: the head, the eyes, and the check white, the eye patches, the nose, the mouth, and both outlines black, the ears a light gray (`#A0A0A0`) so they don't vanish on a dark Home Screen, and the box a dark gray (`#2A2A2A`) under the white check, so the check reads in every look.
5. **Not chosen:** a panda looking over the bottom edge at a large check ("Peek"), the other drawing strongly liked, and a whole face with one ear a done mark. The background was first `#62C27E` to `#1F6B3A`, which the owner found too loud on the iPhone; three deeper or grayer greens were drawn beside the pale one and not chosen.
6. **The launch screen's panda is the same drawing:** `launchPanda` in the asset catalog holds the two layers as one picture, from the default look in light and the dark look in dark, without the background, the glass, or the shadow. When the face or the check box changes in the icon, it changes there too.

---

## To Confirm When Building

1. **The top bar's title and the tab bar's labels in SF Rounded.** Confirmed: the title is set per screen, and the tab bar stays in SF Pro (see Type).
2. **A pressed cell and a pressed row.** `docs/UX.md` asks that every control show when it's pressed. It wasn't drawn: a control's fill, the text at 9 percent, is the starting point. Built on the grid: a pressed habit's line takes a control's fill, and a pressed cell takes it with a 2 point border in the tint, since the fill alone is faint on a shaded day. A day whose options are open keeps both, and its date has the border too.
3. **The launch screen.** Built: the icon's panda, with its check box, in the middle of the grid's color, so the first screen comes up on the same background. No name is under it.
4. **The largest accessibility size on the screens not drawn at it.** Built and checked on all of them: All Check-Ins, the habit form, the reminder form, Settings, Backup, and Reorder.
5. **The colors on the iPhone itself,** in bright light and in a dark room. They've only been judged on a Mac's screen.
6. **The icon's dark, tinted, and clear looks,** on the iPhone's Home Screen and in Settings' list, where it's 29 points and the face is small. A drawing with the eye patches, eyes, nose, and mouth a seventh larger was made for that size and not chosen. Built: all six looks were judged in Icon Composer's own renderer, and the default look on the simulator's Home Screen. They're still to be seen on the iPhone.

## What Changes from the App as It Is

1. The teal goes. The app's 27 colors, looked up by name, become the roles above, used through generated symbols.
2. The type becomes SF Rounded, in text styles, with no fixed sizes.
3. The check, the cross, and the Z's become SF Symbols, where the check is now a picture and the day off an emoji.
4. Today's column gets a filled mark, a ring when it's empty, and "Today" on a chip.
5. A toast takes the color of what it shows.
6. Buttons become capsules: one filled main button on a screen, and tinted second buttons.
7. Gold comes in, for the stars on a priority's cell.
8. The icon's gray background becomes a pale green, its teal check box becomes green, and its face is redrawn.
