import SwiftData
import SwiftUI

/// The way to the habits set aside, from the end of All Habits.
struct SetAsideHabits: Hashable {}

/// The habits set aside, in a card, each with since when. A tap opens the habit's page, which has all it recorded and
/// Bring Back.
struct SetAsideView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query(filter: #Predicate<Habit> { $0.setAsideDayRaw != nil }, sort: Habit.inOrder) private var habits: [Habit]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if habits.isEmpty {
                    Text("Nothing is set aside.")
                        .foregroundStyle(.smallText)
                        .padding(.horizontal, 16)
                } else {
                    VStack(spacing: 0) {
                        ForEach(habits) { habit in
                            row(habit)
                            if habit != habits.last { RowDivider() }
                        }
                    }
                    .onCard()
                    FormNote("They keep what you recorded, and have no reminders until you bring them back.")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .background(.page)
        .navigationTitle("Set Aside")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .title) {
                Text("Set Aside")
                    .titleStyle(.bar)
                    .foregroundStyle(.text)
            }
        }
    }

    private func row(_ habit: Habit) -> some View {
        NavigationLink(value: habit) {
            HStack(spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    // In the name's first line at the accessibility sizes, as on Reorder Habits.
                    let isInName = dynamicTypeSize.isAccessibilitySize
                    if !isInName { HabitPictureMark(picture: habit.picture, place: .reorder) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isInName ? habit.nameWithPicture : habit.name)
                            .foregroundStyle(.text)
                            .accessibilityLabel(habit.name)
                        if let day = habit.setAsideDay {
                            Text(SetAsideWords.since(day, today: Day(.now, calendar: .current), calendar: .current))
                                .font(.subheadline)
                                .foregroundStyle(.smallText)
                        }
                    }
                    .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.smallText)
                    .accessibilityHidden(true)
            }
            .formRow()
        }
        .buttonStyle(.row)
        .accessibilityIdentifier("setAsideRow")
    }
}

/// After the last habit on the grid, how many are set aside, which opens them. As a habit's line, it stays in view while
/// the days scroll sideways.
struct SetAsideLine: View {
    let count: Int
    let visibleWidth: CGFloat
    let gridWidth: CGFloat

    var body: some View {
        let farthest = max(0, gridWidth - visibleWidth)
        NavigationLink(value: SetAsideHabits()) {
            HStack(spacing: 8) {
                Text(SetAsideWords.count(count))
                    .foregroundStyle(.smallText)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.smallText)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
            }
            .formRow()
        }
        .buttonStyle(.row)
        .accessibilityIdentifier("setAsideLine")
        .frame(width: visibleWidth)
        .visualEffect { content, proxy in
            content.offset(x: min(max(proxy.bounds(of: .scrollView)?.minX ?? 0, 0), farthest))
        }
        .frame(width: gridWidth, alignment: .leading)
    }
}

#Preview {
    NavigationStack { SetAsideView() }
        .modelContainer(.preview)
        .fontDesign(.rounded)
}
