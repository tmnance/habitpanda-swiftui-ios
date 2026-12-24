import OSLog
import XCTest

/// Drives the HabitPanda that scripts/bench.sh installed on the simulator. The benchmarks use XCTest, not Swift
/// Testing: UI automation and `measure(metrics:)` exist only there.
@MainActor
struct AppDriver {
    let app = XCUIApplication(bundleIdentifier: "nyc.tmn.HabitPandaSwiftUI")
    /// Where the app is told it is, or nil for the simulator's own time zone. The day and the sky follow it.
    var timeZone: TimeZone?
    /// Years of synthetic data, from `make bench` (TEST_RUNNER_BENCH_YEARS).
    let years = Int(ProcessInfo.processInfo.environment["BENCH_YEARS"] ?? "") ?? 1
    /// The habit the grid's check-ins and the details screen use: a plain success habit, due every day.
    let habitName = "Make the bed"

    private let marker = Logger(subsystem: "nyc.tmn.HabitPandaBenchmarks", category: "marker")

    /// Replaces the app's data with `years` of synthetic data, then quits it, so the next launch is a plain one. The walk
    /// through every screen adds habits of its own to it, which nothing measured should have.
    func seed(forScreens: Bool = false) {
        app.launchArguments =
            ["-benchmarkSeedYears", String(years)] + (forScreens ? ["-screensHabits", "YES"] : [])
        app.launchEnvironment = Self.environment(timeZone)
        app.launch()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 5) {
            allow.tap()
        }
        XCTAssertTrue(gridTitle.waitForExistence(timeout: 300), "the grid after seeding")
        app.terminate()
    }

    /// What launches the app in a time zone.
    static func environment(_ timeZone: TimeZone?) -> [String: String] {
        timeZone.map { ["TZ": $0.identifier] } ?? [:]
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

    var gridTitle: XCUIElement { app.staticTexts["HabitPanda"] }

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
        XCTAssertTrue(focusRows.firstMatch.waitForExistence(timeout: 10), "Current Focus's habits")
    }

    func openAllHabits() {
        tab("All Habits")
        waitForGrid()
    }

    /// Checks in the first habit Current Focus shows, with a tap on its ring, and a value in the day's options when the
    /// habit asks for one. Waits for the habit to leave the list, which it does a second after, by design.
    func checkInFromCurrentFocus() {
        let row = focusRows.firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "a habit to check in")
        let name = row.label
        // The ring is at the row's end, and the row is one element.
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        // The check-in's toast, or a mood's or a grade's values, whichever the habit brings.
        let next = app.buttons.matching(NSPredicate(format: "label IN %@", ["Undo", "Great", "A"])).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 10), "the check-in or the habit's values")
        if next.label != "Undo" {
            next.tap()
        }
        let done = focusRows.matching(NSPredicate(format: "label == %@", name)).firstMatch
        XCTAssertTrue(done.waitForNonExistence(timeout: 10), "the habit leaves the list")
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
        XCTAssertTrue(app.staticTexts["Last 7 Days"].waitForExistence(timeout: 10), "the details screen")
    }

    /// Scrolls habit details down to All Check-Ins, near the end of the page.
    func scrollToAllCheckIns() {
        XCTAssertTrue(allCheckIns.waitForExistence(timeout: 10), "All Check-Ins")
        for _ in 0..<6 where !allCheckIns.isHittable {
            app.swipeUp()
        }
    }

    /// Opens the habit's whole history from its details, and waits for the list: Delete Check-Ins can be tapped once
    /// the history is read.
    func openAllCheckIns() {
        allCheckIns.tap()
        let delete = app.buttons["Delete Check-Ins"]
        XCTAssertTrue(delete.waitForExistence(timeout: 10), "the habit's history")
        let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: delete)
        XCTAssertEqual(XCTWaiter.wait(for: [loaded], timeout: 10), .completed, "the habit's history is read")
    }

    func backToDetails() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(allCheckIns.waitForExistence(timeout: 10), "back on details")
    }

    func back() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        waitForGrid()
    }

    /// Current Focus's habits, each one element.
    private var focusRows: XCUIElementQuery { app.buttons.matching(identifier: "focusRow") }

    private var allCheckIns: XCUIElement { app.buttons["All Check-Ins"] }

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
}
