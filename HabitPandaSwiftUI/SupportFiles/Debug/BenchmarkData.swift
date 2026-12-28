#if DEBUG
    import Foundation
    import OSLog
    import SwiftData

    // The synthetic data `make bench` measures against (Benchmarks/, scripts/bench.sh): ten habits of every check-in
    // type over a given number of years, ending yesterday. The same seed gives the same data, so measurements taken
    // before and after a change compare like with like. Making the data touches no store; only the simulator
    // replaces its store with it, and only when launched with `-benchmarkSeedYears <n>`. `make screens` starts from the
    // same data and adds to it (`makeForScreens`).
    enum BenchmarkData {
        struct Dataset: Equatable {
            var timeWindows: [TimeWindowSpec]
            var habits: [HabitSpec]

            var checkInCount: Int { habits.reduce(0) { $0 + $1.checkIns.count } }
            var reminderCount: Int { habits.reduce(0) { $0 + $1.reminders.count } }
        }

        struct TimeWindowSpec: Equatable {
            let uuid: UUID
            let name: String
            let emoji: String
            let order: Int
        }

        struct HabitSpec: Equatable {
            let uuid: UUID
            let name: String
            let picture: String?
            let order: Int
            let frequencyPerWeek: Int
            let activeDays: [Int]
            let cooldownDays: Int
            let type: CheckInType
            let timeWindowOrders: [Int]
            var lowestCounting: String?
            var valueMeanings: [String: String]?
            var number: NumberSpec?
            /// Which only the walk's data has one of.
            var why: String?
            /// The days it was a priority, today among them.
            let priorityDays: [Day]
            let createdAt: Date
            var checkIns: [CheckInSpec]
            var reminders: [ReminderSpec]
        }

        /// What a number habit counts, which only the walk's data has one of.
        struct NumberSpec: Equatable {
            let amount: Double
            let rule: AmountRule
            let unit: String
            let quickAmounts: [Double]
        }

        struct CheckInSpec: Equatable {
            let uuid: UUID
            let day: Day
            let createdAt: Date
            let typeRaw: String
            let valueRaw: String?
        }

        struct ReminderSpec: Equatable {
            let uuid: UUID
            let hour: Int
            let minute: Int
            let days: [Int]
        }

        private struct Template {
            let name: String
            var picture: String?
            let type: CheckInType
            let frequencyPerWeek: Int
            let activeDays: [Int]
            let cooldownDays: Int
            let timeWindowOrders: [Int]
            // The chance of a check-in on an active day out of cooldown.
            let rate: Double
            let reminderTimes: [(hour: Int, minute: Int)]
            var lowestCounting: String?
            var valueMeanings: [String: String]?
            // A priority today, and every so many days before it.
            var priorityEvery: Int?
        }

        private static let everyDay = Array(0...6)
        private static let weekdays = Array(1...5)

        // Five Morning habits are due every day, so Current Focus always has check-ins to offer. One habit has no
        // picture, so the screens show that its name still lines up with the others.
        private static let templates: [Template] = [
            Template(
                name: "Make the bed", picture: "🛏️", type: .success, frequencyPerWeek: 7, activeDays: everyDay,
                cooldownDays: 0,
                timeWindowOrders: [0], rate: 0.9, reminderTimes: [(7, 30)]),
            Template(
                name: "Take vitamins", picture: "💊", type: .success, frequencyPerWeek: 7, activeDays: everyDay,
                cooldownDays: 0,
                timeWindowOrders: [0], rate: 0.85, reminderTimes: []),
            Template(
                name: "Meditate", picture: "🧘", type: .success, frequencyPerWeek: 5, activeDays: everyDay,
                cooldownDays: 0,
                timeWindowOrders: [0, 2], rate: 0.7, reminderTimes: [(7, 0), (21, 0)], priorityEvery: 3),
            Template(
                name: "Stretch", picture: "🤸", type: .success, frequencyPerWeek: 4, activeDays: everyDay,
                cooldownDays: 0,
                timeWindowOrders: [0], rate: 0.6, reminderTimes: []),
            Template(
                name: "Journal", picture: "📓", type: .sentimentEmoji, frequencyPerWeek: 7, activeDays: everyDay,
                cooldownDays: 0,
                timeWindowOrders: [0, 2], rate: 0.75, reminderTimes: []),
            Template(
                name: "Run", picture: "🏃", type: .successOrFailure, frequencyPerWeek: 3, activeDays: [1, 3, 5],
                cooldownDays: 1,
                timeWindowOrders: [0], rate: 0.8, reminderTimes: [(6, 30)]),
            Template(
                name: "Deep work block", picture: "🎯", type: .letterGrade, frequencyPerWeek: 5, activeDays: weekdays,
                cooldownDays: 0, timeWindowOrders: [1], rate: 0.85, reminderTimes: [], lowestCounting: "B",
                valueMeanings: [
                    "A": "Two hours, phone in the other room", "B": "Two hours, with a break", "C": "About an hour",
                ], priorityEvery: 4),
            Template(
                name: "Call family", picture: "📞", type: .success, frequencyPerWeek: 1, activeDays: everyDay,
                cooldownDays: 3,
                timeWindowOrders: [1], rate: 0.3, reminderTimes: []),
            Template(
                name: "No-TV night", type: .successOrFailure, frequencyPerWeek: 2, activeDays: weekdays,
                cooldownDays: 0, timeWindowOrders: [2], rate: 0.5, reminderTimes: []),
            Template(
                name: "Read", picture: "📖", type: .success, frequencyPerWeek: 6, activeDays: everyDay, cooldownDays: 0,
                timeWindowOrders: [2], rate: 0.7, reminderTimes: [(21, 30)]),
        ]

        // `years` of check-ins up to the day before `today`. The seed is fixed: only `today` moves the data, by
        // shifting which weekdays fall where.
        static func make(years: Int, today: Date, calendar: Calendar) -> Dataset {
            var random = SplitMix64(seed: 20_261_210)
            let today = calendar.startOfDay(for: today)
            let start = calendar.date(byAdding: .year, value: -years, to: today) ?? today
            var days: [Date] = []
            var day = start
            while day < today {
                days.append(day)
                day = calendar.date(byAdding: .day, value: 1, to: day) ?? today
            }

            let timeWindows = [("Morning", "🌅"), ("Afternoon", "🌤️"), ("Evening", "🌙")].enumerated().map {
                TimeWindowSpec(uuid: random.uuid(), name: $1.0, emoji: $1.1, order: $0)
            }

            let habits = templates.enumerated().map { order, template in
                var habit = HabitSpec(
                    uuid: random.uuid(),
                    name: template.name,
                    picture: template.picture,
                    order: order,
                    frequencyPerWeek: template.frequencyPerWeek,
                    activeDays: template.activeDays,
                    cooldownDays: template.cooldownDays,
                    type: template.type,
                    timeWindowOrders: template.timeWindowOrders,
                    lowestCounting: template.lowestCounting,
                    valueMeanings: template.valueMeanings,
                    priorityDays: template.priorityEvery.map { every in
                        (days + [today]).enumerated().filter { (days.count - $0.offset) % every == 0 }
                            .map { Day($0.element, calendar: calendar) }
                    } ?? [],
                    createdAt: calendar.date(byAdding: .hour, value: 8, to: start) ?? start,
                    checkIns: [],
                    reminders: template.reminderTimes.map {
                        ReminderSpec(uuid: random.uuid(), hour: $0.hour, minute: $0.minute, days: template.activeDays)
                    }
                )
                var lastCheckInDayIndex: Int?
                for (dayIndex, day) in days.enumerated() {
                    let dayOffset = DayOfWeek.convertWeekdayToOffset(calendar.component(.weekday, from: day))
                    guard template.activeDays.contains(dayOffset) else { continue }
                    if let last = lastCheckInDayIndex, dayIndex - last <= template.cooldownDays { continue }
                    let roll = random.unit()
                    if roll < 0.02 {
                        habit.checkIns.append(checkIn(on: day, type: .dayOff, value: nil, calendar, &random))
                        continue
                    }
                    guard roll < 0.02 + template.rate else { continue }
                    // Now and then a second check-in on the same day, which the app allows.
                    let count = random.unit() < 0.05 ? 2 : 1
                    for _ in 0..<count {
                        let value = checkInValue(for: template.type, &random)
                        habit.checkIns.append(checkIn(on: day, type: template.type, value: value, calendar, &random))
                    }
                    lastCheckInDayIndex = dayIndex
                }
                return habit
            }

            return Dataset(timeWindows: timeWindows, habits: habits)
        }

        private static func checkInValue(for type: CheckInType, _ random: inout SplitMix64) -> String? {
            switch type {
            case .successOrFailure: return random.unit() < 0.25 ? "❌" : "✅"
            case .letterGrade, .sentimentEmoji: return random.pick(type.options)
            // No habit here is a number habit, so this draws nothing from the generator. The walk's sets its amounts.
            case .number: return Amount.stored((random.unit() * 60).rounded())
            case .success, .dayOff: return nil
            }
        }

        // Most check-ins are logged on the day, between 7:00 and 21:00; one in ten the next morning.
        private static func checkIn(
            on day: Date,
            type: CheckInType,
            value: String?,
            _ calendar: Calendar,
            _ random: inout SplitMix64
        ) -> CheckInSpec {
            let minutes = random.unit() < 0.1 ? 33 * 60 : 7 * 60 + Int(random.next() % (14 * 60))
            return CheckInSpec(
                uuid: random.uuid(),
                day: Day(day, calendar: calendar),
                createdAt: calendar.date(byAdding: .minute, value: minutes, to: day) ?? day,
                typeRaw: type.rawValue,
                valueRaw: value
            )
        }

        #if targetEnvironment(simulator)
            // Called at launch. Replaces everything in the store, so it runs only in the simulator and only when
            // asked: the phone's store is never touched, even by a DEBUG build.
            static func seedIfRequested() {
                let years = UserDefaults.standard.integer(forKey: "benchmarkSeedYears")
                guard years > 0 else { return }
                let calendar = Calendar.current
                let today = calendar.startOfDay(for: Date())
                // Only the walk through every screen asks for its own habits (`makeForScreens`).
                let isForScreens = UserDefaults.standard.bool(forKey: "screensHabits")
                let dataset =
                    isForScreens
                    ? makeForScreens(years: years, today: today, calendar: calendar)
                    : make(years: years, today: today, calendar: calendar)
                do {
                    guard let context = ModelContainer.app?.mainContext else { throw StoreNotOpenError() }
                    try replaceStore(with: dataset, context: context)
                } catch {
                    fatalError("Couldn't seed the benchmark data: \(error)")
                }
                // Yesterday's windows are all finished, so Current Focus opens on today's first window.
                MostRecentTimeWindowStore.shared.reset()
                if let lastWindow = dataset.timeWindows.last,
                    let yesterday = calendar.date(byAdding: .day, value: -1, to: today)
                {
                    MostRecentTimeWindowStore.shared.markCompleted(
                        timeWindowID: lastWindow.uuid, on: yesterday, calendar: calendar)
                }
                Logger(subsystem: "nyc.tmn.HabitPandaSwiftUI", category: "benchmark").notice(
                    """
                    BENCH SEEDED years=\(years) habits=\(dataset.habits.count) \
                    checkIns=\(dataset.checkInCount) reminders=\(dataset.reminderCount) \
                    timeWindows=\(dataset.timeWindows.count)
                    """
                )
                // Asked here, for the harness to allow, so that every check-in measured schedules its notifications
                // as on the phone.
                Task { await NotificationHelper.askForPermissionIfNeverAsked() }
            }

            private static func replaceStore(with dataset: Dataset, context: ModelContext) throws {
                // Check-ins, targets, and reminders go in bulk. The few habits and time windows go through the context, which
                // also empties the table that joins them.
                try context.delete(model: CheckIn.self)
                try context.delete(model: TargetRecord.self)
                try context.delete(model: Reminder.self)
                for habit in try Habit.getAll(context: context) {
                    context.delete(habit)
                }
                for timeWindow in try TimeWindow.getAll(context: context) {
                    context.delete(timeWindow)
                }
                try context.save()

                var timeWindowsByOrder: [Int: TimeWindow] = [:]
                for spec in dataset.timeWindows {
                    let timeWindow = TimeWindow(name: spec.name, emoji: spec.emoji, uuid: spec.uuid)
                    context.insert(timeWindow)
                    timeWindow.order = Int32(spec.order)
                    timeWindow.applicableDayIndexes = Array(0...6)
                    timeWindowsByOrder[spec.order] = timeWindow
                }
                for spec in dataset.habits {
                    let habit = Habit(name: spec.name, createdAt: spec.createdAt, uuid: spec.uuid)
                    context.insert(habit)
                    habit.picture = spec.picture
                    habit.order = Int32(spec.order)
                    habit.frequencyPerWeek = Int32(spec.frequencyPerWeek)
                    habit.applicableDayIndexes = spec.activeDays
                    habit.checkInCooldownDays = Int32(spec.cooldownDays)
                    habit.checkInTypeRaw = spec.type.rawValue
                    habit.lowestCounting = spec.lowestCounting
                    habit.valueMeanings = spec.valueMeanings
                    habit.why = spec.why
                    if let number = spec.number {
                        habit.amount = number.amount
                        habit.amountRule = number.rule.rawValue
                        habit.unit = number.unit
                        habit.quickAmounts = number.quickAmounts
                    }
                    context.insert(TargetRecord(of: habit, from: nil))
                    habit.priorityDaysRaw = spec.priorityDays.isEmpty ? nil : spec.priorityDays.map(\.stored)
                    habit.timeWindows = spec.timeWindowOrders.compactMap { timeWindowsByOrder[$0] }
                    for checkInSpec in spec.checkIns {
                        context.insert(
                            CheckIn(
                                day: checkInSpec.day, createdAt: checkInSpec.createdAt, habit: habit,
                                typeRaw: checkInSpec.typeRaw, valueRaw: checkInSpec.valueRaw, uuid: checkInSpec.uuid))
                        habit.noteCheckIn(on: checkInSpec.day)
                    }
                    for reminderSpec in spec.reminders {
                        let reminder = Reminder(habit: habit, createdAt: spec.createdAt, uuid: reminderSpec.uuid)
                        context.insert(reminder)
                        reminder.hour = Int32(reminderSpec.hour)
                        reminder.minute = Int32(reminderSpec.minute)
                        reminder.frequencyDays = reminderSpec.days
                        reminder.isEnabled = true
                    }
                }
                try context.save()
            }
        #endif
    }

    // A small, fast generator with a fixed seed (SplitMix64), so the data is the same on every run.
    struct SplitMix64 {
        private var state: UInt64

        init(seed: UInt64) {
            state = seed
        }

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }

        // A number in 0 ..< 1.
        mutating func unit() -> Double {
            Double(next() >> 11) / Double(UInt64(1) << 53)
        }

        mutating func pick<Element>(_ elements: [Element]) -> Element {
            elements[Int(next() % UInt64(elements.count))]
        }

        mutating func uuid() -> UUID {
            let high = next()
            let low = next()
            let bytes = (0..<16).map { index in
                UInt8(truncatingIfNeeded: (index < 8 ? high : low) >> (8 * UInt64(index % 8)))
            }
            return bytes.withUnsafeBufferPointer { NSUUID(uuidBytes: $0.baseAddress) as UUID }
        }
    }
#endif
