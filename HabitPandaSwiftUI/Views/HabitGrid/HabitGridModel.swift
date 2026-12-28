import Observation
import SwiftData
import SwiftUI

/// The All Habits grid's state, and what its cells, titles, and day sheet do. A class, so every row holds the same
/// reference: a check-in then redraws only the cell it changed, and the taps can be tested. Current Focus has one of
/// its own (`CurrentFocusModel`), for its rings and the day's options, and so does habit details, for one habit.
@Observable
final class HabitGridModel {
    /// The day whose options are open.
    struct OpenDay: Identifiable {
        let id = UUID()
        let habit: Habit
        var day: GridDay
        /// Which of the day's marks they were opened from, which a check-in made in them celebrates around.
        var place = Celebration.Place.main
        /// Whether a number habit's options open on its field, for an amount that isn't one of its quick amounts.
        var entersAmount = false
    }

    /// A time of day an answer just finished, as the last one it was waiting for.
    struct Clearing {
        let stop: ClearedStop
        /// Opens it again, for the message's Undo.
        let reopen: () -> Void
    }

    private(set) var report = GridReport.empty
    var openDay: OpenDay?
    var habitToEdit: Habit?
    var toast: FancyToast?
    /// What a priority's stars do next, after the last thing done here that plays one.
    private(set) var effect: PriorityEffect?
    /// What the last check-in here set off, if it's worth a cheer: as long as its message shows. Undo, closing it, and
    /// the next message take it away.
    var celebration: Celebration? { toast?.celebration }
    /// Called with the check-ins each time they're read, for a screen that builds more from them, as Current Focus
    /// does: `afterAdding` when a check-in or a day off was just added.
    @ObservationIgnored var didRead: ((_ checkIns: [CheckIn], _ afterAdding: Bool) -> Void)?
    /// Asked right after that, on Current Focus: what the check-in or day off just added finished. The message says that in
    /// place of the one habit's day, and its Undo takes both back.
    @ObservationIgnored var didClear: (() -> Clearing?)?

    @ObservationIgnored private var habits: [Habit] = []
    @ObservationIgnored private var days: [GridDay] = []
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let refreshReminders: () -> Void
    /// The one habit whose check-ins it reads, for its details page, or nil for every habit's.
    @ObservationIgnored private let habitID: PersistentIdentifier?

    /// `calendar` follows the phone to another time zone. Each day it's given keeps the `Day` it was made as, so a tap
    /// before the screen gives it new days is on the day it shows.
    init(
        calendar: Calendar = .autoupdatingCurrent,
        only habit: Habit? = nil,
        refreshReminders: @escaping () -> Void = { ReminderNotificationService.refreshNotificationsForAllReminders() }
    ) {
        self.calendar = calendar
        self.habitID = habit?.persistentModelID
        self.refreshReminders = refreshReminders
    }

    /// Loads the check-ins from the first day shown on and builds the report from them: on appear, when the habits
    /// or the days change, after an edit, and after each action here. Where each habit starts comes with the habit.
    /// Returns whether they could be read: when not, the report is still the one of the days before.
    @discardableResult
    func load(habits: [Habit], days: [GridDay], context: ModelContext) -> Bool {
        self.habits = habits
        if self.days != days {
            self.days = days
            keepOpenDayOnItsDay()
        }
        return reload(context: context)
    }

    /// On a new day every date moves one column back. The options stay open on the same date, or close if it's no
    /// longer shown.
    private func keepOpenDayOnItsDay() {
        guard let open = openDay?.day.day else { return }
        if let day = days.first(where: { $0.day == open }) {
            openDay?.day = day
        } else {
            openDay = nil
        }
    }

    /// When the check-ins can't be read, the grid keeps what it showed and says so, rather than show none.
    private func reload(context: ModelContext, afterSaving: Bool = false, afterAdding: Bool = false) -> Bool {
        guard let start = days.first?.day else { return false }
        let checkIns: [CheckIn]
        do {
            checkIns =
                try habitID.map { try CheckIn.forGrid(from: start, of: $0, context: context) }
                ?? CheckIn.forGrid(from: start, context: context)
        } catch {
            fail(.couldNotLoad(error, afterSaving: afterSaving))
            return false
        }
        report = GridReport(habits: habits, checkIns: checkIns, firstDay: start, dayCount: days.count)
        didRead?(checkIns, afterAdding)
        return true
    }

    // MARK: - Taps

    /// Today checks in at once. A past day opens its options, so filling one in is deliberate, and so does a graded
    /// habit's today, to choose the value, and a number habit's, to pick or type its amount. So does a pass or fail
    /// habit's today once it has an answer, since another pass would change nothing, and changing it to a miss is a
    /// choice. A done-or-not habit's today, once it's done, takes the check-in back.
    /// `place` is which of the day's marks was tapped.
    func tap(_ habit: Habit, on day: GridDay, in place: Celebration.Place = .main, context: ModelContext) {
        tap(habit, on: day, in: place, checksInAtOnce: day.isToday, context: context)
    }

    /// The same, for a day that checks in at once as today does: the day Current Focus shows, yesterday's too.
    func tap(
        _ habit: Habit, on day: GridDay, in place: Celebration.Place = .main, checksInAtOnce: Bool,
        context: ModelContext
    ) {
        let type = habit.checkInType
        let isDone = report.row(for: habit).hasCheckIn(day.offset)
        if checksInAtOnce, habit.isDoneOrNot, isDone {
            takeBack(habit, on: day, context: context)
        } else if checksInAtOnce, type.checksInWithOneTap, !(type.holdsOneAnswerADay && isDone) {
            checkIn(habit, on: day, value: type.doneValue, in: place, context: context)
        } else {
            open(habit, on: day, in: place)
        }
    }

    /// `entersAmount` opens a number habit's options on its field.
    func open(_ habit: Habit, on day: GridDay, in place: Celebration.Place = .main, entersAmount: Bool = false) {
        openDay = OpenDay(habit: habit, day: day, place: place, entersAmount: entersAmount)
    }

    /// The effect to play on the habit's mark for today, if it's this one's.
    func effect(on habit: Habit) -> PriorityEffect? {
        effect?.habit == habit.persistentModelID ? effect : nil
    }

    /// What to celebrate in the habit's row, if the last check-in was this one's.
    func celebration(of habit: Habit) -> Celebration? {
        celebration.flatMap { $0.habit == habit.persistentModelID ? $0 : nil }
    }

    // MARK: - Actions
    // Each saves once, closes the day's options, and says what it did on the grid, with Undo. When the check-ins can't be
    // read after the save, what's said is that, and nothing plays or is celebrated on a mark that didn't change.

    /// For a habit whose day holds one answer, the new one replaces what the day has, and Undo brings that back.
    /// `place` is which of the day's marks it's celebrated around, unless it's made in the day's options, which know.
    func checkIn(
        _ habit: Habit, on day: GridDay, value: String?, in place: Celebration.Place = .main, context: ModelContext
    ) {
        add(habit.checkInType, value: value, to: habit, on: day, in: place, context: context) {
            try habit.addCheckIn(on: day.day, value: value, context: context)
        }
    }

    func takeDayOff(_ habit: Habit, on day: GridDay, context: ModelContext) {
        add(.dayOff, value: nil, to: habit, on: day, in: .main, context: context) {
            try habit.addDayOffCheckIn(on: day.day, context: context)
        }
    }

    /// Removes one of the open day's check-ins, or a day off taken by hand.
    func remove(_ checkIn: CheckIn, from habit: Habit, context: ModelContext) {
        // Read before the delete, which leaves the row behind.
        let day = checkIn.day.start(in: calendar)
        let deleted: Habit.Deleted
        do {
            deleted = try habit.deleteCheckIns([checkIn], context: context)
        } catch {
            fail(.couldNotSave(error))
            return
        }
        openDay = nil
        guard finish(context: context) else { return }
        toast = .removed(habit: habit.name, on: day, today: today, calendar: calendar) { [weak self] in
            self?.restore(deleted, of: habit, context: context)
        }
    }

    /// Takes back a done-or-not habit's check-ins on the day, which is one unless the day was checked in more than once
    /// before a second tap took one back. A day off stays.
    func takeBack(_ habit: Habit, on day: GridDay, context: ModelContext) {
        let checkIns: [CheckIn]
        do {
            checkIns = try context.fetch(CheckIn.onDay(day.day, of: habit))
        } catch {
            fail(.couldNotLoad(error))
            return
        }
        let deleted: Habit.Deleted
        do {
            deleted = try habit.deleteCheckIns(checkIns.filter { $0.type != .dayOff }, context: context)
        } catch {
            fail(.couldNotSave(error))
            return
        }
        openDay = nil
        guard finish(context: context) else { return }
        toast = .removed(habit: habit.name, on: day.date, today: today, calendar: calendar) { [weak self] in
            self?.restore(deleted, of: habit, context: context)
        }
    }

    /// Makes the habit one of today's priorities, or takes it off them. The stars say it was done, and the same button
    /// takes it back, so it has no toast.
    func setPriority(_ isPriority: Bool, for habit: Habit, context: ModelContext) {
        do {
            try habit.setPriority(isPriority, on: days.last?.day ?? Day(.now, calendar: calendar), context: context)
        } catch {
            fail(.couldNotSave(error))
            return
        }
        let wait = optionsClosing
        openDay = nil
        // The evening's notification is for the priorities still open.
        if finish(context: context), isPriority {
            effect = PriorityEffect(kind: .made, habit: habit.persistentModelID, wait: wait)
        }
        AccessibilityNotification.Announcement("\(habit.name) \(isPriority ? "is" : "isn't") a priority today").post()
    }

    private func restore(_ deleted: Habit.Deleted, of habit: Habit, context: ModelContext) {
        do {
            try habit.restore(deleted, context: context)
        } catch {
            fail(.couldNotSave(error))
            return
        }
        finish(context: context)
    }

    private func add(
        _ type: CheckInType, value: String?, to habit: Habit, on day: GridDay, in place: Celebration.Place,
        context: ModelContext, _ write: () throws -> Habit.Added
    ) {
        let added: Habit.Added
        do {
            added = try write()
        } catch {
            fail(.couldNotSave(error))
            return
        }
        // A priority done today is worth a moment. A miss and a day off are its answer too, but nothing to celebrate.
        let isPriorityDone =
            day.isToday && type != .dayOff && value != "❌" && report.row(for: habit).priority(day.offset) != nil
        let wait = optionsClosing
        let whatCounts = habit.whatCounts
        let celebration = Celebration(
            gain: added.gain(whatCounts), habit: habit.persistentModelID, day: day.day,
            today: days.last?.day ?? day.day, place: openDay?.place ?? place, hasOwnStars: isPriorityDone,
            wait: wait)
        openDay = nil
        guard finish(context: context, afterAdding: true) else { return }
        if isPriorityDone {
            effect = PriorityEffect(kind: .done, habit: habit.persistentModelID, wait: wait)
        }
        let clearing = didClear?()
        let undo: () -> Void = { [weak self] in
            self?.undo(added, of: habit, celebration, reopen: clearing?.reopen, context: context)
        }
        var toast =
            clearing.map { FancyToast.cleared($0.stop, undo: undo) }
            ?? .recorded(
                type, value: value, counts: whatCounts.counts(type, value: value),
                amount: type == .number ? habit.name(of: type, value: value) : nil, habit: habit.name, on: day.date,
                today: today, calendar: calendar, undo: undo)
        toast.celebration = celebration
        self.toast = toast
    }

    /// How long what's done now waits to be seen: until the day's options have closed, when it's done in them. Read
    /// before they close.
    private var optionsClosing: TimeInterval { openDay == nil ? 0 : PriorityEffect.optionsClosing }

    /// What the check-in set off goes with it, though its message may still be up. A later message stays. A time of day it
    /// finished opens again, once the check-in is out of the store.
    private func undo(
        _ added: Habit.Added, of habit: Habit, _ celebration: Celebration?, reopen: (() -> Void)?,
        context: ModelContext
    ) {
        do {
            try habit.undo(added, context: context)
        } catch {
            fail(.couldNotSave(error))
            return
        }
        if let celebration, self.celebration?.id == celebration.id {
            toast = nil
        }
        reopen?()
        finish(context: context)
    }

    /// The options would cover the toast, so they close.
    private func fail(_ error: FancyToast) {
        openDay = nil
        toast = error
    }

    /// The last day shown, which is today.
    private var today: Date { days.last?.date ?? .now }

    /// After a save. Returns whether the check-ins could be read again: when not, the toast says so, and nothing may take
    /// its place.
    @discardableResult
    private func finish(context: ModelContext, afterAdding: Bool = false) -> Bool {
        // The day may be done, which silences its remaining reminders, or be open again.
        refreshReminders()
        return reload(context: context, afterSaving: true, afterAdding: afterAdding)
    }
}
