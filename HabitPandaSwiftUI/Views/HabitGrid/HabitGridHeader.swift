import SwiftUI

/// The dates above the columns: pinned on the grid while the rows scroll, and above a habit's recent days on details.
/// Each is the weekday over the day's number, with the month in place of the weekday where one starts. Today's says
/// "Today" on a filled chip. The open day's date has the border its cell has, so it's plain which day is open. Today's
/// is inside its chip, in the color of the text on it, since the chip and the border are nearly one green.
struct HabitGridHeader: View {
    let days: [GridDay]
    let metrics: GridMetrics
    /// The day whose options are open, if it's one of these.
    var openDayOffset: Int?
    /// What the dates are drawn on: the grid, or the card that holds a habit's recent days.
    var base: Color = .grid
    /// Room over the dates, which the columns' fills run through: none on the grid.
    var topRoom: CGFloat = 0

    private static let chip = RoundedRectangle(cornerRadius: 9)

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                let isOpen = day.offset == openDayOffset
                VStack(spacing: 0) {
                    Text(day.heading)
                        .font(
                            day.isToday ? .caption.bold() : .footnote.weight(day.namesMonth ? .semibold : .regular)
                        )
                        .foregroundStyle(day.isToday ? .onTodayDate : day.namesMonth ? .text : .smallText)
                    Text(day.number)
                        .font(.body.weight(day.isToday ? .bold : .semibold))
                        .monospacedDigit()
                        .foregroundStyle(day.isToday ? .onTodayDate : .text)
                }
                // "Today" and a month's name keep to their column.
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.vertical, 2)
                .frame(width: metrics.cellWidth - 4)
                .frame(minHeight: Constants.minTappableDimension - 4)
                .background(day.isToday ? .todayDate : .clear, in: Self.chip)
                .overlay {
                    if day.isToday, isOpen {
                        Self.chip.inset(by: 2).stroke(.onTodayDate, lineWidth: 1.5)
                    }
                }
                .padding(.vertical, 2)
                .padding(.top, topRoom)
                .frame(width: metrics.cellWidth)
                .frame(maxHeight: .infinity)
                // Named as a rectangle, since a plain color takes the rounded shape of the card it's on.
                .background(day.fill.color, in: .rect)
                .border(isOpen && !day.isToday ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), width: 2)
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
