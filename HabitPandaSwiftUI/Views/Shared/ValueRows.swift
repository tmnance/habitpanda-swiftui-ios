import SwiftUI

/// A grade or mood habit's values as rows, each with the owner's line on what earns it, where one is chosen: the day's
/// options, and today on habit details. Only for a habit that has a line; without one its values are tiles side by
/// side, which need no room for words. A value without a line has a row too. The day's answer is filled, as a tile is.
struct ValueRows: View {
    let habit: Habit
    let answers: Set<String>
    let metrics: GridMetrics
    let choose: (String) -> Void

    var body: some View {
        let type = habit.checkInType
        VStack(spacing: 8) {
            ForEach(type.options, id: \.self) { value in
                row(value, of: type, isAnswer: answers.contains(value))
            }
        }
    }

    /// The letter or the face at the leading edge, with a mood's word over its line. VoiceOver reads the letter or the
    /// word, then the line.
    private func row(_ value: String, of type: CheckInType, isAnswer: Bool) -> some View {
        let name = type.name(of: value)
        let meaning = habit.meaning(of: value)
        return Button {
            choose(value)
        } label: {
            HStack(spacing: 14) {
                Text(value)
                    .font(.title3.bold())
                    .frame(minWidth: metrics.disc)
                VStack(alignment: .leading, spacing: 2) {
                    if type == .sentimentEmoji {
                        Text(name)
                            .font(.subheadline.weight(.semibold))
                    }
                    if let meaning {
                        Text(meaning)
                            .font(.subheadline)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: max(metrics.cellHeight, Constants.minTappableDimension))
        }
        .buttonStyle(.tile(isAnswer: isAnswer))
        .accessibilityLabel(name)
        .accessibilityValue(meaning ?? "")
        .accessibilityAddTraits(isAnswer ? .isSelected : [])
    }
}
