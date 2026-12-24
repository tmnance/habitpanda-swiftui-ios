import Foundation

/// The pictures a habit's name brings by its words alone, at once and with nothing asked of the phone's own model: the
/// table is at the end. English only; a name in another language finds nothing here.
nonisolated enum PictureWords {
    /// What a name's words say.
    enum Match: Equatable {
        /// One picture fits best.
        case one(String)
        /// Two or more fit as well as each other, in the table's order.
        case tie([String])
        /// It's about something no picture fits, such as not drinking, so none is suggested by anyone.
        case noPicture
        /// They say nothing the table knows.
        case nothing
    }

    /// How many the row under the name shows.
    static let choiceCount = 4

    static func match(_ name: String) -> Match {
        let tokens = tokens(in: name)
        return match(tokens, bringing: ranked(tokens))
    }

    private static func match(_ tokens: [String], bringing brought: [Ranked]) -> Match {
        guard let best = brought.first else { return .nothing }
        let level = brought.prefix { $0.score == best.score }
        let emoji = level.compactMap(\.row.emoji)
        guard emoji.count == level.count else { return .noPicture }
        guard emoji.count > 1 else { return .one(emoji[0]) }
        // "Shower and shave": either would do, so the one named first.
        if let first = level.min(by: { $0.place < $1.place })?.place, let last = level.map(\.place).max(),
            let named = level.first(where: { $0.place == first })?.row.emoji, tokens[first..<last].contains("and")
        {
            return .one(named)
        }
        return .tie(emoji)
    }

    /// The emoji to offer for a name, the likeliest first: the ones its words bring, then ones like them, then a few
    /// that fit any habit. Always `count` of them, each once.
    static func choices(for name: String, count: Int = choiceCount) -> [String] {
        let tokens = tokens(in: name)
        let brought = ranked(tokens)
        var all = brought.compactMap(\.row.emoji) + brought.flatMap(\.row.more)
        switch match(tokens, bringing: brought) {
        case .one(let emoji): all.insert(emoji, at: 0)
        // Not what it's about giving up.
        case .noPicture: all = brought.filter { $0.row.emoji == nil }.flatMap(\.row.more)
        case .tie, .nothing: break
        }
        all += forAnyHabit
        var seen: Set<String> = []
        return Array(all.filter { seen.insert($0).inserted }.prefix(count))
    }

    // MARK: - Reading a name

    /// What a word is worth. One that comes after "before", "with", and the like says when or where, not what:
    /// "Read before bed" is about reading.
    private enum Worth {
        static let word = 10
        /// A word that only hints: "evening", "drink".
        static let hint = 3
        /// What's done, which gives way to what it's done to or with: "Read the news", "Write code".
        static let deed = 6
        /// What's done, whoever or whatever it's with: "Call family".
        static let act = 15
        static func aside(_ worth: Int) -> Int { worth * 2 / 5 }
    }

    /// A row the name brings, how much for, and where in the name its first word is.
    private struct Ranked {
        let row: Row
        let score: Int
        let place: Int
    }

    /// The rows a name's words bring, best first, and in the table's order when level.
    private static func ranked(_ tokens: [String]) -> [Ranked] {
        var tokens = tokens
        for phrase in index.readOtherwise {
            for place in places(of: phrase, in: tokens) ?? [] { tokens[place] = "" }
        }
        let asides = asides(in: tokens)
        // For each row, the most each word is worth to it.
        var worths: [Int: [Int: Int]] = [:]
        func note(_ row: Int, _ place: Int, _ worth: Int) {
            let worth = asides.contains(place) ? Worth.aside(worth) : worth
            worths[row, default: [:]][place] = max(worths[row]?[place] ?? 0, worth)
        }
        for (place, token) in tokens.enumerated() {
            for (row, worth) in index.words[token] ?? [] { note(row, place, worth) }
        }
        for phrase in index.phrases {
            guard let places = places(of: phrase.parts, in: tokens), !phrase.isFirst || places[0] == 0 else { continue }
            let each = places.contains(where: asides.contains) ? Worth.aside(phrase.worth) : phrase.worth
            for place in places {
                // One more than the same words apart, so the phrase wins.
                let worth = each + (place == places[0] ? 1 : 0)
                worths[phrase.row, default: [:]][place] = max(worths[phrase.row]?[place] ?? 0, worth)
            }
        }
        return worths.map { row, places in
            (row, Ranked(row: table[row], score: places.values.reduce(0, +), place: places.keys.min() ?? 0))
        }
        // A hint in an aside says too little to go by.
        .filter { $0.1.score >= Worth.hint }
        .sorted { ($1.1.score, $0.0) < ($0.1.score, $1.0) }
        .map(\.1)
    }

    /// Lowercase words without accents or apostrophes, "dont" for "Don't". Every way to say no is "no", and "&" is
    /// "and". A number alone is left out, but "5k" isn't one.
    static func tokens(in name: String) -> [String] {
        name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacing(/['’]/, with: "")
            .replacing(/\bw\/o\b/, with: "without")
            .replacing(/\bw\//, with: "with ")
            .replacing(/\bb4\b/, with: "before")
            .replacing(/[&+\/,]/, with: " and ")
            .split { !$0.isLetter && !$0.isNumber }
            .filter { !$0.allSatisfy(\.isNumber) }
            .map { noes.contains(String($0)) ? "no" : $0 == "n" ? "and" : String($0) }
    }

    private static let noes: Set = [
        "no", "not", "dont", "stop", "quit", "quitting", "less", "fewer", "limit", "avoid", "without", "skip", "never",
        "reduce", "minimize", "max", "maximum",
    ]
    /// The words after which the next one the table knows says when, where, or with whom.
    private static let asideMarkers: Set = [
        "before", "after", "at", "in", "by", "with", "during", "until", "till", "til", "while", "from", "than",
        "instead",
    ]
    /// The same, once the name has said what: "Bike to work", but not "Go to church".
    private static let laterAsideMarkers: Set = ["to", "for", "on"]

    /// The places of the words that are an aside: from the one after its marker through the first the table knows.
    private static func asides(in tokens: [String]) -> Set<Int> {
        var asides: Set<Int> = []
        var isAside = false
        var hasSaidWhat = false
        for (place, token) in tokens.enumerated() {
            if asideMarkers.contains(token) || (hasSaidWhat && laterAsideMarkers.contains(token)) {
                isAside = true
                continue
            }
            if isAside { asides.insert(place) }
            if index.words[token] != nil {
                isAside = false
                hasSaidWhat = true
            }
        }
        return asides
    }

    /// Where a phrase's words are in a name, in order with at most two others between one and the next.
    private static func places(of parts: [Set<String>], in tokens: [String]) -> [Int]? {
        func rest(_ parts: ArraySlice<Set<String>>, after place: Int) -> [Int]? {
            guard let part = parts.first else { return [] }
            for next in tokens.indices.dropFirst(place + 1).prefix(3) where part.contains(tokens[next]) {
                if let more = rest(parts.dropFirst(), after: next) { return [next] + more }
            }
            return nil
        }
        for start in tokens.indices where parts[0].contains(tokens[start]) {
            if let more = rest(parts.dropFirst(), after: start) { return [start] + more }
        }
        return nil
    }

    // MARK: - The table, ready to look words up in

    struct Row {
        /// Nil for what no picture fits.
        let emoji: String?
        /// Emoji like it, offered when the name brings few.
        let more: [String]
        /// As the table writes them.
        fileprivate let words: [Substring]
    }

    private struct Index {
        /// Each word, in every form, with the rows it brings and what it's worth to each.
        var words: [String: [(row: Int, worth: Int)]] = [:]
        /// Each phrase's words, in every form, and whether it counts only at the start of a name.
        var phrases: [(row: Int, worth: Int, isFirst: Bool, parts: [Set<String>])] = []
        /// Each phrase that means something else than its words.
        var readOtherwise: [[Set<String>]] = []
    }

    private static let index: Index = {
        func parts(_ phrase: Substring) -> [Set<String>] {
            phrase.split(separator: "+").map { forms(of: String($0)) }
        }
        var index = Index()
        index.readOtherwise = readOtherwise.split(whereSeparator: \.isWhitespace).map(parts)
        for (row, entry) in table.enumerated() {
            for word in entry.words {
                let worth =
                    switch word.first {
                    case "~": Worth.hint
                    case "*": Worth.deed
                    case "!": Worth.act
                    default: Worth.word
                    }
                let parts = parts(word.drop { "~*!^".contains($0) })
                if parts.count > 1 {
                    index.phrases.append((row, worth, word.hasPrefix("^"), parts))
                } else {
                    for form in parts[0] { index.words[form, default: []].append((row, worth)) }
                }
            }
        }
        return index
    }()

    /// A word and what it turns into in a name: "run", "runs", and "running". One written with "=" is only itself.
    static func forms(of word: String) -> Set<String> {
        guard !word.hasPrefix("=") else { return [String(word.dropFirst())] }
        guard word.count > 2, let last = word.last else { return [word, word + "s"] }
        let letters = Array(word)
        func isVowel(_ letter: Character) -> Bool { "aeiou".contains(letter) }
        let before = letters[letters.count - 2]
        var forms: Set = [word]

        if last == "y", !isVowel(before) {
            forms.formUnion([word.dropLast() + "ies", word.dropLast() + "ied", word + "ing"])
            return forms
        }
        let hisses = ["s", "x", "z", "ch", "sh"].contains { word.hasSuffix($0) }
        forms.insert(word + (hisses ? "es" : "s"))
        if last == "e" {
            forms.formUnion([word + "d", before == "e" ? word + "ing" : word.dropLast() + "ing"])
        } else {
            // A short word doubles its last letter: "jogging", and never "caring" for "car".
            let doubles =
                !isVowel(last) && !"wxy".contains(last) && isVowel(before) && !isVowel(letters[letters.count - 3])
                && letters.filter(isVowel).count == 1
            let stem = doubles ? word + String(last) : word
            forms.formUnion([stem + "ing", stem + "ed"])
        }
        return forms
    }

    /// Offered for a name that brings nothing, and to fill a row its words don't.
    static let forAnyHabit = ["🎯", "🌱", "☀️", "💪"]

    /// Each row is its emoji, others like it, and the words that bring it, in one form ("run" is "running" too). "+"
    /// joins words that say it only together, in that order, and "no" is any way to say no. "=" is a word in that form
    /// alone. What each is worth (`Worth`) is by its mark: "~" a hint, "*" a deed, "!" an act. "^" is a phrase that
    /// counts only at the start of a name. A row with no emoji is for what no picture fits.
    ///
    /// A wrong picture is worse than none, so a word that means several things is a hint, or is here only in phrases.
    static let table: [Row] = rows.map { emoji, more, words in
        Row(
            emoji: emoji.isEmpty ? nil : emoji, more: more.split(separator: " ").map(String.init),
            words: words.split(separator: " "))
    }

    private static let rows: [(String, String, String)] = [
        // Drinks and food
        ("💧", "🥤 🚰", "water hydrate hydration electrolyte ~=drink ~=drinking ~glass ~bottle ~oz ~liter"),
        ("☕", "🍵 🫖", "coffee caffeine espresso latte cafe coffee+shop coffee+run cold+brew french+press ~cup"),
        ("🍵", "🫖 ☕", "tea matcha kombucha green+tea tea+no+coffee"),
        ("🥤", "🧃 🥛", "soda smoothie juice shake protein+shake coke energy+drink soft+drink sport+drink ginger+shot"),
        ("🥛", "🧀 🍼", "milk dairy calcium"),
        (
            "🥗", "🥦 🥕 🍎",
            """
            vegetable veggie veg salad =greens broccoli kale spinach vegan vegetarian fiber plant+based no+meat \
            no+eat+meat meatless calorie macro eat+healthy healthy+eating healthy+lunch healthy+dinner healthy+meal \
            eat+clean clean+eating eat+better food+log log+food food+diary log+meal track+food track+meal ~diet
            """
        ),
        ("🍎", "🍌 🍓", "fruit eat+=dates apple banana berry blueberry strawberry =prunes healthy+snack"),
        ("🥜", "🌰 🍎", "=nuts almond walnut peanut trail+mix chia+seed flax+seed pumpkin+seed sunflower+seed"),
        ("🥚", "🍗 🥩", "protein egg"),
        ("🥩", "🍖 🍗", "meat steak brisket smoke+brisket smoke+meat"),
        (
            "🍗", "🥩 🍖",
            """
            turkey eat+chicken chicken+breast chicken+rice chicken+dinner grill+chicken roast+chicken cook+chicken \
            fried+chicken
            """
        ),
        ("🥣", "🍲 🥄", "oatmeal cereal granola porridge soup yogurt"),
        (
            "🍳", "🧑‍🍳 🥘",
            """
            breakfast recipe homemade pancake omelet *cook eat+breakfast make+dinner make+lunch prep+dinner \
            meal+prep prep+meal meal+plan plan+meal plan+dinner cook+dinner
            """
        ),
        ("🥪", "🍱 🥗", "sandwich pack+lunch bring+lunch ~lunch"),
        ("🍞", "🧁 🥖", "bake bread banana+bread sourdough carb gluten"),
        ("🍬", "🍭 🍫", "sugar sweet candy dessert chocolate cookie ~cake"),
        ("🍦", "🍨 🍭", "gelato ice+cream"),
        ("🍿", "🍪 🥨", "snack chip popcorn"),
        (
            "🍟", "🍔 🍕",
            """
            takeout junk burger pizza fries doordash fast+food junk+food eat+out no+eat+out order+food order+in \
            hot+dog
            """
        ),
        ("🥡", "🍜 🍕", "chinese+food thai+food indian+food mexican+food"),
        ("🍷", "🍾 🧀", "wine cocktail"),
        ("🍺", "🍻 🍿", "beer homebrew brewery craft+beer"),
        (
            "", "🚫 💧 🌱 💪",
            """
            alcohol sober sobriety booze liquor hangover dry+january no+wine wine+no no+beer beer+no no+cocktail \
            cut+wine cut+beer cut+cocktail only+wine only+beer wine+only beer+only wine+free beer+free no+liquor \
            drink+drive ~no+drink ~drink+no ~only+drink ~cut+drink ~drink+free drink+responsibly ~no+=bar ~no+pub \
            ~no+shot =aa =aa+meeting =na+meeting step+meeting stay+clean =days+clean text+=ex call+=ex no+gamble \
            cut+gamble gamble+free no+bet no+casino no+lottery no+binge no+purge self+harm no+=cutting
            """
        ),
        (
            "⏳", "🍽️ 🌙",
            """
            fasting intermittent eating+window ~no+eat kitchen+close =fast+until =fast+till hour+=fast water+=fast \
            juice+=fast =fast+day
            """
        ),
        (
            "🍽️", "🧽 🫧",
            """
            dish dishwasher load+dishwasher run+dishwasher pot+pan clean+sink empty+sink clear+sink ~sink ~food ~eat \
            ~meal ~dinner ~supper
            """
        ),

        // Moving
        ("🏃", "👟 🏁", "run jog sprint marathon treadmill cardio =5k couch+5k train+half train+race train+5k"),
        (
            "🚶", "👟 👣",
            """
            stroll *=steps ~=step step+count step+goal *walk walk+goal walk+outside walk+outdoor get+up+move \
            walk+nature
            """
        ),
        (
            "🏋️", "💪 🤸",
            """
            gym workout =weights lift lift+weight weight+training weight+room strength crossfit dumbbell barbell \
            kettlebell squat deadlift hiit elliptical bench+press clean+and+jerk leg+press shoulder+press leg+day \
            arm+day chest+day back+day work+out jump+rope ~exercise ~excercise ~=train ~=training ~fitness
            """
        ),
        (
            "💪", "🏋️ 🤸",
            """
            pushup pullup situp plank =abs burpee lunge crunch muscle bicep calisthenics kegel pelvic+floor push+up \
            pull+up sit+up core+workout core+exercise core+strength ~core
            """
        ),
        (
            "🧘", "🪷 😌",
            """
            yoga meditate meditation mindfulness mindful pilates headspace zen sit+still sit+silence sun+salutation \
            ~calm
            """
        ),
        ("🤸", "🧘 💪", "stretch mobility flexibility gymnastics handstand foam+roll warm+up cool+down floor+exercise"),
        ("🚴", "🚲 🚵", "bike bicycle cycle peloton spin+class ~spin"),
        ("🏊", "🌊 🤿", "swim pool water+aerobic ~lap"),
        ("🥾", "⛰️ 🏕️", "hike ruck backpacking ~trail ~mountain"),
        ("🧗", "⛰️ 🪢", "climb boulder"),
        ("🪜", "👟 🏢", "stair climb+stair take+stair flight+stair"),
        ("🚣", "🛶 🌊", "=row rowing rower kayak canoe erg"),
        ("💃", "🕺 🎶", "dance zumba ballet salsa"),
        ("🏅", "🏆 ⚽", "sport"),
        ("⚽", "🥅 🏃", "soccer goalie goalkeeper goal+keeper"),
        ("🏀", "⛹️ 🏆", "basketball hoop free+throw jump+shot"),
        ("🏈", "🏆 🏟️", "football"),
        ("⚾", "🥎 🧢", "baseball softball batting"),
        ("🎾", "🏓 🏆", "tennis pickleball racket"),
        ("🏓", "🎾 🏆", "ping+pong table+tennis"),
        ("🏸", "🎾 🏆", "badminton"),
        ("⛳", "🏌️ 🏆", "golf putt chip+shot tee+time"),
        ("🏐", "🏖️ 🏆", "volleyball"),
        ("🏒", "⛸️ 🏆", "hockey slap+shot rink"),
        ("🎱", "🎯 🏆", "billiard snooker play+pool shoot+pool pool+table pool+league"),
        ("🥊", "🥋 💪", "boxing kickboxing punching ~spar"),
        ("🥋", "🥊 🧘", "karate judo taekwondo bjj jiu+jitsu martial+art tai+chi"),
        ("⛷️", "🏂 🏔️", "ski snowboard"),
        ("🛹", "🛼 ⛸️", "skate skateboard"),
        ("🏄", "🌊 🏖️", "surf"),
        ("🎣", "🐟 🌊", "=fishing"),

        // Sleep, and the day's two ends
        ("🛏️", "🛌 😴", "bed bedtime ^kid+bedtime pillow pillowcase =sheets make+bed change+sheet"),
        ("😴", "💤 🛏️", "sleep asleep nap siesta doze melatonin cpap ~rest"),
        (
            "🌅", "⏰ ☀️",
            """
            wake snooze alarm sunrise sunset wake+up get+up ^up+by ^up+before ^up+at be+up+by be+up+at out+of+bed \
            up+early early+rise early+riser early+bird morning+routine morning+ritual slow+morning early+morning
            """
        ),
        ("⏰", "⏱️ ⌚", "punctual timer be+on+time ~no+late"),
        (
            "🌙", "🕯️ 😌",
            """
            unwind wind+down evening+routine night+routine lights+out lights+off call+it+night
            """
        ),
        ("☀️", "🌅 🌤️", "sunlight sunshine daylight get+sun morning+sun ~sun"),
        ("💡", "🔆 ☀️", "lightbulb light+bulb light+therapy lamp idea brainstorm"),

        // Health
        (
            "💊", "🩺 💉",
            """
            vitamin multivitamin b12 pill =med =meds medication medicine supplement creatine probiotic magnesium \
            zinc omega collagen antidepressant antibiotic aspirin baby+aspirin ibuprofen fish+oil birth+control \
            take+iron take+tablet ~dose
            """
        ),
        ("💉", "💊 🩺", "insulin injection inject vaccine flu+shot allergy+shot b12+shot booster+shot"),
        (
            "🩸", "🩺 📊",
            """
            menstrual glucose blood+sugar blood+test blood+work blood+draw draw+blood donate+blood give+blood \
            blood+donation blood+bank track+period log+period track+cycle cycle+tracking ~period
            """
        ),
        (
            "🩺", "🏥 ❤️",
            """
            doctor checkup *appointment cancer =screening cancer+screening breast+exam breast+check self+exam \
            physical+exam mole skin+check blood+pressure check+up annual+physical book+appointment book+doctor \
            ~health
            """
        ),
        (
            "🩹", "🦵 🧑‍⚕️",
            """
            physio physiotherapy rehab =pt injury physical+therapy occupational+therapy knee+exercise \
            shoulder+exercise back+exercise hip+exercise ~knee ~shoulder ~ankle ~wrist
            """
        ),
        ("⚖️", "📉 📊", "weigh =weight lose+weight weigh+in step+scale ~scale"),
        ("🪥", "🦷 😁", "toothbrush floss brush+tooth brush+teeth ~brush"),
        ("🦷", "🪥 😁", "tooth teeth retainer dental dentist mouthwash invisalign mouthguard night+guard"),
        ("👁️", "👀 👓", "eye =contacts eye+drop eye+break eye+exam eye+test look+away"),
        ("👓", "👁️ 🧽", "eyeglass eyeglasses wear+=glasses clean+=glasses reading+=glasses"),
        ("🕶️", "😎 ☀️", "sunglasses"),
        (
            "🧍", "🪑 💺",
            """
            posture slouch ~stand sit+straight sit+up+straight stand+up stand+desk sit+no no+sit get+up+desk \
            get+up+hour
            """
        ),
        ("🚭", "🫁 🚬", "smoke cigarette vape nicotine tobacco zyn juul no+=weed =weed+free"),
        ("🦶", "🧦 👟", "foot feet"),

        // Looking after yourself
        (
            "🧴", "🧼 ✨",
            """
            skincare skin sunscreen spf moisturize moisturizer lotion serum retinol facial wash+face face+wash \
            clean+face skin+care sun+screen dry+brush lip+balm hand+cream night+cream eye+cream face+cream \
            face+scrub body+scrub
            """
        ),
        ("🧼", "🫧 🧴", "soap deodorant wash+hand ~wash ~hygiene"),
        ("🚿", "🧼 🛁", "shower"),
        ("🛁", "🫧 🕯️", "bath run+bath draw+bath kid+bath baby+bath epsom ~soak"),
        (
            "🧊", "🥶 🚿",
            """
            plunge cold+plunge ice+bath cold+exposure cold+rinse cold+dip ice+knee ice+back ice+shoulder ice+ankle \
            ice+face
            """
        ),
        ("🧖", "♨️ 🔥", "sauna spa steam+room face+mask"),
        ("💆", "😌 🧴", "massage relax self+care me+time"),
        ("🪒", "🧔 🧴", "shave beard razor"),
        ("💇", "💈 🧴", "hair haircut scalp shampoo barber barber+shop"),
        ("💅", "✋ ✨", "nail cuticle manicure bite+nail"),
        ("💄", "🪞 ✨", "makeup lipstick mascara"),
        (
            "👕", "👔 🧦",
            """
            shirt outfit wardrobe lay+out+clothes pick+out+clothes old+clothes dry+clean dress+code walk+in+closet \
            ~clothes ~closet
            """
        ),
        ("👟", "👞 🧦", "*shoe *sneaker *boot"),

        // Mind and faith
        ("🌬️", "😮‍💨 🫁", "breathe breath breathwork wim+hof"),
        (
            "😌", "🧘 🌿",
            """
            stress anxiety worry patience be+patient more+patient stay+patient patient+with anger temper calm+down
            """
        ),
        ("🛋️", "🧠 💬", "therapy therapist counseling counselor therapy+homework"),
        ("🧠", "💡 🧩", "mindset mental+health ~brain ~memory ~mental"),
        ("🙂", "😊 📊", "mood feeling emotion smile lift+mood ~happy"),
        (
            "✨", "💫 🪞",
            """
            affirmation mantra visualize visualization manifest self+love love+myself vision+board ~positive
            """
        ),
        (
            "🙏", "😊 ❤️",
            """
            gratitude grateful thankful thank pray prayer call+prayer devotional devotion bible scripture quran \
            rosary worship faith god bible+study bible+chapter gratitude+journal
            """
        ),
        ("⛪", "🙏 ✝️", "church chapel sunday+school attend+mass go+mass sunday+mass mass+sunday daily+mass"),
        ("🕌", "🙏 📿", "mosque salah salat jummah fajr"),
        ("🕯️", "🌙 ✨", "candle shabbat incense"),

        // Words and learning
        (
            "📖", "📚 🔖",
            """
            page chapter kindle library *book *read read+goal book+club bedtime+story ~novel ~story ~article
            """
        ),
        ("📓", "📔 ✍️", "journal diary reflect reflection morning+page write+journal bullet+journal ~thought ~log"),
        (
            "✍️", "📝 💻",
            """
            novel blog essay poem poetry screenplay newsletter manuscript handwriting write+page write+book \
            free+write *write ~draft ~word
            """
        ),
        ("📝", "📋 ✏️", "note memo take+note ~list"),
        (
            "📚", "🎓 ✏️",
            """
            homework exam revise lecture college assignment thesis free+period study+period med+school ~study ~learn \
            ~lesson attend+class go+class no+class online+class ~course
            """
        ),
        ("🎒", "🏫 📚", "school backpack report+card school+run"),
        (
            "🗣️", "💬 🌍",
            """
            language duolingo babbel vocab vocabulary pronunciation sign+language speech+therapy learn+polish \
            speak+polish study+polish practice+polish *spanish *french *german *italian *japanese *chinese *mandarin \
            *korean *portuguese *arabic *russian *hindi *hebrew *latin *greek *dutch *swedish *vietnamese *english \
            ~new+word ~learn+word ~speak ~fluent
            """
        ),
        ("🗂️", "🃏 🧠", "flashcard anki memorize flash+card"),
        ("🔢", "🧮 ➗", "math algebra calculus statistics arithmetic crunch+number run+number"),
        ("🔬", "🧪 🧬", "science chemistry biology physics *research"),
        ("🧑‍🏫", "🎓 🍎", "tutor mentor lesson+plan *teach"),

        // Work, home, and money
        (
            "🎯", "🧠 💡",
            """
            focus concentrate pomodoro distraction productive productivity dart deep+work time+block flow+state \
            single+task lock+in write+goal plan+goal set+goal *goal ~target ~priority
            """
        ),
        (
            "📅", "🗓️ 📝",
            """
            planner calendar agenda todo due+date *plan *schedule to+do+list do+list weekly+review week+review \
            review+week week+ahead ~task ~review ~tomorrow
            """
        ),
        ("✉️", "📥 📧", "inbox email unsubscribe ~mail ~reply"),
        ("💻", "🖥️ ⌨️", "code coding programming leetcode github python javascript website typing ~computer"),
        (
            "💼", "📄 🤝",
            """
            job career interview networking linkedin meeting run+meeting standup daily+stand+up team+stand+up \
            performance+review cover+letter update+resume sprint+planning sprint+review sprint+retro apply+to \
            *business ~resume ~start+work ~leave+work ~finish+work ~no+work ~log+off ~office
            """
        ),
        ("⏱️", "🗓️ 💼", "timesheet timecard time+sheet stopwatch log+hour"),
        ("☁️", "💾 🖥️", "backup icloud back+up google+drive hard+drive flash+drive"),
        (
            "🧹", "🧽 🧼",
            """
            sweep vacuum run+vacuum mop dust chore housework *clean *tidy *declutter *organize clean+kitchen \
            clean+bathroom ~desk ~kitchen ~bathroom ~floor ~garage ~drawer
            """
        ),
        ("🧽", "🧼 🫧", "wipe scrub sponge clean+screen ~counter"),
        ("🚽", "🧽 🧻", "toilet potty"),
        (
            "🧺", "👕 🫧",
            """
            laundry laundromat hamper dryer run+dryer run+washer run+load ironing fold+clothes wash+clothes \
            dry+clothes put+away+clothes hang+clothes hang+laundry hang+out+laundry ~fold
            """
        ),
        (
            "🗑️", "♻️ 🧹",
            """
            trash garbage rubbish recycling recycle compost take+out+trash pick+litter pick+up+litter return+bottle \
            ~bin
            """
        ),
        (
            "🛒", "🛍️ 🥕",
            """
            grocery supermarket errand ~buy shop run+errand grocery+run store+run target+run go+store stock+fridge \
            stock+pantry
            """
        ),
        (
            "🛠️", "🔨 🔧",
            """
            repair diy woodworking renovate hvac furnace water+heater water+filter water+softener *fix ~filter
            """
        ),
        ("❄️", "☃️ 🧤", "snow shovel"),
        ("🔒", "🔑 🏠", "lock"),
        (
            "💰", "💵 📊",
            """
            budget money expense finance debt ynab savings invest retirement 401k wealth track+spending \
            update+=books balance+=books payroll run+payroll piggy+bank emergency+fund index+fund college+fund \
            stock+market buy+stock check+stock ~save
            """
        ),
        ("💳", "🧾 💵", "credit credit+card pay+card"),
        ("🏦", "💰 💵", "bank joint+account"),
        ("💸", "🏷️ 🛍️", "purchase no+spend spend+no no+buy no+shop no+amazon impulse+buy ~spend"),
        ("🧾", "💸 📄", "bill tax receipt invoice paperwork rent pay+bill water+bill gas+bill ~pay"),
        ("🚗", "🚙 ⛽", "car drive commute park+far park+farther give+lift park+car ~gas ~traffic"),
        ("🛞", "🚗 🔧", "=tire =tires"),
        ("🚆", "🚇 🎫", "subway take+=train catch+=train =train+ride =train+ticket =train+station"),
        ("✈️", "🧳 🌍", "travel trip vacation passport flight suitcase book+flight"),
        ("🔋", "🔌 📱", "battery charge charger"),

        // Living things
        (
            "🪴", "🌿 ☀️ 💧",
            """
            plant houseplant succulent bonsai orchid water+plant water+flower water+pot water+herb water+basil \
            water+cactus water+fern water+rose
            """
        ),
        (
            "🌱", "🌻 🧑‍🌾",
            """
            garden =weeds weeding pull+weed weed+yard weed+bed lawn mow =yard seed plant+seed rake =prune pruning \
            water+garden water+lawn water+grass cut+grass garden+bed flower+bed raised+bed grow+tomato grow+herb \
            grow+vegetable ~flower
            """
        ),
        (
            "🌳", "🌲 🍃",
            """
            nature =park =parks forest =tree =trees plant+tree water+tree =grass fresh+air touch+grass go+outside \
            get+outside time+outside step+outside go+outdoor ~outside ~outdoor
            """
        ),
        ("🐕", "🐶 🐾", "dog puppy pup dog+food order+dog+food dog+park dog+bath bath+dog dog+pill dog+med dog+bed"),
        ("🐈", "🐱 🐾", "cat kitten cat+food order+cat+food cat+pill litter+box ~litter"),
        ("🐟", "🐠 🍣", "=fish salmon tuna sardine"),
        ("🐠", "🐟 🫧", "aquarium goldfish fish+tank feed+fish"),
        ("🐦", "🪶 🦜", "bird birding"),
        ("🐔", "🥚 🐓", "coop =hen =hens =chickens"),
        ("🐾", "🐕 🐈", "hamster rabbit turtle lizard feed+animal *pet"),
        ("🐴", "🐎 🥕", "horse horseback"),

        // People
        ("📞", "☎️ 📱", "!call !facetime phone+mom phone+dad phone+friend phone+parent"),
        ("💬", "📱 🫂", "text dm whatsapp text+friend text+family text+back ~message ~chat ~conversation"),
        (
            "🫂", "🤗 👋",
            """
            friend hug neighbor hang+out catch+up+with meet+up reach+out meet+people ~catch+up be+social more+social
            """
        ),
        (
            "👨‍👩‍👧", "🧸 ❤️",
            """
            family fam kid child children son daughter baby toddler grandma grandpa grandparent sister brother \
            quality+time family+dinner family+tree ~mom ~dad ~parent ~together
            """
        ),
        ("🍼", "👶 🧸", "breastfeed diaper pump+milk breast+milk feed+baby baby+bottle bottle+feed"),
        (
            "❤️", "🌹 💑",
            """
            wife husband partner spouse girlfriend boyfriend fiance romantic date+night date+with weekly+date \
            plan+date ~love ~kiss
            """
        ),
        (
            "🤝", "💛 🙌",
            """
            volunteer kind kindness compliment donate donation charity food+bank good+deed give+credit give+back \
            pay+forward act+kindness ~help
            """
        ),
        (
            "💌", "📮 ✉️",
            """
            letter love+letter postcard birthday+card thank+note write+letter pen+pal send+card write+card \
            greeting+card holiday+card
            """
        ),
        ("🎁", "🎂 🎉", "gift birthday"),
        (
            "🤐", "🤬 🙊",
            """
            swear cuss curse gossip complain interrupt yell trash+talk talk+trash clean+language bad+language
            """
        ),

        // Screens, music, and play
        (
            "📵", "🔕 📱",
            """
            =screen =screens scroll doomscroll doomscrolling instagram tiktok facebook twitter reddit unplug offline \
            ipad no+phone no+internet no+social no+laptop no+computer no+tablet tablet+time screen+time social+media \
            social+app digital+detox phone+away phone+down phone+off phone+free phone+use surf+web surf+internet \
            surf+net delete+app ~phone ~detox
            """
        ),
        ("📺", "🍿 🎬", "tv television netflix hulu youtube episode watch+game no+binge+watch =streaming"),
        ("🎬", "🍿 🎥", "movie film cinema movie+marathon"),
        ("🎥", "📹 🎬", "vlog edit+video make+video record+video film+video ~video"),
        ("🎮", "🕹️ 👾", "game gaming xbox playstation nintendo twitch video+game candy+crush"),
        (
            "🎲", "🃏 ♟️",
            """
            gamble =bet =bets betting poker roll+dice play+dice play+card board+game card+game ^game+night \
            family+game+night
            """
        ),
        ("♟️", "👑 🧩", "chess chess+puzzle"),
        ("🧩", "🧠 ✏️", "puzzle crossword sudoku wordle jigsaw brain+game brain+training train+brain"),
        ("🧱", "🧩 🧸", "lego"),
        ("🤹", "🎪 🎩", "juggle juggling magic+trick card+trick"),
        ("📰", "🗞️ 📺", "news newspaper headline"),
        ("🎧", "🎙️ 🎵", "podcast audiobook audio+book *listen listen+music listen+album"),
        (
            "🎵", "🎼 🎧",
            """
            music song instrument harmonica accordion harp band+practice playlist apple+music practice+scale \
            play+scale
            """
        ),
        ("🎸", "🎵 🎶", "guitar ukulele mandolin uke banjo ~bass ~chord"),
        ("🎹", "🎵 🎼", "piano ~keyboard"),
        ("🎻", "🎵 🎼", "violin cello viola fiddle"),
        ("🥁", "🎵 🎶", "drum"),
        ("🎺", "🎷 🎵", "trumpet saxophone trombone clarinet flute"),
        ("🎤", "🎶 🎵", "sing vocal choir karaoke speech presentation public+speaking comedy stand+up+comedy ~voice"),
        ("✏️", "🎨 🖍️", "draw sketch doodle illustrate"),
        ("🎨", "🖌️ 🖼️", "art watercolor water+color coloring pottery ceramics *paint color+book ~creative"),
        ("📷", "📸 🖼️", "photo photography camera take+picture ~picture"),
        ("🧶", "🧵 🪡", "knit crochet sew quilt embroider embroidery cross+stitch ~craft"),
    ]

    /// Words that mean something else together, such as "baby steps" or "pay attention". They bring nothing, so the rest
    /// of the name decides.
    private static let readOtherwise = """
        trial+period =de+pill river+bank spend+min spend+minute spend+hour run+report run+script run+test \
        run+sprinkler run+business run+late grace+period pay+period next+step baby+step small+step first+step \
        one+step step+back step+away step+up call+sick call+it+day clean+energy clean+slate check+up+on weed+out \
        weeding+out boxing+up core+value walk+through smoke+alarm smoke+detector fire+alarm baby+shower \
        bridal+shower meteor+shower soak+bean soak+oat take+the+plunge sweet+potato happy+hour pay+attention \
        spend+time eye+contact update+=contacts phone+contact emergency+=contacts patient+chart landing+page \
        web+page home+page fantasy+draft draft+fantasy draft+pick body+language brush+up shake+hand hula+hoop \
        google+sheets cheat+sheet balance+sheet spread+sheet in+a+=row game+day apple+watch apple+pay excel+macro \
        seed+oil rss+feed english+muffin retail+therapy big+picture kind+of accountability+partner workout+partner \
        study+partner save+leftover save+the+date save+time save+energy save+article save+file save+progress \
        stand+up+for stand+mixer nail+interview nail+presentation nail+pitch stained+glass world+cup
        """
}
