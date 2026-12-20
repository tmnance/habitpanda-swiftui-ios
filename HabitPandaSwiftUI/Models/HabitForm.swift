import Foundation
import SwiftData

/// What the habit form holds while it's filled in, and the rules it follows: what's missing, the target each type
/// allows, the notes under it, whether leaving would lose anything, and the save. The habit itself changes only in
/// `save(context:)`, so closing the form leaves it as it was.
struct HabitForm {
    struct Values: Equatable {
        var name = ""
        var target = 1
        var type = CheckInType.defaultValue
        /// The lowest value that counts, for the type it was chosen for, or nil for any.
        var lowestCounting: String?
        /// What earns each value, by the value. Lines for the values of another type stay, in case it changes back.
        var meanings: [String: String] = [:]
        var days = DayOfWeek.WeekSubset.all.days
        var timeWindows: Set<TimeWindow> = []
        /// Days off after a check-in, or 0 for none.
        var cooldownDays = 0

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
    /// What it holds now. The target and the type have rules, so they change through the form's own properties.
    var values: Values
    /// The target asked for, when it's more than the type allows.
    private(set) var targetBeforeLimit: Int?

    /// The types a habit can have, in the menu's order.
    static let types: [CheckInType] = [.success, .successOrFailure, .letterGrade, .sentimentEmoji]
    static let cooldownChoices = 0...6

    init(habit: Habit? = nil) {
        self.habit = habit
        var opened = Values()
        if let habit {
            opened.name = habit.name
            opened.target = Int(habit.frequencyPerWeek)
            opened.type = habit.checkInType
            opened.lowestCounting = habit.lowestCounting
            opened.meanings = habit.valueMeanings ?? [:]
            opened.days = Set(habit.applicableDayIndexes.compactMap(DayOfWeek.Day.from(offset:)))
            opened.timeWindows = Set(habit.timeWindows ?? [])
            opened.cooldownDays = Int(habit.checkInCooldownDays ?? 0)
        }
        // A target set above 7 before that was the limit for the type: the form opens with 7, and says why.
        let stored = opened.target
        opened.target = opened.type.allowedTarget(stored)
        targetBeforeLimit = opened.target < stored ? stored : nil
        original = opened
        values = opened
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

    /// Takes what's typed as the target, and returns what its field should say: digits only, and no more than the type
    /// allows. An empty field leaves the target as it is. The field says that back, which isn't a new target, so the note
    /// on why it stopped at the limit stays.
    mutating func typeTarget(_ text: String) -> String {
        let digits = text.filter { ("0"..."9").contains($0) }.drop { $0 == "0" }.prefix(2)
        guard let typed = Int(digits) else { return "" }
        if typed != target { target = typed }
        return String(target)
    }

    /// The name's field grows with its text, and so does a value's, so the Return key adds a line to it. This takes the
    /// line out again: Return ends the typing, and text pasted over several lines goes on one.
    static func name(typing text: String, over before: String) -> (name: String, isDone: Bool) {
        guard text.contains(where: \.isNewline) else { return (text, false) }
        if text.filter({ !$0.isNewline }) == before { return (before, true) }
        return (text.split(whereSeparator: \.isNewline).joined(separator: " "), false)
    }

    // MARK: - What it says

    var isNew: Bool { habit == nil }
    var title: String { isNew ? "Add Habit" : "Edit Habit" }

    private var savedName: String { values.name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var needsName: Bool { savedName.isEmpty }
    var needsDay: Bool { values.days.isEmpty }

    /// What keeps it from being saved, or nil: "Needs a name".
    var missing: String? {
        FormWords.missing([needsName ? "a name" : nil, needsDay ? "a day" : nil])
    }

    /// Whether closing the form would lose something.
    var isChanged: Bool { values != original }

    /// What follows the target's number.
    var targetUnit: String { target == 1 ? "time a week" : "times a week" }

    /// Under the target: why it isn't what was asked for, and that its days can't reach it. Neither stops a save.
    var targetNotes: [String] {
        guard type.holdsOneAnswerADay else { return [] }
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

    /// Saves the habit, a new one last in the order, in one save. The caller refreshes the reminders' notifications. A
    /// save that fails leaves the form as it was, to try again.
    @discardableResult
    func save(context: ModelContext) throws -> Habit {
        let saved: Habit
        if let habit {
            saved = habit
        } else {
            // Counted before it's inserted.
            let count = try Habit.getCount(context: context)
            saved = Habit(name: savedName)
            saved.order = Int32(count)
            context.insert(saved)
        }
        saved.name = savedName
        saved.frequencyPerWeek = Int32(target)
        saved.checkInTypeRaw = type.rawValue
        saved.lowestCounting = whatCounts.lowest
        let meanings = values.meanings.mapValues(Self.line).filter { !$0.value.isEmpty }
        saved.valueMeanings = meanings.isEmpty ? nil : meanings
        saved.applicableDayIndexes = values.days.map(\.rawValue).sorted()
        saved.checkInCooldownDays = Int32(values.cooldownDays)
        saved.timeWindows = Array(values.timeWindows)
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
