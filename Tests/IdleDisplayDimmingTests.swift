// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

enum IdleDisplayDimmingTests {
    private final class Rig {
        var now: TimeInterval = 100
        var shows = 0
        var restores = 0
        var canShow = true
        // Three independent values, including an already software-dimmed panel.
        var brightness = [0.73, 0.42, 0.18]
        lazy var controller = IdleDisplayDimmingController(
            now: { self.now },
            show: { self.shows += 1; return self.canShow },
            restore: { self.restores += 1 })

        func input(pid: Int64 = 0, state: Int64 = 1) {
            controller.input(sourcePID: pid, sourceState: state)
        }

        func tick(enabled: Bool = true, minutes: Int = 10,
                  healthy: Bool = true, inhibited: Bool = false) {
            controller.tick(enabled: enabled, minutes: minutes,
                            monitoringHealthy: healthy, inhibited: inhibited)
        }
    }

    static func run(_ expect: (Bool, String) -> Void) {
        expect(Defaults.registeredDefaults[DefaultsKey.idleDisplayDimmingMinutes] as? Int == 10,
               "new installs default to a ten-minute interval")
        expect(AppFeature.brightness.enabledKeys.contains(DefaultsKey.idleDisplayDimmingEnabled),
               "idle-only dimming engages the display feature and its permission reporting")
        expect(AppFeature.brightness.commandBarToggleKey == DefaultsKey.brightnessControlEnabled,
               "the existing brightness command still controls the sliders, independently of idle dimming")
        expect(AppFeature.audioPriority.commandBarToggleKey == nil,
               "unrelated multi-control features keep explicit command routing")
        let rig = Rig()
        rig.input()
        rig.now += 599
        rig.tick()
        expect(rig.shows == 0, "does not dim before ten minutes")
        rig.now += 1
        rig.tick()
        expect(rig.controller.isDimmed && rig.shows == 1, "dims at exactly ten minutes")
        rig.tick()
        expect(rig.shows == 1, "does not repeatedly stack overlays")
        rig.input(pid: 123, state: 1)
        expect(rig.controller.isDimmed, "HID-state jiggle does not restore")
        rig.input(pid: 456, state: 0)
        expect(rig.controller.isDimmed, "Another app's generated input does not restore")
        rig.input()
        expect(!rig.controller.isDimmed && rig.restores == 1, "physical input restores before the next timer tick")
        expect(rig.brightness == [0.73, 0.42, 0.18], "all three original brightness values remain untouched")
        rig.input()
        expect(rig.restores == 1, "repeated input has no duplicate restore")
        rig.now += 600
        rig.tick()
        rig.brightness[1] = 0.6
        rig.input()
        expect(rig.brightness[1] == 0.6, "restoring preserves a concurrent automatic or user brightness change")

        let jiggle = Rig()
        jiggle.input()
        jiggle.now += 300
        jiggle.input(pid: 500)
        jiggle.tick()
        jiggle.now += 300
        jiggle.input(pid: 501)
        jiggle.tick()
        expect(jiggle.controller.isDimmed, "five-minute generated input never resets the ten-minute clock")

        for reason in ["quit", "off", "sleep", "wake", "disconnect", "connect", "lock", "preferences"] {
            let rig = Rig()
            rig.input()
            rig.now += 600
            rig.tick()
            rig.controller.reset(requireNewInput: true)
            expect(!rig.controller.isDimmed && rig.restores == 1, "\(reason) restores an active dim")
            rig.now += 6000
            rig.tick()
            expect(rig.shows == 1, "\(reason) requires new physical input before rearming")
        }
        for mode in 0..<3 {
            let rig = Rig()
            rig.input()
            rig.now += 600
            rig.tick()
            rig.tick(enabled: mode != 0, healthy: mode != 1, inhibited: mode == 2)
            expect(!rig.controller.isDimmed && rig.restores == 1,
                   "disable, lost monitoring, and media inhibition each restore")
            rig.now += 599
            rig.tick()
            expect(rig.shows == 1, "recovery grants a fresh idle interval")
        }
        let launch = Rig()
        launch.tick()
        launch.now += 10000
        launch.tick()
        expect(launch.shows == 0, "fresh launch or crash recovery waits for verified physical input")
        launch.input(pid: 999)
        launch.tick()
        expect(launch.shows == 0, "generated input cannot arm the monitor")

        let failure = Rig()
        failure.canShow = false
        failure.input()
        failure.now += 600
        failure.tick()
        expect(!failure.controller.isDimmed, "failed overlay creation never claims a dimmed screen")
        failure.tick()
        expect(failure.shows == 1, "failed show does not spin on every tick")
        failure.input()
        expect(failure.restores == 0, "failure leaves no saved hardware brightness to restore")

        let custom = Rig()
        custom.input()
        custom.now += 120
        custom.tick(minutes: 2)
        expect(custom.controller.isDimmed, "custom minute setting controls the deadline")
        expect(IdleDisplayDimmingController.minutes(-1) == 1
               && IdleDisplayDimmingController.minutes(999) == 120, "invalid minute settings are bounded")
        expect(!IdleDisplayDimmingController.isPhysicalInput(sourcePID: 0, sourceState: 0),
               "session state is not physical input even without a PID")
        expect(!IdleDisplayDimmingController.isPhysicalInput(sourcePID: 0, sourceState: -1),
               "private generated state does not count as input")
        for name in ["Video playback", "Playing video", "AVPlayer playback", "WebKit Media Playback"] {
            expect(IdleDisplayDimmingController.isVideoAssertion(
                type: "PreventUserIdleDisplaySleep", name: name, level: 1), "recognizes named playback: \(name)")
        }
        for name in ["Holding a session open", "Keep Awake", "Prevent display sleep", "Session automation"] {
            expect(!IdleDisplayDimmingController.isVideoAssertion(
                type: "PreventUserIdleDisplaySleep", name: name, level: 1), "generic assertions are not video: \(name)")
        }
        expect(!IdleDisplayDimmingController.isVideoAssertion(
            type: "PreventUserIdleDisplaySleep", name: "Video playback", level: 0), "inactive video assertion does not inhibit")
        expect(!IdleDisplayDimmingController.isVideoAssertion(
            type: "PreventUserIdleSystemSleep", name: "Video playback", level: 1), "system-only assertions are not display playback")
    }
}
