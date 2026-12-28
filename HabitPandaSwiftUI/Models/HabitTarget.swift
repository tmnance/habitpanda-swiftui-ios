/// What a habit aims at in any 7 days: times a week of what counts, or for a number habit's weekly total, an amount. The
/// grid, Current Focus, details, and reminders all say it from here.
nonisolated struct HabitTarget: Hashable, Sendable {
    let whatCounts: WhatCounts
    /// Times a week, or a weekly total's amount.
    let goal: Double

    init(whatCounts: WhatCounts, timesAWeek: Int) {
        self.whatCounts = whatCounts
        if let number = whatCounts.number, number.rule == .weeklyTotal {
            goal = number.amount
        } else {
            goal = Double(timesAWeek)
        }
    }

    /// Whether it's a weekly total, whose progress is an amount.
    var isTotal: Bool { whatCounts.number?.rule == .weeklyTotal }

    /// A weekly total's unit, which follows its amounts.
    private var unit: String? { isTotal ? whatCounts.number?.unit : nil }

    /// "4 of 5", or for a weekly total "95 of 100 pages".
    func progress(_ progress: Double) -> String {
        "\(Amount.text(progress)) of \(goalWords)"
    }

    /// What progress is "of": "5", or "100 pages".
    var goalWords: String {
        Amount.text(goal, unit: unit)
    }

    /// Whether that much progress reaches it. As it's shown, since amounts with a decimal place can add up to a hair less.
    func isMet(by progress: Double) -> Bool {
        Amount.rounded(progress) >= Amount.rounded(goal)
    }

    /// Progress alone: "4", or for a weekly total "95 pages".
    func amount(_ progress: Double) -> String {
        Amount.text(progress, unit: unit)
    }

    /// "5 a week", or "100 pages a week".
    var perWeek: String {
        "\(Amount.text(goal, unit: unit)) a week"
    }

    /// "5 times a week", or "100 pages a week".
    var timesAWeek: String {
        isTotal ? perWeek : "\(Amount.text(goal)) time\(goal == 1 ? "" : "s") a week"
    }

    /// The target with what counts, when not everything does: "5 a week, B or better", or "100 pages a week".
    var perWeekWithWhatCounts: String {
        perWeek + (whatCounts.words.map { ", \($0)" } ?? "")
    }
}

/// The stored values a target is read from: those a habit has now, and those each `TargetRecord` keeps of it.
nonisolated protocol TargetValues {
    var amount: Double? { get }
    var amountRule: String? { get }
    var applicableDaysOfWeekBitmask: Int32? { get }
    var checkInTypeRaw: String? { get }
    var frequencyPerWeek: Int32 { get }
    var lowestCounting: String? { get }
    var unit: String? { get }
}

nonisolated extension TargetValues {
    /// Which of the habit's check-ins count toward the target.
    var whatCounts: WhatCounts {
        let type = CheckInType.getFromRawValue(checkInTypeRaw)
        guard type == .number else {
            return WhatCounts(type: type, lowest: lowestCounting)
        }
        return WhatCounts(
            number: .init(amount: amount ?? 0, rule: AmountRule.stored(amountRule), unit: unit))
    }

    var target: HabitTarget {
        HabitTarget(whatCounts: whatCounts, timesAWeek: Int(frequencyPerWeek))
    }

    /// The days of the week the target is for, with Sunday as 0. They aren't in `target`, which is what counts are held
    /// against: a check-in on any day counts.
    var targetDays: [Int] {
        DayOfWeek.convertBitmaskToOffsets(Int(applicableDaysOfWeekBitmask ?? 0))
    }

    /// Whether both ask for the same, on the same days. When they don't, a habit's target has changed.
    func asksTheSame(as other: some TargetValues) -> Bool {
        target == other.target && targetDays == other.targetDays
    }
}

extension TargetRecord: TargetValues {}

extension Habit: TargetValues {
    /// Its quick amounts in their order, each once: a tile each in the day's options.
    var quickAmountList: [Double] {
        var seen: Set<Double> = []
        return (quickAmounts ?? []).filter { seen.insert($0).inserted }
    }

    /// What one of its check-ins is called in the day's options, a toast, and All Check-Ins: as `CheckInType.name(of:)`
    /// says, with a number's unit: "7.5 hours".
    func name(of type: CheckInType, value: String?) -> String {
        guard type == .number, let amount = Amount.read(value) else { return type.name(of: value) }
        return Amount.text(amount, unit: unit)
    }
}
