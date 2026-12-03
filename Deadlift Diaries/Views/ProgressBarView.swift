//
//  ProgressBarView.swift
//  Deadlift Diaries
//
//  Created by Jerroder on 2025-10-06.
//

import SwiftUI

struct RestBox: View {
    let totalDuration: Double
    let remaining: Duration
    let isActive: Bool
    let isCompleted: Bool
    var color: Color = Color(red: 0xFF / 255, green: 0xBC / 255, blue: 0x8E / 255)
    
    var body: some View {
        TimelineView(.animation) { _ in
            GeometryReader { geo in
                let progress: Double = {
                    if isCompleted {
                        return 1
                    }
                    
                    guard isActive else {
                        return 0
                    }
                    
                    let components = remaining.components
                    let remainingSeconds = Double(components.seconds) +
                    Double(components.attoseconds) / 1_000_000_000_000_000_000
                    
                    return min(max(1 - remainingSeconds / totalDuration, 0), 1)
                }()
                
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color.opacity(0.3))
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color)
                        .frame(width: geo.size.width * progress)
                }
            }
        }
    }
}

struct ProgressBarView: View {
    @Bindable var exercise: PerformedExercise
    let isLastExercise: Bool
    
    @State private var currentSetIndex: Int = 0
    
    @AppStorage("sendNotification") private var sendNotification: Bool = false
    @AppStorage("selectedSoundID") private var selectedSoundID: Int = 1075
    @AppStorage("autoStartSetAfterRest") private var autoStartSetAfterRest: Bool = false
    @AppStorage("autoStartRestAfterSet") private var autoStartRestAfterSet: Bool = false
    
    private let liveActivityManager = TimerLiveActivityManager.shared
    @State private var restSessionID = UUID()
    
    private var workoutTimer = RestTimerManager.shared
    
    private var sets: [PerformedSet] {
        (exercise.sets ?? []).sorted { $0.setNumber < $1.setNumber }
    }
    
    private var isTimeBased: Bool {
        exercise.sourceExercise?.exercise?.isTimeBased ?? false
    }
    
    // The target duration (in seconds) of a single time-based set, e.g. a 60 second plank.
    private var setDuration: Int {
        exercise.targetReps
    }
    
    private var restDuration: Int {
        exercise.sourceExercise?.restSeconds ?? 60
    }
    
    // The countdown shown after this exercise's sets are done, before the next exercise starts.
    private var timeBeforeNext: Int? {
        guard let seconds = exercise.sourceExercise?.timeBeforeNext, seconds > 0 else {
            return nil
        }
        
        return seconds
    }
    
    private var showsTimeBeforeNext: Bool {
        !isLastExercise && timeBeforeNext != nil
    }
    
    private var completedRestIndex: Int {
        sets.firstIndex(where: { !$0.completed }) ?? sets.count
    }
    
    private var currentSetCompleted: Bool {
        guard sets.indices.contains(currentSetIndex) else {
            return true
        }
        
        return sets[currentSetIndex].completed
    }
    
    private var isCurrentExerciseResting: Bool {
        workoutTimer.isActive && workoutTimer.phase == .rest && workoutTimer.exerciseID == exercise.id
    }
    
    private var isCurrentExerciseSetTiming: Bool {
        workoutTimer.isActive && workoutTimer.phase == .workingSet && workoutTimer.exerciseID == exercise.id
    }
    
    private var isCurrentExerciseBeforeNext: Bool {
        workoutTimer.isActive && workoutTimer.phase == .beforeNextExercise && workoutTimer.exerciseID == exercise.id
    }
    
    private var isCurrentExerciseTiming: Bool {
        isCurrentExerciseResting || isCurrentExerciseSetTiming || isCurrentExerciseBeforeNext
    }
    
    private var restSeconds: Int {
        if completedRestIndex == sets.count {
            return 0
        }
        
        if isCurrentExerciseResting {
            return Int((Double(workoutTimer.remaining.components.seconds) + Double(workoutTimer.remaining.components.attoseconds) / 1_000_000_000_000_000_000).rounded())
        }
        
        return restDuration
    }
    
    // The value shown under the progress bar: whichever timer is relevant right now.
    private var displaySeconds: Int {
        if isCurrentExerciseTiming {
            return Int((Double(workoutTimer.remaining.components.seconds) + Double(workoutTimer.remaining.components.attoseconds) / 1_000_000_000_000_000_000).rounded())
        }
        
        if completedRestIndex >= sets.count {
            if showsTimeBeforeNext && !exercise.beforeNextCompleted, let timeBeforeNext {
                return timeBeforeNext
            }
            
            return 0
        }
        
        if isTimeBased && !currentSetCompleted {
            return setDuration
        }
        
        return restDuration
    }
    
    private var displayTimeString: String {
        formattedSeconds(displaySeconds)
    }
    
    private var restoredSetIndex: Int {
        if isTimeBased && completedRestIndex < sets.count {
            return completedRestIndex
        }
        
        return max(0, completedRestIndex - 1)
    }
    
    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                let segmentCount = sets.count * 2 - 1 + (showsTimeBeforeNext ? 1 : 0)
                let spacing: CGFloat = 6
                let totalSpacing = CGFloat(segmentCount - 1) * spacing
                let segmentWidth = (geo.size.width - totalSpacing) / CGFloat(segmentCount)
                
                HStack(spacing: spacing) {
                    ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                        let isSetTiming = isTimeBased && isCurrentExerciseSetTiming && index == currentSetIndex
                        
                        Button {
                            selectSet(index)
                        } label: {
                            if isSetTiming {
                                RestBox(
                                    totalDuration: Double(setDuration),
                                    remaining: workoutTimer.remaining,
                                    isActive: true,
                                    isCompleted: false,
                                    color: .accentColor
                                )
                                .frame(width: segmentWidth, height: 20)
                            } else {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(set.completed ? Color.accentColor : Color.accentColor.opacity(0.3))
                                    .frame(width: segmentWidth, height: 20)
                            }
                        }
                        .buttonStyle(.plain)
                        .allowsHitTesting(!isSetTiming)
                        
                        if index < sets.count - 1 {
                            let isRestActive = isCurrentExerciseResting && index == currentSetIndex
                            
                            Button {
                                selectRest(after: index)
                            } label: {
                                RestBox(
                                    totalDuration: Double(restDuration),
                                    remaining: isRestActive ? workoutTimer.remaining : .seconds(restSeconds),
                                    isActive: isRestActive,
                                    isCompleted: index < currentSetIndex && set.completed
                                )
                                .frame(width: segmentWidth, height: 20)
                            }
                            .buttonStyle(.plain)
                            .allowsHitTesting(!isRestActive)
                        }
                    }
                    
                    if showsTimeBeforeNext, let timeBeforeNext {
                        Button {
                            toggleBeforeNext()
                        } label: {
                            RestBox(
                                totalDuration: Double(timeBeforeNext),
                                remaining: isCurrentExerciseBeforeNext ? workoutTimer.remaining : .seconds(timeBeforeNext),
                                isActive: isCurrentExerciseBeforeNext,
                                isCompleted: exercise.beforeNextCompleted
                            )
                            .frame(width: segmentWidth, height: 20)
                        }
                        .buttonStyle(.plain)
                        .allowsHitTesting(!isCurrentExerciseBeforeNext)
                    }
                }
            }
            .frame(height: 20)
            
            Text("remaining_x".localized(with: displayTimeString, comment: "Remaining: x"))
                .font(.title)
            
            HStack(spacing: 48) {
                if #available(iOS 26.0, *) {
                    resetButton()
                        .buttonStyle(.glass)
                    
                    actionButton()
                        .buttonStyle(.glassProminent)
                } else {
                    resetButton()
                        .buttonStyle(.bordered)
                    
                    actionButton()
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .onAppear {
            if !isTimeBased && sets.allSatisfy({ !$0.completed }) {
                sets.first?.completed = true
            }
            
            currentSetIndex = restoredSetIndex
            mirrorToSupersetPartner()
        }
        .onChange(of: completedRestIndex) {
            if !isTimeBased && !isCurrentExerciseTiming {
                currentSetIndex = restoredSetIndex
            }
        }
    }
    
    @ViewBuilder
    private func resetButton() -> some View {
        Button("reset".localized(comment: "Reset")) {
            resetProgress()
        }
    }
    
    @ViewBuilder
    private func actionButton() -> some View {
        if isCurrentExerciseTiming {
            Button(workoutTimer.isPaused ? "resume".localized(comment: "Resume") : "pause".localized(comment: "Pause")) {
                if workoutTimer.isPaused {
                    workoutTimer.resume(sendNotification: sendNotification)
                } else {
                    workoutTimer.pause()
                }
            }
        } else if isTimeBased && !currentSetCompleted {
            Button("start".localized(comment: "Start")) {
                startSet()
            }
        } else if completedRestIndex >= sets.count && showsTimeBeforeNext && !exercise.beforeNextCompleted {
            Button("start".localized(comment: "Start")) {
                startBeforeNext()
            }
        } else {
            Button("start".localized(comment: "Start")) {
                startRest()
            }
            .disabled(completedRestIndex >= sets.count)
        }
    }
    
    private func selectSet(_ index: Int) {
        guard sets.indices.contains(index) else {
            return
        }
        
        workoutTimer.stop()
        
        withTransaction(Transaction(animation: nil)) {
            currentSetIndex = index
            
            let completedBoundary = isTimeBased ? index : index + 1
            
            for (i, set) in sets.enumerated() {
                set.completed = i < completedBoundary
            }
            
            exercise.beforeNextCompleted = false
            mirrorToSupersetPartner()
        }
    }
    
    private func selectRest(after index: Int) {
        guard sets.indices.contains(index) else {
            return
        }
        
        workoutTimer.stop()
        
        withTransaction(Transaction(animation: nil)) {
            currentSetIndex = index
            
            for (i, set) in sets.enumerated() {
                set.completed = i <= index
            }
            
            exercise.beforeNextCompleted = false
            mirrorToSupersetPartner()
        }
    }
    
    private func toggleBeforeNext() {
        workoutTimer.stop()
        
        withTransaction(Transaction(animation: nil)) {
            if let lastIndex = sets.indices.last {
                currentSetIndex = lastIndex
            }
            
            for set in sets {
                set.completed = true
            }
            
            exercise.beforeNextCompleted.toggle()
            mirrorToSupersetPartner()
        }
    }
    
    private func commitWorkoutTimer() {
        exercise.workoutSession?.commitTimer()
    }
    
    // Rep-based exercises auto-complete their first set when opened, so that one doesn't count.
    private func hasProgressInOtherExercises(of session: WorkoutSession) -> Bool {
        (session.exercises ?? []).contains { other in
            guard other.id != exercise.id, other.supersetID == nil || other.supersetID != exercise.supersetID else {
                return false
            }
            
            let completedCount = (other.sets ?? []).filter(\.completed).count
            let freeSets = (other.sourceExercise?.exercise?.isTimeBased ?? false) ? 0 : 1
            
            return completedCount > freeSets
        }
    }
    
    private func resetProgress() {
        workoutTimer.stop()
        
        if let session = exercise.workoutSession,
           currentSetIndex == 0,
           session.completedAt == nil,
           !hasProgressInOtherExercises(of: session) {
            session.resetTimer()
        }
        
        withTransaction(Transaction(animation: nil)) {
            currentSetIndex = 0
            
            for set in sets {
                set.completed = false
            }
            
            exercise.beforeNextCompleted = false
            
            if !isTimeBased {
                completeCurrentSet()
            }
            
            mirrorToSupersetPartner()
        }
    }
    
    // The second exercise of a superset has no progress bar of its own, so it follows this one.
    private func mirrorToSupersetPartner() {
        guard exercise.supersetPosition == .first,
              let supersetID = exercise.supersetID,
              let partner = exercise.workoutSession?.exercises?.first(where: {
                  $0.supersetID == supersetID && $0.id != exercise.id
              }) else {
            return
        }
        
        let partnerSets = (partner.sets ?? []).sorted { $0.setNumber < $1.setNumber }
        
        for (index, partnerSet) in partnerSets.enumerated() {
            if sets.indices.contains(index) {
                partnerSet.completed = sets[index].completed
            } else {
                partnerSet.completed = sets.allSatisfy(\.completed)
            }
        }
    }
    
    private func completeCurrentSet() {
        guard sets.indices.contains(currentSetIndex) else {
            return
        }
        
        sets[currentSetIndex].completed = true
        mirrorToSupersetPartner()
    }
    
    // Times the working portion of a time-based set (e.g. a 60 second plank).
    private func startSet() {
        guard sets.indices.contains(currentSetIndex) else {
            return
        }
        
        workoutTimer.onFinish = { finishedExerciseID, finishedSetIndex in
            guard finishedExerciseID == exercise.id else {
                return
            }
            
            guard sets.indices.contains(finishedSetIndex) else {
                return
            }
            
            sets[finishedSetIndex].completed = true
            mirrorToSupersetPartner()
            
            if autoStartRestAfterSet && finishedSetIndex + 1 < sets.count {
                startRest()
            }
        }
        
        commitWorkoutTimer()
        
        workoutTimer.start(
            phase: .workingSet,
            exerciseID: exercise.id,
            setIndex: currentSetIndex,
            totalSets: sets.count,
            duration: .seconds(setDuration),
            selectedSoundID: selectedSoundID,
            sendNotification: sendNotification
        )
    }
    
    private func startRest() {
        workoutTimer.onFinish = { finishedExerciseID, finishedSetIndex in
            guard finishedExerciseID == exercise.id else {
                return
            }
            
            let nextSetIndex = finishedSetIndex + 1
            
            guard sets.indices.contains(nextSetIndex) else {
                return
            }
            
            if !isTimeBased && sets[nextSetIndex].completed {
                currentSetIndex = nextSetIndex
                return
            }
            
            currentSetIndex = nextSetIndex
            
            if isTimeBased {
                if autoStartSetAfterRest {
                    startSet()
                }
            } else {
                sets[nextSetIndex].completed = true
                mirrorToSupersetPartner()
            }
        }
        
        commitWorkoutTimer()
        
        // The data is the source of truth: this view may have been recreated
        // (e.g. the card collapsed and re-expanded) so its @State can be stale.
        if !isTimeBased {
            currentSetIndex = restoredSetIndex
        }
        
        workoutTimer.start(
            phase: .rest,
            exerciseID: exercise.id,
            setIndex: currentSetIndex,
            totalSets: sets.count,
            duration: .seconds(restDuration),
            selectedSoundID: selectedSoundID,
            sendNotification: sendNotification
        )
    }
    
    private func startBeforeNext() {
        guard let timeBeforeNext else {
            return
        }
        
        workoutTimer.onFinish = { finishedExerciseID, _ in
            guard finishedExerciseID == exercise.id else {
                return
            }
            
            exercise.beforeNextCompleted = true
        }
        
        workoutTimer.start(
            phase: .beforeNextExercise,
            exerciseID: exercise.id,
            setIndex: max(sets.count - 1, 0),
            totalSets: max(sets.count, 1),
            duration: .seconds(timeBeforeNext),
            selectedSoundID: selectedSoundID,
            sendNotification: sendNotification
        )
    }
}
