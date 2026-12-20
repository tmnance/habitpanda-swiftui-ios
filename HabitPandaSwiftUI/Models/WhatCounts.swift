/// Which of a habit's check-ins count toward its target: every one but a day off and a miss; for a grade or mood habit,
/// only a value as good as its lowest that counts ("B or better"); and for a number habit, an amount that reaches its
/// own ("7 hours or more", "2 coffees or fewer"), or for a weekly total, every amount, by how much it is. One that
/// doesn't count still answers its day, so the habit isn't left over and its reminders stop.
/// `CheckIn.countingTowardTarget` is the same rule as a query, but for a number's amounts, which it keeps every one of.
nonisolated struct WhatCounts: Hashable, Sendable {
    /// A number habit's amount, how it counts, and its unit.
    struct Number: Hashable, Sendable {
        let amount: Double
        let rule: AmountRule
        let unit: String?

        init(amount: Double, rule: AmountRule, unit: String? = nil) {
            self.amount = Amount.rounded(amount)
            self.rule = rule
            self.unit = unit.flatMap { $0.isEmpty ? nil : $0 }
        }

        /// "7 hours or more", "2 coffees or fewer", or nil for a weekly total, where every amount counts.
        var words: String? {
            switch rule {
            case .orMore: "\(Amount.text(amount, unit: unit)) or more"
            case .orFewer: "\(Amount.text(amount, unit: unit)) or fewer"
            case .weeklyTotal: nil
            }
        }
    }

    let type: CheckInType
    /// The lowest value that counts, or nil when any does: for the other types, for the last value of all, which is
    /// the same as any, and for a value of another type, left from before the habit's type changed.
    let lowest: String?
    /// A number habit's, or nil for every other type.
    let number: Number?

    init(type: CheckInType, lowest: String? = nil) {
        self.type = type
        self.lowest = lowest.flatMap { type.asksForValue && type.options.dropLast().contains($0) ? $0 : nil }
        number = nil
    }

    init(number: Number) {
        type = .number
        lowest = nil
        self.number = number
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
    /// stored without its value, from before one was asked for, counts as done. So does an amount, for a habit that
    /// isn't a number habit now.
    func counts(_ type: CheckInType, value: String?) -> Bool {
        switch type {
        case .dayOff: false
        case .successOrFailure: value != "❌"
        case .number:
            if let number, let amount = Amount.read(value) {
                switch number.rule {
                case .orMore: amount >= number.amount
                case .orFewer: amount <= number.amount
                case .weeklyTotal: true
                }
            } else {
                true
            }
        default: !(type == self.type && value.map(tooLow.contains) == true)
        }
    }

    /// How much a check-in adds toward the target: 1 when it counts, and 0 when not, but for a weekly total, its
    /// amount. Only amounts add up to a total, so a check-in from before the habit was one adds nothing.
    func contribution(_ type: CheckInType, value: String?) -> Double {
        if number?.rule == .weeklyTotal {
            return type == .number ? Amount.read(value) ?? 0 : 0
        }
        return counts(type, value: value) ? 1 : 0
    }

    /// Whether a check-in can be too low to count: a grade or mood below its lowest, or an amount short of its own.
    var canBeTooLow: Bool {
        lowest != nil || (number.map { $0.rule != .weeklyTotal } ?? false)
    }

    /// "B or better", "Good or better", "Only A", "7 hours or more", or "2 coffees or fewer"; nil when everything
    /// counts.
    var words: String? {
        if let number { return number.words }
        guard let lowest else { return nil }
        let name = type.name(of: lowest)
        return lowest == type.options.first ? "Only \(name)" : "\(name) or better"
    }

    /// The words, or for any value, "Any grade" or "Any mood".
    var choiceName: String { words ?? "Any \(type.trackingName.lowercased())" }

    /// Under today's words once today's value doesn't count: "Saved. B or better counts toward the target."
    var savedOnly: String? {
        words.map { "Saved. \($0) counts toward the target." }
    }
}
