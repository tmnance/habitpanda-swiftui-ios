import SwiftUI

/// The dates above the columns: pinned on the grid while the rows scroll, and above a habit's recent days on details.
/// Each is the weekday over the day's number, with the month in place of the weekday where one starts. Today's says
/// "Today" on a filled chip. The open day's date has the border its cell has, so it's plain which day is open.
struct HabitGridHeader: View {
    let days: [GridDay]
    let metrics: GridMetrics
    /// The day whose options are open, if it's one of these.
    var openDayOffset: Int?
    /// What the dates are drawn on: the grid, or the card that holds a habit's recent days.
    var base: Color = .grid
    /// Room over the dates, which the columns' fills run through: none on the grid.
    var topRoom: CGFloat = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                VStack(spacing: 0) {
                    Text(day.heading)
                        .font(.caption.weight(day.isToday ? .bold : day.namesMonth ? .semibold : .regular))
                        .foregroundStyle(day.isToday ? .onTodayDate : day.namesMonth ? .text : .smallText)
                    Text(day.number)
                        .font(.body.weight(day.isToday ? .bold : .semibold))
                        .monospacedDigit()
                        .foregroundStyle(day.isToday ? .onTodayDate : .text)
                }
                .padding(.vertical, 3)
                .frame(width: metrics.cellWidth - 4)
                .background(day.isToday ? .todayDate : .clear, in: .rect(cornerRadius: 9))
                .padding(.vertical, 2)
                .padding(.top, topRoom)
                .frame(width: metrics.cellWidth)
                .frame(minHeight: Constants.minTappableDimension, maxHeight: .infinity)
                // Today's column takes its fill below the chip. Named as a rectangle, since a plain color takes the
                // rounded shape of the card it's on.
                .background(day.isToday ? .clear : day.fill.color, in: .rect)
                .border(day.offset == openDayOffset ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), width: 2)
                // The whole date, since the column shows only part of it.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.title)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(base)
        .overlay(alignment: .bottom) { GridRowDivider() }
    }
}
