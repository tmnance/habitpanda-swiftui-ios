import Testing

@testable import HabitPandaSwiftUI

/// The picture's place in the habit form: when a picture is suggested, when the phone's model is asked, and what a
/// choice by hand does.
@Suite struct PictureFieldTests {
    /// Types a name a letter at a time, as the keyboard sends it.
    @discardableResult
    func type(_ text: String, into field: inout PictureField, after start: String = "") -> String {
        var name = start
        for letter in text { name = field.nameChanged(to: name + String(letter)) }
        return name
    }

    // MARK: - Opening

    @Test func aNewHabitStartsEmptyAndFollowsTheName() {
        let field = PictureField()
        #expect(field.picture == nil && field.isSuggesting && field.ask == nil && field.choices == nil)
        #expect(field.note?.words == "A picture is suggested from the name.")
        #expect(field.label == "Choose a picture")
        #expect(field.offer == nil && !field.isNoneChosen)
    }

    /// A saved habit's picture, or its having none, was chosen, so a new name leaves it.
    @Test(arguments: ["📖", nil])
    func aSavedHabitKeepsItsPictureThroughANewName(_ picture: String?) {
        var field = PictureField(name: "Read", picture: picture)
        #expect(!field.isSuggesting)
        // Nothing was suggested in this form, so there's no "again", and its own picture needs no other.
        #expect(field.offer == (picture == nil ? .first : nil))
        #expect(
            field.note?.words == (picture == nil ? "No picture. Tap to choose one." : "Tap the picture to change it."))
        #expect(field.isNoneChosen == (picture == nil))

        _ = field.nameChanged(to: "Go for a run ")
        field.left()

        #expect(field.picture == picture && field.ask == nil)
        #expect(field.saved(as: "Go for a run").picture == picture)
    }

    // MARK: - Following the name

    @Test func aPictureIsSuggestedAtAWordsEndAndNotBefore() {
        var field = PictureField()
        type("Read", into: &field)
        #expect(field.picture == nil && field.ask == nil)
        type(" ", into: &field, after: "Read")
        #expect(field.picture == "📖")
        #expect(field.note?.words == "Suggested from the name. Tap it to change.")
        #expect(field.label == "Change the picture")
        // The words decided, so nothing is asked.
        #expect(field.ask == nil)

        // It holds still in the middle of a word, and moves at its end.
        type("the news", into: &field, after: "Read ")
        #expect(field.picture == "📖")
        field.left()
        #expect(field.picture == "📰")
    }

    @Test func leavingTheFieldEndsTheLastWord() {
        var field = PictureField()
        type("Meditate", into: &field)
        #expect(field.picture == nil)
        field.left()
        #expect(field.picture == "🧘")
    }

    /// A word chosen above the keyboard comes with its space, and a paste holds several words.
    @Test(arguments: ["Meditate ", "Meditate for ten"])
    func severalLettersAtOnceEndAWordToo(_ text: String) {
        var field = PictureField()
        _ = field.nameChanged(to: text)
        #expect(field.picture == "🧘")
    }

    @Test func nothingIsSuggestedForAnEmptyName() {
        var field = PictureField()
        type("   ", into: &field)
        field.left()
        #expect(field.picture == nil && field.ask == nil)

        type("Read ", into: &field)
        #expect(field.picture == "📖")
        _ = field.nameChanged(to: "")
        #expect(field.picture == nil)
        #expect(field.note?.words == "A picture is suggested from the name.")
        // The same name again is looked for again.
        type("Read ", into: &field)
        #expect(field.picture == "📖")
    }

    // MARK: - The phone's model

    @Test func theModelIsAskedOnlyWhenTheWordsDontDecide() throws {
        var field = PictureField()
        type("Zorp ", into: &field)
        let ask = try #require(field.ask)
        #expect(ask.name == "Zorp")
        #expect(field.picture == nil)
        #expect(field.note?.words == "A picture is suggested from the name.")

        field.answered("🪀", to: ask)
        #expect(field.picture == "🪀" && field.ask == nil)
        #expect(field.note?.words == "Suggested from the name. Tap it to change.")

        // The same name isn't asked about twice: not with another space, and not on leaving.
        type(" ", into: &field, after: "Zorp ")
        field.left()
        #expect(field.ask == nil && field.picture == "🪀")

        var tied = PictureField()
        type("Floss teeth ", into: &tied)
        #expect(tied.ask?.name == "Floss teeth")
    }

    /// No answer, because it's off, refused, or failed, leaves the place empty and says so.
    @Test func noAnswerLeavesThePlaceEmpty() throws {
        var field = PictureField()
        type("Zorp ", into: &field)
        field.answered(nil, to: try #require(field.ask))
        #expect(field.picture == nil && field.ask == nil && field.isSuggesting)
        #expect(field.note?.words == "No picture matches this name. Tap to choose one.")
        #expect(field.saved(as: "Zorp").picture == nil)
        // It still follows the name.
        type("read ", into: &field, after: "Zorp ")
        #expect(field.picture == "📖")
        #expect(field.note?.words == "Suggested from the name. Tap it to change.")
    }

    /// Two pictures fit, so with no answer the first of them is the one, in the place and in what's saved before there is
    /// one. An answer still decides between them, or for another.
    @Test(arguments: [("Floss teeth", "🪥"), ("Hug kids", "🫂")])
    func aTieWithNoAnswerTakesTheFirst(name: String, first: String) throws {
        var field = PictureField()
        type(name + " ", into: &field)
        let ask = try #require(field.ask)
        #expect(field.saved(as: name).picture == first)
        var decided = field
        decided.answered("🧸", to: ask)
        #expect(decided.picture == "🧸" && decided.saved(as: name).picture == "🧸")

        field.answered(nil, to: ask)
        #expect(field.picture == first && field.isSuggesting)
        #expect(field.note?.words == "Suggested from the name. Tap it to change.")
        #expect(field.saved(as: name).picture == first)

        // The tie was that name's. Another that finds nothing gets nothing.
        _ = field.nameChanged(to: "Zorp ")
        field.answered(nil, to: try #require(field.ask))
        #expect(field.picture == nil)
    }

    /// Nothing is asked about a name no picture fits, and the picture from the words before it goes.
    @Test func aNameNoPictureFitsGetsNoneAndAsksNothing() {
        var field = PictureField()
        type("Dry ", into: &field)
        #expect(field.ask != nil)
        type("January ", into: &field, after: "Dry ")
        #expect(field.picture == nil && field.ask == nil && field.isSuggesting)
        #expect(field.note?.words == "No picture matches this name. Tap to choose one.")

        var wine = PictureField()
        type("Wine ", into: &wine)
        #expect(wine.picture == "🍷")
        type("only on Fridays ", into: &wine, after: "Wine ")
        #expect(wine.picture == nil && wine.ask == nil)
        #expect(wine.saved(as: "Wine only on Fridays").picture == nil)
    }

    /// The picture from the words before stays until there's an answer, and goes when there's none for the new name.
    @Test func thePictureHoldsStillWhileTheModelIsAsked() throws {
        var field = PictureField()
        type("Floss ", into: &field)
        #expect(field.picture == "🪥")
        type("teeth ", into: &field, after: "Floss ")
        let ask = try #require(field.ask)
        #expect(field.picture == "🪥")
        field.answered("🦷", to: ask)
        #expect(field.picture == "🦷")

        var gone = PictureField()
        type("Zorp ", into: &gone)
        gone.answered("🪀", to: try #require(gone.ask))
        type("blim ", into: &gone, after: "Zorp ")
        #expect(gone.picture == "🪀")
        gone.answered(nil, to: try #require(gone.ask))
        #expect(gone.picture == nil)
    }

    @Test func anAnswerForAnOlderNameIsDropped() throws {
        var field = PictureField()
        type("Zorp ", into: &field)
        let first = try #require(field.ask)
        // The name moves on, so what's being asked is over.
        type("b", into: &field, after: "Zorp ")
        #expect(field.ask == nil)
        field.answered("🪀", to: first)
        #expect(field.picture == nil)

        type("lim ", into: &field, after: "Zorp b")
        let second = try #require(field.ask)
        #expect(second.name == "Zorp blim" && second != first)
        field.answered("🪀", to: first)
        #expect(field.picture == nil && field.ask == second)
        field.answered("🎈", to: second)
        #expect(field.picture == "🎈")
    }

    /// The first ask was called off, so going back to its name asks again, as a new one.
    @Test func goingBackToANameAsksAgain() throws {
        var field = PictureField()
        type("Zorp ", into: &field)
        let first = try #require(field.ask)
        type("b", into: &field, after: "Zorp ")
        _ = field.nameChanged(to: "Zorp ")
        let second = try #require(field.ask)
        #expect(second.name == "Zorp" && second != first)
    }

    // MARK: - Choosing by hand

    @Test func aTapOpensTheFewAndAnotherClosesThem() {
        var field = PictureField()
        type("Water the plants ", into: &field)
        field.placeTapped()
        #expect(field.choices == ["🪴", "💧", "🌿", "☀️"])
        #expect(field.note == nil)
        field.placeTapped()
        #expect(field.choices == nil)
        // Looking isn't choosing.
        #expect(field.picture == "🪴" && field.isSuggesting)
    }

    /// The one it has is among the few, so it shows as chosen.
    @Test func theFewHoldTheCurrentPicture() {
        var field = PictureField(name: "Water the plants", picture: "🎸")
        field.placeTapped()
        #expect(field.choices == ["🎸", "🪴", "💧", "🌿"])
        #expect(field.offer == nil)
        // Typing makes them out of date.
        _ = field.nameChanged(to: "Water the plant")
        #expect(field.choices == nil)
    }

    /// An answer that comes while they're open takes the last place, so none moves.
    @Test func aLateSuggestionJoinsTheFewAtTheEnd() throws {
        var field = PictureField()
        type("Zorp ", into: &field)
        let ask = try #require(field.ask)
        field.placeTapped()
        #expect(field.choices == PictureWords.forAnyHabit)
        field.answered("🪀", to: ask)
        #expect(field.picture == "🪀")
        #expect(field.choices == Array(PictureWords.forAnyHabit.dropLast()) + ["🪀"])
    }

    @Test(arguments: ["💧", nil])
    func aChoiceEndsTheSuggesting(_ choice: String?) throws {
        var field = PictureField()
        type("Zorp ", into: &field)
        let ask = try #require(field.ask)
        field.placeTapped()
        if let choice { field.choose(choice) } else { field.chooseNone() }
        #expect(field.picture == choice && !field.isSuggesting)
        #expect(field.choices == nil && field.ask == nil)
        // The words found nothing and the choice came before the model's answer, so nothing was suggested yet.
        #expect(field.offer == .first)
        #expect(field.isNoneChosen == (choice == nil))

        // Neither what was asked before nor a new name changes it.
        field.answered("🪀", to: ask)
        type("read ", into: &field, after: "Zorp ")
        field.left()
        #expect(field.picture == choice && field.ask == nil)
        #expect(field.saved(as: "Zorp read").picture == choice)
    }

    /// "Suggest Again" is only for a form that has suggested one.
    @Test func theOfferSaysAgainOnlyAfterASuggestion() {
        var new = PictureField()
        type("Read ", into: &new)
        #expect(new.picture == "📖" && new.offer == nil)
        new.choose("🎸")
        #expect(new.offer == .again)
        new.startSuggesting()
        new.chooseNone()
        #expect(new.offer == .again)

        var saved = PictureField(name: "Read", picture: nil)
        #expect(saved.offer?.words == "Suggest One")
        saved.startSuggesting()
        #expect(saved.picture == "📖" && saved.offer == nil)
        saved.chooseNone()
        #expect(saved.offer?.words == "Suggest Again")

        // One chosen over a saved habit's own can be handed to the name, though the saved one had no button.
        var changed = PictureField(name: "Read", picture: "📖")
        #expect(changed.offer == nil)
        changed.choose("🎸")
        #expect(changed.offer == .first)
        changed.placeTapped()
        #expect(changed.offer == nil, "the choices are in the line's place")
    }

    /// The button for any emoji opens the keyboard, which can type anything.
    @Test func anyEmojiTakesTheLastEmojiTyped() {
        var field = PictureField()
        field.placeTapped()
        for typed in ["a", "", "5"] {
            let isTaken = field.choose(typed: typed)
            #expect(!isTaken)
        }
        #expect(field.picture == nil && field.isSuggesting && field.choices != nil)
        let isTaken = field.choose(typed: "a🎸👩🏽‍🚀")
        #expect(isTaken)
        #expect(field.picture == "👩🏽‍🚀" && !field.isSuggesting && field.choices == nil)
    }

    @Test func suggestAgainFollowsTheNameAgain() throws {
        var field = PictureField(name: "Read", picture: "🎸")
        field.startSuggesting()
        #expect(field.picture == "📖" && field.isSuggesting && field.offer == nil)
        type(" the news ", into: &field, after: "Read")
        #expect(field.picture == "📰")

        // When the words don't know, the model is asked, and again each time.
        var unknown = PictureField(name: "Zorp", picture: "🎸")
        unknown.startSuggesting()
        let first = try #require(unknown.ask)
        #expect(first.name == "Zorp" && unknown.picture == nil)
        unknown.answered(nil, to: first)
        unknown.choose("🎸")
        unknown.startSuggesting()
        #expect(unknown.ask != nil && unknown.ask != first)

        // With no name there's nothing to suggest yet.
        var empty = PictureField()
        empty.choose("🎸")
        empty.startSuggesting()
        #expect(empty.picture == nil && empty.ask == nil)
        #expect(empty.note?.words == "A picture is suggested from the name.")
    }

    // MARK: - An emoji at the start of the name

    /// What the name's field holds after each text is typed or pasted into it.
    func names(typing texts: [String], into field: inout PictureField) -> [String] {
        texts.map { field.nameChanged(to: $0) }
    }

    @Test func anEmojiTypedFirstGoesToThePlace() {
        var field = PictureField()
        let first = names(typing: ["🎸", "R", "Re", "Read "], into: &field)
        #expect(first == ["", "R", "Re", "Read "])
        #expect(field.picture == "🎸" && !field.isSuggesting && field.offer == .first)

        // Before a name that's there already, in a saved habit too, and pasted with one.
        var saved = PictureField(name: "Read", picture: "📖")
        let before = names(typing: ["🎸Read"], into: &saved)
        #expect(before == ["Read"] && saved.picture == "🎸")
        var pasted = PictureField()
        let withOne = names(typing: ["🧘🏽‍♀️ Sit still"], into: &pasted)
        #expect(withOne == ["Sit still"] && pasted.picture == "🧘🏽‍♀️")
    }

    @Test(arguments: ["Read 📖", "5 pushups", "#1", "* stretch", "© check"])
    func anythingElseStaysInTheName(_ text: String) {
        var field = PictureField()
        let name = names(typing: [text], into: &field)
        #expect(name == [text] && field.isSuggesting)
    }

    /// The second of two, and a saved name that's nothing but emoji, are part of the name already.
    @Test func anEmojiThatWasThereStaysUntilTheNameHasWords() {
        var two = PictureField()
        let practice = names(typing: ["🎸🎶 Practice", "🎶 Practice", "🎶 Practice more"], into: &two)
        #expect(practice == ["🎶 Practice", "🎶 Practice", "🎶 Practice more"])
        #expect(two.picture == "🎸")

        var only = PictureField(name: "🎸", picture: nil)
        #expect(only.saved(as: "🎸").picture == nil)
        let play = names(typing: ["🎸 ", "🎸 P"], into: &only)
        #expect(play == ["🎸 ", "P"])
        #expect(only.picture == "🎸")
    }

    // MARK: - Saving

    /// Whether or not the field was told of the name's changes, a save lifts the emoji once: into the picture, and out of
    /// the name.
    @Test(arguments: [
        ("📖 Read", "Read", "📖"), (" 📖Read ", "Read", "📖"), ("🎸🎶 Practice", "🎶 Practice", "🎸"),
        ("Read 📖", "Read 📖", "📖"), (" Meditate ", "Meditate", "🧘"), ("🎸", "", "🎸"), ("5 pushups", "5 pushups", "💪"),
    ])
    func aSaveLiftsAnEmojiFromTheName(typed: String, name: String, picture: String) {
        let untold = PictureField().saved(as: typed)
        #expect(untold.name == name && untold.picture == picture)

        var told = PictureField()
        let held = told.nameChanged(to: typed)
        let saved = told.saved(as: held)
        #expect(saved.name == name && saved.picture == picture)
    }

    /// Save is tapped with the last word still being typed.
    @Test func aSaveEndsTheLastWordAndDoesntWaitForTheModel() throws {
        var field = PictureField()
        type("Meditate", into: &field)
        #expect(field.picture == nil)
        #expect(field.saved(as: "Meditate").picture == "🧘")

        var unknown = PictureField()
        type("Zorp ", into: &unknown)
        #expect(unknown.saved(as: "Zorp").picture == nil)
        unknown.answered("🪀", to: try #require(unknown.ask))
        #expect(unknown.saved(as: "Zorp").picture == "🪀")
    }
}
