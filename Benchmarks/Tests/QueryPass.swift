import XCTest

/// Each action once, with Core Data logging its SQL. scripts/bench.sh counts the statements between the markers.
@MainActor
final class QueryPass: XCTestCase {
    func testActions() {
        let driver = AppDriver()
        driver.seed()
        driver.step("Launch to the grid") { driver.launch(logSQL: true) }
        driver.step("Open Current Focus") { driver.openCurrentFocus() }
        driver.step("Check in from Current Focus") { driver.checkInFromCurrentFocus() }
        driver.step("Back to All Habits") { driver.openAllHabits() }
        driver.step("Check in from the grid") { driver.checkInFromGrid() }
        driver.step("Open habit details") { driver.openDetails() }
        driver.scrollToAllCheckIns()
        driver.step("Details: All Check-Ins") { driver.openAllCheckIns() }
        driver.step("Back to details") { driver.backToDetails() }
        driver.step("Back to the grid") { driver.back() }
    }
}
