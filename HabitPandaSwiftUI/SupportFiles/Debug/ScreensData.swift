#if DEBUG
    import Foundation

    // What the walk through every screen (`make screens`) adds to the benchmarks' synthetic data: five habits with the
    // marks that data never has, and one answer a day. It's asked for with `-screensHabits YES` beside
    // `-benchmarkSeedYears <n>`, which only the walk passes. What `make bench` measures stays as it is.
    extension BenchmarkData {
        // A habit whose days come around again every ten or eleven, counted back from yesterday, so its last week looks
        // the same whatever weekday today is.
        private struct Marked {
            let name: String
            let picture: String
            let type: CheckInType
            let frequencyPerWeek: Int
            let timeWindowOrders: [Int]
            var lowestCounting: String?
            var number: NumberSpec?
            var why: String?
            // The values of each day's check-ins, yesterday's first, or none for a habit never checked in.
            var daysBack: [[String?]] = []
        }

        // All of them are due in the evening, so with the synthetic habits it's longer than Current Focus on any
        // weekday. None is due in the morning, which that screen opens on.
        private static let marked: [Marked] = [
            // A miss, a why, and a name that takes two lines on the habit's page. On the grid the week's badge hangs under
            // it, and with the others after it, it can be scrolled up clear of the message.
            Marked(
                name: "No phone for an hour before bed", picture: "📵", type: .successOrFailure, frequencyPerWeek: 5,
                timeWindowOrders: [2], why: "So the last thing I see at night isn't a screen.",
                daysBack: [["❌"], ["✅"], ["✅"], [], ["❌"], ["✅"], ["✅"], ["✅"], [], ["✅"]]),
            // Aims above 7 a week, so its ring says "+1", and a day done twice has the count beside its check.
            Marked(
                name: "Drink water", picture: "💧", type: .success, frequencyPerWeek: 14, timeWindowOrders: [1, 2],
                daysBack: [2, 0, 1, 2, 2, 2, 1, 2, 0, 1].map { Array(repeating: nil, count: $0) }),
            // 75 of its 90 minutes a week.
            Marked(
                name: "Practice guitar", picture: "🎸", type: .number, frequencyPerWeek: 7, timeWindowOrders: [1, 2],
                number: NumberSpec(amount: 90, rule: .weeklyTotal, unit: "min", quickAmounts: [10, 20, 30]),
                daysBack: [["10"], [], ["15"], ["30"], [], ["20"], ["25"], ["40"], [], ["5"], ["20"]]),
            // Okay, Bad, and Awful don't count, so their faces are gray.
            Marked(
                name: "Energy level", picture: "🔋", type: .sentimentEmoji, frequencyPerWeek: 5,
                timeWindowOrders: [1, 2], lowestCounting: "🙂",
                daysBack: [["😟"], ["😄"], ["🙂"], ["😄"], [], ["😢"], ["🙂"], ["😄"], ["😐"], ["🙂"]]),
            // Never checked in, so it's "New".
            Marked(name: "Floss", picture: "🪥", type: .success, frequencyPerWeek: 7, timeWindowOrders: [2]),
        ]

        // The synthetic data as the walk shows it. Its extra habits come after the others, so those stay where they were.
        static func makeForScreens(years: Int, today: Date, calendar: Calendar) -> Dataset {
            var dataset = make(years: years, today: today, calendar: calendar)
            for index in dataset.habits.indices where dataset.habits[index].type.holdsOneAnswerADay {
                // The synthetic data gives some days two answers, as the app never does, and either could be the one a
                // day shows. The later replaces the earlier here, as in the app.
                var answered: Set<Day> = []
                dataset.habits[index].checkIns = dataset.habits[index].checkIns.reversed()
                    .filter { answered.insert($0.day).inserted }.reversed()
            }

            var random = SplitMix64(seed: 20_261_224)
            let today = calendar.startOfDay(for: today)
            let start = calendar.date(byAdding: .year, value: -years, to: today) ?? today
            let dayCount = Day(start, calendar: calendar).days(to: Day(today, calendar: calendar))
            for habit in marked {
                var checkIns: [CheckInSpec] = []
                for back in (1...max(dayCount, 1)).reversed() where !habit.daysBack.isEmpty {
                    guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
                    for (place, value) in habit.daysBack[(back - 1) % habit.daysBack.count].enumerated() {
                        checkIns.append(
                            CheckInSpec(
                                uuid: random.uuid(),
                                day: Day(day, calendar: calendar),
                                createdAt: calendar.date(byAdding: .hour, value: 13 + 5 * place, to: day) ?? day,
                                typeRaw: habit.type.rawValue,
                                valueRaw: value
                            ))
                    }
                }
                dataset.habits.append(
                    HabitSpec(
                        uuid: random.uuid(),
                        name: habit.name,
                        picture: habit.picture,
                        order: dataset.habits.count,
                        frequencyPerWeek: habit.frequencyPerWeek,
                        activeDays: Array(0...6),
                        cooldownDays: 0,
                        type: habit.type,
                        timeWindowOrders: habit.timeWindowOrders,
                        lowestCounting: habit.lowestCounting,
                        number: habit.number,
                        why: habit.why,
                        priorityDays: [],
                        createdAt: calendar.date(byAdding: .hour, value: 8, to: start) ?? start,
                        checkIns: checkIns,
                        reminders: []
                    ))
            }
            return dataset
        }
    }
#endif
