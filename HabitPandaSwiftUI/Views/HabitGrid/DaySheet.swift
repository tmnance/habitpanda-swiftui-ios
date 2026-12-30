import SwiftData
import SwiftUI

/// One day's options for a habit, from the grid or Current Focus, as tiles that show the mark each leaves: Check In, or
/// a grade or mood habit's five values, in rows when the owner wrote what they mean, or a number habit's quick amounts
/// and Other Amount, which opens a field for any amount; Missed, for a pass or fail habit; and Day Off, which says why
/// when it can't be tapped. Today also has Make Priority, or Remove Priority, across the sheet. Then the day's
/// check-ins, each with Remove. The day's answer is a filled tile with a ring. Every action closes the sheet, and its
/// toast shows on the screen it came from. The sheet is as tall as what it holds, and scrolls when that's more than the
/// screen.
struct DaySheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let habit: Habit
    let day: GridDay
    let grid: HabitGridModel
    /// The day's check-ins, a day off taken by hand among them.
    @Query private var checkIns: [CheckIn]
    @State private var height: CGFloat = 0
    /// Whether a number habit's field shows, in place of its quick amounts: from the start without any.
    @State private var entersAmount: Bool

    init(openDay: HabitGridModel.OpenDay, grid: HabitGridModel) {
        habit = openDay.habit
        day = openDay.day
        self.grid = grid
        _checkIns = Query(CheckIn.onDay(openDay.day.day, of: openDay.habit))
        _entersAmount = State(initialValue: openDay.entersAmount || openDay.habit.quickAmountList.isEmpty)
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
                DaySheetHeader(habit: habit, day: day) { grid.openDay = nil }
                VStack(spacing: 8) {
                    if type == .number {
                        AmountOptions(
                            habit: habit, day: day, answer: answers.first.flatMap(Amount.read), metrics: metrics,
                            entersAmount: $entersAmount, grid: grid)
                        dayOffTile(isEnabled: noDayOff == nil, isWide: !isStacked, metrics, isStacked)
                    } else if type.asksForValue {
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
                                MarkSymbol(name: "checkmark", size: metrics.face, color: color ?? .doneDrawn)
                            }
                            if type == .successOrFailure {
                                tile("Missed", isAnswer: answers.contains("❌"), metrics, isStacked) {
                                    grid.checkIn(habit, on: day, value: "❌", context: modelContext)
                                } mark: { color in
                                    MarkSymbol(name: "xmark", size: metrics.face, color: color ?? .missed)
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

    /// A grade's letter, or the panda's face for a mood, with its word under it, which is what VoiceOver reads.
    private func valueTile(
        _ value: String, of type: CheckInType, isAnswer: Bool, _ metrics: GridMetrics, _ isStacked: Bool
    ) -> some View {
        let word = type == .sentimentEmoji ? CheckInType.moodWords[value] : nil
        return Button {
            grid.checkIn(habit, on: day, value: value, context: modelContext)
        } label: {
            TileLabel(isStacked: isStacked, minHeight: metrics.tile) {
                if let mood = MoodFace.Mood(rawValue: value) {
                    // Never gray here, where that would look like one that can't be chosen.
                    MoodFace(mood, size: metrics.face)
                } else {
                    Text(value)
                        .font(.title2.bold())
                }
                if let word {
                    Text(word)
                        .font(.subheadline.weight(.semibold))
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
                wideLabel("Day Off", metrics) { DayOffMark(size: metrics.mark) }
            } else {
                TileLabel(isStacked: isStacked, minHeight: metrics.tile) {
                    DayOffMark(size: metrics.face)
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
                    MarkSymbol(name: words.symbol, size: metrics.face, color: .text)
                    Text(words.button)
                        .font(.subheadline.weight(.semibold))
                }
            } else {
                // The star is as large as the Zs beside Day Off, and takes the same room.
                wideLabel(words.button, metrics) {
                    MarkSymbol(name: words.symbol, size: metrics.face, color: .text)
                        .frame(width: metrics.mark, height: metrics.mark)
                }
            }
        }
        .buttonStyle(.tile(isAnswer: false))
        .accessibilityLabel(words.button)
    }

    /// A mark beside its name, in the middle of a tile as wide as the sheet.
    private func wideLabel(
        _ name: String, _ metrics: GridMetrics, @ViewBuilder mark: () -> some View
    ) -> some View {
        HStack(spacing: 10) {
            mark()
            Text(name)
                .font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity, minHeight: metrics.row)
    }
}

/// The habit's picture, its name, and the day at the top left of its options, and the close button at the top right. At
/// the accessibility sizes the name and the day are under the two, with the sheet's width, so no word is broken.
struct DaySheetHeader: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let habit: Habit
    let day: GridDay
    let close: () -> Void

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: isStacked ? .center : .top, spacing: 10) {
                HStack(spacing: 0) {
                    HabitPictureMark(picture: habit.picture, place: .dayOptions)
                    if !isStacked {
                        title(day.title)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: Constants.minTappableDimension, alignment: .leading)
                Button(role: .close, action: close)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
            }
            if isStacked {
                title(day.shortTitle)
                    // VoiceOver reads the name before Close, as at the other sizes.
                    .accessibilitySortPriority(1)
            }
        }
        .accessibilityElement(children: .contain)
        .padding(.leading, 24)
        .padding(.trailing, 16)
        .padding(.top, 16)
        .padding(.bottom, 14)
    }

    private func title(_ day: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(habit.name)
                .titleStyle(.sheet)
                .foregroundStyle(.text)
                .accessibilityAddTraits(.isHeader)
            Text(day)
                .font(.subheadline)
                .foregroundStyle(.smallText)
        }
    }
}

/// What the button that sets a priority says and shows, in today's options and in the habit's menu.
struct PriorityWords {
    let isPriority: Bool

    var button: String { isPriority ? "Remove Priority" : "Make Priority" }
    var symbol: String { isPriority ? "star.slash" : "star" }
}

/// A number habit's quick amounts as tiles, today's marked, with Other Amount across the sheet; or its field, which
/// takes the keyboard, with Save. An amount replaces what the day has, and the sheet says so.
private struct AmountOptions: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FocusState private var isTyping: Bool
    @State private var typed = ""

    let habit: Habit
    let day: GridDay
    /// The day's amount, if it has one.
    let answer: Double?
    let metrics: GridMetrics
    @Binding var entersAmount: Bool
    let grid: HabitGridModel

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        VStack(spacing: 8) {
            if entersAmount {
                field
                replaces
                Button(action: save) {
                    Text("Save").frame(maxWidth: .infinity)
                }
                .buttonStyle(.main)
                .disabled(Amount.typed(typed) == nil)
                .padding(.top, 4)
            } else {
                let layout = isStacked ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
                layout {
                    ForEach(habit.quickAmountList, id: \.self) { amount in
                        tile(amount, isStacked: isStacked)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                replaces
                Button {
                    entersAmount = true
                } label: {
                    Text("Other Amount")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: metrics.row)
                }
                .buttonStyle(.tile(isAnswer: false))
            }
        }
    }

    /// The amount, typed with the number pad, and the habit's unit after it.
    private var field: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            TextField("Amount", text: $typed, prompt: Text(verbatim: "0").foregroundStyle(.smallText))
                .titleStyle(.entry)
                .foregroundStyle(.text)
                .keyboardType(.decimalPad)
                .focused($isTyping)
                .fixedSize()
                .accessibilityLabel("Amount" + (habit.unit.map { " in \($0)" } ?? ""))
            if let unit = habit.unit, !unit.isEmpty {
                Text(unit)
                    .font(.title3)
                    .foregroundStyle(.smallText)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: metrics.tile)
        .onCard()
        .contentShape(.rect)
        .onTapGesture { isTyping = true }
        .onChange(of: typed) {
            let cleaned = Amount.cleaned(typed)
            if cleaned != typed { typed = cleaned }
        }
        .task {
            // The sheet may still be rising: the field takes the keyboard once it can.
            while !isTyping {
                isTyping = true
                try? await Task.sleep(for: .milliseconds(50))
                if Task.isCancelled { return }
            }
        }
    }

    /// Under the amounts, when the day has one already: "Replaces today's 7.5 hours."
    @ViewBuilder private var replaces: some View {
        if let answer {
            Text("Replaces \(day.isToday ? "today's" : "this day's") \(Amount.text(answer, unit: habit.unit)).")
                .font(.footnote)
                .foregroundStyle(.smallText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
        }
    }

    /// A quick amount, with the habit's unit under it.
    private func tile(_ amount: Double, isStacked: Bool) -> some View {
        Button {
            grid.checkIn(habit, on: day, value: Amount.stored(amount), context: modelContext)
        } label: {
            TileLabel(isStacked: isStacked, minHeight: metrics.tile) {
                Text(Amount.text(amount))
                    .font(.title3.bold())
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit = habit.unit, !unit.isEmpty {
                    Text(unit)
                        .font(.caption2.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
        .buttonStyle(.tile(isAnswer: amount == answer))
        .accessibilityLabel(Amount.text(amount, unit: habit.unit))
        .accessibilityAddTraits(amount == answer ? .isSelected : [])
    }

    private func save() {
        guard let amount = Amount.typed(typed) else { return }
        grid.checkIn(habit, on: day, value: Amount.stored(amount), context: modelContext)
    }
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
                                RowDivider()
                            }
                        }
                }
            }
            .onCard()
            .padding(.horizontal, 16)
        }
        .padding(.top, 18)
    }

    /// What was recorded, and Remove beside it, or under it once they don't fit side by side.
    private func row(_ checkIn: CheckIn) -> some View {
        let name = VStack(alignment: .leading, spacing: 2) {
            Text(habit.name(of: checkIn.type, value: checkIn.value))
                .foregroundStyle(.text)
            if checkIn.isFromHealth {
                Text("From Apple Health")
                    .font(.subheadline)
                    .foregroundStyle(.smallText)
            }
        }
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
    _ name: String, _ type: CheckInType, values: [String?], isToday: Bool = true, meanings: [String: String]? = nil,
    unit: String? = nil, quickAmounts: [Double]? = nil
) -> some View {
    let context = ModelContainer.preview.mainContext
    let habit = Habit(name: name)
    habit.checkInTypeRaw = type.rawValue
    habit.valueMeanings = meanings
    habit.unit = unit
    habit.quickAmounts = quickAmounts
    context.insert(habit)
    let days = GridDay.days(from: .yesterday, through: .today, calendar: .current)
    let day = days[isToday ? 1 : 0]
    for value in values {
        _ = try? habit.addCheckIn(on: day.day, value: value, context: context)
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

#Preview("Number, with quick amounts") {
    previewSheet("Read", .number, values: ["20"], unit: "pages", quickAmounts: [10, 20, 30, 50])
}

#Preview("Number, typed") {
    previewSheet("Sleep", .number, values: [], unit: "hours")
}

#Preview("Grade, largest text") {
    previewSheet("Deep work block", .letterGrade, values: ["B"])
        .dynamicTypeSize(.accessibility5)
}
