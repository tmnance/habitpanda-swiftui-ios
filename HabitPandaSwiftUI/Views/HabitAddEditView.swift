//
//  HabitAddEditView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 10/7/22.
//

import SwiftData
import SwiftUI

struct HabitAddEditView: View {
    private enum Field: Hashable {
        case name, frequencyOverflow
    }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name: String = ""
    @State private var frequencyPerWeek = Constants.Habit.defaultFrequencyPerWeek
    @State private var isSliderOverflowActive = false
    @State private var frequencySliderValue = Float(Constants.Habit.defaultFrequencyPerWeek)
    @State private var frequencyOverflow = ""
    @State private var selectedCheckInType: CheckInType = .defaultValue
    @State private var selectedApplicableDaysOfWeek: Set<DayOfWeek.Day> = DayOfWeek.WeekSubset.all.days
    @State private var selectedTimeWindows: Set<TimeWindow> = []
    @State private var isCheckInCooldownActive = false
    @State private var checkInCooldownDays: Int = 1
    @FocusState private var focusedField: Field?
    @State private var interactionMode: Constants.ViewInteractionMode = .add
    @State private var toast: FancyToast? = nil

    let frequencySliderOverflowThreshold = 8
    var habitToEdit: Habit? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Habit Activity / Behavior").font(.title2)
                        Text("(e.g. \"Go to the gym\", \"Make the bed\")").font(.footnote)
                        TextField("", text: $name)
                            .focused($focusedField, equals: .name)
                            .onTapGesture {}  // override parent view onTapGesture's keyboard dismissal
                            .submitLabel(.done)
                    }
                    .onTapGesture {
                        hideKeyboard()
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Habit Target Frequency 🎯").font(.title2)
                        Text("(how often do you aim to perform this activity / behavior)").font(.footnote)
                        Text(getFrequencyPerWeekDisplayText())
                            .frame(maxWidth: .infinity, alignment: .center)
                        // TODO: refactor slider to shared component?
                        HStack(spacing: 0) {
                            Slider(
                                value: $frequencySliderValue,
                                in: 1...Float(frequencySliderMaximum),
                                step: 1
                            ) { isEditing in
                                hideKeyboard()
                                if !isEditing {  // done editing
                                    isSliderOverflowActive =
                                        Int(frequencySliderValue) == frequencySliderOverflowThreshold
                                    if isSliderOverflowActive {
                                        focusedField = .frequencyOverflow
                                    }
                                }
                            }
                            .padding(.horizontal)
                            .onChange(of: frequencySliderValue) {
                                frequencyOverflow = ""
                                frequencyPerWeek = Int(frequencySliderValue)
                            }
                            if isSliderOverflowActive {
                                TextField("", text: $frequencyOverflow)
                                    .focused($focusedField, equals: .frequencyOverflow)
                                    .frame(width: 45)
                                    .keyboardType(.numberPad)
                                    .onChange(of: frequencyOverflow) { oldValue, newValue in
                                        var cleanNewValue = newValue.filter { Set("0123456789").contains($0) }
                                        if cleanNewValue.count > 2 {  // trim/ignore excess characters
                                            cleanNewValue =
                                                oldValue.count == 2 ? oldValue : String(cleanNewValue.prefix(2))
                                        }
                                        // Remove a leading zero.
                                        if cleanNewValue.count == 2 && cleanNewValue.prefix(1) == "0" {
                                            cleanNewValue = String(cleanNewValue.suffix(1))
                                        }
                                        if cleanNewValue != newValue {  // replace with the clean value
                                            self.frequencyOverflow = cleanNewValue
                                        }
                                        // change frequencyPerWeek state if the overflow field is relevant
                                        // (it becomes irrelevant if the slider is being changed)
                                        if Int(frequencySliderValue) == frequencySliderOverflowThreshold {
                                            let cleanNewValueInt = Int(cleanNewValue) ?? 0
                                            frequencyPerWeek =
                                                (cleanNewValueInt > 0
                                                    ? cleanNewValueInt : frequencySliderOverflowThreshold)
                                        }
                                    }
                                    .onTapGesture {}  // override parent view onTapGesture's keyboard dismissal
                            }
                        }
                        .frame(height: Constants.comfortableTappableDimension, alignment: .center)
                    }
                    .onTapGesture {
                        hideKeyboard()
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Group {
                            Text("Tracking Type").font(.title2)
                            Text("(how do you want to track this habit?)").font(.footnote)
                            Picker("Tracking Type", selection: $selectedCheckInType) {
                                ForEach(
                                    [
                                        CheckInType.success,
                                        CheckInType.successOrFailure,
                                        CheckInType.letterGrade,
                                        CheckInType.sentimentEmoji,
                                    ], id: \.self
                                ) { type in
                                    Text(type.label).tag(type)
                                }
                            }
                            .onChange(of: selectedCheckInType) {
                                limitTargetToType()
                            }
                        }
                        .onTapGesture {
                            hideKeyboard()
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Group {
                            Text("Days Active").font(.title2)
                            Text("(days this habit is relevant)").font(.footnote)
                        }
                        .onTapGesture {
                            hideKeyboard()
                        }
                        DaysOfWeekPicker(selectedDays: $selectedApplicableDaysOfWeek)
                            .onChange(of: selectedApplicableDaysOfWeek) {
                                hideKeyboard()
                            }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Group {
                            Text("Applicable Time Windows").font(.title2)
                            Text("(limit this habit to certain times of day)").font(.footnote)
                        }
                        .onTapGesture {
                            hideKeyboard()
                        }
                        TimeWindowPicker(showAllButton: true, selectedTimeWindows: $selectedTimeWindows)
                            .onChange(of: selectedTimeWindows) {
                                hideKeyboard()
                            }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Group {
                            HStack {
                                Text("Check In Cooldown").font(.title2)
                                Toggle("Check In Cooldown Active", isOn: $isCheckInCooldownActive)
                                    .labelsHidden()
                            }
                            Text("(how many days off after a successful check in)").font(.footnote)
                        }
                        .onTapGesture {
                            hideKeyboard()
                        }
                        if isCheckInCooldownActive {
                            VStack(spacing: 8) {
                                Text(getCheckInCooldownDaysDisplayText())
                                Stepper("Cooldown day(s)", value: $checkInCooldownDays, in: 1...6, step: 1)
                                    .labelsHidden()
                                    .onChange(of: checkInCooldownDays) {
                                        hideKeyboard()
                                    }
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }

                    Spacer()
                        .onTapGesture {
                            hideKeyboard()
                        }
                }
                .padding(.horizontal, 20)
                .textFieldStyle(.roundedBorder)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark", role: .cancel) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark", role: .confirm) {
                        do {
                            try save()
                            dismiss()
                        } catch {
                            toast = FancyToast.errorMessage(error.localizedDescription)
                        }
                    }
                    .disabled(!isValidInput())
                }
            }
            .navigationTitle("\(interactionMode == .add ? "Add" : "Edit") Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toastView(toast: $toast)
        }
        .onAppear {
            interactionMode = habitToEdit == nil ? .add : .edit
            switch interactionMode {
            case .add:
                break
            case .edit:
                guard let habitToEdit else { return }
                name = habitToEdit.name
                frequencyPerWeek = Int(habitToEdit.frequencyPerWeek)
                selectedCheckInType = habitToEdit.checkInType
                if frequencyPerWeek >= frequencySliderOverflowThreshold {
                    frequencySliderValue = Float(frequencySliderOverflowThreshold)
                    isSliderOverflowActive = true
                    frequencyOverflow = String(frequencyPerWeek)
                } else {
                    frequencySliderValue = Float(frequencyPerWeek)
                }
            }

            selectedApplicableDaysOfWeek = {
                if let applicableDayIndexes = habitToEdit?.applicableDayIndexes {
                    return Set(applicableDayIndexes.compactMap { DayOfWeek.Day(rawValue: $0) })
                } else {
                    return DayOfWeek.WeekSubset.all.days
                }
            }()

            selectedTimeWindows = {
                guard let habitToEdit else { return [] }
                return Set(habitToEdit.timeWindows ?? [])
            }()

            isCheckInCooldownActive = (habitToEdit?.checkInCooldownDays ?? 0) > 0
            checkInCooldownDays = max(Int(habitToEdit?.checkInCooldownDays ?? 0), 1)
            // A target set above 7 before that was the limit for the type.
            limitTargetToType()
        }
        .task {
            // auto focus on name field when adding new; the field may not take focus on the first try
            guard habitToEdit == nil else { return }
            while focusedField != .name {
                focusedField = .name
                try? await Task.sleep(for: .milliseconds(50))
                if Task.isCancelled { return }
            }
        }
    }

    func hideKeyboard() {
        focusedField = nil
    }

    /// The slider's last step is "8+", which opens a field for more, unless the type holds one answer a day: then
    /// its last step is 7.
    var frequencySliderMaximum: Int {
        selectedCheckInType.holdsOneAnswerADay
            ? CheckInType.oneAnswerADayTargetLimit : frequencySliderOverflowThreshold
    }

    /// Brings the target down to what the type allows, closing the field for more.
    func limitTargetToType() {
        let allowed = selectedCheckInType.allowedTarget(frequencyPerWeek)
        guard allowed != frequencyPerWeek || Int(frequencySliderValue) > frequencySliderMaximum else { return }
        isSliderOverflowActive = false
        frequencyOverflow = ""
        frequencyPerWeek = allowed
        frequencySliderValue = Float(allowed)
    }

    func isValidInput() -> Bool {
        return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (!isSliderOverflowActive || Int(frequencyOverflow) ?? 0 > 0) && selectedApplicableDaysOfWeek.count > 0
    }

    func getFrequencyPerWeekDisplayText() -> String {
        let frequencyOverflowInt = Int(frequencyOverflow) ?? 0
        let displayValue = frequencyOverflowInt > 0 ? frequencyOverflowInt : frequencyPerWeek
        let isPlural = displayValue != 1
        let isShowingOverflowPlaceholder =
            (frequencyOverflowInt == 0 && frequencyPerWeek == frequencySliderOverflowThreshold)
        return "\(displayValue)\(isShowingOverflowPlaceholder ? "+" : "") time\(isPlural ? "s" : "") / week"
    }

    func getCheckInCooldownDaysDisplayText() -> String {
        let isPlural = checkInCooldownDays != 1
        return "\(checkInCooldownDays) day\(isPlural ? "s" : "")"
    }

    func save() throws {
        let isNew = interactionMode == .add
        guard let habitToSave = isNew ? Habit(name: name) : habitToEdit else { return }

        if isNew {
            // Last in the order: counted before it's inserted.
            habitToSave.order = Int32(try Habit.getCount(context: modelContext))
            modelContext.insert(habitToSave)
        }

        habitToSave.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        habitToSave.frequencyPerWeek = Int32(selectedCheckInType.allowedTarget(frequencyPerWeek))
        habitToSave.checkInTypeRaw = selectedCheckInType.rawValue
        habitToSave.applicableDayIndexes =
            selectedApplicableDaysOfWeek
            .map { $0.rawValue }
            .sorted()
        habitToSave.checkInCooldownDays = Int32(isCheckInCooldownActive ? checkInCooldownDays : 0)

        habitToSave.timeWindows = Array(selectedTimeWindows)

        try modelContext.saveAction()
        ReminderNotificationService.refreshNotificationsForAllReminders()
    }
}

#Preview {
    HabitAddEditView()
        .modelContainer(.preview)
}
