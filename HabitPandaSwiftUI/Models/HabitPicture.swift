import Foundation

/// A habit's picture: one emoji, kept apart from its name. What counts as an emoji, and how one at the start of a name
/// becomes the picture, are here once, for the store's migration, a backup from before there were pictures, the form,
/// and what the phone's own model answers.
nonisolated enum HabitPicture {
    /// Whether a character shows as an emoji, whatever it's made of: a flag, a keycap, or several joined into one.
    ///
    /// A character that can also be text, such as "❤" or "©", is one only with what the emoji keyboard adds to it, so a
    /// symbol typed as text isn't. A digit, "#", or "*" is one only as a keycap.
    static func isEmoji(_ character: Character) -> Bool {
        let scalars = character.unicodeScalars
        guard let first = scalars.first, first.properties.isEmoji else { return false }
        if first.isASCII { return scalars.contains(keycap) }
        // Half a flag, and a skin tone with nothing to color.
        if regionalIndicators.contains(first) {
            return scalars.count == 2 && scalars.allSatisfy(regionalIndicators.contains)
        }
        if first.properties.isEmojiModifier { return false }
        if scalars.contains(textSelector) { return false }
        // The pictographs, such as "🛏", have no text form on the phone, selector or not.
        return first.properties.isEmojiPresentation || first.value >= 0x1F300
            || scalars.contains { $0 == emojiSelector || $0 == joiner || $0.properties.isEmojiModifier }
    }

    /// The emoji a text is, leaving out the spaces around it, or nil when it's anything else, two emoji among them.
    static func only(in text: String) -> String? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count == 1, let character = text.first, isEmoji(character) else { return nil }
        return text
    }

    /// The emoji the phone's model answered with, or nil when it said anything else. It leaves out what makes a symbol
    /// such as "❤" an emoji, which it can't have meant as text.
    ///
    /// Some emoji are never taken from the model, since for a habit each is likelier a bad guess than a good one, as a
    /// gun was for "Ginger shot": weapons, drink, smoking, gambling, death, and the rude ones. The app's own table of
    /// words can still give one where a name plainly means it.
    static func answered(_ reply: String) -> String? {
        let emoji =
            only(in: reply) ?? only(in: reply.trimmingCharacters(in: .whitespacesAndNewlines) + String(emojiSelector))
        guard let emoji, let first = emoji.unicodeScalars.first, !neverAnswered.contains(first) else { return nil }
        return emoji
    }

    /// The first scalar of each emoji the model's answer is never taken as.
    private static let neverAnswered: Set<Unicode.Scalar> = [
        // Weapons.
        "\u{1F52B}", "\u{1F52A}", "\u{1F5E1}", "\u{2694}", "\u{1F4A3}", "\u{1F9E8}", "\u{1FA93}", "\u{1F3F9}",
        // Drink, smoking, and gambling.
        "\u{1F377}", "\u{1F37A}", "\u{1F37B}", "\u{1F943}", "\u{1F378}", "\u{1F379}", "\u{1F37E}", "\u{1F942}",
        "\u{1F376}", "\u{1F6AC}", "\u{1F3B0}",
        // Death and blood.
        "\u{2620}", "\u{1F480}", "\u{26B0}", "\u{1FAA6}", "\u{26B1}", "\u{1FA78}",
        // Rude.
        "\u{1F595}", "\u{1F4A9}", "\u{1F346}", "\u{1F351}",
    ]

    /// The emoji a name starts with, and the name without it and the spaces after it. Nil when the name starts with
    /// something else, and when it's nothing but emoji, since that would leave no name.
    static func lifted(from name: String) -> (picture: String, name: String)? {
        guard let split = split(name), !split.name.allSatisfy({ isEmoji($0) || $0.isWhitespace }) else { return nil }
        return split
    }

    /// The same, whatever is left of the name.
    static func split(_ name: String) -> (picture: String, name: String)? {
        guard let picture = leading(in: name) else { return nil }
        return (picture, String(name.drop(while: \.isWhitespace).dropFirst().drop(while: \.isWhitespace)))
    }

    /// The emoji a text starts with, after any spaces.
    static func leading(in text: String) -> String? {
        text.first { !$0.isWhitespace }.flatMap { isEmoji($0) ? String($0) : nil }
    }

    /// A habit as it's named outside the app, where nothing draws the picture beside the name: "📖 Read".
    static func name(_ name: String, with picture: String?) -> String {
        picture.map { "\($0) \(name)" } ?? name
    }

    private static let keycap: Unicode.Scalar = "\u{20E3}"
    private static let emojiSelector: Unicode.Scalar = "\u{FE0F}"
    private static let textSelector: Unicode.Scalar = "\u{FE0E}"
    private static let joiner: Unicode.Scalar = "\u{200D}"
    private static let regionalIndicators: ClosedRange<Unicode.Scalar> = "\u{1F1E6}"..."\u{1F1FF}"
}
