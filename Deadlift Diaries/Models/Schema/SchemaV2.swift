//
//  SchemaV2.swift
//  Deadlift Diaries
//
//  Created by Jerroder on 2026-12-03.
//

/* The current data model: the top-level @Model classes.
   Changes from V1: cascade delete rules on PerformedExercise.sets and ScheduledWorkout.session,
   and the never-used ScheduledWorkout.notes, WorkoutExercise.notes, TrainingBlock.endDate and PerformedSet.duration removed. */

import SwiftData

enum SchemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            Exercise.self, PerformedExercise.self, PerformedSet.self,
            ScheduledWorkout.self, TrainingBlock.self, WorkoutExercise.self,
            WorkoutSchedule.self, WorkoutSession.self, WorkoutTemplate.self
        ]
    }
}

enum DeadliftDiariesMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self, SchemaV2.self]
    }

    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)]
    }
}
