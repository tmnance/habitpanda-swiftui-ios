import SwiftData
import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// A habit's recent days as its details draw them, on a card with rounded corners.
@Suite struct HabitDetailsRecentDaysTests {
    let store = TestStore()
    /// Through a Tuesday, so the days in view have a whole weekend.
    let days = GridDay.days(
        from: Calendar.newYork.day(2026, 2, 9), through: Calendar.newYork.day(2026, 3, 10), calendar: .newYork)
    let metrics = GridMetrics(.large)
    /// The card's width on the owner's screen, with room for 7 days and part of an eighth.
    let width: CGFloat = 370

    /// The colors of what a view draws at the default text size in light mode, in the screen's pixels.
    struct Picture {
        /// Pixels a point.
        let scale: Int
        let width: Int
        let height: Int
        private let bytes: [UInt8]

        init(of view: some View, width: CGFloat) throws {
            let host = UIHostingController(
                rootView: view.frame(width: width).environment(\.dynamicTypeSize, .large))
            let size = host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
            let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            let window = UIWindow(windowScene: scene)
            window.overrideUserInterfaceStyle = .light
            // Down the screen, clear of the status bar, which blurs what scrolls under it.
            let root = UIViewController()
            root.addChild(host)
            root.view.addSubview(host.view)
            host.view.frame = CGRect(origin: CGPoint(x: 0, y: 300), size: size)
            host.didMove(toParent: root)
            window.rootViewController = root
            window.isHidden = false
            defer { window.isHidden = true }
            window.layoutIfNeeded()

            let format = UIGraphicsImageRendererFormat()
            scale = Int(scene.traitCollection.displayScale)
            format.scale = CGFloat(scale)
            let image = UIGraphicsImageRenderer(bounds: host.view.bounds, format: format).image { _ in
                host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
            }
            let picture = try #require(image.cgImage)
            self.width = picture.width
            self.height = picture.height
            var bytes = [UInt8](repeating: 0, count: picture.width * picture.height * 4)
            let bitmap = try #require(
                CGContext(
                    data: &bytes, width: picture.width, height: picture.height, bitsPerComponent: 8,
                    bytesPerRow: picture.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            bitmap.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
            self.bytes = bytes
        }

        /// Whether the pixel is the color, within what drawing it rounds off.
        func shows(_ color: ColorResource, x: Int, y: Int) -> Bool {
            var red: CGFloat = 0
            var green: CGFloat = 0
            var blue: CGFloat = 0
            UIColor(resource: color).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
                .getRed(&red, green: &green, blue: &blue, alpha: nil)
            let pixel = bytes[((y * width + x) * 4)...].prefix(3)
            return zip(pixel, [red, green, blue]).allSatisfy { abs(CGFloat($0) - $1 * 255) <= 2 }
        }
    }

    /// The card as habit details draws it, for a habit started before the days shown, so no day has the stripes of one
    /// not started yet.
    func card() throws -> Picture {
        let habit = store.makeHabit()
        store.makeCheckIn(for: habit, on: Calendar.newYork.day(2026, 2, 1), type: .success, value: nil)
        try store.save()
        let grid = HabitGridModel(calendar: .newYork, refreshReminders: {})
        grid.load(habits: [habit], days: days, context: store.context)
        return try Picture(
            of: HabitDetailsRecentDays(
                habit: habit, row: grid.report.row(for: habit), days: days[...], openDayOffset: nil, effect: nil,
                grid: grid
            )
            .background(.card, in: .rect(cornerRadius: 26))
            .clipShape(.rect(cornerRadius: 26))
            .modelContext(store.context),
            width: width)
    }

    /// A weekend's fill runs the length of its column, with square corners, as on the grid. A plain color background
    /// once took the card's rounded shape, and drew a pill in each cell.
    @Test func aWeekendFillsItsColumn() throws {
        let card = try card()
        // Today is at the right edge, and Saturday and Sunday are the third and second days before it.
        let column = Int(metrics.cellWidth) * card.scale
        let left = card.width - 4 * column
        let cellTop = card.height - Int(metrics.cellHeight) * card.scale
        for x in [left + 2, left + column - 3, left + column + 2, left + 2 * column - 3] {
            // Above and below the line under the dates.
            for y in [2, cellTop - 7, cellTop + 2, card.height - 3] {
                #expect(card.shows(.weekend, x: x, y: y), "\(x), \(y)")
            }
        }
    }

    /// The chip behind "Today" clears the card's rounded corner, so its right side is its left side's mirror.
    @Test func todaysChipIsWhole() throws {
        let card = try card()
        let column = (card.width - Int(metrics.cellWidth) * card.scale)..<card.width
        var rows = 0
        for y in 0..<card.height - Int(metrics.cellHeight) * card.scale {
            let chip = column.filter { card.shows(.todayDate, x: $0, y: y) }
            guard let left = chip.first, let right = chip.last else { continue }
            rows += 1
            #expect(abs((left - column.lowerBound) - (column.upperBound - 1 - right)) <= 1, "Row \(y)")
        }
        #expect(rows > 30 * card.scale)
    }
}
