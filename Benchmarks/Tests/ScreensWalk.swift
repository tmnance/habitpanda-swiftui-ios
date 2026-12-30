import XCTest

/// Opens every screen of the HabitPanda that scripts/screens.sh installed and saves a screenshot of each, for
/// `make screens`. The script sets the simulator's appearance and text size between runs, and each run seeds the
/// same synthetic data, with the walk's own habits after the benchmarks' (`-screensHabits`), so runs before and after a
/// change show the same thing. The walk only looks: every menu, sheet, form, swipe, and alert it opens, it closes
/// without acting. Its exceptions are the first launch, which adds a habit and a reminder before anything is seeded,
/// finishing the day on Current Focus, which `testEveryScreen` goes back from, a habit it sets aside and brings back,
/// the end of `testEveryMark`, which clears a time of day there, and the end of `testEveryScreen`, where it shows seven
/// toasts and undoes each at once. The app runs in a time zone where it's afternoon, whenever the walk does, so its sky
/// is the same from run to run and midnight doesn't pass in the middle.
///
/// What's longer than the screen is saved in parts, the later ones numbered: `05b`, then `05b2`. So a larger text size
/// can have pictures the others don't.
@MainActor
final class ScreensWalk: XCTestCase {
    private let app = XCUIApplication(bundleIdentifier: "nyc.tmn.HabitPandaSwiftUI")
    /// Where the screenshots go (TEST_RUNNER_SCREENS_DIR).
    private let folder = URL(filePath: ProcessInfo.processInfo.environment["SCREENS_DIR"] ?? NSTemporaryDirectory())
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    /// Where the app is told it is.
    private var timeZone = ScreensWalk.timeZone(atHour: 14)

    override func setUp() async throws {
        // A step that missed would leave the next tap on the wrong screen, where it could change the data.
        continueAfterFailure = false
    }

    /// A fresh install: the empty grid and Current Focus, with nothing asked. Then the first habit, with a name only,
    /// and its first reminder, after which the iPhone asks to send notifications.
    func testFirstLaunch() {
        launch()
        let allow = springboard.alerts.buttons["Allow"]
        XCTAssertFalse(allow.waitForExistence(timeout: 2), "a first launch asks nothing")
        capture("00a-first-launch-grid")
        tab("Current Focus")
        capture("00b-first-launch-focus")
        tab("All Habits")

        openAddHabit()
        app.typeText("Meditate")
        tap(app.buttons["Save"])
        _ = line("Meditate")
        capture("00d-first-habit-grid")
        tab("Current Focus")
        capture("00e-first-habit-focus")
        tab("All Habits")
        line("Meditate").tap()
        let addReminder = app.buttons["Add Reminder"]
        scroll(to: addReminder)
        addReminder.tap()
        tap(app.buttons["Save"])
        capture("00c-first-reminder-permission", after: allow)
        allow.tap()
        XCTAssertTrue(allow.waitForNonExistence(timeout: 5), "the prompt closes")
    }

    func testEveryScreen() {
        AppDriver(timeZone: timeZone).seed(forScreens: true)
        launch()
        capture("01-grid")
        // The room above the grid folds away, and the last habits come up, one of them with no picture. At the accessibility
        // sizes that picture is of the ones between: `40a` has the last.
        app.swipeUp()
        if isAccessibilitySize {
            capture("01b-grid-lower")
            scrollToTheGridsEnd()
        } else {
            scrollToTheGridsEnd()
            capture("01b-grid-lower")
        }
        scrollToTheGridsTop()

        line("Meditate").press(forDuration: 1)
        let dayOff = app.buttons["Day Off"]
        XCTAssertTrue(dayOff.waitForExistence(timeout: 5), "the habit's actions")
        capture("02-grid-habit-actions")
        dismissMenu(until: dayOff)

        cell("Meditate", yesterday).tap()
        capture("03-day-sheet-past", after: app.buttons["Day Off"])
        closeSheet()
        cell("Journal", "today").tap()
        // A mood is named by its word.
        capture("04-day-sheet-values-today", after: app.buttons["Great"])
        closeSheet()
        // A habit whose grades say what they mean has them in rows.
        _ = line("Deep work block")
        cell("Deep work block", "today").tap()
        capture("04b-day-sheet-meanings", after: app.buttons["A"])
        closeSheet()

        // Details is one page: its top, the day's options from Today, then further down to its end.
        line("Meditate").tap()
        capture("05-details", after: app.staticTexts["Last 7 Days"])
        tap(app.buttons["Day Options"])
        capture("07-details-day-options", after: app.buttons["Close"])
        closeSheet()
        // The habit has no why. The keyboard comes up for one, and nothing typed leaves nothing to discard.
        let whyRow = app.buttons["whyRow"]
        scroll(to: whyRow)
        whyRow.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "the keyboard for a new why")
        capture("11d-why-add", after: app.staticTexts["Needs a few words"])
        cancel()
        // Each card under the top bar in its turn, whole.
        for (heading, next, number, title) in [
            ("Last 7 Days", "Why", "05b", "details-lower"),
            ("Why", "Recent Days", "05c", "details-why-none"),
            ("Recent Days", "By Month", "05d", "details-recent-days"),
            ("By Month", "Reminders", "05e", "details-by-month"),
            ("Reminders", "Apple Health", "10", "details-reminders"),
        ] {
            capture(number, title, from: app.staticTexts[heading], upTo: app.staticTexts[next])
        }
        let deleteHabit = app.buttons["Delete Habit"]
        scroll(to: deleteHabit)
        capture("10b-details-end")
        deleteHabit.tap()
        capture("06-details-delete-alert", after: app.alerts.firstMatch)
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5), "the alert closes")
        tap(app.buttons["Add Reminder"])
        capture("11-reminder-add", after: app.buttons["Cancel"])
        cancel()
        tap(app.buttons.matching(identifier: "reminderRow").firstMatch)
        capture("11b-reminder-edit", after: app.buttons["Cancel"])
        // The rest of it, at the accessibility sizes, where it's longer than the screen. From under the time wheel, which a
        // swipe would turn.
        let removeReminder = app.buttons["Remove Reminder"]
        for number in ["11c", "11c2"] where removeReminder.frame.maxY > app.frame.maxY {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)))
            capture("\(number)-reminder-edit-lower")
        }
        XCTAssertLessThanOrEqual(removeReminder.frame.maxY, app.frame.maxY, "the form's end")
        cancel()
        tap(app.buttons["All Check-Ins"])
        let deleteCheckIns = app.buttons["Delete Check-Ins"]
        capture("08-details-checkins", after: deleteCheckIns)
        // A swipe shows Remove, which the walk leaves untapped, and a swipe back hides it. A month's heading is a
        // cell too, so the check-in is found by its own identifier.
        let firstCheckIn = app.descendants(matching: .any).matching(identifier: "checkInRow").firstMatch
        firstCheckIn.swipeLeft()
        let swipedRemove = app.buttons["Remove"]
        capture("08b-details-checkins-remove", after: swipedRemove)
        firstCheckIn.swipeRight()
        XCTAssertTrue(swipedRemove.waitForNonExistence(timeout: 5), "Remove hides")
        deleteCheckIns.tap()
        capture("09-details-bulk-delete", after: app.buttons["Through a Date"])
        // Its button asks once more, and the walk cancels.
        let deleteSome = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "Delete [0-9]+ Check-Ins?"))
            .firstMatch
        scroll(to: deleteSome)
        deleteSome.tap()
        capture("09b-details-bulk-delete-question", after: app.alerts.firstMatch)
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5), "the question closes")
        closeSheet()
        back()
        tap(app.navigationBars.buttons["Edit"])
        capture("12-habit-edit", after: app.staticTexts["Edit Habit"])
        // The two fields that open in place.
        for name in ["Days", "Time of Day"] {
            let row = app.buttons[name]
            scroll(to: row)
            row.tap()
        }
        capture("13-habit-edit-open")
        app.swipeUp()
        capture("13b-habit-edit-lower")
        // With something changed, Cancel asks, and the walk discards it.
        let evening = app.switches["Evening"]
        scroll(to: evening)
        evening.tap()
        app.buttons["Cancel"].firstMatch.tap()
        let discard = app.buttons["Discard Changes"]
        capture("13c-habit-edit-discard", after: discard)
        discard.tap()
        XCTAssertTrue(app.staticTexts["Edit Habit"].waitForNonExistence(timeout: 5), "the form closes")
        back()

        line("Take vitamins").tap()
        scroll(to: app.buttons["Add Reminder"])
        capture(
            "14", "details-reminders-none", from: app.staticTexts["Reminders"], upTo: app.staticTexts["Apple Health"])
        // When it checks itself in. Saving it would have the iPhone ask, so the walk only looks.
        let healthRow = app.buttons["healthRow"]
        scroll(to: healthRow)
        healthRow.tap()
        capture("14f-health-rule-add", after: app.staticTexts["Apple Health"].firstMatch)
        cancel()
        setAsideAndBringBack()

        // A mood habit's details offer its five values.
        line("Journal").tap()
        capture("14b-details-values", after: app.buttons["Great"])
        back()

        // A grade habit that says what counts, and what its grades mean, on details and on its form.
        line("Deep work block").tap()
        capture("14c-details-meanings", after: app.buttons["A"])
        tap(app.navigationBars.buttons["Edit"])
        let meanings = app.buttons["What Grades Mean"]
        scroll(to: meanings)
        capture("14d-habit-edit-what-counts")
        meanings.tap()
        XCTAssertTrue(
            app.textFields["What A means"].waitForExistence(timeout: 5), "each line says which grade it's for")
        app.swipeUp()
        capture("14e-habit-edit-meanings")
        cancel()
        back()

        // A new habit's picture: none yet, the one suggested as a word ends, the few to choose from, and a name that
        // matches nothing.
        openAddHabit()
        capture("15-habit-add")
        app.typeText("Read ")
        let picture = app.buttons["Change the picture"]
        capture("15b-habit-add-suggested", after: picture)
        picture.tap()
        capture("15c-habit-add-pictures", after: app.buttons["None"])
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "Zzyzx ")
        let noMatch = app.staticTexts["No picture matches this name. Tap to choose one."]
        capture("15d-habit-add-no-match", after: noMatch)
        // Ready to save, with the keyboard down: the panda stands under it, but not at the accessibility sizes. Return is
        // typed right behind the name, so it can reach the form in one change with the last letters.
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + "Water the plants\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "the keyboard closes")
        XCTAssertTrue(noMatch.waitForNonExistence(timeout: 5), "a picture is suggested")
        if !isAccessibilitySize {
            let ready = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label BEGINSWITH 'Ready when you are'")).firstMatch
            XCTAssertTrue(ready.waitForExistence(timeout: 5), "the panda beside what a new habit is ready for")
            XCTAssertLessThan(ready.frame.maxY, app.frame.maxY, "the panda is in view")
        }
        capture("15e-habit-add-ready")
        app.buttons["Cancel"].firstMatch.tap()
        tap(discard)
        XCTAssertTrue(app.staticTexts["Add Habit"].waitForNonExistence(timeout: 5), "the form closes")
        tap(app.buttons["Reorder Habits"])
        capture("16-reorder", after: app.staticTexts["Reorder Habits"])
        // With a habit moved, Cancel asks, and the walk discards it. The grid's own button is still behind the sheet.
        let handles = app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH 'Reorder ' AND label != 'Reorder Habits'"))
        handles.element(boundBy: 2).press(
            forDuration: 0.5, thenDragTo: handles.element(boundBy: 0), withVelocity: .slow, thenHoldForDuration: 0.3)
        capture("16b-reorder-moved")
        app.buttons["Cancel"].firstMatch.tap()
        capture("16c-reorder-discard", after: discard)
        discard.tap()
        XCTAssertTrue(app.staticTexts["Reorder Habits"].waitForNonExistence(timeout: 5), "the sheet closes")

        tap(app.buttons["Settings"])
        let backup = app.buttons["Backup"].firstMatch
        capture("17-settings", after: backup)
        backup.tap()
        capture("18-backup", after: app.buttons["Back Up Now"])
        back()
        back()

        tab("Current Focus")
        let focusRow = app.buttons.matching(identifier: "focusRow").firstMatch
        capture("19-focus", after: focusRow)
        focusRow.press(forDuration: 1)
        capture("20-focus-day-options", after: app.buttons["Day Off"])
        closeSheet()
        // The day's other times, and the end of it. Then back, so nothing is finished.
        for (button, name) in [
            ("Finish Up Morning", "20b-focus-afternoon"), ("Finish Up Afternoon", "20c-focus-evening"),
            ("End the Day", "20d-focus-finished"),
        ] {
            tap(app.buttons[button])
            // The toast is over what's next.
            XCTAssertTrue(app.buttons["Undo"].waitForNonExistence(timeout: 15), "the toast closes")
            capture(name)
        }
        tap(app.buttons["Morning"])
        capture("20e-focus-went-back", after: app.buttons["Finish Up Morning"])
        waitForNoToast()
        tab("All Habits")

        // A check-in, a day off, and a removal, each undone, so the data is as seeded again.
        _ = line("Make the bed")
        cell("Make the bed", "today").tap()
        toast("21-toast-check-in")
        line("Make the bed").press(forDuration: 1)
        tap(app.buttons["Day Off"])
        toast("22-toast-day-off")
        cell("Meditate", yesterday).tap()
        let remove = app.buttons["Remove"].firstMatch
        if remove.waitForExistence(timeout: 2) {
            remove.tap()
            toast("23-toast-removed")
        } else {
            // Some years' seed leaves the day empty: check in, and remove that, which leaves the data as seeded.
            tap(app.buttons["Check In"])
            cell("Meditate", yesterday).tap()
            tap(remove)
            capture("23-toast-removed", after: app.buttons["Undo"])
        }

        // A name too long for the badge to be beside it, with the badge under it, and a mood too low to count, which has
        // no badge and no panda.
        waitForNoToast()
        _ = find(Self.longName)
        cell(Self.longName, "today").tap()
        toast("25-toast-long-name")
        openDay("Energy level", "today")
        tap(app.buttons["Bad"])
        toast("26-toast-low-mood")

        // A check-in on a habit's page: the badge is on the Last 7 Days card, and the panda in the message's corner. At the
        // accessibility sizes the page is scrolled until only the button's foot is under the top bar, so that the card's
        // top is above the message.
        scrollToTheGridsTop()
        line("Make the bed").tap()
        let checkIn = app.buttons["Check In"].firstMatch
        XCTAssertTrue(checkIn.waitForExistence(timeout: 10), "the habit's page")
        if isAccessibilitySize {
            scroll(checkIn, toStartAt: app.navigationBars.firstMatch.frame.maxY + 30 - checkIn.frame.height)
        }
        checkIn.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: -12)).tap()
        toast("27-toast-details")
        back()

        // A check-in from Current Focus, whose toast shows above Finish Up.
        tab("Current Focus")
        answer(focusRow)
        toast("24-toast-focus")
    }

    /// The marks only the walk's own habits have, each on the grid, on its habit's page, and in a day's options, then all of
    /// them on Current Focus. Yesterday has the one to see, since the largest text size shows only two or three days.
    func testEveryMark() {
        AppDriver(timeZone: timeZone).seed(forScreens: true)
        launch()
        // At the default text size, the end of the grid has them all, which is `01b`. At the largest, it's the last few
        // screens, and the last habit isn't there yet.
        if isAccessibilitySize {
            let last = lastCell
            capture("40a", "marks-grid", from: find(Self.longName), through: last, under: datesBottom)
        }

        // An amount a day toward a weekly total: today's quick amounts, then the page.
        openDay("Practice guitar", "today")
        capture("42a-number-day-options", after: app.buttons["Other Amount"])
        closeSheet()
        captureDetails(of: "Practice guitar", "42b-number-details", days: "42c-number-details-days")

        // Aiming above 7 a week, with a day done twice.
        openDay("Drink water", yesterday)
        capture("43a-several-day-options", after: app.buttons["Day Off"])
        closeSheet()
        captureDetails(of: "Drink water", "43b-several-details", days: "43c-several-details-days")

        // A mood too low to count.
        openDay("Energy level", yesterday)
        capture("44a-low-mood-day-options", after: app.buttons["Bad"])
        closeSheet()
        captureDetails(of: "Energy level", "44b-low-mood-details", days: "44c-low-mood-details-days")

        // A miss, by a habit whose name takes two lines.
        openDay(Self.longName, yesterday)
        capture("45a-miss-day-options", after: app.buttons["Missed"])
        closeSheet()
        captureDetails(of: Self.longName, "45b-long-name-details", days: "45c-miss-details-days")

        // The same habit's why, on its page and in its sheet, where the line under the switch says who can see it.
        find(Self.longName).tap()
        capture("45d", "why-details", from: app.staticTexts["Why"], upTo: app.staticTexts["Recent Days"])
        let whyRow = app.buttons["whyRow"]
        scroll(to: whyRow)
        whyRow.tap()
        capture("45e-why-edit", after: app.staticTexts["Only the habit's page shows it."])
        let inReminders = app.switches["Show in Reminders"].firstMatch
        // The switch itself, at the row's end.
        inReminders.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(CGVector(dx: -30, dy: 0))
            .tap()
        XCTAssertEqual(inReminders.value as? String, "1", "the switch is on")
        capture("45f-why-edit-in-reminders")
        app.buttons["Cancel"].firstMatch.tap()
        tap(app.buttons["Discard Changes"])
        XCTAssertTrue(app.staticTexts["Edit Why"].waitForNonExistence(timeout: 5), "the sheet closes")
        back()

        // Never checked in.
        captureDetails(of: "Floss", "46a-new-details", days: "46b-new-details-days")

        // The evening has the most habits, so it scrolls: under the stops, which stay put, or with them at the accessibility
        // sizes, where the top bar's title takes over from them.
        tab("Current Focus")
        for window in ["Morning", "Afternoon"] {
            tap(app.buttons["Finish Up \(window)"])
            XCTAssertTrue(app.buttons["Undo"].waitForNonExistence(timeout: 15), "the toast closes")
        }
        let rows = app.buttons.matching(identifier: "focusRow")
        XCTAssertTrue(rows["Floss"].waitForExistence(timeout: 5), "the evening's habits")
        XCTAssertFalse(app.navigationBars.staticTexts["Evening"].isHittable, "the stops say it's the evening")
        let stops = app.descendants(matching: .any).matching(identifier: "focusTop").firstMatch
        let stopsPlace = stops.frame
        capture(
            "41a", "marks-focus-scrolled", from: rows["Drink water"], through: rows["Floss"],
            under: isAccessibilitySize ? nil : stopsPlace.maxY, above: app.buttons["End the Day"].frame.minY)
        if isAccessibilitySize {
            XCTAssertTrue(app.navigationBars.staticTexts["Evening"].exists, "the top bar says it's the evening")
        } else {
            XCTAssertEqual(stops.frame, stopsPlace, "the stops stay put")
        }

        // Back to the afternoon, whose last answer clears it: its message has a mark for each habit.
        for _ in 0..<8 where stops.frame.minY < 0 {
            app.scrollViews.firstMatch.swipeDown()
        }
        tap(app.buttons["Afternoon"])
        XCTAssertTrue(app.buttons["Finish Up Afternoon"].waitForExistence(timeout: 5), "the afternoon again")
        for habit in rows.allElementsBoundByIndex.map(\.label) {
            answer(rows[habit])
        }
        // A finished stop is a button, and the message is still up.
        XCTAssertTrue(app.buttons["Afternoon"].waitForExistence(timeout: 5), "the afternoon is finished")
        capture("47-focus-cleared", after: app.buttons["Undo"])
    }

    /// The skies of the other hours, on the screens that show the most of them.
    func testTheSkies() {
        for (hour, name) in [(8, "morning"), (20, "evening")] {
            timeZone = Self.timeZone(atHour: hour)
            AppDriver(timeZone: timeZone).seed(forScreens: true)
            launch()
            capture("30-\(name)-grid")
            line("Deep work block").tap()
            capture("31-\(name)-details", after: app.staticTexts["Last 7 Days"])
            let allCheckIns = app.buttons["All Check-Ins"]
            scroll(to: allCheckIns)
            allCheckIns.tap()
            capture("32-\(name)-checkins", after: app.buttons["Delete Check-Ins"])
            tab("Current Focus")
            capture("33-\(name)-focus", after: app.buttons.matching(identifier: "focusRow").firstMatch)
            // A name on two lines, which ends before the sun or moon.
            tab("All Habits")
            back()
            back()
            find(Self.longName).tap()
            capture("34-\(name)-details-long-name", after: app.staticTexts["Last 7 Days"])
        }
    }

    // MARK: - Steps

    private var gridTitle: XCUIElement { app.staticTexts["HabitPanda"] }

    /// The walk's own habit whose name takes two lines on its page.
    private static let longName = "No phone for an hour before bed"

    /// Whether the text is at one of the accessibility sizes, where some screens leave the panda out.
    private var isAccessibilitySize: Bool {
        UITraitCollection.current.preferredContentSizeCategory.isAccessibilityCategory
    }

    /// Launches the app to the grid, over the data it has.
    private func launch() {
        app.launchArguments = []
        app.launchEnvironment = AppDriver.environment(timeZone)
        app.launch()
        XCTAssertTrue(gridTitle.waitForExistence(timeout: 30), "the grid")
    }

    /// A time zone where the clock now reads `hour`, and some minutes. One of the zones that are whole hours from GMT,
    /// whose names count westward: it's five hours later in "Etc/GMT-5".
    private static func timeZone(atHour hour: Int) -> TimeZone? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let hours = (hour - calendar.component(.hour, from: .now) + 24 + 11) % 24 - 11
        return TimeZone(identifier: "Etc/GMT\(hours > 0 ? "-" : "+")\(abs(hours))")
    }

    /// Waits for `element`, which shows the screen is up, then for the animations to end, and saves the screen.
    private func capture(_ name: String, after element: XCUIElement? = nil) {
        if let element {
            XCTAssertTrue(element.waitForExistence(timeout: 10), "\(name): \(element)")
        }
        sleep(1)
        do {
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appending(path: "\(name).png"))
        } catch {
            XCTFail("\(name): \(error)")
        }
    }

    /// Saves what's from `first` on, under the top bar, or under `top`: through `last`, or up to the heading `next`. What
    /// doesn't fit above the tab bar, or above `bottom`, is in more pictures, as far as the page goes: `05b-…`, then
    /// `05b2-…`.
    private func capture(
        _ number: String, _ title: String, from first: XCUIElement, through last: XCUIElement? = nil,
        upTo next: XCUIElement? = nil, under top: CGFloat? = nil, above bottom: CGFloat? = nil
    ) {
        let top = top ?? underTheBar
        let bottom = bottom ?? aboveTheTabs
        guard let end = last ?? next else { return XCTFail("\(number): where it ends") }
        // A card ends some way above the next heading.
        let room: CGFloat = last == nil ? 26 : 0
        XCTAssertTrue(first.waitForExistence(timeout: 10), "\(number): \(first)")
        scroll(first, toStartAt: top)
        capture("\(number)-\(title)")
        for part in 2..<8 {
            // The grid has only the habits near the screen.
            if end.exists {
                let left = (last == nil ? end.frame.minY : end.frame.maxY) - room - bottom
                let start = end.frame.minY
                guard left > 1 else { return }
                scroll(end, toStartAt: start - max(3, min(left, bottom - top - 60)))
                guard abs(end.frame.minY - start) > 1 else { return }
            } else {
                drag(by: -min(bottom - top - 60, 440))
            }
            capture("\(number)\(part)-\(title)")
        }
        XCTFail("\(number): it doesn't end")
    }

    /// Saves a habit's page from its top, and from its recent days on, with the month under them, unless the first picture
    /// has the recent days whole. Then goes back to the grid.
    private func captureDetails(of habit: String, _ name: String, days: String) {
        find(habit).tap()
        capture(name, after: app.staticTexts["Last 7 Days"])
        if app.staticTexts["Reminders"].frame.minY > aboveTheTabs {
            scroll(app.staticTexts["Recent Days"], toStartAt: underTheBar)
            capture(days)
        }
        back()
    }

    /// Saves the toast an action showed, then undoes the action with the toast's Undo.
    private func toast(_ name: String) {
        let undo = app.buttons["Undo"]
        capture(name, after: undo)
        undo.tap()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 5), "\(name): the toast closes")
    }

    /// From the end of a habit's page: sets it aside, goes to it from the line at the grid's end, and brings it back. Ends
    /// on the grid.
    private func setAsideAndBringBack() {
        let setAside = app.buttons["Set Aside"]
        scroll(to: setAside)
        setAside.tap()
        capture("14g-details-set-aside-toast", after: app.buttons["Undo"])
        waitForNoToast()
        back()
        let line = app.buttons["setAsideLine"]
        for _ in 0..<20 where !(line.exists && line.isHittable) { app.swipeUp() }
        app.swipeUp()
        capture("14h-grid-set-aside", after: line)
        XCTAssertLessThanOrEqual(line.frame.maxY, aboveTheTabs + 1, "the line is clear of the tab bar")
        line.tap()
        let row = app.buttons["setAsideRow"].firstMatch
        capture("14i-set-aside", after: row)
        row.tap()
        let bringBack = app.buttons["Bring Back"]
        capture("14j-details-set-aside", after: bringBack)
        scroll(to: bringBack)
        bringBack.tap()
        XCTAssertTrue(bringBack.waitForNonExistence(timeout: 5), "it's back")
        waitForNoToast()
        back()
        back()
        XCTAssertTrue(line.waitForNonExistence(timeout: 5), "nothing is set aside")
        scrollToTheGridsTop()
    }

    /// Answers a habit on Current Focus with a tap on its ring, once no toast shows.
    private func answer(_ row: XCUIElement) {
        waitForNoToast()
        // The page is still where the walk left it, and a row above the screen would be scrolled to as it's tapped.
        XCTAssertTrue(row.waitForExistence(timeout: 10), "a habit to check in")
        clearTheBar(row)
        // The ring is at the row's end, and the row is one element. At the accessibility sizes the ring is at its top.
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0))
            .withOffset(CGVector(dx: 0, dy: min(row.frame.height / 2, 50))).tap()
        // A grade, a mood, or a number opens the day's options instead. Waiting for them first would let the toast time
        // out.
        if !app.buttons["Undo"].waitForExistence(timeout: 3) {
            for answer in ["Great", "A", "Day Off"] where app.buttons[answer].exists {
                app.buttons[answer].tap()
                break
            }
        }
    }

    /// Waits until no toast shows, since the last one's Undo would be taken for the next one's.
    private func waitForNoToast() {
        XCTAssertTrue(app.buttons["Undo"].waitForNonExistence(timeout: 10), "the last toast closes")
    }

    /// A habit's line on the grid, scrolled out from under the top bar, which would take a tap meant for it.
    private func line(_ habit: String) -> XCUIElement {
        // Its days' labels start with the name, and the line's is the name.
        let line = app.buttons[habit]
        XCTAssertTrue(line.waitForExistence(timeout: 10), habit)
        clearTheBar(line)
        return line
    }

    /// A habit's line on the grid, wherever it is, brought right under the dates, or as near to them as the grid's end
    /// allows. The grid has only the habits near the screen.
    private func find(_ habit: String) -> XCUIElement {
        let line = app.buttons[habit]
        XCTAssertTrue(gridTitle.waitForExistence(timeout: 10), "the grid")
        for _ in 0..<12 where !line.exists {
            app.swipeUp()
        }
        XCTAssertTrue(line.exists, habit)
        scroll(line, toStartAt: datesBottom)
        return line
    }

    /// Today's cell of the grid's last habit.
    private var lastCell: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Floss, today,'")).firstMatch
    }

    /// Scrolls the grid as far as it goes, where the last habit's days are clear of the tab bar.
    private func scrollToTheGridsEnd() {
        var end: CGFloat?
        for _ in 0..<20 {
            app.swipeUp()
            guard lastCell.exists else { continue }
            let now = lastCell.frame.maxY
            if let end, abs(now - end) < 1 { break }
            end = now
        }
        XCTAssertTrue(lastCell.isHittable, "the last habit can be tapped")
        XCTAssertLessThanOrEqual(lastCell.frame.maxY, aboveTheTabs + 1, "the last habit is clear of the tab bar")
    }

    private func scrollToTheGridsTop() {
        let first = app.buttons["Make the bed"]
        for _ in 0..<20 where !first.exists || first.frame.minY < datesBottom {
            app.swipeDown()
        }
        XCTAssertTrue(first.isHittable, "the first habit")
    }

    /// Opens a day's options from the grid with a tap, for a past day, or for today when the habit's tap asks for a value.
    private func openDay(_ habit: String, _ day: String) {
        _ = find(habit)
        cell(habit, day).tap()
    }

    /// Where a page is clear of the top bar, and of the blur under it.
    private var underTheBar: CGFloat { app.navigationBars.firstMatch.frame.maxY + 24 }

    /// Where the tab bar starts.
    private var aboveTheTabs: CGFloat { app.frame.maxY - 84 }

    /// Where the grid's dates end, which its habits scroll under.
    private var datesBottom: CGFloat {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Today, '")).firstMatch.frame
            .maxY
    }

    /// Scrolls until `element` starts at `top`, or as near to it as the page's ends allow.
    private func scroll(_ element: XCUIElement, toStartAt top: CGFloat) {
        for _ in 0..<15 {
            let start = element.frame.minY
            guard abs(top - start) > 2 else { return }
            drag(by: min(max(top - start, -440), 440))
            if abs(element.frame.minY - start) < 1 { return }
        }
        XCTFail("\(element) isn't at \(top)")
    }

    /// Scrolls the page by exactly `distance`, down the side, clear of the cards. The page starts to move once the finger
    /// has gone 10 points, and a drag much faster than this leaves it going on by itself, whatever the hold at its end.
    private func drag(by distance: CGFloat) {
        let travel = distance + (distance < 0 ? -10 : 10)
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.52))
            .withOffset(CGVector(dx: 8, dy: -travel / 2))
        start.press(
            forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: travel)), withVelocity: 200,
            thenHoldForDuration: 0.3)
    }

    /// Scrolls `element` down out from under the top bar.
    private func clearTheBar(_ element: XCUIElement) {
        let bar = app.navigationBars.firstMatch
        for _ in 0..<5 where element.frame.minY < bar.frame.maxY {
            app.scrollViews.firstMatch.swipeDown()
        }
    }

    /// Swipes up until `element` can be tapped, as for what's at the end of a page.
    private func scroll(to element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "\(element)")
        for _ in 0..<10 where !element.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "\(element) is in view")
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "\(element)")
        element.tap()
    }

    private func cell(_ habit: String, _ day: String) -> XCUIElement {
        let cell = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(habit), \(day),")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 10), "\(habit), \(day)")
        return cell
    }

    /// How a cell names yesterday (`GridDay.spoken`).
    private var yesterday: String {
        let date = Date.now.addingTimeInterval(-24 * 60 * 60)
        let style = Date.FormatStyle(timeZone: timeZone ?? .current)
        return date.formatted(style.weekday(.wide).month(.wide).day())
    }

    /// Opens Add Habit, with the keyboard up for its name.
    private func openAddHabit() {
        tap(app.buttons["Add Habit"].firstMatch)
        XCTAssertTrue(app.staticTexts["Add Habit"].waitForExistence(timeout: 5), "Add Habit")
        // The keyboard explains swipe typing the first time it shows.
        let keyboardTip = app.buttons["Continue"]
        if keyboardTip.waitForExistence(timeout: 2) { keyboardTip.tap() }
        // Empty, it shows an example, which VoiceOver reads as a hint: the field still has to say what it is.
        XCTAssertTrue(app.textFields["Name"].exists, "the name field has a name")
    }

    /// Closes a menu by tapping outside it, and waits until `item` is gone, so the next tap can't land on the menu.
    /// Menus have no element to tap for this, and a tap in the status bar doesn't reach them, so the tap goes low at
    /// the left, which is clear of the menu even at the largest text size, where it takes most of the screen.
    private func dismissMenu(until item: XCUIElement) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.9)).tap()
        XCTAssertTrue(item.waitForNonExistence(timeout: 5), "the menu closes")
    }

    private func closeSheet() {
        let close = app.buttons["Close"].firstMatch
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5), "the sheet closes")
    }

    private func cancel() {
        let cancel = app.buttons["Cancel"].firstMatch
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5), "the form closes")
    }

    private func back() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        sleep(1)
    }

    private func tab(_ name: String) {
        let tabBarButton = app.tabBars.buttons[name]
        (tabBarButton.exists ? tabBarButton : app.buttons[name].firstMatch).tap()
        sleep(1)
    }
}
