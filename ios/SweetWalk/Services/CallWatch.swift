import BackgroundTasks
import SweetWalkCore
import UIKit

/// Keeps the app going while an AI is on the phone for somebody, so they can put theirs away and still hear how it went.
@MainActor protocol CallWatching: AnyObject {
    /// `stops` is for whoever ends it from outside the app.
    func starts(_ note: Words.Note, stops: @escaping @MainActor () -> Void)
    func says(_ note: Words.Note)
    func ends()
}

/// iOS shows what the app is doing for them, on the lock screen and at the top, with a button to stop it. That button hangs up. Where iOS doesn't want to, such as on a simulator, the app gets the half minute that it gets for an order.
@MainActor final class CallWatch: CallWatching {
    /// The project has this name too, with a star at the end, and iOS goes on with nothing that isn't in there.
    static let name = "app.sweetwalk.ios.call"
    /// As long as a call can take, in seconds. iOS wants to see that it's getting somewhere.
    private static let longest: Int64 = 240
    private var task: BGContinuedProcessingTask?
    private var pocket: OnPhone.Pocket?
    private var note = Words.Note(title: "", body: "")
    private var began = Date.now, isOver = false

    func starts(_ note: Words.Note, stops: @escaping @MainActor () -> Void) {
        self.note = note; began = .now; isOver = false; pocket = OnPhone().linger()
        let name = "\(Self.name).\(UUID().uuidString)"
        // Each call has a name of its own, because iOS takes none a second time.
        guard BGTaskScheduler.shared.register(forTaskWithIdentifier: name, using: .main, launchHandler: { [weak self] task in
            self?.goes(on: task, stops) ?? task.setTaskCompleted(success: true)
        }) else { return }
        Errand.run {
            let ask = BGContinuedProcessingTaskRequest(identifier: name, title: note.title, subtitle: note.body)
            // Later is no use: the call is now.
            ask.strategy = .fail
            BGTaskScheduler.shared.submitTaskRequest(ask) { no in
                #if DEBUG
                NSLog("%@", "CALL | \(no.map { "\($0)" } ?? "on")")
                #endif
            }
        }
    }
    private func goes(on given: BGTask, _ stops: @escaping @MainActor () -> Void) {
        guard !isOver, let task = given as? BGContinuedProcessingTask else { given.setTaskCompleted(success: true); return }
        self.task = task; task.progress.totalUnitCount = Self.longest; says(note)
        task.expirationHandler = { Task { @MainActor in stops() } }
    }
    func says(_ note: Words.Note) {
        self.note = note; guard let task else { return }
        task.updateTitle(note.title, subtitle: note.body)
        task.progress.completedUnitCount = min(Self.longest - 1, Int64(Date.now.timeIntervalSince(began)) + 1)
    }
    func ends() {
        isOver = true; task?.progress.completedUnitCount = Self.longest; task?.setTaskCompleted(success: true); task = nil
        pocket?.done(); pocket = nil
    }
}
