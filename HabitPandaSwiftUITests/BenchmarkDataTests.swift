#if DEBUG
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
                    let dayOffset = DayOfWeek.convertWeekdayToOffset(
                        calendar.component(.weekday, from: checkIn.checkInDate))
                    #expect(checkIn.checkInDate < today)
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

        @Test func everyCheckInTypeAppears() {
            let types = Set(make(years: 1).habits.flatMap(\.checkIns).map(\.typeRaw))
            #expect(types == ["success", "successOrFailure", "letterGrade", "sentimentEmoji", "dayOff"])
        }
    }
#endif
