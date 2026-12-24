import XCTest

/// Opens every screen of the HabitPanda that scripts/screens.sh installed and saves a screenshot of each, for
/// `make screens`. The script sets the simulator's appearance and text size between runs, and each run seeds the
/// same synthetic data, so runs before and after a change show the same thing. The walk only looks: every menu,
/// sheet, form, swipe, and alert it opens, it closes without acting. Its exceptions are the first launch, which adds a
/// habit and a reminder before anything is seeded, Finish Up on Current Focus, which it undoes, and the end, where it
/// shows four toasts and undoes each at once. The app runs in a time zone where it's afternoon, whenever the walk does,
/// so its sky is the same from run to run and midnight doesn't pass in the middle.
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
        AppDriver(timeZone: timeZone).seed()
        launch()
        capture("01-grid")
        // The room above the grid folds away, and the last habits come up, one of them with no picture.
        app.swipeUp()
        capture("01b-grid-lower")
        app.swipeDown()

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
        app.swipeUp()
        capture("05b-details-lower")
        // At the larger sizes, the recent days and the month are each a screen of their own, above the next heading.
        for (next, name) in [("By Month", "05c-details-recent-days"), ("Reminders", "05d-details-by-month")] {
            let heading = app.staticTexts[next]
            for _ in 0..<8 where heading.frame.minY > app.frame.maxY * 0.8 {
                app.swipeUp(velocity: .slow)
            }
            capture(name)
        }
        let deleteHabit = app.buttons["Delete Habit"]
        scroll(to: deleteHabit)
        capture("10-details-reminders")
        deleteHabit.tap()
        capture("06-details-delete-alert", after: app.alerts.firstMatch)
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5), "the alert closes")
        tap(app.buttons["Add Reminder"])
        capture("11-reminder-add", after: app.buttons["Cancel"])
        cancel()
        tap(app.buttons.matching(identifier: "reminderRow").firstMatch)
        capture("11b-reminder-edit", after: app.buttons["Cancel"])
        // It scrolls only at the accessibility sizes. From under the time wheel, which a swipe would turn.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)))
        capture("11c-reminder-edit-lower")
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
        scroll(to: app.buttons["Delete Habit"])
        capture("14-details-reminders-none", after: app.buttons["Add Reminder"])
        back()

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
        for (window, name) in [
            ("Morning", "20b-focus-afternoon"), ("Afternoon", "20c-focus-evening"), ("Evening", "20d-focus-finished"),
        ] {
            tap(app.buttons["Finish Up \(window)"])
            // The toast is over what's next.
            XCTAssertTrue(app.buttons["Undo"].waitForNonExistence(timeout: 15), "the toast closes")
            capture(name)
        }
        for _ in 0..<3 {
            let undoFinish = app.buttons["Undo Last Finish"]
            scroll(to: undoFinish)
            undoFinish.tap()
            sleep(1)
        }
        XCTAssertTrue(app.buttons["Finish Up Morning"].waitForExistence(timeout: 5), "nothing is finished")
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

        // A check-in from Current Focus, whose toast shows above Finish Up.
        tab("Current Focus")
        let undo = app.buttons["Undo"]
        if undo.exists {
            // The last toast, from the grid, would be taken for this one.
            XCTAssertTrue(undo.waitForNonExistence(timeout: 10), "the grid's toast closes")
        }
        // The page is still where the walk left it, and a row above the screen would be scrolled to as it's tapped.
        XCTAssertTrue(focusRow.waitForExistence(timeout: 10), "a habit to check in")
        clearTheBar(focusRow)
        // The ring is at the row's end, and the row is one element. At the accessibility sizes the ring is at its top.
        focusRow.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0))
            .withOffset(CGVector(dx: 0, dy: min(focusRow.frame.height / 2, 50))).tap()
        // A grade or mood opens its values instead. Waiting for them first would let the toast time out.
        if !undo.waitForExistence(timeout: 3) {
            for value in ["Great", "A"] where app.buttons[value].exists {
                app.buttons[value].tap()
                break
            }
        }
        toast("24-toast-focus")
    }

    /// The skies of the other hours, on the screens that show the most of them.
    func testTheSkies() {
        for (hour, name) in [(8, "morning"), (20, "evening")] {
            timeZone = Self.timeZone(atHour: hour)
            AppDriver(timeZone: timeZone).seed()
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
        }
    }

    // MARK: - Steps

    private var gridTitle: XCUIElement { app.staticTexts["HabitPanda"] }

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

    /// Saves the toast an action showed, then undoes the action with the toast's Undo.
    private func toast(_ name: String) {
        let undo = app.buttons["Undo"]
        capture(name, after: undo)
        undo.tap()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 5), "\(name): the toast closes")
    }

    /// A habit's line on the grid, scrolled out from under the top bar, which would take a tap meant for it.
    private func line(_ habit: String) -> XCUIElement {
        // Its days' labels start with the name, and the line's is the name.
        let line = app.buttons[habit]
        XCTAssertTrue(line.waitForExistence(timeout: 10), habit)
        clearTheBar(line)
        return line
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
