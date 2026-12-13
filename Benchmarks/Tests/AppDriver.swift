import OSLog
import XCTest

/// Drives the HabitPanda that scripts/bench.sh installed on the simulator. The benchmarks use XCTest, not Swift
/// Testing: UI automation and `measure(metrics:)` exist only there.
@MainActor
struct AppDriver {
    let app = XCUIApplication(bundleIdentifier: "nyc.tmn.HabitPandaSwiftUI")
    /// Years of synthetic data, from `make bench` (TEST_RUNNER_BENCH_YEARS).
    let years = Int(ProcessInfo.processInfo.environment["BENCH_YEARS"] ?? "") ?? 1
    /// The habit the grid's check-ins and the details screen use: a plain success habit, due every day.
    let habitName = "Make the bed"

    private let marker = Logger(subsystem: "nyc.tmn.HabitPandaBenchmarks", category: "marker")

    /// Replaces the app's data with `years` of synthetic data, then quits it, so the next launch is a plain one.
    func seed() {
        app.launchArguments = ["-benchmarkSeedYears", String(years)]
        app.launch()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 5) {
            allow.tap()
        }
        XCTAssertTrue(gridTitle.waitForExistence(timeout: 300), "the grid after seeding")
        app.terminate()
    }

    /// Launches to the grid. With `logSQL`, Core Data logs every statement it sends to SQLite.
    func launch(logSQL: Bool = false) {
        app.launchArguments = logSQL ? ["-com.apple.CoreData.SQLDebug", "1"] : []
        app.launch()
        waitForGrid()
    }

    /// Runs one action between markers in the log, so scripts/bench.sh can tell which statements belong to it.
    func step(_ name: String, _ action: () -> Void) {
        marker.notice("BENCH BEGIN \(name, privacy: .public)")
        action()
        // Work the app schedules for later (a Task, the chart's computation) lands inside the step.
        sleep(2)
        marker.notice("BENCH END \(name, privacy: .public)")
    }

    var gridTitle: XCUIElement { app.staticTexts["HabitPanda 🐼"] }

    func waitForGrid() {
        XCTAssertTrue(gridTitle.waitForExistence(timeout: 30), "the grid")
    }

    /// Finds the grid and the habit's title without acting on them: the queries the grid's actions make, alone.
    func lookAtTheGrid() {
        waitForGrid()
        XCTAssertTrue(habitTitle.exists, "the habit on the grid")
    }

    func openCurrentFocus() {
        tab("Current Focus")
        XCTAssertTrue(app.buttons["Check In!"].firstMatch.waitForExistence(timeout: 10), "Current Focus's habits")
    }

    func openAllHabits() {
        tab("All Habits")
        waitForGrid()
    }

    /// Checks in the first habit Current Focus offers, which then leaves the list.
    func checkInFromCurrentFocus() {
        let button = app.buttons["Check In!"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), "a habit to check in")
        button.tap()
        chooseDayAndValue()
    }

    /// Checks in by tapping the habit's cell for today, and waits for the cell to show it.
    func checkInFromGrid() {
        let before = todayCell.label
        todayCell.tap()
        let changed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label != %@", before), object: todayCell)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 10), .completed, "the cell shows the check-in")
    }

    func openDetails() {
        habitTitle.tap()
        XCTAssertTrue(app.buttons["Summary"].waitForExistence(timeout: 10), "the details screen")
    }

    func selectSegment(_ name: String) {
        let segment = app.buttons[name]
        XCTAssertTrue(segment.waitForExistence(timeout: 10), name)
        segment.tap()
    }

    func back() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        waitForGrid()
    }

    private var habitTitle: XCUIElement {
        // Its days' labels start with the name, and the title's ends with it.
        app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", habitName)).firstMatch
    }

    private var todayCell: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(habitName), today")).firstMatch
    }

    private func tab(_ name: String) {
        let tabBarButton = app.tabBars.buttons[name]
        (tabBarButton.exists ? tabBarButton : app.buttons[name].firstMatch).tap()
    }

    /// Picks today (or yesterday, when Current Focus is wrapping up yesterday), then a value if the habit asks for
    /// one, and waits for the menu to close.
    private func chooseDayAndValue() {
        let today = app.buttons["Today"].firstMatch
        let day = today.waitForExistence(timeout: 5) ? today : app.buttons["Yesterday"].firstMatch
        XCTAssertTrue(day.exists, "a day to check in")
        day.tap()
        for value in ["😄", "A", "✅"] where app.buttons[value].firstMatch.waitForExistence(timeout: 0.5) {
            app.buttons[value].firstMatch.tap()
            break
        }
        XCTAssertTrue(day.waitForNonExistence(timeout: 5), "the menu closes")
    }
}
