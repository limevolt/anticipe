import Foundation
import SwiftData

/// A preparation task marked as done. Stored on the iPhone only (SwiftData, no CloudKit).
@Model
final class CompletedTask {
    /// The engine's stable task identifier (rule + event + step).
    @Attribute(.unique) var taskID: String
    var completedAt: Date

    init(taskID: String, completedAt: Date = .now) {
        self.taskID = taskID
        self.completedAt = completedAt
    }
}
