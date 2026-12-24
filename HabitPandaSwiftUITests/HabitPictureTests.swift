import Testing

@testable import HabitPandaSwiftUI

/// What counts as one emoji, and how one at the start of a name becomes the habit's picture: the rule the store's
/// migration, an older backup, the form, and the phone's model's answers all go by.
@Suite struct HabitPictureTests {
    @Test(
        "One emoji, whatever it's made of",
        arguments: [
            "📖", "✅", "⭐",
            // With and without what the keyboard adds, since the phone draws both the same.
            "🛏️", "🛏",
            // Text until something is added.
            "❤️", "☀️", "©️", "✍🏽",
            // Joined, colored, or both.
            "👨‍👩‍👧", "🧘🏽", "🧘🏽‍♀️", "🏳️‍🌈", "❤️‍🔥", "😮‍💨",
            // Flags: two letters, and a region's.
            "🇺🇸", "🏴󠁧󠁢󠁥󠁮󠁧󠁿",
            "1️⃣", "#️⃣", "*️⃣",
        ])
    func anEmoji(_ text: String) throws {
        #expect(text.count == 1)
        #expect(HabitPicture.isEmoji(try #require(text.first)))
        #expect(HabitPicture.only(in: text) == text)
    }

    @Test(
        "Typed as text",
        arguments: [
            "1", "0", "#", "*", "©", "®", "™", "❤", "☀", "→", "★", "•", "A", "é", "香", "-", " ",
            // Told to be text.
            "⭐\u{FE0E}", "❤\u{FE0E}",
            // Half a flag, and a skin tone with nothing to color.
            "\u{1F1FA}", "\u{1F1FA}\u{FE0F}", "\u{1F3FD}",
        ])
    func notAnEmoji(_ text: String) throws {
        #expect(!HabitPicture.isEmoji(try #require(text.first)))
        #expect(HabitPicture.only(in: text) == nil)
    }

    @Test func onlyOneEmojiAloneIsTheAnswer() {
        #expect(HabitPicture.only(in: " 📖\n") == "📖")
        for text in ["", "📖📚", "📖 Read", "hydration, routine", "The emoji is 📖"] {
            #expect(HabitPicture.only(in: text) == nil, "\(text)")
        }
    }

    /// The phone's model can leave out what makes a symbol an emoji.
    @Test func aSymbolTheModelAnswersWithIsAnEmoji() {
        for (reply, emoji) in [("☀", "☀️"), (" ❤\n", "❤️"), ("✔", "✔️"), ("☀️", "☀️"), ("📖", "📖"), ("✍🏽", "✍🏽")] {
            #expect(HabitPicture.answered(reply) == emoji)
        }
        for reply in ["", "5", "#", "→", "★", "香", "a", "\u{1F1FA}", "❤\u{FE0E}", "☀❤", "sun ☀", "📖📚"] {
            #expect(HabitPicture.answered(reply) == nil, "\(reply)")
        }
    }

    /// A weapon, a drink, or a rude emoji is likelier the model's bad guess than a habit's picture.
    @Test func someEmojiAreNeverTakenFromTheModel() {
        for reply in ["🔫", "🔪", "⚔️", "⚔", "💣", "🍷", "🍺", "🥃", "🚬", "🎰", "☠️", "💀", "🩸", "🖕🏽", "💩", "🍆"] {
            #expect(HabitPicture.answered(reply) == nil, "\(reply)")
            // Each is still an emoji, so a person can choose it and the table of words can give it.
            #expect(HabitPicture.only(in: reply) != nil || HabitPicture.only(in: reply + "\u{FE0F}") != nil, "\(reply)")
        }
        for reply in ["💧", "💊", "🧘", "🎯", "🫚"] {
            #expect(HabitPicture.answered(reply) == reply)
        }
    }

    @Test(
        "An emoji at the start leaves the name",
        arguments: [
            ("📖 Read", "📖", "Read"),
            ("📖Read", "📖", "Read"),
            ("  📖   Read more", "📖", "Read more"),
            ("🧘🏽‍♀️ Meditate", "🧘🏽‍♀️", "Meditate"),
            ("🇪🇸 Spanish", "🇪🇸", "Spanish"),
            ("👨‍👩‍👧 Call family", "👨‍👩‍👧", "Call family"),
            ("🛏 Make the bed", "🛏", "Make the bed"),
            ("5️⃣ things", "5️⃣", "things"),
            // Only the first of two, and none of what's after the name.
            ("🎸🎶 Practice", "🎸", "🎶 Practice"),
            ("🎸 Practice 🎶", "🎸", "Practice 🎶"),
        ])
    func liftsTheFirstEmoji(name: String, picture: String, rest: String) throws {
        let lifted = try #require(HabitPicture.lifted(from: name))
        #expect(lifted.picture == picture)
        #expect(lifted.name == rest)
    }

    @Test(
        "Any other name stays as it is",
        arguments: [
            "Read", "Read 📖", "5 pushups", "#1 priority", "* stretch", "© check", "❤ letter", "", " ",
            // Nothing but emoji, which would leave no name.
            "📖", " 📖 ", "📖📚", "📖 📚",
        ])
    func leavesTheName(_ name: String) {
        #expect(HabitPicture.lifted(from: name) == nil)
    }

    @Test func outsideTheAppThePictureComesBeforeTheName() {
        #expect(HabitPicture.name("Read", with: "📖") == "📖 Read")
        #expect(HabitPicture.name("Read", with: nil) == "Read")
        let store = TestStore()
        let habit = store.makeHabit(name: "Read")
        #expect(habit.nameWithPicture == "Read")
        habit.picture = "📖"
        #expect(habit.nameWithPicture == "📖 Read")
        #expect(habit.name == "Read")
    }
}
