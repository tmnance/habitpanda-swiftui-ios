import SwiftUI
import Testing
import UIKit

@testable import HabitPandaSwiftUI

/// Every pair `docs/THEME-GUIDELINES.md` lists under "Contrast": a role, against what it's drawn on, in light and in
/// dark, and again with Increase Contrast, where the shaded days are stronger. Text needs 4.5 to 1 and a mark or border
/// 3 to 1 (`docs/UX.md`), so a changed value that falls under its floor fails here. The faint check in today's ring has
/// no floor, so it isn't one of them: the ring is the mark. The colors are read from the asset catalog, as the app draws
/// them.
@Suite struct ThemeContrastTests {
    /// A color as it's drawn: a role, a solid fill mixed from roles, or a see-through one over what's behind it.
    enum Swatch {
        case role(Color)
        /// `color` at `opacity` over `base`, blended as the screen blends it, in gamma-encoded sRGB.
        indirect case mixed(Color, opacity: Double, over: Swatch)

        /// A control's fill, on what's behind it.
        static func controlFill(on base: Color) -> Swatch {
            .mixed(.text, opacity: Theme.controlFillOpacity, over: .role(base))
        }

        /// A shaded day's column, on the grid or on the card of a habit's recent days. The role holds its own
        /// opacity.
        static func shadedDay(on base: Color) -> Swatch {
            .mixed(.shadedDay, opacity: 1, over: .role(base))
        }

        /// A habit's line on the grid, over today's column, the fill that shows through it most.
        static let nameLine = mixed(.grid, opacity: Theme.nameLineOpacity, over: .role(.todayColumn))

        /// The circle a toast's mark is on, in the color of the toast's text.
        static let toastCircle = mixed(.onCheckInToast, opacity: 0.2, over: .role(.checkInToast))

        /// The faint face in today's ring, on what's behind it.
        static func ringFace(on base: Color) -> Swatch {
            .mixed(.accent, opacity: Theme.ringFaceOpacity, over: .role(base))
        }
    }

    struct Pair {
        let name: String
        let drawn: Swatch
        let on: Swatch
        /// 4.5 for text, 3 for a mark or a border.
        let floor: Double
    }

    static func text(_ name: String, _ drawn: Swatch, on: Swatch) -> Pair {
        Pair(name: name, drawn: drawn, on: on, floor: 4.5)
    }

    static func mark(_ name: String, _ drawn: Swatch, on: Swatch) -> Pair {
        Pair(name: name, drawn: drawn, on: on, floor: 3)
    }

    /// The tint is the app's AccentColor. Xcode's symbols for the roles are on the main actor, as the app is, so the
    /// tests loop over these rather than take them as arguments.
    static let pairs: [Pair] = [
        text("Text on the grid", .role(.text), on: .role(.grid)),
        text("Text on a card", .role(.text), on: .role(.card)),
        text("Text on the page", .role(.text), on: .role(.page)),
        text("Text on a weekend", .role(.text), on: .role(.weekend)),
        text("Text on today's column", .role(.text), on: .role(.todayColumn)),
        text("Small text on the grid", .role(.smallText), on: .role(.grid)),
        text("Small text on a card", .role(.smallText), on: .role(.card)),
        text("Small text on the page", .role(.smallText), on: .role(.page)),
        text("Small text on a weekend", .role(.smallText), on: .role(.weekend)),
        text("The tint on the grid", .role(.accent), on: .role(.grid)),
        text("The tint on a card", .role(.accent), on: .role(.card)),
        text("The tint on the page", .role(.accent), on: .role(.page)),
        text("The tint on a tinted button's fill", .role(.accent), on: .role(.tintedFill)),
        text("The words in today's ring, on today's column", .role(.accent), on: .role(.todayColumn)),
        text(
            "The words in today's ring, on its fill with part of the day done", .role(.accent), on: .role(.partFill)),
        text("The text on the main button", .role(.onMainButton), on: .role(.mainButton)),
        text("The text on today's date", .role(.onTodayDate), on: .role(.todayDate)),
        text("The text on the day's answer among the tiles", .role(.onDoneFilled), on: .role(.doneFilled)),
        text("The delete color on a card", .role(.delete), on: .role(.card)),
        text(
            "The delete color on a control's fill, as Delete Habit has it while pressed", .role(.delete),
            on: .controlFill(on: .card)),
        text("The text on the delete color, on a button and an error's toast", .role(.onDelete), on: .role(.delete)),
        text("The white text the iPhone puts on a swipe's button", .role(.white), on: .role(.deleteSwipe)),
        text("Text on a control's fill, on a card", .role(.text), on: .controlFill(on: .card)),
        text("Text on a control's fill, on the page", .role(.text), on: .controlFill(on: .page)),
        text("Small text on a tag's solid fill", .role(.smallText), on: .role(.solidControlFill)),
        text("The text on the check-in toast", .role(.onCheckInToast), on: .role(.checkInToast)),
        text("The text on the miss toast", .role(.onMissToast), on: .role(.missToast)),
        text("The text on the day off toast", .role(.onDayOffToast), on: .role(.dayOffToast)),
        mark("The mark on today's done mark", .role(.onDoneFilled), on: .role(.doneFilled)),
        mark("Today's done mark on today's column", .role(.doneFilled), on: .role(.todayColumn)),
        mark("The day's answer among the tiles, on the page", .role(.doneFilled), on: .role(.page)),
        mark("A past check on the grid", .role(.doneDrawn), on: .role(.grid)),
        mark("A past check on a weekend", .role(.doneDrawn), on: .role(.weekend)),
        mark("A past check on a card", .role(.doneDrawn), on: .role(.card)),
        mark("The ring on today's column", .role(.ring), on: .role(.todayColumn)),
        mark("The ring on a card, on Current Focus", .role(.ring), on: .role(.card)),
        mark("The ring on its fill with part of the day done", .role(.ring), on: .role(.partFill)),
        mark("The faint face in the ring, on today's column", .ringFace(on: .todayColumn), on: .role(.todayColumn)),
        mark("The faint face in the ring, on a card", .ringFace(on: .card), on: .role(.card)),
        mark("The mark on a check-in toast's circle", .role(.onCheckInToast), on: .toastCircle),
        mark("The chart's line on its fill", .role(.doneDrawn), on: .role(.chartFill)),
        mark("The chart's target on its fill", .role(.smallText), on: .role(.chartFill)),
        mark("A miss on the grid", .role(.missed), on: .role(.grid)),
        mark("A miss on a weekend", .role(.missed), on: .role(.weekend)),
        mark("A miss on today's column", .role(.missed), on: .role(.todayColumn)),
        mark("The cross on today's miss mark", .role(.grid), on: .role(.missed)),
        mark("A day off on the grid", .role(.dayOff), on: .role(.grid)),
        mark("A day off on a weekend", .role(.dayOff), on: .role(.weekend)),
        mark("A day off on a card", .role(.dayOff), on: .role(.card)),
        mark("A day off on today's column", .role(.dayOff), on: .role(.todayColumn)),
        mark("A low mood on the grid", .role(.lowMood), on: .role(.grid)),
        mark("A low mood on a weekend", .role(.lowMood), on: .role(.weekend)),
        mark("A low mood on a card", .role(.lowMood), on: .role(.card)),
        mark("A low mood on today's column", .role(.lowMood), on: .role(.todayColumn)),
        mark(
            "A low mood's eyes and mouth on its face", .role(.lowMood), on: .role(.lowMoodFace)),
        mark("A dot on the grid", .role(.dot), on: .role(.grid)),
        mark("A dot on a weekend", .role(.dot), on: .role(.weekend)),
        mark("A control's border on a card", .role(.controlBorder), on: .role(.card)),
        mark("A control's border on the grid", .role(.controlBorder), on: .role(.grid)),
        mark("A control's border on the page", .role(.controlBorder), on: .role(.page)),
        mark("A priority's stars on today's column", .role(.priorityEdge), on: .role(.todayColumn)),
        mark("A priority's stars on a card", .role(.priorityEdge), on: .role(.card)),
        mark("A past priority's star on the grid", .role(.pastPriority), on: .role(.grid)),
        mark("A past priority's star on a weekend", .role(.pastPriority), on: .role(.weekend)),
        mark("A past priority's star on a card", .role(.pastPriority), on: .role(.card)),
        mark("A swipe's button on the page", .role(.deleteSwipe), on: .role(.page)),
        text("Text on a shaded day", .role(.text), on: .shadedDay(on: .grid)),
        text("Small text on a shaded day", .role(.smallText), on: .shadedDay(on: .grid)),
        text("Small text on a shaded day, on a card", .role(.smallText), on: .shadedDay(on: .card)),
        text("Text on a habit's line, over today's column", .role(.text), on: .nameLine),
        text("Small text on a habit's line, over today's column", .role(.smallText), on: .nameLine),
        mark("A past check on a shaded day", .role(.doneDrawn), on: .shadedDay(on: .grid)),
        mark("A miss on a shaded day", .role(.missed), on: .shadedDay(on: .grid)),
        mark("A day off on a shaded day", .role(.dayOff), on: .shadedDay(on: .grid)),
        mark("A low mood on a shaded day", .role(.lowMood), on: .shadedDay(on: .grid)),
        mark("A dot on a shaded day", .role(.dot), on: .shadedDay(on: .grid)),
        mark("A past priority's star on a shaded day", .role(.pastPriority), on: .shadedDay(on: .grid)),
        mark("A day off on a shaded day, on a card", .role(.dayOff), on: .shadedDay(on: .card)),
        mark("A low mood on a shaded day, on a card", .role(.lowMood), on: .shadedDay(on: .card)),
        mark("A dot on a shaded day, on a card", .role(.dot), on: .shadedDay(on: .card)),
        mark("A past priority's star on a shaded day, on a card", .role(.pastPriority), on: .shadedDay(on: .card)),
    ]

    @Test(arguments: Picture.Look.allCases) func everyPairMeetsItsFloor(look: Picture.Look) {
        #expect(Self.pairs.count == 81)
        for pair in Self.pairs {
            let ratio = Self.contrast(
                Self.resolve(pair.drawn, in: look.scheme, increasedContrast: look.increasedContrast),
                Self.resolve(pair.on, in: look.scheme, increasedContrast: look.increasedContrast))
            #expect(
                ratio >= pair.floor,
                "\(pair.name), \(look): \(ratio.formatted(.number.precision(.fractionLength(2)))) to 1, under \(pair.floor)"
            )
        }
    }

    /// With Increase Contrast, the shaded days and the stripes before a first check-in are stronger, and the dot and a
    /// past priority's star lighter in dark, so they still stand out on the stronger shade. A day off and a low mood stand
    /// out more in both. The values are read, so the pairs above are checked against them.
    @Test func increaseContrastStrengthensTheShadesAndStripes() {
        for scheme in [ColorScheme.light, .dark] {
            let opacity = { (color: Color, increased: Bool) in
                Self.resolve(.role(color), in: scheme, increasedContrast: increased).opacity
            }
            #expect(opacity(.shadedDay, true) > opacity(.shadedDay, false))
            #expect(opacity(.notStarted, true) > opacity(.notStarted, false))
        }
        for role in [Color.dot, .pastPriority] {
            let dark = { (increased: Bool) in
                Self.luminance(Self.resolve(.role(role), in: .dark, increasedContrast: increased))
            }
            #expect(dark(true) > dark(false))
        }
        for role in [Color.dayOff, .lowMood] {
            for scheme in [ColorScheme.light, .dark] {
                let onGrid = { (increased: Bool) in
                    Self.contrast(
                        Self.resolve(.role(role), in: scheme, increasedContrast: increased),
                        Self.resolve(.role(.grid), in: scheme, increasedContrast: increased))
                }
                #expect(onGrid(true) > onGrid(false))
            }
        }
        // Read in dark, not as light.
        #expect(Self.luminance(Self.resolve(.role(.grid), in: .dark, increasedContrast: true)) < 0.02)
    }

    /// The dark values are read, not the light ones twice, so the dark half of the pairs means something.
    @Test func darkResolvesDarkValues() {
        for role in [Color.page, .card, .grid] {
            #expect(Self.luminance(Self.resolve(.role(role), in: .dark)) < 0.02)
            #expect(Self.luminance(Self.resolve(.role(role), in: .light)) > 0.8)
        }
    }

    /// The mixed fills come out as the values the guidelines give for them on a card, so they're blended as drawn.
    @Test func mixedFillsMatchTheGuidelines() {
        let fills: [(String, Swatch, ColorScheme, Int)] = [
            ("A tinted button's fill", .role(.tintedFill), .light, 0xDBEBE0),
            ("A tinted button's fill", .role(.tintedFill), .dark, 0x273A28),
            ("The ring's fill with part of the day done", .role(.partFill), .light, 0xC5DECC),
            ("The ring's fill with part of the day done", .role(.partFill), .dark, 0x314B32),
            ("A control's fill", .controlFill(on: .card), .light, 0xEAEBEA),
            ("A control's fill", .controlFill(on: .card), .dark, 0x2B332C),
            ("A control's solid fill", .role(.solidControlFill), .light, 0xEAEBEA),
            ("A control's solid fill", .role(.solidControlFill), .dark, 0x2B332C),
        ]
        for (name, fill, scheme, hex) in fills {
            let resolved = Self.resolve(fill, in: scheme)
            let expected = [hex >> 16, (hex >> 8) & 0xFF, hex & 0xFF].map { Double($0) / 255 }
            let actual = [resolved.red, resolved.green, resolved.blue].map(Double.init)
            for (a, e) in zip(actual, expected) {
                // Within the guidelines' rounding to 8 bits.
                #expect(abs(a - e) <= 0.5 / 255 + 0.0001, "\(name), \(scheme)")
            }
        }
    }

    // MARK: - Contrast, as WCAG 2 defines it

    /// With `increasedContrast`, a role is read through UIKit, whose traits can ask for Increase Contrast, where
    /// SwiftUI's environment can't be told it.
    static func resolve(_ swatch: Swatch, in scheme: ColorScheme, increasedContrast: Bool = false) -> Color.Resolved {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        let read = { (color: Color) -> Color.Resolved in
            guard increasedContrast else { return color.resolve(in: environment) }
            let traits = UITraitCollection { traits in
                traits.userInterfaceStyle = scheme == .dark ? .dark : .light
                traits.accessibilityContrast = .high
            }
            return Color(uiColor: UIColor(color).resolvedColor(with: traits)).resolve(in: environment)
        }
        switch swatch {
        case .role(let color):
            return read(color)
        case .mixed(let color, let opacity, let base):
            let top = read(color)
            let bottom = resolve(base, in: scheme, increasedContrast: increasedContrast)
            let alpha = Float(opacity) * top.opacity
            let blend = { (top: Float, bottom: Float) in top * alpha + bottom * (1 - alpha) }
            return Color.Resolved(
                colorSpace: .sRGB, red: blend(top.red, bottom.red), green: blend(top.green, bottom.green),
                blue: blend(top.blue, bottom.blue))
        }
    }

    static func luminance(_ color: Color.Resolved) -> Double {
        0.2126 * Double(color.linearRed) + 0.7152 * Double(color.linearGreen) + 0.0722 * Double(color.linearBlue)
    }

    static func contrast(_ a: Color.Resolved, _ b: Color.Resolved) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}
