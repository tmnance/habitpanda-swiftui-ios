import Foundation

/// The picture's place beside the name in the habit form: what's in it, whether it follows the name, and what's under
/// it. The view draws this and tells it what happened.
///
/// It follows the name until a picture, or None, is chosen by hand. A picture is looked for when a word ends and when
/// the name's field is left, first by the name's words (`PictureWords`), at once. When they find nothing, or two that
/// fit as well as each other, `ask` holds what to ask the phone's model (`PictureSuggester`), and `answered(_:to:)`
/// takes what it says. With no answer, the first of the two is the picture.
nonisolated struct PictureField: Equatable {
    /// A name to ask the phone's model about. Each is its own, so a second one for the same name is asked again.
    struct Ask: Hashable {
        let name: String
        fileprivate let number: Int
    }

    /// What the line under the name can say. Under any of them the form keeps the room of the tallest, so all are here.
    enum Note: CaseIterable {
        case willSuggest, suggested, nothingMatches, chosen, noneChosen

        var words: String {
            switch self {
            case .willSuggest: "A picture is suggested from the name."
            case .suggested: "Suggested from the name. Tap it to change."
            case .nothingMatches: "No picture matches this name. Tap to choose one."
            case .chosen: "Tap the picture to change it."
            case .noneChosen: "No picture. Tap to choose one."
            }
        }

        /// Whether an `Offer` can come with it.
        var canOffer: Bool { self == .chosen || self == .noneChosen }
    }

    /// The button after the line, which has the picture follow the name.
    enum Offer {
        case first, again

        var words: String {
            switch self {
            case .first: "Suggest One"
            case .again: "Suggest Again"
            }
        }
    }

    /// The emoji in the place, or nil while it's empty.
    private(set) var picture: String?
    /// Whether the picture follows the name. Off once one is chosen by hand, and for a saved habit.
    private(set) var isSuggesting: Bool
    /// What's being asked now, or nil. It's nil again as soon as the name moves on.
    private(set) var ask: Ask?
    /// The few to choose from under the name, or nil while they're closed. They hold still while they're open, so a
    /// suggestion that comes late doesn't move one from under a finger.
    private(set) var choices: [String]?

    /// The name as the field last had it.
    private var name: String
    /// The name last looked for, without the spaces around it.
    private var lookedFor: String?
    /// The ones that fit it as well as each other.
    private var tied: [String] = []
    private var foundNothing = false
    /// Whether a picture was suggested since the form opened, so another would be a second one.
    private var hasSuggested = false
    /// Whether the picture is the saved habit's own, with nothing done to it since the form opened.
    private var isAsSaved = false
    private var askCount = 0

    /// A new habit's: empty, and following the name.
    init() {
        name = ""
        isSuggesting = true
    }

    /// A saved habit's. Its picture, or its having none, counts as chosen, so a new name doesn't change it.
    init(name: String, picture: String?) {
        self.name = name
        self.picture = picture
        isSuggesting = false
        isAsSaved = true
    }

    // MARK: - What it says

    /// Whether None is the one chosen.
    var isNoneChosen: Bool { !isSuggesting && picture == nil }

    /// The line under the name, or nil while the few to choose from are there instead.
    var note: Note? {
        guard choices == nil else { return nil }
        if isSuggesting {
            if picture != nil { return .suggested }
            return foundNothing ? .nothingMatches : .willSuggest
        }
        return picture == nil ? .noneChosen : .chosen
    }

    /// The button after the line. There's none while the picture follows the name, or for the picture a saved habit came
    /// with: a tap on that one offers others.
    var offer: Offer? {
        guard note?.canOffer == true, !(isAsSaved && picture != nil) else { return nil }
        return hasSuggested ? .again : .first
    }

    /// What VoiceOver calls the place, with the picture as its value.
    var label: String { picture == nil ? "Choose a picture" : "Change the picture" }

    // MARK: - The name

    /// The name's field changed. Returns what it should hold: an emoji at the start of the name goes to the place, as
    /// one chosen by hand, and out of the name.
    mutating func nameChanged(to typed: String) -> String {
        guard typed != name else { return typed }
        let before = name
        // What they offered was for the name before.
        choices = nil
        if let (emoji, rest) = Self.lifted(from: typed, over: before) {
            name = rest
            set(emoji)
            return rest
        }
        name = typed
        guard isSuggesting else { return typed }
        if Self.trimmed(typed) != Self.trimmed(before), ask != nil {
            ask = nil
            lookedFor = nil
        }
        if Self.trimmed(typed).isEmpty {
            startOver()
        } else if typed.last?.isWhitespace == true || Self.spaces(in: typed) > Self.spaces(in: before) {
            // A word chosen above the keyboard comes with its space, and pasted text with several.
            look()
        }
        return typed
    }

    /// The name's field was left, which ends its last word.
    mutating func left() {
        look()
    }

    /// What a save writes for what the name's field holds: the name without the spaces around it, or an emoji at its
    /// start, and the picture. It's the same whether or not the field was told of each change to the name. Saving ends
    /// the last word too, so a tap on Save straight from the name's field still finds the picture its words bring. It
    /// doesn't wait for the phone's model.
    func saved(as typed: String) -> (name: String, picture: String?) {
        var field = self
        let name = field.nameChanged(to: Self.trimmed(typed))
        field.left()
        if let ask = field.ask, !field.tied.isEmpty { field.answered(nil, to: ask) }
        return (name, field.picture)
    }

    /// The emoji typed at the start of a name, and the name without it.
    private static func lifted(from typed: String, over before: String) -> (picture: String, name: String)? {
        if HabitPicture.leading(in: typed) != HabitPicture.leading(in: before) {
            return HabitPicture.split(typed)
        }
        // One that was there before stays: the second of two, or a saved name that's nothing but emoji, until it has
        // words.
        return HabitPicture.lifted(from: before) == nil ? HabitPicture.lifted(from: typed) : nil
    }

    // MARK: - Choosing

    /// A tap on the place opens the few to choose from, or closes them.
    mutating func placeTapped() {
        guard choices == nil else {
            choices = nil
            return
        }
        var offered = PictureWords.choices(for: name)
        if let picture, !offered.contains(picture) {
            offered = [picture] + offered.dropLast()
        }
        choices = offered
    }

    /// One of the few was tapped.
    mutating func choose(_ emoji: String) {
        set(emoji)
    }

    mutating func chooseNone() {
        set(nil)
    }

    /// Takes the last emoji from what was typed for the button that takes any emoji, and says whether there was one.
    /// Anything else changes nothing.
    @discardableResult
    mutating func choose(typed: String) -> Bool {
        guard let emoji = typed.last(where: HabitPicture.isEmoji) else { return false }
        set(String(emoji))
        return true
    }

    /// Has the picture follow the name again, starting with the name as it is.
    mutating func startSuggesting() {
        isSuggesting = true
        isAsSaved = false
        choices = nil
        startOver()
        look()
    }

    /// Chosen by hand, which ends the suggesting.
    private mutating func set(_ emoji: String?) {
        startOver()
        picture = emoji
        isSuggesting = false
        isAsSaved = false
        choices = nil
    }

    // MARK: - Suggesting

    /// What the phone's model said, or nil for nothing. An answer to anything but `ask` came too late and is dropped.
    mutating func answered(_ emoji: String?, to ask: Ask) {
        guard ask == self.ask else { return }
        self.ask = nil
        if let emoji = emoji ?? tied.first {
            suggest(emoji)
        } else {
            // The one from before the name's last words doesn't fit it now.
            picture = nil
            foundNothing = true
        }
    }

    /// Looks for the name's picture, once for each name. The one that's there stays until there's an answer.
    private mutating func look() {
        let name = Self.trimmed(name)
        guard isSuggesting, !name.isEmpty, name != lookedFor else { return }
        lookedFor = name
        ask = nil
        switch PictureWords.match(name) {
        case .one(let emoji):
            suggest(emoji)
            return
        case .noPicture:
            picture = nil
            foundNothing = true
            return
        case .tie(let emoji):
            tied = emoji
        case .nothing:
            tied = []
        }
        askCount += 1
        ask = Ask(name: name, number: askCount)
    }

    private mutating func suggest(_ emoji: String) {
        picture = emoji
        hasSuggested = true
        foundNothing = false
        if let choices, !choices.contains(emoji) {
            self.choices = choices.dropLast() + [emoji]
        }
    }

    /// Empties the place and forgets the name that was looked for.
    private mutating func startOver() {
        picture = nil
        ask = nil
        lookedFor = nil
        tied = []
        foundNothing = false
    }

    private static func trimmed(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func spaces(in name: String) -> Int {
        name.count(where: \.isWhitespace)
    }
}
