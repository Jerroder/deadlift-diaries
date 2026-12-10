//
//  ApplyProgramView.swift
//  Deadlift Diaries
//

/* Schedules every workout of a TrainingBlock at once, one weekday per workout */

import SwiftData
import SwiftUI

// Sheet presentation (Overview).
struct ApplyProgramView: View {
    @Environment(\.dismiss) private var dismiss
    
    let trainingBlock: TrainingBlock
    
    var body: some View {
        NavigationStack {
            ApplyProgramForm(trainingBlock: trainingBlock, onSaved: { dismiss() })
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("", systemImage: "xmark") {
                            dismiss()
                        }
                    }
                }
        }
    }
}

// The form itself, also pushed from AddWorkoutView.
struct ApplyProgramForm: View {
    @Environment(\.modelContext) private var modelContext
    
    @AppStorage("firstWeekday") private var firstWeekday: Int = 2
    
    let trainingBlock: TrainingBlock
    let onSaved: () -> Void
    
    @State private var startDate: Date
    @State private var numberOfWeeks: Int = 4
    @State private var entries: [Entry]
    
    private struct Entry: Identifiable {
        let id = UUID()
        let template: WorkoutTemplate
        var weekday: Int
    }
    
    init(trainingBlock: TrainingBlock, startDate: Date = Date(), onSaved: @escaping () -> Void) {
        self.trainingBlock = trainingBlock
        self.onSaved = onSaved
        _startDate = State(initialValue: startDate)
        
        // The first workout lands on the preferred first day, the next one on the following day, and so on.
        let storedFirstWeekday = UserDefaults.standard.integer(forKey: "firstWeekday")
        let first = (1...7).contains(storedFirstWeekday) ? storedFirstWeekday : 2
        
        let sortedTemplates = (trainingBlock.workoutTemplates ?? []).sorted {
            if $0.createdAt != $1.createdAt {
                return $0.createdAt < $1.createdAt
            }
            
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        
        _entries = State(initialValue: sortedTemplates.enumerated().map { index, template in
            Entry(template: template, weekday: ((first - 1 + index) % 7) + 1)
        })
    }
    
    private var availableTemplates: [WorkoutTemplate] {
        (trainingBlock.workoutTemplates ?? []).sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }
    
    private var weekdayNames: [String] {
        Calendar.current.weekdaySymbols
    }
    
    private var hasDuplicateWeekdays: Bool {
        let weekdays = entries.map(\.weekday)
        
        return Set(weekdays).count != weekdays.count
    }
    
    private var endDate: Date? {
        let calendar = Calendar.current
        
        return entries
            .compactMap { entry in
                calendar.date(
                    byAdding: .weekOfYear,
                    value: numberOfWeeks - 1,
                    to: WorkoutScheduling.firstOccurrence(of: entry.weekday, onOrAfter: startDate)
                )
            }
            .max()
    }
    
    // First weekday, starting from the preferred one, that no entry uses yet.
    private func nextFreeWeekday() -> Int {
        let used = Set(entries.map(\.weekday))
        
        for offset in 0..<7 {
            let weekday = ((firstWeekday - 1 + offset) % 7) + 1
            
            if !used.contains(weekday) {
                return weekday
            }
        }
        
        return firstWeekday
    }
    
    var body: some View {
        Form {
            Section {
                DatePicker("start_date".localized(comment: "Start Date"), selection: $startDate, displayedComponents: .date)
                
                Stepper(value: $numberOfWeeks, in: 1...52) {
                    HStack {
                        Text("duration".localized(comment: "Duration"))
                        
                        Spacer()
                        
                        Text("x_week".localized(with: numberOfWeeks, comment: "x week(s)"))
                            .foregroundStyle(.secondary)
                    }
                }
                
                if let endDate {
                    HStack {
                        Text("ends".localized(comment: "Ends"))
                        
                        Spacer()
                        
                        Text(endDate.formatted(.dateTime.month(.abbreviated).day().year()))
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("schedule".localized(comment: "Schedule"))
            }
            
            Section {
                ForEach($entries) { $entry in
                    Picker(entry.template.name, selection: $entry.weekday) {
                        ForEach(1...7, id: \.self) { weekday in
                            Text(weekdayNames[weekday - 1]).tag(weekday)
                        }
                    }
                }
                .onDelete { offsets in
                    entries.remove(atOffsets: offsets)
                }
                
                Menu {
                    ForEach(availableTemplates) { template in
                        Button(template.name) {
                            entries.append(Entry(template: template, weekday: nextFreeWeekday()))
                        }
                    }
                } label: {
                    Label("add_workout".localized(comment: "Add Workout"), systemImage: "plus")
                }
            } header: {
                Text("workouts".localized(comment: "Workouts"))
            } footer: {
                if hasDuplicateWeekdays {
                    Text("duplicate_weekdays_warning".localized(comment: "Two workouts are on the same day. Pick a different day for each workout or swipe to remove one."))
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle(trainingBlock.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("", systemImage: "checkmark") {
                    save()
                }
                .disabled(entries.isEmpty || hasDuplicateWeekdays)
            }
        }
    }
    
    private func save() {
        let groupID = UUID()
        
        for entry in entries {
            WorkoutScheduling.insertSchedule(
                template: entry.template,
                weekday: entry.weekday,
                firstDate: WorkoutScheduling.firstOccurrence(of: entry.weekday, onOrAfter: startDate),
                numberOfWeeks: numberOfWeeks,
                groupID: groupID,
                in: modelContext
            )
        }
        
        do {
            try modelContext.save()
            onSaved()
        } catch {
            print("Failed to save program schedule: \(error)")
        }
    }
}
