// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Transient dimming owns only an overlay, never the user's brightness.
/// Keeping the clock and effects injectable makes every restore path testable
/// without changing a physical display or posting input.
final class IdleDisplayDimmingController {
    private let now: () -> TimeInterval
    private let show: () -> Bool
    private let restore: () -> Void
    private var lastActivity: TimeInterval
    private(set) var isDimmed = false
    private(set) var hasObservedInput = false

    init(now: @escaping () -> TimeInterval, show: @escaping () -> Bool,
         restore: @escaping () -> Void) {
        self.now = now
        self.show = show
        self.restore = restore
        lastActivity = now()
    }

    static func minutes(_ value: Int) -> Int { min(120, max(1, value)) }

    static func isVideoAssertion(type: String, name: String, level: Int) -> Bool {
        guard level > 0, type == "PreventUserIdleDisplaySleep" else { return false }
        let name = name.lowercased()
        return ["video playback", "playing video", "avplayer", "webkit media playback"]
            .contains(where: name.contains)
    }

    /// A state ID alone is insufficient: Keep Awake posts with HID state too.
    /// Hardware events have no originating user process. Do not treat events
    /// posted by Perk, this app, or another automation tool as human activity.
    static func isPhysicalInput(sourcePID: Int64, sourceState: Int64) -> Bool {
        sourcePID == 0 && sourceState == 1
    }

    func input(sourcePID: Int64, sourceState: Int64) {
        guard Self.isPhysicalInput(sourcePID: sourcePID, sourceState: sourceState) else { return }
        hasObservedInput = true
        reset()
    }

    /// Resetting on inhibition gives a fresh full interval after a call,
    /// wake, display change, preference change, or monitoring failure.
    func reset(requireNewInput: Bool = false) {
        if isDimmed { restore() }
        isDimmed = false
        lastActivity = now()
        if requireNewInput { hasObservedInput = false }
    }

    func tick(enabled: Bool, minutes: Int, monitoringHealthy: Bool, inhibited: Bool) {
        guard enabled, monitoringHealthy, !inhibited else {
            reset(requireNewInput: !monitoringHealthy)
            return
        }
        guard hasObservedInput, !isDimmed,
              now() - lastActivity >= Double(Self.minutes(minutes)) * 60 else { return }
        isDimmed = show()
        if !isDimmed { lastActivity = now() }
    }
}
