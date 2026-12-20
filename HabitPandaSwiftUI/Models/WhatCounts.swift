/// Which of a habit's check-ins count toward its target: every one but a day off and a miss, and for a grade or mood
/// habit, only a value as good as its lowest that counts ("B or better"). One below it still answers its day, so the
/// habit isn't left over and its reminders stop. `CheckIn.countingTowardTarget` is the same rule as a query.
nonisolated struct WhatCounts: Hashable, Sendable {
    let type: CheckInType
    /// The lowest value that counts, or nil when any does: for the other types, for the last value of all, which is
    /// the same as any, and for a value of another type, left from before the habit's type changed.
    let lowest: String?

    init(type: CheckInType, lowest: String? = nil) {
        self.type = type
        self.lowest = lowest.flatMap { type.asksForValue && type.options.dropLast().contains($0) ? $0 : nil }
    }

    /// What the habit form offers for the type, from any value up to only the best. Nothing for a type without values.
    static func choices(for type: CheckInType) -> [WhatCounts] {
        guard type.asksForValue else { return [] }
        return [WhatCounts(type: type)] + type.options.dropLast().reversed().map { WhatCounts(type: type, lowest: $0) }
    }

    /// The values that don't count.
    var tooLow: [String] {
        guard let lowest, let place = type.options.firstIndex(of: lowest) else { return [] }
        return Array(type.options[(place + 1)...])
    }

    /// Whether a check-in counts. One from before the habit's type changed counts by its own type, and a grade or mood
    /// stored without its value, from before one was asked for, counts as done.
    func counts(_ type: CheckInType, value: String?) -> Bool {
        switch type {
        case .dayOff: false
        case .successOrFailure: value != "❌"
        default: !(type == self.type && value.map(tooLow.contains) == true)
        }
    }

    /// "B or better", "Good or better", or "Only A"; nil when any value counts.
    var words: String? {
        guard let lowest else { return nil }
        let name = type.name(of: lowest)
        return lowest == type.options.first ? "Only \(name)" : "\(name) or better"
    }

    /// The words, or for any value, "Any grade" or "Any mood".
    var choiceName: String { words ?? "Any \(type.trackingName.lowercased())" }

    /// Under today's words once today's value is too low to count: "Saved. B or better counts toward the target."
    var savedOnly: String? {
        words.map { "Saved. \($0) counts toward the target." }
    }
}
