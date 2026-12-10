//
//  Date+Rounding.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/9/22.
//

import Foundation

nonisolated enum DateRoundingType {
    case round, ceil, floor
}

// Pure values, so nonisolated: the SwiftData models, which are nonisolated, use it.
nonisolated extension Date {
    static var today: Date {
        Date().stripTime()
    }

    static var yesterday: Date {
        Calendar.current.date(byAdding: .day, value: -1, to: Date.today) ?? Date.today
    }

    func rounded(minutes: TimeInterval, rounding: DateRoundingType = .round) -> Date {
        return rounded(seconds: minutes * 60, rounding: rounding)
    }

    func rounded(seconds: TimeInterval, rounding: DateRoundingType = .round) -> Date {
        var roundedInterval: TimeInterval = 0
        switch rounding {
        case .round:
            roundedInterval = (timeIntervalSinceReferenceDate / seconds).rounded() * seconds
        case .ceil:
            roundedInterval = ceil(timeIntervalSinceReferenceDate / seconds) * seconds
        case .floor:
            roundedInterval = floor(timeIntervalSinceReferenceDate / seconds) * seconds
        }
        return Date(timeIntervalSinceReferenceDate: roundedInterval)
    }

    func today() -> Date {
        return Date.today
    }

    func yesterday() -> Date {
        return Date.yesterday
    }

    func stripTime() -> Date {
        return Calendar.current.startOfDay(for: self)
    }
}
