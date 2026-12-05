// The real lapse timer of the native Reset and Restore asks (ruling armed-reset-takes-the-row, debt
// native-task-sleep-abort-ci). VersionsAskLapseTests inject a fake sleep, and no other test awaits the real one:
// a `realSleep` that never resumes would leave every armed ask armed in the app and no test would see it.
//
// The timer and a deadline each try to end one wait, and the first wins. The timer runs in an unstructured task, so a
// timer that never resumes is left behind and the test fails. A task group would wait for it and hang the run.

import Foundation
import os
import Testing
@testable import ManifestKit

struct VersionsRealSleepTests {
    @Test func theRealTimerResumesAfterAShortDelay() async {
        let resumed = await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
            // Emptied by the first side to finish, so the later one cannot resume the continuation again.
            let waiter = OSAllocatedUnfairLock<CheckedContinuation<Bool, Never>?>(initialState: done)
            @Sendable func finish(_ resumed: Bool) {
                waiter.withLock { held in
                    defer { held = nil }
                    return held
                }?.resume(returning: resumed)
            }
            Task {
                await VersionsModel.realSleep(1)
                finish(true)
            }
            // A dispatch timer and not Task.sleep, which the debt above names.
            DispatchQueue.global().asyncAfter(deadline: .now() + .seconds(5)) { finish(false) }
        }
        #expect(resumed, "realSleep(1) did not return within 5 s")
    }
}
