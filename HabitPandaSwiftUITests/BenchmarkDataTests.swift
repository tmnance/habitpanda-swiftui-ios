#if DEBUG
    import CryptoKit
    import Foundation
    import Testing

    @testable import HabitPandaSwiftUI

    /// The benchmarks compare runs on the same synthetic data, so it must come out the same each time and look like
    /// real use.
    @Suite struct BenchmarkDataTests {
        let calendar = Calendar.newYork
        let today = Calendar.newYork.day(2026, 12, 10)

        func make(years: Int) -> BenchmarkData.Dataset {
            BenchmarkData.make(years: years, today: today, calendar: calendar)
        }

        @Test func theSameDayGivesTheSameData() {
            #expect(make(years: 1) == make(years: 1))
        }

        @Test func checkInsFallOnActiveDaysBeforeToday() {
            for habit in make(years: 1).habits {
                for checkIn in habit.checkIns {
                    let dayOffset = DayOfWeek.convertWeekdayToOffset(checkIn.day.weekday)
                    #expect(checkIn.day < Day(today, calendar: calendar))
                    #expect(habit.activeDays.contains(dayOffset))
                }
            }
        }

        @Test func tenYearsHoldAboutTenTimesOneYear() {
            let oneYear = make(years: 1).checkInCount
            let tenYears = make(years: 10).checkInCount
            #expect((1_500...3_500).contains(oneYear))
            #expect((oneYear * 9...oneYear * 11).contains(tenYears))
        }

        /// The screens show a picture beside each name, and one name without.
        @Test func everyHabitButOneHasAPicture() {
            let habits = make(years: 1).habits
            #expect(habits.filter { $0.picture == nil }.count == 1)
            #expect(habits.compactMap(\.picture).allSatisfy { HabitPicture.only(in: $0) == $0 })
        }

        @Test func everyCheckInTypeAppears() {
            let types = Set(make(years: 1).habits.flatMap(\.checkIns).map(\.typeRaw))
            #expect(types == ["success", "successOrFailure", "letterGrade", "sentimentEmoji", "dayOff"])
        }

        /// Everything in a year of it, as a digest: runs of the benchmarks on two builds compare only while it's the same. A
        /// change here is a change to what `make bench` measures.
        @Test func aYearIsWhatItHasBeen() {
            let dataset = make(years: 1)
            #expect(dataset.habits.map(\.checkIns.count) == [353, 337, 284, 247, 297, 132, 242, 60, 134, 271])
            #expect(dataset.reminderCount == 5)
            #expect(digest(dataset) == "e2c82356f64ebb97b3441d055aef64c21dc5a66b36d6b69f32221d43e1793c70")
        }

        // MARK: - What the walk through every screen adds

        var forScreens: BenchmarkData.Dataset {
            BenchmarkData.makeForScreens(years: 1, today: today, calendar: calendar)
        }

        /// The day `back` days before today.
        func day(_ back: Int) -> Day { Day(calendar.adding(days: -back, to: today), calendar: calendar) }

        /// The values a habit has on a day.
        func values(_ habit: BenchmarkData.HabitSpec, _ back: Int) -> [String?] {
            habit.checkIns.filter { $0.day == day(back) }.map(\.valueRaw)
        }

        /// The synthetic habits are as they were, but for the second answers taken out, and the walk's come after them.
        @Test func theWalksHabitsComeAfterTheOthers() {
            let plain = make(years: 1)
            let screens = forScreens
            #expect(screens == forScreens)
            #expect(screens.timeWindows == plain.timeWindows)
            #expect(
                screens.habits.dropFirst(plain.habits.count).map(\.name) == [
                    "No phone for an hour before bed", "Drink water", "Practice guitar", "Energy level", "Floss",
                ])
            #expect(screens.habits.map(\.order) == Array(screens.habits.indices))
            for (plain, var shown) in zip(plain.habits, screens.habits) {
                if plain.type.holdsOneAnswerADay {
                    #expect(Set(shown.checkIns.map(\.day)) == Set(plain.checkIns.map(\.day)))
                    shown.checkIns = plain.checkIns
                }
                #expect(shown == plain)
            }
        }

        /// As in the app, where the later of two answers takes the earlier's place.
        @Test func aDayHoldsOneAnswer() {
            for habit in forScreens.habits where habit.type.holdsOneAnswerADay {
                #expect(Set(habit.checkIns.map(\.day)).count == habit.checkIns.count, "\(habit.name)")
            }
        }

        /// Each has the marks it's there for, in the days the grid shows at every text size.
        @Test func theWalksHabitsHaveTheirMarks() throws {
            let habits = Dictionary(uniqueKeysWithValues: forScreens.habits.map { ($0.name, $0) })
            // More than one a day, so a day has a count.
            let water = try #require(habits["Drink water"])
            #expect(water.frequencyPerWeek > 7 && values(water, 1).count == 2)
            // An amount toward a week's total, not yet there.
            let guitar = try #require(habits["Practice guitar"])
            let number = try #require(guitar.number)
            #expect(guitar.type == .number && number.rule == .weeklyTotal)
            let played = (0...6).flatMap { values(guitar, $0) }.compactMap { $0.flatMap(Double.init) }.reduce(0, +)
            #expect(played == 75 && number.amount == 90)
            // A mood too low to count, which is gray.
            let energy = try #require(habits["Energy level"])
            #expect(energy.lowestCounting == "🙂" && values(energy, 1) == ["😟"])
            // A miss, a why, and a long name.
            let phone = try #require(habits["No phone for an hour before bed"])
            #expect(values(phone, 1) == ["❌"] && phone.why != nil)
            // Never checked in, so it's new.
            let floss = try #require(habits["Floss"])
            #expect(floss.checkIns.isEmpty)
            // Nothing today, so the walk finds them open.
            #expect(forScreens.habits.allSatisfy { values($0, 0).isEmpty })
        }

        /// The data as text, one line for each thing in it, and that as a digest.
        private func digest(_ dataset: BenchmarkData.Dataset) -> String {
            var lines = dataset.timeWindows.map { "\($0.uuid) \($0.name) \($0.emoji) \($0.order)" }
            for habit in dataset.habits {
                lines.append(
                    """
                    \(habit.uuid) \(habit.name) \(habit.picture ?? "-") \(habit.order) \(habit.frequencyPerWeek) \
                    \(habit.activeDays) \(habit.cooldownDays) \(habit.type.rawValue) \(habit.timeWindowOrders) \
                    \(habit.lowestCounting ?? "-") \((habit.valueMeanings ?? [:]).sorted { $0.key < $1.key }) \
                    \(habit.priorityDays.map(\.stored)) \(habit.createdAt.timeIntervalSince1970)
                    """)
                lines += habit.checkIns.map {
                    """
                    \($0.uuid) \($0.day.stored) \($0.createdAt.timeIntervalSince1970) \($0.typeRaw) \
                    \($0.valueRaw ?? "-")
                    """
                }
                lines += habit.reminders.map { "\($0.uuid) \($0.hour) \($0.minute) \($0.days)" }
            }
            return SHA256.hash(data: Data(lines.joined(separator: "\n").utf8)).map { String(format: "%02x", $0) }
                .joined()
        }
    }
#endif
