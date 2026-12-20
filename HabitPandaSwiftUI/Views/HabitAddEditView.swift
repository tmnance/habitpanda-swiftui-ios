//
//  HabitAddEditView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import SwiftData
import SwiftUI

/// Adds or edits a habit, in a sheet: one row for each field, which says what's chosen now, so the whole habit is on
/// one screen. Tracking, What Counts, and Cooldown open a menu, and the rest open in place. `HabitForm` holds what's
/// typed and the rules.
struct HabitAddEditView: View {
    fileprivate enum Field: Hashable {
        case name, target
        /// The line on what a value means.
        case meaning(String)
    }

    @Environment(\.modelContext) private var modelContext

    @State private var form: HabitForm
    @State private var timeWindows: [TimeWindow] = []
    @State private var isMeaningsOpen = false
    @State private var isDaysOpen = false
    @State private var isTimeOfDayOpen = false
    @State private var toast: FancyToast?
    @FocusState private var focus: Field?

    init(habitToEdit: Habit? = nil) {
        _form = State(initialValue: HabitForm(habit: habitToEdit))
    }

    var body: some View {
        FormSheet(
            title: form.title, missing: form.missing, isChanged: form.isChanged, typingIn: focus, toast: $toast,
            save: save
        ) {
            FormHeading("Name")
            nameCard
            if form.needsName, !form.isNew {
                FormNote("A habit needs a name.")
            }
            FormHeading("Target")
                .padding(.top, 22)
            FormCard { TargetRow(form: $form, focus: $focus) }
            ForEach(form.targetNotes, id: \.self) { FormNote($0) }
            FormCard {
                FormMenuRow(title: "Tracking", choices: HabitForm.types, selection: $form.type, name: \.trackingName)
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
            .padding(.top, 22)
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
            .padding(.top, 22)
            if form.needsDay {
                FormNote("Choose at least one day.")
            }
        }
        .onAppear(perform: loadTimeWindows)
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

    /// A long name wraps, and its row grows.
    private var nameCard: some View {
        FormCard {
            ZStack(alignment: .topLeading) {
                let example = "Such as Make the bed"
                // Not the field's own prompt, which stays on one line and is cut at the largest text sizes.
                if form.values.name.isEmpty {
                    Text(example)
                        .foregroundStyle(.smallText)
                        .accessibilityHidden(true)
                }
                TextField("Name", text: $form.values.name, prompt: Text(verbatim: ""), axis: .vertical)
                    .foregroundStyle(.text)
                    .focused($focus, equals: .name)
                    .submitLabel(.done)
                    .accessibilityLabel("Name")
                    .accessibilityHint(example)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(minHeight: Constants.minTappableDimension + 8)
            .contentShape(.rect)
            .onTapGesture { focus = .name }
            .onChange(of: form.values.name) { before, typed in
                let (name, isDone) = HabitForm.name(typing: typed, over: before)
                if name != typed { form.values.name = name }
                if isDone { focus = nil }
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
        try form.save(context: modelContext)
        ReminderNotificationService.refreshNotificationsForAllReminders()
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
        .padding(.horizontal, 16)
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
                .padding(.horizontal, 16)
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
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: Constants.minTappableDimension + 8, alignment: .leading)
        .contentShape(.rect)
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

#Preview("Largest text") {
    Color.page
        .sheet(isPresented: .constant(true)) { HabitAddEditView(habitToEdit: PreviewData.habit) }
        .modelContainer(.preview)
        .fontDesign(.rounded)
        .dynamicTypeSize(.accessibility5)
}
