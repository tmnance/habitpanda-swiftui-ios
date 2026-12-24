import SwiftUI

/// The colors of one sky, of the six. They belong to the drawing alone, so they are here and not among the theme's
/// roles; the page that the sky fades into is the theme's.
///
/// Words sit on the sky and on the three rows of peaks, so each row is pale enough in light, and deep enough in dark,
/// for the theme's small text at 4.5 to 1 with the mist over it. The tree line is under no words. A cloud and the
/// sun's glow come closer to the small text, so small words right on the sky take `Color.skySmallText`, a step
/// stronger, which `SkyContrastTests` holds at 4.5 to 1 wherever a screen has them.
struct SkyColors {
    /// Down the sky, before it fades into the page.
    let top: Color
    let middle: Color
    let low: Color
    /// The light around the sun, or the last of it by evening.
    let glow: Color
    let sun: Color
    let halo: Color

    let cloud: Color
    let cloudOpacity: Double
    let cloudShade: Color
    let cloudShadeOpacity: Double
    /// The thin clouds the light is on: the first and the second.
    let litClouds: [Color]
    /// None by evening.
    var bird: Color?

    let farPeaks: Color
    let middlePeaks: Color
    let nearPeaks: Color
    let treeLine: Color
    /// The edge of a slope that faces the light.
    let litSlope: Color
    let peakMist: Color
    let peakMistOpacity: Double

    /// Along the foot, from the farthest to the nearest.
    let hills: [Color]
    let trees: Color
    /// The three mists over the hills, from the farthest.
    let hillMists: [Color]

    /// The evening's stars, and the few with four points.
    static let lightStar = Color.white.opacity(0.95)
    static let lightTwinkle = Color.white
    static let darkStar = rgb(0xE8E6F6, 0.8)
    static let darkTwinkle = rgb(0xF1EEDC)

    static func colors(of hour: SkyHour, in scheme: ColorScheme) -> SkyColors {
        switch (hour, scheme) {
        case (.morning, .dark): darkMorning
        case (.afternoon, .dark): darkAfternoon
        case (.evening, .dark): darkEvening
        case (.morning, _): lightMorning
        case (.afternoon, _): lightAfternoon
        case (.evening, _): lightEvening
        }
    }
}

// MARK: - Light

extension SkyColors {
    private static let lightMorning = SkyColors(
        top: rgb(0xC7DEF6), middle: rgb(0xE1ECF8), low: rgb(0xE6F1EE),
        glow: rgb(0xFFE282, 0.75), sun: rgb(0xFFD45E), halo: rgb(0xFFF0B8),
        cloud: .white, cloudOpacity: 0.92, cloudShade: rgb(0xDCE6F2), cloudShadeOpacity: 0.9,
        litClouds: [rgb(0xFFF4CF, 0.95), rgb(0xFFF4CF, 0.9)], bird: rgb(0x7C8FA6),
        farPeaks: rgb(0xDAE5F2), middlePeaks: rgb(0xD2E0EE), nearPeaks: rgb(0xCCDDEA), treeLine: rgb(0xB5CBDB),
        litSlope: rgb(0xFFF8E4), peakMist: .white, peakMistOpacity: 0.72,
        hills: [rgb(0xDCEAE6), rgb(0xCFE3D8), rgb(0xBDD8C6), rgb(0xA9CBB4)], trees: rgb(0x9DC2AB),
        hillMists: lightHillMists)

    private static let lightAfternoon = SkyColors(
        top: rgb(0xB9DBF8), middle: rgb(0xD9ECFA), low: rgb(0xE9F3F4),
        glow: rgb(0xFFEEAA, 0.7), sun: rgb(0xFFD65C), halo: rgb(0xFFF3C4),
        cloud: .white, cloudOpacity: 0.95, cloudShade: rgb(0xD3E4F3), cloudShadeOpacity: 0.9,
        litClouds: [], bird: rgb(0x6F86A0),
        farPeaks: rgb(0xD3E5F4), middlePeaks: rgb(0xCBE1EF), nearPeaks: rgb(0xC6DFE8), treeLine: rgb(0xA9CDD0),
        litSlope: .white, peakMist: .white, peakMistOpacity: 0.6,
        hills: [rgb(0xDDEBE2), rgb(0xCCE3CF), rgb(0xB7D8BC), rgb(0xA1C9A8)], trees: rgb(0x93BE9C),
        hillMists: lightHillMists)

    private static let lightEvening = SkyColors(
        top: rgb(0xC9C8F0), middle: rgb(0xE2DDF4), low: rgb(0xF4E6EE),
        glow: rgb(0xFFD6BE, 0.5), sun: rgb(0xFFFDF2), halo: rgb(0xF6F1FB),
        cloud: rgb(0xF6ECF6), cloudOpacity: 0.9, cloudShade: rgb(0xD4CCEA), cloudShadeOpacity: 0.85,
        litClouds: [rgb(0xFFE9D8, 0.8)],
        farPeaks: rgb(0xE2E0F5), middlePeaks: rgb(0xDCDBF2), nearPeaks: rgb(0xD8D8F0), treeLine: rgb(0xB4B8DA),
        litSlope: rgb(0xFBEBEE), peakMist: .white, peakMistOpacity: 0.5,
        hills: [rgb(0xE1E2EC), rgb(0xD3D8E6), rgb(0xC1CADB), rgb(0xAFBBD0)], trees: rgb(0xA3B0C8),
        hillMists: lightHillMists)

    private static let lightHillMists = [Color.white.opacity(0.5), .white.opacity(0.4), .white.opacity(0.4)]
}

// MARK: - Dark

extension SkyColors {
    private static let darkMorning = SkyColors(
        top: rgb(0x1B3A58), middle: rgb(0x16293C), low: rgb(0x1B2A2C),
        glow: rgb(0xF2C14E, 0.26), sun: rgb(0xF1CF7E), halo: rgb(0x3A4A4C),
        cloud: rgb(0x34506C), cloudOpacity: 0.75, cloudShade: rgb(0x22384F), cloudShadeOpacity: 0.8,
        litClouds: [rgb(0x5A5F58, 0.45), rgb(0x5A5F58, 0.4)], bird: rgb(0x6E87A0),
        farPeaks: rgb(0x1F384E), middlePeaks: rgb(0x1A3044), nearPeaks: rgb(0x16293A), treeLine: rgb(0x0F1F2C),
        litSlope: rgb(0x233C51), peakMist: rgb(0x9FB7C4), peakMistOpacity: 0.05,
        hills: [rgb(0x131D1E), rgb(0x16231F), rgb(0x1A2B22), rgb(0x1F3427)], trees: rgb(0x243D2C),
        hillMists: darkHillMists(0x9FB7C4))

    private static let darkAfternoon = SkyColors(
        top: rgb(0x17406A), middle: rgb(0x132C47), low: rgb(0x13212A),
        glow: rgb(0xF2CF73, 0.2), sun: rgb(0xF2CF73), halo: rgb(0x2E4660),
        cloud: rgb(0x2F5278), cloudOpacity: 0.75, cloudShade: rgb(0x1F3A58), cloudShadeOpacity: 0.8,
        litClouds: [], bird: rgb(0x6B8AAB),
        farPeaks: rgb(0x1B395A), middlePeaks: rgb(0x17314E), nearPeaks: rgb(0x142A43), treeLine: rgb(0x0D1F33),
        litSlope: rgb(0x1D3B5A), peakMist: rgb(0x8FAFC8), peakMistOpacity: 0.05,
        hills: [rgb(0x121C1B), rgb(0x15231D), rgb(0x192C21), rgb(0x1E3526)], trees: rgb(0x233E2B),
        hillMists: darkHillMists(0x8FAFC8))

    private static let darkEvening = SkyColors(
        top: rgb(0x1C1C46), middle: rgb(0x171A33), low: rgb(0x161825),
        glow: rgb(0xE8E6D4, 0.16), sun: rgb(0xECE9D6), halo: rgb(0x2A2B50),
        cloud: rgb(0x2C2D5C), cloudOpacity: 0.75, cloudShade: rgb(0x212247), cloudShadeOpacity: 0.8,
        litClouds: [rgb(0x3A3A6C, 0.35)],
        farPeaks: rgb(0x27295A), middlePeaks: rgb(0x22234D), nearPeaks: rgb(0x1D1E42), treeLine: rgb(0x13142E),
        litSlope: rgb(0x303267), peakMist: rgb(0x8D90C4), peakMistOpacity: 0.05,
        hills: [rgb(0x13161F), rgb(0x161A26), rgb(0x1A202D), rgb(0x1F2735)], trees: rgb(0x252F40),
        hillMists: darkHillMists(0x8D90C4))

    private static func darkHillMists(_ hex: UInt32) -> [Color] {
        [rgb(hex, 0.07), rgb(hex, 0.05), rgb(hex, 0.06)]
    }
}

private func rgb(_ hex: UInt32, _ opacity: Double = 1) -> Color {
    Color(
        .sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
        blue: Double(hex & 0xFF) / 255,
        opacity: opacity)
}
