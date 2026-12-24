import CoreGraphics
import Testing

@testable import HabitPandaSwiftUI

struct HabitPictureMarkTests {
    typealias Place = HabitPictureMark.Place

    @Test func atTheDefaultTextSizeEachPlaceHasItsDrawnSize() {
        let sizes = Place.allCases.map { HabitPictureMark.size(in: $0, scale: 1, isAccessibilitySize: false) }
        #expect(sizes == [18, 17, 18, 26, 30, 34])
    }

    @Test func itGrowsInProportionToTheBodyText() {
        // The largest standard size: body text is 23, from 17.
        let scale = 23.0 / 17
        #expect(HabitPictureMark.size(in: .grid, scale: scale, isAccessibilitySize: false).rounded() == 24)
        #expect(HabitPictureMark.size(in: .currentFocus, scale: scale, isAccessibilitySize: false).rounded() == 35)
    }

    @Test func atAnAccessibilitySizeItIsNoLargerThanTheBodyText() {
        // The largest accessibility size: body text is 53.
        let scale = 53.0 / 17
        for place in Place.allCases {
            let size = HabitPictureMark.size(in: place, scale: scale, isAccessibilitySize: true)
            #expect(size <= 53.0001, "\(place)")
        }
        // One that would already be smaller than the body text stays in proportion.
        #expect(HabitPictureMark.size(in: .gridCloser, scale: 1.2, isAccessibilitySize: true) == 17 * 1.2)
    }

    @Test func onlyTheListsKeepThePicturesRoom() {
        #expect(Place.allCases.filter(\.keepsRoom) == [.grid, .gridCloser, .reorder, .currentFocus])
    }
}
