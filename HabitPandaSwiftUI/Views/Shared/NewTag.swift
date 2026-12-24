import SwiftUI

/// "New", after the name of a habit never checked in, on the grid and on Current Focus: small text on a control's solid
/// fill. It grows with the text. What holds the name says it to VoiceOver.
struct NewTag: View {
    @TextScale(.caption2) private var scale: CGFloat

    var body: some View {
        Text("New")
            .font(.caption2.bold())
            .foregroundStyle(.smallText)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 6 * scale)
            // 17 high at the default text size: the text's own line has a point of the room above and below in it.
            .padding(.vertical, 2 * scale)
            .background(.solidControlFill, in: .rect(cornerRadius: 7 * scale))
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: 8) {
        Text("Stretch").font(.body.weight(.semibold))
        NewTag()
    }
    .padding()
    .background(.grid)
    .fontDesign(.rounded)
}
