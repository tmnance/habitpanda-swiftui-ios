//
//  HabitListCheckInGridView.swift
//  HabitPandaSwiftUI
//
//  Created by Tim Nance on 11/2/22.
//

import CoreData
import SwiftUI

struct HabitListCheckInGridView: View {
    private static let headerDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = .current
        df.dateFormat = "EEE'\n'M'/'d"
        return df
    }()

    typealias DateOffset = Int
    typealias HabitDayReport = [CheckInType: [String?]]
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.colorScheme) private var colorScheme

    @State private var toast: FancyToast? = nil
    @State private var habitDailyReportMap: [UUID: [DateOffset: HabitDayReport]] = [:]
    @State private var habitFirstCheckInOffsetMap: [UUID: Int] = [:]
    @State private var isFirstLoad = true

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Habit.order, ascending: true)],
        animation: .none)
    private var habits: FetchedResults<Habit>

    let startDate: Date
    let endDate: Date
    let dateCount: Int
    let dateListSaturdayOffset: Int
    let startDayOffset: Int  // startDate's offset from Sunday
    let checkInDateOptions: [Date]

    init(startDate: Date, endDate: Date) {
        self.startDate = startDate
        self.endDate = endDate
        self.dateCount = DateHelper.getDaysBetween(startDate: startDate, endDate: endDate) + 1
        let startWeekday = Calendar.current.component(.weekday, from: startDate)
        self.dateListSaturdayOffset = startWeekday % 7
        self.startDayOffset = DayOfWeek.convertWeekdayToOffset(startWeekday)
        let today = Date.today
        self.checkInDateOptions = Array(0...1).compactMap {
            Calendar.current.date(byAdding: .day, value: (-1 * $0), to: today)
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if habits.isEmpty {
                VStack {
                    Text("🥺")
                    Text("No habits found").font(.title2)
                    Text("Tap the + button above to create your first habit!").font(.footnote)
                    Spacer()
                }
            } else {
                GeometryReader { geometry in
                    ScrollViewReader { proxy in
                        ScrollView([.horizontal, .vertical]) {
                            LazyVStack(
                                alignment: .leading,
                                spacing: 0,
                                pinnedViews: [.sectionHeaders]
                            ) {
                                Section {
                                    ForEach(habits, id: \.self) { habit in
                                        habitRow(
                                            habit: habit,
                                            scrollWindowWidth: geometry.size.width
                                        )
                                    }
                                } header: {
                                    checkInHeaderRow()
                                }
                            }
                            .frame(minHeight: geometry.size.height, alignment: .top)
                            .id("checkInGrid")
                        }
                        .coordinateSpace(.named("ScrollViewSpace"))
                        .onAppear {
                            // grid should initially appear scrolled all the way to the right to show the current date
                            if isFirstLoad {
                                isFirstLoad = false
                                // call now to prevent flicker
                                proxy.scrollTo("checkInGrid", anchor: .topTrailing)
                                // call again on the next main-actor turn to prevent issue with GeometryReader not updating properly
                                Task {
                                    proxy.scrollTo("checkInGrid", anchor: .topTrailing)
                                }
                            }
                        }
                    }
                }
                .navigationDestination(for: Habit.self) { habit in
                    HabitDetailsView(habit: habit)
                }
                .onAppear {
                    buildHabitCheckInMaps()
                }

                // mask out any content showing above the frozen header when scrolling
                Rectangle()
                    .foregroundStyle(.background)
                    .frame(height: 200)
                    .frame(maxWidth: .infinity)
                    .offset(x: 0, y: -200)
            }
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
        .toastView(toast: $toast)
    }
}

// MARK: - Grid Shared
extension HabitListCheckInGridView {
    @ViewBuilder func rowDivider() -> some View {
        Divider()
            .frame(maxWidth: .infinity, maxHeight: 1)
            .background(Constants.Colors.listBorder)
    }

    func addCheckInToHabitDayReport(
        type: CheckInType,
        value: String? = nil,
        habitDayReport: inout HabitDayReport  // pass by reference
    ) {
        habitDayReport[type, default: []].append(value)
    }

    func buildHabitCheckInMaps() {
        habitDailyReportMap = [:]
        habitFirstCheckInOffsetMap = [:]
        var habitLastCheckInOffsetMap: [UUID: Int] = [:]

        let validUUIDs = habits.compactMap { $0.uuid }
        guard !validUUIDs.isEmpty else { return }

        let checkIns = CheckIn.getAll(
            sortedBy: [("checkInDate", .desc)],
            forHabitUUIDs: validUUIDs,
            fromStartDate: startDate,
            context: viewContext
        )

        for checkIn in checkIns {
            guard let habitUUID = checkIn.habit?.uuid, let checkInDate = checkIn.checkInDate?.stripTime() else {
                continue
            }
            let checkInDateOffset = Calendar.current.dateComponents([.day], from: startDate, to: checkInDate).day ?? 0
            // works because we are looping in descending checkInDate order
            if checkIn.type != .dayOff && habitLastCheckInOffsetMap[habitUUID] == nil {
                habitLastCheckInOffsetMap[habitUUID] = checkInDateOffset
            }
            addCheckInToHabitDayReport(
                type: checkIn.type,
                value: checkIn.value,
                habitDayReport: &habitDailyReportMap[habitUUID, default: [:]][checkInDateOffset, default: [:]]
            )
        }

        habitFirstCheckInOffsetMap = CheckIn.getHabitFirstCheckInMap(context: viewContext).mapValues {
            firstCheckInDate in
            Calendar.current.dateComponents(
                [.day],
                from: startDate,
                to: firstCheckInDate
            ).day ?? 0
        }

        for habit in habits {
            if let habitUUID = habit.uuid, let firstCheckInOffset = getHabitFirstCheckIn(habit: habit) {
                // add inactive days (after first check in) to daily report
                if habit.hasInactiveDaysOfWeek {
                    for dateOffset in ((firstCheckInOffset + 1)..<dateCount) {
                        let dayOffset = DayOfWeek.offset(addingDays: dateOffset, to: startDayOffset)
                        if !habit.isActiveOnDay(dayOffset) {
                            addCheckInToHabitDayReport(
                                type: .dayOff,
                                habitDayReport: &habitDailyReportMap[habitUUID, default: [:]][dateOffset, default: [:]]
                            )
                        }
                    }
                }
                // add cooldown days after most recent check in to daily report
                if habit.checkInCooldownDays > 0, let lastCheckInOffset = habitLastCheckInOffsetMap[habitUUID] {
                    let firstCooldownOffset = lastCheckInOffset + 1
                    let lastCooldownOffset = min(lastCheckInOffset + 1 + Int(habit.checkInCooldownDays), dateCount)
                    for dateOffset in (firstCooldownOffset..<lastCooldownOffset) {
                        addCheckInToHabitDayReport(
                            type: .dayOff,
                            habitDayReport: &habitDailyReportMap[habitUUID, default: [:]][dateOffset, default: [:]]
                        )
                    }
                }
            }
        }
    }

    func getHabitFirstCheckIn(habit: Habit) -> Int? {
        guard let habitUUID = habit.uuid else { return nil }
        return habitFirstCheckInOffsetMap[habitUUID]
    }

    func getHabitDayReport(habit: Habit, dateOffset: DateOffset) -> HabitDayReport {
        guard let habitUUID = habit.uuid else { return [:] }
        return habitDailyReportMap[habitUUID]?[dateOffset] ?? [:]
    }

    func getIsBeforeHabitFirstCheckIn(habit: Habit, dateOffset: DateOffset) -> Bool {
        guard let firstCheckInOffset = getHabitFirstCheckIn(habit: habit) else { return true }
        return dateOffset < firstCheckInOffset
    }

    func anyCheckInsToday(habit: Habit) -> Bool {
        return getHabitDayReport(habit: habit, dateOffset: dateCount - 1).count > 0
    }

    func getCellBgColor(forIndex index: Int) -> Color {
        let saturdayOffset = (index + dateListSaturdayOffset) % 7
        let isWeekend = saturdayOffset <= 1

        if isWeekend {
            return Constants.Colors.listWeekendBg
        }

        return saturdayOffset % 2 == 1 ? Constants.Colors.listWeekdayBg1 : Constants.Colors.listWeekdayBg2
    }
}

// MARK: - Grid Header
extension HabitListCheckInGridView {
    @ViewBuilder func checkInHeaderRow() -> some View {
        HStack(spacing: 0) {
            ForEach(0..<dateCount, id: \.self) { dateOffset in
                if let date = Calendar.current.date(byAdding: .day, value: dateOffset, to: startDate) {
                    checkInHeaderCell(
                        date: date,
                        dateOffset: dateOffset
                    )
                }
            }
            .overlay(alignment: .bottom) { rowDivider() }
        }
    }

    @ViewBuilder func checkInHeaderCell(date: Date, dateOffset: DateOffset) -> some View {
        Text(getHeaderDisplayDate(date))
            .font(.system(size: 15))
            .multilineTextAlignment(.center)
            .frame(width: 50, height: 50)
            .background(getCellBgColor(forIndex: dateOffset))
    }

    private func getHeaderDisplayDate(_ date: Date) -> String {
        return Self.headerDateFormatter.string(from: date)
    }
}

// MARK: - Grid Content
extension HabitListCheckInGridView {
    @ViewBuilder func habitRow(habit: Habit, scrollWindowWidth: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<dateCount, id: \.self) { dateOffset in
                habitDayContentCell(
                    habitDayReport: getHabitDayReport(habit: habit, dateOffset: dateOffset),
                    isBeforeHabitFirstCheckIn: getIsBeforeHabitFirstCheckIn(habit: habit, dateOffset: dateOffset),
                    dateOffset: dateOffset
                )
            }
        }
        .overlay(alignment: .bottom) { rowDivider() }
        .overlay(alignment: .topTrailing) {
            GeometryReader { geometryInner in
                VStack {
                    habitRowTitle(habit: habit)
                        .frame(width: scrollWindowWidth)
                        .offset(
                            x: getTitleRowOffset(
                                scrollGeo: geometryInner.frame(in: .named("ScrollViewSpace")),
                                scrollWindowWidth: scrollWindowWidth
                            ))
                }
            }
        }
    }

    @ViewBuilder func habitRowTitle(habit: Habit) -> some View {
        HStack(spacing: 0) {
            NavigationLink(value: habit) {
                HStack(spacing: 0) {
                    TimeWindowShortDisplayView(timeWindows: habit.timeWindows as? Set<TimeWindow>)
                        .padding(.horizontal, 4)
                        .frame(width: 50)

                    Text(habit.name ?? "")
                        .font(.system(size: 15))
                        .lineLimit(2)
                        .frame(height: Constants.minTappableDimension)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .multilineTextAlignment(.leading)
                }
            }
            .contextMenu {
                CheckInMenuContent(
                    habit: habit,
                    checkInDateOptions: checkInDateOptions,
                    showSnooze: !anyCheckInsToday(habit: habit),
                    afterSuccess: { buildHabitCheckInMaps() },
                    onSuccessToast: { message in
                        toast = FancyToast(type: .success, message: message, duration: 2, tapToDismiss: true)
                    },
                    onErrorToast: { message in
                        toast = FancyToast.errorMessage(message)
                    }
                )
            }
            Text("🎯\n\(habit.frequencyPerWeek)x/wk")
                .font(.system(size: 13, weight: .thin))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 10)
        }
        .background(Constants.Colors.listRowOverlayBg)
    }

    @ViewBuilder func habitDayContentCell(
        habitDayReport: HabitDayReport,
        isBeforeHabitFirstCheckIn: Bool,
        dateOffset: DateOffset
    ) -> some View {
        ZStack {
            if let checkInSuccesses = habitDayReport[.success], checkInSuccesses.count > 0 {
                habitDayContentCellSuccess(checkInSuccesses.count)
            } else if let checkInSuccessOrFailures = habitDayReport[.successOrFailure],
                checkInSuccessOrFailures.count > 0
            {
                let checkInSuccesses = checkInSuccessOrFailures.filter { $0 == "✅" }
                let checkInFailures = checkInSuccessOrFailures.filter { $0 == "❌" }
                if checkInSuccesses.count > 0 {
                    habitDayContentCellSuccess(checkInSuccesses.count)
                } else {
                    habitDayContentCellFailure(checkInFailures.count)
                }
            } else if let checkInSentimentEmoji =
                (habitDayReport[.sentimentEmoji]?.last ?? habitDayReport[.letterGrade]?.last)
            {
                Text("\(checkInSentimentEmoji ?? "")")
                    .frame(width: 50, height: 44)
                    .scaledToFill()
                    .minimumScaleFactor(0.5)
            } else if habitDayReport[.dayOff] != nil {
                Text("💤")
                    .brightness(colorScheme == .dark ? 0.4 : 0.0)
                    .frame(width: 50, height: 44)
                    .scaledToFill()
                    .minimumScaleFactor(0.5)
                    .opacity(0.5)
            } else {
                Text("")
                    .background(alignment: .bottom) {
                        Image("disabled-diag-stripe")
                            .resizable(resizingMode: .tile)
                            .frame(width: 50, height: 44)
                            .opacity(isBeforeHabitFirstCheckIn ? 0.05 : 0)
                    }
            }
        }
        .frame(width: 50, height: 88, alignment: .bottom)
        .background(getCellBgColor(forIndex: dateOffset))
    }

    @ViewBuilder func habitDayContentCellSuccess(_ count: Int) -> some View {
        Image("checkmark-icon")
            .resizable()
            .scaledToFit()
            .frame(width: 25, height: 33.5)
            .padding(.bottom, 5)
        Text(count > 1 ? "\(count)" : "")
            .foregroundStyle(Constants.Colors.listCheckmark)
            .font(.system(size: 10))
            .frame(width: 25, height: 33.5, alignment: .bottomTrailing)
            .padding(.bottom, 5)
    }

    @ViewBuilder func habitDayContentCellFailure(_ count: Int) -> some View {
        Text("❌")
            .frame(width: 50, height: 44)
            .scaledToFill()
            .minimumScaleFactor(0.5)
            .padding(.top, 3)
            .padding(.bottom, 2)
        Text(count > 1 ? "\(count)" : "")
            .foregroundStyle(Constants.Colors.listCheckmark)
            .font(.system(size: 10))
            .frame(width: 35, height: 44, alignment: .bottomTrailing)
            .padding(.bottom, 2)
    }

    func getTitleRowOffset(scrollGeo: CGRect, scrollWindowWidth: CGFloat) -> CGFloat {
        if scrollGeo.minX > 0 {  // fix leading overflow scrolling
            return 0
        }
        if scrollGeo.maxX < scrollWindowWidth {  // fix trailing overflow scrolling
            return scrollGeo.width - scrollWindowWidth
        }
        return -1 * scrollGeo.minX
    }
}

// MARK: - Previews
#Preview {
    let currentDate = Date.today
    let startDate =
        Calendar.current.date(
            byAdding: .day,
            value: -1 * (HabitListView.daysToDisplay - 1),
            to: currentDate
        ) ?? currentDate
    let endDate = currentDate
    NavigationStack {
        HabitListCheckInGridView(startDate: startDate, endDate: endDate)
    }
    .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
}
