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
    @State private var weekdayByTemplateID: [UUID: Int] = [:]
    
    init(trainingBlock: TrainingBlock, startDate: Date = Date(), onSaved: @escaping () -> Void) {
        self.trainingBlock = trainingBlock
        self.onSaved = onSaved
        _startDate = State(initialValue: startDate)
    }
    
    private var templates: [WorkoutTemplate] {
        (trainingBlock.workoutTemplates ?? []).sorted {
            if $0.createdAt != $1.createdAt {
                return $0.createdAt < $1.createdAt
            }
            
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }
    
    private var weekdayNames: [String] {
        Calendar.current.weekdaySymbols
    }
    
    private func weekday(for template: WorkoutTemplate) -> Int {
        weekdayByTemplateID[template.id] ?? defaultWeekday(for: template)
    }
    
    // The first workout lands on the preferred first day, the next one on the following day, and so on.
    private func defaultWeekday(for template: WorkoutTemplate) -> Int {
        let index = templates.firstIndex { $0.id == template.id } ?? 0
        
        return ((firstWeekday - 1 + index) % 7) + 1
    }
    
    private var hasDuplicateWeekdays: Bool {
        let weekdays = templates.map { weekday(for: $0) }
        
        return Set(weekdays).count != weekdays.count
    }
    
    private var endDate: Date? {
        let calendar = Calendar.current
        
        return templates
            .compactMap { template in
                calendar.date(
                    byAdding: .weekOfYear,
                    value: numberOfWeeks - 1,
                    to: WorkoutScheduling.firstOccurrence(of: weekday(for: template), onOrAfter: startDate)
                )
            }
            .max()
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
                ForEach(templates) { template in
                    Picker(template.name, selection: weekdayBinding(for: template)) {
                        ForEach(1...7, id: \.self) { weekday in
                            Text(weekdayNames[weekday - 1]).tag(weekday)
                        }
                    }
                }
            } header: {
                Text("workouts".localized(comment: "Workouts"))
            } footer: {
                if hasDuplicateWeekdays {
                    Text("duplicate_weekdays_warning".localized(comment: "Two workouts are on the same day. Pick a different day for each workout."))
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
                .disabled(templates.isEmpty || hasDuplicateWeekdays)
            }
        }
    }
    
    private func weekdayBinding(for template: WorkoutTemplate) -> Binding<Int> {
        Binding(
            get: { weekday(for: template) },
            set: { weekdayByTemplateID[template.id] = $0 }
        )
    }
    
    private func save() {
        let groupID = UUID()
        
        for template in templates {
            let weekday = weekday(for: template)
            
            WorkoutScheduling.insertSchedule(
                template: template,
                weekday: weekday,
                firstDate: WorkoutScheduling.firstOccurrence(of: weekday, onOrAfter: startDate),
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
