//
//  Constants.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import SwiftUI

struct Constants {
    static let minTappableDimension: CGFloat = 44
    static let comfortableTappableDimension: CGFloat = 46

    struct Habit {
        // mirrors the default Habit.frequencyPerWeek attribute in DataModel.xcdatamodel
        static let defaultFrequencyPerWeek = 1
    }

    struct Reminder {
        /// The system keeps the soonest 64 an app has pending.
        static let maxReminderNotificationCount = 50
        /// How far ahead reminders are scheduled, today included, when the count allows.
        static let daysAhead = 28
    }

    struct TimePicker {
        static let minuteInterval = 5
    }

    enum SortDir: String {
        case asc, desc
    }

    enum ViewInteractionMode {
        case add, edit
    }
}
