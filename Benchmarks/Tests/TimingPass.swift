import XCTest

/// The app's CPU time and memory for each action, repeated, without the SQL log's overhead. Clock time is recorded
/// too, but it includes the harness waiting for the app to settle, so CPU time is the number to compare.
@MainActor
final class TimingPass: XCTestCase {
    private func appMetrics(_ driver: AppDriver) -> [any XCTMetric] {
        [XCTCPUMetric(application: driver.app), XCTMemoryMetric(application: driver.app), XCTClockMetric()]
    }

    private func options(iterations: Int = 5) -> XCTMeasureOptions {
        let options = XCTMeasureOptions()
        options.iterationCount = iterations
        return options
    }

    func testLaunchToTheGrid() {
        let driver = AppDriver()
        driver.seed()
        driver.app.launchArguments = []
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)], options: options()) {
            driver.app.launch()
            driver.waitForGrid()
        }
    }

    /// The UI test's queries are answered by the app's process, so they count in its CPU time. This is what they cost
    /// with no action: the grid's actions make the same queries, and the other actions similar ones.
    func testHarnessOnTheGrid() {
        let driver = AppDriver()
        driver.seed()
        driver.launch()
        measure(metrics: appMetrics(driver), options: options()) {
            driver.lookAtTheGrid()
        }
    }

    func testCurrentFocusAndBack() {
        let driver = AppDriver()
        driver.seed()
        driver.launch()
        measure(metrics: appMetrics(driver), options: options()) {
            driver.openCurrentFocus()
            driver.openAllHabits()
        }
    }

    /// Three iterations: each check-in takes a habit off Current Focus, and five are due.
    func testCheckInFromCurrentFocus() {
        let driver = AppDriver()
        driver.seed()
        driver.launch()
        driver.openCurrentFocus()
        measure(metrics: appMetrics(driver), options: options(iterations: 3)) {
            driver.checkInFromCurrentFocus()
        }
    }

    func testCheckInFromTheGrid() {
        let driver = AppDriver()
        driver.seed()
        driver.launch()
        measure(metrics: appMetrics(driver), options: options()) {
            driver.checkInFromGrid()
        }
    }

    func testHabitDetailsAndBack() {
        let driver = AppDriver()
        driver.seed()
        driver.launch()
        measure(metrics: appMetrics(driver), options: options()) {
            driver.openDetails()
            driver.back()
        }
    }

    func testAllCheckInsAndBack() {
        let driver = AppDriver()
        driver.seed()
        driver.launch()
        driver.openDetails()
        driver.scrollToAllCheckIns()
        measure(metrics: appMetrics(driver), options: options()) {
            driver.openAllCheckIns()
            driver.backToDetails()
        }
    }
}
