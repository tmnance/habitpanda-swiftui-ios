import Testing

@testable import HabitPandaSwiftUI

/// The pictures a name's words bring, on names as people write them.
@Suite struct PictureWordsTests {
    // MARK: - Real names

    /// Every name gets one of the pictures that fit it, and the few to choose from hold one too.
    @Test func realNamesGetAPictureThatFits() {
        var wrong: [String] = []
        for (name, fitting) in Self.names {
            guard case .one(let emoji) = PictureWords.match(name), fitting.contains(emoji) else {
                wrong.append("\(name): \(PictureWords.match(name))")
                continue
            }
            if !PictureWords.choices(for: name).contains(where: fitting.contains) {
                wrong.append("\(name): \(PictureWords.choices(for: name))")
            }
        }
        #expect(wrong.isEmpty)
        #expect(Self.names.count > 550)
    }

    /// A wrong picture is worse than none, so a name that says nothing the table knows gets nothing.
    @Test func aNameThatFitsNothingGetsNothing() {
        let found = Self.unknown.filter { PictureWords.match($0) != .nothing }
        #expect(found.isEmpty)
        // The phone's model may know what these mean.
        let misled = Self.misleading.split(separator: "\n").filter { PictureWords.match(String($0)) != .nothing }
        #expect(misled.isEmpty)
        #expect(PictureWords.match("") == .nothing)
        #expect(PictureWords.match("  ") == .nothing)
        #expect(PictureWords.match("読書") == .nothing)
    }

    /// A habit of not drinking, or of leaving something else behind, never shows it: not in the place, and not among the
    /// few to choose from. The phone's model isn't asked either, since it might.
    @Test(arguments: [
        "Stay sober", "No alcohol", "Dry January", "AA meeting", "AA mtg", "12-step meeting", "Alcohol-free week",
        "Don't drink", "No drinks after dinner", "Stop drinking on weekdays", "Drink less", "Max 2 drinks",
        "Cut back on drinking", "Only drink on weekends", "Skip the bar after work", "no booze on weeknights",
        "No beer",
        "Less wine", "Wine-free weekdays", "Two glasses of wine max", "Beer only on Fridays", "90 days clean",
        "No gambling", "Stop betting on games", "Stop binge eating", "Never text my ex",
    ])
    func whatIsLeftBehindIsNeverShown(_ name: String) {
        #expect(PictureWords.match(name) == .noPicture)
        let choices = PictureWords.choices(for: name)
        #expect(choices.count == PictureWords.choiceCount)
        #expect(Set(choices).isDisjoint(with: ["🍷", "🍺", "🍸", "🍻", "🍾", "🎲", "🃏", "🍽️", "💬"]))
    }

    /// The drink that's named is what the habit is about, whatever is said of drinking it.
    @Test(arguments: [
        ("Don't drink coffee after 2pm", "☕"), ("No drinking soda", "🥤"), ("Stop drinking energy drinks", "🥤"),
        ("Drink water not soda", "💧"), ("Stop eating sugar", "🍬"), ("No eating after 8", "⏳"),
    ])
    func theNamedDrinkWins(name: String, emoji: String) {
        #expect(PictureWords.match(name) == .one(emoji))
    }

    /// Short words with a second meaning, in the one the name has.
    @Test(arguments: [
        ("Save $20", "💰"), ("Invest in 401k", "💰"), ("Eat fish", "🐟"), ("Feed the fish", "🐠"),
        ("Check due date", "📅"), ("Date night", "❤️"), ("Free period study", "📚"), ("Track my period", "🩸"),
        ("Step on scale", "⚖️"), ("10k steps", "🚶"), ("Play scales", "🎵"), ("Pull weeds", "🌱"), ("Less weed", "🚭"),
        ("Clean up by 9", "🧹"), ("Up by 6", "🌅"), ("Catch up on email", "✉️"), ("Catch up with Sam", "🫂"),
        ("Ginger shot every morning", "🥤"), ("Flu shot", "💉"), ("Smoke a brisket", "🥩"), ("Quit smoking", "🚭"),
        ("French press", "☕"), ("Practice French", "🗣️"), ("Run the dishwasher", "🍽️"), ("Run outside", "🏃"),
    ])
    func aWordIsReadInItsOwnMeaning(name: String, emoji: String) {
        #expect(PictureWords.match(name) == .one(emoji))
    }

    // MARK: - How words weigh

    /// What's done gives way to what it's done to, and a word after "before", "with", and the like only says when.
    @Test(arguments: [
        ("Read", "📖"), ("Read the news", "📰"), ("Read before bed", "📖"), ("Bed before midnight", "🛏️"),
        ("Bike to work", "🚴"), ("Go to church", "⛪"), ("Walk the dog", "🐕"), ("Call the dentist", "📞"),
        ("Journal with coffee", "📓"), ("Coffee with a friend", "☕"),
    ])
    func whatTheNameIsAboutWins(name: String, emoji: String) {
        #expect(PictureWords.match(name) == .one(emoji))
    }

    @Test(arguments: ["Don't smoke", "Don’t smoke", "Quit smoking", "NO SMOKING", "Stop smoking!", "Smoke less"])
    func everyWayToSayNoIsRead(_ name: String) {
        #expect(PictureWords.match(name) == .one("🚭"))
    }

    @Test func accentsCaseAndPunctuationDontMatter() {
        #expect(PictureWords.match("CAFÉ!!") == PictureWords.match("cafe"))
        #expect(
            PictureWords.tokens(in: "Don't  skip: lunch & 5k, w/ Sam") == [
                "no", "no", "lunch", "and", "5k", "and", "with", "sam",
            ])
    }

    /// Two that fit as well as each other are the phone's model's to settle, unless the name lists them.
    @Test func aTieIsATieUnlessTheNameListsThem() {
        #expect(PictureWords.match("Floss teeth") == .tie(["🪥", "🦷"]))
        #expect(PictureWords.match("Shower and shave") == .one("🚿"))
        #expect(PictureWords.match("Shave and shower") == .one("🪒"))
    }

    @Test func aWordIsReadInItsOtherForms() {
        #expect(PictureWords.forms(of: "run").isSuperset(of: ["run", "runs", "running"]))
        #expect(PictureWords.forms(of: "study").isSuperset(of: ["studies", "studied", "studying"]))
        #expect(PictureWords.forms(of: "brush").contains("brushes"))
        #expect(PictureWords.forms(of: "bike").contains("biking"))
        // Never a different word.
        #expect(!PictureWords.forms(of: "car").contains("caring"))
        #expect(PictureWords.forms(of: "=fish") == ["fish"])
    }

    // MARK: - The few to choose from

    @Test func theFewStartWithTheNamesOwnAndAreAlwaysFour() {
        #expect(PictureWords.choices(for: "Water the plants") == ["🪴", "💧", "🌿", "☀️"])
        // The suggestion comes first.
        for (name, _) in Self.names {
            let choices = PictureWords.choices(for: name)
            #expect(choices.count == PictureWords.choiceCount && Set(choices).count == choices.count, "\(name)")
            if case .one(let emoji) = PictureWords.match(name) {
                #expect(choices.first == emoji, "\(name)")
            }
        }
        for name in Self.unknown + [""] {
            #expect(PictureWords.choices(for: name) == PictureWords.forAnyHabit)
        }
    }

    // MARK: - The table

    @Test func everyPictureInTheTableIsOneEmojiAndHasOneRow() {
        let rows = PictureWords.table
        for emoji in rows.compactMap(\.emoji) + rows.flatMap(\.more) + PictureWords.forAnyHabit {
            #expect(HabitPicture.only(in: emoji) == emoji, "\(emoji)")
        }
        #expect(Set(rows.map(\.emoji)).count == rows.count)
        #expect(rows.allSatisfy { row in !row.more.contains { $0 == row.emoji } })
    }

    // MARK: - The names

    /// A name, and every picture that fits it.
    static let names: [(name: String, fitting: [String])] = fitting.split(separator: "\n").map { line in
        let parts = line.split(separator: " | ")
        return (String(parts[0]), parts[1].split(separator: " ").map(String.init))
    }

    static let unknown = nothingKnown.split(separator: "\n").map(String.init)

    private static let fitting = """
        Drink water | 💧 🥤 🚰
        Drink 2L of water | 💧 🥤 🚰
        8 glasses of water | 💧 🥤 🚰
        Read before bed | 📖 📚
        Read 20 pages | 📖 📚
        Finish a chapter | 📖 📚
        Morning run | 🏃 👟
        Run 5k | 🏃 👟
        Couch to 5K | 🏃 👟
        Go for a jog | 🏃 👟
        10k steps | 🚶 👟 👣
        Walk after lunch | 🚶 👟 👣
        Evening walk | 🚶 👟 👣
        Lunch walk | 🚶 👟 👣
        After dinner walk | 🚶 👟 👣
        Walk the dog | 🐕 🐶 🦮 🐾
        Feed the cat | 🐈 🐱 🐾
        Clean the litter box | 🐈 🐱 🐾
        Take out the trash | 🗑️ 🚮
        Dishes before bed | 🍽️ 🧽
        Empty the dishwasher | 🍽️ 🧽
        Do the laundry | 🧺 👕
        Fold laundry | 🧺 👕
        Make the bed | 🛏️ 🛌
        Change the sheets | 🛏️ 🛌 🧺
        Take vitamins | 💊
        Take my meds | 💊
        Vitamin D | 💊 ☀️
        Creatine | 💊 💪 🥤
        Floss | 🪥 🦷
        Brush teeth twice | 🪥 🦷
        Wear retainer | 🪥 🦷 😁
        Skincare routine | 🧴 🧖 🧼
        Sunscreen | 🧴 ☀️
        Wash face | 🧼 🧴 🧖
        Cold shower | 🚿 🧊 🥶
        Stretch 10 min | 🤸 🧘
        Stretch after run | 🤸 🧘
        Foam roll | 🤸 🧘
        Yoga | 🧘 🧎
        Yoga with Adriene | 🧘 🧎
        Pilates | 🧘 🤸
        Meditate 10 minutes | 🧘 🪷
        Breathing exercises | 🌬️ 😮‍💨 🧘 🫁
        Journal | 📓 📔 ✍️ 📝
        Morning pages | 📓 ✍️ 📝 📔
        Gratitude list | 🙏 📝 😊
        Write 500 words | ✍️ 📝
        Work on novel | ✍️ 📝 📖
        Blog post | ✍️ 📝 💻
        Practice guitar | 🎸
        Guitar practice after dinner | 🎸
        Piano scales | 🎹
        Practice violin | 🎻
        Sing | 🎤 🎵 🎶
        Practice Spanish | 🗣️ 💬 🇪🇸 🇲🇽
        Duolingo | 🦉 💬 🗣️ 📚
        Learn Japanese | 🗣️ 💬 🇯🇵
        Study for the exam | 🎓 📚 ✏️ 📖
        Homework | 🎓 📚 ✏️ 📝
        Flashcards (Anki) | 🗂️ 🧠 🃏
        Math practice | 🔢 ➗ 🧮
        Deep work block | 🎯 💡 🧠 💻
        Focus time | 🎯 💡 🧠
        Two pomodoros | 🍅 🎯 ⏲️
        LeetCode | 💻 👨‍💻
        Code for 30 minutes | 💻 👨‍💻
        Inbox zero | ✉️ 📥 📧 📬
        Plan tomorrow | 📅 🗓️ 📝 ✅
        Review goals | 🎯
        Weekly review | 📅 🗓️ 🎯 📝 📋 ✅
        Track spending | 💰 💵 💸 🧾
        Check budget | 💰 💵 💸 📊
        Save $20 | 🐷 💰 💵
        No spend day | 💸 🏷️ 💰 🚫
        Pay bills | 🧾 💸 💵 💰
        No phone after 9 | 📵
        No phone in the bedroom | 📵
        No social media | 📵
        Less screen time | 📵 📱
        Less Instagram | 📵 📱
        No TV | 📺 📵
        Stop biting nails | 💅
        Don't bite nails | 💅
        No sugar after dinner | 🍬 🍭 🍫 🚫
        No snacks after 8 | 🍿 🍬 🍪 🍫 🚫
        No soda | 🥤 🚫
        Quit smoking | 🚭 🚬
        No vaping | 🚭 🚬
        No caffeine after noon | ☕ 🚫
        One coffee only | ☕
        Eat vegetables | 🥗 🥦 🥕
        Eat a salad | 🥗
        5 fruits and veggies | 🍎 🥗 🥦 🥕
        Eat breakfast | 🍳 🥣 🥞
        Pack lunch | 🥪 🍱
        Meal prep | 🍳 🍱 🥗
        Cook dinner at home | 🍳 🧑‍🍳 🥘 🍽️
        Protein shake | 🥤 🥚 🥛 💪
        Intermittent fasting | ⏳ ⏰ 🍽️
        Take the stairs | 🪜
        Bike to work | 🚴 🚲
        Swim laps | 🏊
        Gym | 🏋️ 💪
        Leg day | 🏋️ 🦵 💪
        Lift weights | 🏋️ 💪
        20 push-ups | 💪 🏋️
        Plank | 💪 🏋️
        Physical therapy exercises | 🩹 🤸 💪 🦵
        Therapy | 🛋️ 🗣️ 🧠
        Call mom | 📞 ☎️ 📱
        Call family | 📞 ☎️ 📱
        Text a friend | 🫂 💬 📱
        Date night | ❤️ 🌹 💑
        Play with the kids | 👨‍👩‍👧 🧸 👶
        Quality time with the kids | 👨‍👩‍👧 🧸 👶
        Bedtime story | 📖 📚
        Compliment someone | 🤝 😊 💬
        Volunteer | 🤝
        Pray | 🙏 🛐
        Read the Bible | 🙏 📖 ✝️ 🛐
        Go to church | ⛪ 🙏
        Go to bed by 10 | 🛏️ 🛌 😴 💤
        In bed by 11 | 🛏️ 🛌 😴 💤
        Sleep 8 hours | 😴 🛏️ 🛌 💤
        No screens before bed | 📵
        Wake up at 6 | 🌅 ⏰
        Up by 6 | 🌅 ⏰
        Get up without snoozing | 🌅 ⏰
        Nap | 😴 💤 🛌
        Morning sunlight | ☀️ 🌅
        Go outside | 🌳 🌲 ☀️
        Touch grass | 🌳 🌱 🌿
        Water the plants | 🪴 🌱 🌿
        Weed the garden | 🌱 🌿 🪴
        Mow the lawn | 🌱 🌿
        Tidy desk | 🧹
        Declutter 10 minutes | 🧹 📦
        Vacuum | 🧹
        Clean the kitchen | 🧹 🧽 🍽️
        Groceries | 🛒
        Sketch something | ✏️ 🎨
        Paint | 🎨 🖌️
        Take a photo | 📷 📸
        Knit | 🧶
        Listen to a podcast | 🎧 🎙️
        Wordle | 🧩
        Crossword | 🧩 ✏️
        Chess puzzle | ♟️ 🧩
        Weigh in | ⚖️
        Track calories | 🥗 🍎 📊 📝
        Take blood pressure | 🩺 ❤️
        Wind down | 🌙 😌
        Apply to jobs | 💼 📄
        Read the news less | 📰
        Weekend hike | 🥾 ⛰️
        Rock climbing | 🧗
        Tennis | 🎾
        Basketball | 🏀
        Golf swing practice | ⛳ 🏌️
        Dance class | 💃 🕺
        Back up photos | ☁️ 📷 💾
        Shave | 🪒
        Drink tea | 🍵 ☕ 🫖
        Feed the fish | 🐠 🐟
        Posture check | 🧍
        Eye drops | 👁️ 💧 👀
        walk 10k steps | 🚶 👟 👣
        Gym 4x a week | 🏋️ 💪
        20 min stretch before bed | 🤸 🧘 🙆
        drink 2L water | 💧 🚰 🥤 🫗
        morning jog w/ Dana | 🏃 👟
        pushups!! | 💪 🏋️ 🤸
        Take vitamins with breakfast | 💊
        PT for my left knee | 🦵 🩺 🤸 🏋️ 💪 🩹
        in bed by 10pm | 🛏️ 😴 💤 🛌
        blood pressure pill | 💊 🩺 ❤️
        No phone in bed | 📵 📱
        check blood sugar before meals | 🩸 🩺 💉
        30 min on the peloton | 🚴 🚲
        swim laps at the Y | 🏊 🥽
        less takeout | 🥡 🍔 🍟 🍕
        practice piano | 🎹
        morning prayer | 🙏 📿 🛐
        pickleball tues + thurs | 🏓 🎾
        shoot hoops after work | 🏀 ⛹️
        Weigh in Monday AM | ⚖️
        eat a veggie w/ dinner | 🥦 🥗 🥕 🥬
        Do dishes before bed | 🍽️ 🧽 🧼 🫧
        Brush teeth AM & PM | 🪥 🦷
        no smoking | 🚭 🚬 🚫
        Stop vaping | 🚭 💨 🚬 🚫
        stand up every hour | 🧍 ⏰ ⏱️ 🪑
        No snacking after 8pm | 🍿 🍪 🥨 🍫 🚫
        skincare am/pm | 🧴 🧖 💆 ✨
        plank 2 min | 💪 🏋️ 🤸 🧘
        wear retainer at night | 🦷 😁
        take out trash + recycling | 🗑️ ♻️
        long hike on saturdays | 🥾 ⛰️ 🏔️ 🌲
        meal prep sunday | 🍱 🥗 🍲 🍳 🧑‍🍳 🥘
        BJJ class | 🥋 🤼
        Cook at home instead of ordering | 🍳 🧑‍🍳 👩‍🍳 👨‍🍳 🥘 🍲
        only 1 coffee before noon | ☕
        Laundry | 🧺 👕 🫧
        protein shake after lifting | 🥤 🥛 💪
        put $5 in savings | 🐷 💰 💵 🏦
        5 servings fruit n veg | 🍎 🥗 🥦 🥕 🍓 🍌
        wipe down the counters | 🧽 🧼 🧴 🫧 ✨
        no sweets during Lent | 🍬 🍭 🍰 🍩 🍫 🚫
        actually eat breakfast | 🍳 🥣 🥞 🥐 🥯
        up at 6, no snooze | ⏰ 🌅 ☀️
        8 hrs sleep | 😴 💤 🛌 🛏️
        10 minute tidy | 🧹 🧺 ✨ 🏠
        CPAP all night | 😴 💤 😷 🌬️ 🫁
        melatonin | 💊 😴 💤 🌙
        less tiktok | 📱 📵
        screen time under 3 hrs | 📱 📵 ⏳ ⏱️
        No doomscrolling before 9am | 📵 📱
        delete 10 old photos | 📷 📸 🖼️ 🗑️
        only one episode per night | 📺
        no video games on school nights | 🎮 🕹️ 🚫
        scoop litter box | 🐈 🐱 💩 🧹
        check bank acct | 🏦 💳 💰 💵
        scrub bathroom fri | 🚽 🧽 🛁 🧼 🚿 🫧
        vacuum upstairs | 🧹
        pay off credit card | 💳
        change sheets every other week | 🛏️
        sort the mail | 📬 ✉️ 📫 📨 📮
        check tire pressure | 🛞 🚗 🔧
        swap HVAC filter | 🌬️ 🔧 🛠️ 🏠
        No Amazon! | 📦 🛒 🛍️ 🚫 💸
        shovel the driveway | ❄️ ☃️ ⛄ 🌨️
        iron work shirts | 👔 👕 👚
        log expenses | 🧾 💸 📝 💰 📊 💵
        budget check-in w/ Mike | 💰 📊 💵 🧮 💸
        plan tomorrow before leaving office | 📝 🗓️ 📅 📋 ✅
        submit timesheet | ⏱️ 🕒 📝 🗓️ ⏰
        1 cold call before lunch | 📞 ☎️ 📱
        apply to 2 jobs | 💼 📄 📝
        Post on LinkedIn | 💼 📣 💻 📱
        2 hrs deep work | 🧠 💻 🎯 ⏳
        30 min Spanish | 🇪🇸 🇲🇽 🗣️ 💬 📚
        study for the LSAT | 📚 📖 ⚖️ ✏️ 📝
        homework before xbox | 📚 ✏️ 📝 🎒 📖
        one Khan Academy lesson | 🎓 📚 🧮 💻
        guitar 15 min | 🎸
        vocal warmups | 🎤 🗣️ 🎶 🎵
        violin scales | 🎻
        Text a friend just because | 💬 📱 🫂 🤝
        read to the kids at bedtime | 📖 📚 🧒 👧
        facetime grandma on sundays | 👵 📱 🤳 📞
        school pickup by 3:15 | 🚗 🎒 🏫 🚸 🧒
        tell my wife one thing I appreciate | ❤️ 🥰 💕 💑 💐 💌
        Bible chapter w/ coffee | 📖 ✝️ 🙏 📚
        Mass on Sunday | ⛪ ✝️ 🙏
        all 5 salah on time | 🕌 🙏 📿 ☪️ 🤲 🛐
        light shabbat candles | 🕯️ ✡️
        clean chicken coop | 🐔 🐓 🧹
        knit a few rows | 🧶
        chess puzzles | ♟️ 🧩
        NYT crossword | 📰 🧩 ✏️ 🔤
        garden for 30 min | 🌱 🪴 🌻 🧑‍🌾 🌷
        work on my novel | ✍️ 📝 📖 ⌨️ 📚
        go fishing | 🎣 🐟
        wear sunscreen | 🧴 ☀️ 🌞 😎
        meditate 10 min | 🧘
        therapy homework | 🛋️ 🧠 💬 📝
        journal before sleep | 📓 📔 ✍️ 📝
        quit biting my nails | 💅 ✋ 🤚
        sunlight first thing | ☀️ 🌞 🌅 🌤️
        3 things im grateful for | 🙏 📝 📓 ✨ 💛
        no swearing | 🤬 🤐 🚫
        Track my period | 🩸 📅
        Free period study | 📚 📖
        Log period symptoms | 🩸 📓 📝
        Period underwear | 🩸
        Check due date | 📅 🗓️
        Library books due | 📖 📚
        Rent due | 🧾 🏠 💰
        Free throws | 🏀
        Free write | ✍️ 📝
        Sugar-free day | 🍬
        Caffeine free | ☕
        Gluten free | 🍞
        Stress-free morning | 😌
        Step on scale | ⚖️
        Step count | 🚶 👟
        Step aerobics | 👟 🏋️ 💃 🤸 🚶
        Call my stepdad | 📞
        Step outside | 🌳 🌲 ☀️ 🚶
        Play scales | 🎵 🎹 🎸 🎶 🎼
        Scale the business | 💼 📈
        Clean the fish scales | 🐟
        Date with my wife | ❤️ 🌹 💑
        Update resume | 💼 📄
        Coffee date | ☕ ❤️
        Check the mail | ✉️ 📬 📫
        Check email twice | ✉️ 📧
        Write a check | 💵 🧾 💰 ✍️ 💳
        Check moles | 🩺 🧴 🔍
        Check homework | 📚 ✏️ 📝
        Check on the baby | 👶 🍼 👨‍👩‍👧
        Cold call 5 leads | 📞 ☎️
        Call it a night | 🌙 😴 🛏️ 🛌
        On call shift | 📞 💼 🩺 📟 📱
        Conference call | 📞 💼 💻
        Return calls | 📞
        Light stretching | 🤸 🧘
        Light a candle | 🕯️
        Lights off at 10 | 🌙 😴 🛏️
        Light reading | 📖 📚
        Change light bulbs | 💡
        Light therapy lamp | 💡 ☀️
        Traffic light patience | 😌 🚗 🚦
        Dry brushing | 🧴 🧖 🛁 💆 🧼
        Dry clean suit | 👔 👕 🧺
        Dry the dishes | 🍽️
        Blow dry hair | 💇
        Dry shampoo | 💇 🧴
        Dry skin cream | 🧴
        Hang clothes to dry | 🧺 👕
        Clean eating | 🥗 🥦
        Clean my glasses | 👓 🧽 👁️
        Clean language | 🤐 🤬 🙊
        Clean out email | ✉️ 📧 📥
        Clean the car | 🚗 🧽
        Clean shave | 🪒
        Clean retainer | 🦷 🪥
        Flu shot | 💉
        Allergy shots | 💉
        100 shots at the rink | 🏒
        Practice jump shots | 🏀
        B12 shot | 💉
        Pot of coffee | ☕
        Water the pots | 🪴 🌱
        Pottery class | 🎨 🏺
        Clean pots and pans | 🍽️ 🧽 🍳
        Joint exercises | 🩹 🏋️ 🤸
        Joint supplement | 💊
        Joint account check | 🏦 💰 💵
        Less weed | 🚭
        Pull weeds | 🌱 🌿
        Quit weed | 🚭
        Smoke less weed | 🚭 🚬
        Weed out old clothes | 👕 🧺
        Pill organizer | 💊
        Take the pill | 💊
        Give dog his pill | 🐕 🐶 💊
        No pills | none 💊
        Pillow case wash | 🧺 🛏️
        Bed by eleven | 🛏️ 😴 🛌
        Weed the flower beds | 🌱 🌻 🌷 🌸
        Build raised garden bed | 🌱 🛠️ 🔨
        No food in bed | 🛏️ 🍽️ 🍿 🚫
        Read in bed | 📖 📚
        Dog off the bed | 🐕 🛏️ 🐶
        Cut carbs | 🍞 🥗
        Cut the grass | 🌱 🌿
        Cut my nails | 💅
        Cut hair | 💇
        Cut back on sugar | 🍬
        Cut spending | 💰 💸
        Cut down on soda | 🥤
        Cut screen time | 📵
        Cut fabric for quilt | 🧶 🧵 ✂️ 🪡
        Wear glasses | 👓 👁️
        Sunglasses on | 🕶️ 😎 ☀️
        Recycle glass bottles | ♻️ 🗑️
        Wash baby bottles | 🍼
        Pay water bill | 🧾 💧
        Fix water heater | 🛠️ 🔧
        Charge Apple Watch | 🔋 ⌚ 🔌
        Sweet potato for lunch | 🍠 🥪 🍱
        Crunch the numbers | 🔢 📊 🧮
        Run errands | 🛒
        Run the dishwasher | 🍽️
        Run the numbers | 🔢 📊 🧮 💰
        Run a bath | 🛁
        Run the team meeting | 💼
        Movie marathon | 🎬 🍿
        Train the puppy | 🐕 🐶
        Take the train | 🚆 🚂 🚇
        Lift my mood | 🙂 😊
        Clean the pool | 🏊 🧹 🧽
        Pool table practice | 🎱
        Surf the web less | 📵 💻 📱
        Boxing up old clothes | 📦 👕 👗
        Read balance sheet | 📊 💰 📖
        Cheat sheet for exam | 📚 📝
        Leave work early | 💼
        Pay early | 🧾 💵 💸
        Med school apps | 📚 🩺 🎓
        Tablet time for kids | 📵 👨‍👩‍👧 📱
        Pay a compliment | 🤝 😊 💬
        Daily stand-up | 💼 🗣️
        Standing desk | 🧍 🖥️
        Sleep hygiene | 😴 🛌 🌙
        Baby shower gift | 🎁 👶 🍼
        Wash the car | 🚗 🧽 🧼
        Wash hair | 💇 🧴 🚿
        Brain dump | 📓 📝 🧠
        Muscle mass | 💪 🏋️
        Mass email | ✉️ 📧
        Book flights | ✈️
        Book club | 📖 📚
        Book dentist | 🦷 📅
        One word a day | 📖 🗣️ 📝 ✍️ 📚
        Eye exam | 👁️ 👓 👀
        Breast exam | 🩺 ❤️ 🎗️
        Golf course | ⛳
        Greek yogurt | 🥣 🥛 🍓
        French press | ☕
        French fries only Friday | 🍟
        Polish shoes | 👟 👞 🥾 🧽
        Polish my nails | 💅
        Latin dance | 💃
        Eat Chinese food less | 🥡 🍜
        Target run | 🛒 🛍️ 🎯
        Performance review | 💼 📝 📋
        Code review | 💻
        Dress code | 👔 👕
        Apply sunscreen | 🧴 ☀️
        Apply lotion | 🧴
        Resume running | 🏃 👟
        Resume reading | 📖 📚
        Iron pills | 💊
        Trash talk less | 🤐 🤬 🙊
        Coffee shop work | ☕ 💼 💻
        Lock in | 🎯 none
        Lock the doors | 🔒 🔑
        Donate to food bank | 🤝 🍽️ 🥫 💛
        Buy flowers for wife | 💐 🌹 ❤️ 🌷 🌸
        Buy groceries | 🛒
        Spend time with family | 👨‍👩‍👧
        Spend time outside | 🌳
        Save articles to read | 📖 📚 🔖
        Save water | 💧
        Save the receipts | 🧾
        Stock the fridge | 🛒 🥗
        Call Bill | 📞
        Google Drive cleanup | ☁️ 💾 📁 🗂️ 🧹 💻
        Grow my business | 💼 📈
        Eat prunes | 🍎 🍇 🍑 none
        Family tree research | 🌳 👨‍👩‍👧 🔬
        Pick up litter | 🗑️ 🌳 🌍 🚮
        Eat chicken and rice | 🍗 🍚 🍽️
        Baby aspirin | 💊
        Listen to my wife | ❤️ 👂 🎧
        Cover letter | 💼 📄 ✉️ 📝
        Report card signed | 🎒 📝 🏫 📚
        Cancer screening | 🩺 🎗️
        Skin cancer screening | 🩺 🧴 🎗️
        Stream on Twitch | 🎮 🎥 💻 📺
        Play outside with kids | 🌳 👨‍👩‍👧 🧸
        Play the piano | 🎹
        Record podcast | 🎙️ 🎧
        Speech therapy | 🗣️ 🛋️ 💬 🎤
        Draw a bath | 🛁
        Paint my nails | 💅
        Paint the fence | 🎨 🖌️ 🏠 🛠️
        Color my hair | 💇
        Craft beer night | 🍺 🍻
        Hang out laundry | 🧺
        Pack gym bag | 🏋️ 🎒
        Pack a suitcase | 🧳 ✈️
        Meal delivery | 🍽️ 🥡 🍱
        Order dog food | 🐕 🐶 🛒
        Food log | 🍽️ 📓 📝 🥗
        Skip dessert | 🍬 🍰 🍭 🍦
        Go to the bank | 🏦
        Blood bank donation | 🩸
        Donate blood | 🩸
        Hit protein goal | 🥚 🥩 🍗 💪
        Goal keeper drills | ⚽ 🥅
        Watch the kids | 👨‍👩‍👧
        Watch the game | 🏈 📺 🏀 ⚽ ⚾
        Watch sunset | 🌅 🌇 ☀️
        Get up and move | 🚶 🏃 💃 🤸 🌅
        Wine tasting | 🍷
        Green tea not coffee | 🍵
        Cook Sunday roast | 🍳 🥩 🍖 🥘
        Roast coffee beans | ☕
        Clean coffee maker | ☕ 🧽
        Ice my knee | 🧊 🩹
        Ice cream only on Sunday | 🍦
        Call on Sun | 📞
        Save for Japan trip | ✈️ 💰 🇯🇵 🗾 🐷 🧳
        Swim 40 laps | 🏊 🌊
        Log my period | 🩸 🗓️ 📅 📝
        Budget review (1st of month) | 💰 📊 🧾 💵 📒
        Date night Fridays | 🌹 ❤️ 💑 🥂 🍷 🕯️
        Draw a bath & unwind | 🛁 🫧 🕯️ 😌
        tkae meds | 💊
        Walk along the river bank | 🚶 🏞️ 👟 🌊
        No streaming on school nights | 🚫 📺 📵
        Lunch in the park | 🌳 🥪 🏞️ 🧺 🍱
        Clean and jerk practice | 🏋️ 💪
        Stop interrupting people | 🤐 🤫 👂 ✋
        Limit TV to 1 hr | 📺 ⏳ ⏱️
        Pay off the card | 💳 💸 💰 💵
        floss b4 bed | 🦷 🪥 🧵
        Study for the bar | ⚖️ 📚 📖 📝
        stretching | 🤸 🧘 🙆
        Duolingo 1 lesson | 🦉 🗣️ 🌍 📱 📚
        Update the books for the shop | 📒 🧾 📊 🧮 💰
        Send a birthday card | 🎂 💌 ✉️ 🎉 📮
        Refill Biscuit's water bowl | 💧 🐶 🐱 🐾 🐕
        drink watter | 💧 🚰 🥛
        Call it a night by 11 | 🌙 😴 🛌 🛏️ 💤
        Allergy shot | 💉 🤧 🌼
        block social apps til noon | 📵 🚫 🔒
        Train for the half | 🏃 👟 🏅
        vit D + magnesium | 💊 ☀️
        Journaling before coffee | 📓 ✍️ 📝 📔
        Mist the plants | 🪴 🌿 🌱 💦 💧
        Salute the sun x5 | 🧘 ☀️ 🌞 🌅
        Cook at home M-Th | 🍳 🧑‍🍳 🥘 🍲 🍽️
        Free throws x50 | 🏀 ⛹️ 🎯
        eat more VEGGIES | 🥦 🥗 🥕 🥬
        Stop doomscrolling | 📵 🚫 📱
        Run the dryer & fold | 🧺 👕 👚 🧦
        Weed the veggie beds | 🌱 🧑‍🌾 🥕 🌿 🪴
        Plant based Mondays | 🥗 🥦 🌱 🥬 🥕
        Code 1hr | 💻 🧑‍💻 ⌨️
        laundry sun | 🧺 👕 🧼 👚
        Vacuum downstairs | 🧹 ✨ 🧼
        10 pages | 📖 📚
        Pay the water bill | 💧 🧾 💸 💳 💵 🚰
        Cut out soda | 🚫 🥤
        meal prep Sundays | 🍱 🥗 🍲 🧑‍🍳 🍳
        Check joint account | 🏦 💰 💳 💵 🧾
        Light dinner | 🥗 🍽️ 🥣 🍲
        French press, not drive-thru | ☕
        BRUSH TEETH | 🪥 🦷 😁
        quit vaping | 🚭 🚫 💨
        Lift M/W/F | 🏋️ 💪
        french vocab (15 words) | 🇫🇷 📚 🗣️ 🥖
        No-spend day | 🚫 💸 💳 💰 🛍️ 🐷
        Donate at the blood bank | 🩸 💉
        Book the dentist | 🦷 📅 🗓️ 📞
        Train the puppy 5 min | 🐶 🐕 🦮 🐾 🦴
        Spring cleaning, one drawer | 🧹 🧽 ✨ 🧼 🗄️
        Sunscreen!! | 🧴 ☀️ 😎
        Yoga (Tue/Thu) | 🧘 🤸
        Practise guitar | 🎸 🎵 🎶
        Get one good shot a day (photo) | 📷 📸 🖼️
        Give Rosa a lift to church | 🚗 🚙 ⛪
        Meditate | 🧘 🧠 😌 🕉️
        pushups 50 | 💪 🏋️ 🤸
        Band practice | 🎸 🥁 🎶 🎵 🎤
        Avoid news after 9 | 📵 📰 🗞️ 🚫
        Read 20 min | 📖 📚
        Face my inbox | 📧 📥 ✉️ 📨
        Read on the train | 📖 📚 🚆 🚊
        Call Bill back | 📞 📱 ☎️ 📲
        BJJ open mat, 3 rolls | 🥋 🤼
        Tap water only | 🚰 💧
        Lights out 10:30 | 🌙 😴 🛌 💤 🛏️ 💡
        Run errands on Sat | 🛒 📋 🚗 🛍️ ✅
        Weed-free week | 🚫 🚭 🌿 🍃
        Chess puzzles x5 | ♟️ 🧩 🧠
        Golf course, 9 holes | ⛳ 🏌️
        Gratitude x3 | 🙏 📝 ✨ 💛 📓
        Eat clean | 🥗 🥦 🍎 🥑 🥬
        Take out trash Wed nite | 🗑️ 🚮
        Light therapy lamp 20 min | 💡 ☀️ 🔆 🌞
        Walk through tmrw's agenda | 📋 🗓️ 📅 📝
        eat an apple | 🍎 🍏
        Park farther from the door | 🚶 🅿️ 🚗 👣
        Step on the scale | ⚖️
        Wear my glasses at the screen | 👓 🤓
        Tie flies for fishing | 🎣 🪝 🧵
        Tennis match Thurs | 🎾
        Clean the fish tank | 🐠 🐟 🫧 🧽
        Wash car every other Sat | 🚗 🧼 🧽 🫧 🚙
        Cold plunge | 🧊 🥶 🛁 ❄️
        Foam roll legs | 🦵 💆 🧘 🤸
        No biting nails | 💅 🚫 ✋
        Give credit where it's due | 👏 🙌 🤝 🙏 💬
        Press shirts Sunday | 👔 👕 🧺
        excercise 30 mins | 🏋️ 💪 🏃 🤸
        monthly breast self-check | 🎀 🩺 🔍 🗓️
        Potty training w/ Milo | 🚽 🧻 👶 🐶
        Pull-up bar hangs | 💪 🤸 🧗 🏋️
        pack lunch for tmrw | 🥪 🍱 🥗
        Up at 6am | ⏰ 🌅 ☀️ 🌄
        Back up the laptop | 💾 💻 ☁️ 🗄️
        One pot dinner night | 🍲 🥘 🍳 🍽️
        Joint mobility flow | 🤸 🧘 🦵 🦴
        Call my stepmom | 📞 📱 ☎️ ❤️ 👩
        Submit time sheet Fri | 🕒 📝 📋 ⏱️ 🧾
        Dry brushing before shower | 🧖 🚿 🧴 🛁 ✨
        less sugar | 🚫 🍬 🍭 🍩 📉 🍰
        shower | 🚿 🛁 🧼
        Sheet music sight reading | 🎼 🎵 🎹 🎶 🎻
        Sunday mass | ⛪ ✝️ 🙏
        Take tablet w/ food | 💊 🍽️
        Scales on the piano 15 min | 🎹 🎼 🎵 🎶
        Max 2 coffees | ☕ 📉
        8 glasses | 💧 🥛 🚰
        Run payroll | 💵 💰 💸 🧾
        """

    /// Names that mean something the table doesn't know, many with a word that would bring something else: "Pay
    /// attention" isn't about money.
    private static let misleading = """
        Next steps for project
        Descale the kettle
        Set a date for the wedding
        Check in with mom
        Check oil
        Take a headshot
        Cut out paper snowflakes
        Cut the cord on cable
        Excel macros
        Apple Watch rings
        Walk through slides
        Test smoke alarm
        Pay attention
        Update contacts in phone
        Watch meteor shower
        Soak beans
        Face my fears
        Patient charts
        Couch potato no more
        Happy hour
        Update landing page
        Draft fantasy team
        Body language
        Block ads
        Avoid seed oils
        RSS feed zero
        Game day prep
        Dice onions
        Big picture thinking
        Wind chimes
        Ship three PRs
        Roll coins
        De-pill the sweaters
        Check what's due this week
        Match the socks
        Head out the door by 7:45
        Toastmasters
        Kumon w/ Ava
        Hearts w/ Nana
        Squash one bug a day (work)
        Tap class
        En pointe work
        100 pitches off the mound
        Jam with Theo on Sundays
        Cut down on pot
        Tablet off after dinner
        Catch some waves
        Wax the board
        Close all rings
        Break in the new boots
        Practice pitching the tent
        ASL: 3 new signs
        """

    private static let nothingKnown = """
        Password audit
        Day 12
        Zzzq
        Be better
        No excuses
        Phase 2
        The thing
        Routine
        Do it
        Monk mode
        Win the day
        75 Hard
        Show up
        Operation 44
        Project K
        Rule #3
        XYZ
        the usual
        q3 stuff
        the one Sam told me about
        Protocol B
        round two stuff
        zorp
        do the other one
        bloop
        Tier 1 only
        non negotiables
        asdfgh
        TBD
        Trial period ends
        Baby steps
        Call in sick less
        Clean energy
        Shoot my shot
        No pot
        Quit pot
        No joints
        Core values
        Face the day
        Say sorry first
        TBD
        IYKYK
        thing
        Habit 3
        asdf
        Project X
        same as last wk
        phase two
        that one we talked about
        the usual
        Do it
        ???
        new one
        """
}
