import Foundation
import SwiftData

/// What the habit form holds while it's filled in, and the rules it follows: what's missing, the target each type
/// allows, the notes under it, whether leaving would lose anything, and the save. The habit itself changes only in
/// `save(on:context:)`, so closing the form leaves it as it was. A number habit's amounts are held as typed, in the
/// iPhone's language, and read when it's saved.
struct HabitForm {
    struct Values: Equatable {
        var name = ""
        var target = 1
        var type = CheckInType.defaultValue
        /// The lowest value that counts, for the type it was chosen for, or nil for any.
        var lowestCounting: String?
        /// What earns each value, by the value. Lines for the values of another type stay, in case it changes back.
        var meanings: [String: String] = [:]
        /// Why the habit matters, as typed: a line, or empty.
        var why = ""
        var days = DayOfWeek.WeekSubset.all.days
        var timeWindows: Set<TimeWindow> = []
        /// Days off after a check-in, or 0 for none.
        var cooldownDays = 0
        /// A number habit's: how its amount counts.
        var amountRule = AmountRule.orMore
        /// A number habit's amount, as typed: "7.5".
        var amount = ""
        /// What a number habit counts in, as typed.
        var unit = ""
        /// A number habit's quick amounts, as typed: a field each, empty or an amount.
        var quickAmounts = Array(repeating: "", count: HabitForm.quickAmountCount)

        /// A value's line, empty without one, to set from its field: `$values[meaningOf: "A"]`.
        subscript(meaningOf value: String) -> String {
            get { meanings[value] ?? "" }
            set { meanings[value] = newValue.isEmpty ? nil : newValue }
        }
    }

    /// The habit being edited, or nil when adding one.
    let habit: Habit?
    /// What the form opened with.
    private let original: Values
    private let originalPicture: String?
    /// What it holds now. The target and the type have rules, so they change through the form's own properties.
    var values: Values
    /// The picture beside the name, which follows the name in a new habit.
    var picture: PictureField
    /// The target asked for, when it's more than the type allows.
    private(set) var targetBeforeLimit: Int?
    /// How a day's amount counts, kept while a weekly total is chosen, to go back to.
    private var dayRule = AmountRule.orMore

    /// The types a habit can have, in the menu's order.
    static let types: [CheckInType] = [.success, .successOrFailure, .letterGrade, .sentimentEmoji, .number]
    static let cooldownChoices = 0...6
    /// How many quick amounts a number habit can have: a row of tiles.
    static let quickAmountCount = 4
    /// The longest a unit can be, in characters.
    static let unitLength = 20
    /// How a day's amount can count, in the menu's order.
    static let dayRules: [AmountRule] = [.orMore, .orFewer]

    init(habit: Habit? = nil) {
        self.habit = habit
        var opened = Values()
        if let habit {
            opened.name = habit.name
            opened.target = Int(habit.frequencyPerWeek)
            opened.type = habit.checkInType
            opened.lowestCounting = habit.lowestCounting
            opened.meanings = habit.valueMeanings ?? [:]
            opened.why = habit.why ?? ""
            opened.days = Set(habit.applicableDayIndexes.compactMap(DayOfWeek.Day.from(offset:)))
            opened.timeWindows = Set(habit.timeWindows ?? [])
            opened.cooldownDays = Int(habit.checkInCooldownDays ?? 0)
            opened.amountRule = AmountRule.stored(habit.amountRule)
            opened.amount = habit.amount.map { Amount.field($0) } ?? ""
            opened.unit = habit.unit ?? ""
            let quick = habit.quickAmountList.prefix(Self.quickAmountCount).map { Amount.field($0) }
            opened.quickAmounts = quick + Array(repeating: "", count: Self.quickAmountCount - quick.count)
        }
        if opened.amountRule != .weeklyTotal {
            dayRule = opened.amountRule
        }
        // A target set above 7 before that was the limit for the type: the form opens with 7, and says why.
        let stored = opened.target
        opened.target = opened.type.allowedTarget(stored)
        targetBeforeLimit = opened.target < stored ? stored : nil
        original = opened
        originalPicture = habit?.picture
        values = opened
        picture = habit.map { PictureField(name: $0.name, picture: $0.picture) } ?? PictureField()
    }

    // MARK: - The fields with rules

    /// How many times a week, from 1 to what the type allows.
    var target: Int {
        get { values.target }
        set {
            values.target = max(values.type.allowedTarget(newValue), 1)
            targetBeforeLimit = values.target < newValue ? newValue : nil
        }
    }

    /// The type of check-in. One that holds one answer a day brings the target down to 7, and one that doesn't puts
    /// back the target that was asked for.
    var type: CheckInType {
        get { values.type }
        set {
            values.type = newValue
            target = targetBeforeLimit ?? values.target
        }
    }

    /// Which values count toward the target: any, until a lowest is chosen for the type it has now.
    var whatCounts: WhatCounts {
        get { WhatCounts(type: type, lowest: values.lowestCounting) }
        set { values.lowestCounting = newValue.lowest }
    }

    /// Whether a number habit's target is a week's total, not an amount on some days. Going back to an amount a day
    /// brings back how it counted.
    var isWeeklyTotal: Bool {
        get { values.amountRule == .weeklyTotal }
        set {
            if values.amountRule != .weeklyTotal { dayRule = values.amountRule }
            values.amountRule = newValue ? .weeklyTotal : dayRule
        }
    }

    /// Takes what's typed as the target, and returns what its field should say: digits only, and no more than the type
    /// allows. An empty field leaves the target as it is. The field says that back, which isn't a new target, so the note
    /// on why it stopped at the limit stays.
    mutating func typeTarget(_ text: String) -> String {
        let digits = text.filter { ("0"..."9").contains($0) }.drop { $0 == "0" }.prefix(2)
        guard let typed = Int(digits) else { return "" }
        if typed != target { target = typed }
        return String(target)
    }

    /// The name's field grows with its text, and so do a value's and the why's, so the Return key adds a line to it. This
    /// takes the line out again: Return ends the typing, and text pasted over several lines goes on one. Typed fast, Return
    /// comes in one change with the letters before it, so what tells the two apart is where the line is: at the end of
    /// what's new, and nowhere else in it.
    static func name(typing text: String, over before: String) -> (name: String, isDone: Bool) {
        guard text.contains(where: \.isNewline) else { return (text, false) }
        let start = zip(text, before).prefix { $0 == $1 }.count
        let end = zip(text.dropFirst(start).reversed(), before.dropFirst(start).reversed()).prefix { $0 == $1 }.count
        let typed = text.dropFirst(start).dropLast(end)
        if let line = typed.firstIndex(where: \.isNewline), typed[line...].allSatisfy(\.isNewline) {
            return (text.filter { !$0.isNewline }, true)
        }
        return (text.split(whereSeparator: \.isNewline).joined(separator: " "), false)
    }

    /// The name's field changed from what it held before: takes out a line Return added, tells the picture, and moves an
    /// emoji typed at the start to it. Returns whether Return ended the typing.
    mutating func nameChanged(from before: String) -> Bool {
        let (name, isDone) = Self.name(typing: values.name, over: before)
        values.name = picture.nameChanged(to: name)
        return isDone
    }

    /// Where the caret goes when the name's field is given `name` in place of what was typed over `before`, so typing goes
    /// on where it was: right after what was typed. An emoji that became the picture was at the start, so that's where
    /// the caret goes after one typed there.
    static func caret(in name: String, typing typed: String, over before: String) -> String.Index {
        // What comes after the caret is what the typing left alone, up to all that's left of the name.
        let after = zip(typed.reversed(), before.reversed()).prefix { $0 == $1 }.count
        return name.index(name.endIndex, offsetBy: -after, limitedBy: name.startIndex) ?? name.startIndex
    }

    // MARK: - What it says

    var isNew: Bool { habit == nil }
    var title: String { isNew ? "Add Habit" : "Edit Habit" }

    /// The name and the picture as they're saved, from the same reading of the field, so an emoji typed at the start of
    /// the name is the picture and never in both.
    private var saved: (name: String, picture: String?) { picture.saved(as: values.name) }

    var needsName: Bool { saved.name.isEmpty }
    var needsDay: Bool { values.days.isEmpty }

    /// A number habit's amount, read from its field.
    private var savedAmount: Double? { Amount.typed(values.amount) }

    /// Whether a number habit needs its amount: one is typed, and a weekly total's is more than 0. A day's can be 0, for
    /// "0 or fewer", or for "0 or more", which only tracks.
    var needsAmount: Bool {
        guard type == .number else { return false }
        guard let amount = savedAmount else { return true }
        return isWeeklyTotal && amount == 0
    }

    /// What keeps it from being saved, or nil: "Needs a name".
    var missing: String? {
        FormWords.missing([needsName ? "a name" : nil, needsAmount ? "an amount" : nil, needsDay ? "a day" : nil])
    }

    /// When a new habit starts, once it can be saved: "Save it, and it starts today.", or the next of its days by name
    /// when today isn't one. Nil for a saved habit, and while something's missing. `today` is any moment of the day, and
    /// `calendar` says which weekday it is where the phone is.
    func startWords(today: Date, calendar: Calendar) -> String? {
        let weekday = DayOfWeek.convertWeekdayToOffset(calendar.component(.weekday, from: today))
        guard isNew, missing == nil, let today = DayOfWeek.Day.from(offset: weekday) else { return nil }
        let week = DayOfWeek.Day.allCases
        let next = (0..<week.count).lazy.map { week[(today.rawValue + $0) % week.count] }.first(
            where: values.days.contains)
        guard let next else { return nil }
        return "Save it, and it starts \(next == today ? "today" : next.name)."
    }

    /// Whether closing the form would lose something.
    var isChanged: Bool { values != original || picture.picture != originalPicture }

    /// What follows the target's number.
    var targetUnit: String { target == 1 ? "time a week" : "times a week" }

    /// Under the target: why it isn't what was asked for, and that its days can't reach it. Neither stops a save. A
    /// weekly total has no times a week to say them of.
    var targetNotes: [String] {
        guard type.holdsOneAnswerADay, !(type == .number && isWeeklyTotal) else { return [] }
        var notes: [String] = []
        if let targetBeforeLimit {
            notes.append(
                "Was \(targetBeforeLimit). A \(type.trackingName.lowercased()) habit takes one answer a day, so "
                    + "\(type.targetLimit) is the most.")
        }
        let days = values.days.count
        if days > 0, days < target {
            notes.append("It has \(days) day\(days == 1 ? "" : "s") a week, so \(target) can't be reached.")
        }
        return notes
    }

    /// "What Grades Mean" or "What Moods Mean".
    var meaningsTitle: String { "What \(type.trackingName)s Mean" }

    /// How many of the type's values have a line: "None", "1 line", or "3 lines".
    var meaningsWords: String {
        let count = type.options.count { !Self.line(values[meaningOf: $0]).isEmpty }
        return count == 0 ? "None" : "\(count) line\(count == 1 ? "" : "s")"
    }

    /// A line as it's saved: without the spaces around it.
    private static func line(_ typed: String) -> String {
        typed.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// What follows a number habit's amount: "pages", "pages a week", or "a week" without a unit.
    var amountWords: String {
        let unit = savedUnit ?? ""
        guard isWeeklyTotal else { return unit }
        return unit.isEmpty ? "a week" : "\(unit) a week"
    }

    /// "or more" or "or fewer", for a day's amount.
    static func name(of rule: AmountRule) -> String {
        rule == .orFewer ? "or fewer" : "or more"
    }

    private var savedUnit: String? {
        let unit = values.unit.trimmingCharacters(in: .whitespacesAndNewlines)
        return unit.isEmpty ? nil : unit
    }

    /// The quick amounts typed, read, in their order, each once.
    private var savedQuickAmounts: [Double] {
        var seen: Set<Double> = []
        return values.quickAmounts.compactMap { Amount.typed($0) }.filter { seen.insert($0).inserted }
    }

    /// "10, 20, 30, 50", or "None".
    var quickAmountsWords: String {
        let amounts = savedQuickAmounts
        return amounts.isEmpty ? "None" : amounts.map { Amount.text($0) }.joined(separator: ", ")
    }

    var daysWords: String { FormWords.days(values.days) }

    /// The chosen times of day in their order, or "All day" with none.
    var timeOfDayWords: String {
        guard !values.timeWindows.isEmpty else { return "All day" }
        return values.timeWindows.sorted { ($0.order ?? 0) < ($1.order ?? 0) }.map(\.displayName)
            .joined(separator: ", ")
    }

    var cooldownWords: String { Self.cooldownWords(values.cooldownDays) }

    static func cooldownWords(_ days: Int) -> String {
        days == 0 ? "Off" : "\(days) day\(days == 1 ? "" : "s") off"
    }

    // MARK: - Saving

    /// Saves the habit, a new one last in the order, in one save. A new target is kept in its history from `today` on. The
    /// caller refreshes the reminders' notifications. A save that fails leaves the form as it was, to try again.
    @discardableResult
    func save(on today: Day, context: ModelContext) throws -> Habit {
        let (name, picture) = self.saved
        let saved: Habit
        let targets: [TargetRecord]
        if let habit {
            // Read before its target changes.
            targets = try TargetRecord.started(for: habit, context: context)
            saved = habit
        } else {
            // Counted before it's inserted.
            let count = try Habit.getCount(context: context)
            saved = Habit(name: name)
            saved.order = Int32(count)
            context.insert(saved)
            targets = []
        }
        saved.name = name
        saved.picture = picture
        saved.frequencyPerWeek = Int32(target)
        saved.checkInTypeRaw = type.rawValue
        saved.lowestCounting = whatCounts.lowest
        let meanings = values.meanings.mapValues(Self.line).filter { !$0.value.isEmpty }
        saved.valueMeanings = meanings.isEmpty ? nil : meanings
        let why = Self.line(values.why)
        saved.why = why.isEmpty ? nil : why
        saved.applicableDayIndexes = values.days.map(\.rawValue).sorted()
        saved.checkInCooldownDays = Int32(values.cooldownDays)
        saved.timeWindows = Array(values.timeWindows)
        // Kept for another type too, as the meanings are, in case it changes back.
        saved.amount = savedAmount
        saved.amountRule = values.amountRule == .orMore ? nil : values.amountRule.rawValue
        saved.unit = savedUnit
        let quickAmounts = savedQuickAmounts
        saved.quickAmounts = quickAmounts.isEmpty ? nil : quickAmounts
        saved.recordTarget(on: today, after: targets, context: context)
        try context.saveAction()
        return saved
    }
}

/// The words the habit form and the reminder form share.
enum FormWords {
    /// "Needs a name", "Needs a day", or "Needs a name and a day"; nil when nothing's missing.
    static func missing(_ needs: [String?]) -> String? {
        let needs = needs.compactMap(\.self)
        return needs.isEmpty ? nil : "Needs " + needs.joined(separator: " and ")
    }

    /// The chosen days: "Every day", "Weekdays", "Mon, Wed, Fri", or "None".
    static func days(_ days: Set<DayOfWeek.Day>) -> String {
        days.isEmpty ? "None" : DayOfWeek.words(forOffsets: days.map(\.rawValue))
    }
}

extension Set {
    /// Whether it holds the element, to set from a control: `$days[contains: .mon]`.
    subscript(contains element: Element) -> Bool {
        get { contains(element) }
        set {
            if newValue { insert(element) } else { remove(element) }
        }
    }

    /// Whether it's just these elements. Setting it, either way, makes it them: tapping the chosen one keeps it.
    subscript(isExactly elements: Set) -> Bool {
        get { self == elements }
        set { self = elements }
    }
}
