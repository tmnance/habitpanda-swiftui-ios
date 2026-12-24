import SwiftUI

/// A mood's mark: the panda's face, one for each of a mood habit's five values, in gray for one that doesn't count toward
/// the habit's target. Its word is in the label of what holds it.
struct MoodFace: View, Hashable {
    /// By the value the app stores, best first.
    enum Mood: String, CaseIterable {
        case great = "😄"
        case good = "🙂"
        case okay = "😐"
        case bad = "😟"
        case awful = "😢"
    }

    let mood: Mood
    let counts: Bool
    /// The side of the face's box, which its ears and chin nearly fill.
    let size: CGFloat

    /// The pictures drawn so far, by everything a face is made with. A grid shows hundreds of faces, and every cell with
    /// the same one shares a picture, which SwiftUI draws once for each look it's shown in, light, dark, or with Increase
    /// Contrast, taking its colors from the view. A picture made in each cell would be drawn in each: 600 take 6 times as
    /// long to show with a canvas in every cell, and longer still with an image of its own. Few are kept: a face has one
    /// size at a text size in each place it shows.
    private static var pictures: [MoodFace: Image] = [:]

    init(_ mood: Mood, counts: Bool = true, size: CGFloat) {
        self.mood = mood
        self.counts = counts
        self.size = size
    }

    var body: some View {
        picture
            .padding(-CutPaper.mood(mood).margin(atWidth: size))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    private var picture: Image {
        if let picture = Self.pictures[self] { return picture }
        let drawing = CutPaper.mood(mood)
        let side = size + 2 * drawing.margin(atWidth: size)
        let picture = Image(size: CGSize(width: side, height: side)) { context in
            drawing.draw(in: &context, width: size, colors: counts ? .panda : .gray)
        }
        Self.pictures[self] = picture
        return picture
    }
}

// MARK: - The drawings

nonisolated extension CutPaper {
    static func mood(_ mood: MoodFace.Mood) -> CutPaper {
        switch mood {
        case .great: great
        case .good: good
        case .okay: okay
        case .bad: bad
        case .awful: awful
        }
    }

    /// Laughing, its head to one side.
    private static let great = CutPaper(
        32, 32,
        .group(
            0, -0.4, turn: -5, about: CGPoint(x: 16, y: 19),
            PandaParts.raisedEars, PandaParts.head(), PandaParts.blush, PandaParts.laughingEyes, PandaParts.nose(20.6),
            .cut(.black, "M12 22.7Q16 23.6 20 22.7Q19.8 27.3 16 27.3Q12.2 27.3 12 22.7Z")))

    private static let good = CutPaper(
        32, 32,
        PandaParts.ears, PandaParts.head(), PandaParts.blush, PandaParts.eyes(turn: 20), PandaParts.nose(),
        .line("M12 23.3Q16 27.6 20 23.3", 1.5))

    /// Its eyes half closed, and its mouth straight.
    private static let okay = CutPaper(
        32, 32,
        PandaParts.ears, PandaParts.head(),
        .cut(.black, "M8 16.7H13.3C13.4 19.5 12.4 21.4 10.7 21.4C9 21.4 7.9 19.5 8 16.7Z", edge: 0.7),
        .cut(.black, "M18.7 16.7H24C24.1 19.5 23 21.4 21.3 21.4C19.6 21.4 18.6 19.5 18.7 16.7Z", edge: 0.7),
        .dot(.cream, 11.25, 18.4, 1), .dot(.cream, 21.05, 18.4, 1), PandaParts.nose(),
        .line("M13.3 24.7H18.7", 1.5))

    /// Its ears down, looking at the ground.
    private static let bad = CutPaper(
        32, 32,
        .group(
            0, 0.9,
            PandaParts.ears(11.6, 11.6, 3.9, 3.8), PandaParts.head(),
            PandaParts.eyes(turn: 36, lightAt: 11, 20.8, 18.8),
            PandaParts.nose(), .line("M12.7 26.2Q16 22.7 19.3 26.2", 1.5)))

    /// Its ears flat, its eyes shut tight, and its head to the other side.
    private static let awful = CutPaper(
        32, 32,
        .group(
            0, 0.9, turn: 5, about: CGPoint(x: 16, y: 19),
            PandaParts.ears(12.7, 15.6, 2.9, 4.4, turn: 18), PandaParts.head(),
            .line("M7.5 20.6Q10.6 19.6 13.5 16.9M24.5 20.6Q21.4 19.6 18.5 16.9", 3.2), PandaParts.nose(20.9),
            .cut(.black, "M11.9 27.1Q11.4 22.9 16 22.9Q20.6 22.9 20.1 27.1Q16 25.3 11.9 27.1Z")))
}
