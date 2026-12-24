import Combine
import SwiftData
import SwiftUI

/// A habit's whole history, opened from its details: one card a month over the sky, newest first, each check-in with
/// its mark, its day, what it recorded, and when it was added. A swipe removes one, with Undo. Delete Check-Ins, in the
/// top bar, deletes every one or those through a day, and asks first.
struct AllCheckInsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let habit: Habit
    @State private var today = Date.today
    /// Read on appear, after every save, so a check-in added or removed anywhere shows, and on a new day.
    @State private var history: CheckInHistory?
    @State private var toast: FancyToast?
    /// What Delete Check-Ins counts, while it's open.
    @State private var deletable: DeletableDays?
    /// Delete Check-Ins' answer, carried out once its sheet is gone, so the sheet never redraws from the history the
    /// delete changes, and the toast shows on this screen.
    @State private var confirmedDeletion: CheckInDeletion?
    /// How far below the top bar the first card starts, when larger text puts it lower than the sky was drawn for. It
    /// doesn't change as the list scrolls.
    @State private var horizon: CGFloat?

    var body: some View {
        // A stack, not a group, so there's a view to appear, and load, before there's a history.
        ZStack {
            if let history {
                if history.isEmpty {
                    empty
                } else {
                    list(history)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .skyBackground(.checkIns, horizon: horizon, isOpen: history?.isEmpty == true)
        .toastView(toast: $toast)
        // The navigation title names the screen for VoiceOver; the title item draws it, in the titles' type.
        .navigationTitle("All Check-Ins")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .title) {
                Text("All Check-Ins")
                    .titleStyle(.bar)
                    .foregroundStyle(.text)
            }
            ToolbarItem(placement: .subtitle) {
                Text(subtitle)
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(.skySmallText)
                    .lineLimit(1)
                    // A long name gives way, and not the count after it.
                    .truncationMode(.middle)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Delete", action: showDelete)
                    .accessibilityLabel("Delete Check-Ins")
                    .disabled(history?.isEmpty ?? true)
            }
        }
        .sheet(item: $deletable, onDismiss: deleteConfirmed) { deletable in
            DeleteCheckInsSheet(habitName: habit.name, days: deletable.days, today: today) {
                confirmedDeletion = $0
            }
        }
        .modifier(DeleteSheetCloser(deletable: $deletable))
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in
            load()
        }
        .onNewDay {
            today = .today
            load()
        }
    }

    /// The habit, and how many check-ins it has.
    private var subtitle: String {
        guard let history else { return habit.name }
        return "\(habit.name), \(history.ids.count)"
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Text("No Check-Ins Yet")
                .titleStyle(.message)
                .foregroundStyle(.text)
            Text("Each check-in shows here, newest first.")
                .foregroundStyle(.skySmallText)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 40)
    }

    private func list(_ history: CheckInHistory) -> some View {
        let metrics = GridMetrics(dynamicTypeSize)
        return List {
            ForEach(history.months) { month in
                Section {
                    // By the IDs, so only the rows drawn read their check-ins (see `CheckInHistory`).
                    ForEach(history.rows(in: month)) { row in
                        let checkIn = history.checkIns[row.index]
                        SwipeableRow(checkIn: checkIn, today: today, metrics: metrics) { remove(checkIn) }
                    }
                } header: {
                    Group {
                        if month.id == history.months.first?.id {
                            // Room for the sky over it, as over a habit's first card, which starts on the horizon.
                            monthHeader(month)
                                .padding(.bottom, 10)
                                .frame(minHeight: SkyScreen.checkIns.horizon, alignment: .bottom)
                                .onGeometryChange(for: CGFloat.self) {
                                    $0.size.height
                                } action: {
                                    horizon = HabitHeaderRoom.horizon(headerHeight: $0)
                                }
                                .listRowInsets(.vertical, 0)
                        } else {
                            monthHeader(month)
                        }
                    }
                    // As far in from the cards' sides as a heading on a habit's page is.
                    .listRowInsets(.horizontal, FormRowMetrics.inset)
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 0, for: .scrollContent)
        .scrollContentBackground(.hidden)
        // The iPhone's own ends in a line, which cuts the cards.
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    /// The month, then its count, right on the sky: in the text color, which is easy to read on all of it, and ending
    /// before the sun or moon, which they would pass over at the far end.
    private func monthHeader(_ month: CheckInHistory.Month) -> some View {
        let name = HistoryWords.month(month.first, calendar: .current, locale: .current)
        let count = "\(month.count) check-in\(month.count == 1 ? "" : "s")"
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout =
            isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return HStack(spacing: 0) {
            layout {
                Text(name)
                    .font(.headline)
                Text(count)
                    .font(.subheadline)
                    .monospacedDigit()
            }
            .foregroundStyle(.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear
                .frame(height: 0)
                .containerRelativeFrame(.horizontal) { width, _ in
                    // The heading already ends this far from the side.
                    HabitHeaderRoom.besideSun(width: width) - 32
                }
        }
        .textCase(nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(count)")
        .accessibilityAddTraits(.isHeader)
    }

    private func load() {
        do {
            history = try CheckIn.history(of: habit, context: modelContext)
            if deletable != nil {
                // Saved while Delete Check-Ins is open, which counts what's there now.
                deletable = try readDeletable()
            }
        } catch {
            // Keeps what it showed.
            toast = .couldNotLoad(error)
        }
    }

    private func showDelete() {
        do {
            deletable = try readDeletable()
        } catch {
            toast = .couldNotLoad(error)
        }
    }

    private func readDeletable() throws -> DeletableDays {
        DeletableDays(id: habit.persistentModelID, days: try CheckIn.days(of: habit, context: modelContext))
    }

    /// A swipe removes one at once, with Undo in the toast.
    private func remove(_ checkIn: CheckIn) {
        // Read before the delete, which leaves the row behind.
        let day = checkIn.day.start(in: .current)
        let deleted: Habit.Deleted
        do {
            deleted = try habit.deleteCheckIns([checkIn], context: modelContext)
        } catch {
            toast = .couldNotSave(error)
            return
        }
        // Without today's check-in, today's reminders are due again.
        ReminderNotificationService.refreshNotificationsForAllReminders()
        toast = .removed(habit: habit.name, on: day) { restore(deleted) }
    }

    private func restore(_ deleted: Habit.Deleted) {
        do {
            try habit.restore(deleted, context: modelContext)
        } catch {
            toast = .couldNotSave(error)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }

    /// Deletes what Delete Check-Ins was told to: the check-ins through its day, or all of them with no day. It asked
    /// first, so it has no Undo.
    private func deleteConfirmed() {
        guard let deletion = confirmedDeletion else { return }
        confirmedDeletion = nil
        let count: Int
        do {
            count = try habit.removeCheckIns(through: deletion.lastDay, context: modelContext)
        } catch {
            toast = .couldNotSave(error)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        toast = .removed("Deleted", "\(count) check-in\(count == 1 ? "" : "s")")
    }
}

/// The history's days, newest first, read as Delete Check-Ins opens. The ID is the habit's, so reading them again while
/// it's open keeps it open.
private struct DeletableDays: Identifiable {
    let id: PersistentIdentifier
    let days: [Day]
}

/// Closes Delete Check-Ins when a notification opens a habit or the tab changes, which would leave it over another
/// screen, as the day's options close. Apart from the list, so a change of path doesn't draw the list again.
private struct DeleteSheetCloser: ViewModifier {
    @Environment(Router.self) private var router
    @Binding var deletable: DeletableDays?

    func body(content: Content) -> some View {
        content
            .onChange(of: router.path) { deletable = nil }
            .onChange(of: router.tab) { deletable = nil }
    }
}

/// A check-in's row in its card, with Remove under a swipe. The card's color is the row's own background here, so its
/// ends are too: while the row is swiped aside the end that leaves the card's side is round, as the iPhone's own is.
private struct SwipeableRow: View {
    let checkIn: CheckIn
    let today: Date
    let metrics: GridMetrics
    let remove: () -> Void

    @State private var isSwiped = false

    var body: some View {
        let corner = isSwiped ? Theme.cardCorner : 0
        CheckInRow(checkIn: checkIn, today: today, metrics: metrics)
            .listRowInsets(.vertical, 8)
            .listRowBackground(
                UnevenRoundedRectangle(cornerRadii: .init(bottomTrailing: corner, topTrailing: corner)).fill(.card)
            )
            .listRowSeparatorTint(.hairline)
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button("Remove", role: .destructive, action: remove)
                    .tint(.deleteSwipe)
            } onPresentationChanged: {
                isSwiped = $0
            }
    }
}

/// One check-in: its mark, as the grid draws it, then its day, and what it recorded with the time it was added. At
/// the accessibility sizes the mark is above the words, which then have the row's width.
private struct CheckInRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let checkIn: CheckIn
    let today: Date
    let metrics: GridMetrics

    var body: some View {
        let calendar = Calendar.current
        let day = HistoryWords.day(checkIn.day, today: today, calendar: calendar, locale: .current)
        let detail = HistoryWords.detail(
            name: checkIn.habit.name(of: checkIn.type, value: checkIn.value), day: checkIn.day,
            addedAt: checkIn.createdAt,
            calendar: calendar, locale: .current)
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout =
            isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 14))
        layout {
            mark
                .frame(width: metrics.disc, height: metrics.disc, alignment: isStacked ? .leading : .center)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(day)
                    .foregroundStyle(.text)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.smallText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: Constants.minTappableDimension)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("checkInRow")
    }

    private var mark: some View {
        let cell = GridReport.Cell(checkIn.type, value: checkIn.value)
        return HabitGridMark(
            cell: cell, asToday: false, isLowMood: cell.isLowMood(checkIn.habit.whatCounts),
            metrics: metrics.besideWords
        )
    }
}

/// Deletes a habit's check-ins: every one, or those through a chosen day, that day included. It says how many stay,
/// its button has the number, and it asks once more, since it has no Undo. Through a Date starts on the first day,
/// which deletes the least. As tall as what it holds, as the day's options are. It hands its answer back and closes;
/// the delete itself waits until it's gone.
struct DeleteCheckInsSheet: View {
    @Environment(\.dismiss) private var dismiss

    let habitName: String
    /// The history's days, newest first.
    let days: [Day]
    let today: Date
    /// Called with what to delete once the question is answered, just before the sheet closes.
    let onDelete: (CheckInDeletion) -> Void

    private enum Choice: Hashable {
        case all, throughADate
    }

    @State private var choice = Choice.throughADate
    @State private var lastDay: Date
    @State private var isQuestionPresented = false
    @State private var height: CGFloat = 0

    init(habitName: String, days: [Day], today: Date, onDelete: @escaping (CheckInDeletion) -> Void) {
        self.habitName = habitName
        self.days = days
        self.today = today
        self.onDelete = onDelete
        _lastDay = State(
            initialValue: CheckInDeletion.choosableDays(days, today: today, calendar: .current).lowerBound)
    }

    var body: some View {
        let calendar = Calendar.current
        let deletion = CheckInDeletion(days: days, through: choice == .all ? nil : lastDay, calendar: calendar)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                Picker("Delete", selection: $choice) {
                    Text("All").tag(Choice.all)
                    Text("Through a Date").tag(Choice.throughADate)
                }
                .pickerStyle(.segmented)
                .controlSize(.extraLarge)
                .padding(.horizontal, 16)
                if choice == .throughADate {
                    DatePicker(
                        "Last Day", selection: $lastDay,
                        in: CheckInDeletion.choosableDays(days, today: today, calendar: calendar),
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .onCard()
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                }
                Text(HistoryWords.deleteNote(deletion, today: today, calendar: calendar, locale: .current))
                    .font(.footnote)
                    .foregroundStyle(.smallText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 32)
                    .padding(.top, 10)
                Button(role: .destructive) {
                    isQuestionPresented = true
                } label: {
                    Text(HistoryWords.deleteButton(deletion))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.main)
                .disabled(deletion.deleting == 0)
                .padding(.horizontal, 16)
                .padding(.top, 16)
            }
            .padding(.bottom, 20)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: {
                height = $0
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(height)])
        .presentationBackground(.page)
        .alert(HistoryWords.deleteQuestion(deletion), isPresented: $isQuestionPresented) {
            Button("Cancel", role: .cancel) {}
            Button(deletion.deleting == 1 ? "Delete Check-In" : "Delete Check-Ins", role: .destructive) {
                onDelete(deletion)
                dismiss()
            }
        } message: {
            Text(HistoryWords.deleteQuestionMessage(deletion, today: today, calendar: calendar, locale: .current))
        }
    }

    /// What it does and the habit at the top left, and the close button at the top right.
    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Delete Check-Ins")
                    .titleStyle(.sheet)
                    .foregroundStyle(.text)
                    .accessibilityAddTraits(.isHeader)
                Text(habitName)
                    .font(.subheadline)
                    .foregroundStyle(.smallText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(role: .close) {
                dismiss()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
        }
        .padding(.leading, 24)
        .padding(.trailing, 16)
        .padding(.top, 16)
        .padding(.bottom, 14)
    }
}

// MARK: - Previews

#Preview {
    NavigationStack {
        AllCheckInsView(habit: PreviewData.habit)
    }
    .modelContainer(.preview)
    .environment(Router())
    .fontDesign(.rounded)
}

#Preview("Largest text") {
    NavigationStack {
        AllCheckInsView(habit: PreviewData.habit)
    }
    .modelContainer(.preview)
    .environment(Router())
    .fontDesign(.rounded)
    .dynamicTypeSize(.accessibility5)
}

#Preview("Delete Check-Ins") {
    let days = (0..<40).map { Day(.today, calendar: .current).adding(days: -$0 * 2) }
    Color.page
        .sheet(isPresented: .constant(true)) {
            DeleteCheckInsSheet(habitName: "Meditate", days: days, today: .today) { _ in }
        }
        .fontDesign(.rounded)
}
