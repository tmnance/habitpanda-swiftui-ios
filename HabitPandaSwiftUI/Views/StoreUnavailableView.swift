import SwiftUI

/// Shown in place of the app when its store didn't open. Nothing was read or written, so trying again is safe.
struct StoreUnavailableView: View {
    let tryAgain: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("HabitPanda can't open its data", systemImage: "exclamationmark.triangle")
        } description: {
            Text("Nothing was changed. Try again; if it keeps happening, check that the iPhone has free storage.")
        } actions: {
            Button("Try Again", action: tryAgain)
                .buttonStyle(.borderedProminent)
        }
    }
}

#Preview {
    StoreUnavailableView {}
}
