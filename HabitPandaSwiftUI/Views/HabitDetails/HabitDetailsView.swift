//
//  HabitDetailsView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import Combine
import SwiftData
import SwiftUI

/// One habit, on one page of cards over the sky: today, the last 7 days against its target, why it matters, its recent
/// days, a month at a time from its first check-in on, its reminders, when it checks itself in, the way to its whole
/// history, and Set Aside and Delete Habit at the end. A habit that's set aside has Bring Back in today's place. Its picture and name are above the first card, which the panda looks over, and the top bar shows them once
/// they scroll away. A `HabitGridModel` of its own reads the habit's days, back to the recent days' first or the shown
/// month's, so today's buttons, the days, and a day's options work as the grid's do, and their toasts show here.
struct HabitDetailsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let habit: Habit
    /// Opened from the grid's Reminders, scrolled to them.
    let showsReminders: Bool

    @State private var grid: HabitGridModel
    @State private var today: Date
    /// The month By Month shows.
    @State private var month: HabitMonth
    /// Every day read, through today: the recent days are the last of them.
    @State private var days: [GridDay]
    @State private var isEditHabitViewPresented = false
    @State private var isDeleteAlertPresented = false
    @State private var checkInCount: Int?
    @State private var deleteMessage = ""
    /// How high the words on the sky are, with the room around them, which is where the first card starts.
    @State private var headerHeight: CGFloat = 0
    @State private var isNameScrolledAway = false
    /// Scrolled to the reminders once, when opened for them, and not again on coming back to the page.
    @State private var hasShownReminders = false

    /// How many days the recent days go back: the grid's.
    private static let recentDayCount = HabitListView.daysToDisplay
    /// From the side of the phone to a card.
    static let margin: CGFloat = 16

    init(habit: Habit, showsReminders: Bool = false) {
        self.habit = habit
        self.showsReminders = showsReminders
        _grid = State(initialValue: HabitGridModel(only: habit))
        let today = Date.today
        let month = HabitMonth(containing: today, calendar: .current)
        _today = State(initialValue: today)
        _month = State(initialValue: month)
        _days = State(initialValue: Self.days(through: today, showing: month))
    }

    /// The recent days, and those back to the first of the shown month's weeks when that's earlier.
    private static func days(through today: Date, showing month: HabitMonth) -> [GridDay] {
        let calendar = Calendar.current
        let recent = calendar.date(byAdding: .day, value: -(recentDayCount - 1), to: today) ?? today
        return GridDay.days(
            from: min(recent, month.firstDay(calendar: calendar)), through: today, calendar: calendar,
            firstOfStrip: recent)
    }

    var body: some View {
        let row = grid.report.row(for: habit)
        let celebration = grid.celebration(of: habit)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    if let today = days.last {
                        card {
                            if let since = habit.setAsideDay {
                                setAsideCard(since: since, today: today.day)
                            } else {
                                HabitDetailsToday(
                                    habit: habit, row: row, today: today, effect: grid.effect(on: habit),
                                    celebration: celebration?.on(today.day, in: .main), grid: grid)
                            }
                        }
                        .background(alignment: .topTrailing) { HabitPagePanda() }
                    }
                    heading("Last 7 Days")
                    card {
                        HabitDetailsChartWrapperView(habit: habit, progress: row.progress, weekBefore: row.weekBefore)
                    }
                    // Over the card's corner, half off it.
                    .overlay(alignment: .topTrailing) {
                        WeekBadge(celebration: celebration, size: .large)
                            .offset(x: -10, y: -9)
                    }
                    heading("Why")
                    HabitDetailsWhy(habit: habit, grid: grid)
                    heading("Recent Days")
                    card(padded: false) {
                        HabitDetailsRecentDays(
                            habit: habit, row: row, days: days.suffix(Self.recentDayCount),
                            openDayOffset: grid.openDay?.day.offset, effect: grid.effect(on: habit),
                            celebration: celebration, grid: grid)
                    }
                    if habit.firstCheckInDay != nil {
                        heading("By Month")
                        card(padded: false) {
                            HabitDetailsMonth(
                                habit: habit, row: row, month: month, days: days,
                                openDayOffset: grid.openDay?.day.offset, effect: grid.effect(on: habit),
                                celebration: celebration, grid: grid, show: show)
                        }
                    }
                    heading("Reminders")
                        .id(Self.remindersID)
                    HabitDetailsRemindersView(habit: habit, grid: grid)
                    if habit.canCheckItselfIn {
                        heading("Apple Health")
                        HabitDetailsHealth(habit: habit, grid: grid)
                    }
                    card(padded: false) { allCheckIns }
                        .padding(.top, 24)
                    card(padded: false) {
                        VStack(spacing: 0) {
                            if !habit.isSetAside {
                                setAsideRow
                                RowDivider()
                            }
                            deleteHabit
                        }
                    }
                    .padding(.top, 40)
                }
                .padding(.horizontal, Self.margin)
                .padding(.bottom, 32)
            }
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > headerHeight - 12
            } action: { _, isScrolledAway in
                isNameScrolledAway = isScrolledAway
            }
            .onAppear {
                load()
                if showsReminders, !hasShownReminders {
                    hasShownReminders = true
                    proxy.scrollTo(Self.remindersID, anchor: .top)
                }
            }
        }
        .skyBackground(.habit, horizon: HabitHeaderRoom.horizon(headerHeight: headerHeight))
        .toastView(toast: $grid.toast, place: .onHabitPage)
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .title) {
                // The page's own heading says it until it scrolls away. VoiceOver has the navigation title.
                HStack(spacing: 0) {
                    // With none, no room is kept for it: there's no list here to line up with.
                    if let picture = habit.picture {
                        HabitPictureMark(picture: picture, place: .gridCloser)
                    }
                    Text(habit.name)
                        .titleStyle(.bar)
                        .foregroundStyle(.text)
                        .lineLimit(1)
                }
                .opacity(isNameScrolledAway ? 1 : 0)
                .animation(.easeInOut(duration: 0.2), value: isNameScrolledAway)
                .accessibilityHidden(true)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") {
                    isEditHabitViewPresented = true
                }
            }
        }
        .sheet(item: $grid.openDay) { openDay in
            DaySheet(openDay: openDay, grid: grid)
        }
        .modifier(DetailsDayCloser(grid: grid))
        // An edit can change the habit's type and its days.
        .sheet(isPresented: $isEditHabitViewPresented, onDismiss: { load() }) {
            HabitAddEditView(habitToEdit: habit)
        }
        .alert("Delete “\(habit.name)”?", isPresented: $isDeleteAlertPresented) {
            Button("Cancel", role: .cancel) {}
            Button("Delete Habit", role: .destructive, action: delete)
        } message: {
            Text(deleteMessage)
        }
        .onNewDay {
            // A month on show stays, unless it was today's and today is now in the next.
            let wasThisMonth = month == HabitMonth(containing: today, calendar: .current)
            today = .today
            if wasThisMonth {
                month = HabitMonth(containing: today, calendar: .current)
            }
            load()
        }
        .onCheckedInElsewhere { load() }
        // Every action on the page saves, and the count follows.
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in
            countCheckIns()
        }
    }

    private static let remindersID = "reminders"

    private var header: some View {
        HabitDetailsHeader(
            picture: habit.picture, name: habit.name,
            timesOfDay: habit.orderedTimeWindows.map { "\($0.displayEmoji) \($0.displayName)" }.joined(separator: ", ")
        )
        // Its room is from the sides of the phone, and past the cards' margins.
        .padding(.horizontal, -Self.margin)
        .onGeometryChange(for: CGFloat.self) {
            $0.size.height
        } action: {
            headerHeight = $0
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.text)
            .padding(.horizontal, 16)
            .padding(.top, 26)
            .padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private func card(padded: Bool = true, @ViewBuilder _ content: () -> some View) -> some View {
        content()
            .padding(padded ? 16 : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onCard()
    }

    /// The count goes under the name at the accessibility sizes, so the name keeps the row's width.
    private var allCheckIns: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 8))
        return NavigationLink(value: HabitCheckIns(habit: habit)) {
            HStack(spacing: 8) {
                layout {
                    // A hyphen that doesn't break, so the largest text breaks at the space.
                    Text("All Check\u{2011}Ins")
                        .foregroundStyle(.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let checkInCount {
                        Text("\(checkInCount)")
                            .monospacedDigit()
                            .foregroundStyle(.smallText)
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.smallText)
            }
            .formRow()
        }
        .buttonStyle(.row)
        .accessibilityLabel("All Check-Ins")
        .accessibilityValue(checkInCount.map { "\($0)" } ?? "")
    }

    /// In today's place while the habit is set aside.
    private func setAsideCard(since day: Day, today: Day) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Set Aside")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.text)
                Text(SetAsideWords.since(day, today: today, calendar: .current))
                    .font(.subheadline)
                    .foregroundStyle(.smallText)
            }
            .accessibilityElement(children: .combine)
            Button(action: bringBack) {
                Text("Bring Back").frame(maxWidth: .infinity)
            }
            .buttonStyle(.main)
        }
    }

    private var setAsideRow: some View {
        Button(action: setAside) {
            HStack(spacing: 8) {
                Text("Set Aside")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "archivebox")
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.text)
            .formRow()
        }
        .buttonStyle(.row)
        .accessibilityHint("Takes it off the grid, and keeps what you recorded")
    }

    private var deleteHabit: some View {
        Button(role: .destructive, action: askToDelete) {
            HStack(spacing: 8) {
                Text("Delete Habit")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "trash")
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.delete)
            .formRow()
        }
        .buttonStyle(.row)
    }

    /// Reads the days, and how many check-ins the habit has: on appear, as after its history was open, on a new day,
    /// after an edit, and for another month. After an action on the page, the grid reads its days again itself, and the
    /// save recounts. Returns whether the days could be read.
    @discardableResult
    private func load() -> Bool {
        days = Self.days(through: today, showing: month)
        let isRead = grid.load(habits: [habit], days: days, context: modelContext)
        countCheckIns()
        return isRead
    }

    /// Shows another month. When its days can't be read the page stays on the one it showed, whose marks it still has,
    /// and the toast says so.
    private func show(_ other: HabitMonth) {
        let shown = month
        month = other
        if !load() {
            month = shown
            load()
        }
    }

    private func countCheckIns() {
        do {
            checkInCount = try modelContext.checkedCount(CheckIn.all(of: habit))
        } catch {
            grid.toast = .couldNotLoad(error)
        }
    }

    /// The question names what goes with the habit, so it counts them as it's asked.
    private func askToDelete() {
        do {
            let checkIns = try modelContext.checkedCount(CheckIn.all(of: habit))
            let reminders = try modelContext.checkedCount(Reminder.all(of: habit))
            deleteMessage = HabitDetailsWords.deleteMessage(checkIns: checkIns, reminders: reminders)
        } catch {
            grid.toast = .couldNotLoad(error)
            return
        }
        isDeleteAlertPresented = true
    }

    /// Off the grid, Current Focus, and the reminders at once, with Undo. The page stays, so what it became is in view.
    private func setAside() {
        let today = Day(today, calendar: .current)
        change { try habit.setAside(on: today, context: modelContext) }
        guard habit.isSetAside else { return }
        grid.toast = .setAside(habit.name) {
            change { try habit.bringBack(today: today, context: modelContext) }
        }
    }

    private func bringBack() {
        guard let since = habit.setAsideDay else { return }
        change { try habit.bringBack(today: Day(today, calendar: .current), context: modelContext) }
        guard !habit.isSetAside else { return }
        grid.toast = .done("Brought Back", habit.name) {
            change { try habit.setAside(on: since, context: modelContext) }
        }
    }

    /// Saves, or says it couldn't, then has the reminders follow, and Apple Health, which may have today's answer for a habit
    /// brought back.
    private func change(_ save: () throws -> Void) {
        do {
            try save()
        } catch {
            grid.toast = .couldNotSave(error)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        Task { await HealthCheckIns.shared.run() }
    }

    private func delete() {
        do {
            try Habit.delete(habit, context: modelContext)
        } catch {
            grid.toast = .couldNotSave(error)
            return
        }
        ReminderNotificationService.refreshNotificationsForAllReminders()
        router.reset()
    }
}

/// Closes the day's options when a notification opens a habit or the tab changes, which would leave them over another
/// screen. Apart from the page, so a change of path doesn't draw the page again.
private struct DetailsDayCloser: ViewModifier {
    @Environment(Router.self) private var router
    let grid: HabitGridModel

    func body(content: Content) -> some View {
        content
            .onChange(of: router.path) { grid.openDay = nil }
            .onChange(of: router.tab) { grid.openDay = nil }
    }
}

#Preview {
    NavigationStack {
        HabitDetailsView(habit: PreviewData.habit)
    }
    .modelContainer(.preview)
    .environment(Router())
    .fontDesign(.rounded)
}

#Preview("Largest text") {
    NavigationStack {
        HabitDetailsView(habit: PreviewData.habit)
    }
    .modelContainer(.preview)
    .environment(Router())
    .fontDesign(.rounded)
    .dynamicTypeSize(.accessibility5)
}
