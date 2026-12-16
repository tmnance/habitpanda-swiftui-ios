# HabitPanda UX: Screens and Flows

**Status:** agreed by the owner on 2026-12-15. Nothing here is built unless it says "as now".

**What this covers:** which screens exist, what each is for, what each must always show, and how many taps each task may take. It says what the app should do after the look and feel pass, not how it looks. Where that differs from the app as it is, the change is listed under "What Changes from the App as It Is".

**Evidence:** the screens as they are, from `make screens` at e87a187 (light, dark, and the largest text), and the code at that commit.

---

## Decisions

The owner took every recommendation on 2026-12-15, and the rest of this file follows them. Q1 to Q11 came before this file and are built into it. Q17 to Q20 came from judging the grid's wireframes, the same day, and Q21 from the owner's use of the app.

| # | Question | Decided | Not chosen |
| :---- | :---- | :---- | :---- |
| **Q12** | Should checking in work the same way everywhere? | Yes. The grid's rule (a tap checks in, with Undo) also holds on Current Focus and habit details, and both open the grid's day options for anything else. It takes Current Focus from 2 taps a habit to 1 | Keep the Check In! menu on those two screens (flows 1 to 4) |
| **Q13** | How is habit details organized? | One scrolling page with no tabs: today, progress, recent days, reminders, then Delete Habit at the end. Delete is then on the page itself, not behind Edit and not under the chart. The full check-in history opens from it | Keep three tabs and fix what's in them (Habit Details, flows 6 to 8) |
| **Q14** | Should progress show beside the target? | Yes, on the grid, Current Focus, and details: "4 of 5" for the last 7 days, where the first two now show only "5x/wk". This is the one new thing in this file. The grid already loads the days it needs; Current Focus has to load five more | The target alone, as now |
| **Q15** | Should About become Settings? | Yes: the same place and the same contents, under a gear. Backup is in there, and nobody looks for a backup under About | Keep About |
| **Q16** | One name for a day off? | "Day Off" everywhere. Now the same thing is "Snooze for today" in two menus, "Day off" in the day's options, and "Day off 💤 (override)" in the history | Keep "Snooze for Today" for today's |
| **Q17** | Should the grid say how many habits are left today? | Yes, as "7 left today". It counts as Current Focus does: nothing recorded today, on a day the habit is active, and out of its cooldown | Only the marks in today's column |
| **Q18** | How do an empty past day and a day before the first check-in look? | A dot, and nothing at all. A habit's history starts where its dots start | Blank, and stripes, as now |
| **Q19** | What does progress say past the target? | The real count: "8 of 7" | Stop at "7 of 7" |
| **Q20** | What is a target for a grade or mood habit? | Still times a week, plus an optional lowest value that counts: "5 a week, B or better", or "Good or better" for a mood. A lower one is recorded but doesn't count toward the target | An average grade over the last 7 days |
| **Q21** | Can a day hold several check-ins? | Only for a plain habit, where doing it twice is real. A grade, a mood, or a pass or miss is the day's one answer: a new one replaces it, with Undo | Several for every type, as now |

---

## What the Design Has to Serve

* **Checking in is the app.** It happens several times a day, in seconds, often with one hand. Everything else is rare.
* **Two questions bring the owner to the app:** "What's left to do now?" (Current Focus) and "How am I doing?" (the grid). Each is answered without a tap.
* **A wrong tap costs one tap.** Checking in never asks first, so it always offers Undo.
* **Nothing is found only by holding.** A hold is a shortcut, and the same action is also somewhere visible.
* **Nothing scolds.** A missed day, a low week, and an empty day are stated, not judged.

Settled earlier and not reopened here: what a tap and a hold on a grid cell do, several check-ins a day, Current Focus as a manual walk through the time windows, the grid's sideways scroll, and the rule that a delete either asks first or offers Undo.

---

## Navigation Map

Two tabs. Forms are sheets that swipe down.

```
All Habits ─┬─ Day options (sheet)                tap a past day, or a graded habit's today; hold any day
            ├─ Habit actions (menu)               hold a habit's name
            ├─ Habit details ─┬─ Day options (sheet)
            │                 ├─ All check-ins ── Delete check-ins through a date (sheet)
            │                 ├─ Reminder (sheet)
            │                 └─ Edit Habit (sheet)
            ├─ Add Habit (sheet)
            ├─ Reorder Habits (sheet)
            └─ Settings ─┬─ Backup
                         └─ Admin (debug builds)

Current Focus ─┬─ Day options (sheet)
               └─ Habit details (pushed on this tab)

A tapped reminder ──► Habit details on All Habits, from anywhere. A form being filled in stays open over it.
```

---

## Screens

Each screen also follows "Rules for Every Screen" below, which hold the touch targets, large text, and VoiceOver. Only what's particular to a screen is repeated here.

### All Habits (the Grid)

**For:** seeing how every habit is going, and checking in today.

**Always shows, at every text size and scroll position**
* The habit's name, on every row.
* Today's column, when the screen opens, and which column is today.
* The date of every column, pinned while the rows scroll.
* What each visible day holds, without opening it.
* Add Habit.

**Arrangement:** chosen by the owner from six wireframes on 2026-12-15 (Name Above).
* Each habit is two lines: its name on a line of its own, above a full-width strip of days.
* The name starts at the left edge. Its time windows and progress ("4 of 5") are at the right end of the same line. The line stays in view while the days scroll sideways.
* Days run from the oldest to today, at the right edge. At the default text size 8 show. Today scrolls away with the rest.
* The name is at least 44 high, like the cells, and takes a second line when it needs one.
* Habits are in the owner's order, with no sections.
* How many are left today (Q17) shows under the title, outside the rows, so it takes no room from them.

**Also holds:** the last 30 days, scrolling sideways; progress against the target (Q14); the habit's time windows; Reorder; Settings.

**What a day's cell can be.** The wireframes draw all of these, since they're what makes this the hardest screen:

| State | Notes |
| :---- | :---- |
| Done | Plain, and pass or fail habits |
| Done more than once | Plain habits only (Q21). A small number beside the mark says how many. A day of any type from before Q21 can still hold several, and shows the number too |
| Missed | Pass or fail habits only |
| A grade, A to F | One a day (Q21) |
| A mood, one of five | The same |
| Day off | Taken by hand, a weekday the habit isn't active on, or a cooldown day after a check-in. All three look the same |
| Empty, today | The one to act on: a ring, for every type of habit, including one never checked in. Now it looks like an empty past day |
| Empty, a past day | A dot. Not done, and not marked as missed |
| Before the habit's first check-in | Nothing at all. Reads as "not started", never as missed |
| Pressed, and open | While a finger is on it, and while its options are open |

**What a row can be:** a one-word name; a name that needs two lines; no time window, one, or three; a target of 1 and of 14 a week; never checked in.

**Other states**
* **No habits:** says so, with an Add Habit button right there, not a pointer to the toolbar.
* **Many habits:** 10 fill more than a screen and 25 scroll without losing the dates or the names. At the default text size at least 7 whole rows show above the tab bar, as now, when their names fit on one line. With several long names, 6 do.
* **Can't read the data:** keeps what it showed and says so.

**Large text:** fewer days show, and the text stays its full size. The arrangement stays the same: about 6 days at the largest standard size, and 3 at the largest accessibility size, where progress and the time windows go on a line under the name.

**VoiceOver:** each habit is one heading, so a swipe with the headings rotor goes from habit to habit. It reads the name, today's state, and progress, and it has Check In, Day Options, Edit, and Reminders as actions. The days follow as their own stops. Now every habit is about 32 stops, with today's the last.

### Day Options (Sheet)

**For:** anything about one habit on one day that a tap doesn't do.

**Always shows:** the habit, the date, and the actions for its type.

| Type | Actions |
| :---- | :---- |
| Plain | Check In, Day Off |
| Pass or fail | Check In, Missed, Day Off |
| Grade | A, B, C, D, F, and Day Off |
| Mood | Five moods, and Day Off |

**Also holds:** that day's check-ins, each with Remove. For a grade, mood, or pass or fail habit, the day's answer is marked among the actions, and another one replaces it (Q21, as now). Day Off can't be tapped when the day has a check-in or is a day off already, and the sheet says which.

**States:** nothing that day; one check-in; several, for a plain habit or an older day; a day off taken by hand; a scheduled or cooldown day off.

**Large text:** the five grades or moods wrap or stack. Now the moods are squashed into slivers.

**VoiceOver:** moods are read as words ("Great", "Good", "Okay", "Bad", "Awful"), not as the emoji's description.

### Habit Details

Open to redesign: this is what it has to do, and the wireframes decide the arrangement. It is one page, without tabs (Q13).

**For:** one habit: where it stands, its recent days, its reminders, and changing or deleting it.

**Always shows on the first screen, without scrolling, at the default text size**
* The habit's name, as the title.
* Today's state, and Check In.
* Progress against the target over the last 7 days.
* Edit.

**Holds, in this order**
1. **Today:** Check In, or what today already holds. Day Options beside it.
2. **Progress:** the last 7 days against the target, over time. The chart keeps its 14 days and its way back and forward. Its name says what it counts ("Last 7 days"), not "7-Day Rolling Sum".
3. **Recent days:** the habit's own days, with the grid's cells and the grid's taps, so a past day is filled in here as it is there.
4. **Reminders:** each reminder's time and days. Tap one to change it. Add Reminder.
5. **All check-ins:** the count, and the way to the full history.
6. **Delete Habit:** at the end of the page, visible without opening Edit. It asks first.

**States**
* **Never checked in:** progress says there's nothing to show yet; Check In is still first.
* **Each type:** a grade or mood habit's Check In opens its values. A grade or mood counts as one toward the target, unless it's below the habit's lowest that counts (Q20). Progress then names it: "4 of 5, B or better".
* **Done today:** says so. A plain habit keeps Check In, since it can be done more than once a day. The other types offer to change the day's answer (Q21).
* **Day off today:** says so and why (taken, not a day for this habit, or cooling down until a date).
* **No reminders:** Add Reminder and one line on what a reminder does.
* **Notifications off for the app:** the reminders stay listed, with a line that they won't arrive and a button to the iPhone's settings.

**Large text:** one column. Days of a reminder are words ("Weekdays", "Mon, Wed, Fri") that wrap. Now the rows break apart.

**VoiceOver:** the chart has a one-sentence summary ("5 in the last 7 days, target 5, up from 3 last week") and can be explored by day. A reminder reads as "7 AM, every day", with Edit and Remove as actions.

### All Check-Ins

**For:** finding one check-in and removing it, or clearing out old ones.

**Always shows:** for each, the day and what was recorded, newest first. The time it was added, and that it was added later, when it was.

**Holds:** a swipe deletes one at once, with Undo. Delete Check-Ins deletes all of them, or all through a date, and asks first with the number it will delete.

**States:** none yet; hundreds, with no wait to scroll; several in one day; days off among them.

### Add or Edit Habit (Sheet)

**For:** naming a habit and saying how often.

**Always shows:** Cancel, Save, and the field being typed in, above the keyboard. When Save can't be tapped, what's missing.

| Field | Now | Rule |
| :---- | :---- | :---- |
| **Name** | Habit Activity / Behavior | Required. Has the keyboard when adding |
| **Target** | Habit Target Frequency | 1 to 99 times a week for a plain habit, and 1 to 7 for the other types, which hold one answer a day (Q21, as now). Starts at 1. Grade and mood habits also have the lowest that counts, which starts at any (Q20) |
| **Tracking** | Tracking Type | Plain, pass or fail, grade, or mood |
| **Days** | Days Active | At least one. Starts with every day |
| **Time of Day** | Applicable Time Windows | Any of the time windows. None chosen means all day |
| **Cooldown** | Check In Cooldown | Off, or 1 to 6 days off after a check-in |

Name and Target are enough to save. The rest have defaults and come after.

**States:** adding; editing; nothing changed (a swipe closes it); something changed (a swipe or Cancel asks "Discard changes?"); can't save (the form stays, with everything typed).

**Large text:** scrolls, and no label is longer than two lines.

### Add or Edit Reminder (Sheet)

**For:** choosing a time and days.

**Always shows:** the time, the days, Cancel, and Save.

**Holds:** Time, in steps of 5 minutes. Days, which start as the habit's own days, so a new reminder can be saved at once. Now none are chosen, and Save can't be tapped until one is. Remove Reminder, when editing.

**States:** as the habit form's.

**Large text:** scrolls. Now it doesn't, so its title goes under the status bar and its last days go off the screen.

### Reorder Habits (Sheet)

**For:** changing the order on the grid and Current Focus.

**Always shows:** every habit's name, with its handle. Cancel and Save.

**VoiceOver:** each row has Move Up and Move Down.

### Current Focus

**For:** what's left to do in this part of the day.

**Always shows:** which time window this is, and for which day; the habits left in it; a way to check each one in; Finish Up.

**Also holds:** progress against the target on each row (Q14). Tapping a habit's name opens its details; now the rows open nothing. Undo Last Finish, once something is finished today.

**States**

| State | What it says |
| :---- | :---- |
| Habits left | The window and its habits, in the owner's order |
| All done in this window | That it's done, with Finish Up as the next step |
| Wrapping up yesterday | That these are yesterday's. A check-in here goes to yesterday, and its toast says so |
| Every window finished | That the day is done. Now it adds "or your next window hasn't started yet", which can't happen: windows have no times |
| No habits at all | The same as the empty grid, with Add Habit. Now it says "You're all caught up for Morning!" |
| Can't read the data | Keeps what it showed and says so |

**Each type:** plain and pass or fail habits check in with one tap, and a pass or fail habit's tap is a pass. Grade and mood habits open their values. Missed and Day Off are in the day's options, reached by holding the row or from details.

**VoiceOver:** each row is one stop: name, progress, and "not checked in". Check In is its main action, with Day Options and Details as the others.

### Settings

**For:** backups, and the links. Backup, Website, Privacy Policy, Contact Us, and the version. Contact Us must reach a person; now it opens the website. Admin shows in debug builds.

**Backup** stays as it was built on 2026-12-15.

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
| 3 | Fill in yesterday | Grid | 2 | **2** |
| | | Grid, through details | 3 | **3** |
| 4 | Take today off | Grid, with a hold | 2 | **2** |
| | | Grid, without a hold | 3 | **3** |
| | | Current Focus | 2 | **2** with a hold, **3** without |
| 4 | Record a miss today | Grid, with a hold | 2 | **2** |
| | | Grid, without a hold | 4 | **3** |
| | | Current Focus | 3 | **2** with a hold, **3** without |
| 5 | Undo what was just done | Anywhere | 1, but not after a check-in from Current Focus or details | **1** |
| 6 | See progress against the target | Grid | 1 | **0** |
| | Finish a window of 4 plain habits | Current Focus | 9 | **5** |
| 7 | Add a habit with a name only | Grid | 2 | **2** |
| 8 | Add a reminder for the habit's own days | Grid | 5 | **3** |
| 8 | Change a reminder's time | Grid | 4 | **3** |
| | Edit a habit | Grid | 2 | **2** |
| 9 | Delete a habit | Grid | 3 | **3** |
| | Back up | Grid | 3 | **3** |

### 1. Check In Today

1. Tap today's cell on the grid, or Check In on Current Focus or details.
2. The check-in is saved and shows at once. A toast names the habit and the day, with Undo.
3. On Current Focus the habit leaves the list. Undo brings it back to its place.

Tapping a plain habit again adds another check-in, since it can be done more than once a day. Tapping a pass or fail habit that already has today's answer opens the day's options, to change it (Q21, as now).

### 2. Check In with a Grade or Mood

1. The same tap opens the day's options, with the values first.
2. Tap a value. The sheet closes, and the toast says what was recorded.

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
* **Later:** open the day's options and tap Remove, or swipe it on All Check-Ins. Both offer Undo.

### 6. See How a Habit Is Going

1. The grid already says how it stands: the days and the progress.
2. Tap the name for the trend, the recent days, and the history.

### 7. Add the First Habit

1. The first launch opens the empty grid. Nothing is asked: no permission, no tour.
2. Add Habit, type a name, Save.
3. The habit is on the grid with today's cell ready to tap.

### 8. Set a Reminder

1. On details, Add Reminder. The habit's days are already chosen.
2. Set the time and Save.
3. The first time, the iPhone asks for permission to send notifications, after the reminder is saved and with its reason on the screen behind it.
4. If the answer is no, the reminder is kept, and the Reminders section says notifications are off, with a button to the iPhone's settings.

Restoring a backup that has reminders onto a phone that was never asked also asks, after the restore.

**When a reminder arrives:** it names the habit. Tapping it opens the habit's details, with Check In on the first screen, so a check-in is two taps from the lock screen.

### 9. Delete a Habit

1. On details, scroll to the end and tap Delete Habit.
2. The alert names the habit and says what goes with it ("284 check-ins and 2 reminders"). Its buttons are Cancel and Delete Habit. Now the button says "Confirm".
3. The grid shows, without it.

### 10. Walk Through the Day

1. Current Focus opens on the window after the last one finished, or on yesterday if habits were left open there.
2. Check in each habit.
3. Finish Up moves to the next window. Undo Last Finish goes back one.

### 11. Change a Form and Back Out

A swipe down or Cancel closes a form that wasn't changed. One that was asks "Discard changes?", with Discard Changes and Keep Editing.

---

## Rules for Every Screen

They hold for any theme. Sizes are in points on the owner's screen, 402 × 874.

### Touch

1. **Every control can be touched over at least 44 × 44,** however small it's drawn. Now the reminder rows' Edit and Remove are as small as their text.
2. **Separate controls are at least 8 apart.** The grid's cells are the exception: they touch, at 50 × 44 now, and Undo covers a near miss.
3. **A delete is never next to something tapped daily.**
4. **A hold has a visible way to do the same thing.** A hold on a cell takes 0.6 seconds, longer than the two-finger feedback hold.
5. **Every control shows when it's pressed.**

### Toasts, Undo, and Confirmations

1. **Every check-in, day off, miss, and swipe or tap that deletes** says what it did and offers Undo, from any screen.
2. **What asks first, and has no Undo:** deleting a habit, deleting several check-ins, and restoring a backup. The question says what will be lost, with numbers, and the button names the action.
3. **A toast shows at the bottom,** clear of the tab bar and of the next thing to tap, for 4.5 seconds. With VoiceOver on, one with Undo stays until it's closed.
4. **An error stays until it's closed,** says what happened in plain words, and that nothing was changed.

### Large Text

1. **No text has a fixed size,** including the chart's labels and text inside buttons.
2. **Nothing is cut off, squashed, or split mid-word** at the largest size. Side by side becomes stacked.
3. **Every screen scrolls when it has to,** forms included.
4. **The habit's name is never smaller than its details.** Now it is, on Current Focus.
5. **Checked at three sizes:** the default, the largest standard size, and the largest accessibility size.

### VoiceOver, Color, and Motion

1. **Everything that can be tapped has a name that says what it does,** and marks are read as words: "target 5 a week", not "direct hit".
2. **Color is never the only sign.** Days off, misses, weekends, and a reminder's days also differ in shape or words. Now a reminder's days differ only in how faint they are.
3. **Text has a contrast of at least 4.5 to 1,** and marks and borders at least 3 to 1, in light and dark.
4. **A check-in is announced,** and the focus stays where it was.
5. **With Reduce Motion, things fade** instead of moving.

### Words

Title case for titles, buttons, and menu items. Sentences for everything else, with no exclamation marks and no parentheses.

| Say | For | Not |
| :---- | :---- | :---- |
| **Check In** | The button | Check In!, Check in |
| **check-in** | What it makes | Check In, check in |
| **Missed** | A fail, on a pass or fail habit | Failure |
| **Day Off** | A day that doesn't count (Q16) | Snooze, override |
| **Target** | How many times a week | Target Frequency, aim |
| **Last 7 days** | The count held against the target | 7-Day Rolling Sum |
| **Time of Day** | The windows, as a whole | Applicable Time Windows |
| **Remove** | One check-in or reminder, with Undo | Delete, on the same thing |
| **Delete** | A habit, or many check-ins, after asking | Confirm |

---

## What Changes from the App as It Is

In the order they'd be noticed. Anything not listed stays.

1. Current Focus and details check in with one tap and Undo, not through a menu (Q12).
2. Habit details is one page. Delete Habit is at its end, and the history is a screen of its own (Q13).
3. Progress shows beside the target (Q14).
4. About becomes Settings (Q15), and "Snooze for today" becomes "Day Off" (Q16).
5. Forms are sheets, and ask before discarding a change.
6. A new reminder starts with the habit's days.
7. The first launch asks nothing. The permission comes with the first reminder, and a refusal is explained where it matters.
8. Current Focus rows open the habit, and its empty states say what's true.
9. An empty today is a ring, an empty past day a dot, and the stripes before a habit's first check-in are gone (Q18). The grid says how many are left today (Q17).
10. All text grows, and nothing breaks at the largest size.
11. VoiceOver goes habit by habit, with actions on each.
12. A grade or mood habit can set the lowest value that counts toward its target (Q20). One below it still answers the day: the habit isn't left today, and its reminders stop.
13. A grade, a mood, or a pass or miss replaces what its day has instead of adding to it (Q21). Built: the grid, Current Focus, and details all replace, with Undo, and the habit form limits these types to 7 a week.

## What the Grid's Wireframes Were Scored On

Six were drawn on 2026-12-15, and Name Above was chosen. It passes all but check 6, which it passes only while names fit on one line. The built grid must pass these in every cell and row state above, in light and dark, at the three text sizes.

| # | Check | Pass |
| :---- | :---- | :---- |
| 1 | Check in today | 1 tap, with no scroll to reach today |
| 2 | Whose row and which day | Both readable for any cell, wherever it's scrolled |
| 3 | What's left today | Found at a glance, without reading each row |
| 4 | Each habit against its target | Readable without a tap |
| 5 | The ten cell states | Told apart without color |
| 6 | Habits on the first screen | At least 7 at the default size |
| 7 | The largest text | Name, today, and yesterday whole; nothing clipped |
| 8 | Touch | Every cell at least 44 × 44 |
| 9 | A long name | Two lines without hiding a day |
| 10 | 25 habits, 30 days | Scrolls both ways without losing the dates or names |
