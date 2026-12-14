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

/// Activity length: up to 2 hours in 5-minute steps ("45 min"), then every
/// 30 minutes up to 8 hours ("2 h", "2 h 30 min", "3 h" …)
enum DurationChoice {
    static let values = Array(stride(from: 0, to: 120, by: 5)) + Array(stride(from: 120, through: 480, by: 30))

    static func text(_ minutes: Int) -> String {
        guard minutes >= 120 else { return "\(minutes) min" }
        let h = minutes / 60, m = minutes % 60
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }

    /// The closest value on the wheel (for activities saved before the wheel)
    static func nearest(_ minutes: Int) -> Int {
        values.min(by: { abs($0 - minutes) < abs($1 - minutes) }) ?? 60
    }
}
