import SwiftUI

/// Chooses times of day, in a form's card: a chip for each. None chosen means all day.
struct TimeWindowPicker: View {
    /// The times of day, in their order.
    let timeWindows: [TimeWindow]
    @Binding var selection: Set<TimeWindow>

    var body: some View {
        ChipFlow {
            ForEach(timeWindows) { timeWindow in
                Toggle(
                    "\(timeWindow.displayEmoji) \(timeWindow.displayName)", isOn: $selection[contains: timeWindow]
                )
                .toggleStyle(.chip)
                .accessibilityLabel(timeWindow.displayName)
            }
        }
        .padding(.horizontal, FormRowMetrics.inset)
        .padding(.vertical, 12)
    }
}
