//
//  PerformedSet.swift
//  Deadlift Diaries
//
//  Created by Jerroder on 2026-09-13.
//

/* Actual set that was performed */

import SwiftData
import Foundation

@Model
final class PerformedSet {
    var id: UUID = UUID()
    
    var setNumber: Int = 1
    
    var weight: Double?
    var reps: Int?
    var distance: Int?
    
    var completed: Bool = false
    
    var performedExercise: PerformedExercise?
    
    init(setNumber: Int, weight: Double? = nil, reps: Int? = nil, distance: Int? = nil) {
        self.setNumber = setNumber
        self.weight = weight
        self.reps = reps
        self.distance = distance
    }
}
