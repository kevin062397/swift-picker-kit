//
//  ComparableExtensions.swift
//  SwiftPickerKit
//
//  Created by Haoyuan Xia on 5/29/26.
//

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        return min(max(self, range.lowerBound), range.upperBound)
    }
}
