//
//  SchemaV1.swift
//  Deadlift Diaries
//
//  Created by Jerroder on 2026-12-03.
//

/* Frozen copy of the data model as it shipped before schemas were versioned.
   Stored properties and relationships only: never edit this to match new code, add a SchemaV3 instead. */

import Foundation
import SwiftData

enum SchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            Exercise.self, PerformedExercise.self, PerformedSet.self,
            ScheduledWorkout.self, TrainingBlock.self, WorkoutExercise.self,
            WorkoutSchedule.self, WorkoutSession.self, WorkoutTemplate.self
        ]
    }

    @Model
    final class Exercise {
        var id: UUID = UUID()

        var name: String = ""
        var isTimeBased: Bool = false
        var isDistanceBased: Bool = false

        var notes: String = ""

        @Relationship(inverse: \WorkoutExercise.exercise)
        var workoutExercises: [WorkoutExercise]? = []

        init() {}
    }

    @Model
    final class PerformedExercise {
        var id: UUID = UUID()

        var exerciseName: String = ""
        var targetSets: Int = 0
        var targetReps: Int = 0
        var targetDistance: Int = 0
        var targetWeight: Double?

        var orderIndex: Int = 0

        var supersetID: UUID?
        var supersetPosition: SupersetPosition?

        @Relationship(inverse: \PerformedSet.performedExercise)
        var sets: [PerformedSet]? = []

        var elapsed: Double = 0

        var beforeNextCompleted: Bool = false

        @Relationship(inverse: \WorkoutSession.exercises)
        var workoutSession: WorkoutSession?

        @Relationship
        var sourceExercise: WorkoutExercise?

        init() {}
    }

    @Model
    final class PerformedSet {
        var id: UUID = UUID()

        var setNumber: Int = 1

        var weight: Double?
        var reps: Int?
        var duration: Double?
        var distance: Int?

        var completed: Bool = false

        var performedExercise: PerformedExercise?

        init() {}
    }

    @Model
    final class ScheduledWorkout {
        var id: UUID = UUID()
        var scheduledDate: Date = Date()
        var notes: String?
        var createdAt: Date = Date()

        var workoutTemplate: WorkoutTemplate?

        var schedule: WorkoutSchedule?

        @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.scheduledWorkout)
        var exercises: [WorkoutExercise]? = []

        var session: WorkoutSession?

        init() {}
    }

    @Model
    final class TrainingBlock {
        var id: UUID = UUID()

        var name: String = ""
        var startDate: Date = Date()
        var endDate: Date?

        var orderIndex: Int = 0

        var notes: String = ""

        var colorHex: String = "#5DA79B"

        @Relationship(inverse: \WorkoutTemplate.trainingBlock)
        var workoutTemplates: [WorkoutTemplate]? = []

        init() {}
    }

    @Model
    final class WorkoutExercise {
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

        var exercise: Exercise?

        var workoutTemplate: WorkoutTemplate?

        var scheduledWorkout: ScheduledWorkout?

        var lineageID: UUID = UUID()

        @Relationship(inverse: \PerformedExercise.sourceExercise)
        var performedExercises: [PerformedExercise]? = []

        init() {}
    }

    @Model
    final class WorkoutSchedule {
        var id: UUID = UUID()

        var startDate: Date = Date()
        var endDate: Date?

        var weekday: Int = 0

        var groupID: UUID?

        var workoutTemplate: WorkoutTemplate?

        @Relationship(inverse: \ScheduledWorkout.schedule)
        var scheduledWorkouts: [ScheduledWorkout]? = []

        init() {}
    }

    @Model
    final class WorkoutSession {
        var id: UUID = UUID()

        var startedAt: Date = Date()
        var completedAt: Date?

        var isTimerCommitted: Bool = false
        var timerElapsed: Double = 0
        var timerResumedAt: Date?

        var scheduledWorkout: ScheduledWorkout?

        @Relationship(deleteRule: .cascade)
        var exercises: [PerformedExercise]? = []

        init() {}
    }

    @Model
    final class WorkoutTemplate {
        var id: UUID = UUID()

        var name: String = ""
        var notes: String?

        var createdAt: Date = Date()
        var updatedAt: Date = Date()

        var trainingBlock: TrainingBlock?

        @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.workoutTemplate)
        var exercises: [WorkoutExercise]? = []

        @Relationship(deleteRule: .cascade, inverse: \ScheduledWorkout.workoutTemplate)
        var scheduledWorkouts: [ScheduledWorkout]? = []

        @Relationship(deleteRule: .cascade, inverse: \WorkoutSchedule.workoutTemplate)
        var workoutTemplates: [WorkoutSchedule]? = []

        init() {}
    }
}
