import SwiftUI

/// The dates above the columns: pinned on the grid while the rows scroll, and above a habit's recent days on details.
/// Today's says "Today" on a filled chip.
struct HabitGridHeader: View {
    let days: [GridDay]
    let metrics: GridMetrics
    /// What the dates are drawn on: the grid, or the card that holds a habit's recent days.
    var base: Color = .grid

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                Group {
                    if day.isToday {
                        Text(day.header)
                            .bold()
                            .foregroundStyle(.onTodayDate)
                            .padding(.vertical, 3)
                            .frame(width: metrics.cellWidth - 4)
                            .background(.todayDate, in: .rect(cornerRadius: 9))
                    } else {
                        Text(day.header)
                            .foregroundStyle(.smallText)
                    }
                }
                .font(.caption)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .frame(width: metrics.cellWidth)
                .frame(minHeight: Constants.minTappableDimension, maxHeight: .infinity)
                // Today's column takes its fill below the chip.
                .background(day.isToday ? .clear : day.background)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(base)
        .overlay(alignment: .bottom) { GridRowDivider() }
    }
}
