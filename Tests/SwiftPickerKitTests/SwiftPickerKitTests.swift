//
//  SwiftPickerKitTests.swift
//  SwiftPickerKitTests
//
//  Created by Haoyuan Xia on 12/13/26.
//

import Testing

@testable import SwiftPickerKit

struct SwiftPickerKitTests {
    @Test
    func steppedSelectionSnapsAndReachesUpperEndpoint() {
        let scale = SteppedPickerScale(range: 1.0...6.0, step: 1.5)

        #expect(scale.findNearestValue(to: 2.25) == 2.5)
        #expect(scale.findNearestValue(to: 5.875) == 6.0)
    }

    @Test
    func continuousDragPreservesFractionsAndClampsAtBothBounds() {
        let range = 10.0...20.0

        #expect(calculateDraggedValue(from: 13.0, dragFraction: -0.125, in: range) == 14.25)
        #expect(calculateDraggedValue(from: 19.0, dragFraction: -0.25, in: range) == 20.0)
        #expect(calculateDraggedValue(from: 11.0, dragFraction: 0.25, in: range) == 10.0)
    }
}
