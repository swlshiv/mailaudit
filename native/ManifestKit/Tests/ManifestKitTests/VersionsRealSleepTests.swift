// The real lapse timer of the native Reset and Restore asks (ruling armed-reset-takes-the-row, debt
// native-task-sleep-abort-ci). VersionsAskLapseTests inject a fake sleep, so nothing else calls the real one: a
// `realSleep` that never resumes would leave every armed ask armed in the app and no test would see it.
//
// The call races a deadline, so a timer that never resumes fails the test and does not hang the run.

import Foundation
import Testing
@testable import ManifestKit

struct VersionsRealSleepTests {
    /// What the race saw first.
    private enum Outcome: Equatable { case resumed, deadline }

    @Test func theRealTimerResumesAfterAShortDelay() async {
        let outcome = await withTaskGroup(of: Outcome.self) { group in
            group.addTask { await VersionsModel.realSleep(1); return .resumed }
            group.addTask {
                // The deadline avoids Task.sleep, which the debt above names; it is a second dispatch timer, 5 s.
                await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                    DispatchQueue.global().asyncAfter(deadline: .now() + .seconds(5)) { done.resume() }
                }
                return .deadline
            }
            let first = await group.next() ?? .deadline
            group.cancelAll()
            return first
        }
        #expect(outcome == .resumed, "realSleep(1) returned before the 5 s deadline")
    }
}
