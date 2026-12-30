//
//  FancyToastModifier.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 11/10/22.
//  (Modified from https://betterprogramming.pub/swiftui-create-a-fancy-toast-component-in-10-minutes-e6bae6021984)
//

import OSLog
import SwiftUI

/// What a toast says, and in which color: a card in the color of what it shows, with the mark that was recorded, what
/// happened, the habit and the day under it, and Undo (`docs/THEME-GUIDELINES.md`, Toasts).
struct FancyToast: Equatable {
    /// The card's color: the check-in toast, the miss toast, which is neutral, the day off toast, or the delete and
    /// error color.
    enum Tone: Equatable {
        case done, missed, dayOff, error
    }

    /// The mark on the card: what was recorded, as the grid draws it, or a warning.
    enum Mark: Equatable {
        case check, cross, dayOff, warning, undo
        /// A grade's letter.
        case value(String)
        /// The panda's face, gray for a mood too low to count.
        case mood(MoodFace.Mood, counts: Bool)
    }

    let id = UUID()
    var tone: Tone
    var mark: Mark
    /// What happened, in title case.
    var title: String
    /// What it happened to, as a sentence: the habit and the day, for a check-in.
    var message: String
    /// The marks of a time of day's habits, between the two, once the last of them has its answer.
    var marks: [ClearedStop.Mark] = []
    /// How long it shows, in seconds. Zero shows it until it's closed, as an error is.
    var duration: Double = 4.5
    /// Shows an Undo button that runs this and closes the toast.
    var undo: (() -> Void)?
    /// What the check-in set off, if it's worth a cheer. It lasts as long as the toast does.
    var celebration: Celebration?

    static func == (lhs: FancyToast, rhs: FancyToast) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - What each toast says

extension FancyToast {
    /// A check-in, a grade, a mood, a miss, a day off, or an amount, recorded for `habit` on `day`. An amount's words,
    /// with its unit, go after the day: "Read, today: 30 pages". `counts` is whether it counts toward the target.
    static func recorded(
        _ type: CheckInType, value: String?, counts: Bool = true, amount: String? = nil, habit: String, on day: Date,
        today: Date = .now, calendar: Calendar = .current, undo: @escaping () -> Void
    ) -> FancyToast {
        let message = habitAndDay(habit, day, today: today, calendar: calendar)
        switch (type, value) {
        case (.number, _):
            return FancyToast(
                tone: .done, mark: .check, title: "Checked In", message: message + (amount.map { ": \($0)" } ?? ""),
                undo: undo)
        case (.dayOff, _):
            return FancyToast(tone: .dayOff, mark: .dayOff, title: "Day Off", message: message, undo: undo)
        case (.successOrFailure, "❌"):
            return FancyToast(tone: .missed, mark: .cross, title: "Missed", message: message, undo: undo)
        case (.letterGrade, let value?), (.sentimentEmoji, let value?):
            let mood = type == .sentimentEmoji ? MoodFace.Mood(rawValue: value) : nil
            return FancyToast(
                tone: .done, mark: mood.map { .mood($0, counts: counts) } ?? .value(value),
                title: type.name(of: value), message: message, undo: undo)
        default:
            return FancyToast(tone: .done, mark: .check, title: "Checked In", message: message, undo: undo)
        }
    }

    /// One of `habit`'s check-ins on `day`, removed. Neutral, as a miss is.
    static func removed(
        habit: String, on day: Date, today: Date = .now, calendar: Calendar = .current, undo: @escaping () -> Void
    ) -> FancyToast {
        removed("Removed", habitAndDay(habit, day, today: today, calendar: calendar), undo: undo)
    }

    /// Something removed or deleted that isn't one check-in: a reminder, a backup copy, or several check-ins.
    static func removed(_ title: String, _ message: String, undo: (() -> Void)? = nil) -> FancyToast {
        FancyToast(tone: .missed, mark: .cross, title: title, message: message, undo: undo)
    }

    /// Something done that isn't a check-in: a backup, or finishing a time of day.
    static func done(_ title: String, _ message: String, undo: (() -> Void)? = nil) -> FancyToast {
        FancyToast(tone: .done, mark: .check, title: title, message: message, undo: undo)
    }

    /// What Apple Health checked in, oldest first: "Run, today, from Apple Health", or with several, "Run and Walk, from
    /// Apple Health".
    static func fromHealth(
        _ checkIns: [CheckIn], today: Date = .now, calendar: Calendar = .current, undo: @escaping () -> Void
    ) -> FancyToast {
        let what: String
        if checkIns.count == 1 {
            what = habitAndDay(
                checkIns[0].habit.name, checkIns[0].day.start(in: calendar), today: today, calendar: calendar)
        } else {
            var names: [String] = []
            for name in checkIns.map(\.habit.name) where !names.contains(name) { names.append(name) }
            what = names.formatted(.list(type: .and))
        }
        return FancyToast(
            tone: .done, mark: .check, title: "Checked In", message: "\(what), from Apple Health", undo: undo)
    }

    /// A habit set aside, in the color of a day off, whose marks it's like.
    static func setAside(_ habit: String, undo: @escaping () -> Void) -> FancyToast {
        FancyToast(tone: .dayOff, mark: .dayOff, title: "Set Aside", message: habit, undo: undo)
    }

    /// A time of day finished by its last open habit's answer, in place of that answer's own message: "Afternoon Cleared",
    /// its habits' marks, and how many are at their target.
    static func cleared(_ stop: ClearedStop, undo: @escaping () -> Void) -> FancyToast {
        FancyToast(
            tone: .done, mark: .check, title: stop.title, message: stop.targets, marks: stop.marks, undo: undo)
    }

    /// Back to a finished time of day, from its stop on Current Focus, with how many habits are left in it. Neutral.
    static func wentBack(to name: String, left: Int, undo: @escaping () -> Void) -> FancyToast {
        FancyToast(
            tone: .missed, mark: .undo, title: "Back to \(name)", message: CurrentFocusPlan.count(left), undo: undo)
    }

    /// A save that failed, and was rolled back. The toast says so in plain words, and the log keeps the error.
    static func couldNotSave(_ error: any Error) -> FancyToast {
        Logger.persistence.failure("Couldn't save", error)
        return failed("Couldn't Save", "Nothing was changed. Try again.")
    }

    /// A read that failed. The screen keeps what it showed, and the log keeps the error. `afterSaving` is for the read
    /// that follows a save, when something was changed.
    static func couldNotLoad(_ error: any Error, afterSaving: Bool = false) -> FancyToast {
        Logger.persistence.failure("Couldn't load", error)
        return failed(
            "Couldn't Load",
            afterSaving
                ? "Your change was saved. What's shown may be out of date."
                : "What's shown may be out of date. Nothing was changed.")
    }

    /// An error in words of its own. It shows until it's closed.
    static func failed(_ title: String, _ message: String) -> FancyToast {
        FancyToast(tone: .error, mark: .warning, title: title, message: message, duration: 0)
    }

    /// "Meditate, today", "Meditate, yesterday", or "Meditate, Dec 12", with the year when it isn't this year's.
    static func habitAndDay(_ habit: String, _ day: Date, today: Date, calendar: Calendar) -> String {
        let style = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        let when =
            if calendar.isDate(day, inSameDayAs: today) {
                "today"
            } else if calendar.isDate(day, inSameDayAs: yesterday) {
                "yesterday"
            } else if calendar.isDate(day, equalTo: today, toGranularity: .year) {
                day.formatted(style.month(.abbreviated).day())
            } else {
                day.formatted(style.month(.abbreviated).day().year())
            }
        return "\(habit), \(when)"
    }
}

// MARK: - Showing it

extension View {
    /// Shows the toast over the view, in its place on the screen.
    func toastView(toast: Binding<FancyToast?>, place: ToastPlace = .aboveTabBar) -> some View {
        self.modifier(FancyToastModifier(toast: toast, place: place))
    }
}

struct FancyToastModifier: ViewModifier {
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var toast: FancyToast?
    let place: ToastPlace
    @State private var dismissTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    mainToastView()
                }
                .padding(.bottom, place.lift)
                // One that's celebrated from a day's options comes up once they've closed, with the panda.
                .animation(toast.map { arrival.delay($0.celebration?.wait ?? 0) } ?? leaving, value: toast)
            }
            .onChange(of: toast) {
                showToast()
            }
    }

    private var arrival: Animation { reduceMotion ? .easeInOut : .spring() }
    private var leaving: Animation { reduceMotion ? .easeInOut : .default }

    @ViewBuilder func mainToastView() -> some View {
        if let toast {
            FancyToastView(
                toast: toast,
                place: place,
                close: { dismissToast() },
                undo: toast.undo.map { undo in { dismissToast(undoing: undo) } }
            )
            // A tap anywhere on it closes it.
            .onTapGesture { dismissToast() }
            // With Reduce Motion it fades instead of moving.
            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            .id(toast.id.uuidString)  // ensure a clean redraw for each new toast
        }
    }

    private func showToast() {
        guard let toast else { return }

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        AccessibilityNotification.Announcement("\(toast.title). \(toast.message)").post()

        // An earlier toast's timer would close this one early. An error stays until it's closed, and so does one with
        // Undo while VoiceOver is on, since reaching its button takes longer.
        dismissTask?.cancel()
        dismissTask = nil
        guard toast.duration > 0, !(voiceOver && toast.undo != nil) else { return }
        dismissTask = Task {
            try? await Task.sleep(for: .seconds(toast.duration))
            guard !Task.isCancelled else { return }
            dismissToast()
        }
    }

    private func dismissToast(undoing undo: (() -> Void)? = nil) {
        $toast.close(undoing: undo)
        dismissTask?.cancel()
        dismissTask = nil
    }
}

extension Binding<FancyToast?> {
    /// Closes the toast, and undoes what it says when that's how it's closed. Never in `withAnimation`: that makes the two
    /// changes two transactions, and as the second begins, SwiftUI draws the first with the check-in still there. A row
    /// of the grid drawn then can stay done. The overlay animates the toast away.
    func close(undoing undo: (() -> Void)? = nil) {
        wrappedValue = nil
        undo?()
    }
}
