import Foundation
import SwiftData

/// What the sheet for a habit's Apple Health rule holds while it's filled in. Each choice keeps its own place, so going to
/// steps and back loses nothing. The habit itself changes only in `save(today:context:)`.
struct HealthRuleForm {
    struct Values: Equatable {
        var isSteps = false
        /// Nil is any workout.
        var workout: HealthWorkout?
        /// Nil is any length.
        var minutes: Int?
        var steps = 8_000

        var rule: HealthRule { isSteps ? .steps(steps) : .workout(workout, minutes: minutes) }
    }

    static let workouts: [HealthWorkout?] = [nil] + HealthWorkout.allCases.sorted { $0.name < $1.name }
    static let minutes: [Int?] = [nil, 5, 10, 15, 20, 30, 45, 60, 90]
    static let steps = [
        2_000, 3_000, 4_000, 5_000, 6_000, 7_000, 7_500, 8_000, 9_000, 10_000, 12_000, 15_000, 20_000,
    ]

    let habit: Habit
    let isNew: Bool
    /// What the form opened with.
    private let original: Values
    var values: Values

    init(habit: Habit) {
        self.habit = habit
        var values = Values()
        switch habit.healthRule {
        case .workout(let workout, let minutes):
            values.workout = workout
            values.minutes = minutes
        case .steps(let steps):
            values.isSteps = true
            values.steps = steps
        case nil: break
        }
        isNew = habit.healthRule == nil
        original = values
        self.values = values
    }

    /// Whether closing the form would lose something.
    var isChanged: Bool { values != original }

    static func name(of workout: HealthWorkout?) -> String { workout?.name ?? "Any Workout" }
    static func name(ofMinutes minutes: Int?) -> String { minutes.map { "\($0) Minutes" } ?? "Any Length" }
    static func name(ofSteps steps: Int) -> String { steps.formatted() }

    /// Under the choices: when it checks in, and what it leaves alone. The iPhone never tells the app that it may not read
    /// something, so one that's already set says where to look.
    var note: String {
        "Checks in once a day, from today on. A day you've already answered stays as it is."
            + (isNew ? "" : " If it never checks in, see what HabitPanda can read in the Health app.")
    }

    /// Saves the rule in one save. The caller asks to read Apple Health, and checks today. A save that fails leaves the form
    /// as it was, to try again.
    func save(today: Day, context: ModelContext) throws {
        try habit.setHealthRule(values.rule, today: today, context: context)
    }
}
