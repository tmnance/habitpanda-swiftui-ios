import Foundation

/// Which of the three skies is behind the screens. It follows the clock where the phone is, and nothing else: the
/// time windows named Morning, Afternoon, and Evening are the owner's to edit and say nothing about the sky.
nonisolated enum SkyHour: CaseIterable {
    case morning
    case afternoon
    case evening

    /// The hour of the day it starts. Evening runs through the night, until the next morning starts.
    var start: Int {
        switch self {
        case .morning: 5
        case .afternoon: 12
        case .evening: 18
        }
    }

    init(at moment: Date, calendar: Calendar) {
        let hour = calendar.component(.hour, from: moment)
        self = Self.allCases.last { $0.start <= hour } ?? .evening
    }

    /// The first moment after `moment` at which the sky is another one, on the clock in the calendar's time zone, so
    /// a night that daylight saving shortens or lengthens is as long as it is.
    static func nextChange(after moment: Date, calendar: Calendar) -> Date {
        allCases.compactMap { hour in
            calendar.nextDate(after: moment, matching: DateComponents(hour: hour.start), matchingPolicy: .nextTime)
        }.min() ?? .distantFuture
    }
}

/// The sky a screen shows, and the one before it while a new one fades in over it.
nonisolated struct ShownSky: Equatable {
    /// Why a screen reads the clock.
    enum Reading {
        /// The screen came up, the app came forward or was left, or the phone's clock or time zone changed.
        case afresh
        /// The next sky was due, and the screen was up while it waited.
        case whenDue
    }

    private(set) var hour: SkyHour
    /// The hour before, while the new one fades in.
    private(set) var lastHour: SkyHour?

    init(_ hour: SkyHour) {
        self.hour = hour
    }

    /// The sky once the clock has been read. Only one that came while the screen was up fades in: otherwise the last one
    /// is from another time, and the right one is there from the start, whatever was fading.
    func at(_ newHour: SkyHour, _ reading: Reading) -> ShownSky {
        guard newHour != hour else { return self }
        var sky = ShownSky(newHour)
        if reading == .whenDue {
            sky.lastHour = hour
        }
        return sky
    }

    var fadesIn: Bool { lastHour != nil }

    mutating func endFade() { lastHour = nil }
}
