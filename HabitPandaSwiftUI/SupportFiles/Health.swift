import Foundation
import HealthKit

/// Apple Health, which the app only reads. The one place that talks to HealthKit.
enum Health {
    private static let store = HKHealthStore()

    /// Shows the iPhone's question the first time it's asked about one of these. The iPhone never says what the answer was:
    /// what may not be read looks like nothing recorded.
    static func askToRead(_ kinds: Set<HealthRule.Kind>) async throws {
        guard HKHealthStore.isHealthDataAvailable(), !kinds.isEmpty else { return }
        try await store.requestAuthorization(toShare: [], read: Set(kinds.map(\.type)))
    }

    /// What Apple Health holds on each day from `start` through `now`, of the kinds asked for. A kind the owner was never
    /// asked about, as on a new iPhone, is left out. Throws while the iPhone is locked, when nothing can be read.
    static func days(
        of kinds: Set<HealthRule.Kind>, from start: Date, through now: Date, calendar: Calendar
    ) async throws -> [Day: HealthDay] {
        guard HKHealthStore.isHealthDataAvailable() else { return [:] }
        let window = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictStartDate)
        var days: [Day: HealthDay] = [:]
        if kinds.contains(.workouts), try await wasAsked(.workouts) {
            let workouts = try await HKSampleQueryDescriptor(predicates: [.workout(window)], sortDescriptors: [])
                .result(for: store)
            for workout in workouts {
                days[Day(workout.startDate, calendar: calendar), default: HealthDay()].workouts.append(
                    HealthDay.Workout(
                        kind: HealthWorkout(workout.workoutActivityType), minutes: workout.duration / 60))
            }
        }
        if kinds.contains(.steps), try await wasAsked(.steps) {
            // Apple Health's own sum, which counts steps that both a watch and an iPhone took once.
            let steps = try await HKStatisticsCollectionQueryDescriptor(
                predicate: .quantitySample(type: HKQuantityType(.stepCount), predicate: window),
                options: .cumulativeSum, anchorDate: start, intervalComponents: DateComponents(day: 1)
            )
            .result(for: store)
            for day in steps.statistics() {
                days[Day(day.startDate, calendar: calendar), default: HealthDay()].steps =
                    day.sumQuantity()?.doubleValue(for: .count()) ?? 0
            }
        }
        return days
    }

    private static func wasAsked(_ kind: HealthRule.Kind) async throws -> Bool {
        try await store.statusForAuthorizationRequest(toShare: [], read: [kind.type]) == .unnecessary
    }
}

extension HealthRule.Kind {
    fileprivate var type: HKSampleType {
        switch self {
        case .workouts: .workoutType()
        case .steps: HKQuantityType(.stepCount)
        }
    }
}

extension HealthWorkout {
    /// Nil for a kind the app has no name for.
    init?(_ type: HKWorkoutActivityType) {
        switch type {
        case .walking: self = .walk
        case .running: self = .run
        case .hiking: self = .hike
        case .cycling, .handCycling: self = .ride
        case .swimming: self = .swim
        case .traditionalStrengthTraining, .functionalStrengthTraining: self = .strength
        case .coreTraining: self = .core
        case .highIntensityIntervalTraining: self = .intervals
        case .yoga: self = .yoga
        case .pilates: self = .pilates
        case .rowing: self = .rowing
        case .elliptical: self = .elliptical
        case .stairClimbing, .stairs, .stepTraining: self = .stairs
        case .cardioDance, .socialDance, .barre: self = .dance
        default: return nil
        }
    }
}
