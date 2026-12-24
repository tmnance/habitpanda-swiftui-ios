import SwiftUI

/// Shown in place of the app when its store didn't open. Nothing was read or written, so trying again is safe.
struct StoreUnavailableView: View {
    let tryAgain: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label {
                Text("HabitPanda Can't Open Its Data")
                    .titleStyle(.message)
                    .foregroundStyle(.text)
            } icon: {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.smallText)
            }
        } description: {
            Text("Nothing was changed. Try again; if it keeps happening, check that the iPhone has free storage.")
                .foregroundStyle(.smallText)
        } actions: {
            Button("Try Again", action: tryAgain)
                .buttonStyle(.main)
                // The system makes its actions small.
                .controlSize(.regular)
        }
        .background(.page)
    }
}

#Preview {
    StoreUnavailableView {}
        .fontDesign(.rounded)
}
