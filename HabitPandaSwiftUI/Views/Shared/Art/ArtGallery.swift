import SwiftUI

// Every piece of the app's drawn art, in light and dark, at the sizes it's shown and on what it sits on.

#Preview("The panda", traits: .sizeThatFitsLayout) {
    LightAndDark {
        VStack(alignment: .leading, spacing: 28) {
            HStack(spacing: 5) {
                Text("HabitPanda").titleStyle(.bar).foregroundStyle(.text)
                Panda(.face, width: 22)
            }
            // Resting on the grid's top edge, over today's column.
            Rectangle()
                .fill(.grid)
                .frame(height: 44)
                .overlay(alignment: .trailing) {
                    RoundedRectangle(cornerRadius: 9).fill(.todayDate).padding(2).frame(width: 50)
                }
                .overlay(alignment: .topTrailing) {
                    Panda(.resting, width: 68).alignmentGuide(.top) { $0[.bottom] }
                }
                .padding(.top, 20)
            // Behind a card, and in front of a button.
            VStack {
                Capsule()
                    .fill(.tintedFill)
                    .frame(height: 48)
                    .overlay(alignment: .topTrailing) {
                        Panda(.peeking, width: 60).alignmentGuide(.top) { $0[.bottom] - 1 }.padding(.trailing, 22)
                    }
                    .padding(.top, 30)
            }
            .padding(16)
            .background(.card, in: .rect(cornerRadius: 26))
            .background(alignment: .topTrailing) {
                Panda(.peeking, width: 76).alignmentGuide(.top) { $0[.bottom] - 2 }.padding(.trailing, 22)
            }
            HStack(alignment: .bottom, spacing: 20) {
                Panda(.standing, width: 96)
                Panda(.standing, width: 100)
            }
            // On a toast, its shadow falling on it.
            RoundedRectangle(cornerRadius: 20)
                .fill(.checkInToast)
                .frame(height: 60)
                .overlay(alignment: .topTrailing) {
                    HStack(alignment: .bottom, spacing: 40) {
                        Panda(.cheering, width: 70)
                        Panda(.cheering, width: 56)
                    }
                    .alignmentGuide(.top) { $0[.bottom] - 6 }
                    .padding(.trailing, 30)
                }
                .padding(.top, 74)
        }
        .frame(width: 280)
    }
}

#Preview("Mood faces", traits: .sizeThatFitsLayout) {
    LightAndDark {
        VStack(alignment: .leading, spacing: 16) {
            OnDays {
                ForEach([true, false], id: \.self) { counts in
                    ForEach(MoodFace.Mood.allCases, id: \.self) { mood in
                        MoodFace(mood, counts: counts, size: 28).frame(width: 34, height: 44)
                    }
                }
            }
            HStack(spacing: 8) {
                ForEach(MoodFace.Mood.allCases, id: \.self) { mood in
                    MoodFace(mood, size: 32)
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .background(.card, in: .rect(cornerRadius: Theme.tileCorner))
                }
            }
            ForEach(MoodFace.Mood.allCases, id: \.self) { mood in
                HStack(spacing: 24) {
                    MoodFace(mood, size: 24)
                    MoodFace(mood, counts: false, size: 24)
                    MoodFace(mood, size: 64)
                    MoodFace(mood, counts: false, size: 64)
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.card, in: .rect(cornerRadius: Theme.tileCorner))
            }
        }
        .frame(width: 340)
    }
}

#Preview("A day off", traits: .sizeThatFitsLayout) {
    LightAndDark {
        VStack(alignment: .leading, spacing: 16) {
            OnDays {
                DayOffMark(size: 21).frame(width: 50, height: 44)
                DayOffMark(size: 27).frame(width: 50, height: 44)
                DayOffMark(size: 54).frame(width: 60, height: 60)
            }
            HStack(spacing: 10) {
                DayOffMark(size: 20)
                Text("Day Off").font(.subheadline.weight(.semibold)).foregroundStyle(.text)
            }
            .frame(width: 280, height: 49)
            .background(.card, in: .rect(cornerRadius: Theme.tileCorner))
            HStack(spacing: 10) {
                DayOffMark(size: 32, color: .onDayOffToast)
                Text("Day off").font(.headline).foregroundStyle(.onDayOffToast)
            }
            .frame(width: 280, height: 60)
            .background(.dayOffToast, in: .rect(cornerRadius: Theme.tileCorner))
        }
    }
}

#Preview("A check-in's sparks", traits: .sizeThatFitsLayout) {
    LightAndDark {
        VStack(spacing: 24) {
            HStack(spacing: 60) {
                GradedToday().overlay { CheckInSparks() }.frame(width: 100, height: 90).background(.todayColumn)
                GradedToday().overlay { CheckInSparks(spread: CheckInSparks.cardSpread) }
                    .frame(width: 100, height: 90).background(.card)
            }
            GradedToday().scaleEffect(2).overlay { CheckInSparks(scale: 2) }.frame(width: 200, height: 160)
            HStack(spacing: 30) {
                WeekTag("+1 this week", size: .small)
                WeekTag("+1 this week", size: .large)
            }
            WeekTag("+1 this week", size: .small).dynamicTypeSize(.accessibility2)
        }
    }
}

/// Today's disc, graded.
private struct GradedToday: View {
    var body: some View {
        Circle()
            .fill(.doneFilled)
            .frame(width: 32, height: 32)
            .overlay { Text("B").font(.body.bold()).foregroundStyle(.onDoneFilled) }
    }
}

/// The same pieces in light and in dark, side by side.
private struct LightAndDark<Pieces: View>: View {
    @ViewBuilder let pieces: Pieces

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach([ColorScheme.light, .dark], id: \.self) { scheme in
                pieces
                    .padding(24)
                    .background(.page)
                    .environment(\.colorScheme, scheme)
            }
        }
        .fixedSize()
        .fontDesign(.rounded)
    }
}

/// The pieces on each fill a day of the grid has.
private struct OnDays<Pieces: View>: View {
    @ViewBuilder let pieces: Pieces

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach([Color.grid, .shadedDay, .weekend, .todayColumn], id: \.self) { fill in
                HStack(spacing: 0) { pieces }
                    .background(fill)
                    .background(.grid)
            }
        }
    }
}
