import SwiftUI

/// What a cell shows for its day. Today's marks are filled, so today stands out by shape as well as by its column's
/// color; an open today is a ring that says what a tap does, and an empty past day a dot. Current Focus draws the day it
/// shows as today, at the end of each row. `HabitDayMark` adds a priority's stars.
struct HabitGridMark: View {
    let cell: GridReport.Cell
    /// Drawn as today is: filled, and a ring while it's open.
    let asToday: Bool
    /// What today's ring says, or nil for an empty ring.
    var ring: TodayRing?
    /// A mood too low to count, whose face is gray.
    var isLowMood = false
    let metrics: GridMetrics

    var body: some View {
        if asToday, let ring {
            TodayRingMark(ring: ring, metrics: metrics)
        } else {
            answer
        }
    }

    /// What the day holds, or what stands for nothing.
    @ViewBuilder private var answer: some View {
        switch cell {
        case .done:
            counted { check }
        case .missed:
            counted {
                if asToday {
                    disc(.missed) { symbol("xmark", in: metrics.disc * 0.68, color: .grid) }
                } else {
                    symbol("xmark", in: metrics.mark, color: .missed)
                }
            }
        case .grade(let letter) where !letter.isEmpty:
            if asToday {
                disc(.doneFilled) {
                    Text(letter)
                        .font(.system(size: metrics.disc * 0.56, weight: .bold))
                        .foregroundStyle(.onDoneFilled)
                }
            } else {
                Text(letter)
                    .font(.body)
                    .foregroundStyle(.text)
            }
        case .mood(let emoji):
            if let mood = MoodFace.Mood(rawValue: emoji) {
                MoodFace(mood, counts: !isLowMood, size: metrics.face)
            } else {
                check
            }
        case .grade:
            // A value recorded without one, from before values were required.
            check
        case .number(let amount, _):
            number(Amount.short(amount))
        case .dayOff:
            DayOffMark(size: metrics.mark)
        case .empty, .beforeStart:
            if asToday {
                TodayRingMark(ring: nil, metrics: metrics)
            } else if cell == .empty {
                Circle()
                    .fill(.dot)
                    .frame(width: metrics.dot, height: metrics.dot)
            }
        }
    }

    /// An amount: today's on a filled pill, as wide as it needs and as tall as today's disc, and a past day's as its
    /// number. One short of the habit's amount looks the same, as a low grade does.
    @ViewBuilder private func number(_ text: String) -> some View {
        if asToday {
            Text(text)
                .font(.system(size: metrics.disc * 0.48, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.onDoneFilled)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, metrics.disc * 0.2)
                .frame(minWidth: metrics.disc)
                .frame(height: metrics.disc)
                .background(.doneFilled, in: .capsule)
                // The pill hugs the number, which gets smaller before the pill outgrows the cell.
                .frame(maxWidth: metrics.cellWidth - 4)
        } else {
            Text(text)
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: metrics.cellWidth - 4)
        }
    }

    @ViewBuilder private var check: some View {
        if asToday {
            disc(.doneFilled) { symbol("checkmark", in: metrics.disc * 0.68, color: .onDoneFilled) }
        } else {
            symbol("checkmark", in: metrics.mark, color: .doneDrawn)
        }
    }

    /// A day checked in more than once has the count beside its mark, just past the mark's box. A past day's two are
    /// centered together. Today's disc stays in the middle, where its ring was before the tap, with the count in the room
    /// left at its side. A count too wide for its room gets smaller.
    @ViewBuilder private func counted(@ViewBuilder _ mark: () -> some View) -> some View {
        if let count = cell.timesShown {
            if asToday {
                mark()
                    .overlay(alignment: .leading) {
                        number(ofTimes: count)
                            .frame(width: metrics.roomBesideDisc, alignment: .leading)
                            .offset(x: metrics.disc + 1)
                    }
            } else {
                HStack(spacing: 1) {
                    mark()
                    number(ofTimes: count)
                }
                .frame(maxWidth: metrics.cellWidth)
            }
        } else {
            mark()
        }
    }

    private func number(ofTimes count: Int) -> some View {
        Text("\(count)")
            .font(.caption2.bold())
            .monospacedDigit()
            .foregroundStyle(.text)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    /// A filled disc the size of today's ring, with the mark on it.
    private func disc(_ fill: Color, @ViewBuilder _ mark: () -> some View) -> some View {
        Circle()
            .fill(fill)
            .frame(width: metrics.disc, height: metrics.disc)
            .overlay { mark() }
    }

    private func symbol(_ name: String, in size: CGFloat, color: Color) -> some View {
        MarkSymbol(name: name, size: size, color: color)
    }
}

/// Today's ring, with what a tap does inside it, in the tint: a pale check, a few letters, or a small face. It's filled
/// inside with some of the day's share done. With no ring, or in a month, it says nothing.
private struct TodayRingMark: View {
    let ring: TodayRing?
    let metrics: GridMetrics

    var body: some View {
        let size = metrics.disc
        Circle()
            .strokeBorder(.ring, lineWidth: metrics.ringLine)
            .background {
                if ring?.isPartDone == true {
                    Circle()
                        .fill(.partFill)
                        .padding(metrics.ringLine / 2)
                }
            }
            .frame(width: size, height: size)
            .overlay {
                if metrics.ringSpeaks, let ring {
                    words(ring.says)
                }
            }
            // What holds the mark says what a tap does, in words.
            .accessibilityHidden(true)
    }

    @ViewBuilder private func words(_ says: TodayRing.Says) -> some View {
        let size = metrics.disc
        switch says {
        case .check:
            MarkSymbol(name: "checkmark", size: size * 0.5, color: .accent)
                .opacity(Theme.ringCheckOpacity)
        case .face:
            RingFace()
                .stroke(.tint, style: RingFace.line(in: size * 0.66))
                .frame(width: size * 0.66, height: size * 0.66)
                .opacity(Theme.ringFaceOpacity)
        case .letters(let letters):
            Text(letters)
                .font(.system(size: metrics.ringText, weight: .heavy))
                .foregroundStyle(.tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: size - 2 * metrics.ringLine - 1)
        }
    }
}

/// The face in a mood habit's ring: round, with two eyes and a smile, in a line.
nonisolated struct RingFace: Shape {
    private static let box: CGFloat = 24
    private static let drawn: Path = {
        var path = Path(svg: "M8.7 13.8q3.3 2.8 6.6 0M9.2 9.8h.1M14.7 9.8h.1")
        path.addEllipse(in: CGRect(x: 3.5, y: 3.5, width: 17, height: 17))
        return path
    }()

    func path(in rect: CGRect) -> Path { Self.drawn.fitted(from: Self.box, to: rect) }

    static func line(in size: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: 1.9 * size / box, lineCap: .round, lineJoin: .round)
    }
}

/// A mark drawn in a box of `size`, at the weight that gives it a line about an eighth of the box: on the grid, and on
/// a tile in the day's options. What it means is in the label of what holds it.
struct MarkSymbol: View {
    let name: String
    let size: CGFloat
    let color: Color

    var body: some View {
        Image(systemName: name)
            .resizable()
            .scaledToFit()
            .fontWeight(.bold)
            .foregroundStyle(color)
            .frame(width: size * 0.62, height: size * 0.62)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
