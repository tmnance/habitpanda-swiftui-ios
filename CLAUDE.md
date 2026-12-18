# HabitPanda

Native iPhone habit tracker: Swift 6, SwiftUI, SwiftData, iOS 27+, iPhone only, local-first. No backend and no third-party packages. This SwiftUI version has never shipped; an older, separate HabitPanda is the one on the App Store.

Status, open decisions and ideas are in the backlog: the HabitPanda hub in the owner's Vaultite vault (`HabitPanda/HabitPanda.md`, through the `vaultite` MCP server). Follow its "How the backlog works" section, and say which items you changed. There is no spec yet: `HabitPanda/HabitPanda Pass 1 audit.md` stands in for one, and its change-risk map is where the constraints below come from.

## Commands

| Command | What it does |
| :---- | :---- |
| `make build` | Build for the iPhone 17 Pro simulator (newest iOS runtime; created if missing). |
| `make run` | Build, install and launch on that simulator. Its store is its own; fill it from About > Admin (DEBUG builds). |
| `make device` | Build, sign, install and launch on the connected iPhone, over the real store. The build number is the time of the build, shown in About. |
| `make backup` | Copy the iPhone's store and settings into `Backups/` and check the copy against the phone. Only reads the phone. |
| `make feedback` | Copy the feedback captured on the iPhone (a two-finger hold on any screen) into `Feedback/`, check every file, then let the app remove them from the phone. |
| `make project` | Regenerate `HabitPandaSwiftUI.xcodeproj` from `project.yml`. The targets above do it when it's stale. |
| `make open` | Open the generated project in Xcode. |
| `make lsp` | Write `buildServer.json` for VS Code's Swift extension (build once first). |
| `make test` | Build and run the tests on that simulator, hosted by the app. |
| `make bench` | Measure the SQL, CPU time and memory of each main action on 1 and 10 years of synthetic data in that simulator (about 15 minutes). The report goes to `Benchmarks/Results/`, which is gitignored: a comparison reruns both builds the same day on the same Mac, and the numbers that matter go in the backlog. |
| `make screens` | Screenshot every screen in that simulator, in light, dark, and the largest text size, into `Design/Screens/<date>-<commit>/`, with an `index.html` that shows the three side by side (about 10 minutes). It reinstalls the app, so the simulator's data is replaced: a first launch on an empty store, then the benchmark's synthetic year. |
| `make lint` / `make format` | `swift-format` with `.swift-format`. `make lint` also runs `scripts/lint-rules.py`. Run `make format` after editing Swift. |
| `make skills` | Export Apple's two SwiftUI skills from the installed Xcode into `.claude/skills/`. Run it once per checkout and after an Xcode update. |
| `make check` | Lint, then build and test. Run it before calling a change done. |
| `make clean` | Remove build products. |

`make` is GNU Make 3.81. Keep each multi-step recipe on one shell line that starts with `$(STRICT)`.
Warnings are errors. Fix the cause; do not silence it.

## Structure

* `project.yml` (XcodeGen) is the project's source of truth. `HabitPandaSwiftUI.xcodeproj` is generated and gitignored: never edit it or change settings in Xcode's GUI; change `project.yml` and run `make project`. The Info.plist is generated from its settings, plus `HabitPandaSwiftUI-Info.plist` for the keys that have none.
* `HabitPandaSwiftUI/` and `HabitPandaSwiftUITests/` are synchronized folders: adding, moving or deleting a file there needs no regenerate. `Models/` (the SwiftData schema, the models' extensions, and the tested values the grid, Current Focus, and the reminders are built from: `GridReport`, `CurrentFocusPlan`, `ReminderSchedule`), `SupportFiles/` (persistence, notifications, routing, helpers, and `Feedback/`, the two-finger feedback capture taken from WorkoutPanda), `Views/`.
* The schema is `Models/Schema.swift`. `SchemaV1` mirrors the Core Data model the phone's store was written with, `SchemaV2` is the current one, and `HabitPandaMigrationPlan` goes from one to the other. `Habit`, `CheckIn`, `Reminder` and `TimeWindow` are typealiases for the current version's models. A schema change adds a version and a stage: never change a version a store on the phone has been at, since the store is matched to it by its hashes. Never put an `#Index` inside `#if`: `@Model` drops it without a word.
* `ModelContainer.habitPanda(isInMemory:url:)` (`Models/Schema.swift`) is the one place a store opens, for the app, previews and tests. The app's is `ModelContainer.app` (`SupportFiles/Persistence.swift`), which `AppDelegate` and `ReminderNotificationService` use too; it seeds the time windows when there are none and fills in missing first check-in dates. It is nil while the store won't open: the app shows `StoreUnavailableView` instead of stopping, and `StoreOpener` tries again at Try Again and whenever the app comes forward, then keeps the container. Autosave is off: a user action saves once, through `ModelContext.saveAction()`, which rolls back on failure.
* A read that fails throws; it never passes for an empty store. The read helpers (`Habit.getAll`, `CheckIn.forGrid`, `Reminder.get(withUUID:context:)`, and the rest) throw, and a screen that can't read keeps what it showed and says so in a toast. Count with `ModelContext.checkedCount(_:)`, never `fetchCount`, which returns `NSNotFound` from a damaged store instead of throwing. A reminder refresh that can't build its schedule keeps the pending notifications.
* A backup (`Models/Backup.swift`) is every stored value as one JSON file, which About > Backup writes to the Backups folder in the app's Documents (shown in the Files app) only when asked; the owner deletes them, by swiping one. A restore replaces every row in one save, after writing what was there to `Before restore.json`; `Restorer` takes every screen down while it runs, since a screen left up would read a deleted row. `BackupTests` fails when a model gains a column the backup doesn't hold: a schema change adds it to `Backup`, optional so older files still read.
* A check-in's habit is one-way: `Habit` has no `checkIns`, because SwiftData loads every key of a to-many relationship whenever its owner is fetched or a row joins it. Fetch a habit's check-ins by `habit.persistentModelID` (the named queries in `Models/CheckIn.swift`). Deleting a habit deletes its check-ins first, in the same save (`Habit.delete`). Delete object by object, never with `delete(model:where:)`: that deletes from the store at once, outside the save, so a failed save can't roll it back. Only `BenchmarkData` uses it.
* `Habit.firstCheckInDate` is stored, not computed: the grid shows nothing on the days before it. Add and delete check-ins only through `Habit`'s functions (`addCheckIn`, `addDayOffCheckIn`, `removeCheckIns`, `deleteCheckIns`), which keep it right. A check-in ends its day's day off, and for a grade, mood, or pass or fail habit (`CheckInType.holdsOneAnswerADay`) it replaces everything its day has, since that day holds one answer; a plain habit's check-ins add up. The two that add return a `Habit.Added`, and `Habit.undo(_:context:)` takes it back in one save, with whatever the check-in replaced. `deleteCheckIns` returns a `Habit.Deleted`, and `Habit.restore(_:context:)` brings the rows back as they were; `Reminder.delete(_:context:)` and `Reminder.restore(_:context:)` do the same for a reminder, with its UUID. A check-in, a day off, and a delete without a confirmation say what they did in a toast with Undo (`FancyToast.recorded`, `FancyToast.removed`); a delete with a confirmation has no Undo. A failed save or read shows `FancyToast.couldNotSave(_:)` or `FancyToast.couldNotLoad(_:)`, which says so in plain words until it's closed, and logs the error with `failure(_:_:)`. Code that inserts a check-in any other way (seeding, import) calls `habit.noteCheckIn(on:)`. Launch fills in a missing date.
* The All Habits grid is `HabitListCheckInGridView` and `Views/HabitGrid/`. `HabitGridModel` holds its state and does what a tap does, so taps are tested without the UI. Its rows take values and that one reference, never closures, so a check-in redraws only the cell it changed. `GridMetrics` sizes the columns, cells, and marks at each text size, as the guidelines draw them, and the tiles of a day's options (`DaySheet`). A habit's line stays in view while the days scroll sideways by following the scroll view's bounds in `visualEffect`, which moves taps with it, without drawing the rows again as they scroll. A cell's hold (0.6 s) must stay longer than the two-finger feedback hold (0.5 s), or a capture also opens a day's options.
* Reminders are one notification per reminder and date, never repeating, so a check-in can silence one day's. `ReminderSchedule` picks them: the soonest 50 within four weeks, without today's for a habit whose day is done (a day off, or the day's share of check-ins). Call `ReminderNotificationService.refreshNotificationsForAllReminders()` after any change to a reminder, a habit, or a check-in; opening the app and a background refresh call it too, so they don't run out.
* Log with the `Logger`s in `SupportFiles/Log.swift` (`Logger.persistence`, `Logger.reminders`), never `print`. Report an error with `failure(_:_:)`: it keeps the error's full description private, since a store error holds the row it failed on, and never put a habit's name in a public message. `saveAction()` logs every failed save. To read the phone's log live, open Console on the Mac, pick the phone, and filter by the subsystem `nyc.tmn.HabitPandaSwiftUI`. For what already happened, the owner runs `sudo log collect --device --last 1d --output ~/Desktop` and opens the archive in Console. It holds the whole phone's log, so never copy it into the repo.
* `Benchmarks/` is the UI harness: its own XcodeGen project of UI tests that drive the installed app, with XCTest because UI automation and `measure(metrics:)` exist only there. It holds the benchmarks and `ScreensWalk`, which `make screens` runs. Their data is `BenchmarkData` (`SupportFiles/Debug/`, DEBUG only), which replaces the store only in the simulator and only at a launch with `-benchmarkSeedYears`. A screen that gains or moves a control needs `ScreensWalk` to follow it.
* `docs/UX.md` says what each screen is for, what it must always show, its states, and how many taps each task may take. It was agreed before the look and feel pass was built, so the app doesn't follow all of it yet. A change to a screen or flow follows it, or changes it in the same change.
* `docs/THEME-GUIDELINES.md` says how the app looks: the rules any theme follows, and the colors, type, marks, shapes, and app icon of Bamboo, the one theme (the icon's master drawing is `docs/app-icon.svg`). It was agreed before any of it was built: the colors, the type, and the shared controls are built, and the screens take them one at a time, so most of the app doesn't look like it yet. A change to a color, a typeface, a mark, or a control's shape follows it, or changes it in the same change.
* Every color is a role: a color set in `Assets.xcassets/Bamboo/`, light and dark, or AccentColor (the tint), used through the symbol Xcode generates for it (`.page`, `Color.text`), never looked up by name. `Views/Shared/Theme.swift` holds the two mixed fills (`Color.controlFill`, `AnyShapeStyle.tintedFill`) and the shared styles: buttons `.main`, `.second`, `.outlined`, and `.text`, and `.toggleStyle(.chip)`. SF Rounded is set once, with `fontDesign(.rounded)` at the root of `HabitPandaSwiftUIApp`. `ThemeContrastTests` holds every pair the guidelines list under Contrast, in light and dark: a role that changes keeps it passing, and a new pair is added to it.
* `Design/` (gitignored) holds design work: `make screens` output and judging pages.
* Bundle ID `nyc.tmn.HabitPandaSwiftUI`, team `4B74LG3RTF`, automatic signing. The phone shows the app as HabitPanda (`CFBundleDisplayName` in `project.yml`); the target, module and bundle ID keep the HabitPandaSwiftUI name, and changing the bundle ID would leave the phone's data behind.
* Version 0.x until release (`MARKETING_VERSION`), apart from the older App Store app's versions.
* Refer to code by file and symbol, not line number.

## Swift 6 concurrency

1. **The target is `MainActor` by default** (with approachable concurrency). Do not write `@MainActor`.
2. **Async delegate methods stay on the main actor**, as the `UNUserNotificationCenterDelegate` methods in `AppDelegate` do. The system's completion handler runs wherever the method ends, and UIKit stops the app if a tapped notification's runs off the main thread. Make a system callback `nonisolated` only when the system calls it synchronously off the main thread, and hop to the main actor for the app's state.
3. **Heavy pure work is one `@concurrent nonisolated static` function** that takes and returns values, as `HabitDetailsChartViewModel.computeChartData` does.
4. **SwiftData stays on the main actor**, on the container's `mainContext`. Never pass a model or a context across an isolation boundary; pass a `PersistentIdentifier` or values. The `@Model` classes and their extensions are nonisolated, so what they call must be too: the pure helpers they use (`DayOfWeek`, `CheckInType`, the `Date` extensions, `ModelContext.saveAction()`) are marked `nonisolated`, and code that needs the main actor (`PreviewData`) lives outside them.
5. **`@Observable`, not `ObservableObject`.** A model a view shows is a plain property: `@Model` classes are observable.
6. No `@unchecked Sendable`, `nonisolated(unsafe)` or `@preconcurrency` without a comment naming the reason.
7. Use current SwiftUI APIs, not soft-deprecated ones. `@State` is a macro in the iOS 27 SDK.

## Load-bearing constraints

The schema may change (nothing shipped), but the owner's iPhone holds real history that each `make device` build opens. Changing any of these needs a migration for the rows and settings already on the phone, and a `make backup` first.

1. **Store:** `ModelContainer.storeURL` is `HabitPandaSwiftUI.sqlite` (with `-wal` and `-shm`) in `Library/Application Support`, where Core Data's container named `HabitPandaSwiftUI` put it. SwiftData's default would be `default.store`; moving or renaming the file loses the data.
2. **Stored check-in strings** (`Models/CheckIn.swift`): `CheckInType` raw values `success`, `successOrFailure`, `letterGrade`, `sentimentEmoji`, `dayOff`. Values "✅" and "❌", `A` to `F`, and "😄" "🙂" "😐" "😟" "😢". The grid (`GridReport.Row`, `HabitGridModel`, and `DaySheet`) matches and writes the "✅" and "❌" literals.
3. **Day bitmasks with Sunday as 0** (`DayOfWeek.Day`, `sun = 0` to `sat = 6`), shared by habits, reminders and time windows.
4. **UserDefaults keys** `mrw_lastDate` and `mrw_lastTimeWindowID` (`MostRecentTimeWindowStore`).
5. **Notifications** (`ReminderNotificationService`, `NotificationHelper`, `AppDelegate`): identifier `"<reminder UUID>.<yyyy-MM-dd>.<minutes after midnight>"`, `userInfo["reminderUUID"]` read by `AppDelegate`, category `habit.reminder.category`, action `clear.repeat.action`, at most `Constants.Reminder.maxReminderNotificationCount` (50) pending. The background refresh's ID is in both `ReminderNotificationService` and `HabitPandaSwiftUI-Info.plist`. A refresh removes every pending notification and schedules them again, so any other kind of notification would be wiped.
6. **`Router.shared` is the only way in from a notification.** It holds the selected tab and what's open on All Habits, so the habit shows from anywhere. A form being filled in stays open over it. There is no URL scheme.
7. **Seeded time windows are user data.** Morning, Afternoon and Evening are inserted only when there are none; after that the owner edits them. Never re-seed or match them by name.
8. No entitlements file and no privacy manifest yet (backlog: "Privacy manifest").
9. **The store holds persistent history**, which SwiftData records on every save. A Core Data build without `NSPersistentHistoryTrackingKey` opens such a store read-only and every save fails, so no build before 650d87c can write to the phone's store. The rollback build is the last one on Core Data, 6af16fe: it tracks history, opens a store SwiftData has migrated (migrating it back), and writes to it, and SwiftData migrates it forward again afterwards.

## Testing

`HabitPandaSwiftUITests/` uses Swift Testing (`@Test`, `#expect`), never XCTest. The app hosts it, so `@testable import HabitPandaSwiftUI` reaches the models, helpers and view models.

1. **Store tests use `TestStore`:** a fresh in-memory store per test with the app's schema, SQLite underneath, with builders for habits, time windows and check-ins. Save before fetching when SQL matters: unsaved objects are matched in memory, where a comparison with nil behaves differently, and the Check-ins tab's batched fetch leaves them out.
2. **Dates come from `Calendar.newYork` and fixed days**, never `Date()` or `Calendar.current`, so a result doesn't depend on the simulator's clock or time zone. Logic that needs a calendar takes it as a parameter, as `HabitDetailsChartViewModel.computeRollingSumPoints` does.
3. **Logic in a view can't be tested.** Move it into a model or helper first, as the grid's day offset is (`DayOfWeek.offset(addingDays:to:)`).
4. **A bug fix ships with a test that fails without the fix.** Check by putting the bug back for one run.
5. **`Fixtures/store-v1.sqlite` is a store file the last Core Data build wrote**, with synthetic data covering the awkward rows, standing in for the phone's store. `StoreFixtureTests` opens a copy through the migration plan and checks every row, both check-in indexes, history, and a write that lasts across a reopen. No build can write the file again; a schema change adds a version and keeps this suite passing through every stage.

What a unit test can't reach, check in the simulator. UI flows can be driven from a throwaway XCUITest project in the scratchpad (generated with XcodeGen) that launches `nyc.tmn.HabitPandaSwiftUI` by bundle ID. About > Admin (DEBUG builds) seeds test data and manages notifications; its `NavigationLink` is transparent, so UI tests tap the row by coordinate. `xcrun simctl push` with a top-level `reminderUUID` exercises a notification tap. To check data, read the simulator's store with `sqlite3`.

## Checks and Claude's tools

* **`scripts/lint-rules.py`** holds the rules in this file that a script can check, and names the rule beside each check. Add a new rule there when a script can check it. A path, `make` target, or code name in backticks here or in the README must exist.
* **Hooks** (`.claude/settings.json`): `guard.py` refuses edits to the generated projects, `Backups/`, and `Feedback/`, and commands that would change or delete a backup. `stop-check.sh` runs `make lint` before a turn ends on a changed tree. Git commands that change history ask first.
* **Xcode's MCP server** (`.mcp.json`, needs Xcode open) is for rendering previews, searching Apple's documentation, and reading diagnostics. `make` stays the way to build, run, and test. Its run, test, and device tools use whatever destination is selected in Xcode, and they ask first: check that it's a simulator. On the iPhone they would open the real store, and only `make device` installs there. Its tools that change project settings are denied; change `project.yml`.
* **Apple's SwiftUI skills**, `swiftui-specialist` and `swiftui-whats-new-27`, are gitignored copies of Apple's files: never edit or commit them.

## Personal data

`Backups/` holds copies of the phone's store and settings (`nyc.tmn.HabitPandaSwiftUI.plist`) made by `make backup`: gitignored, never committed, never opened in place (work on a copy), and never deleted without the owner asking. To test on real data, copy a backup's three `HabitPandaSwiftUI.sqlite*` files into the simulator app's `Library/Application Support` (and its plist into `Library/Preferences`, for Current Focus's state), and uninstall the app afterwards so no copy is left behind. `BackupTests` round-trips a duplicate of the newest copy, and deletes the duplicate after.

`Feedback/` holds captures copied from the owner's phone by `make feedback`: a screenshot and a note with the app's data, habit names included. Gitignored, never committed, and read to follow up on.

## Working agreement

The owner is the sole developer and works on `main`; there is no standing `dev` branch. Don't commit without asking: the owner reviews changes first.
