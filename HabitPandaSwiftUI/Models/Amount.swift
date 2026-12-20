import Foundation

/// A number habit's amounts: as a check-in stores one, as the app shows one, and as one is typed. An amount keeps one
/// decimal place at most, such as 7.5 hours or 20 pages, and is never below zero.
nonisolated enum Amount {
    /// The most an amount can be: six digits before the decimal point.
    static let most = 999_999.9

    /// As a check-in's value stores it: "7.5" or "20", with a period in any language, no grouping, and one place at
    /// most.
    static func stored(_ amount: Double) -> String {
        rounded(amount).formatted(
            .number.locale(Locale(identifier: "en_US_POSIX")).grouping(.never).precision(.fractionLength(0...1)))
    }

    /// A check-in's stored value read back, or nil when it isn't an amount.
    static func read(_ stored: String?) -> Double? {
        stored.flatMap { Double($0) }.flatMap { $0.isFinite ? $0 : nil }
    }

    /// To one decimal place, and within what an amount can be.
    static func rounded(_ amount: Double) -> Double {
        min(max((amount * 10).rounded() / 10, 0), most)
    }

    /// As the app shows it: "7.5", "20", or "8,412".
    static func text(_ amount: Double, locale: Locale = .current) -> String {
        rounded(amount).formatted(.number.locale(locale).precision(.fractionLength(0...1)))
    }

    /// With its unit: "7.5 hours", or "7.5" for a habit without one.
    static func text(_ amount: Double, unit: String?, locale: Locale = .current) -> String {
        guard let unit, !unit.isEmpty else { return text(amount, locale: locale) }
        return "\(text(amount, locale: locale)) \(unit)"
    }

    /// In a grid cell, which is 50 points wide: as `text`, until "8.4k" from 1,000 and "12k" from 10,000.
    static func short(_ amount: Double, locale: Locale = .current) -> String {
        if amount >= 9_999.5 {
            return text((amount / 1000).rounded(), locale: locale) + "k"
        }
        if amount >= 999.95 {
            return text(amount / 1000, locale: locale) + "k"
        }
        return text(amount, locale: locale)
    }

    /// What's typed, in the iPhone's language, read as an amount: the number it starts with, so "7.5 hours" is 7.5.
    /// Nil when it doesn't start with one.
    static func typed(_ text: String, locale: Locale = .current) -> Double? {
        let separator = locale.decimalSeparator ?? "."
        let grouping = locale.groupingSeparator ?? ","
        var number = ""
        for character in text.trimmingCharacters(in: .whitespaces) {
            if character.isASCII, character.isNumber {
                number.append(character)
            } else if String(character) == separator, !number.contains(".") {
                number.append(".")
            } else if String(character) == grouping, !number.isEmpty, !number.contains(".") {
                continue
            } else {
                break
            }
        }
        guard let amount = Double(number), amount.isFinite else { return nil }
        return rounded(amount)
    }

    /// What a field holds as an amount is typed into it: digits and one decimal separator, with six digits before it and
    /// one after at most. Anything else typed or pasted is left out.
    static func cleaned(_ text: String, locale: Locale = .current) -> String {
        let separator = Character(locale.decimalSeparator ?? ".")
        var whole = ""
        var fraction: String?
        for character in text {
            if character.isASCII, character.isNumber {
                if fraction == nil {
                    if whole.count < 6 { whole.append(character) }
                } else if fraction!.isEmpty {
                    fraction!.append(character)
                }
            } else if character == separator || character == ".", fraction == nil {
                fraction = ""
            }
        }
        // "007" is 7.
        while whole.count > 1, whole.first == "0" { whole.removeFirst() }
        guard let fraction else { return whole }
        return (whole.isEmpty ? "0" : whole) + String(separator) + fraction
    }

    /// An amount as its field shows it, for typing over: "7.5" with the iPhone's decimal separator, and no grouping.
    static func field(_ amount: Double, locale: Locale = .current) -> String {
        rounded(amount).formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...1)))
    }
}

/// How a number habit's amount counts toward its target. The raw value is what the habit stores.
nonisolated enum AmountRule: String, CaseIterable, Hashable, Sendable {
    /// A day counts once its amount is the habit's or more, and the target is times a week: 7 hours or more, 5 times
    /// a week.
    case orMore
    /// A day counts while its amount is the habit's or fewer: 2 coffees or fewer. A day with nothing recorded doesn't
    /// count, so a day of none is a 0.
    case orFewer
    /// Every amount adds up, and the target is the week's total: 100 pages a week.
    case weeklyTotal

    static func stored(_ raw: String?) -> AmountRule {
        raw.flatMap(AmountRule.init(rawValue:)) ?? .orMore
    }
}
