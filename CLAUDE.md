# HabitPanda

Native iPhone habit tracker: Swift 6, SwiftUI, Core Data, iOS 27+, iPhone only, local-first. No backend and no third-party packages. This SwiftUI version has never shipped; an older, separate HabitPanda is the one on the App Store.

Status, open decisions and ideas are in the backlog: the HabitPanda hub in the owner's Vaultite vault (`HabitPanda/HabitPanda.md`, through the `vaultite` MCP server). Follow its "How the backlog works" section, and say which items you changed. There is no spec yet: `HabitPanda/HabitPanda Pass 1 audit.md` stands in for one, and its change-risk map is where the constraints below come from.

## Commands

| Command | What it does |
| :---- | :---- |
| `make build` | Build for the iPhone 17 Pro simulator (newest iOS runtime; created if missing). |
| `make run` | Build, install and launch on that simulator. Its store is its own; fill it from About > Admin (DEBUG builds). |
| `make device` | Build, sign, install and launch on the connected iPhone, over the real store. The build number is the time of the build, shown in About. |
| `make backup` | Copy the iPhone's store and settings into `Backups/` and check the copy against the phone. Only reads the phone. |
| `make project` | Regenerate `HabitPandaSwiftUI.xcodeproj` from `project.yml`. The targets above do it when it's stale. |
| `make open` | Open the generated project in Xcode. |
| `make lsp` | Write `buildServer.json` for VS Code's Swift extension (build once first). |
| `make test` | Build and run the tests on that simulator, hosted by the app. |
| `make bench` | Measure the SQL, CPU time and memory of each main action on 1 and 10 years of synthetic data in that simulator (about 15 minutes). The report goes to `Benchmarks/Results/`, which is gitignored: a comparison reruns both builds the same day on the same Mac, and the numbers that matter go in the backlog. |
| `make lint` / `make format` | `swift-format` with `.swift-format`. Run `make format` after editing Swift. |
| `make check` | Lint, then build and test. Run it before calling a change done. |
| `make clean` | Remove build products. |

`make` is GNU Make 3.81. Keep each multi-step recipe on one shell line that starts with `$(STRICT)`.
Warnings are errors. Fix the cause; do not silence it.

## Structure

* `project.yml` (XcodeGen) is the project's source of truth. `HabitPandaSwiftUI.xcodeproj` is generated and gitignored: never edit it or change settings in Xcode's GUI; change `project.yml` and run `make project`.
* `HabitPandaSwiftUI/` and `HabitPandaSwiftUITests/` are synchronized folders: adding, moving or deleting a file there needs no regenerate. `Models/` (Core Data classes and the model, and the tested values the grid and Current Focus draw from: `GridReport`, `CurrentFocusPlan`), `SupportFiles/` (persistence, notifications, routing, helpers), `Views/`.
* The Core Data model is `Models/HabitPandaSwiftUI.xcdatamodeld`: one unversioned model with class codegen. Entities: `Habit`, `CheckIn`, `Reminder`, `TimeWindow`. `PersistenceController` loads it once and shares it with every container; two copies of the model leave `Habit(context:)` unable to find its entity.
* `Habit.firstCheckInDate` is stored, not computed: the grid's stripes run until it. Add and delete check-ins only through `Habit`'s functions (`addCheckIn`, `addDayOffCheckIn`, `removeCheckIns`, `deleteCheckIns`), which keep it right. Code that inserts a check-in any other way (seeding, import) calls `habit.noteCheckIn(on:)`. Launch fills in a missing date.
* `Benchmarks/` is the benchmark harness: its own XcodeGen project of UI tests that drive the installed app, with XCTest because UI automation and `measure(metrics:)` exist only there. Its data is `BenchmarkData` (`SupportFiles/Debug/`, DEBUG only), which replaces the store only in the simulator and only at a launch with `-benchmarkSeedYears`.
* Bundle ID `nyc.tmn.HabitPandaSwiftUI`, team `4B74LG3RTF`, automatic signing. The phone shows the app as HabitPanda (`CFBundleDisplayName` in `project.yml`); the target, module and bundle ID keep the HabitPandaSwiftUI name, and changing the bundle ID would leave the phone's data behind.
* Version 0.x until release (`MARKETING_VERSION`), apart from the older App Store app's versions.
* Refer to code by file and symbol, not line number.

## Swift 6 concurrency

1. **The target is `MainActor` by default** (with approachable concurrency). Do not write `@MainActor`.
2. **System callbacks are `nonisolated` and hop to the main actor**, as the `UNUserNotificationCenterDelegate` methods in `AppDelegate` do.
3. **Heavy pure work is one `@concurrent nonisolated static` function** that takes and returns values, as `HabitDetailsChartViewModel.computeChartData` does.
4. **Core Data stays on the main actor**, on the container's `viewContext`. Never pass an `NSManagedObject` or a context across an isolation boundary; pass an `NSManagedObjectID` or values.
5. **`@Observable`, not `ObservableObject`.** The exception is a Core Data object a view watches, which stays `@ObservedObject`.
6. No `@unchecked Sendable`, `nonisolated(unsafe)` or `@preconcurrency` without a comment naming the reason.
7. Use current SwiftUI APIs, not soft-deprecated ones. `@State` is a macro in the iOS 27 SDK.

## Load-bearing constraints

The schema may change (nothing shipped), but the owner's iPhone holds real history that each `make device` build opens. Changing any of these needs a migration for the rows and settings already on the phone, and a `make backup` first.

1. **Store:** the container is named `HabitPandaSwiftUI` (`PersistenceController`), so the file is `HabitPandaSwiftUI.sqlite` (with `-wal` and `-shm`) in `Library/Application Support`. Renaming the container loses the data.
2. **Stored check-in strings** (`Models/CheckIn.swift`): `CheckInType` raw values `success`, `successOrFailure`, `letterGrade`, `sentimentEmoji`, `dayOff`. Values "✅" and "❌", `A` to `F`, and "😄" "🙂" "😐" "😟" "😢". The grid (`HabitListCheckInGridView`) matches the "✅" and "❌" literals.
3. **Day bitmasks with Sunday as 0** (`DayOfWeek.Day`, `sun = 0` to `sat = 6`), shared by habits, reminders and time windows.
4. **UserDefaults keys** `mrw_lastDate` and `mrw_lastTimeWindowID` (`MostRecentTimeWindowStore`).
5. **Notifications** (`ReminderNotificationService`, `NotificationHelper`, `AppDelegate`): identifier `"<reminder UUID>.<weekday index>.<time>"`, `userInfo["reminderUUID"]` read by `AppDelegate`, category `habit.reminder.category`, action `clear.repeat.action`, at most `Constants.Reminder.maxReminderNotificationCount` (50) pending. A refresh removes every pending notification and schedules them again, so any other kind of notification would be wiped.
6. **`Router.shared` is the only way in from a notification.** There is no URL scheme.
7. **Seeded time windows are user data.** Morning, Afternoon and Evening are inserted only when there are none; after that the owner edits them. Never re-seed or match them by name.
8. No entitlements file and no privacy manifest yet (backlog: "Privacy manifest").
9. **Persistent history tracking stays on** (`NSPersistentHistoryTrackingKey` in `PersistenceController`). Once the store holds history, a build without it opens the store read-only and every save fails, so a build from before it was turned on can't write to the phone's store either. It is also what lets the last Core Data build reopen a store SwiftData has written to.

## Testing

`HabitPandaSwiftUITests/` uses Swift Testing (`@Test`, `#expect`), never XCTest. The app hosts it, so `@testable import HabitPandaSwiftUI` reaches the models, helpers and view models.

1. **Core Data tests use `TestStore`:** a fresh in-memory SQLite store per test, with builders for habits and check-ins. Save before fetching when SQL matters: unsaved objects are matched in memory, where a comparison with nil behaves differently.
2. **Dates come from `Calendar.newYork` and fixed days**, never `Date()` or `Calendar.current`, so a result doesn't depend on the simulator's clock or time zone. Logic that needs a calendar takes it as a parameter, as `HabitDetailsChartViewModel.computeRollingSumPoints` does.
3. **Logic in a view can't be tested.** Move it into a model or helper first, as the grid's day offset is (`DayOfWeek.offset(addingDays:to:)`).
4. **A bug fix ships with a test that fails without the fix.** Check by putting the bug back for one run.
5. **`Fixtures/store-v1.sqlite` is a store file the last Core Data build wrote**, with synthetic data covering the awkward rows. It is what a migration test opens to stand in for the phone's store. `StoreFixtureTests` pins what it holds and that it matches the model; tests work on a copy. Write it again (`WriteStoreFixture`) only for a model change made before the SwiftData port's pass 2, never after.

What a unit test can't reach, check in the simulator. UI flows can be driven from a throwaway XCUITest project in the scratchpad (generated with XcodeGen) that launches `nyc.tmn.HabitPandaSwiftUI` by bundle ID. About > Admin (DEBUG builds) seeds test data, exports and imports, and manages notifications; its `NavigationLink` is transparent, so UI tests tap the row by coordinate. `xcrun simctl push` with a top-level `reminderUUID` exercises a notification tap. To check data, read the simulator's store with `sqlite3`.

## Personal data

`Backups/` holds copies of the phone's store and settings (`nyc.tmn.HabitPandaSwiftUI.plist`) made by `make backup`: gitignored, never committed, never opened in place (work on a copy), and never deleted without the owner asking. To test on real data, copy a backup's three `HabitPandaSwiftUI.sqlite*` files into the simulator app's `Library/Application Support`, and uninstall the app afterwards so no copy is left behind.

## Working agreement

The owner is the sole developer and works on `main`; there is no standing `dev` branch. Don't commit without asking: the owner reviews changes first.
