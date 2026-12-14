//
//  ScrollWheelRenderer.swift
//  SwiftPickerKit
//
//  Created by Haoyuan Xia on 5/29/26.
//

import SwiftUI

struct ScrollWheelRenderer<Value: Hashable, Label: View>: View {
    @Environment(\.pickerHapticsMode) private var hapticsMode
    @Environment(\.pickerOnEditingChanged) private var onEditingChanged
    @Environment(\.pickerOrientation) private var orientation
    @Environment(\.pickerRulerFadeMinOpacity) private var fadeMinOpacity
    @Environment(\.pickerRulerFadePlateau) private var fadePlateau
    @Environment(\.pickerRulerFadeStrength) private var fadeStrength
    @Environment(\.pickerScrollWheelItemLength) private var itemLength
    @Environment(\.pickerScrollWheelStyle) private var customStyle

    @GestureState private var dragTranslation: CGFloat = 0.0

    @State private var baseIndex: Int
    @State private var isDragging = false

    @Binding var selection: Value

    let values: [Value]
    let label: (Value) -> Label

    init(selection: Binding<Value>, values: [Value], label: @escaping (Value) -> Label) {
        self._selection = selection
        self.values = values
        self.label = label
        self._baseIndex = State(initialValue: values.firstIndex(of: selection.wrappedValue) ?? 0)
    }

    private var selectedIndex: Int {
        return self.values.firstIndex(of: self.selection) ?? 0
    }

    private func calculateItemOpacity(index: Int, dragOffset: CGFloat, viewSize: CGFloat) -> Double {
        guard self.fadeStrength > 0.0 else { return 1.0 }
        let center = viewSize / 2.0
        let plateau = self.fadePlateau.clamped(to: 0.0...1.0) * center
        // Item center in screen coordinates
        let itemCenter = dragOffset + CGFloat(index) * self.itemLength + self.itemLength / 2.0
        let distance = abs(itemCenter - center)
        guard distance > plateau else { return 1.0 }
        let fadeDistance = center - plateau
        guard fadeDistance > 0.0 else { return 1.0 }
        let normalizedDistance = (distance - plateau) / fadeDistance
        return max(self.fadeMinOpacity.clamped(to: 0.0...1.0), 1.0 - Double(normalizedDistance * self.fadeStrength))
    }

    var body: some View {
        GeometryReader { proxy in
            let viewSize = self.orientation == .horizontal ? proxy.size.width : proxy.size.height
            let centerOffset = viewSize / 2.0 - self.itemLength / 2.0
            let dragOffset = centerOffset - CGFloat(self.baseIndex) * self.itemLength + self.dragTranslation

            self.itemStack {
                ForEach(0..<self.values.count, id: \.self) { index in
                    self.itemView(index: index, proxy: proxy, dragOffset: dragOffset, viewSize: viewSize)
                }
            }
            .offset(
                x: self.orientation == .horizontal ? dragOffset : 0.0,
                y: self.orientation == .vertical ? dragOffset : 0.0
            )
            .animation(.interactiveSpring(), value: self.baseIndex)
            .animation(.interactiveSpring(), value: self.dragTranslation)
        }
        .clipped()
        .contentShape(Rectangle())
        .gesture(
            DragGesture()
                .updating(self.$dragTranslation) { value, state, _ in
                    state =
                        self.orientation == .horizontal
                        ? value.translation.width
                        : value.translation.height
                }
                .onChanged { value in
                    if !self.isDragging {
                        self.isDragging = true
                        self.onEditingChanged?(true)
                    }
                    // Update selection in real-time here rather than inside .updating, as writing @State inside .updating resets @GestureState mid-gesture
                    self.updateSelection(from: value)
                }
                .onEnded { value in
                    self.updateSelection(from: value)
                    self.baseIndex = self.selectedIndex
                    self.isDragging = false
                    self.onEditingChanged?(false)
                }
        )
        .onAppear {
            self.baseIndex = self.selectedIndex
        }
        .onChange(of: self.selection) { _, _ in
            if !self.isDragging {
                self.baseIndex = self.selectedIndex
            }
            #if canImport(UIKit)
                if self.hapticsMode == .enabled {
                    FeedbackGenerator.selectionChanged()
                }
            #endif
        }
    }

    @ViewBuilder
    private func itemView(index: Int, proxy: GeometryProxy, dragOffset: CGFloat, viewSize: CGFloat) -> some View {
        let distance = CGFloat(index - self.baseIndex) + self.dragTranslation / self.itemLength
        let opacity = self.calculateItemOpacity(index: index, dragOffset: dragOffset, viewSize: viewSize)
        let isSelected = index == self.selectedIndex

        ScrollWheelItemView(
            isSelected: isSelected,
            distance: distance,
            itemLength: self.itemLength,
            proxyWidth: proxy.size.width,
            proxyHeight: proxy.size.height,
            orientation: self.orientation,
            label: self.label(self.values[index]),
            customStyle: self.customStyle
        )
        .opacity(opacity)
        .onTapGesture {
            withAnimation(.interactiveSpring()) {
                self.baseIndex = index
            }
            withAnimation(.none) {
                self.selection = self.values[index]
            }
        }
    }

    private func updateSelection(from value: DragGesture.Value) {
        let translation = self.orientation == .horizontal ? value.translation.width : value.translation.height
        let offset = translation / self.itemLength
        let newIndex = (CGFloat(self.baseIndex) - offset).rounded()
        let clampedIndex = Int(newIndex.clamped(to: 0.0...CGFloat(self.values.count - 1)))
        if self.values[clampedIndex] != self.selection {
            // Suppress animation on selection writes during drag so that AnyView node replacement (inside custom styles) is instant — no position jump
            withAnimation(.none) {
                self.selection = self.values[clampedIndex]
            }
        }
    }

    @ViewBuilder
    private func itemStack<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if self.orientation == .horizontal {
            HStack(spacing: 0.0, content: content)
        } else {
            VStack(spacing: 0.0, content: content)
        }
    }
}

// MARK: - Item view

/// A concrete View struct for each scroll wheel item.
/// Using a named struct (rather than inline construction) gives SwiftUI a stable
/// view identity so that changes to `isSelected` or `distance` update the existing
/// node rather than replacing it, avoiding implicit insertion/removal transitions.
private struct ScrollWheelItemView<Label: View>: View {
    let isSelected: Bool
    let distance: CGFloat
    let itemLength: CGFloat
    let proxyWidth: CGFloat
    let proxyHeight: CGFloat
    let orientation: PickerOrientation
    let label: Label
    let customStyle: AnyPickerScrollWheelStyle?

    var body: some View {
        let itemContent = self.label
            .frame(
                width: self.orientation == .horizontal ? self.itemLength : self.proxyWidth,
                height: self.orientation == .vertical ? self.itemLength : self.proxyHeight
            )
        let configuration = PickerScrollWheelStyleConfiguration(items: [
            PickerScrollWheelStyleConfiguration.Item(
                label: AnyView(itemContent),
                isSelected: self.isSelected,
                distanceFromCenter: self.distance
            )
        ])
        if let customStyle {
            customStyle.makeBody(configuration: configuration)
        } else {
            DefaultScrollWheelStyle().makeBody(configuration: configuration)
        }
    }
}

#Preview("Horizontal") {
    @Previewable @State var selected = 50
    let values = Array(0...100)
    VStack {
        Text("\(selected)")
            .font(.body.monospacedDigit())
        ScrollWheelRenderer(selection: $selected, values: values) { value in
            Text("\(value)")
        }
        .pickerOrientation(.horizontal)
        .frame(height: 30.0)
    }
}

#Preview("Vertical") {
    @Previewable @State var selected = 50
    let values = Array(0...100)
    HStack {
        Text("\(selected)")
            .font(.body.monospacedDigit())
        ScrollWheelRenderer(selection: $selected, values: values) { value in
            Text("\(value)")
        }
        .pickerOrientation(.vertical)
        .frame(width: 30.0)
    }
}
