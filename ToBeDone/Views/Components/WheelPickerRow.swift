//
//  WheelPickerRow.swift
//  ToBeDone
//
//  A form row like the time picker: the label in black, the value in grey.
//  Tap the row to open a scroll wheel below it; tap again to close it.
//

import SwiftUI

struct WheelPickerRow: View {
    let title: String
    @Binding var selection: Int
    let values: [Int]
    let text: (Int) -> String
    @Binding var isOpen: Bool

    var body: some View {
        Button {
            withAnimation { isOpen.toggle() }
        } label: {
            HStack {
                Text(title).foregroundStyle(Color.primary)        // black (white in dark mode)
                Spacer()
                Text(text(selection)).foregroundStyle(Color.secondary)   // grey
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        if isOpen {
            Picker(title, selection: $selection) {
                ForEach(values, id: \.self) { Text(text($0)).tag($0) }
            }
            .pickerStyle(.wheel)
            .labelsHidden()
            .frame(maxWidth: .infinity)
        }
    }
}

/// Activity length: 0 to 8 hours in 5-minute steps
enum DurationChoice {
    static let values = Array(stride(from: 0, through: 480, by: 5))
    static func text(_ minutes: Int) -> String { "\(minutes) min" }
}
