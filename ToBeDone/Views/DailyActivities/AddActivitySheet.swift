//
//  AddActivitySheet.swift
//  ToBeDone
//

import SwiftUI
import SwiftData

// MARK: - Add Sheet
struct AddActivitySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name: String = ""
    @State private var details: String = ""
    @State private var duration: Double = 60
    @State private var date: Date
    /// Only one kind of repeat at a time (Never, Daily, Weekly, Every 2 weeks, Monthly, Yearly)
    @State private var repeatKind: RepeatKind = .never
    /// How many times, chosen on a scroll wheel like the hours
    @State private var repeatCount: Int = 1
    @State private var showCountWheel = false
    @State private var showingOverlapAlert = false
    @State private var pendingItems: [ActivityItem] = []
    @State private var remindBefore = false
    @State private var remindMinutes = 30

    var onSave: ([ActivityItem]) -> Void

    init(defaultDate: Date, onSave: @escaping ([ActivityItem]) -> Void) {
        // Set default time to 10:00 ONLY when creating a new activity
            let cal = Calendar.current
            let tenAM = cal.date(
                bySettingHour: 10,
                minute: 0,
                second: 0,
                of: defaultDate
            ) ?? defaultDate
        self._date = State(initialValue: tenAM)
        self.onSave = onSave
        }

    private func overlaps(_ newItem: ActivityItem, in existing: [ActivityItem]) -> Bool {
        let cal = Calendar.current

        for item in existing {
            if cal.isDate(item.date, inSameDayAs: newItem.date) {
                let startA = item.date
                let endA = item.date.addingTimeInterval(TimeInterval(item.durationMinutes * 60))

                let startB = newItem.date
                let endB = newItem.date.addingTimeInterval(TimeInterval(newItem.durationMinutes * 60))

                if startA < endB && startB < endA {
                    return true
                }
            }
        }
        return false
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("When") {
                    DatePicker("Date", selection: $date, displayedComponents: [.date, .hourAndMinute])
                    // One choice only: picking a repeat replaces the previous one
                    Picker("Repeat", selection: $repeatKind) {
                        ForEach(RepeatKind.allCases) { Text($0.title).tag($0) }
                    }
                    .onChange(of: repeatKind) { _, kind in
                        repeatCount = kind.defaultCount
                        withAnimation { showCountWheel = kind != .never }
                    }
                    if repeatKind != .never {
                        // Tap to open or close the scroll wheel
                        Button {
                            withAnimation { showCountWheel.toggle() }
                        } label: {
                            HStack {
                                Text("For").foregroundStyle(.primary)
                                Spacer()
                                Text(repeatKind.countText(repeatCount))
                                    .foregroundStyle(showCountWheel ? Color.accentColor : Color.secondary)
                            }
                        }
                        if showCountWheel {
                            Picker("For", selection: $repeatCount) {
                                ForEach(1...repeatKind.maxCount, id: \.self) { n in
                                    Text(repeatKind.countText(n)).tag(n)
                                }
                            }
                            .pickerStyle(.wheel)
                            .labelsHidden()
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                Section("Activity") {
                    TextField("Name", text: $name)
                    TextField("Description", text: $details, axis: .vertical).lineLimit(1...3)
                    HStack {
                        Text("Duration")
                        Spacer()
                        Stepper(value: $duration, in: 0...480, step: 5) { Text("\(Int(duration)) min") }
                    }
                }
                Section {
                    // Optional early reminder: "… is starting in 2 days and 30 min"
                    ReminderBeforeRows(isOn: $remindBefore, minutesBefore: $remindMinutes, start: date)
                } footer: {
                    if repeatKind != .never && remindBefore {
                        Text("Every repeat gets the same reminder before its start.")
                    }
                }
            }
            .navigationTitle("New Activity")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }

                        // Build every occurrence first: 1 item, or one per repeat.
                        // Each one is counted from the first date, so a monthly activity on
                        // the 31st falls on the last day of shorter months.
                        let count = repeatKind == .never ? 1 : repeatCount
                        let sid: UUID? = repeatKind == .never ? nil : UUID()
                        let repeatWeekly = repeatKind == .weekly
                        var newItems: [ActivityItem] = []
                        for w in 0..<count {
                            let next = repeatKind.date(number: w, from: date)
                            newItems.append(ActivityItem(
                                date: next,
                                name: trimmed,
                                details: details,
                                durationMinutes: Int(duration),
                                seriesId: sid,
                                repeatsWeekly: repeatWeekly,
                                repeatWeeks: repeatWeekly ? count : 0
                            ))
                            if remindBefore && remindMinutes > 0 {
                                newItems[newItems.count - 1].reminderMinutes = remindMinutes
                            }
                        }

                        // ⭐ OVERLAP CHECK — if any occurrence overlaps, ask once for the whole set.
                        // (Before, "Create Anyway" saved only the overlapping week and dropped the others.)
                        let existing = (try? modelContext.fetch(FetchDescriptor<ActivityItem>())) ?? []
                        if newItems.contains(where: { overlaps($0, in: existing) }) {
                            pendingItems = newItems
                            showingOverlapAlert = true
                        } else {
                            onSave(newItems)
                            dismiss()
                        }
                    }

                    .buttonStyle(.borderedProminent)   // blue Save button
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .alert("Activity Overlaps", isPresented: $showingOverlapAlert) {
                        Button("Create Anyway") {
                            onSave(pendingItems)
                            pendingItems = []
                            dismiss()
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("This activity overlaps an existing one.")
                    }
                }

            }
        }
    }

}

// MARK: - Repeat options

enum RepeatKind: String, CaseIterable, Identifiable {
    case never, daily, weekly, biweekly, monthly, yearly
    var id: String { rawValue }

    var title: String {
        switch self {
        case .never: return "Never"
        case .daily: return "Daily"
        case .weekly: return "Weekly"
        case .biweekly: return "Every 2 weeks"
        case .monthly: return "Monthly"
        case .yearly: return "Yearly"
        }
    }

    /// Daily 100 days, weekly 1 year, every 2 weeks and monthly 3 years, yearly 50 years
    var maxCount: Int {
        switch self {
        case .never: return 1
        case .daily: return 100
        case .weekly: return 52
        case .biweekly: return 78
        case .monthly: return 36
        case .yearly: return 50
        }
    }

    var defaultCount: Int {
        switch self {
        case .never: return 1
        case .daily: return 7
        case .weekly: return 4
        case .biweekly: return 6
        case .monthly: return 12
        case .yearly: return 5
        }
    }

    /// "7 days", "12 months", "1 year"; every 2 weeks counts the times ("6 times · 12 weeks")
    func countText(_ n: Int) -> String {
        switch self {
        case .never: return ""
        case .daily: return "\(n) day" + (n == 1 ? "" : "s")
        case .weekly: return "\(n) week" + (n == 1 ? "" : "s")
        case .biweekly: return (n == 1 ? "1 time" : "\(n) times") + " · \(n * 2) weeks"
        case .monthly: return "\(n) month" + (n == 1 ? "" : "s")
        case .yearly: return "\(n) year" + (n == 1 ? "" : "s")
        }
    }

    /// The date of repeat number `number` (0 = the first one)
    func date(number: Int, from start: Date, calendar cal: Calendar = .current) -> Date {
        let result: Date?
        switch self {
        case .never: result = start
        case .daily: result = cal.date(byAdding: .day, value: number, to: start)
        case .weekly: result = cal.date(byAdding: .weekOfYear, value: number, to: start)
        case .biweekly: result = cal.date(byAdding: .weekOfYear, value: number * 2, to: start)
        case .monthly: result = cal.date(byAdding: .month, value: number, to: start)
        case .yearly: result = cal.date(byAdding: .year, value: number, to: start)
        }
        return result ?? start
    }
}
