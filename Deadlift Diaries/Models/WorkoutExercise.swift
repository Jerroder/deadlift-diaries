//
//  WorkoutExercise.swift
//  Deadlift Diaries
//
//  Created by Jerroder on 2026-09-13.
//

/* Exercise
    Bench Press

WorkoutExercise
    Bench Press, 3 x 8 @ 80kg, 2:30 rest, position 1 in Upper A */

import SwiftData
import SwiftUI

enum SupersetPosition: Int, Codable {
    case first
    case second
}

@Model
final class WorkoutExercise: Identifiable {
    var id: UUID = UUID()

    var order: Int = 0
    
    var supersetID: UUID?
    var supersetPosition: SupersetPosition?

    var targetSets: Int = 0
    var targetReps: Int = 0
    var targetDistance: Int = 0

    var targetWeight: Double?
    var restSeconds: Int?

    var timeBeforeNext: Int?

    var notes: String?

    // The global exercise this refers to
    var exercise: Exercise?
    
    var workoutTemplate: WorkoutTemplate?
    
    var scheduledWorkout: ScheduledWorkout?
    
    var lineageID: UUID = UUID()
    
    @Relationship(inverse: \PerformedExercise.sourceExercise)
    var performedExercises: [PerformedExercise]? = []
    
    var isInSuperset: Bool {
        supersetID != nil
    }
    
    // A row belongs either to a template or to a scheduled workout, never both, never neither.
    var hasExactlyOneParent: Bool {
        (workoutTemplate == nil) != (scheduledWorkout == nil)
    }
    
    init(exercise: Exercise, order: Int, targetSets: Int, targetReps: Int, targetDistance: Int = 0,
         targetWeight: Double? = nil, restSeconds: Int? = nil, timeBeforeNext: Int? = nil, notes: String? = nil,
         supersetID: UUID? = nil, supersetPosition: SupersetPosition? = nil) {
        self.exercise = exercise
        self.order = order
        self.targetSets = targetSets
        self.targetReps = targetReps
        self.targetDistance = targetDistance
        self.targetWeight = targetWeight
        self.restSeconds = restSeconds
        self.timeBeforeNext = timeBeforeNext
        self.notes = notes
        self.supersetID = supersetID
        self.supersetPosition = supersetPosition
    }
    
    struct Snapshot: Equatable {
        let exerciseID: UUID?
        let order: Int
        let targetSets: Int
        let targetReps: Int
        let targetDistance: Int
        let targetWeight: Double?
        let restSeconds: Int?
        let timeBeforeNext: Int?
        let notes: String?
        let supersetID: UUID?
        let supersetPosition: SupersetPosition?
    }
    
    var snapshot: Snapshot {
        Snapshot(exerciseID: exercise?.id, order: order, targetSets: targetSets, targetReps: targetReps,
                 targetDistance: targetDistance, targetWeight: targetWeight, restSeconds: restSeconds,
                 timeBeforeNext: timeBeforeNext, notes: notes, supersetID: supersetID,
                 supersetPosition: supersetPosition)
    }
    
    private func makeDetachedCopy() -> WorkoutExercise? {
        guard let exercise else {
            return nil
        }
        
        let copy = WorkoutExercise(
            exercise: exercise,
            order: order,
            targetSets: targetSets,
            targetReps: targetReps,
            targetDistance: targetDistance,
            targetWeight: targetWeight,
            restSeconds: restSeconds,
            timeBeforeNext: timeBeforeNext,
            notes: notes,
            supersetID: supersetID,
            supersetPosition: supersetPosition
        )
        
        copy.lineageID = lineageID
        
        return copy
    }
    
    func makeCopy(for scheduledWorkout: ScheduledWorkout) -> WorkoutExercise? {
        let copy = makeDetachedCopy()
        copy?.scheduledWorkout = scheduledWorkout
        
        return copy
    }
    
    private func copyValues(from source: WorkoutExercise) {
        exercise = source.exercise
        order = source.order
        targetSets = source.targetSets
        targetReps = source.targetReps
        targetDistance = source.targetDistance
        targetWeight = source.targetWeight
        restSeconds = source.restSeconds
        timeBeforeNext = source.timeBeforeNext
        notes = source.notes
        supersetID = source.supersetID
        supersetPosition = source.supersetPosition
    }
    
    // The "future plan" is only ever pushed to workouts that are today or later and not finished.
    private static func isEditableFuture(_ workout: ScheduledWorkout) -> Bool {
        workout.scheduledDate >= Calendar.current.startOfDay(for: Date()) && !workout.isCompleted
    }
    
    /// Edit made on a workout's exercise: applies to the following workouts and to the template.
    func propagateToFollowingWorkouts(deleted: Bool, modelContext: ModelContext) {
        guard let scheduledWorkout,
              let workoutTemplate = scheduledWorkout.workoutTemplate else {
            return
        }
        
        let following = (workoutTemplate.scheduledWorkouts ?? []).filter {
            $0.id != scheduledWorkout.id &&
            $0.scheduledDate > scheduledWorkout.scheduledDate &&
            Self.isEditableFuture($0)
        }
        
        apply(toWorkouts: following, deleted: deleted, modelContext: modelContext)
        
        if scheduledWorkout.scheduledDate >= Calendar.current.startOfDay(for: Date()) {
            syncTemplateRow(in: workoutTemplate, deleted: deleted, modelContext: modelContext)
        }
    }
    
    /// Edit made on a template's exercise: applies to every upcoming workout of that template.
    func propagateFromTemplate(deleted: Bool, modelContext: ModelContext) {
        guard let workoutTemplate else {
            return
        }
        
        let upcoming = (workoutTemplate.scheduledWorkouts ?? []).filter(Self.isEditableFuture)
        
        apply(toWorkouts: upcoming, deleted: deleted, modelContext: modelContext)
    }
    
    private func syncTemplateRow(in template: WorkoutTemplate, deleted: Bool, modelContext: ModelContext) {
        let rows = template.exercises ?? []
        let match = rows.first { $0.lineageID == lineageID }
        
        if deleted {
            guard let match else {
                return
            }
            
            unlinkOldSibling(of: match, among: rows, modelContext: modelContext)
            template.exercises?.removeAll { $0.id == match.id }
            modelContext.delete(match)
            return
        }
        
        if let match {
            let oldSupersetID = match.supersetID
            
            match.copyValues(from: self)
            
            if let oldSupersetID, oldSupersetID != supersetID {
                unlinkOldSibling(withSupersetID: oldSupersetID, excluding: match, among: rows, modelContext: modelContext)
            }
        } else if let clone = makeDetachedCopy() {
            clone.workoutTemplate = template
            modelContext.insert(clone)
            template.exercises?.append(clone)
        }
    }
    
    private func apply(toWorkouts followingWorkouts: [ScheduledWorkout], deleted: Bool, modelContext: ModelContext) {
        for following in followingWorkouts {
            let matchingCopy = (following.exercises ?? []).first { $0.lineageID == lineageID }
            
            if deleted {
                if let matchingCopy {
                    unlinkOldSibling(of: matchingCopy, among: following.exercises ?? [], modelContext: modelContext)
                    
                    if let session = following.session {
                        matchingCopy.removeFromSessionIfNeeded(session, modelContext: modelContext)
                    }
                    
                    following.exercises?.removeAll { $0.id == matchingCopy.id }
                    modelContext.delete(matchingCopy)
                }
                
                continue
            }
            
            if let matchingCopy {
                let oldSupersetID = matchingCopy.supersetID
                
                matchingCopy.copyValues(from: self)
                
                if oldSupersetID != supersetID, let oldSupersetID {
                    unlinkOldSibling(withSupersetID: oldSupersetID, excluding: matchingCopy,
                                      among: following.exercises ?? [], modelContext: modelContext)
                }
                
                if let session = following.session {
                    matchingCopy.addToSessionIfNeeded(session, modelContext: modelContext)
                    matchingCopy.syncSessionIfNeeded(session, modelContext: modelContext)
                }
            } else if let clone = makeCopy(for: following) {
                modelContext.insert(clone)
                following.exercises?.append(clone)
                
                if let session = following.session {
                    clone.addToSessionIfNeeded(session, modelContext: modelContext)
                }
            }
        }
    }
    
    private func unlinkOldSibling(withSupersetID oldSupersetID: UUID, excluding exercise: WorkoutExercise,
                                   among exercises: [WorkoutExercise], modelContext: ModelContext) {
        guard let oldSibling = exercises.first(where: {
            $0.supersetID == oldSupersetID && $0.id != exercise.id
        }) else {
            return
        }
        
        oldSibling.supersetID = nil
        oldSibling.supersetPosition = nil
        
        let maxOrder = exercises.map(\.order).max() ?? oldSibling.order
        oldSibling.order = maxOrder + 1
        
        oldSibling.syncOwnPerformedExercise(modelContext: modelContext)
    }
    
    private func unlinkOldSibling(of exercise: WorkoutExercise, among exercises: [WorkoutExercise],
                                   modelContext: ModelContext) {
        guard let oldSupersetID = exercise.supersetID else {
            return
        }
        
        unlinkOldSibling(withSupersetID: oldSupersetID, excluding: exercise, among: exercises, modelContext: modelContext)
    }
    
    func removeFromSuperset(modelContext: ModelContext) {
        guard let scheduledWorkout, let supersetID else {
            return
        }
        
        if let sibling = (scheduledWorkout.exercises ?? []).first(where: { $0.supersetID == supersetID && $0.id != id }) {
            sibling.supersetID = nil
            sibling.supersetPosition = nil
            
            sibling.propagateToFollowingWorkouts(deleted: false, modelContext: modelContext)
            sibling.syncOwnPerformedExercise(modelContext: modelContext)
        }
        
        propagateToFollowingWorkouts(deleted: true, modelContext: modelContext)
        removeFromOwnSessionIfNeeded(modelContext: modelContext)
        
        scheduledWorkout.exercises?.removeAll { $0.id == id }
        modelContext.delete(self)
    }
    
    // MARK: - Session Syncing
    
    private func performedExercise(in session: WorkoutSession) -> PerformedExercise? {
        performedExercises?.first { $0.workoutSession?.id == session.id }
    }
    
    private func addToSessionIfNeeded(_ session: WorkoutSession, modelContext: ModelContext) {
        guard performedExercise(in: session) == nil else {
            return
        }
        
        let performedExercise = PerformedExercise(from: self, orderIndex: order)
        performedExercise.sourceExercise = self
        performedExercise.workoutSession = session
        
        modelContext.insert(performedExercise)
        session.exercises?.append(performedExercise)
    }
    
    private func syncSessionIfNeeded(_ session: WorkoutSession, modelContext: ModelContext) {
        performedExercise(in: session)?.syncTargets(from: self, modelContext: modelContext)
    }
    
    private func removeFromSessionIfNeeded(_ session: WorkoutSession, modelContext: ModelContext) {
        guard let performed = performedExercise(in: session) else {
            return
        }
        
        // Never delete logged data: keep it as history, detached from the plan.
        if (performed.sets ?? []).contains(where: \.completed) {
            performed.sourceExercise = nil
            return
        }
        
        modelContext.delete(performed)
    }
    
    private var ownPerformedExercise: PerformedExercise? {
        guard let session = scheduledWorkout?.session else {
            return nil
        }
        
        return performedExercise(in: session)
    }
    
    func syncOwnPerformedExercise(modelContext: ModelContext) {
        guard let session = scheduledWorkout?.session else {
            return
        }
        
        syncSessionIfNeeded(session, modelContext: modelContext)
    }
    
    func addToOwnSessionIfNeeded(modelContext: ModelContext) {
        guard let session = scheduledWorkout?.session else {
            return
        }
        
        addToSessionIfNeeded(session, modelContext: modelContext)
    }
    
    func removeFromOwnSessionIfNeeded(modelContext: ModelContext) {
        guard let session = scheduledWorkout?.session else {
            return
        }
        
        removeFromSessionIfNeeded(session, modelContext: modelContext)
    }
}
