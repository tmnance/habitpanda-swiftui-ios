import Foundation

/// A kind of workout a habit can check itself in from. The raw value is what the store and a backup keep, so it never
/// changes. `Health` says which of Apple Health's own kinds each one is.
nonisolated enum HealthWorkout: String, CaseIterable, Sendable {
    case walk, run, hike, ride, swim, strength, core, intervals, yoga, pilates, rowing, elliptical, stairs, dance

    var name: String {
        switch self {
        case .walk: "Walking"
        case .run: "Running"
        case .hike: "Hiking"
        case .ride: "Cycling"
        case .swim: "Swimming"
        case .strength: "Strength Training"
        case .core: "Core Training"
        case .intervals: "Interval Training"
        case .yoga: "Yoga"
        case .pilates: "Pilates"
        case .rowing: "Rowing"
        case .elliptical: "Elliptical"
        case .stairs: "Stair Climbing"
        case .dance: "Dance"
        }
    }
}

/// What Apple Health holds for one day, as much of it as a rule reads.
nonisolated struct HealthDay: Equatable, Sendable {
    struct Workout: Equatable, Sendable {
        /// Nil for a kind the app has no name for, which only a rule for any workout takes.
        let kind: HealthWorkout?
        let minutes: Double
    }

    var workouts: [Workout] = []
    var steps = 0.0
}

/// When a habit checks itself in from Apple Health: on a day with a workout, of one kind or any, as long as asked for, or
/// on a day with enough steps.
nonisolated enum HealthRule: Equatable, Sendable {
    /// Nil is any kind, and any length.
    case workout(HealthWorkout?, minutes: Int?)
    case steps(Int)

    /// How many days back it reads, today included: a workout can reach Apple Health a day or more late, as from a watch
    /// that was out of reach.
    static let daysRead = 7

    /// What has to be read for it.
    enum Kind: Sendable {
        case workouts, steps
    }

    var kind: Kind {
        switch self {
        case .workout: .workouts
        case .steps: .steps
        }
    }

    func isMet(by day: HealthDay) -> Bool {
        switch self {
        case .workout(let kind, let minutes):
            day.workouts.contains { workout in
                (kind == nil || workout.kind == kind) && workout.minutes >= Double(minutes ?? 0)
            }
        case .steps(let least): day.steps >= Double(least)
        }
    }

    /// "Running, 20 minutes or more", "Any workout", or "8,000 steps or more".
    var words: String {
        switch self {
        case .workout(let kind, let minutes):
            (kind?.name ?? "Any workout") + (minutes.map { ", \($0) minutes or more" } ?? "")
        case .steps(let least): "\(least.formatted()) steps or more"
        }
    }

    // MARK: - As the store and a backup keep it

    /// "workout", "workout:run", "workout:run:20", "workout::20", or "steps:8000".
    var stored: String {
        switch self {
        case .workout(let kind, let minutes?): "workout:\(kind?.rawValue ?? ""):\(minutes)"
        case .workout(let kind?, nil): "workout:\(kind.rawValue)"
        case .workout(nil, nil): "workout"
        case .steps(let least): "steps:\(least)"
        }
    }

    /// Nil when the text isn't a rule.
    init?(stored text: String) {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        switch (parts.first, parts.count) {
        case ("steps", 2):
            guard let least = Int(parts[1]), least > 0 else { return nil }
            self = .steps(least)
        case ("workout", 1...3):
            let kind = parts.count > 1 && !parts[1].isEmpty ? HealthWorkout(rawValue: String(parts[1])) : nil
            if parts.count > 1, !parts[1].isEmpty, kind == nil { return nil }
            var minutes: Int?
            if parts.count == 3 {
                guard let typed = Int(parts[2]), typed > 0 else { return nil }
                minutes = typed
            }
            self = .workout(kind, minutes: minutes)
        default: return nil
        }
    }
}

extension CheckIn {
    /// Where a check-in the owner didn't make came from, as `sourceRaw` stores it.
    enum Source: String {
        case health
    }

    var isFromHealth: Bool { sourceRaw == Source.health.rawValue }
}
