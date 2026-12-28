import SwiftUI
import Observation

/// Stage 0 diagnostics only. No story progress or currency is modified.
@MainActor @Observable
final class EnvironmentStore {
    var testValue = 0
    var practiceVisible = false
    var practiceCloseCount = 0

    func practiceDidClose() {
        guard practiceVisible else { return }
        practiceVisible = false
        practiceCloseCount += 1
    }
}
