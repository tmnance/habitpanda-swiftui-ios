import SwiftData
import SwiftUI

/// One day's options for a habit, from the grid or Current Focus, as tiles that show the mark each leaves: Check In, or
/// a grade or mood habit's five values, in rows when the owner wrote what they mean; Missed, for a pass or fail habit;
/// and Day Off, which says why when it can't be tapped. Today also has Make Priority, or Remove Priority, across the
/// sheet. Then the day's check-ins, each with Remove. The day's answer is
/// a filled tile with a ring. Every action closes the sheet, and its toast shows on the screen it came from. The sheet
/// is as tall as what it holds, and scrolls when that's more than the screen.
struct DaySheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let habit: Habit
    let day: GridDay
    let grid: HabitGridModel
    /// The day's check-ins, a day off taken by hand among them.
    @Query private var checkIns: [CheckIn]
    @State private var height: CGFloat = 0

    init(openDay: HabitGridModel.OpenDay, grid: HabitGridModel) {
        habit = openDay.habit
        day = openDay.day
        self.grid = grid
        _checkIns = Query(CheckIn.onDay(openDay.day.date, of: openDay.habit, calendar: .current))
    }

    var body: some View {
        let metrics = GridMetrics(dynamicTypeSize)
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let type = habit.checkInType
        let noDayOff = grid.report.row(for: habit).noDayOff(day.offset)
        // A grade, a mood, or a pass or a miss is the day's one answer, marked here; picking another replaces it.
        let answers = type.holdsOneAnswerADay ? type.answers(in: checkIns) : []
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(isStacked: isStacked)
                VStack(spacing: 8) {
                    if type.asksForValue {
                        if habit.hasMeanings {
                            ValueRows(habit: habit, answers: answers, metrics: metrics) { value in
                                grid.checkIn(habit, on: day, value: value, context: modelContext)
                            }
                        } else {
                            tiles(isStacked: isStacked) {
                                ForEach(type.options, id: \.self) { value in
                                    valueTile(value, of: type, isAnswer: answers.contains(value), metrics, isStacked)
                                }
                            }
                        }
                        dayOffTile(isEnabled: noDayOff == nil, isWide: !isStacked, metrics, isStacked)
                    } else {
                        tiles(isStacked: isStacked) {
                            let done = type.doneValue
                            tile("Check In", isAnswer: done.map(answers.contains) ?? false, metrics, isStacked) {
                                grid.checkIn(habit, on: day, value: done, context: modelContext)
                            } mark: { color in
                                MarkSymbol(name: "checkmark", size: metrics.disc, color: color ?? .doneDrawn)
                            }
                            if type == .successOrFailure {
                                tile("Missed", isAnswer: answers.contains("❌"), metrics, isStacked) {
                                    grid.checkIn(habit, on: day, value: "❌", context: modelContext)
                                } mark: { color in
                                    MarkSymbol(name: "xmark", size: metrics.disc, color: color ?? .missed)
                                }
                            }
                            dayOffTile(isEnabled: noDayOff == nil, isWide: false, metrics, isStacked)
                        }
                    }
                }
                .padding(.horizontal, 16)
                if let noDayOff {
                    Text(
                        noDayOff.sentence(offset: day.offset, date: day.date, isToday: day.isToday, calendar: .current)
                    )
                    .font(.footnote)
                    .foregroundStyle(.smallText)
                    .padding(.top, 9)
                    .padding(.horizontal, 32)
                }
                if day.isToday {
                    priorityTile(metrics, isStacked)
                        .padding(.top, noDayOff == nil ? 8 : 14)
                        .padding(.horizontal, 16)
                }
                if !checkIns.isEmpty {
                    DayCheckIns(checkIns: checkIns, habit: habit, isToday: day.isToday, metrics: metrics, grid: grid)
                }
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
    }

    /// The habit and the day at the top left, and the close button at the top right.
    private func header(isStacked: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.title3.bold())
                    .foregroundStyle(.text)
                    .accessibilityAddTraits(.isHeader)
                Text(isStacked ? day.shortTitle : day.title)
                    .font(.subheadline)
                    .foregroundStyle(.smallText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(role: .close) {
                grid.openDay = nil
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

    /// Tiles side by side, each as wide as the others and as tall as the tallest; at the accessibility sizes, a column
    /// of rows.
    private func tiles(isStacked: Bool, @ViewBuilder _ content: () -> some View) -> some View {
        let layout = isStacked ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout { content() }
            .fixedSize(horizontal: false, vertical: true)
    }

    /// A tile with its mark above its name, or beside it at the accessibility sizes. `mark` gets the color a mark
    /// takes on the day's answer, or nil for its own.
    private func tile(
        _ name: String, isAnswer: Bool, _ metrics: GridMetrics, _ isStacked: Bool, action: @escaping () -> Void,
        @ViewBuilder mark: (Color?) -> some View
    ) -> some View {
        Button(action: action) {
            TileLabel(isStacked: isStacked, minHeight: metrics.tile) {
                mark(isAnswer ? .onDoneFilled : nil)
                Text(name)
                    .font(.subheadline.weight(.semibold))
            }
        }
        .buttonStyle(.tile(isAnswer: isAnswer))
        .accessibilityLabel(name)
        .accessibilityAddTraits(isAnswer ? .isSelected : [])
    }

    /// A grade's letter, or a mood's face with its word under it, which is what VoiceOver reads.
    private func valueTile(
        _ value: String, of type: CheckInType, isAnswer: Bool, _ metrics: GridMetrics, _ isStacked: Bool
    ) -> some View {
        let word = type == .sentimentEmoji ? CheckInType.moodWords[value] : nil
        return Button {
            grid.checkIn(habit, on: day, value: value, context: modelContext)
        } label: {
            TileLabel(isStacked: isStacked, minHeight: metrics.tile) {
                Text(value)
                    .font(.title2.bold())
                if let word {
                    Text(word)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
        .buttonStyle(.tile(isAnswer: isAnswer))
        .accessibilityLabel(word ?? value)
        .accessibilityAddTraits(isAnswer ? .isSelected : [])
    }

    /// Day Off: one tile among the others, or under a grade or mood habit's values, across the sheet, with its mark
    /// beside its name.
    private func dayOffTile(isEnabled: Bool, isWide: Bool, _ metrics: GridMetrics, _ isStacked: Bool) -> some View {
        Button {
            grid.takeDayOff(habit, on: day, context: modelContext)
        } label: {
            if isWide {
                wideLabel("Day Off", symbol: "zzz", color: .dayOff, metrics)
            } else {
                TileLabel(isStacked: isStacked, minHeight: metrics.tile) {
                    MarkSymbol(name: "zzz", size: metrics.disc, color: .dayOff)
                    Text("Day Off")
                        .font(.subheadline.weight(.semibold))
                }
            }
        }
        .buttonStyle(.tile(isAnswer: false))
        .disabled(!isEnabled)
        .accessibilityLabel("Day Off")
    }

    /// Make Priority, or Remove Priority on one that is, across the sheet. Only today has it.
    private func priorityTile(_ metrics: GridMetrics, _ isStacked: Bool) -> some View {
        let isPriority = grid.report.row(for: habit).priority(day.offset) != nil
        let words = PriorityWords(isPriority: isPriority)
        return Button {
            grid.setPriority(!isPriority, for: habit, context: modelContext)
        } label: {
            if isStacked {
                TileLabel(isStacked: true, minHeight: metrics.tile) {
                    MarkSymbol(name: words.symbol, size: metrics.disc, color: .text)
                    Text(words.button)
                        .font(.subheadline.weight(.semibold))
                }
            } else {
                wideLabel(words.button, symbol: words.symbol, color: .text, metrics)
            }
        }
        .buttonStyle(.tile(isAnswer: false))
        .accessibilityLabel(words.button)
    }

    /// A mark beside its name, in the middle of a tile as wide as the sheet.
    private func wideLabel(_ name: String, symbol: String, color: Color, _ metrics: GridMetrics) -> some View {
        HStack(spacing: 10) {
            MarkSymbol(name: symbol, size: metrics.mark, color: color)
            Text(name)
                .font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity, minHeight: metrics.row)
    }
}

/// What the button that sets a priority says and shows, in today's options and in the habit's menu.
struct PriorityWords {
    let isPriority: Bool

    var button: String { isPriority ? "Remove Priority" : "Make Priority" }
    var symbol: String { isPriority ? "star.slash" : "star" }
}

/// What a tile holds: a column centered in the tile, or at the accessibility sizes a row from the leading edge.
private struct TileLabel<Content: View>: View {
    let isStacked: Bool
    let minHeight: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        let layout = isStacked ? AnyLayout(HStackLayout(spacing: 22)) : AnyLayout(VStackLayout(spacing: 6))
        layout { content }
            .multilineTextAlignment(isStacked ? .leading : .center)
            .padding(.horizontal, isStacked ? 22 : 2)
            .padding(.vertical, isStacked ? 8 : 6)
            .frame(
                maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity,
                alignment: isStacked ? .leading : .center)
    }
}

/// The day's check-ins under This Day, or Today, each with Remove. A day off taken by hand is one of them.
private struct DayCheckIns: View {
    @Environment(\.modelContext) private var modelContext

    let checkIns: [CheckIn]
    let habit: Habit
    let isToday: Bool
    let metrics: GridMetrics
    let grid: HabitGridModel

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(isToday ? "Today" : "This Day")
                .font(.body.weight(.semibold))
                .foregroundStyle(.text)
                .padding(.horizontal, 32)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(checkIns) { checkIn in
                    row(checkIn)
                        .overlay(alignment: .top) {
                            if checkIn.id != checkIns.first?.id {
                                Rectangle().fill(.hairline).frame(height: 1).padding(.leading, 16)
                            }
                        }
                }
            }
            .background(.card, in: .rect(cornerRadius: 26))
            .padding(.horizontal, 16)
        }
        .padding(.top, 18)
    }

    /// What was recorded, and Remove beside it, or under it once they don't fit side by side.
    private func row(_ checkIn: CheckIn) -> some View {
        let name = Text(checkIn.type.name(of: checkIn.value))
            .foregroundStyle(.text)
        let remove = Button("Remove") {
            grid.remove(checkIn, from: habit, context: modelContext)
        }
        .buttonStyle(.second)
        .controlSize(.small)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                name
                Spacer(minLength: 0)
                remove
            }
            VStack(alignment: .leading, spacing: 8) {
                name
                remove
            }
        }
        // Stacked, the card still spans the sheet.
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(minHeight: metrics.row)
    }
}

// MARK: - Previews

/// The sheet for a new habit of `type` in the preview store, today or yesterday, with `values` checked in that day.
private func previewSheet(
    _ name: String, _ type: CheckInType, values: [String?], isToday: Bool = true, meanings: [String: String]? = nil
) -> some View {
    let context = ModelContainer.preview.mainContext
    let habit = Habit(name: name)
    habit.checkInTypeRaw = type.rawValue
    habit.valueMeanings = meanings
    context.insert(habit)
    let days = GridDay.days(from: .yesterday, through: .today, calendar: .current)
    let day = days[isToday ? 1 : 0]
    for value in values {
        _ = try? habit.addCheckIn(forDate: day.date, value: value, calendar: .current, context: context)
    }
    let grid = HabitGridModel(refreshReminders: {})
    grid.load(habits: [habit], days: days, context: context)
    return DaySheet(openDay: .init(habit: habit, day: day), grid: grid)
        .modelContainer(.preview)
        .background(.page)
        .fontDesign(.rounded)
}

#Preview("Plain, checked in twice yesterday") {
    previewSheet("Make the bed", .success, values: [nil, nil], isToday: false)
}

#Preview("Pass or fail, missed today") {
    previewSheet("No sugar", .successOrFailure, values: ["❌"])
}

#Preview("Mood, answered") {
    previewSheet("Journal", .sentimentEmoji, values: ["🙂"])
}

#Preview("Grade, with what it means") {
    previewSheet(
        "Deep work block", .letterGrade, values: ["B"],
        meanings: ["A": "Two hours, phone in the other room", "B": "Two hours, with a break", "C": "About an hour"])
}

#Preview("Grade, largest text") {
    previewSheet("Deep work block", .letterGrade, values: ["B"])
        .dynamicTypeSize(.accessibility5)
}
