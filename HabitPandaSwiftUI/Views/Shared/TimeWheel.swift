import SwiftUI
import UIKit

/// The iPhone's time wheel, in steps of 5 minutes. SwiftUI's has no step, and setting one for every wheel in the app
/// would change the others.
struct TimeWheel: UIViewRepresentable {
    @Binding var time: TimeOfDay

    private static let height: CGFloat = 180

    func makeCoordinator() -> Coordinator {
        Coordinator(time: $time)
    }

    func makeUIView(context: Context) -> UIDatePicker {
        let picker = UIDatePicker()
        picker.datePickerMode = .time
        picker.preferredDatePickerStyle = .wheels
        picker.minuteInterval = Constants.TimePicker.minuteInterval
        picker.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        picker.addTarget(context.coordinator, action: #selector(Coordinator.turned(_:)), for: .valueChanged)
        picker.date = time.onTheWheel
        return picker
    }

    func updateUIView(_ picker: UIDatePicker, context: Context) {
        context.coordinator.time = $time
        // A time between steps, from before they were 5 minutes, shows as the step under it and stays as it is until
        // the wheel turns.
        let step = Constants.TimePicker.minuteInterval
        let shown = TimeOfDay(hour: time.hour, minute: time.minute / step * step)
        if TimeOfDay(onTheWheel: picker.date) != shown {
            picker.setDate(shown.onTheWheel, animated: false)
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIDatePicker, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? uiView.intrinsicContentSize.width, height: Self.height)
    }

    final class Coordinator: NSObject {
        var time: Binding<TimeOfDay>

        init(time: Binding<TimeOfDay>) {
            self.time = time
        }

        @objc func turned(_ picker: UIDatePicker) {
            time.wrappedValue = TimeOfDay(onTheWheel: picker.date)
        }
    }
}

extension TimeOfDay {
    /// The time on a day of its own, not today, when the clocks might change and skip it.
    fileprivate var onTheWheel: Date {
        Calendar.current.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: hour, minute: minute)) ?? .now
    }

    fileprivate init(onTheWheel date: Date) {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        self.init(hour: components.hour ?? 0, minute: components.minute ?? 0)
    }
}
