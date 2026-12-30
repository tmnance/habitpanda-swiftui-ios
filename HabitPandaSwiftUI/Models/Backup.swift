import Foundation
import SwiftData

// The models, under names the backup's own types don't hide.
private typealias HabitRow = Habit
private typealias CheckInRow = CheckIn
private typealias ReminderRow = Reminder
private typealias TimeWindowRow = TimeWindow
private typealias TargetRecordRow = TargetRecord

/// Everything the store holds, as values: what a backup file is. A property has the name of the column it keeps, and
/// `BackupTests` fails when a model gains a column that isn't here. A column added later is optional here, so an older
/// file still reads.
///
/// Left out: a habit's first check-in day, which its check-ins set again on the way in, and Current Focus's finished
/// window, which is only for the day.
///
/// Version 3 holds each habit's picture. In a version 2 file, from before habits had one, an emoji at the start of a name
/// is what the owner put there for a picture, so it's read as one (`HabitPicture.lifted(from:)`), as the store's was when
/// it migrated. A version 1 file kept instants instead of days, and isn't read.
///
/// Version 4 holds each habit's target history. A habit from an older file starts one with the target it has, as the
/// store's habits did when it migrated.
///
/// Version 5 holds each habit's why, which is nil in an older file, and version 6 whether its reminders say it, which
/// they don't for an older file. Version 7 holds the day a habit was set aside, how it checks itself in from Apple Health,
/// and which check-ins came from there, all nil in an older file.
nonisolated struct Backup: Codable, Sendable, Equatable {
    static let currentVersion = 7
    private static let oldestVersion = 2
    private static let firstWithPictures = 3

    var version = currentVersion
    var writtenAt: Date
    var timeWindows: [TimeWindow] = []
    var habits: [Habit] = []

    nonisolated struct TimeWindow: Codable, Sendable, Equatable {
        var applicableDaysOfWeekBitmask: Int32?
        var emoji: String
        var name: String
        var order: Int32?
        var uuid: UUID?
    }

    nonisolated struct Habit: Codable, Sendable, Equatable {
        var amount: Double?
        var amountRule: String?
        var applicableDaysOfWeekBitmask: Int32?
        var checkInCooldownDays: Int32?
        var checkInTypeRaw: String?
        var createdAt: Date
        var frequencyPerWeek: Int32
        var healthDaysRaw: [String]?
        var healthRuleRaw: String?
        var lowestCounting: String?
        var name: String
        var order: Int32?
        var picture: String?
        var priorityDaysRaw: [String]?
        var quickAmounts: [Double]?
        var setAsideDayRaw: String?
        var showsWhyInReminders: Bool?
        var unit: String?
        var uuid: UUID
        var valueMeanings: [String: String]?
        var why: String?
        /// Its time windows, as places in the backup's list, since a time window's UUID can be nil.
        var timeWindows: [Int]
        var reminders: [Reminder]
        var checkIns: [CheckIn]
        /// Its target history, the earliest first, or nil in a file from before targets were kept.
        var targetRecords: [TargetRecord]?
    }

    nonisolated struct TargetRecord: Codable, Sendable, Equatable {
        var amount: Double?
        var amountRule: String?
        var applicableDaysOfWeekBitmask: Int32?
        var checkInTypeRaw: String?
        var dayRaw: String?
        var frequencyPerWeek: Int32
        var lowestCounting: String?
        var unit: String?
    }

    nonisolated struct Reminder: Codable, Sendable, Equatable {
        var createdAt: Date
        var frequencyDaysRaw: Int32?
        var hour: Int32
        var isEnabled: Bool
        var minute: Int32
        var uuid: UUID?
    }

    nonisolated struct CheckIn: Codable, Sendable, Equatable {
        var dayRaw: String
        var createdAt: Date
        var sourceRaw: String?
        var typeRaw: String?
        var uuid: UUID?
        var valueRaw: String?
    }

    var checkInCount: Int { habits.reduce(0) { $0 + $1.checkIns.count } }
    var hasReminders: Bool { habits.contains { !$0.reminders.isEmpty } }
}

// MARK: - The file

nonisolated extension Backup {
    enum Failure: LocalizedError {
        case notABackup, olderVersion, newerVersion, didNotReadBack

        var errorDescription: String? {
            switch self {
            case .notABackup: "This file isn't a HabitPanda backup."
            case .olderVersion: "This backup is from an older HabitPanda, and this one can't restore it."
            case .newerVersion: "This backup is from a newer HabitPanda. Update the app first."
            case .didNotReadBack: "The backup didn't read back as it was written, so it wasn't kept."
            }
        }
    }

    /// In the Files app under On My iPhone, HabitPanda. Deleting the app deletes them.
    static var folder: URL { URL.documentsDirectory.appending(path: "Backups") }
    private static let prefix = "HabitPanda "
    /// What the store held before the last restore. One file, outside the count.
    static let beforeRestore = "Before restore.json"

    /// The copies Back Up Now wrote, newest first.
    static func files(in folder: URL = folder) -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
        return names.filter { $0.hasPrefix(prefix) && $0.hasSuffix(".json") }.sorted(by: >)
            .map { folder.appending(path: $0) }
    }

    /// When the newest of those copies was made, or nil with none. It goes by each file's own date, since a copy can
    /// be renamed in the Files app. What a restore kept isn't one: nobody asked for it.
    static func lastCopyDate(in folder: URL = folder) -> Date? {
        files(in: folder)
            .compactMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
            .max()
    }

    /// The moment it was written, so the names sort by age.
    var fileName: String {
        let style = Date.VerbatimFormatStyle(
            format:
                "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)).\(minute: .twoDigits).\(second: .twoDigits)",
            locale: Locale(identifier: "en_US_POSIX"), timeZone: .current, calendar: Calendar(identifier: .gregorian))
        return Self.prefix + writtenAt.formatted(style) + ".json"
    }

    /// Writes the file beside its place, reads it back, and only then puts it there, so a bad file never replaces a
    /// good one. Every copy is kept: the owner deletes them.
    @concurrent @discardableResult func write(to folder: URL = folder, named name: String? = nil) async throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let place = folder.appending(path: name ?? fileName)
        let draft = folder.appending(path: ".writing-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: draft) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        try encoder.encode(self).write(to: draft)
        guard try Self.decode(Data(contentsOf: draft)) == self else { throw Failure.didNotReadBack }
        _ = try FileManager.default.replaceItemAt(place, withItemAt: draft)
        return place
    }

    /// A copy just deleted, held in memory so Undo can put it back as it was.
    struct DeletedFile: Sendable {
        let place: URL
        fileprivate let data: Data
        fileprivate let modified: Date?

        /// Writes it back, with its date, since the list of copies shows that.
        func putBack() throws {
            try data.write(to: place, options: .withoutOverwriting)
            if let modified {
                try FileManager.default.setAttributes(
                    [.modificationDate: modified], ofItemAtPath: place.path(percentEncoded: false))
            }
        }
    }

    /// Deletes a copy, and returns it for `DeletedFile.putBack()`.
    static func delete(_ file: URL) throws -> DeletedFile {
        let data = try Data(contentsOf: file)
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path(percentEncoded: false))
        try FileManager.default.removeItem(at: file)
        return DeletedFile(place: file, data: data, modified: attributes[.modificationDate] as? Date)
    }

    @concurrent static func read(_ file: URL) async throws -> Backup {
        // A file picked from outside the app can be read only between these two calls.
        let isScoped = file.startAccessingSecurityScopedResource()
        defer { if isScoped { file.stopAccessingSecurityScopedResource() } }
        return try decode(Data(contentsOf: file))
    }

    /// The file's backup, or why it isn't one this app restores: its version, a time window it names that isn't in
    /// it, or a day it can't read.
    static func decode(_ data: Data) throws -> Backup {
        struct Header: Decodable { var version: Int }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data) else { throw Failure.notABackup }
        guard header.version <= currentVersion else { throw Failure.newerVersion }
        guard header.version >= oldestVersion else { throw Failure.olderVersion }
        guard var backup = try? decoder.decode(Backup.self, from: data) else { throw Failure.notABackup }
        let places = backup.timeWindows.indices
        guard backup.habits.allSatisfy({ $0.timeWindows.allSatisfy(places.contains) }) else { throw Failure.notABackup }
        for habit in backup.habits {
            guard habit.checkIns.allSatisfy({ $0.day != nil }),
                habit.priorityDaysRaw?.allSatisfy({ Day(stored: $0) != nil }) ?? true,
                habit.healthDaysRaw?.allSatisfy({ Day(stored: $0) != nil }) ?? true,
                habit.setAsideDayRaw.map({ Day(stored: $0) != nil }) ?? true,
                habit.healthRuleRaw.map({ HealthRule(stored: $0) != nil }) ?? true,
                habit.targetRecords?.compactMap(\.dayRaw).allSatisfy({ Day(stored: $0) != nil }) ?? true,
                habit.picture.map({ HabitPicture.only(in: $0) == $0 }) ?? true
            else { throw Failure.notABackup }
        }
        if backup.version < firstWithPictures { backup.liftPictures() }
        backup.version = currentVersion
        return backup
    }

    /// For a file from before habits had pictures.
    private mutating func liftPictures() {
        for index in habits.indices {
            guard let lifted = HabitPicture.lifted(from: habits[index].name) else { continue }
            habits[index].picture = lifted.picture
            habits[index].name = lifted.name
        }
    }

    /// One line a check-in, oldest first, for a spreadsheet or another app. It isn't read back in: the JSON file is.
    func csv() -> String {
        let header = "Date,Habit,Type,Value,Added"
        let rows = habits.flatMap { habit in habit.checkIns.map { (habit: habit, checkIn: $0) } }
            .sorted {
                ($0.checkIn.dayRaw, $0.checkIn.createdAt) < ($1.checkIn.dayRaw, $1.checkIn.createdAt)
            }
        let lines = rows.map { row in
            let fields = [
                row.checkIn.dayRaw, HabitPicture.name(row.habit.name, with: row.habit.picture),
                CheckInType.getFromRawValue(row.checkIn.typeRaw).rawValue, row.checkIn.valueRaw ?? "",
                row.checkIn.createdAt.formatted(.iso8601),
            ]
            return fields.map(Self.quoted).joined(separator: ",")
        }
        return ([header] + lines).joined(separator: "\r\n") + "\r\n"
    }

    private static func quoted(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return field }
        return "\"" + field.replacing("\"", with: "\"\"") + "\""
    }
}

// MARK: - The store

nonisolated extension Backup {
    /// The store as it stands, in a fixed order, so that two backups of the same rows are equal.
    static func make(context: ModelContext, now: Date = .now) throws -> Backup {
        let windows = try context.fetch(FetchDescriptor<TimeWindowRow>())
            .map { (id: $0.persistentModelID, values: TimeWindow($0)) }
            .sorted { $0.values.sortKey < $1.values.sortKey }
        let places = Dictionary(uniqueKeysWithValues: windows.enumerated().map { ($1.id, $0) })
        // One fetch each, not a walk down every habit's relationships.
        let checkIns = Dictionary(grouping: try context.fetch(FetchDescriptor<CheckInRow>())) {
            $0.habit.persistentModelID
        }
        let reminders = Dictionary(grouping: try context.fetch(FetchDescriptor<ReminderRow>())) {
            $0.habit.persistentModelID
        }
        let targets = Dictionary(grouping: try context.fetch(FetchDescriptor<TargetRecordRow>())) {
            $0.habit.persistentModelID
        }
        let habits = try context.fetch(FetchDescriptor<HabitRow>()).map { row in
            Habit(
                row,
                timeWindows: (row.timeWindows ?? []).compactMap { places[$0.persistentModelID] }.sorted(),
                reminders: (reminders[row.persistentModelID] ?? []).map(Reminder.init).sorted {
                    $0.sortKey < $1.sortKey
                },
                checkIns: (checkIns[row.persistentModelID] ?? []).map(CheckIn.init).sorted { $0.sortKey < $1.sortKey },
                targetRecords: (targets[row.persistentModelID] ?? []).map(TargetRecord.init).sorted {
                    $0.sortKey < $1.sortKey
                })
        }
        return Backup(
            writtenAt: now, timeWindows: windows.map(\.values), habits: habits.sorted { $0.sortKey < $1.sortKey })
    }

    /// Deletes every row and inserts the backup's, in one save: all of it or none. Object by object, so a failed save
    /// rolls the deletes back too. The caller refreshes the reminders' notifications.
    func restore(into context: ModelContext) throws {
        // Every read before any delete, so a failed read leaves nothing half done in the context.
        let oldCheckIns = try context.fetch(FetchDescriptor<CheckInRow>())
        let oldTargets = try context.fetch(FetchDescriptor<TargetRecordRow>())
        let oldReminders = try context.fetch(FetchDescriptor<ReminderRow>())
        let oldHabits = try context.fetch(FetchDescriptor<HabitRow>())
        let oldWindows = try context.fetch(FetchDescriptor<TimeWindowRow>())
        // Check-ins and targets first: a habit doesn't list them.
        for row in oldCheckIns { context.delete(row) }
        for row in oldTargets { context.delete(row) }
        for row in oldReminders { context.delete(row) }
        for row in oldHabits { context.delete(row) }
        for row in oldWindows { context.delete(row) }
        let windows = timeWindows.map { $0.insert(into: context) }
        for habit in habits { habit.insert(into: context, timeWindows: windows) }
        try context.saveAction()
    }

    /// Restores the backup after writing what the store holds to `beforeRestore`, so the restore can be undone.
    /// Nothing changes when that file can't be written.
    static func replaceEverything(with backup: Backup, context: ModelContext, folder: URL = folder) async throws {
        try await make(context: context).write(to: folder, named: beforeRestore)
        try backup.restore(into: context)
    }
}

// MARK: - Rows to values and back

nonisolated extension Backup.TimeWindow {
    fileprivate init(_ row: TimeWindowRow) {
        self.init(
            applicableDaysOfWeekBitmask: row.applicableDaysOfWeekBitmask, emoji: row.emoji, name: row.name,
            order: row.order, uuid: row.uuid)
    }

    fileprivate var sortKey: (Int32, String, String, String, Int32) {
        (order ?? 0, name, emoji, uuid?.uuidString ?? "", applicableDaysOfWeekBitmask ?? 0)
    }

    fileprivate func insert(into context: ModelContext) -> TimeWindowRow {
        let row = TimeWindowRow(name: name, emoji: emoji, uuid: uuid)
        row.applicableDaysOfWeekBitmask = applicableDaysOfWeekBitmask
        row.order = order
        context.insert(row)
        return row
    }
}

nonisolated extension Backup.Habit {
    fileprivate init(
        _ row: HabitRow, timeWindows: [Int], reminders: [Backup.Reminder], checkIns: [Backup.CheckIn],
        targetRecords: [Backup.TargetRecord]
    ) {
        self.init(
            amount: row.amount, amountRule: row.amountRule,
            applicableDaysOfWeekBitmask: row.applicableDaysOfWeekBitmask, checkInCooldownDays: row.checkInCooldownDays,
            checkInTypeRaw: row.checkInTypeRaw, createdAt: row.createdAt, frequencyPerWeek: row.frequencyPerWeek,
            healthDaysRaw: row.healthDaysRaw, healthRuleRaw: row.healthRuleRaw, lowestCounting: row.lowestCounting,
            name: row.name, order: row.order, picture: row.picture, priorityDaysRaw: row.priorityDaysRaw,
            quickAmounts: row.quickAmounts, setAsideDayRaw: row.setAsideDayRaw,
            showsWhyInReminders: row.showsWhyInReminders, unit: row.unit, uuid: row.uuid,
            valueMeanings: row.valueMeanings, why: row.why, timeWindows: timeWindows, reminders: reminders,
            checkIns: checkIns, targetRecords: targetRecords)
    }

    fileprivate var sortKey: (Int32, Date, String, String) { (order ?? 0, createdAt, uuid.uuidString, name) }

    fileprivate func insert(into context: ModelContext, timeWindows windows: [TimeWindowRow]) {
        let row = HabitRow(name: name, createdAt: createdAt, uuid: uuid)
        row.amount = amount
        row.amountRule = amountRule
        row.applicableDaysOfWeekBitmask = applicableDaysOfWeekBitmask
        row.checkInCooldownDays = checkInCooldownDays
        row.checkInTypeRaw = checkInTypeRaw
        row.frequencyPerWeek = frequencyPerWeek
        row.healthDaysRaw = healthDaysRaw
        row.healthRuleRaw = healthRuleRaw
        row.lowestCounting = lowestCounting
        row.order = order
        row.picture = picture
        row.priorityDaysRaw = priorityDaysRaw
        row.quickAmounts = quickAmounts
        row.setAsideDayRaw = setAsideDayRaw
        // Off for a why from before the switch: nobody chose to have it in a reminder.
        row.showsWhyInReminders = showsWhyInReminders ?? false
        row.unit = unit
        row.valueMeanings = valueMeanings
        row.why = why
        context.insert(row)
        row.timeWindows = timeWindows.map { windows[$0] }
        for reminder in reminders { reminder.insert(into: context, habit: row) }
        // `decode` turned away a file with a check-in whose day it can't read.
        for checkIn in checkIns {
            guard let day = checkIn.day else { continue }
            context.insert(
                CheckInRow(
                    day: day, createdAt: checkIn.createdAt, habit: row, typeRaw: checkIn.typeRaw,
                    valueRaw: checkIn.valueRaw, uuid: checkIn.uuid, sourceRaw: checkIn.sourceRaw))
            row.noteCheckIn(on: day)
        }
        let records = targetRecords ?? []
        for record in records { record.insert(into: context, habit: row) }
        if records.isEmpty {
            context.insert(TargetRecordRow(of: row, from: nil))
        }
    }
}

nonisolated extension Backup.TargetRecord {
    fileprivate init(_ row: TargetRecordRow) {
        self.init(
            amount: row.amount, amountRule: row.amountRule,
            applicableDaysOfWeekBitmask: row.applicableDaysOfWeekBitmask, checkInTypeRaw: row.checkInTypeRaw,
            dayRaw: row.dayRaw, frequencyPerWeek: row.frequencyPerWeek, lowestCounting: row.lowestCounting,
            unit: row.unit)
    }

    fileprivate var sortKey: String { dayRaw ?? Day.beforeAll }

    fileprivate func insert(into context: ModelContext, habit: HabitRow) {
        // Made with the target the habit has now, so every value is set.
        let row = TargetRecordRow(of: habit, from: nil)
        row.amount = amount
        row.amountRule = amountRule
        row.applicableDaysOfWeekBitmask = applicableDaysOfWeekBitmask
        row.checkInTypeRaw = checkInTypeRaw
        row.dayRaw = dayRaw
        row.frequencyPerWeek = frequencyPerWeek
        row.lowestCounting = lowestCounting
        row.unit = unit
        context.insert(row)
    }
}

nonisolated extension Backup.Reminder {
    fileprivate init(_ row: ReminderRow) {
        self.init(
            createdAt: row.createdAt, frequencyDaysRaw: row.frequencyDaysRaw, hour: row.hour,
            isEnabled: row.isEnabled, minute: row.minute, uuid: row.uuid)
    }

    fileprivate var sortKey: (Date, Int32, Int32, String) { (createdAt, hour, minute, uuid?.uuidString ?? "") }

    fileprivate func insert(into context: ModelContext, habit: HabitRow) {
        let row = ReminderRow(habit: habit, createdAt: createdAt, uuid: uuid)
        row.frequencyDaysRaw = frequencyDaysRaw
        row.hour = hour
        row.isEnabled = isEnabled
        row.minute = minute
        context.insert(row)
    }
}

nonisolated extension Backup.CheckIn {
    fileprivate init(_ row: CheckInRow) {
        self.init(
            dayRaw: row.dayRaw, createdAt: row.createdAt, sourceRaw: row.sourceRaw, typeRaw: row.typeRaw,
            uuid: row.uuid, valueRaw: row.valueRaw)
    }

    /// Its day, or nil when the file's text isn't one.
    var day: Day? { Day(stored: dayRaw) }

    fileprivate var sortKey: (String, Date, String, String, String) {
        (dayRaw, createdAt, uuid?.uuidString ?? "", typeRaw ?? "", valueRaw ?? "")
    }
}
