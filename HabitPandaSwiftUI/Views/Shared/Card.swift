import SwiftUI

extension View {
    /// On a card, which is as wide and as high as this is, with nothing in it past its corners, such as a pressed row's
    /// fill.
    func onCard() -> some View {
        background(.card, in: .rect(cornerRadius: Theme.cardCorner))
            .clipShape(.rect(cornerRadius: Theme.cardCorner))
    }
}

/// The hairline between a card's rows, from the rows' leading edge.
struct RowDivider: View {
    var body: some View {
        Rectangle()
            .fill(.hairline)
            .frame(height: 1)
            .padding(.leading, 16)
    }
}
