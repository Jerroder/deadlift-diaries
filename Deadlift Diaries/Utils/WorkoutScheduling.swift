//
//  WorkoutScheduling.swift
//  Deadlift Diaries
//

import Foundation
import SwiftData

enum WorkoutScheduling {
    // First date on or after `startDate` that falls on `weekday`.
    static func firstOccurrence(of weekday: Int, onOrAfter startDate: Date) -> Date {
        let calendar = Calendar.current
        let startWeekday = calendar.component(.weekday, from: startDate)
        let offset = (weekday - startWeekday + 7) % 7
        
        return calendar.date(byAdding: .day, value: offset, to: startDate) ?? startDate
    }
    
    // Creates one weekly WorkoutSchedule and its ScheduledWorkouts, starting on `firstDate`.
    static func insertSchedule(
        template: WorkoutTemplate,
        weekday: Int,
        firstDate: Date,
        numberOfWeeks: Int,
        groupID: UUID,
        in modelContext: ModelContext
    ) {
        let calendar = Calendar.current
        
        guard let endDate = calendar.date(byAdding: .day, value: (numberOfWeeks - 1) * 7, to: firstDate) else {
            return
        }
        
        let schedule = WorkoutSchedule(startDate: firstDate, endDate: endDate, weekday: weekday, workoutTemplate: template)
        schedule.groupID = groupID
        
        modelContext.insert(schedule)
        
        var scheduledDate = firstDate
        
        for _ in 0..<numberOfWeeks {
            let scheduledWorkout = ScheduledWorkout(scheduledDate: scheduledDate, workoutTemplate: template)
            scheduledWorkout.schedule = schedule
            
            modelContext.insert(scheduledWorkout)
            
            for templateExercise in template.exercises ?? [] {
                guard let copy = templateExercise.makeCopy(for: scheduledWorkout) else {
                    continue
                }
                
                modelContext.insert(copy)
                scheduledWorkout.exercises?.append(copy)
            }
            
            scheduledDate = calendar.date(byAdding: .day, value: 7, to: scheduledDate)!
        }
    }
}
