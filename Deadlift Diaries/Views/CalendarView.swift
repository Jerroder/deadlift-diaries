//
//  CalendarView.swift
//  Deadlift Diaries
//
//  Created by Jerroder on 2026-09-13.
//

import SwiftData
import SwiftUI

enum AddExerciseMode {
    case normal(order: Int)
    case superset(with: WorkoutExercise)
    case edit(WorkoutExercise)
}

struct ScheduledWorkoutCard: View {
    let scheduledWorkout: ScheduledWorkout
    
    private var workoutTemplate: WorkoutTemplate? {
        scheduledWorkout.workoutTemplate
    }
    
    private var exercises: [WorkoutExercise] {
        (scheduledWorkout.exercises ?? []).sorted {
            if $0.order != $1.order {
                return $0.order < $1.order
            }
            
            return ($0.supersetPosition?.rawValue ?? 0) < ($1.supersetPosition?.rawValue ?? 0)
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(workoutTemplate?.name ?? "workout".localized(comment: "Workout"))
                            .font(.headline)
                            .foregroundStyle(.primary)
                        
                        if let trainingBlock = workoutTemplate?.trainingBlock {
                            Text("(\(trainingBlock.name))")
                                .font(.subheadline)
                                .foregroundStyle(trainingBlock.color)
                        }
                    }
                    
                    if let notes = workoutTemplate?.notes, !notes.isEmpty {
                        Text(notes)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            }
            
            if !exercises.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(exercises) { workoutExercise in
                        WorkoutExerciseRow(workoutExercise: workoutExercise)
                    }
                }
                .padding(.leading, 16)
            }
        }
    }
    
    struct WorkoutExerciseRow: View {
        let workoutExercise: WorkoutExercise
        var onShowHistory: (() -> Void)? = nil
        
        private var exerciseName: String {
            workoutExercise.exercise?.name ?? "unknown_exercise".localized(comment: "Unknown Exercise")
        }
        
        var body: some View {
            HStack(alignment: .top, spacing: 16) {
                Rectangle()
                    .fill(Color.secondary.opacity(0.25))
                    .frame(width: 1)
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(exerciseName)
                        .font(.body)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)
                    
                    Text(targetDescription)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
                
                Spacer()
                
                if let onShowHistory {
                    Button(action: onShowHistory) {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.borderless)
                    .frame(maxHeight: .infinity)
                }
            }
        }
        
        private var targetDescription: String {
            let target = formattedTargetValue(for: workoutExercise)
            
            if let weight = workoutExercise.targetWeight {
                return "\(workoutExercise.targetSets) x \(target) @ \(weight.formatted()) kg"
            }
            
            return "\(workoutExercise.targetSets) x \(target)"
        }
    }
}

struct CreateExerciseView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    let existingExercise: Exercise?
    let initialName: String
    let onCreate: (Exercise) -> Void
    
    @State private var name: String
    @State private var isTimeBased: Bool
    @State private var isDistanceBased: Bool
    @State private var notes: String
    
    @FocusState private var focusedField: FocusableField?
    
    private var isEditing: Bool {
        existingExercise != nil
    }
    
    init(existingExercise: Exercise? = nil, initialName: String = "", onCreate: @escaping (Exercise) -> Void) {
        self.existingExercise = existingExercise
        self.initialName = initialName
        self.onCreate = onCreate
        _name = State(initialValue: existingExercise?.name ?? initialName)
        _isTimeBased = State(initialValue: existingExercise?.isTimeBased ?? false)
        _isDistanceBased = State(initialValue: existingExercise?.isDistanceBased ?? false)
        _notes = State(initialValue: existingExercise?.notes ?? "")
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("exercise".localized(comment: "Exercise")) {
                    TextField("name".localized(comment: "Name"), text: $name)
                        .focused($focusedField, equals: .exerciseName)
                    
                    Toggle("time_based".localized(comment: "Time-based"), isOn: $isTimeBased)
                        .onChange(of: isTimeBased) { _, value in
                            if value {
                                isDistanceBased = false
                            }
                        }
                    
                    Toggle("distance_based".localized(comment: "Distance-based"), isOn: $isDistanceBased)
                        .onChange(of: isDistanceBased) { _, value in
                            if value {
                                isTimeBased = false
                            }
                        }
                    
                    TextField("notes".localized(comment: "Notes"), text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                        .focused($focusedField, equals: .notes)
                }
            }
            .withTextFieldToolbarDoneWithChevrons(
                fields: [.exerciseName, .notes],
                focusedField: $focusedField
            )
            .navigationTitle(isEditing ? "edit_exercise".localized(comment: "Edit Exercise") : "new_exercise".localized(comment: "New Exercise"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if isEditing {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("", systemImage: "xmark") {
                            dismiss()
                        }
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("", systemImage: "checkmark") {
                        createExercise()
                    }
                    .tint(.accentColor)
                    .disabled(
                        name
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                            .isEmpty
                    )
                }
            }
        }
    }
    
    private func createExercise() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmedName.isEmpty else {
            return
        }
        
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if let existingExercise {
            existingExercise.name = trimmedName
            existingExercise.isTimeBased = isTimeBased
            existingExercise.isDistanceBased = isDistanceBased
            existingExercise.notes = trimmedNotes
            
            do {
                try modelContext.save()
                onCreate(existingExercise)
                dismiss()
            } catch {
                print("Failed to update exercise: \(error)")
            }
            
            return
        }
        
        let exercise = Exercise(
            name: trimmedName,
            isTimeBased: isTimeBased,
            isDistanceBased: isDistanceBased,
            notes: trimmedNotes
        )
        
        modelContext.insert(exercise)
        
        do {
            try modelContext.save()
            onCreate(exercise)
            dismiss()
        } catch {
            print("Failed to save exercise: \(error)")
        }
    }
}

enum ExpandableTimeField: Equatable {
    case duration
    case rest
    case countdown
}

struct AddExerciseView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    let mode: AddExerciseMode
    let onAdd: (WorkoutExercise) -> Void
    var onRemoveFromSuperset: (() -> Void)? = nil
    
    @Query(sort: \Exercise.name)
    private var exercises: [Exercise]
    
    private let weightUnit: Unit = isMetricSystem() ? Unit(symbol: "kg") : Unit(symbol: "lbs")
    
    @State private var searchText: String = ""
    
    @State private var selectedExercise: Exercise?
    
    @State private var sets: Int = 5
    @State private var reps: Int = 5
    @State private var distance: Int = 0
    @State private var restSeconds: Int
    @State private var timeBeforeNext: Int
    @State private var weight: Double?
    
    @State private var expandedTimeField: ExpandableTimeField?
    
    @State private var exerciseToEdit: Exercise?
    
    @FocusState private var focusedField: FocusableField?
    
    private static let defaultRestSeconds = 120
    private static let defaultTimeBeforeNext = 120
    
    private static let lastUsedRestSecondsKey = "lastUsedRestSeconds"
    private static let lastUsedTimeBeforeNextKey = "lastUsedTimeBeforeNext"
    
    private static var lastUsedRestSeconds: Int {
        let value = UserDefaults.standard.integer(forKey: lastUsedRestSecondsKey)
        return value > 0 ? value : defaultRestSeconds
    }
    
    private static var lastUsedTimeBeforeNext: Int {
        let value = UserDefaults.standard.integer(forKey: lastUsedTimeBeforeNextKey)
        return value > 0 ? value : defaultTimeBeforeNext
    }
    
    init(mode: AddExerciseMode, onAdd: @escaping (WorkoutExercise) -> Void, onRemoveFromSuperset: (() -> Void)? = nil) {
        self.mode = mode
        self.onAdd = onAdd
        self.onRemoveFromSuperset = onRemoveFromSuperset
        
        if case let .edit(workoutExercise) = mode {
            _selectedExercise = State(initialValue: workoutExercise.exercise)
            _sets = State(initialValue: workoutExercise.targetSets)
            _reps = State(initialValue: workoutExercise.targetReps)
            _distance = State(initialValue: workoutExercise.targetDistance)
            _restSeconds = State(initialValue: workoutExercise.restSeconds ?? Self.lastUsedRestSeconds)
            _timeBeforeNext = State(initialValue: workoutExercise.timeBeforeNext ?? Self.lastUsedTimeBeforeNext)
            _weight = State(initialValue: workoutExercise.targetWeight)
        } else {
            _restSeconds = State(initialValue: Self.lastUsedRestSeconds)
            _timeBeforeNext = State(initialValue: Self.lastUsedTimeBeforeNext)
        }
    }
    
    private var filteredExercises: [Exercise] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !query.isEmpty else {
            return exercises
        }
        
        return exercises.filter {
            $0.name.localizedCaseInsensitiveContains(query)
        }
    }
    
    private var isNormalMode: Bool {
        switch mode {
        case .normal:
            return true
        case .edit(let workoutExercise):
            // The second exercise in a superset shares its rest/countdown with the
            // main (first) exercise, same as when it was first added, so only the
            // main exercise gets its own sets/rest/countdown.
            return workoutExercise.supersetPosition != .second
        case .superset:
            return false
        }
    }
    
    private var navigationTitleText: String {
        switch mode {
        case .normal:
            return "add_exercise".localized(comment: "Add Exercise")
        case .superset:
            return "add_superset_exercise".localized(comment: "Add Superset Exercise")
        case .edit:
            return "edit_exercise".localized(comment: "Edit Exercise")
        }
    }
    
    var body: some View {
        NavigationStack {
            Form {
                // MARK: - Exercise
                
                Section("exercise".localized(comment: "Exercise")) {
                    if let selectedExercise {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(selectedExercise.name)
                                    .font(.headline)
                                
                                if selectedExercise.isTimeBased {
                                    Text("time_based".localized(comment: "Time-based"))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                } else if selectedExercise.isDistanceBased {
                                    Text("distance_based".localized(comment: "Distance-based"))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            
                            Spacer()
                            
                            Button("change".localized(comment: "Change")) {
                                self.selectedExercise = nil
                            }
                        }
                    } else {
                        TextField("search_exercises".localized(comment: "Search exercises"), text: $searchText)
                            .focused($focusedField, equals: .exerciseName)
                        
                        if !filteredExercises.isEmpty {
                            ForEach(filteredExercises) { exercise in
                                Button {
                                    selectedExercise = exercise
                                    searchText = ""
                                } label: {
                                    HStack {
                                        Text(exercise.name)
                                            .foregroundStyle(.primary)
                                        
                                        Spacer()
                                        
                                        if exercise.isTimeBased {
                                            Text("time".localized(comment: "Time"))
                                                .font(.caption)
                                                .foregroundStyle(.primary.opacity(0.7))
                                        } else if exercise.isDistanceBased {
                                            Text("distance_label".localized(comment: "Distance"))
                                                .font(.caption)
                                                .foregroundStyle(.primary.opacity(0.7))
                                        }
                                    }
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        deleteExercise(exercise)
                                    } label: {
                                        Label("delete".localized(comment: "Delete"), systemImage: "trash")
                                    }
                                    
                                    Button {
                                        exerciseToEdit = exercise
                                    } label: {
                                        Label("edit".localized(comment: "Edit"), systemImage: "pencil")
                                    }
                                    .tint(.blue)
                                }
                            }
                        }
                        
                        NavigationLink {
                            CreateExerciseView(initialName: searchText) { exercise in
                                selectedExercise = exercise
                            }
                        } label: {
                            Label("create_new_exercise".localized(comment: "Create New Exercise"), systemImage: "plus")
                        }
                    }
                }
                
                // MARK: - Targets
                
                if let selectedExercise {
                    Section("target".localized(comment: "Target")) {
                        if isNormalMode {
                            Stepper(value: $sets, in: 1...20) {
                                HStack {
                                    Text("sets_label".localized(comment: "Sets"))
                                    Spacer()
                                    Text("\(sets)")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        
                        if selectedExercise.isTimeBased {
                            Button {
                                toggleTimeField(.duration)
                            } label: {
                                HStack {
                                    HStack(spacing: 4) {
                                        Text("duration".localized(comment: "Duration"))
                                        Spacer()
                                        Text(formattedSeconds(reps))
                                            .font(.subheadline)
                                            .foregroundColor(Color(UIColor.secondaryLabel))
                                        Image(systemName: expandedTimeField == .duration ? "chevron.up" : "chevron.down")
                                            .font(.caption)
                                    }
                                    
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            
                            if expandedTimeField == .duration {
                                DurationWheelPicker(totalSeconds: $reps)
                            }
                        } else if selectedExercise.isDistanceBased {
                            HStack {
                                Text("distance_label".localized(comment: "Distance"))
                                
                                Spacer()
                                
                                TextField("0", value: $distance, format: .number)
                                    .keyboardType(.numberPad)
                                    .multilineTextAlignment(.trailing)
                                    .focused($focusedField, equals: .exerciseWeight)
                                
                                Text(distanceUnit().symbol)
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            Stepper(value: $reps, in: 1...100) {
                                HStack {
                                    Text("reps_label".localized(comment: "Reps"))
                                    Spacer()
                                    Text("\(reps)")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        
                        HStack {
                            Text("weight_label".localized(comment: "Weight"))
                            
                            Spacer()
                            
                            TextField("optional".localized(comment: "Optional"), value: $weight, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .focused($focusedField, equals: .exerciseWeight)
                            
                            Text(weightUnit.symbol)
                                .foregroundStyle(.secondary)
                        }
                    }
                    
                    if isNormalMode {
                        Section("rest_label".localized(comment: "Rest")) {
                            Button {
                                toggleTimeField(.rest)
                            } label: {
                                HStack {
                                    HStack(spacing: 4) {
                                        Text("rest_label".localized(comment: "Rest"))
                                        Text(" \(formattedRest(restSeconds))")
                                            .font(.subheadline)
                                            .foregroundColor(Color(UIColor.secondaryLabel))
                                        Image(systemName: expandedTimeField == .rest ? "chevron.up" : "chevron.down")
                                            .font(.caption)
                                    }
                                    .fixedSize()
                                    
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            
                            if expandedTimeField == .rest {
                                DurationWheelPicker(totalSeconds: $restSeconds)
                            }
                        }
                        
                        Section("before_next_exercise".localized(comment: "Before Next Exercise")) {
                            Button {
                                toggleTimeField(.countdown)
                            } label: {
                                HStack {
                                    HStack(spacing: 4) {
                                        Text("time_before_next".localized(comment: "Time before next exercise"))
                                        Text(" \(formattedRest(timeBeforeNext))")
                                            .font(.subheadline)
                                            .foregroundColor(Color(UIColor.secondaryLabel))
                                        Image(systemName: expandedTimeField == .countdown ? "chevron.up" : "chevron.down")
                                            .font(.caption)
                                    }
                                    .fixedSize()
                                    
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            
                            if expandedTimeField == .countdown {
                                DurationWheelPicker(totalSeconds: $timeBeforeNext)
                            }
                        }
                    }
                }
                
                if let onRemoveFromSuperset {
                    Section {
                        Button(role: .destructive) {
                            onRemoveFromSuperset()
                            dismiss()
                        } label: {
                            Label("remove_from_superset".localized(comment: "Remove from Superset"), systemImage: "link.badge.minus")
                        }
                    }
                }
            }
            .withTextFieldToolbarDoneWithChevrons(
                fields: [.exerciseName, .exerciseWeight],
                focusedField: $focusedField
            )
            .navigationTitle(navigationTitleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("", systemImage: "xmark") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("", systemImage: "checkmark") {
                        addExercise()
                    }
                    .tint(.accentColor)
                    .disabled(selectedExercise == nil)
                }
            }
        }
        .sheet(item: $exerciseToEdit) { exercise in
            CreateExerciseView(existingExercise: exercise) { _ in }
        }
    }
    
    // MARK: - Delete
    
    private func deleteExercise(_ exercise: Exercise) {
        modelContext.delete(exercise)
        try? modelContext.save()
    }
    
    // MARK: - Add
    
    private func addExercise() {
        guard let exercise = selectedExercise else {
            return
        }
        
        switch mode {
        case .normal(let order):
            let workoutExercise = WorkoutExercise(
                exercise: exercise,
                order: order,
                targetSets: sets,
                targetReps: exercise.isDistanceBased ? 0 : reps,
                targetDistance: exercise.isDistanceBased ? distance : 0,
                targetWeight: weight,
                restSeconds: restSeconds,
                timeBeforeNext: timeBeforeNext
            )
            
            persistLastUsedTimings()
            onAdd(workoutExercise)
            
        case .superset(let baseExercise):
            let workoutExercise = WorkoutExercise(
                exercise: exercise,
                order: baseExercise.order,
                targetSets: baseExercise.targetSets,
                targetReps: exercise.isDistanceBased ? 0 : reps,
                targetDistance: exercise.isDistanceBased ? distance : 0,
                targetWeight: weight,
                restSeconds: baseExercise.restSeconds,
                timeBeforeNext: nil
            )
            
            onAdd(workoutExercise)
            
        case .edit(let workoutExercise):
            workoutExercise.exercise = exercise
            workoutExercise.targetSets = sets
            workoutExercise.targetReps = exercise.isDistanceBased ? 0 : reps
            workoutExercise.targetDistance = exercise.isDistanceBased ? distance : 0
            workoutExercise.targetWeight = weight
            workoutExercise.restSeconds = restSeconds
            workoutExercise.timeBeforeNext = timeBeforeNext
            
            persistLastUsedTimings()
            onAdd(workoutExercise)
        }
        
        dismiss()
    }
    
    private func persistLastUsedTimings() {
        UserDefaults.standard.set(restSeconds, forKey: Self.lastUsedRestSecondsKey)
        UserDefaults.standard.set(timeBeforeNext, forKey: Self.lastUsedTimeBeforeNextKey)
    }
    
    // MARK: - Expandable Time Fields
    
    private func toggleTimeField(_ field: ExpandableTimeField) {
        withAnimation {
            expandedTimeField = expandedTimeField == field ? nil : field
        }
    }
    
    // MARK: - Formatting
    
    private func formattedRest(_ seconds: Int) -> String {
        if seconds < 60 {
            return "\(seconds)s"
        }
        
        let minutes = seconds / 60
        let remaining = seconds % 60
        
        if remaining == 0 {
            return "\(minutes)m"
        }
        
        return "\(minutes)m \(remaining)s"
    }
}

struct CreateTrainingBlockView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @Query private var existingBlocks: [TrainingBlock]
    
    let existingBlock: TrainingBlock?
    let onCreate: (TrainingBlock) -> Void
    
    @State private var name: String
    @State private var notes: String
    @State private var color: Color
    
    @FocusState private var focusedField: FocusableField?
    
    private var isEditing: Bool {
        existingBlock != nil
    }
    
    init(existingBlock: TrainingBlock? = nil, onCreate: @escaping (TrainingBlock) -> Void) {
        self.existingBlock = existingBlock
        self.onCreate = onCreate
        _name = State(initialValue: existingBlock?.name ?? "")
        _notes = State(initialValue: existingBlock?.notes ?? "")
        _color = State(initialValue: existingBlock?.color ?? Color(hex: TrainingBlock.defaultColorHex))
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("name".localized(comment: "Name"), text: $name)
                        .focused($focusedField, equals: .mesocycleName)
                    
                    TextField("notes".localized(comment: "Notes"), text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                        .focused($focusedField, equals: .notes)
                    
                    ColorPicker("color".localized(comment: "Color"), selection: $color, supportsOpacity: false)
                } header: {
                    Text("program".localized(comment: "Program"))
                } footer: {
                    Text("program_name_footer".localized(comment: "Just a name to group templates under, so their exercise history is tracked separately from other programs."))
                }
            }
            .withTextFieldToolbarDoneWithChevrons(
                fields: [.mesocycleName, .notes],
                focusedField: $focusedField
            )
            .navigationTitle(isEditing ? "edit_program".localized(comment: "Edit Program") : "new_program".localized(comment: "New Program"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("", systemImage: "xmark") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("", systemImage: "checkmark") {
                        createTrainingBlock()
                    }
                    .tint(.accentColor)
                    .disabled(
                        name
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                            .isEmpty
                    )
                }
            }
        }
    }
    
    private func createTrainingBlock() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmedName.isEmpty else {
            return
        }
        
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if let existingBlock {
            existingBlock.name = trimmedName
            existingBlock.notes = trimmedNotes
            existingBlock.colorHex = color.toHex()
            
            do {
                try modelContext.save()
                onCreate(existingBlock)
                dismiss()
            } catch {
                print("Failed to update training block: \(error)")
            }
            
            return
        }
        
        if let existing = existingBlocks.first(where: {
            $0.name.localizedCaseInsensitiveCompare(trimmedName) == .orderedSame
        }) {
            onCreate(existing)
            dismiss()
            return
        }
        
        let trainingBlock = TrainingBlock(
            name: trimmedName,
            startDate: Date(),
            orderIndex: existingBlocks.count,
            notes: trimmedNotes,
            colorHex: color.toHex()
        )
        
        modelContext.insert(trainingBlock)
        
        do {
            try modelContext.save()
            onCreate(trainingBlock)
            dismiss()
        } catch {
            print("Failed to save training block: \(error)")
        }
    }
}

enum TemplateExerciseRow: Identifiable {
    case single(WorkoutExercise)
    case superset(first: WorkoutExercise, second: WorkoutExercise)
    
    var id: UUID {
        switch self {
        case .single(let exercise):
            return exercise.id
            
        case .superset(let first, _):
            return first.supersetID ?? first.id
        }
    }
}

private struct SupersetExerciseRow: View {
    let first: WorkoutExercise
    let second: WorkoutExercise
    let onEdit: (WorkoutExercise) -> Void
    let onUnlink: () -> Void
    
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            exerciseInfo(first, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture {
                    onEdit(first)
                }
            
            Image(systemName: "link")
                .font(.caption)
                .foregroundStyle(.secondary)
            
            exerciseInfo(second, alignment: .trailing)
                .contentShape(Rectangle())
                .onTapGesture {
                    onEdit(second)
                }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                onUnlink()
            } label: {
                Label("unlink".localized(comment: "Unlink"), systemImage: "link.badge.minus")
            }
            .tint(.orange)
        }
    }
    
    @ViewBuilder
    private func exerciseInfo(_ workoutExercise: WorkoutExercise, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            Text(workoutExercise.exercise?.name ?? "unknown_exercise".localized(comment: "Unknown Exercise"))
            
            Text("\(workoutExercise.targetSets) x \(formattedTargetValue(for: workoutExercise))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }
}

struct CreateWorkoutTemplateView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    let existingTemplate: WorkoutTemplate?
    let duplicateFrom: WorkoutTemplate?
    
    // MARK: - Workout
    
    @State private var name: String
    @State private var notes: String
    
    // MARK: - Program
    
    @Query(sort: \TrainingBlock.orderIndex)
    private var trainingBlocks: [TrainingBlock]
    
    @State private var selectedTrainingBlock: TrainingBlock?
    @State private var showCreateTrainingBlockSheet: Bool = false
    @State private var trainingBlockToEdit: TrainingBlock?
    @State private var showProgramOptions: Bool = false
    
    // MARK: - Exercises
    
    @State private var workoutExercises: [WorkoutExercise]
    @State private var exercisesToDelete: [WorkoutExercise] = []
    @State private var showAddExerciseSheet: Bool = false
    
    @State private var supersetBaseExercise: WorkoutExercise?
    @State private var exerciseToEdit: WorkoutExercise?
    @State private var editMode: EditMode = .inactive
    
    @FocusState private var focusedField: FocusableField?
    
    let onCreate: (WorkoutTemplate) -> Void
    
    private var isEditing: Bool {
        existingTemplate != nil
    }
    
    private var isDuplicating: Bool {
        duplicateFrom != nil
    }
    
    private let originalExerciseIDs: Set<UUID>
    private let originalSnapshots: [UUID: WorkoutExercise.Snapshot]
    
    init(existingTemplate: WorkoutTemplate? = nil, duplicateFrom: WorkoutTemplate? = nil, onCreate: @escaping (WorkoutTemplate) -> Void) {
        self.existingTemplate = existingTemplate
        self.duplicateFrom = duplicateFrom
        self.onCreate = onCreate
        
        if let duplicateFrom {
            _name = State(initialValue: "template_copy_name".localized(with: duplicateFrom.name, comment: "%@ Copy"))
            _notes = State(initialValue: duplicateFrom.notes ?? "")
            _selectedTrainingBlock = State(initialValue: duplicateFrom.trainingBlock)
            _workoutExercises = State(initialValue: Self.duplicatedExercises(from: duplicateFrom))
        } else {
            _name = State(initialValue: existingTemplate?.name ?? "")
            _notes = State(initialValue: existingTemplate?.notes ?? "")
            _selectedTrainingBlock = State(initialValue: existingTemplate?.trainingBlock)
            _workoutExercises = State(initialValue: existingTemplate?.exercises ?? [])
        }
        
        originalExerciseIDs = Set(existingTemplate?.exercises?.map(\.id) ?? [])
        originalSnapshots = Dictionary(uniqueKeysWithValues: (existingTemplate?.exercises ?? []).map { ($0.id, $0.snapshot) })
    }
    
    private static func duplicatedExercises(from template: WorkoutTemplate) -> [WorkoutExercise] {
        let sourceExercises = (template.exercises ?? []).sorted {
            if $0.order != $1.order {
                return $0.order < $1.order
            }
            
            return ($0.supersetPosition?.rawValue ?? 0) < ($1.supersetPosition?.rawValue ?? 0)
        }
        
        var supersetIDMap: [UUID: UUID] = [:]
        
        return sourceExercises.compactMap { source in
            guard let exercise = source.exercise else {
                return nil
            }
            
            let newSupersetID = source.supersetID.map { oldSupersetID in
                supersetIDMap[oldSupersetID] ?? {
                    let generated = UUID()
                    supersetIDMap[oldSupersetID] = generated
                    return generated
                }()
            }
            
            return WorkoutExercise(
                exercise: exercise,
                order: source.order,
                targetSets: source.targetSets,
                targetReps: source.targetReps,
                targetDistance: source.targetDistance,
                targetWeight: source.targetWeight,
                restSeconds: source.restSeconds,
                timeBeforeNext: source.timeBeforeNext,
                supersetID: newSupersetID,
                supersetPosition: source.supersetPosition
            )
        }
    }
    
    var body: some View {
        NavigationStack {
            Form {
                // MARK: - Workout
                
                Section {
                    TextField("workout_name".localized(comment: "Workout Name"), text: $name)
                        .focused($focusedField, equals: .workoutName)
                    
                    TextField("notes".localized(comment: "Notes"), text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                        .focused($focusedField, equals: .notes)
                } header: {
                    Text("workout".localized(comment: "Workout"))
                }
                
                // MARK: - Program
                
                Section {
                    if showProgramOptions {
                        Button {
                            withAnimation {
                                selectedTrainingBlock = nil
                                showProgramOptions = false
                            }
                        } label: {
                            HStack {
                                Text("no_program".localized(comment: "No Program"))
                                    .foregroundStyle(.primary)
                                
                                Spacer()
                                
                                if selectedTrainingBlock == nil {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        
                        ForEach(trainingBlocks) { block in
                            HStack {
                                Button {
                                    withAnimation {
                                        selectedTrainingBlock = block
                                        showProgramOptions = false
                                    }
                                } label: {
                                    HStack {
                                        Text(block.name)
                                            .foregroundStyle(.primary)
                                        
                                        Spacer()
                                        
                                        if selectedTrainingBlock?.id == block.id {
                                            Image(systemName: "checkmark")
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                
                                Button {
                                    trainingBlockToEdit = block
                                } label: {
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.borderless)
                                .padding(.leading, 8)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    deleteTrainingBlock(block)
                                } label: {
                                    Label("delete".localized(comment: "Delete"), systemImage: "trash")
                                }
                            }
                        }
                        
                        Button {
                            showCreateTrainingBlockSheet = true
                        } label: {
                            Label("create_new_program".localized(comment: "Create New Program"), systemImage: "plus")
                        }
                    } else {
                        Button {
                            withAnimation {
                                showProgramOptions = true
                            }
                        } label: {
                            HStack {
                                Text("program".localized(comment: "Program"))
                                    .foregroundStyle(.primary)
                                
                                Spacer()
                                
                                Text(selectedTrainingBlock?.name ?? "none".localized(comment: "None"))
                                    .foregroundStyle(.primary)
                            }
                        }
                    }
                } header: {
                    Text("program".localized(comment: "Program"))
                } footer: {
                    Text("template_program_footer".localized(comment: "Optional. Keeps this template's exercise history separate from other programs."))
                }
                
                // MARK: - Exercises
                
                Section {
                    ForEach(templateExerciseRows) { row in
                        switch row {
                        case .single(let workoutExercise):
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(workoutExercise.exercise?.name ?? "unknown_exercise".localized(comment: "Unknown Exercise"))
                                    
                                    Text("\(workoutExercise.targetSets) x \(formattedTargetValue(for: workoutExercise))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    exerciseToEdit = workoutExercise
                                }
                                
                                Spacer()
                                
                                Button {
                                    supersetBaseExercise = workoutExercise
                                } label: {
                                    Image(systemName: "link.badge.plus")
                                }
                                .buttonStyle(.borderless)
                            }
                            .contentShape(Rectangle())
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    delete(row)
                                } label: {
                                    Label("delete".localized(comment: "Delete"), systemImage: "trash")
                                }
                                
                                Button {
                                    exerciseToEdit = workoutExercise
                                } label: {
                                    Label("edit".localized(comment: "Edit"), systemImage: "pencil")
                                }
                                .tint(.blue)
                            }
                            
                        case .superset(let first, let second):
                            SupersetExerciseRow(first: first, second: second, onEdit: { exercise in
                                exerciseToEdit = exercise
                            }, onUnlink: {
                                unlinkSuperset(first: first, second: second)
                            })
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    delete(row)
                                } label: {
                                    Label("delete".localized(comment: "Delete"), systemImage: "trash")
                                }
                            }
                        }
                    }
                    .onMove(perform: moveExerciseRows)
                    
                    Button("add_exercise".localized(comment: "Add Exercise"), systemImage: "plus") {
                        showAddExerciseSheet = true
                    }
                    
                } header: {
                    HStack {
                        Text("exercises".localized(comment: "Exercises"))
                        
                        Spacer()
                        
                        if templateExerciseRows.count > 1 {
                            EditButton()
                                .textCase(nil)
                        }
                    }
                }
                .environment(\.editMode, $editMode)
            }
            .withTextFieldToolbarDoneWithChevrons(
                fields: [.workoutName, .notes],
                focusedField: $focusedField
            )
            .navigationTitle(
                isEditing ? "edit_template".localized(comment: "Edit Template")
                : isDuplicating ? "duplicate_template".localized(comment: "Duplicate Template")
                : "new_template".localized(comment: "New Template")
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if isEditing || isDuplicating {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("", systemImage: "xmark") {
                            dismiss()
                        }
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("", systemImage: "checkmark") {
                        createTemplate()
                    }
                    .disabled(
                        name
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                            .isEmpty
                    )
                }
            }
        }
        .sheet(isPresented: $showAddExerciseSheet) {
            AddExerciseView(
                mode: .normal(order: workoutExercises.count)
            ) { workoutExercise in
                workoutExercises.append(workoutExercise)
            }
        }
        .sheet(item: $supersetBaseExercise) { baseExercise in
            AddExerciseView(
                mode: .superset(with: baseExercise)
            ) { workoutExercise in
                addSupersetExercise(workoutExercise, to: baseExercise)
            }
        }
        .sheet(item: $exerciseToEdit) { workoutExercise in
            AddExerciseView(
                mode: .edit(workoutExercise),
                onAdd: { _ in },
                onRemoveFromSuperset: workoutExercise.isInSuperset ? {
                    removeFromSuperset(workoutExercise)
                } : nil
            )
        }
        .sheet(item: $trainingBlockToEdit) { block in
            CreateTrainingBlockView(existingBlock: block) { updated in
                selectedTrainingBlock = updated
            }
        }
        .sheet(isPresented: $showCreateTrainingBlockSheet) {
            CreateTrainingBlockView { trainingBlock in
                selectedTrainingBlock = trainingBlock
            }
        }
    }
    
    // MARK: - Program
    
    private func deleteTrainingBlock(_ block: TrainingBlock) {
        if selectedTrainingBlock?.id == block.id {
            selectedTrainingBlock = nil
        }
        
        modelContext.delete(block)
        try? modelContext.save()
    }
    
    private var templateExerciseRows: [TemplateExerciseRow] {
        let sorted = workoutExercises.sorted {
            if $0.order != $1.order {
                return $0.order < $1.order
            }
            
            return ($0.supersetPosition?.rawValue ?? 0) < ($1.supersetPosition?.rawValue ?? 0)
        }
        
        var rows: [TemplateExerciseRow] = []
        var consumedIDs: Set<UUID> = []
        
        for exercise in sorted {
            guard !consumedIDs.contains(exercise.id) else {
                continue
            }
            
            guard let supersetID = exercise.supersetID else {
                rows.append(.single(exercise))
                consumedIDs.insert(exercise.id)
                continue
            }
            
            let supersetExercises = sorted.filter { $0.supersetID == supersetID }
            
            if let first = supersetExercises.first(where: { $0.supersetPosition == .first }),
               let second = supersetExercises.first(where: { $0.supersetPosition == .second }) {
                rows.append(.superset(first: first, second: second))
                
                consumedIDs.insert(first.id)
                consumedIDs.insert(second.id)
            } else { // Defensive fallback for malformed/incomplete data.
                rows.append(.single(exercise))
                consumedIDs.insert(exercise.id)
            }
        }
        
        return rows
    }
    
    private func addSupersetExercise(_ secondExercise: WorkoutExercise, to firstExercise: WorkoutExercise) {
        let supersetID = UUID()
        
        firstExercise.supersetID = supersetID
        firstExercise.supersetPosition = .first
        
        secondExercise.supersetID = supersetID
        secondExercise.supersetPosition = .second
        
        secondExercise.order = firstExercise.order
        
        workoutExercises.append(secondExercise)
    }
    
    private func unlinkSuperset(first: WorkoutExercise, second: WorkoutExercise) {
        first.supersetID = nil
        first.supersetPosition = nil
        
        second.supersetID = nil
        second.supersetPosition = nil
        
        renumberExercises()
    }
    
    // Removes just one exercise from a superset, deleting it and leaving its
    // sibling as a standalone single exercise.
    private func removeFromSuperset(_ exercise: WorkoutExercise) {
        if let supersetID = exercise.supersetID,
           let sibling = workoutExercises.first(where: { $0.supersetID == supersetID && $0.id != exercise.id }) {
            sibling.supersetID = nil
            sibling.supersetPosition = nil
        }
        
        remove(exercise)
        renumberExercises()
    }
    
    private func delete(_ row: TemplateExerciseRow) {
        switch row {
        case .single(let exercise):
            remove(exercise)
            
        case .superset(let first, let second):
            remove(first)
            remove(second)
        }
        
        renumberExercises()
    }
    
    private func remove(_ exercise: WorkoutExercise) {
        if let index = workoutExercises.firstIndex(where: { $0.id == exercise.id }) {
            workoutExercises.remove(at: index)
        }
        
        if originalExerciseIDs.contains(exercise.id) {
            exercisesToDelete.append(exercise)
        }
    }
    
    private func renumberExercises() {
        applyOrder(to: templateExerciseRows)
    }
    
    private func moveExerciseRows(from source: IndexSet, to destination: Int) {
        var rows = templateExerciseRows
        rows.move(fromOffsets: source, toOffset: destination)
        applyOrder(to: rows)
    }
    
    private func applyOrder(to rows: [TemplateExerciseRow]) {
        for (index, row) in rows.enumerated() {
            switch row {
            case .single(let exercise):
                exercise.order = index
                
            case .superset(let first, let second):
                first.order = index
                second.order = index
            }
        }
    }
    
    // MARK: - Create
    
    private func createTemplate() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            return
        }
        
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        
        let workoutTemplate = existingTemplate ?? WorkoutTemplate(name: trimmedName, notes: trimmedNotes.isEmpty ? nil : trimmedNotes)
        
        workoutTemplate.name = trimmedName
        workoutTemplate.notes = trimmedNotes.isEmpty ? nil : trimmedNotes
        workoutTemplate.trainingBlock = selectedTrainingBlock
        workoutTemplate.updatedAt = Date()
        
        // The template is the future plan: removed rows also leave every upcoming workout.
        for exercise in exercisesToDelete {
            exercise.propagateFromTemplate(deleted: true, modelContext: modelContext)
            modelContext.delete(exercise)
        }
        
        renumberExercises()
        
        for workoutExercise in workoutExercises {
            workoutExercise.workoutTemplate = workoutTemplate
            
            modelContext.insert(workoutExercise)
        }
        
        if existingTemplate == nil {
            modelContext.insert(workoutTemplate)
        } else {
            for workoutExercise in workoutExercises {
                let isNew = !originalExerciseIDs.contains(workoutExercise.id)
                
                if isNew || originalSnapshots[workoutExercise.id] != workoutExercise.snapshot {
                    workoutExercise.propagateFromTemplate(deleted: false, modelContext: modelContext)
                }
            }
        }
        
        do {
            try modelContext.save()
            
            onCreate(workoutTemplate)
            dismiss()
        } catch {
            print("Failed to save workout template: \(error)")
        }
    }
}

struct AddWorkoutView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    // MARK: - Templates
    
    @Query(sort: \WorkoutTemplate.name)
    private var workoutTemplates: [WorkoutTemplate]
    
    @Query(sort: \WorkoutSchedule.startDate, order: .reverse)
    private var workoutSchedules: [WorkoutSchedule]
    
    @State private var searchText: String = ""
    @State private var selectedTemplate: WorkoutTemplate?
    @State private var templateToEdit: WorkoutTemplate?
    @State private var templateToDuplicate: WorkoutTemplate?
    
    private enum AddMode: Hashable {
        case workout
        case program
    }
    
    @State private var addMode: AddMode = .workout
    @State private var selectedBlock: TrainingBlock?
    
    @Query(sort: \TrainingBlock.orderIndex)
    private var trainingBlocks: [TrainingBlock]
    
    // MARK: - Schedule
    
    @State private var startDate: Date
    @State private var numberOfWeeks: Int = 1
    @State private var selectedWeekdays: Set<Int>
    
    @FocusState private var focusedField: FocusableField?
    
    init(startDate: Date = Date()) {
        _startDate = State(initialValue: startDate)
        _selectedWeekdays = State(initialValue: [Calendar.current.component(.weekday, from: startDate)])
    }
    
    // MARK: - Computed Properties
    
    private var orderedWeekdays: [Int] {
        let calendar = Calendar.current
        let start = calendar.firstWeekday
        
        return (0..<7).map { ((start - 1 + $0) % 7) + 1 }
    }
    
    private func weekdaySymbol(_ weekday: Int) -> String {
        let symbols = Calendar.current.veryShortWeekdaySymbols
        
        guard weekday >= 1, weekday <= symbols.count else {
            return ""
        }
        
        return symbols[weekday - 1]
    }
    
    private func weekdayName(_ weekday: Int) -> String? {
        let symbols = Calendar.current.weekdaySymbols
        
        guard weekday >= 1, weekday <= symbols.count else {
            return nil
        }
        
        return symbols[weekday - 1]
    }
    
    private func occurrenceStartDate(for weekday: Int) -> Date {
        let calendar = Calendar.current
        let startWeekday = calendar.component(.weekday, from: startDate)
        let offset = (weekday - startWeekday + 7) % 7
        
        return calendar.date(byAdding: .day, value: offset, to: startDate) ?? startDate
    }
    
    private func toggleWeekday(_ weekday: Int) {
        if selectedWeekdays.contains(weekday) {
            // Keep at least one day selected.
            guard selectedWeekdays.count > 1 else {
                return
            }
            
            selectedWeekdays.remove(weekday)
        } else {
            selectedWeekdays.insert(weekday)
        }
    }
    
    private var selectedWeekdayNamesSummary: String {
        orderedWeekdays
            .filter { selectedWeekdays.contains($0) }
            .compactMap { weekdayName($0) }
            .joined(separator: ", ")
    }
    
    // Defaults the duration to whatever was used the last time this same
    // template was scheduled, so recurring workouts don't need re-entering it.
    private func updateNumberOfWeeks(for template: WorkoutTemplate?) {
        guard let template else {
            return
        }
        
        guard let lastSchedule = workoutSchedules.first(where: { $0.workoutTemplate?.id == template.id }) else {
            return
        }
        
        guard let endDate = lastSchedule.endDate else {
            numberOfWeeks = 1
            return
        }
        
        let days = Calendar.current.dateComponents([.day], from: lastSchedule.startDate, to: endDate).day ?? 0
        numberOfWeeks = max(1, (days / 7) + 1)
    }
    
    private var filteredTemplates: [WorkoutTemplate] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !query.isEmpty else {
            return workoutTemplates
        }
        
        return workoutTemplates.filter {
            $0.name.localizedCaseInsensitiveContains(query)
        }
    }
    
    private var calculatedEndDate: Date? {
        let calendar = Calendar.current
        
        let endDates = selectedWeekdays.compactMap { weekday in
            calendar.date(byAdding: .weekOfYear, value: numberOfWeeks - 1, to: occurrenceStartDate(for: weekday))
        }
        
        return endDates.max()
    }
    
    private var trainingBlock: TrainingBlock? {
        selectedTemplate?.trainingBlock
    }
    
    private func exerciseNamesSummary(for template: WorkoutTemplate) -> String {
        let exercises = (template.exercises ?? []).sorted {
            if $0.order != $1.order {
                return $0.order < $1.order
            }
            
            return ($0.supersetPosition?.rawValue ?? 0) < ($1.supersetPosition?.rawValue ?? 0)
        }
        
        return exercises
            .map { $0.exercise?.name ?? "unknown_exercise".localized(comment: "Unknown Exercise") }
            .joined(separator: ", ")
    }
    
    private var filteredBlocks: [TrainingBlock] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let blocks = trainingBlocks.filter { !($0.workoutTemplates ?? []).isEmpty }
        
        guard !query.isEmpty else {
            return blocks
        }
        
        return blocks.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }
    
    private var programSection: some View {
        Section("program".localized(comment: "Program")) {
            TextField("search_templates".localized(comment: "Search templates"), text: $searchText)
                .focused($focusedField, equals: .searchField)
            
            if filteredBlocks.isEmpty {
                ContentUnavailableView("no_programs".localized(comment: "No Programs"), systemImage: "square.stack.3d.up")
            } else {
                ForEach(filteredBlocks) { block in
                    Button {
                        selectedBlock = block
                        searchText = ""
                    } label: {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(block.color)
                                .frame(width: 10, height: 10)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(block.name)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                
                                Text((block.workoutTemplates ?? []).sorted { $0.createdAt < $1.createdAt }.map(\.name).joined(separator: ", "))
                                    .font(.caption)
                                    .foregroundStyle(.primary.opacity(0.7))
                                    .lineLimit(2)
                            }
                        }
                    }
                }
            }
        }
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("", selection: $addMode) {
                        Text("workout".localized(comment: "Workout")).tag(AddMode.workout)
                        Text("program".localized(comment: "Program")).tag(AddMode.program)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                
                if addMode == .program {
                    programSection
                } else {
                // MARK: - Workout Template
                
                Section("workout_template".localized(comment: "Workout Template")) {
                    Group {
                        TextField("search_templates".localized(comment: "Search templates"), text: $searchText)
                            .focused($focusedField, equals: .searchField)
                        
                        if filteredTemplates.isEmpty {
                            ContentUnavailableView("no_templates".localized(comment: "No Templates"), systemImage: "list.bullet.rectangle",
                                                   description: Text("create_template_prompt".localized(comment: "Create a workout template to get started."))
                            )
                        } else {
                            ForEach(filteredTemplates) { template in
                                Button {
                                    selectedTemplate = template
                                    searchText = ""
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                                            Text(template.name)
                                                .font(.headline)
                                                .foregroundStyle(.primary)
                                            
                                            if let trainingBlock = template.trainingBlock {
                                                Text("(\(trainingBlock.name))")
                                                    .font(.caption)
                                                    .foregroundStyle(trainingBlock.color)
                                            }
                                        }
                                        
                                        let exerciseNames = exerciseNamesSummary(for: template)
                                        
                                        if !exerciseNames.isEmpty {
                                            Text(exerciseNames)
                                                .font(.caption)
                                                .foregroundStyle(.primary.opacity(0.7))
                                                .lineLimit(2)
                                        }
                                    }
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        deleteTemplate(template)
                                    } label: {
                                        Label("delete".localized(comment: "Delete"), systemImage: "trash")
                                    }
                                    
                                    Button {
                                        templateToEdit = template
                                    } label: {
                                        Label("edit".localized(comment: "Edit"), systemImage: "pencil")
                                    }
                                    .tint(.blue)
                                    
                                    Button {
                                        templateToDuplicate = template
                                    } label: {
                                        Label("duplicate".localized(comment: "Duplicate"), systemImage: "plus.square.on.square")
                                    }
                                    .tint(.orange)
                                }
                            }
                        }
                        
                        NavigationLink {
                            CreateWorkoutTemplateView { template in
                                // Wait for the create view to finish popping; pushing the
                                // schedule form during the pop breaks the navigation stack.
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(600))
                                    selectedTemplate = template
                                }
                            }
                        } label: {
                            Label("create_new_template".localized(comment: "Create New Template"), systemImage: "plus")
                        }
                    }
                }
                }
            }
            .withTextFieldToolbarDoneWithChevrons(
                fields: [.searchField],
                focusedField: $focusedField
            )
            .navigationTitle("add_workout".localized(comment: "Add Workout"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("", systemImage: "xmark") {
                        dismiss()
                    }
                }
            }
            .navigationDestination(item: $selectedTemplate) { template in
                scheduleForm(for: template)
            }
            .navigationDestination(item: $selectedBlock) { block in
                ApplyProgramForm(trainingBlock: block, startDate: startDate, onSaved: { dismiss() })
            }
        }
        .onChange(of: selectedTemplate) { _, newValue in
            updateNumberOfWeeks(for: newValue)
        }
        .sheet(item: $templateToEdit) { template in
            CreateWorkoutTemplateView(existingTemplate: template) { updated in
                selectedTemplate = updated
            }
        }
        .sheet(item: $templateToDuplicate) { template in
            CreateWorkoutTemplateView(duplicateFrom: template) { created in
                selectedTemplate = created
            }
        }
    }
    
    // MARK: - Schedule Form
    
    private func scheduleForm(for template: WorkoutTemplate) -> some View {
        Form {
            Section("workout_template".localized(comment: "Workout Template")) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(template.name)
                        .font(.headline)
                    
                    if let trainingBlock = template.trainingBlock {
                        Text("(\(trainingBlock.name))")
                            .font(.caption)
                            .foregroundStyle(trainingBlock.color)
                    }
                    
                    if let notes = template.notes {
                        Text(notes)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            
            // MARK: - Schedule
            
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
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("repeats_on".localized(comment: "Repeats On"))
                        
                        HStack {
                            ForEach(orderedWeekdays, id: \.self) { weekday in
                                let isSelected = selectedWeekdays.contains(weekday)
                                
                                Button {
                                    toggleWeekday(weekday)
                                } label: {
                                    Text(weekdaySymbol(weekday))
                                        .font(.subheadline.weight(.semibold))
                                        .frame(width: 32, height: 32)
                                        .background(
                                            Circle()
                                                .fill(isSelected ? Color.accentColor : Color.secondary.opacity(0.15))
                                        )
                                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                                }
                                .buttonStyle(.plain)
                                
                                if weekday != orderedWeekdays.last {
                                    Spacer()
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    
                    if let endDate = calculatedEndDate {
                        HStack {
                            Text("ends".localized(comment: "Ends"))
                            
                            Spacer()
                            
                            Text(endDate
                                .formatted(.dateTime.month(.abbreviated).day().year())
                            )
                            .foregroundStyle(.secondary)
                        }
                    }
                    
                } header: {
                    Text("schedule".localized(comment: "Schedule"))
                } footer: {
                    let weekday = selectedWeekdayNamesSummary
                    let weeks = "x_week".localized(with: numberOfWeeks, comment: "x week(s)")
                    
                    if let trainingBlock {
                        Text("repeat_footer_program".localized(with: weekday, weeks, trainingBlock.name, comment: "The workout will repeat every x for x. Tied to the x program for history tracking."))
                    } else {
                        Text("repeat_footer".localized(with: weekday, weeks, comment: "The workout will repeat every x for x."))
                    }
                }
        }
        .navigationTitle("add_workout".localized(comment: "Add Workout"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("", systemImage: "checkmark") {
                    saveWorkout()
                }
                .disabled(selectedWeekdays.isEmpty)
            }
        }
    }
    
    // MARK: - Delete
    
    private func deleteTemplate(_ template: WorkoutTemplate) {
        modelContext.delete(template)
        try? modelContext.save()
    }
    
    // MARK: - Save
    
    private func saveWorkout() {
        guard let workoutTemplate = selectedTemplate, !selectedWeekdays.isEmpty else {
            return
        }
        
        let groupID = UUID()
        
        for weekday in selectedWeekdays {
            WorkoutScheduling.insertSchedule(
                template: workoutTemplate,
                weekday: weekday,
                firstDate: occurrenceStartDate(for: weekday),
                numberOfWeeks: numberOfWeeks,
                groupID: groupID,
                in: modelContext
            )
        }
        
        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Failed to save workout: \(error)")
        }
    }
}

struct EditScheduledWorkoutView: View {
    let scheduledWorkout: ScheduledWorkout
    
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @Query(sort: \WorkoutSchedule.startDate)
    private var workoutSchedules: [WorkoutSchedule]
    
    @State private var showAddExerciseSheet: Bool = false
    @State private var supersetBaseExercise: WorkoutExercise?
    @State private var exerciseToEdit: WorkoutExercise?
    @State private var editMode: EditMode = .inactive
    
    @State private var numberOfWeeks: Int = 1
    @State private var hasLoadedNumberOfWeeks: Bool = false
    
    @State private var name: String
    
    @FocusState private var focusedField: FocusableField?
    
    init(scheduledWorkout: ScheduledWorkout) {
        self.scheduledWorkout = scheduledWorkout
        _name = State(initialValue: scheduledWorkout.workoutTemplate?.name ?? "")
    }
    
    private var exercises: [WorkoutExercise] {
        (scheduledWorkout.exercises ?? []).sorted { $0.order < $1.order }
    }
    
    private var nextOrder: Int {
        (exercises.map(\.order).max() ?? -1) + 1
    }
    
    // The recurring schedule that produced this occurrence, used to let the
    // number of weeks be edited relative to the series' original start date.
    private var matchingSchedule: WorkoutSchedule? {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: scheduledWorkout.scheduledDate)
        
        return workoutSchedules
            .filter {
                $0.workoutTemplate?.id == scheduledWorkout.workoutTemplate?.id &&
                $0.weekday == weekday &&
                $0.startDate <= scheduledWorkout.scheduledDate
            }
            .max { $0.startDate < $1.startDate }
    }
    
    private func weeks(for schedule: WorkoutSchedule) -> Int {
        guard let endDate = schedule.endDate else {
            return 1
        }
        
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: schedule.startDate, to: endDate).day ?? 0
        
        return max(1, (days / 7) + 1)
    }
    
    private var exerciseRows: [TemplateExerciseRow] {
        var rows: [TemplateExerciseRow] = []
        var consumedIDs: Set<UUID> = []
        
        for exercise in exercises {
            guard !consumedIDs.contains(exercise.id) else {
                continue
            }
            
            guard let supersetID = exercise.supersetID else {
                rows.append(.single(exercise))
                consumedIDs.insert(exercise.id)
                continue
            }
            
            let supersetExercises = exercises.filter { $0.supersetID == supersetID }
            
            if let first = supersetExercises.first(where: { $0.supersetPosition == .first }),
               let second = supersetExercises.first(where: { $0.supersetPosition == .second }) {
                rows.append(.superset(first: first, second: second))
                
                consumedIDs.insert(first.id)
                consumedIDs.insert(second.id)
            } else { // Defensive fallback for malformed/incomplete data.
                rows.append(.single(exercise))
                consumedIDs.insert(exercise.id)
            }
        }
        
        return rows
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("workout_name".localized(comment: "Workout Name"), text: $name)
                        .focused($focusedField, equals: .workoutName)
                } header: {
                    Text("workout".localized(comment: "Workout"))
                } footer: {
                    Text("workout_name_footer".localized(comment: "Renaming updates the template and every workout scheduled from it."))
                }
                
                if let matchingSchedule {
                    Section {
                        Stepper(value: $numberOfWeeks, in: 1...52) {
                            HStack {
                                Text("duration".localized(comment: "Duration"))
                                
                                Spacer()
                                
                                Text("x_week".localized(with: numberOfWeeks, comment: "x week(s)"))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } header: {
                        Text("schedule".localized(comment: "Schedule"))
                    } footer: {
                        Text("schedule_weeks_footer".localized(comment: "Changes the number of weeks this workout repeats for, starting from when it first began."))
                    }
                    .onAppear {
                        if !hasLoadedNumberOfWeeks {
                            numberOfWeeks = weeks(for: matchingSchedule)
                            hasLoadedNumberOfWeeks = true
                        }
                    }
                }
                
                Section {
                    ForEach(exerciseRows) { row in
                        switch row {
                        case .single(let workoutExercise):
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(workoutExercise.exercise?.name ?? "unknown_exercise".localized(comment: "Unknown Exercise"))
                                    
                                    Text("\(workoutExercise.targetSets) x \(formattedTargetValue(for: workoutExercise))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    exerciseToEdit = workoutExercise
                                }
                                
                                Spacer()
                                
                                Button {
                                    supersetBaseExercise = workoutExercise
                                } label: {
                                    Image(systemName: "link.badge.plus")
                                }
                                .buttonStyle(.borderless)
                            }
                            .contentShape(Rectangle())
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    delete(row)
                                } label: {
                                    Label("delete".localized(comment: "Delete"), systemImage: "trash")
                                }
                                
                                Button {
                                    exerciseToEdit = workoutExercise
                                } label: {
                                    Label("edit".localized(comment: "Edit"), systemImage: "pencil")
                                }
                                .tint(.blue)
                            }
                            
                        case .superset(let first, let second):
                            SupersetExerciseRow(first: first, second: second, onEdit: { exercise in
                                exerciseToEdit = exercise
                            }, onUnlink: {
                                unlinkSuperset(first: first, second: second)
                            })
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    delete(row)
                                } label: {
                                    Label("delete".localized(comment: "Delete"), systemImage: "trash")
                                }
                            }
                        }
                    }
                    .onMove(perform: moveExerciseRows)
                    
                    Button("add_exercise".localized(comment: "Add Exercise"), systemImage: "plus") {
                        showAddExerciseSheet = true
                    }
                } header: {
                    HStack {
                        Text("exercises".localized(comment: "Exercises"))
                        
                        Spacer()
                        
                        if exerciseRows.count > 1 {
                            EditButton()
                                .textCase(nil)
                        }
                    }
                } footer: {
                    Text("workout_changes_footer".localized(comment: "Changes here only affect this workout and its following occurrences - the template it was created from stays unchanged."))
                }
                .environment(\.editMode, $editMode)
            }
            .withTextFieldToolbarDoneWithChevrons(
                fields: [.workoutName],
                focusedField: $focusedField
            )
            .navigationTitle("edit_workout".localized(comment: "Edit Workout"))
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("", systemImage: "xmark") {
                        modelContext.rollback()
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("", systemImage: "checkmark") {
                        applyNameChangeIfNeeded()
                        applyNumberOfWeeksChangeIfNeeded()
                        try? modelContext.save()
                        dismiss()
                    }
                    .disabled(
                        name
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                            .isEmpty
                    )
                }
            }
        }
        .sheet(isPresented: $showAddExerciseSheet) {
            AddExerciseView(mode: .normal(order: nextOrder)) { workoutExercise in
                addExercise(workoutExercise)
            }
        }
        .sheet(item: $supersetBaseExercise) { baseExercise in
            AddExerciseView(mode: .superset(with: baseExercise)) { workoutExercise in
                addSupersetExercise(workoutExercise, to: baseExercise)
            }
        }
        .sheet(item: $exerciseToEdit) { workoutExercise in
            AddExerciseView(
                mode: .edit(workoutExercise),
                onAdd: { updated in
                    updated.propagateToFollowingWorkouts(deleted: false, modelContext: modelContext)
                    updated.syncOwnPerformedExercise(modelContext: modelContext)
                },
                onRemoveFromSuperset: workoutExercise.isInSuperset ? {
                    workoutExercise.removeFromSuperset(modelContext: modelContext)
                } : nil
            )
        }
    }
    
    // MARK: - Mutations
    
    private func addExercise(_ workoutExercise: WorkoutExercise) {
        workoutExercise.scheduledWorkout = scheduledWorkout
        modelContext.insert(workoutExercise)
        scheduledWorkout.exercises?.append(workoutExercise)
        
        workoutExercise.propagateToFollowingWorkouts(deleted: false, modelContext: modelContext)
        workoutExercise.addToOwnSessionIfNeeded(modelContext: modelContext)
    }
    
    private func addSupersetExercise(_ workoutExercise: WorkoutExercise, to baseExercise: WorkoutExercise) {
        let supersetID = baseExercise.supersetID ?? UUID()
        
        baseExercise.supersetID = supersetID
        baseExercise.supersetPosition = .first
        
        workoutExercise.supersetID = supersetID
        workoutExercise.supersetPosition = .second
        workoutExercise.order = baseExercise.order
        workoutExercise.scheduledWorkout = scheduledWorkout
        
        modelContext.insert(workoutExercise)
        scheduledWorkout.exercises?.append(workoutExercise)
        
        baseExercise.propagateToFollowingWorkouts(deleted: false, modelContext: modelContext)
        workoutExercise.propagateToFollowingWorkouts(deleted: false, modelContext: modelContext)
        
        baseExercise.syncOwnPerformedExercise(modelContext: modelContext)
        workoutExercise.addToOwnSessionIfNeeded(modelContext: modelContext)
    }
    
    private func unlinkSuperset(first: WorkoutExercise, second: WorkoutExercise) {
        first.supersetID = nil
        first.supersetPosition = nil
        
        second.supersetID = nil
        second.supersetPosition = nil
        
        first.propagateToFollowingWorkouts(deleted: false, modelContext: modelContext)
        second.propagateToFollowingWorkouts(deleted: false, modelContext: modelContext)
        
        first.syncOwnPerformedExercise(modelContext: modelContext)
        second.syncOwnPerformedExercise(modelContext: modelContext)
    }
    
    private func delete(_ row: TemplateExerciseRow) {
        switch row {
        case .single(let exercise):
            remove(exercise)
            
        case .superset(let first, let second):
            remove(first)
            remove(second)
        }
    }
    
    private func remove(_ exercise: WorkoutExercise) {
        exercise.propagateToFollowingWorkouts(deleted: true, modelContext: modelContext)
        exercise.removeFromOwnSessionIfNeeded(modelContext: modelContext)
        
        scheduledWorkout.exercises?.removeAll { $0.id == exercise.id }
        modelContext.delete(exercise)
    }
    
    private func moveExerciseRows(from source: IndexSet, to destination: Int) {
        var rows = exerciseRows
        rows.move(fromOffsets: source, toOffset: destination)
        
        for (index, row) in rows.enumerated() {
            switch row {
            case .single(let exercise):
                reorder(exercise, to: index)
                
            case .superset(let first, let second):
                reorder(first, to: index)
                reorder(second, to: index)
            }
        }
    }
    
    private func reorder(_ exercise: WorkoutExercise, to newOrder: Int) {
        guard exercise.order != newOrder else {
            return
        }
        
        exercise.order = newOrder
        
        exercise.propagateToFollowingWorkouts(deleted: false, modelContext: modelContext)
        exercise.syncOwnPerformedExercise(modelContext: modelContext)
    }
    
    // MARK: - Name
    
    private func applyNameChangeIfNeeded() {
        guard let workoutTemplate = scheduledWorkout.workoutTemplate else {
            return
        }
        
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmedName.isEmpty, trimmedName != workoutTemplate.name else {
            return
        }
        
        workoutTemplate.name = trimmedName
        workoutTemplate.updatedAt = Date()
    }
    
    // MARK: - Number of Weeks
    
    // Extends or trims the recurring series so its total length matches
    // numberOfWeeks, always counting from the series' original start date.
    private func applyNumberOfWeeksChangeIfNeeded() {
        guard let schedule = matchingSchedule,
              let workoutTemplate = schedule.workoutTemplate else {
            return
        }
        
        let calendar = Calendar.current
        let oldWeeks = weeks(for: schedule)
        
        guard numberOfWeeks != oldWeeks,
              let newEndDate = calendar.date(byAdding: .day, value: (numberOfWeeks - 1) * 7, to: schedule.startDate) else {
            return
        }
        
        if numberOfWeeks > oldWeeks {
            var date = calendar.date(byAdding: .day, value: oldWeeks * 7, to: schedule.startDate) ?? newEndDate
            
            while date <= newEndDate {
                let alreadyScheduled = (workoutTemplate.scheduledWorkouts ?? []).contains {
                    calendar.isDate($0.scheduledDate, inSameDayAs: date)
                }
                
                if !alreadyScheduled {
                    let newWorkout = ScheduledWorkout(scheduledDate: date, workoutTemplate: workoutTemplate)
                    newWorkout.schedule = schedule
                    modelContext.insert(newWorkout)
                    
                    for templateExercise in workoutTemplate.exercises ?? [] {
                        guard let copy = templateExercise.makeCopy(for: newWorkout) else {
                            continue
                        }
                        
                        modelContext.insert(copy)
                        newWorkout.exercises?.append(copy)
                    }
                }
                
                guard let nextDate = calendar.date(byAdding: .day, value: 7, to: date) else {
                    break
                }
                
                date = nextDate
            }
        } else {
            let oldEndDate = schedule.endDate ?? newEndDate
            
            let workoutsToRemove = (workoutTemplate.scheduledWorkouts ?? []).filter {
                $0.scheduledDate > newEndDate &&
                $0.scheduledDate <= oldEndDate &&
                calendar.component(.weekday, from: $0.scheduledDate) == schedule.weekday
            }
            
            for workout in workoutsToRemove {
                workout.pruneScheduleIfOrphaned(modelContext: modelContext)
                modelContext.delete(workout)
            }
        }
        
        schedule.endDate = newEndDate
    }
}

struct CalendarView: View {
    @Environment(\.modelContext) private var modelContext
    
    @Query(sort: \ScheduledWorkout.scheduledDate)
    private var scheduledWorkouts: [ScheduledWorkout]
    
    @State private var displayedMonth: Date = Date()
    @State private var slideForward = true
    @State private var selectedDate: Date = Date()
    
    @State private var showAddWorkoutSheet: Bool = false
    @State private var showingSettingsSheet: Bool = false
    @State private var workoutToEdit: ScheduledWorkout?
    @State private var workoutToDelete: ScheduledWorkout?
    
    @State private var pendingDeletions: [ScheduledWorkout] = []
    @State private var undoTask: Task<Void, Never>?
    
    @Environment(\.scenePhase) private var scenePhase
    
    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = true ? 2 : 1 // change true to false to set Sunday as first day of the week
        return calendar
    }
    
    private var pendingDeletionIDs: Set<UUID> {
        Set(pendingDeletions.map(\.id))
    }
    
    private var visibleWorkouts: [ScheduledWorkout] {
        let hidden = pendingDeletionIDs
        return hidden.isEmpty ? scheduledWorkouts : scheduledWorkouts.filter { !hidden.contains($0.id) }
    }
    
    private func workouts(on date: Date) -> [ScheduledWorkout] {
        visibleWorkouts.filter {
            calendar.isDate($0.scheduledDate, inSameDayAs: date)
        }
    }
    
    private var selectedDayWorkouts: [ScheduledWorkout] {
        workouts(on: selectedDate)
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                
                // MARK: - Month header
                
                monthHeader
                
                // MARK: - Calendar
                
                calendarGrid
                    .padding(.horizontal)
                    .padding(.bottom, 12)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 30)
                            .onEnded { value in
                                let vertical = value.translation.height
                                guard abs(vertical) > abs(value.translation.width) else { return }
                                changeMonth(by: vertical < 0 ? 1 : -1)
                            }
                    )
                
                Divider()
                
                // MARK: - Selected day
                
                selectedDayView
            }
            .navigationTitle("calendar".localized(comment: "Calendar"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button(action: {
                            showingSettingsSheet = true
                        }) {
                            Label("settings".localized(comment: "Settings"), systemImage: "gear")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if #available(iOS 26.0, *) {
                        if calendar.isDateInToday(selectedDate) {
                            Button("today".localized(comment: "Today")) {
                                goToToday()
                            }
                        } else {
                            Button("today".localized(comment: "Today")) {
                                goToToday()
                            }
                            .buttonStyle(.glassProminent)
                        }
                    } else {
                        if calendar.isDateInToday(selectedDate) {
                            Button("today".localized(comment: "Today")) {
                                goToToday()
                            }
                        } else {
                            Button("today".localized(comment: "Today")) {
                                goToToday()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showAddWorkoutSheet) {
            AddWorkoutView(startDate: selectedDate)
        }
        .sheet(isPresented: $showingSettingsSheet) {
            SettingsSheet()
        }
        .sheet(item: $workoutToEdit) { scheduledWorkout in
            EditScheduledWorkoutView(scheduledWorkout: scheduledWorkout)
        }
        .overlay(alignment: .bottom) {
            if !pendingDeletions.isEmpty {
                undoBanner
                    .padding(.horizontal)
                    .padding(.bottom, 12)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: pendingDeletions.isEmpty)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                commitPendingDeletions()
            }
        }
        .onDisappear {
            commitPendingDeletions()
        }
    }
    
    // MARK: - Undo Banner
    
    private var undoBanner: some View {
        HStack {
            Text("workouts_deleted_format".localized(with: pendingDeletions.count, comment: "%d workouts deleted"))
                .font(.subheadline)
            
            Spacer()
            
            Button("undo".localized(comment: "Undo")) {
                undoDeletion()
            }
            .fontWeight(.semibold)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .frame(minHeight: 64)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .shadow(radius: 6, y: 2)
    }
    
    // MARK: - Month Header
    
    private var monthHeader: some View {
        HStack {
            Button {
                changeMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
            }
            
            ZStack {
                Text(displayedMonth.formatted(.dateTime.month(.wide).year()))
                    .font(.headline)
                    .id(monthKey)
                    .transition(.asymmetric(
                        insertion: .offset(x: slideForward ? UIScreen.main.bounds.width : -UIScreen.main.bounds.width),
                        removal: .offset(x: slideForward ? -UIScreen.main.bounds.width : UIScreen.main.bounds.width)
                    ))
            }
            .frame(maxWidth: .infinity)
            .zIndex(-1)
            
            Button {
                changeMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.headline)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
    }
    
    // MARK: - Calendar Grid
    
    private var calendarGrid: some View {
        VStack(spacing: 8) {
            
            weekdayHeader
            
            ZStack(alignment: .top) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 8) {
                    ForEach(Array(monthDays.enumerated()), id: \.offset) { _, date in
                        if let date {
                            dayCell(date)
                        } else {
                            Color.clear
                                .frame(height: 52)
                        }
                    }
                }
                .padding(.top, 3)
                .id(monthKey)
                .transition(.asymmetric(
                    insertion: .move(edge: slideForward ? .bottom : .top).combined(with: .opacity),
                    removal: .move(edge: slideForward ? .top : .bottom).combined(with: .opacity)
                ))
            }
            .clipped()
        }
    }
    
    private var monthKey: Int {
        let components = calendar.dateComponents([.year, .month], from: displayedMonth)
        return (components.year ?? 0) * 12 + (components.month ?? 0)
    }
    
    private var weekdayHeader: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7)) {
            ForEach(weekdaySymbols, id: \.self) { day in
                Text(day)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
            }
        }
    }
    
    // MARK: - Day Cell
    
    private func dayCell(_ date: Date) -> some View {
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        
        let isToday = calendar.isDateInToday(date)
        
        let isCurrentMonth = calendar.isDate(date, equalTo: displayedMonth, toGranularity: .month)
        
        let isPastDay = date < calendar.startOfDay(for: Date())
        
        let workouts = workouts(on: date)
        
        return Button {
            if isCurrentMonth {
                withAnimation(.easeInOut(duration: 0.15)) {
                    selectedDate = date
                }
            } else {
                setMonth(date, selecting: date)
            }
        } label: {
            VStack(spacing: 0) {
                Text(
                    date.formatted(.dateTime.day())
                )
                .font(.body)
                .fontWeight(isToday || isSelected ? .semibold : .regular)
                .foregroundStyle(
                    isSelected ? Color.white :
                    !isCurrentMonth ? Color.secondary.opacity(0.3) :
                    isPastDay ? Color.primary.opacity(0.6) :
                    Color.primary
                )
                .frame(width: 42, height: 42)
                .background {
                    if isSelected {
                        Circle()
                            .fill(Color.accentColor)
                    } else if isToday {
                        Circle()
                            .stroke(Color.accentColor, lineWidth: 2)
                    }
                }
                
                HStack(spacing: 3) {
                    ForEach(workouts.prefix(3), id: \.id) { workout in
                        let workoutColor = workout.workoutTemplate?.trainingBlock?.color ?? .accentColor
                        
                        if workout.isCompleted {
                            Image(systemName: "checkmark")
                                .font(.system(size: 6, weight: .heavy))
                                .foregroundStyle(isPastDay ? workoutColor.opacity(0.6) : workoutColor)
                                .frame(width: 5, height: 5)
                                .offset(y: 1)
                        } else {
                            Circle()
                                .fill(isPastDay ? workoutColor.opacity(0.6) : workoutColor)
                                .frame(width: 5, height: 5)
                        }
                    }
                }
                .frame(height: 5)
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52, alignment: .top)
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Selected Day
    
    private var selectedDayView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(selectedDate.formatted(.dateTime.weekday(.wide)))
                        .font(.title3)
                        .fontWeight(.semibold)
                    
                    Text(selectedDate.formatted(.dateTime.month(.wide).day().year()))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                if !selectedDayWorkouts.isEmpty {
                    Button {
                        showAddWorkoutSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.headline)
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.borderedProminent)
                    .clipShape(Circle())
                }
            }
            .padding(.horizontal)
            .padding(.top, 14)
            .padding(.bottom, 12)
            
            let workouts = workouts(on: selectedDate)
            
            if workouts.isEmpty {
                emptyDayView
            } else {
                List {
                    ForEach(workouts) { scheduledWorkout in
                        NavigationLink {
                            ExerciseView(scheduledWorkout: scheduledWorkout)
                        } label: {
                            ScheduledWorkoutCard(scheduledWorkout: scheduledWorkout)
                        }
                        .background {
                            if workoutToDelete?.id == scheduledWorkout.id {
                                Color.clear
                                    .confirmationDialog(
                                        "delete_series_title".localized(comment: "Delete Scheduled Workouts"),
                                        isPresented: Binding(
                                            get: { workoutToDelete?.id == scheduledWorkout.id },
                                            set: { if !$0 { workoutToDelete = nil } }
                                        ),
                                        titleVisibility: .visible
                                    ) {
                                        Button("delete_this_workout".localized(comment: "Delete This Workout"), role: .destructive) {
                                            queueDeletion([scheduledWorkout])
                                        }
                                        
                                        if scheduledWorkout.schedule != nil {
                                            if spansMultipleDays(scheduledWorkout) {
                                                let day = scheduledWorkout.scheduledDate.formatted(.dateTime.weekday(.wide))
                                                
                                                Button("delete_this_and_following_day".localized(with: day, comment: "Delete This and Following (weekday)"), role: .destructive) {
                                                    queueDeletion(followingWorkouts(of: scheduledWorkout))
                                                }
                                                
                                                Button("delete_all_day".localized(with: day, comment: "Delete All (weekday)"), role: .destructive) {
                                                    queueDeletion(weekdaySeriesWorkouts(of: scheduledWorkout))
                                                }
                                                
                                                Button("delete_entire_program_schedule".localized(comment: "Delete Entire Program Schedule (all days)"), role: .destructive) {
                                                    queueDeletion(seriesWorkouts(of: scheduledWorkout))
                                                }
                                            } else {
                                                Button("delete_this_and_following".localized(comment: "Delete This and Following"), role: .destructive) {
                                                    queueDeletion(followingWorkouts(of: scheduledWorkout))
                                                }
                                                
                                                Button("delete_entire_series".localized(comment: "Delete Entire Series"), role: .destructive) {
                                                    queueDeletion(seriesWorkouts(of: scheduledWorkout))
                                                }
                                            }
                                        }
                                        
                                        Button("cancel".localized(comment: "Cancel"), role: .cancel) {}
                                    } message: {
                                        if hasLoggedSets(scheduledWorkout) {
                                            Text("delete_series_logged_message".localized(comment: "This workout has logged sets that will be deleted with it. Other completed workouts are kept."))
                                        } else {
                                            Text("delete_series_message".localized(comment: "Completed workouts are always kept."))
                                        }
                                    }
                            }
                        }
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 12, leading: 30, bottom: 16, trailing: 24))
                        .listRowBackground(RoundedRectangle(cornerRadius: 16)
                            .fill(Color(uiColor: .secondarySystemBackground))
                            .padding(.horizontal, 14))
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: scheduledWorkout.schedule == nil && !hasLoggedSets(scheduledWorkout) ? .destructive : nil) {
                                requestDeletion(of: scheduledWorkout)
                            } label: {
                                Label("delete".localized(comment: "Delete"), systemImage: "trash")
                            }
                            .tint(.red)
                            
                            Button {
                                workoutToEdit = scheduledWorkout
                            } label: {
                                Label("edit".localized(comment: "Edit"), systemImage: "pencil")
                            }
                            .tint(.blue)
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .frame(maxHeight: .infinity)
    }
    
    private func hasLoggedSets(_ workout: ScheduledWorkout) -> Bool {
        (workout.session?.exercises ?? []).contains { ($0.sets ?? []).contains(where: \.completed) }
    }
    
    private func requestDeletion(of workout: ScheduledWorkout) {
        if workout.schedule == nil && !hasLoggedSets(workout) {
            queueDeletion([workout])
        } else {
            // Wait for the swipe row to close, otherwise the dialog is dismissed as the row reloads.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                workoutToDelete = workout
            }
        }
    }
    
    private func followingWorkouts(of workout: ScheduledWorkout) -> [ScheduledWorkout] {
        let siblings = workout.schedule?.scheduledWorkouts ?? [workout]
        return siblings.filter { $0.id == workout.id || ($0.scheduledDate >= workout.scheduledDate && !$0.isCompleted) }
    }
    
    private func groupSchedules(of workout: ScheduledWorkout) -> [WorkoutSchedule] {
        guard let schedule = workout.schedule else {
            return []
        }
        
        guard let groupID = schedule.groupID else {
            return [schedule]
        }
        
        return Set(scheduledWorkouts.compactMap(\.schedule).filter { $0.groupID == groupID }).map { $0 }
    }
    
    private func spansMultipleDays(_ workout: ScheduledWorkout) -> Bool {
        groupSchedules(of: workout).count > 1
    }
    
    // Every remaining occurrence of this workout's own weekly schedule (e.g. all Fridays).
    private func weekdaySeriesWorkouts(of workout: ScheduledWorkout) -> [ScheduledWorkout] {
        (workout.schedule?.scheduledWorkouts ?? [workout])
            .filter { $0.id == workout.id || !$0.isCompleted }
    }
    
    private func seriesWorkouts(of workout: ScheduledWorkout) -> [ScheduledWorkout] {
        guard workout.schedule != nil else {
            return [workout]
        }
        
        return groupSchedules(of: workout)
            .flatMap { $0.scheduledWorkouts ?? [] }
            .filter { $0.id == workout.id || !$0.isCompleted }
    }
    
    private func queueDeletion(_ workouts: [ScheduledWorkout]) {
        commitPendingDeletions()
        
        pendingDeletions = workouts
        
        undoTask = Task {
            try? await Task.sleep(for: .seconds(6))
            
            guard !Task.isCancelled else {
                return
            }
            
            commitPendingDeletions()
        }
    }
    
    private func undoDeletion() {
        undoTask?.cancel()
        undoTask = nil
        pendingDeletions = []
    }
    
    private func commitPendingDeletions() {
        undoTask?.cancel()
        undoTask = nil
        
        guard !pendingDeletions.isEmpty else {
            return
        }
        
        let workouts = pendingDeletions
        let schedules = workouts.compactMap(\.schedule)
        let deletedIDs = Set(workouts.map(\.id))
        
        pendingDeletions = []
        
        for workout in workouts {
            modelContext.delete(workout)
        }
        
        for schedule in Set(schedules) {
            let remaining = (schedule.scheduledWorkouts ?? []).filter { !deletedIDs.contains($0.id) }
            
            if remaining.isEmpty {
                modelContext.delete(schedule)
            }
        }
        
        try? modelContext.save()
    }
    
    private var emptyDayView: some View {
        VStack(spacing: 12) {
            Spacer()
            
            Image(systemName: "figure.run")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
            
            Text("rest_day".localized(comment: "Rest Day"))
                .font(.headline)
            
            Text("no_workout_scheduled".localized(comment: "No workout scheduled"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Button("add_workout".localized(comment: "Add Workout"), systemImage: "plus") {
                showAddWorkoutSheet = true
            }
            .buttonStyle(.bordered)
            
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Date Helpers
    
    private var monthDays: [Date?] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: displayedMonth) else {
            return []
        }
        
        let monthStart = monthInterval.start
        
        // Number of blank cells before the first day of the month.
        let firstWeekday = calendar.component(.weekday, from: monthStart)
        
        let leadingEmptyDays = (firstWeekday - calendar.firstWeekday + 7) % 7
        
        let daysInMonth = calendar.range(of: .day, in: .month, for: displayedMonth)?.count ?? 0
        
        // Total number of cells needed to complete the final week.
        let totalDays = leadingEmptyDays + daysInMonth
        let trailingDays = (7 - (totalDays % 7)) % 7
        
        let totalCells = totalDays + trailingDays
        
        var dates: [Date?] = []
        
        // Generate the actual dates surrounding the month.
        for offset in 0..<totalCells {
            let dayOffset = offset - leadingEmptyDays
            
            if let date = calendar.date(byAdding: .day, value: dayOffset, to: monthStart) {
                dates.append(date)
            }
        }
        
        return dates
    }
    
    var weekdaySymbols: [String] {
        let symbols = calendar.shortWeekdaySymbols
        let startIndex = calendar.firstWeekday - 1
        
        return Array(symbols[startIndex...]) + Array(symbols[..<startIndex])
    }
    
    // MARK: - Navigation
    
    private func changeMonth(by value: Int) {
        guard let newMonth = calendar.date(byAdding: .month, value: value, to: displayedMonth) else {
            return
        }
        
        setMonth(newMonth)
    }
    
    /// Sets the slide direction first (without animation) so both the outgoing
    /// and incoming grids use it, then animates the month change.
    private func setMonth(_ newMonth: Date, selecting date: Date? = nil) {
        slideForward = newMonth > displayedMonth
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.3)) {
                displayedMonth = newMonth
                if let date { selectedDate = date }
            }
        }
    }
    
    private func goToToday() {
        if !calendar.isDate(displayedMonth, equalTo: Date(), toGranularity: .month) {
            slideForward = Date() > displayedMonth
        }
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.3)) {
                displayedMonth = Date()
                selectedDate = Date()
            }
        }
    }
}

