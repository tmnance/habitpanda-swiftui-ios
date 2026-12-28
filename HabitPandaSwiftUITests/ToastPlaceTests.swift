import SwiftData
import SwiftUI
import Testing

@testable import HabitPandaSwiftUI

/// Where a toast is on each screen, and the panda on it (`docs/THEME-GUIDELINES.md`, Toasts and Celebrating a Check-In).
@Suite struct ToastPlaceTests {
    /// The owner's screen, in points.
    let width: CGFloat = 402
    let height: CGFloat = 400
    let wentBack = FancyToast.wentBack(to: "Morning", left: 2) {}

    let places: [ToastPlace] = [
        .aboveTabBar, .aboveFinishUp(), .whereFinishUpWas(height: 62), .onHabitPage, .inSheet,
    ]

    /// As wide as a card, 16 from each side, and its foot as far above what's under it as its place says.
    @Test func itsAsWideAsACardJustAboveWhatsUnderIt() throws {
        for place in places {
            let picture = try Picture(
                of: Color.page.toastView(toast: .constant(wentBack), place: place), width: width, height: height)
            // Through the button's end of it, which is empty.
            let middle = picture.height - Int(place.lift + 30) * picture.scale
            let across = (0..<picture.width).filter { picture.shows(.missToast, x: $0, y: middle) }
            // Its sides curve all the way, so the pixel at the very edge is a mix.
            #expect([48, 49].contains(across.first))
            #expect(across.last.map { picture.width - 1 - $0 } == across.first)
            // Down through the middle, past its words, which are at the left.
            let down = (0..<picture.height).filter { picture.shows(.missToast, x: 300 * picture.scale, y: $0) }
            #expect(down.last == picture.height - Int(place.lift) * picture.scale - 1)
            #expect(down.count >= 60 * picture.scale)
        }
    }

    /// The panda's feet are 6 below the toast's top edge. It's clear of the grid's column for today, and on a habit's page
    /// it's in the corner.
    @Test func thePandaStandsOnItsEdge() {
        let cheering = CutPaper.panda(.cheering)
        for place in places {
            #expect(place.pandaOffset(toastHeight: 60).height + cheering.height(atWidth: place.pandaWidth) == 6)
        }
        for place in [ToastPlace.aboveTabBar, .aboveFinishUp()] {
            #expect(place.pandaWidth == 70 && abs(cheering.height(atWidth: 70) - 80) < 1)
            let pandasRight = width - ToastPlace.margin + place.pandaOffset(toastHeight: 60).width
            #expect(pandasRight < width - GridMetrics(.large).cellWidth)
        }
        let page = ToastPlace.onHabitPage
        #expect(page.pandaWidth == 56 && abs(cheering.height(atWidth: 56) - 64) < 1)
        #expect(page.pandaInset == 4)
    }

    /// On Current Focus it takes the place of the one beside what's next, which is 96 wide and 28 from the side, once the
    /// lowest ring is above it. Over a list that goes on under the message it's clear of the rings, as on the grid.
    @Test func onCurrentFocusThePandaStandsWhereTheOtherWas() {
        let up = CutPaper.panda(.cheering).height(atWidth: 70) - ToastPlace.pandaFeet
        for toastHeight: CGFloat in [60, 78] {
            let needed = 8 + toastHeight + up
            let beside = ToastPlace.aboveFinishUp(room: needed).pandaOffset(toastHeight: toastHeight)
            let middle = width - ToastPlace.margin + beside.width - 35
            #expect(middle == width - 28 - 96 / 2)
            let over = ToastPlace.aboveFinishUp(room: needed - 1).pandaOffset(toastHeight: toastHeight)
            #expect(over == ToastPlace.aboveTabBar.pandaOffset(toastHeight: toastHeight))
            // The rings, 38 across and the row's end 12 from the card's, start farther right than it.
            let ringsLeft = width - 16 - 12 - (38 + 25) / 2 - 38 / 2
            #expect(width - ToastPlace.margin + over.width < ringsLeft)
        }
        // At the foot of a long list, the page's least room is enough for a message on two lines, at the default size.
        let metrics = FocusMetrics(.large)
        let underRing = (metrics.row - GridMetrics(.large).onCurrentFocus.disc) / 2
        let whatsNext = CutPaper.panda(.standing).height(atWidth: 96) + FocusMetrics.roomUnderPanda
        let foot = ToastPlace.aboveFinishUp(room: whatsNext + 16 + underRing)
        #expect(foot.pandaOffset(toastHeight: 60).width == -ToastPlace.sideInset)
    }

    /// The day's last answer takes Finish Up away with its message still up, which stays where it was, as far from the foot
    /// of the screen. The panda has the side to itself then, as it had with nothing in its way.
    @Test func theMessageStaysAsTheDayEnds() {
        let button = Theme.buttonHeight(.large) + FocusMetrics.roomUnderFinishUp
        let before = ToastPlace.aboveFinishUp(room: .infinity)
        let after = ToastPlace.whereFinishUpWas(height: button)
        #expect(after.lift == before.lift + button)
        #expect(after.pandaOffset(toastHeight: 114) == before.pandaOffset(toastHeight: 114))
    }

    /// The room for the panda, on Current Focus as it is on the owner's phone, 615 high between the top bar and Finish Up.
    @Test func theRoomUnderCurrentFocussList() {
        let fits = FocusRoom(page: 615, underList: 255)
        #expect(fits.overFinishUp(visibleHeight: 615, scrolled: 0) == 255)
        // A page that's a little longer has a little less of it, until it's scrolled.
        let longer = FocusRoom(page: 625, underList: 160)
        #expect(longer.overFinishUp(visibleHeight: 615, scrolled: 0) == 150)
        #expect(longer.overFinishUp(visibleHeight: 615, scrolled: 10) == 160)
        // Pulled past its foot, it has no more than there is.
        #expect(longer.overFinishUp(visibleHeight: 615, scrolled: 60) == 160)
        let long = FocusRoom(page: 817, underList: 132)
        #expect(long.overFinishUp(visibleHeight: 615, scrolled: 0) < 0)
        #expect(long.overFinishUp(visibleHeight: 615, scrolled: 202) == 132)
    }

    /// The panda beside what's next steps aside while there's a toast, and its room stays.
    @Test func thePandaBesideWhatsNextStepsAside() throws {
        let grid = HabitGridModel(calendar: .newYork, refreshReminders: {})
        func picture() throws -> Picture {
            try Picture(of: StandingPanda(grid: grid).background(.page), width: 96)
        }
        let standing = try picture()
        let empty = try Picture(of: Color.page, width: 96, height: CGFloat(standing.height) / CGFloat(standing.scale))
        #expect(standing.difference(from: empty) != nil)
        grid.toast = wentBack
        #expect(try picture().difference(from: empty) == nil)
        grid.toast = nil
        #expect(try picture().difference(from: standing) == nil)
    }

    /// Only after a check-in worth a cheer, and not at the accessibility text sizes.
    @Test func whenThePandaIsThere() throws {
        let store = TestStore()
        let habit = store.makeHabit()
        var toast = wentBack
        #expect(!ToastPlace.hasPanda(toast, isAccessibilitySize: false))
        let day = Day(2026, 3, 10)
        toast.celebration = Celebration(gain: 1, habit: habit.persistentModelID, day: day, today: day)
        #expect(toast.celebration != nil)
        #expect(ToastPlace.hasPanda(toast, isAccessibilitySize: false))
        #expect(!ToastPlace.hasPanda(toast, isAccessibilitySize: true))
    }
}
