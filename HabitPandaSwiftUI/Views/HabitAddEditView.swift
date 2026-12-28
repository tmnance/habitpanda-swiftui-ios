//
//  HabitAddEditView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import SwiftData
import SwiftUI

/// Adds or edits a habit, in a sheet: one row for each field, which says what's chosen now, so the whole habit is on
/// one screen. Tracking, What Counts, and Cooldown open a menu, and the rest open in place. A number habit's target is
/// a weekly total or an amount a day, chosen by a chip, and it has a unit and quick amounts. Its picture is at the start
/// of the name's field, and why it matters is the last row. `HabitForm` holds what's typed and the rules.
struct HabitAddEditView: View {
    fileprivate enum Field: Hashable {
        case name, target, amount, unit, why
        /// Any emoji, for the picture, from the emoji keyboard.
        case anyEmoji
        /// The line on what a value means.
        case meaning(String)
        /// One of a number habit's quick amounts, by its place.
        case quickAmount(Int)

        /// Whether it types with the number pad, which has no Return key.
        var hasNumberPad: Bool {
            switch self {
            case .target, .amount, .quickAmount: true
            case .name, .anyEmoji, .unit, .why, .meaning: false
            }
        }
    }

    @Environment(\.modelContext) private var modelContext

    @State private var form: HabitForm
    @State private var timeWindows: [TimeWindow] = []
    @State private var isMeaningsOpen = false
    @State private var isQuickAmountsOpen = false
    @State private var isDaysOpen = false
    @State private var isTimeOfDayOpen = false
    @State private var toast: FancyToast?
    @FocusState private var focus: Field?

    init(habitToEdit: Habit? = nil) {
        _form = State(initialValue: HabitForm(habit: habitToEdit))
    }

    var body: some View {
        FormSheet(
            title: form.title, missing: form.missing, isChanged: form.isChanged, typingIn: focus, shownWhole: Field.why,
            toast: $toast, save: save
        ) {
            FormHeading("Name")
            NameField(form: $form, focus: $focus)
            if form.needsName, !form.isNew {
                FormNote("A habit needs a name.")
            }
            FormHeading("Target")
                .padding(.top, 22)
            FormCard {
                if form.type == .number {
                    NumberTargetRows(form: $form, focus: $focus)
                } else {
                    TargetRow(form: $form, focus: $focus)
                }
            }
            ForEach(form.targetNotes, id: \.self) { FormNote($0) }
            FormCard {
                FormMenuRow(title: "Tracking", choices: HabitForm.types, selection: $form.type, name: \.trackingName)
                if form.type == .number {
                    RowDivider()
                    UnitRow(form: $form, focus: $focus)
                    RowDivider()
                    FormDisclosureRow(
                        title: "Quick Amounts", value: form.quickAmountsWords, isOpen: $isQuickAmountsOpen
                    ) {
                        QuickAmountFields(form: $form, focus: $focus)
                    }
                }
                if form.type.asksForValue {
                    RowDivider()
                    FormMenuRow(
                        title: "What Counts", choices: WhatCounts.choices(for: form.type), selection: $form.whatCounts,
                        name: \.choiceName)
                    RowDivider()
                    FormDisclosureRow(title: form.meaningsTitle, value: form.meaningsWords, isOpen: $isMeaningsOpen) {
                        MeaningFields(form: $form, focus: $focus)
                    }
                }
            }
            .padding(.top, 23)
            FormCard {
                FormDisclosureRow(title: "Days", value: form.daysWords, isOpen: $isDaysOpen) {
                    DaysOfWeekPicker(days: $form.values.days)
                }
                RowDivider()
                FormDisclosureRow(title: "Time of Day", value: form.timeOfDayWords, isOpen: $isTimeOfDayOpen) {
                    TimeWindowPicker(timeWindows: timeWindows, selection: $form.values.timeWindows)
                }
                RowDivider()
                FormMenuRow(
                    title: "Cooldown", choices: Array(HabitForm.cooldownChoices),
                    selection: $form.values.cooldownDays, name: HabitForm.cooldownWords)
            }
            .padding(.top, 23)
            if form.needsDay {
                FormNote("Choose at least one day.")
            }
            VStack(alignment: .leading, spacing: 0) {
                FormCard { WhyRow(form: $form, focus: $focus) }
                // Only while it's typed, so a new habit's panda still fits on the screen.
                if focus == .why {
                    FormNote("It shows on the habit's page, and its reminders say it, on the Lock Screen too.")
                }
            }
            .padding(.top, 23)
            .id(Field.why)
            // While the keyboard is down.
            if focus == nil {
                ReadyPanda(form: form)
            }
        }
        .onAppear(perform: loadTimeWindows)
        .toolbar {
            // The number pad has no Return key. The target's own row has its Done.
            if let focus, focus.hasNumberPad, focus != .target {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { self.focus = nil }
                }
            }
        }
        .task {
            // Adding starts with the name; its field may not take the keyboard on the first try.
            guard form.isNew else { return }
            while focus != .name {
                focus = .name
                try? await Task.sleep(for: .milliseconds(50))
                if Task.isCancelled { return }
            }
        }
    }

    private func loadTimeWindows() {
        do {
            timeWindows = try TimeWindow.getAll(context: modelContext)
        } catch {
            // The habit's own are still there to see, and to save.
            timeWindows = form.habit?.orderedTimeWindows ?? []
            toast = .couldNotLoad(error)
        }
    }

    private func save() throws {
        try form.save(on: Day(.now, calendar: .autoupdatingCurrent), context: modelContext)
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }
}

/// The name, with the habit's picture at the start of its field, and under it where the picture came from, or the few to
/// choose from. A long name wraps, its row grows, and the picture stays beside its first line.
private struct NameField: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var form: HabitForm
    @FocusState.Binding var focus: HabitAddEditView.Field?
    /// Kept while the form is open, so the phone's model stays ready for the next name.
    @State private var suggester = PictureSuggester.forForm()
    /// Where to put the name's caret, once the field was given another name than was typed. Nil the rest of the time,
    /// when the caret is the field's own.
    @State private var caret: TextSelection?
    @State private var anyEmojiGate = EmojiKeyboard.Gate()

    var body: some View {
        let metrics = FormRowMetrics(dynamicTypeSize)
        VStack(alignment: .leading, spacing: 0) {
            FormCard {
                HStack(alignment: .top, spacing: 0) {
                    PicturePlace(field: form.picture, height: metrics.height) {
                        slide { form.picture.placeTapped() }
                    }
                    .padding(.leading, 6)
                    name(metrics)
                }
            }
            .background(alignment: .topLeading) {
                // Here whether or not the few are, so the keyboard changes over without going down.
                EmojiKeyboard(gate: anyEmojiGate) { typed in
                    slide {
                        // Which closes the few, and the name has its keyboard again.
                        form.picture.choose(typed: typed)
                    }
                }
                .focused($focus, equals: .anyEmoji)
                .accessibilityLabel("Any emoji")
                .accessibilityHidden(focus != .anyEmoji)
            }
            if let note = form.picture.note {
                PictureNote(note: note, offer: form.picture.offer) { form.picture.startSuggesting() }
            } else {
                PictureTray(
                    field: form.picture,
                    choose: { emoji in slide { form.picture.choose(emoji) } },
                    chooseNone: { slide { form.picture.chooseNone() } },
                    chooseAny: EmojiKeyboard.isOn ? { openAnyEmoji() } : nil
                )
                .padding(.leading, 4)
                .padding(.top, 8)
            }
        }
        .onChange(of: form.values.name) { before, typed in
            var changed = form
            let isDone = changed.nameChanged(from: before)
            let name = changed.values.name
            if name != typed {
                form = changed
                caret = TextSelection(insertionPoint: HabitForm.caret(in: name, typing: typed, over: before))
            }
            if isDone { focus = nil }
        }
        .onChange(of: focus) { before, _ in
            if before == .name { form.picture.left() }
        }
        .onChange(of: form.picture.choices == nil) { _, isClosed in
            if isClosed, focus == .anyEmoji { focus = .name }
        }
        .onAppear { suggester.warm() }
        .task(id: form.picture.ask) {
            guard let ask = form.picture.ask else { return }
            let emoji = await suggester.emoji(for: ask.name)
            if !Task.isCancelled { form.picture.answered(emoji, to: ask) }
        }
    }

    /// The name, with the picture told of each letter in the same change, so a letter draws the form once. What the form
    /// takes out again, a line from Return or an emoji at the start, goes in first and `onChange` takes it out: the field
    /// keeps what was typed when it's given back what it had.
    private var typedName: Binding<String> {
        Binding {
            form.values.name
        } set: { typed in
            caret = nil
            var changed = form
            changed.values.name = typed
            _ = changed.nameChanged(from: form.values.name)
            if changed.values.name == typed { form = changed } else { form.values.name = typed }
        }
    }

    /// The caret for the field to take, which is let go of as soon as it moves. A plain binding would hold every place the
    /// caret has been, and with one the field loses the first letter after a space.
    private var movedCaret: Binding<TextSelection?> {
        Binding {
            caret
        } set: { _ in
            caret = nil
        }
    }

    private func name(_ metrics: FormRowMetrics) -> some View {
        ZStack(alignment: .topLeading) {
            let example = "Such as Make the bed"
            // Not the field's own prompt, which stays on one line and is cut at the largest text sizes.
            if form.values.name.isEmpty {
                Text(example)
                    .foregroundStyle(.smallText)
                    .accessibilityHidden(true)
            }
            TextField("Name", text: typedName, selection: movedCaret, prompt: Text(verbatim: ""), axis: .vertical)
                .foregroundStyle(.text)
                .focused($focus, equals: .name)
                .submitLabel(.done)
                .accessibilityLabel("Name")
                .accessibilityHint(example)
        }
        .padding(.leading, 12)
        .padding(.trailing, FormRowMetrics.inset)
        .padding(.vertical, metrics.room)
        .frame(minHeight: metrics.height)
        .contentShape(.rect)
        .onTapGesture { focus = .name }
    }

    private func openAnyEmoji() {
        anyEmojiGate.isOpen = true
        focus = .anyEmoji
    }

    /// Opens or closes the few, which moves what's below.
    private func slide(_ change: () -> Void) {
        withAnimation(reduceMotion ? nil : .snappy, change)
    }
}

/// Under a new habit's cards once it can be saved: the panda, standing, and when the habit starts. Not at the
/// accessibility text sizes, where the words need its room.
private struct ReadyPanda: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let form: HabitForm
    @State private var today = Date.today

    var body: some View {
        Group {
            if !dynamicTypeSize.isAccessibilitySize,
                let words = form.startWords(today: today, calendar: .autoupdatingCurrent)
            {
                HStack(spacing: 16) {
                    Panda(.standing, width: 100)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ready when you are")
                            .font(.headline)
                            .foregroundStyle(.text)
                        Text(words)
                            .font(.subheadline)
                            .foregroundStyle(.smallText)
                    }
                }
                .accessibilityElement(children: .combine)
                .padding(.horizontal, FormRowMetrics.inset)
                .padding(.top, 34)
            }
        }
        .onNewDay { today = .today }
    }
}

/// The target, with its stepper beside it, or under it at the accessibility text sizes. A tap on its number, or on the
/// words after it, opens the number pad, for a target far from the one shown.
private struct TargetRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var form: HabitForm
    @FocusState.Binding var focus: HabitAddEditView.Field?
    @State private var text = ""

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                // Empty, it shows the target it still has.
                TextField("Target", text: $text, prompt: Text("\(form.target)").foregroundStyle(.smallText))
                    .font(.body.bold())
                    .monospacedDigit()
                    .keyboardType(.numberPad)
                    .focused($focus, equals: .target)
                    .fixedSize()
                    .accessibilityLabel("Target, \(form.targetUnit)")
                // A space that grows with the text.
                Text(" \(form.targetUnit)")
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.text)
            .frame(maxWidth: .infinity, minHeight: Constants.minTappableDimension, alignment: .leading)
            .contentShape(.rect)
            .onTapGesture { focus = .target }
            FormStepper(
                title: "Target", words: "\(form.target) \(form.targetUnit)", value: $form.target,
                range: 1...form.type.targetLimit)
        }
        .padding(.horizontal, FormRowMetrics.inset)
        .padding(.vertical, 8)
        .onAppear { text = String(form.target) }
        .onChange(of: text) {
            let cleaned = form.typeTarget(text)
            if cleaned != text { text = cleaned }
        }
        // From the stepper, or from a type that allows less.
        .onChange(of: form.target) {
            if Int(text) != form.target { text = String(form.target) }
        }
        .onChange(of: focus) {
            // Typing replaces the number.
            text = focus == .target ? "" : String(form.target)
        }
        .toolbar {
            // The number pad has no Return key.
            if focus == .target {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focus = nil }
                }
            }
        }
    }
}

/// A number habit's target: chips for a weekly total or an amount a day, then the amount, with its unit after it and,
/// for an amount a day, whether it counts at that or more or at that or fewer, then how many times a week.
private struct NumberTargetRows: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var form: HabitForm
    @FocusState.Binding var focus: HabitAddEditView.Field?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ChipFlow {
                Toggle("A Weekly Total", isOn: chip(isWeeklyTotal: true))
                    .toggleStyle(.chip)
                Toggle("An Amount a Day", isOn: chip(isWeeklyTotal: false))
                    .toggleStyle(.chip)
            }
            .padding(.horizontal, FormRowMetrics.inset)
            .padding(.vertical, 12)
            RowDivider()
            amountRow
            if !form.isWeeklyTotal {
                RowDivider()
                TargetRow(form: $form, focus: $focus)
            }
        }
    }

    /// One of the two chips: tapping the chosen one keeps it.
    private func chip(isWeeklyTotal: Bool) -> Binding<Bool> {
        Binding {
            form.isWeeklyTotal == isWeeklyTotal
        } set: { isOn in
            if isOn { form.isWeeklyTotal = isWeeklyTotal }
        }
    }

    private var amountRow: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        let words = form.amountWords
        return layout {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                TextField(
                    "Amount", text: $form.values.amount, prompt: Text(verbatim: "0").foregroundStyle(.smallText)
                )
                .font(.body.bold())
                .monospacedDigit()
                .keyboardType(.decimalPad)
                .focused($focus, equals: .amount)
                .fixedSize()
                .accessibilityLabel(words.isEmpty ? "Amount" : "Amount, \(words)")
                if !words.isEmpty {
                    // A space that grows with the text.
                    Text(" \(words)")
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(.text)
            .frame(maxWidth: .infinity, minHeight: Constants.minTappableDimension, alignment: .leading)
            .contentShape(.rect)
            .onTapGesture { focus = .amount }
            .id(HabitAddEditView.Field.amount)
            if !form.isWeeklyTotal {
                Menu {
                    Picker("Counts", selection: $form.values.amountRule) {
                        ForEach(HabitForm.dayRules, id: \.self) { rule in
                            Text(HabitForm.name(of: rule)).tag(rule)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } label: {
                    HStack(spacing: 6) {
                        Text(HabitForm.name(of: form.values.amountRule))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.text)
                    .padding(.horizontal, 14)
                    .frame(minHeight: Constants.minTappableDimension)
                    .background(.controlFill, in: .capsule)
                }
                .buttonStyle(.row)
                .accessibilityLabel("Counts at")
                .accessibilityValue(HabitForm.name(of: form.values.amountRule))
            }
        }
        .padding(.horizontal, FormRowMetrics.inset)
        .padding(.vertical, 8)
        .onChange(of: form.values.amount) {
            let cleaned = Amount.cleaned(form.values.amount)
            if cleaned != form.values.amount { form.values.amount = cleaned }
        }
    }
}

/// What a number habit counts in, typed, such as pages. It follows every amount the habit shows.
private struct UnitRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var form: HabitForm
    @FocusState.Binding var focus: HabitAddEditView.Field?

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout =
            isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            Text("Unit")
                .foregroundStyle(.text)
                .accessibilityHidden(true)
            TextField("Unit", text: $form.values.unit, prompt: Text("Such as pages").foregroundStyle(.smallText))
                .foregroundStyle(.text)
                .multilineTextAlignment(isStacked ? .leading : .trailing)
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .focused($focus, equals: .unit)
                .accessibilityLabel("Unit")
        }
        .formRow(alignment: .leading)
        .onTapGesture { focus = .unit }
        .id(HabitAddEditView.Field.unit)
        .onChange(of: form.values.unit) {
            // One line, and short enough to follow a number in a cell's words.
            let unit = String(form.values.unit.filter { !$0.isNewline }.prefix(HabitForm.unitLength))
            if unit != form.values.unit { form.values.unit = unit }
        }
    }
}

/// A field for each quick amount, all optional: four in a row, or two at the accessibility sizes.
private struct QuickAmountFields: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var form: HabitForm
    @FocusState.Binding var focus: HabitAddEditView.Field?

    var body: some View {
        let perRow = dynamicTypeSize.isAccessibilitySize ? 2 : HabitForm.quickAmountCount
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: perRow), spacing: 8) {
                ForEach(0..<HabitForm.quickAmountCount, id: \.self) { place in
                    field(place)
                }
            }
            Text("Each one is a tile in the day's options, so one tap records it.")
                .font(.footnote)
                .foregroundStyle(.smallText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, FormRowMetrics.inset)
        .padding(.vertical, 12)
    }

    private func field(_ place: Int) -> some View {
        TextField(
            "Quick amount \(place + 1)", text: $form.values.quickAmounts[place], prompt: Text(verbatim: "")
        )
        .font(.body.bold())
        .monospacedDigit()
        .multilineTextAlignment(.center)
        .keyboardType(.decimalPad)
        .focused($focus, equals: .quickAmount(place))
        .foregroundStyle(.text)
        .frame(minHeight: Constants.minTappableDimension)
        .background(.controlFill, in: .rect(cornerRadius: 12))
        .contentShape(.rect)
        .onTapGesture { focus = .quickAmount(place) }
        .id(HabitAddEditView.Field.quickAmount(place))
        .onChange(of: form.values.quickAmounts[place]) {
            let cleaned = Amount.cleaned(form.values.quickAmounts[place])
            if cleaned != form.values.quickAmounts[place] { form.values.quickAmounts[place] = cleaned }
        }
    }
}

/// A line for each grade or mood on what earns it, all optional. Return goes to the next one.
private struct MeaningFields: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var form: HabitForm
    @FocusState.Binding var focus: HabitAddEditView.Field?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(form.type.options, id: \.self) { value in
                row(value)
                RowDivider()
            }
            Text("Each line shows beside its \(form.type.trackingName.lowercased()) when you choose one.")
                .font(.footnote)
                .foregroundStyle(.smallText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, FormRowMetrics.inset)
                .padding(.vertical, 12)
        }
    }

    private func row(_ value: String) -> some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            // Not by baseline: an empty field's is a line lower.
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            Text(value)
                .font(.body.bold())
                .foregroundStyle(.text)
                .frame(minWidth: 26)
                .accessibilityHidden(true)
            TextField(
                value, text: $form.values[meaningOf: value], prompt: Text("Optional").foregroundStyle(.smallText),
                axis: .vertical
            )
            .foregroundStyle(.text)
            .focused($focus, equals: .meaning(value))
            .submitLabel(value == form.type.options.last ? .done : .next)
            .accessibilityLabel("What \(form.type.name(of: value)) means")
        }
        .formRow(alignment: .leading)
        .onTapGesture { focus = .meaning(value) }
        .id(HabitAddEditView.Field.meaning(value))
        .onChange(of: form.values[meaningOf: value]) { before, typed in
            let (line, isDone) = HabitForm.name(typing: typed, over: before)
            if line != typed { form.values[meaningOf: value] = line }
            if isDone { focus = next(after: value).map { .meaning($0) } }
        }
    }

    private func next(after value: String) -> String? {
        form.type.options.drop { $0 != value }.dropFirst().first
    }
}

/// Why the habit matters, in a line of the owner's, which is optional. A long one wraps, and its row grows.
private struct WhyRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var form: HabitForm
    @FocusState.Binding var focus: HabitAddEditView.Field?

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            // Not by baseline: an empty field's is a line lower.
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
            Text("Why")
                .foregroundStyle(.text)
                .accessibilityHidden(true)
            TextField(
                "Why", text: $form.values.why, prompt: Text("What's it for?").foregroundStyle(.smallText),
                axis: .vertical
            )
            .foregroundStyle(.text)
            .focused($focus, equals: .why)
            .submitLabel(.done)
            .accessibilityLabel("Why")
        }
        .formRow(alignment: .leading)
        .onTapGesture { focus = .why }
        .onChange(of: form.values.why) { before, typed in
            let (line, isDone) = HabitForm.name(typing: typed, over: before)
            if line != typed { form.values.why = line }
            if isDone { focus = nil }
        }
    }
}

#Preview("Add") {
    Color.page
        .sheet(isPresented: .constant(true)) { HabitAddEditView() }
        .modelContainer(.preview)
        .fontDesign(.rounded)
}

#Preview("Edit") {
    Color.page
        .sheet(isPresented: .constant(true)) { HabitAddEditView(habitToEdit: PreviewData.habit) }
        .modelContainer(.preview)
        .fontDesign(.rounded)
}

#Preview("Number") {
    let habit = Habit(name: "Read")
    habit.applicableDayIndexes = Array(0...6)
    habit.checkInTypeRaw = CheckInType.number.rawValue
    habit.amount = 100
    habit.amountRule = AmountRule.weeklyTotal.rawValue
    habit.unit = "pages"
    habit.quickAmounts = [10, 20, 30, 50]
    return Color.page
        .sheet(isPresented: .constant(true)) { HabitAddEditView(habitToEdit: habit) }
        .modelContainer(.preview)
        .fontDesign(.rounded)
}

#Preview("Largest text") {
    Color.page
        .sheet(isPresented: .constant(true)) { HabitAddEditView(habitToEdit: PreviewData.habit) }
        .modelContainer(.preview)
        .fontDesign(.rounded)
        .dynamicTypeSize(.accessibility5)
}
