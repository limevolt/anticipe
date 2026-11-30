import Foundation
import SwiftData
import AnticipeEngine

/// The one SwiftData store, shared by the screens and the notification actions
/// ("Done" from the lock screen). On the iPhone only, no CloudKit.
@MainActor
enum Store {
    static let container: ModelContainer = {
        do {
            return try ModelContainer(for: CompletedTask.self)
        } catch {
            fatalError("Local store unavailable: \(error)")
        }
    }()

    static var context: ModelContext { container.mainContext }

    /// Identifiers of the tasks marked done.
    static func doneTaskIDs() -> Set<String> {
        let tasks = (try? context.fetch(FetchDescriptor<CompletedTask>())) ?? []
        return Set(tasks.map(\.taskID))
    }

    static func setDone(_ done: Bool, taskID: String) {
        let existing = (try? context.fetch(FetchDescriptor<CompletedTask>(predicate: #Predicate { $0.taskID == taskID }))) ?? []
        if done, existing.isEmpty {
            context.insert(CompletedTask(taskID: taskID))
        } else if !done {
            existing.forEach(context.delete)
        }
        try? context.save()
    }
}

extension UserData {
    private static let snoozesKey = "snoozedTasks"

    /// Tasks put off from a notification ("In 1 hour", "Tomorrow"): task → moment, in minutes since 1970.
    static var snoozes: [String: Moment] {
        get {
            let raw = UserDefaults.standard.dictionary(forKey: snoozesKey) as? [String: Int] ?? [:]
            return raw.mapValues { Moment(minuteNumber: $0) }
        }
        set {
            UserDefaults.standard.set(newValue.mapValues(\.minuteNumber), forKey: snoozesKey)
        }
    }
}
