# HabitPanda Theme Guidelines

**Status:** Bamboo was agreed by the owner on 2026-12-18 and built on every screen. On 2026-12-23 the owner settled a new look for it, part by part, and this file describes that one. It's built on every screen. Admin, in debug builds only, keeps the system's look.

**What this covers:** how the app looks. First the rules that hold for any theme, then Bamboo, the one theme the app has: its colors, sky, type, marks, panda, shapes, and motion. `docs/UX.md` says what each screen holds and does, and this file never changes that. A theme changes only what's listed under "What a Theme May Change".

**Evidence:** Bamboo came from three judging pages, 2026-12-17 to 2026-12-18, and the grid's columns and stripes from three more on 2026-12-20. The look here came from four rounds of pages on 2026-12-23. Each round drew one app and offered several ways to draw each part, until every part had one strong like, and the whole, with all of them together, got one too. The last page's source is the exact record: `Design/Wireframes/2026-12-23-converge-4/`, which is gitignored, so only on the owner's Mac. It draws the default text size on a phone 402 points wide, on seven screens. What it doesn't settle is marked here and listed under "To Confirm When Building".

---

## Decisions

| # | Question | Decided | Not chosen |
| :---- | :---- | :---- | :---- |
| **Q33** | Light, dark, or both? | Both, following the iPhone. There's no switch in the app | Dark only; light only |
| **Q34** | Does a miss get a color of its own? | No. A miss is a gray cross, and its toast is neutral, since nothing scolds | A warm color for misses |
| **Q35** | May a theme bundle a font? | Yes, one: Rubik, for titles. Changed 2026-12-23. It was no, with only the faces the iPhone has | No bundled font; one for everything |
| **Q36** | The panda in the grid's title? | The panda's own face, drawn. Changed 2026-12-23. It was the emoji | The emoji; none |
| **Q37** | How far does the rounded type go? | Everything the app draws itself but its titles and large numbers, which are Rubik. Changed 2026-12-23. It was everything | SF Rounded for titles too, or a step heavier; Rubik on habit names too, or everywhere |
| **Q38** | Does Bamboo take anything from Ledger, the other theme liked? | Nothing. No ruled cells and no typewriter numbers | Either, or both |
| | Which theme? | Bamboo, from six | Ink, System, Quilt, Foil, and Ledger |
| | How do the grid's days stay apart? | Alternating columns, as the old app had them, with each habit's line see-through so they run from top to bottom. Chosen 2026-12-20 | Lines between the cells |
| **Q65** | Do the shaded columns run through the dates? | Yes, from the top | From the first habit down |
| **Q66** | Which weekdays are shaded? | Tuesday and Thursday, as the old app had them, so the days beside a weekend aren't | Monday, Wednesday, and Friday |
| **Q67** | Does Recent Days on details have the shades? | Yes, the same as the grid | Only a weekend's fill |
| **Q68** | Does By Month shade its columns? | No, since a month reads by its weeks | The same weekdays' columns |
| | How see-through is a habit's line? | The grid's color at 60 percent, as the old app's was | 75, 88, and 40 percent |
| | What fills a weekend? | Slate, a cool gray apart from today's green | The shade, with a bar under the date; teal; straw; a green tint |
| | How are the stripes before a first check-in drawn? | Rising to the right, 3.5 wide every 8, in the text color at 5.5 percent | Pinstripes, broad, or falling; at 7 or 11 percent; green; the hairline's color |
| | How does a pressed cell show? | A control's fill, with a border in the tint, as an open day has | The fill alone, at 9 or 14 percent |
| **Q69** | With Increase Contrast on, are the shades and stripes stronger? | Yes: the shade at 9 percent in light and 11 in dark, the stripes at 11 | The same either way |

The rest were settled on 2026-12-23:

| Part | Decided | Not chosen |
| :---- | :---- | :---- |
| The page | Edge to edge, under a top bar, with green-gray neutrals | The grid on a card; other tones |
| The background | The sky of the hour over far peaks. Only the background follows the hour | A plain page; a wash of green; the peaks with no hours |
| The green | Clover in light, and Young Bamboo in dark | The green before; other greens, from olive to pine |
| What joins the green | Gold, for a priority | Honey for today; ink to tap; a color for each habit; gold for what's earned |
| Today's column | Halfway between its first pale fill and a deeper band | Either end; a quarter or three quarters of the way |
| Today's ring | It says what a tap does | An empty ring; a filled button |
| A day off | Two Zs cut from paper, in the faintest gray that keeps 3 to 1 on every cell | Other ways to draw them; fainter grays, which fell under it |
| A mood | The panda's face, in gray when it's below what counts | The emoji; a face always in color |
| The panda | Storybook Cutout. Where it shows is under "The Panda" | Six other drawings |
| Room above the grid | 32 points | None, 12, 22, 44, or 88 |
| Rows | Closer past eight habits, with the cell still 44 | As they were at any number; closer always |
| Current Focus's top | Three stops, with no panda | An arc with the sun; tops with the panda in them |
| A habit's picture | An emoji beside the name, with no tile | On a tile, a circle, or a tab; a drawn picture, which is for later |
| The message after a check-in | Above the tabs, one width, centered, on every screen | In the tab bar; joined to it |
| Celebrating a check-in | A badge, sparks, and the panda, all three | One or two of them; the message alone |

The app icon was chosen on 2026-12-18, after four more pages of drawings: the icon before, redrawn in green. It's under "App Icon", and the new look doesn't change it.

---

## Rules for Any Theme

They hold for Bamboo and for any theme after it. The rules in `docs/UX.md` under "Rules for Every Screen" (touch, toasts, large text, VoiceOver, words) come first, and nothing here loosens them.

### What a Theme May Change

1. **Colors,** as values for the roles under "Color Roles".
2. **The typeface and its weights,** from the faces the iPhone has, and at most one bundled face, for titles (Q35).
3. **Corners and borders:** how round, and how thick.
4. **How a mark is drawn:** its line, and whether today's is filled.
5. **What's behind the screens,** as long as every word on it stays readable.
6. **Its character:** whether it has one, how it's drawn, and where it stands.

Nothing else. A theme never changes what a screen holds, its order, its words, how large a touch target is, or which mark stands for which state.

### Color

1. **Every color is a named role,** but for a background's own (8). No view names a color value, or one of the system's colors, by itself. The roles are colors in the asset catalog, each with a light and a dark value, used through the symbols Xcode generates for them, never looked up by a string.
2. **A role is kept apart from the others even when two share a value.** Bamboo fills the main button, today's done mark, and the check-in toast with one green. Another theme may split them without touching a layout.
3. **Text has a contrast of at least 4.5 to 1, and marks and borders at least 3 to 1,** in light and dark (`docs/UX.md`). Every pair a role is drawn on is listed under "Contrast", and a test holds them, so a changed value that falls under its floor fails it. What has no floor, and what is still under one, is named there too.
4. **Color is never the only sign.** Each state under "Marks" has a shape of its own, and a chosen control is filled where an unchosen one is outlined.
5. **The done color means done, and the main thing to do.** A check-in's toast takes it, since a toast takes the color of the mark it shows.
6. **Nothing scolds.** A miss, an empty day, a day off, and a mood below what counts are in grays. The delete color is never on a miss.
7. **Light and dark are each designed,** not one turned inside out. Each is checked against the contrast floors on its own.
8. **A drawing's colors are its own.** No control, border, or word takes one. A character's are roles like the rest. A background's, which may be many, aren't roles: they're kept in one place beside its drawing, each with a light and a dark value, and nothing else reads them. The color of small words right on the background is a role.

### Type

1. **Text styles only,** so every size follows the iPhone's text setting. No text has a fixed size (`docs/UX.md`). A bundled face is set relative to a text style, so it follows too.
2. **The theme's face is set once,** for the whole app, as a font design, not view by view. The titles' face is one shared style.
3. **Counts and dates use digits of one width,** so "10 of 14" doesn't shift as it changes.
4. **What the iPhone draws stays the iPhone's.** The alert, the time wheel, the calendar, the keyboard, menus, and the status bar keep SF Pro and take only the tint. The calendar takes it on the month's arrows, and on the chosen day only when that's today.

### Shape, Size, and Depth

1. **The system's components keep their own shape:** the grouped list's cards, sheets, the top bar's buttons, the tab bar, alerts, and menus. A theme styles what the app draws itself: the grid, the marks, the tiles, the buttons, the chips, the stepper, the toast, and the chart.
2. **Sizes that sit beside text grow with it:** a mark, the ring, the dot, a habit's picture, a cell, a button's height, a tile. The sizes are under "Sizes at the Three Text Sizes".
3. **Only what floats has a shadow:** the toast, the badge over a card, Finish Up, and the system's bars. A card has none.

### Motion

1. **What moves is listed under "Motion", and nothing else does for show:** a priority's stars, a check-in's celebration, and a habit's picture as it arrives.
2. **The background never moves,** and neither does a panda at rest. One hour's sky fades into the next.
3. **With Reduce Motion, things fade instead of moving,** or are simply there.

---

## Bamboo

A clear, full green on green-gray neutrals, under a sky that follows the hour. Green means done and the main thing to do, everywhere: today's mark, a past check, Check In, Save, a chosen day, and a check-in's toast. Everything not done is gray. Gold is for a priority, and for half the sparks after a check-in, and for nothing else. One brick red is for deleting and for errors. The panda keeps the owner company, and never says a thing the marks don't.

### Color Roles

The green is Clover in light and Young Bamboo in dark. In light it's two greens: a deeper one for words and lines that act, and a fuller one for what's filled. In dark they're one.

| Role | In code | Used for | Light | Dark |
| :---- | :---- | :---- | :---- | :---- |
| Page | `page` | Behind the cards and the forms, in every sheet, and what the sky fades to | `#EEF2EA` | `#0D120E` |
| Card | `card` | A card, a row, and a tile | `#FFFFFF` | `#182019` |
| Grid | `grid` | Behind the grid's rows | `#FFFFFF` | `#0D120E` |
| Text | `text` | Names, values, and a grade's letter | `#17211A` | `#E9F0E8` |
| Small text | `smallText` | Dates, counts, footers, a row's current choice, and the dots to the stops ahead | `#556259` | `#A2B0A4` |
| Small text on the sky | `skySmallText` | Small words right on the sky, and not on a card: "7 left today", "Now, 5 left", the other stops' names, the habits due next and the sign over them, the times of day under a habit's name, and the habit's name and count under All Check-Ins' title | `#525F56` | `#BFCBC1` |
| Hairline | `hairline` | Between rows, in the grid and in a card | `#DCE4DA` | `#2A352C` |
| Control border | `controlBorder` | An unchosen day, an unchosen value, a picture's dashed place, a stop still to come, and Finish Up before it's filled | `#748378` | `#6E7D71` |
| Weekend | `weekend` | A weekend's column on the grid, from its date down, and in Recent Days on details | `#EEF1F6` | `#1A2028` |
| Shaded day | `shadedDay` | Tuesday's and Thursday's columns, the same way | The text at 5 percent, or 9 with Increase Contrast | The text at 7 percent, or 11 with Increase Contrast |
| Not started | `notStarted` | The stripes on a day before a habit's first check-in | The text at 5.5 percent, or 11 with Increase Contrast | The same |
| Today's column | `todayColumn` | Today's cells, on the grid and on details | `#C3E8CA` | `#264127` |
| Today's date | `todayDate`, `onTodayDate` | The chip behind "Today" above its column, and the text on it | `#018429`, `#FFFFFF` on it | `#85DB85`, `#0A1A0B` on it |
| Tint | `AccentColor` | Text that acts, the selected tab, and the iPhone's own controls | `#016E21` | `#85DB85` |
| Main button | `mainButton`, `onMainButton` | Check In, Save, Add Habit, a chosen day, the stop you're in, and the text on them | `#018429`, `#FFFFFF` on it | `#85DB85`, `#0A1A0B` on it |
| Done, filled | `doneFilled`, `onDoneFilled` | Today's done mark, the day's answer among the tiles and the values, the badge after a check-in, and the mark on it | `#018429`, `#FFFFFF` on it | `#85DB85`, `#0A1A0B` on it |
| Done, drawn | `doneDrawn` | A past day's check, the chart's line, the line between the stops behind you, and half the sparks | `#018429` | `#85DB85` |
| Ring | `ring` | Today, when it's not done. What it says is in the tint, which has the same value | `#016E21` | `#85DB85` |
| Missed | `missed` | A miss's cross, and today's miss mark | `#556259` | `#A2B0A4` |
| Day off | `dayOff` | The Zs | `#728276`, or `#6E7D71` with Increase Contrast | `#7A887C`, or `#7C8B7F` with Increase Contrast |
| Low mood | `lowMood` | What's black in the face of a mood below what counts: its ears, its line, its eyes, and its mouth | `#758278`, or `#6E7D71` with Increase Contrast | `#7A887D`, or `#7C8B7F` with Increase Contrast |
| Low mood's face | `lowMoodFace` | What's cream in it: its head, and the light in its eyes | `#DFE0DF` | `#353D36` |
| Dot | `dot` | An empty past day | `#748378` | `#6E7D71`, or `#7C8B7F` with Increase Contrast |
| Check-in toast | `checkInToast`, `onCheckInToast` | Behind a check-in, a grade, or a mood, and the text on it | `#018429`, `#FFFFFF` on it | `#85DB85`, `#0A1A0B` on it |
| Miss toast | `missToast`, `onMissToast` | Behind a miss or a removal, and the text on it. Neutral | `#2B352D`, `#FFFFFF` on it | `#E9F0E8`, `#17211A` on it |
| Day off toast | `dayOffToast`, `onDayOffToast` | Behind a day off or a habit set aside, and the text on it | `#4B5A50`, `#FFFFFF` on it | `#B6C2B8`, `#17211A` on it |
| Delete and error | `delete`, `onDelete` | Delete Habit, Remove Reminder, Delete Check-Ins, an error's toast, and the text on it | `#8A2F1B`, `#FFFFFF` on it | `#FFB4A1`, `#3A0D03` on it |
| Delete, in a swipe | `deleteSwipe` | Behind a swipe's Remove or Delete, whose text the iPhone always draws in white | `#8A2F1B`, `#FFFFFF` on it | `#B8452D`, `#FFFFFF` on it |
| Chart fill | `chartFill` | Under the chart's line. It keeps the paler green today's column had | `#CEF3D1` | `#1E371E` |
| Priority | `priority` | Inside the stars of a priority that's done, what they throw out, and half the sparks | `#FFC531` | `#FFD35C` |
| Priority's edge | `priorityEdge` | The line of today's stars, hollow or filled | `#8A5C00` | `#FFD35C` |
| Past priority | `pastPriority` | The one star on a past day | `#748378` | `#6E7D71`, or `#7C8B7F` with Increase Contrast |
| Panda's black | `pandaBlack` | Its ears, limbs, eye patches, nose, and mouth, and the line around it | `#1F2421` | `#5E6B64` |
| Panda's cream | `pandaCream` | Its head and body, and the light in its eyes | `#FFFDF8` | `#F2EFE6` |
| Panda's blush | `pandaBlush` | Its cheeks | `#F3A69B` | `#E8958A` |
| Panda's bird | `pandaBird` | The red bird that keeps it company | `#E2533A` | `#F0745C` |

The four panda roles, the low mood's two, and the small text on the sky are new with this look. The panda's are in the catalog's `Panda` folder and the sky's in its `Sky` folder. In dark the panda's black is a gray-green, light enough that its ears don't sink into the page.

Today's column was chosen as the step halfway, to the eye, between the chart fill's green and a deeper band, which is the done color at 28 percent over the grid.

Four fills are mixed from roles, and aren't roles themselves:

| Fill | In code | Made of | Light | Dark |
| :---- | :---- | :---- | :---- | :---- |
| A tinted button's, and behind a stop that's done and a chosen picture | `tintedFill` | The tint at 14 percent, over a card | `#DBEBE0` | `#273A28` |
| A control's: the stepper, a segment, and what's pressed | `controlFill` | The text at 9 percent, see-through | `#EAEBEA` on a card | `#2B332C` on a card |
| The same, solid: "New", and a control that isn't on a card | `solidControlFill` | The text at 9 percent, over a card | `#EAEBEA` | `#2B332C` |
| Inside today's ring, with some of the day's share done | `partFill` | The tint at 23 percent, over a card | `#C5DECC` | `#314B32` |

All but the second are made over a card's color wherever they're drawn, so they're solid and hide what's behind them.

A habit's line on the grid is the grid's color at 60 percent, over the columns' fills, so they carry on faintly behind the name and today's column runs from top to bottom. With Reduce Transparency it's solid.

**The gray steps,** from the strongest: the text, then small text and a miss, then a day off, a face below what counts, and the dot, which are nearly one gray. A day off's and the face's are the faintest that keep 3 to 1 on every cell, today's column included, which is the hardest: a hair stronger than the dot in light, and a step stronger in dark.

**Four colors aren't the page's,** each changed as it was built to keep its floor:

| What | On the page | Now | Why |
| :---- | :---- | :---- | :---- |
| A day off | `#7A8A7E`, and `#748176` in dark | `#728276`, and `#7A887C` in dark | It was picked by the same rule before today's column got deeper, where it fell to 2.7 |
| What's black in a low mood's face | `#7F8D83`, and `#67766A` in dark | `#758278`, and `#7A887D` in dark | It fell to 2.6 and 2.3, on today's column and on its own face |
| Inside a ring with some of its share done | The tint at 24 percent | At 23 | "+1" on it was 4.4 in light |
| Small words on the sky | The small text color | A step stronger in both | It fell to 3.5 near the sun and the clouds in dark |

### Contrast

Every pair of roles the look puts together, with its ratio in light and in dark, worked out from the values above as WCAG 2 defines it. `ThemeContrastTests` holds the same pairs, each at its floor, in light, in dark, and in both again with Increase Contrast. Every one meets it. The closest are "+1" on its ring's fill in light, and a day off and a low mood on today's column.

**Text, at 4.5 to 1**

| Drawn | On | Light | Dark |
| :---- | :---- | :---- | :---- |
| Text | The grid | 16.55 | 16.30 |
| | A card | 16.55 | 14.37 |
| | The page | 14.60 | 16.30 |
| | A weekend | 14.62 | 14.12 |
| | Today's column | 12.39 | 9.69 |
| | A shaded day, on the grid | 15.02 | 14.00 |
| | A habit's line, over today's column | 14.77 | 13.79 |
| | A control's fill, on a card | 13.86 | 11.26 |
| | A control's fill, on the page | 12.26 | 13.27 |
| Small text | The grid | 6.41 | 8.36 |
| | A card | 6.41 | 7.37 |
| | The page | 5.65 | 8.36 |
| | A weekend | 5.66 | 7.25 |
| | A shaded day, on the grid | 5.81 | 7.18 |
| | A shaded day, on a card | 5.81 | 6.13 |
| | A habit's line, over today's column | 5.72 | 7.08 |
| | A control's solid fill, for "New" | 5.36 | 5.78 |
| The tint | The grid | 6.45 | 11.23 |
| | A card | 6.45 | 9.90 |
| | The page | 5.69 | 11.23 |
| | A tinted button's fill | 5.21 | 7.22 |
| The words in today's ring, in the tint | Today's column | 4.83 | 6.68 |
| | The ring's fill, with some of the day's share done | 4.50 | 5.71 |
| The text on it | The main button | 4.85 | 10.70 |
| | Today's date | 4.85 | 10.70 |
| | Done, filled: the day's answer among the tiles | 4.85 | 10.70 |
| | The check-in toast | 4.85 | 10.70 |
| | The miss toast | 12.73 | 14.26 |
| | The day off toast | 7.30 | 8.98 |
| | The delete color, on a button and an error's toast | 8.39 | 9.93 |
| White, as the iPhone draws it | A swipe's button | 8.39 | 5.35 |
| The delete color | A card | 8.39 | 9.76 |
| | A control's fill on a card, as Delete Habit is while it's pressed | 7.02 | 7.65 |

**Marks and borders, at 3 to 1**

| Drawn | On | Light | Dark |
| :---- | :---- | :---- | :---- |
| The mark on today's done mark | Done, filled | 4.85 | 10.70 |
| Done, filled | Today's column, as today's mark | 3.63 | 6.68 |
| | The page, as the day's answer among the tiles | 4.27 | 11.23 |
| A past check | The grid | 4.85 | 11.23 |
| | A weekend | 4.28 | 9.73 |
| | A shaded day, on the grid | 4.40 | 9.65 |
| | A card | 4.85 | 9.90 |
| The ring | Today's column | 4.83 | 6.68 |
| | A card, on Current Focus | 6.45 | 9.90 |
| | Its fill, with some of the day's share done | 4.50 | 5.71 |
| The face in a mood's ring, at 80 percent | Today's column | 3.41 | 4.91 |
| | A card | 4.25 | 6.80 |
| The mark on a toast's circle | The check-in toast's | 3.46 | 7.23 |
| The chart's line | The chart fill | 4.01 | 7.69 |
| The chart's target | The chart fill | 5.30 | 5.73 |
| A miss | The grid | 6.41 | 8.36 |
| | A weekend | 5.66 | 7.25 |
| | A shaded day, on the grid | 5.81 | 7.18 |
| | Today's column | 4.79 | 4.97 |
| The cross on today's miss mark | Missed | 6.41 | 8.36 |
| A control's border | A card | 3.99 | 3.84 |
| | The grid | 3.99 | 4.36 |
| | The page | 3.52 | 4.36 |
| A priority's edge | Today's column | 4.35 | 7.88 |
| | A card | 5.81 | 11.69 |
| A swipe's button | The page | 7.40 | 3.54 |
| A day off | The grid | 4.06 | 5.08 |
| | A weekend | 3.59 | 4.40 |
| | A shaded day, on the grid | 3.69 | 4.37 |
| | A card | 4.06 | 4.48 |
| | A shaded day, on a card | 3.69 | 3.72 |
| | Today's column | 3.04 | 3.02 |
| A face below what counts | The grid | 4.02 | 5.09 |
| | A weekend | 3.55 | 4.41 |
| | A shaded day, on the grid | 3.65 | 4.37 |
| | A card | 4.02 | 4.48 |
| | A shaded day, on a card | 3.65 | 3.73 |
| | Today's column | 3.01 | 3.02 |
| Its eyes and mouth | Its face | 3.04 | 3.02 |
| A dot | The grid | 3.99 | 4.36 |
| | A weekend | 3.53 | 3.77 |
| | A shaded day, on the grid | 3.62 | 3.74 |
| | A shaded day, on a card | 3.62 | 3.19 |
| A past priority's star | The grid | 3.99 | 4.36 |
| | A weekend | 3.53 | 3.77 |
| | A shaded day, on the grid | 3.62 | 3.74 |
| | A card | 3.99 | 3.84 |
| | A shaded day, on a card | 3.62 | 3.19 |

**With Increase Contrast,** the shades are stronger and four grays change, so these pairs have other ratios. The rest are as above.

| Drawn | On | Light | Dark |
| :---- | :---- | :---- | :---- |
| Text | A shaded day, on the grid | 13.86 | 12.53 |
| Small text | A shaded day, on the grid | 5.36 | 6.43 |
| | A shaded day, on a card | 5.36 | 5.44 |
| A past check | A shaded day, on the grid | 4.06 | 8.63 |
| A miss | A shaded day, on the grid | 5.36 | 6.43 |
| A day off | The grid | 4.34 | 5.28 |
| | A weekend | 3.84 | 4.57 |
| | A shaded day, on the grid | 3.64 | 4.05 |
| | A card | 4.34 | 4.65 |
| | A shaded day, on a card | 3.64 | 3.43 |
| | Today's column | 3.25 | 3.14 |
| A face below what counts | The grid | 4.34 | 5.28 |
| | A weekend | 3.84 | 4.57 |
| | A shaded day, on the grid | 3.64 | 4.05 |
| | A card | 4.34 | 4.65 |
| | A shaded day, on a card | 3.64 | 3.43 |
| | Today's column | 3.25 | 3.14 |
| Its eyes and mouth | Its face | 3.28 | 3.13 |
| A dot | The grid | 3.99 | 5.28 |
| | A weekend | 3.53 | 4.57 |
| | A shaded day, on the grid | 3.34 | 4.05 |
| | A shaded day, on a card | 3.34 | 3.43 |
| A past priority's star | The grid | 3.99 | 5.28 |
| | A weekend | 3.53 | 4.57 |
| | A shaded day, on the grid | 3.34 | 4.05 |
| | A card | 3.99 | 4.65 |
| | A shaded day, on a card | 3.34 | 3.43 |

**What has no floor**

* **The pale check in today's ring.** It's the tint at half strength, 2.1 on today's column in light and 2.9 in dark. The ring around it is the mark, and it's the ring that keeps the floor.
* **The gold.** It's too light to stand out on a light cell, so the stars' edge is what's held.
* **The stripes** before a first check-in, which are faint on purpose.
* **What's drawn only for show:** the panda, the sparks, and the sky.

**What the test doesn't hold, but is well over.** A mood's face in color stands out by its line in light, 11.8 or more on every cell, and by its cream in dark, 9.8 or more. Its eyes and mouth on it are 15.5 and 4.9. The mark on the other toasts' circles is 4.4 or more.

**On the sky.** Two tests draw each of the six skies on five sizes of iPhone, and hold the words right on it at 4.5 to 1 at the points behind them: `FocusContrastTests` for Current Focus, with a card and without one, and `SkyContrastTests` for All Habits, a habit's page, and All Check-Ins. They leave out the hardest one in a hundred, since the tip of a fir or a tree's edge may be behind a letter, but not for the habits named in what's next, which are held at every point. This is the lowest of the three hours and the five sizes, at the default text size:

| Words | In | Light | Dark |
| :---- | :---- | :---- | :---- |
| HabitPanda, in the title | Text | 11.3 | 8.0 |
| How many are left today, under it | Small text on the sky | 4.7 | 5.0 |
| The stop you're in, on Current Focus | Text | 12.1 | 6.9 |
| The count under it | Small text on the sky | 4.6 | 5.0 |
| The name of the stop before | Small text on the sky | 4.9 | 4.8 |
| The name of the stop after | Small text on the sky | 4.9 | 5.1 |
| What's next, on Current Focus | Text | 11.6 | 11.3 |
| The habits due then, under it | Small text on the sky | 4.7 | 7.7 |
| A habit's name, on its page | Text | 11.5 | 7.5 |
| Its times of day, under it | Small text on the sky | 4.8 | 5.0 |
| A heading between the cards | Text | 7.6 | 7.8 |

The tests hold more than the table has: All Habits' title and a habit's name in larger text, a name on two lines, yesterday's title and count, what Current Focus says in the list's place, and All Check-Ins' title, its months, and its words with no check-ins.

**The lines between the stops,** and the sign in what's next, are held at 3 to 1 by `FocusContrastTests`. The dots ahead are 4.46 in light and 3.81 in dark. The page drew them in the control border's color, where they were 2.8 and 2.0.

**Still under 3 to 1, and in no test:** two borders right on the sky, as the page drew them. A stop still to come has one that's 2.8 in light and 2.0 in dark, and Finish Up's is 1.8 and 2.7 against the hills. Both pass against their own fill, 3.99 and 3.84. The sign in the stop is in the small text color, and its name is under it, but at the accessibility sizes, where only the stop you're in has its name.

### The Sky

Four screens have a sky behind them, set with `skyBackground(_:horizon:isOpen:)`: All Habits, Current Focus, a habit's page, and All Check-Ins, which wasn't drawn and has it as a habit's page does, without the birds. Every sheet has the page's color: the forms, a day's options, and Reorder. So do Settings, Backup, and the screen for a store that won't open.

**Only the background follows the hour.** No mark, control, or word changes with it. There are three hours, each drawn for light and for dark:

| Hour | From | What it has |
| :---- | :---- | :---- |
| Morning | 5 AM | A low sun, long bars of cloud, two of them lit, and two small clouds |
| Afternoon | Noon | A higher sun, and six round clouds |
| Evening | 6 PM | A crescent moon, bars of cloud, and 14 to 17 stars, by screen, two or three of them with four points |

The times are the iPhone's clock where it is, and evening lasts until 5 AM. While a screen with a sky is up, one sky fades into the next as its hour comes, over 1.5 seconds. That's the only time it fades: after time away, on another tab or out of the app, and when the iPhone's clock or time zone changes, the right one is there at once. A habit's page has two birds as well, in the morning and the afternoon. No other screen does, since words or peaks are where they'd fly, and neither does a habit's page at the accessibility sizes, where its own words are.

**What's drawn, from the back,** on a phone 402 by 874. On another width only the land, the mist, and the long bars of cloud stretch sideways. The sun, the round clouds, the stars, and the trees keep their size and move with them. No shape is stretched in height. The stars and the birds hang from the top bar, and the sun or the moon, the clouds, and the peaks from the top edge of the grid or the first card. The hills lie along the foot of the screen, and the page's color between them takes up the difference. Where larger text or a longer name puts the first card lower, the sky's gradient still starts at the top and ends that much lower.

1. **The sky:** a gradient from its top color at 0, to its middle at 130, to its low color, mixed with the page's at 70 percent, at 300, to the page's color at 520.
2. **A breath of the horizon** low on the page, from 470 to 720: nothing, to the low color over the page's at 90 percent in light and 80 in dark, at 665, to nothing.
3. **The glow,** an ellipse 380 by 300 that fades from its middle to nothing, centered on the sun. In the evening it's the last light, centered at the right, 372 across, level with the foot of the strip below.
4. **The sun or the moon.** The morning's sun is 26 across in two halos, 42 and 60. The afternoon's is 29 in halos of 46 and 66. The halos are at 80 and 55 percent in light and 60 and 50 in dark. The moon is a crescent 33 across in one halo of 54, at 60 and 55 percent.
5. **The clouds, the stars, and on a habit's page the two birds,** in the first 240 points. A round cloud has its shaded side behind it, a little lower and to the right. The stars are 1.4 to 2.4 across, white at 95 percent in light and `#E8E6F6` at 80 in dark. Those with four points are 7 or 10 across, white in light and `#F1EEDC` at 70 to 90 percent in dark.
6. **The far peaks,** in a strip 150 high whose foot sits on the top edge of the grid or of the first card: three rows, the farthest first, with bars of mist between them, a rim of light on the slopes of the first two that face the sun, and a tree line with small firs along its last 9 points.
7. **The foot,** the last 300 points of the screen: the first two rows of peaks again, at 0.7 of their height, and in dark at 60 percent, then four low hills, each nearer and deeper, with mist between them and a few round trees and firs on their crests.

**With no grid and no card** nothing stands on the horizon: with no habits, with nothing left on Current Focus, and on All Check-Ins with none. The land then goes on down from the tree line in its color, and fades into mist over 90 points. The clouds and the stars stop at the horizon, so none is cut by the land.

| | Morning, light | Afternoon, light | Evening, light | Morning, dark | Afternoon, dark | Evening, dark |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| Sky, at the top | `#C7DEF6` | `#B9DBF8` | `#C9C8F0` | `#1B3A58` | `#17406A` | `#1C1C46` |
| Sky, middle | `#E1ECF8` | `#D9ECFA` | `#E2DDF4` | `#16293C` | `#132C47` | `#171A33` |
| Sky, low | `#E6F1EE` | `#E9F3F4` | `#F4E6EE` | `#1B2A2C` | `#13212A` | `#161825` |
| Glow | `#FFE282` at 75% | `#FFEEAA` at 70% | `#FFD6BE` at 50% | `#F2C14E` at 26% | `#F2CF73` at 20% | `#E8E6D4` at 16% |
| Sun, or the evening's moon | `#FFD45E` | `#FFD65C` | `#FFFDF2` | `#F1CF7E` | `#F2CF73` | `#ECE9D6` |
| Its halo | `#FFF0B8` | `#FFF3C4` | `#F6F1FB` | `#3A4A4C` | `#2E4660` | `#2A2B50` |
| Clouds | `#FFFFFF` at 92% | `#FFFFFF` at 95% | `#F6ECF6` at 90% | `#34506C` at 75% | `#2F5278` at 75% | `#2C2D5C` at 75% |
| A cloud's shaded side | `#DCE6F2` at 90% | `#D3E4F3` at 90% | `#D4CCEA` at 85% | `#22384F` at 80% | `#1F3A58` at 80% | `#212247` at 80% |
| A lit band of cloud | `#FFF4CF` | None | `#FFE9D8` | `#5A5F58` | None | `#3A3A6C` |
| Farthest peaks | `#DAE5F2` | `#D3E5F4` | `#E2E0F5` | `#1F384E` | `#1B395A` | `#27295A` |
| Middle peaks | `#D2E0EE` | `#CBE1EF` | `#DCDBF2` | `#1A3044` | `#17314E` | `#22234D` |
| Nearest peaks | `#CCDDEA` | `#C6DFE8` | `#D8D8F0` | `#16293A` | `#142A43` | `#1D1E42` |
| Rim of light on the first two | `#FFF8E4` | `#FFFFFF` | `#FBEBEE` | `#233C51` | `#1D3B5A` | `#303267` |
| Tree line and firs | `#B5CBDB` | `#A9CDD0` | `#B4B8DA` | `#0F1F2C` | `#0D1F33` | `#13142E` |
| Mist between them | `#FFFFFF` at 72% | `#FFFFFF` at 60% | `#FFFFFF` at 50% | `#9FB7C4` at 5% | `#8FAFC8` at 5% | `#8D90C4` at 5% |
| First hill | `#DCEAE6` | `#DDEBE2` | `#E1E2EC` | `#131D1E` | `#121C1B` | `#13161F` |
| Second hill | `#CFE3D8` | `#CCE3CF` | `#D3D8E6` | `#16231F` | `#15231D` | `#161A26` |
| Third hill | `#BDD8C6` | `#B7D8BC` | `#C1CADB` | `#1A2B22` | `#192C21` | `#1A202D` |
| Nearest hill | `#A9CBB4` | `#A1C9A8` | `#AFBBD0` | `#1F3427` | `#1E3526` | `#1F2735` |
| Trees on it | `#9DC2AB` | `#93BE9C` | `#A3B0C8` | `#243D2C` | `#233E2B` | `#252F40` |
| Birds | `#7C8FA6` | `#6F86A0` | None | `#6E87A0` | `#6B8AAB` | None |

The exact shapes are in `SkyShapes.swift`, taken from the settled drawing's source, `app-bg.js`.

**Where the sun and the moon are,** from the left of the screen and up from the foot of the strip of peaks:

| Screen | Morning | Afternoon | Evening |
| :---- | :---- | :---- | :---- |
| All Habits | 74, 44 up | 272, 34 up, its edge behind the buttons' glass | 82, 44 up |
| A habit's page, and All Check-Ins | 346, 40 up | The same | The same |
| Current Focus | None, since the stops have a sun and a moon of their own. The glow stays, centered at 74 | None. The glow is centered at 300 | None |

**How words stay readable on it**

1. The peaks are pale in light and deep in dark, so words can sit on all three rows. No words sit on the tree line.
2. The sun and the moon stand clear of the title, of the buttons, and of the panda. On a habit's page and All Check-Ins they're at the right, where words can't be read across them in dark. So on a phone 402 wide a habit's name, and a month's with its count, end 80 from that side and go on to another line. A habit's times of day, or a name with none under it, end 114 from it, before the panda. At the accessibility sizes the name has the page's width, 20 from each side, and is above the sun or the moon, not beside it.
3. All Habits' title is in the middle of the top bar at the default text size. The iPhone puts it beside Settings at the larger ones, so there it starts 26 farther in, past the morning's sun and the evening's moon.
4. A bird flies only in the open sky of a habit page's top bar, and at the accessibility sizes there are none. The stars are placed screen by screen, clear of the places words sit, of the status bar's clock and signs, and of the moon. `SkyStarsTests` holds each one to that, on six sizes of iPhone.
5. What's next on Current Focus is written on the first hill and the mist, which is why the peaks there are low.
6. Small words right on the sky are in its own small text color, a step stronger than the theme's, and are nowhere but in the places listed under "Contrast". A heading, in the text color, can pass over any of it as the page scrolls.

**It stays where it is as the page scrolls,** and the cards pass over it. On All Habits the grid covers it from the dates down through the last habit, and with few habits the foot shows under them. At the top bar, Current Focus, a habit's page, and All Check-Ins have the iPhone's own edge effect, which ends in a line. With its soft one, what passes under the bar can be read behind the title, most of all at the largest text. All Habits has none: its habits pass under the dates and stop at the bar's edge.

**The sky's colors aren't roles.** They're the table above, kept in one place beside the drawing, `SkyColors.swift`. The small text on it is one.

### Type

Rubik on titles and large numbers, and SF Rounded for everything else the app draws itself: names, headings, buttons, rows, and small print.

**Rubik** is bundled with the app, with its license (the SIL Open Font License). Only its Medium weight is used, 500 on its own scale, a weight lighter than the Semibold it was first drawn in, and its Bold with the iPhone's Bold Text on. It's 0.98 of its text style's size, so it looks the size SF Rounded would, and set 1 percent tighter. Its digits are one width.

| Style | Title or large number | Size | Weight | Tracking | Grows with |
| :---- | :---- | :---- | :---- | :---- | :---- |
| `.bar` | HabitPanda in the top bar, Add Habit and the other forms' titles, any other screen's title, and the stop you're in on Current Focus | 16.66 | Medium | -0.17 | Body |
| `.sheet` | The habit's name over a day's options, and a month's name over its days | 19.6 | Medium | -0.20 | Title 3 |
| `.page` | A habit's name on its own page, smaller when it would take a third line, to 20.58 at the least | 27.44 | Medium | -0.27 | Title |
| `.count` | The large count beside the chart, "4 of 5" | 27.44 | Medium | -0.27 | Title |
| `.message` | "No Habits Yet", and Current Focus's messages when nothing's left | 21.56 | Medium | -0.22 | Title 2 |
| `.entry` | The amount being typed in the day's options | 33.32 | Medium | -0.33 | Large Title |

The page drew `.bar`, `.page`, `.count`, and the name over a day's options. The messages, the amount being typed, a month's name, and the titles of the screens that weren't drawn follow the rule.

**A title is set with `titleStyle(_:)`, never with `.font` alone.** The root's rounded design would put the iPhone's own typeface in Rubik's place, and nothing would say so. The modifier takes that design off, and sets the size, the weight, and the tracking. A title at the start of a longer line would be set the same way, with a `TitleType`. None is now.

**SF Rounded**

| Text | Style | Weight |
| :---- | :---- | :---- |
| A habit's name on the grid and on Current Focus; a heading above a card; a button | Body | Semibold |
| A row, and what it holds | Body | Regular |
| A day's number above its column | Body | Semibold, and bold on today's chip |
| A grade's letter in a cell | Body | Regular |
| A grade's letter on a value button or a tile | Title 2 | Bold |
| A grade's letter in a row with its line | Title 3 | Bold, with the line in Subheadline |
| An amount on a past day's cell | Subheadline | Medium |
| An amount on a tile or a button, with its unit under it | Title 3, with the unit in Caption 2 | Bold, with the unit in medium |
| The unit beside the amount being typed | Title 3 | Regular, in the small text color |
| A chip, None among the pictures, Remove, and a tile's name | Subheadline | Semibold |
| The count after a month's name on All Check-Ins, in the text color as the name is | Subheadline | Regular |
| The line under a name: times of day, a reminder's days, progress on Current Focus, the date over a day's options | Subheadline | Regular |
| What the count beside the chart is of, and what's next on Current Focus | Subheadline | Regular, with "Evening is next:" in semibold and the text color |
| A toast: what happened, then the habit and the day, then Undo | Body, then Subheadline, then Subheadline | Bold, then regular, then bold and underlined |
| The weekday above a day's number, and progress at the end of a habit's line | Footnote | Regular, with the month and the count in semibold |
| "7 left today" under the title, "Now, 5 left" under the stop you're in, and "Meditate, 284" under All Check-Ins' title | Footnote | Regular |
| The names of the other stops, and Suggest One or Suggest Again | Footnote | Semibold |
| A footer, a note under a field, and the version | Footnote | Regular |
| "Today" on its chip | Caption | Bold |
| A week's count in a month | Subheadline | Semibold |
| A day's number, a weekday's letter, and "Week" in a month | Caption | Regular, with today's number in bold |
| The chart's labels | Caption | Regular, with the last day's count in semibold and the text color |
| The count beside a past day's check | Caption 2 | Bold |
| "+1 this week" on the grid | Caption 2 | Heavy, and in Caption on a habit's page |
| "New" after a habit's name | Caption 2 | Bold |
| What today's ring says | A third of the ring's width: 11 at the default, and 13 on Current Focus | Heavy |

* **Small print is in the small text color,** or right on the sky, in the sky's. Progress on the grid has its count in the text color, and the dates have their number and their month in it.
* **Counts and dates use digits of one width.**
* **A heading above a card isn't a title,** so it stays SF Rounded, a month's over its card of check-ins too. On a habit's page and on All Check-Ins it starts 32 from the side, which is 16 in from the card's.
* **The top bar's title** is drawn by the iPhone, and the root's rounded design doesn't reach it. A screen's title takes the title style from that screen, with a title toolbar item beside its navigation title, which still names the screen for VoiceOver and the back button.
* **The tab bar's labels** stay in SF Pro: the only setting is UIKit's, at a fixed size that doesn't follow the text size. So does the count on Current Focus's tab, in bold at 11, as large as Caption 2 is at the default.
* **Emoji stay where they're data:** a habit's picture, and a time of day's emoji. A mood is stored as its emoji and drawn as the panda's face. The app's own marks are SF Symbols, but for the Zs, which are drawn.

### Marks

A mark is drawn with a round-ended line about an eighth as thick as the mark is wide. Today's column fills its mark, so today stands out by shape as well as by its column's color.

| State | On a past day | On today |
| :---- | :---- | :---- |
| Done | A check, in done, drawn | A check on a filled disc, in done, filled |
| Done more than once | The same, with the count beside it, small and bold, in the text color. The two are centered together | The same. The disc stays in the middle, where its ring was, so a tap doesn't move it, and the count is in the room at its side |
| Some of the day's share done | A check, as above | The ring, filled inside, with "+1" still in it |
| Missed | A cross, in missed | A cross on a filled disc, in missed |
| A grade | Its letter, in the text color. One too low to count looks the same | Its letter on a filled disc, in done, filled |
| A mood | The panda's face, in gray when it's below what counts | The same, with no disc |
| A number | The amount, in the text color | The amount on a filled capsule, in done, filled, as high as today's disc and at least as wide. Its digits are bold, about half the disc's height, in the color of text on it |
| Day off | Two Zs, in day off | The same |
| Empty | A dot, in the dot's color | A ring, in the ring's color, with what a tap does inside |
| Before the first check-in | Stripes, unless it was a priority, whose star stands on the column alone | A ring, as for any empty today, or a day off's Zs on a weekday the habit skips |

#### Today's Ring Says What a Tap Does

The ring is 32 across on the grid and on a habit's page, with a line a tenth as thick, 3.2. On Current Focus it's 38, with a line of 3. What's in it is in the tint, by how the habit is tracked:

| Tracking | In the ring |
| :---- | :---- |
| Plain, at 7 a week or fewer, and pass or fail | A pale check, the tint at half strength, in a box half the ring's width |
| Plain, above 7 a week | `+1` |
| Grade | `A–F` |
| Mood | A round face with a smile, in a line, two thirds of the ring's width, at 80 percent |
| Number | The unit when it's short: `min` for minutes, `hr` for hours, and any other of three letters or fewer. `#` for a longer one, or none |

* **The pale check has no contrast floor.** The ring around it is the mark, and carries the floor. The check only hints at what a tap leaves there, and it has to stay clearly fainter than the check of a day that's done.
* **Some of the day's share done** keeps `+1` and fills the ring's inside with the tint at 23 percent. Once the day's share is done the ring becomes the filled disc with its check.
* **The page drew a number's ring only with "min".** The rest of that row was decided after it, in `docs/UX.md`.
* **In a month** the ring is empty, since its letters would be 9 points.
* **VoiceOver never reads what's in the ring.** It has the words in `docs/UX.md`.

#### A Day Off's Zs

Two Zs cut from paper: flat shapes with sharp corners, each end snipped on the slant of its diagonal, the second smaller and up to the right of the first. In a box of 24, filled in one color:

* the large one: `M3.4 11H12v1.9L5.6 18.7h6.8l-.8 1.9H2.6v-1.9L9 12.9H2.6z`
* the small one: `M14 4h5.8v1.6l-4 3.6h4.3l-.6 1.6h-6.1V9.2l4-3.6h-4z`

The box is a mark's size, 21. They're `DayOffMark`, used wherever a day off is: a cell, Day Off in the day's options, All Check-Ins, the day off toast, and the toast of a habit set aside.

#### A Mood's Face

Five faces of the panda, one for each mood, told apart by the ears and the whole head as much as by the mouth:

| Mood | The face |
| :---- | :---- |
| Great | Tilted, ears high, eyes shut in two arcs, an open laugh |
| Good | Ears up, round eyes, a smile |
| Okay | Ears up, half-shut eyes, a flat mouth, no blush |
| Bad | Ears low, sad eyes, a frown, no blush |
| Awful | Tilted, ears hanging, eyes squeezed shut, a wail, no blush |

A face is 28 across in a cell, on a tile, and on a value button, and 24 beside a line of words: in a row for a value and its line, and on All Check-Ins. **One below the lowest mood the habit counts is in gray:** its black and its line are the low mood's gray, its cream is the low mood's face, and it has no blush. A habit that counts any mood has none in gray. Neither has a face that's a button, on a tile or among the values, since gray would look like one that can't be chosen.

#### A Priority's Stars

They're added to any of the states above, and change none of them. They're drawn over the mark's edge and take no room.

| Where | Drawn as |
| :---- | :---- |
| Today, still to do | Three five-pointed stars in an arc over the ring's upper left shoulder, the middle one larger. Hollow, in a line of the priority's edge, 1.4 thick |
| Today, with its answer | The same three, filled with gold, with a thinner edge, 1.1 thick |
| A past day | The middle star alone, filled with past priority, up and to the left of the mark |

* **On today** the middle star is 12 across and the two beside it 9. Their middles are 16 left and 13 up, 21 left and 3 up, and 5 left and 17 up from the middle of a ring 32 across. They reach over the ring's line, and grow with the ring.
* **On a past day** the star is 8 across, 16 left and 14 up from the middle of the cell.
* **How they move** is under "Motion".

#### The Grid's Columns and Rows

* **The columns' fills** run from the dates through the last habit, behind each habit's line too, with square corners, in Recent Days as well: a weekend's has the weekend's fill, and Tuesday's and Thursday's are shaded, so a cell lines up with its date without lines between the days. The hairline between habits stays, and there's one along the grid's top edge.
* **A column is 50 wide,** and 50.25 on a phone 402 wide, so eight fill it and no sliver of the day before shows at the side. On the other sizes of iPhone part of a day shows, and the columns stay as drawn.
* **Today's column** has today's fill, and its date is "Today" over its number, in bold on a filled chip, 46 wide in the column's 50.
* **Before a habit's first check-in** each past day has the stripes, rising to the right, 3.5 wide every 8, laid over the whole row, so they line up from day to day and read as one block. They're on the grid, in Recent Days, and in By Month, over the column's fill. Today never has them, and neither does a day with a past priority's star, which they'd fade.
* **32 points above the grid,** between the top bar and the dates, show the sky, and give the panda room to rest on today. As the habits scroll, the dates rise over the panda, which stays where it is behind them, until the room has folded away. They then stay under the top bar.
* **Rows are closer past eight habits.** Up to eight, a habit's line is 44 high over a cell of 44. From nine, its line is 34 and the cell is still 44, so a habit takes 79 with its hairline in place of 89, and one more shows. The picture beside the name is 17 in place of 18. It's by how many habits there are, not how many fit.
* **"New"** is after the name of a habit never checked in, on the grid and on Current Focus: small text on a control's solid fill, with a corner of 7, 2 of room above and below and 6 at the sides, so it's 17 high, 8 after the name. On Current Focus it's under the name at the accessibility sizes.
* **An amount fits its cell.** From 1,000 it's in thousands, "8.4k", and from 10,000 with no decimal, "12k". Today's capsule hugs the number and stops 4 points short of the cell's width, and the number gets smaller before the capsule would outgrow it. The unit is never in a cell.
* **A pressed habit's line** takes a control's fill. A pressed cell takes it with a 2 point border in the tint, since the fill alone is faint on a shaded day. A day whose options are open keeps both, and its date has the border too.

**In a month on details** a day is its number over its mark, at 85 percent of the grid's size, stars included, with a hairline above each week. Today has today's fill, with the two lower corners rounded, and a bold number. A number is in the text color, or in the small text color for a day of the month before or after. A weekend has no fill, and no day is shaded (Q68). The days before the first check-in have the stripes, lined up from week to week. At the accessibility sizes the marks are the grid's size, one to a row.

**The same marks are used everywhere:** in Recent Days and By Month on details, on a tile in the day's options, beside a check-in on All Check-Ins, and in a toast. The day's answer among the tiles is a tile filled with done, filled, with a ring around it. Among the values on details it's a filled value button.

### The Panda

Storybook Cutout: a panda cut from paper, with a big forehead, its small face set low, flat shapes, one line around it, and a little red bird for company. Its exact shapes are in `Panda.swift`, one drawing for each pose, taken from the settled drawing's source, `pandas/bk.js`. Its colors are the four panda roles.

| Pose | Where | Size | How it sits |
| :---- | :---- | :---- | :---- |
| Its face | All Habits' title, after the name | 22 by 22 | 5 after the word |
| At rest, lying down | All Habits, on today | 68 by 45 | On the grid's top edge, at the right, over today's chip. The top of its box is empty, so its bird is just clear of the top bar |
| Standing, one arm out | Current Focus, beside what's next | 96 by 112 | 28 from the right edge, its feet 4 above Finish Up |
| Standing, the same | A New Habit, beside "Ready when you are" | 100 by 117 | 32 from the left edge, 34 under the last card. Its words are 16 to its right |
| Looking over an edge | A habit's page, over its first card | 76 by 38 | 22 in from the card's right side, behind the card, 2 below its top edge, so the card cuts it |
| Cheering, arms up | On the message after a check-in | 70 by 80, or 56 by 64 on a habit's page | In front of the message, its feet 6 below its top edge. See "Celebrating a Check-In" |
| A mood's faces | Wherever a mood is shown | 28, or 24 in a row | Under "Marks" |

* **It rests on All Habits, Current Focus, and A New Habit,** and only on a habit's page does it look over things. The choice said cards and buttons, and the page drew it over the first card alone, which is what's here.
* **It's never in Current Focus's top.** The three stops are all that's there.
* **On A New Habit** it's there once the habit can be saved and the keyboard is down, and not when editing one.
* **One place on a screen,** but for the cheering one, which joins it while a message shows. On Current Focus the one beside what's next steps aside for any message, since the message is over its place: it fades out, its room kept, and comes back as the message goes.
* **On All Habits it goes with today's column** when the days scroll sideways, since it's resting on it.
* **It isn't on Settings, Backup, Reorder, All Check-Ins, a day's options, or a reminder's form.**
* **It's never tapped, and VoiceOver skips it,** apart from a mood's face, which is read as its word. It doesn't grow with the text, apart from a mood's face, which does. At the accessibility sizes the words need its room, so only the one at rest on today stays.
* **The panda in the app icon and on the launch screen** is another drawing, under "App Icon", and stays as it is.
* A sixth face, asleep, was drawn with the rest and isn't used.

### Current Focus's Three Stops

The time of day at the top is a line with three stops, in place of a title in the top bar. The list's card starts 11 under the names, which is 40 under the top bar at the default text size. The stops stay put, and the card scrolls under them, cut off at the tree line where it starts. At the accessibility sizes they scroll with the page, and once the name of the stop you're in has gone under the bar, the bar's own title takes its place.

| Stop | Drawn as | Its name |
| :---- | :---- | :---- |
| Behind you | A disc 34 across in the tinted button's fill, with its sign in the tint, and a small done mark, 16 across with an edge in the page's color, at its lower right | Footnote, in semibold, in the sky's small text color |
| The one you're in | A disc 40 across in the main button's color, with its sign in the color of text on it, and a halo 4 wide in the same color at 22 percent | In the title style `.bar`, with "Now, 5 left" under it in Footnote, in the sky's small text color |
| Still to come | A disc 34 across in the card's color, with a control border and its sign in the small text color | As the first |

* **The line** is 3 thick and runs between the discs, with a gap at each end. The gap is 4, from a disc or its halo. Behind you it's solid, in done, drawn. Ahead it's dotted, in the small text color, since the control border's, which the page drew, is under 3 to 1 on the sky.
* **The signs** are a sun coming up, a sun, and a moon, drawn flat: 19 across, and 23 in the stop you're in. They're drawn for a time of day whose emoji is the one Morning, Afternoon, or Evening came with. Any other emoji is shown itself, in the sign's place.
* **The outer two are centered 62 from the sides,** and the middle one in the middle. The page drew the afternoon, with one stop behind and one ahead. In the morning the first stop is the one marked, and in the evening the last, each in its own place. How many show with more or fewer than three times of day, while wrapping up yesterday, and once the day is finished is in `docs/UX.md`.
* **As the text grows** the discs and signs grow with it, to twice their size at most, so three stay in one row. At the accessibility sizes the signs alone are in that row. The name of the stop you're in and its count are under them, across the page, 16 from the sides, and the other stops have no names.
* **A finished stop is a button,** and looks as it did before it was one: its check says that it's behind you. Pressed, it has a control's fill over its disc, 6 past it all around. What a finger can tap is in front of the top bar, which would take the taps on what's over it.
* **What's next** is above Finish Up, 32 from the left: its time of day's sign, 17 across, before "Evening is next:" in the text color, and the habits under it in the sky's small text color, as the sign is. It ends 64 above the panda's feet, clear of the trees on the hills, and more words go up from there. At the accessibility sizes it has the page's width, 16 from the sides, and no panda. On the day's last time of day there are no words, and the panda is there alone.

### A Habit's Picture

An emoji, in front of the habit's name, with no tile behind it. It's optional.

| Where | Size | Room after it |
| :---- | :---- | :---- |
| All Habits, and Reorder | 18, or 17 with nine habits or more | 7 |
| Current Focus | 26 | 12 |
| Over a day's options, in front of the name and the date | 30 | 10 |
| On a habit's page, in front of the name and its times of day | 34 | 12 |
| In the form, in the name's field | 24 | Under "In the Form" |

* **By text size,** it keeps its proportion to the words beside it. At the accessibility sizes it's no larger than the body text on any screen, and it's above the name on Current Focus, on a habit's page, and over a day's options, so the name has the width. On Current Focus the picture and the ring share a line there, as high as a row's least height, over the name, and the line is there without a picture too. In Reorder it's at the start of the name's first line. Only on All Habits is it still beside the name.
* **A habit with no picture keeps the picture's room on the lists,** so every name starts on one line: All Habits, Current Focus, and Reorder. The room is as wide as an emoji, about 1.2 times its size. At the accessibility sizes only All Habits keeps it. Where the habit is alone, on its page and over a day's options, the name moves over.
* **VoiceOver reads the name without it.**

#### In the Form

The picture is at the start of the name's field, as a button as high as the field's first line with its room, 52 at the default size, 64 at the largest standard, and 88 at the largest accessibility size, and at least 44 wide, with two small arrows, up and down, after it, and a hairline 26 high between it and the name. The arrows are in a space 13 wide, in the control border's color, and are the form's own sign that a tap offers others.

* **Until there's a picture** its place is a dashed outline: 26 square with a corner of 9, in the control border's color, 1.5 thick, with the same arrows and the same spacing, so nothing moves as a picture comes.
* **The line under the field** says where the picture came from, in Footnote, in the small text color, 7 under it. After a choice by hand it has "Suggest Again", or "Suggest One" when none was suggested yet, a text button in the tint, with a 44 high target: 8 after the line, or under it when both don't fit, and always under it at the accessibility sizes. The line keeps the room of the tallest it can be, so nothing below it moves as it changes.
* **It pops in:** see "Motion". One picture taking another's place pops in too.
* **A tap opens the tray,** in place of the line under the field, 8 under it: four pictures for this name, None, and a button for any emoji, in one line, 6 apart, and in two at the accessibility sizes, the pictures over the other two. It closes when one is picked.

| In the tray | Drawn as |
| :---- | :---- |
| A picture | 25, in the middle of a square of 44 with a corner of 14, and no fill |
| The one that's chosen | The same, in the tinted button's fill, with an edge in the tint, 2.5 thick |
| None | A capsule 44 high with a control border, as wide as the room left |
| Any emoji | A circle of 44 in a control's solid fill, with a round smiling face half as wide, 22, in the text color. It isn't there while the iPhone's emoji keyboard is off, and None takes its room |

### Buttons and Controls

| Control | Drawn as |
| :---- | :---- |
| The main button: Check In, Add Habit, and Finish Up or End the Day once nothing is left | A capsule filled with the main button's color, 50 high |
| The second button: Day Options, Change, Remove Check-In on details, Remove in the day's options, and All Habits once the day is finished | A capsule in the tinted button's fill, with its words in the tint |
| Finish Up, or End the Day, while habits are left | A capsule in the card's color with a control border, floating 10 above the tab bar with a shadow. The list ends at the button's middle, so nothing shows between it and the tab bar |
| A text button: Add Reminder, Add a Why, Check In by Itself, Change in Settings, Suggest One, Suggest Again | The tint, in semibold, with a 44 high target |
| Save, in a form's top bar | The system's round button, filled with the main button's color, with a check in the color of text on it |
| The other top bar buttons, and the tab bar | The system's, with the tint on the selected tab. Current Focus's tab has a badge with how many are left there, in the main button's color, with the text on it |
| A day's chip, and a time of day's, on the forms | A capsule 44 high: a control border when unchosen, filled with the main button's color when chosen. Seven days fit a line at the default text size, as circles, and take two at the largest standard size |
| The stepper, on the habit form | A capsule in a control's fill, its halves 50 × 44 with a line between them, and larger with the text. The system's is smaller, and stays small |
| A switch: Show in Reminders | The system's, filled with the main button's color when on. Its knob is the system's white in dark too |
| A step back or forward in time, on the chart and in a month | A chevron in the text color on a circle of a control's fill, 34 across with a 44 square to touch, and at most 60 across as the text grows |
| A value button, on details | A rounded rectangle with a control border; today's is filled with done, filled |
| A tile, in the day's options | A rounded rectangle in the card's color with a hairline border, 86 high |
| Make Priority and Remove Priority, in today's options | A tile across the sheet, as Day Off is for a grade, with a star or a struck-out star in the text color |
| A quick amount, in the day's options and on details | A tile, or on details a value button, with the amount over its unit. The day's amount is the filled one. Other Amount is a tile across the sheet, under them |
| The amount field, in the day's options | A rounded rectangle in the card's color, as high as a tile, with the number pad already up, and Save, a main button, under it |
| A number habit's target, on the habit form | Two chips, A Weekly Total and An Amount a Day, over the amount typed in place, with "or more" or "or fewer" beside it on a capsule in a control's fill that opens a menu |
| A value with its line, in the day's options and on details | A tile as a row, at least as high as a grid cell, in the same border and fill: the letter or face at the leading edge, and the line beside it |
| The picture's button, and its tray | Under "A Habit's Picture" |
| Delete Habit, Remove Reminder, Remove Why, and Stop Checking In by Itself | A row of its own, with its words in the delete color, in semibold |
| Delete Check-Ins' button | Filled with the delete color |
| A swipe's Remove or Delete | The system's, filled with the swipe's delete color. The iPhone draws its text in white and takes no other color |
| A segmented control, the time wheel, and an alert | The system's, with the tint |
| The calendar, in Delete Check-Ins | The system's, with the month's arrows in the tint. The chosen day is the iPhone's own black disc, white in dark, unless it's today, which is in the tint. iOS 27.3 draws it so in any app, and there's no public way to change it |

**On the forms,** chips, the seven days, and the quick amounts start 16 in from the card's side, where the rows' words do. On a phone 375 wide the seven days start 3 in, since they don't fit a line otherwise.

**Two buttons in a row on a habit's page** are 10 apart and as tall as each other, with their words on one line. Each is half the row, or, where one's words need more than that, as wide as its words with what's left shared out. One goes under the other when even that doesn't fit, and always at the accessibility sizes.

Save, a chosen day, and the day's answer are all filled green. They're told apart by where they are and by their shape.

### Corners, Lines, and Shadows

As drawn at the default text size, in points.

| What | Corner |
| :---- | :---- |
| A card | The grouped list's own, drawn at 26. A row swiped aside on All Check-Ins has it too, at its trailing end |
| A sheet | The system's, drawn at 38 |
| A button and a chip | A capsule |
| A tile, and a toast | 20. A toast is 28 at the accessibility sizes |
| A value button | 16 |
| A picture in the tray | 14 |
| The chip behind "Today", and a picture's dashed place | 9. On the Recent Days card the chip has 8 more of room above it, clear of the card's corner |
| "+1 this week" | 8 |

| What floats | Shadow, in light and dark alike |
| :---- | :---- |
| The toast | `#0A1E10` at 26 percent, 8 down, with a blur of 22, and a faint edge, 1 thick, in the text color at 8 percent |
| Finish Up | `#17211A` at 14 percent, 8 down, with a blur of 20 |
| "+1 this week" over a card | `#0A1E10` at 18 percent, 2 down, with a blur of 6. On the grid it has none |

A blur here is the drawing's, in CSS. SwiftUI's shadow radius is half of it.

* **A hairline** is 1 thick. **A control's border** is 1.5.
* **The chart:** its line is 2.4 thick, in done, drawn, over the chart fill. The target is a dashed line in the small text color. The last point is a dot with an edge in the card's color. The last value is 4 over its dot, or 2 over the target's line where the line would go through it. Its labels are captions in the small text color.

### Toasts

A toast is a card in the color of what it shows (`docs/UX.md`). It's the message after a check-in, and everything else the app has to say.

**Its place** is 16 from each side, as wide as a card, and centered, on every screen. It's 30 above the tab bar. On Current Focus it's 8 above Finish Up, which stays in reach, and below the words of what's next. As the day's last habit is answered the button goes, and the toast stays where it was, so Undo doesn't move from under a finger. In a sheet it's 16 above the foot, or above the keyboard while that's up. It's 60 high with two lines. It's never cut short to show today's column, and it covers what's behind it while it shows. In it, from the left: the mark, 12 in; the words, 10 after it; and Undo at the end.

| After | Toast | Its mark |
| :---- | :---- | :---- |
| A check-in, a grade, a mood, or an amount | Check-in toast | The check, the letter, or the panda's face, gray for a mood too low to count. The face keeps its light colors in dark, where this toast is pale. An amount has the check |
| A miss, or a removal | Miss toast | The cross |
| A day off | Day off toast | The Zs |
| Something else done: a backup, Finish Up, or a time of day that's cleared | Check-in toast | The check |
| Something else removed or deleted: a reminder, a backup copy, or several check-ins | Miss toast | The cross |
| Going back to a finished time of day | Miss toast | An arrow turning back |
| An error | Delete and error | A warning sign |

The mark is on a circle of the toast's text color at 20 percent, 32 across, as today's ring is. Undo is bold and underlined, with a 44 high target; an error has Close in its place. At the accessibility text sizes the words go under the mark and Undo, so they have the toast's width.

**A cleared time of day's toast** has its habits' marks between its two lines, drawn as today's are on Current Focus: a filled disc, a ring with part of the day's share, a face, a letter, a cross, or the Zs. They're on a strip in the card's color, since a done disc is the toast's own green, with the strip's corner around the end discs. A disc is 26 across, 8 from the next, with 6 of the strip around it and 4 above and below the strip. The strip is as wide as its marks, and goes on to another line when they don't fit. A ring there says nothing, since a tap on it does nothing. The marks grow as far as the first accessibility size.

### Celebrating a Check-In

Four things happen when a check-in lands, at once: today's mark fills, sparks fly from it, a badge says what it added, and the panda cheers on the message.

| Piece | On the grid | On a habit's page |
| :---- | :---- | :---- |
| The mark | Today's ring becomes the filled mark | The ring beside what today holds does |
| The sparks | Six four-pointed sparks around it, three in gold and three in done, drawn | The same, 0.72 as far out |
| The badge: "+1 this week", `WeekTag` | On the habit's line, 7 before its times of day. Done, filled, with the text on it, a corner of 8, 3 of room above and below and 7 at the sides, turned 3 degrees to the left. Its words are 11 at the default size, in lines 1.1 times as high | Over the upper right corner of the Last 7 Days card, 9 above its top edge and 10 in from its side, with its words at 12, 4 of room above and below and 8 at the sides, and a shadow |
| The panda, cheering | Standing on the message's top edge, 70 by 80, 112 in from its right side | 56 by 64, 4 in from its right side, clear of the count's words |

Where the sparks end, from the middle of the ring on the grid:

| Spark | Across | Down | Size |
| :---- | :---- | :---- | :---- |
| Gold | 22 left | 14 up | 11 |
| Gold | 13 right | 23 up | 8 |
| Gold | 19 left | 29 down | 9 |
| Done | 29 left | 9 down | 8 |
| Done | 8 left | 25 up | 9 |
| Done | 8 right | 31 down | 8 |

* **Which check-ins have one,** and what the badge says, are in `docs/UX.md` under "The Celebration".
* **For a past day** the sparks fly from that day's mark. A habit's page can show today three times, in its card, among the recent days, and in the month, and only the mark that was tapped has them.
* **In Recent Days** the sparks are smaller too, about 0.8 times as large at the default text size, since the strip ends with its cells and the card's foot would cut them. In a month they're 0.85 times as large, as its marks are.
* **The badge takes no room,** so a check-in moves nothing. Beside a name too long to share the line with it, it hangs under the name, from 2 above the foot of the line, over the top of the days and clear of their marks. It's drawn over whatever the days show. At the accessibility sizes it's at the lower right of the habit's line.
* **The badge grows with the text** as far as the first accessibility size. Past that it would be as large as what it's beside.
* **On Current Focus** the sparks are around the row's ring, the same size and 1.2 times as far out, and the panda stands 25 in from the message's right side, where the one beside what's next stood. While the list goes on under the message it's 112 in, as on the grid, clear of the rings. The badge is 8 after the row's progress, or under it where there's too little room.
* **A priority's own stars** fly in place of the sparks.
* **Undo takes it all away** with the message, and so do closing it and the next check-in.

The page drew the grid and a habit's page, after a grade that counts. The points above are for what it didn't draw.

### Motion

Only the picture's was settled in time. The celebration was judged as a still, so its times were taken from what the app already did, and are still to be judged on the iPhone. All of it is built.

| What | How it moves | Time |
| :---- | :---- | :---- |
| A habit's picture, in the form | It grows from 35 percent of its size to a little past full and settles, as it fades in | 0.42 seconds, on the curve (0.3, 1.6, 0.5, 1) |
| Today's mark, as a check-in lands | The same | The same |
| The sparks | From the middle of the mark out to their places, growing from a fifth of their size, then fading | 0.8 seconds, a little over half of it on the way out |
| The badge | As the picture does, 0.1 seconds after the mark | 0.42 seconds. It stays as long as the message, and on Current Focus until the row leaves, and fades out in 0.2 |
| The message | Up from below, with a spring, and fading in | It stays 4.5 seconds. An error stays until it's closed |
| The panda on it | It comes up with the message and leaves with it | The same |
| The panda beside what's next, on Current Focus | It fades out as a message comes, and back in as it goes | 0.2 seconds |
| The panda on the message, on Current Focus, as its place changes | It fades from one place to the other | 0.2 seconds |
| A priority's stars, as one is set | They spring in one after another, and five small sparkles leave the middle one | 0.8 seconds |
| The same, as it's done | They spring in filled, the mark swells and settles, and twelve stars and sparkles fly out over the cells beside it | 0.8 seconds |

Set off in the day's options, a priority's stars, and a celebration with its message, wait 0.3 seconds for the sheet to close.

**With Reduce Motion** the picture and the mark are simply there. No sparks fly. The badge, the message, and the panda fade in and out in place, and new stars fade in.

### Sizes at the Three Text Sizes

In points. The first column is as drawn. The rest grow with the text: the text sizes are the iPhone's own for each style, and between two sizes here a size follows the body text's size in proportion. A cell is never under 44 either way.

| | Default | Largest standard | Largest accessibility |
| :---- | :---- | :---- | :---- |
| Body text | 17 | 23 | 53 |
| A grid cell, wide by high | 50 by 44 | 67 by 54 | 134 by 88 |
| A habit's line, past eight habits | 34 | 44 | As tall as its two lines |
| A mark, and a day off's Zs | 21 | 27 | 54 |
| A mood's face | 28 | 36 | 72 |
| The same, beside a line of words | 24 | 31 | 62 |
| Today's ring and disc | 32 | 41 | 72 |
| The same, on Current Focus | 38 | 49 | 86 |
| The same, in a cleared toast | 26 | 33 | As at the first accessibility size |
| A dot | 5 | 6 | 10 |
| A priority's middle star, across | 12 | 15 | 27 |
| A habit's picture on the grid | 18 | 24 | 53 |
| A habit's picture on Current Focus | 26 | 35 | 53 |
| A button's height | 50 | 60 | 88 |
| A row's least height | 52 | 64 | 88 |
| A row's least height on Current Focus | 64 | 78 | 102 |
| A stop on Current Focus, and the one you're in | 34, and 40 | 46, and 54 | 68, and 80 |
| A tile's height | 86 | 104 | 88, as a row |
| The room above the grid | 32 | 32 | 32 |

The ring, the face, the star, the picture, the closer line, and Current Focus's row weren't drawn past the default size. The ring is held to 72 at the largest, so it and its stars stay in a cell 88 high.

A closer habit's line is the one control under 44 high. It opens the habit's page, and the cells under it, which check in, keep their 44.

### App Icon

Today's icon, redrawn: the panda's face in a black outline, with a check box over its lower right corner, on a pale green. The outline, the cat's mouth, and the box are what make it the icon the App Store app has, so they stay. The face is new: round ears, tilted eye patches with round eyes, and an oval nose.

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

Everything here is built unless it says it isn't. These are the choices the page didn't settle, still to be seen or agreed to on the iPhone.

1. **Two borders on the sky under 3 to 1:** a stop's that's still to come, and Finish Up's. Their numbers are under "Contrast". The dots to the stops ahead were the third, and are now in the small text color, which passes.
2. **The celebration in time,** and on Current Focus and for a past day. It's built with the times under "Motion", and was only ever drawn as a still, on the grid and a habit's page.
3. **When each hour starts.** It's built as 5 AM, noon, and 6 PM. The page didn't say.
4. **The sky as the page scrolls, under few habits, on All Check-Ins, and with no grid or card.** The page was a still, with nine habits. Here it stays in place, its foot shows under the last habit, and with nothing on the horizon the land fades into mist.
5. **The panda as the grid scrolls.** Here it goes with today's column as the days scroll sideways, and the dates rise over it as the habits scroll.
6. **The panda over a button on a habit's page.** The choice said cards and buttons, and the page drew the first card alone, which is what's built. Over a button it would be 60 by 30.
7. **A number habit's ring** with a unit longer than three letters, or none. It's built as "#".
8. **Current Focus's stops** in the morning, in the evening, when wrapping up yesterday, and with times of day the owner has added, renamed, or removed. They're built as `docs/UX.md` says. So is a finished stop as a button, which nothing but its check shows, and the marks on a cleared time of day's toast, which weren't drawn.
9. **The larger text sizes.** None of the new look was drawn at them, so every size past the default is worked out from the drawn one, and so is what moves at the accessibility sizes: the picture above the name, the stops without their names, and the pandas that step aside.
10. **The screens that weren't drawn:** All Check-Ins, Settings, Backup, Reorder, a reminder's form, By Month, and a day's options with tiles. They have the new colors, the title style, and the marks. All Check-Ins has the sky as well, and the others have the page's color, but for By Month, which is a card on a habit's page.
11. **"Suggest Again"** was decided after the page, and wasn't drawn. It's built as "In the Form" says.
12. **"New" and the count on Current Focus's tab.** They were in every drawing, though no question asked about them, and are built.
13. **The colors on the iPhone itself,** in bright light and in a dark room. They've only been judged on a Mac's screen.
14. **The icon's dark, tinted, and clear looks,** on the iPhone's Home Screen and in Settings' list, where it's 29 points and the face is small. A drawing with the eye patches, eyes, nose, and mouth a seventh larger was made for that size and not chosen. Built: all six looks were judged in Icon Composer's own renderer, and the default look on the simulator's Home Screen. They're still to be seen on the iPhone.

Settled in the first build, and still so: the tab bar's labels stay in SF Pro. The launch screen is the icon's panda, with its check box, in the middle of the grid's color, with no name under it.

## What Changes from the App as It Is

All of it is built.

1. The green becomes Clover in light and Young Bamboo in dark. Every neutral but a day off's gray stays, and three are new: a low mood's two, and the small text on the sky.
2. The sky of the hour comes in behind All Habits, Current Focus, a habit's page, and All Check-Ins.
3. Titles and large numbers become Rubik. A toast's words, the weekdays, and the progress on a habit's line each go up a step in size.
4. Today's column gets deeper, and its ring larger, with what a tap does inside.
5. A day off becomes two cut-paper Zs in place of the system's three. In light its gray is nearly the one before, and in dark a hair fainter.
6. A mood is the panda's face in place of its emoji, in gray when it's below what counts.
7. The panda comes in, in five poses, and its face takes the emoji's place in the title.
8. Current Focus's title becomes three stops, and its tab has a count.
9. A habit has a picture, beside its name everywhere and in the form, and a "New" tag until its first check-in.
10. The toast is one width on every screen, and a check-in is celebrated.
11. The grid starts 32 points lower, and its rows are closer past eight habits.
12. The stripes before a first check-in go from 4 percent to 5.5.
