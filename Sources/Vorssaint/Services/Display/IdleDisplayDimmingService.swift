// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit
import AVFoundation
import Carbon.HIToolbox
import IOKit.pwr_mgt

/// Main-thread coordinator. The tap only listens: it never consumes, changes,
/// or generates input, and it never changes power assertions or screen lock.
final class IdleDisplayDimmingService: ObservableObject {
    static let shared = IdleDisplayDimmingService()
    @Published private(set) var waitingForInput = true

    private lazy var controller = IdleDisplayDimmingController(
        now: { ProcessInfo.processInfo.systemUptime },
        show: { BrightnessService.shared.setIdleDimming(true) },
        restore: { BrightnessService.shared.setIdleDimming(false) })
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var timer: Timer?
    private var defaultsObserver: NSObjectProtocol?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var sleeping = false
    private var sessionInactive = false
    private var screenLocked = false
    private var preferences: (enabled: Bool, minutes: Int)?
    private var lastMediaCheck: TimeInterval = -.infinity
    private var mediaInhibited = false

    private init() {}

    func start() {
        guard defaultsObserver == nil else { return }
        defaultsObserver = DefaultsChangeObserver.observe { [weak self] in self?.syncWithPreferences() }
        observe(.default, NSApplication.didChangeScreenParametersNotification) { service in
            service.controller.reset(requireNewInput: true)
        }
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            observe(workspace, name) { service in
                service.sleeping = true
                service.controller.reset(requireNewInput: true)
            }
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            observe(workspace, name) { service in
                service.sleeping = false
                service.controller.reset(requireNewInput: true)
            }
        }
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification) { service in
            service.sessionInactive = true
            service.controller.reset(requireNewInput: true)
        }
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { service in
            service.sessionInactive = false
            service.controller.reset(requireNewInput: true)
        }
        for name in ["com.apple.screenIsLocked", "com.apple.screenIsUnlocked"] {
            observe(DistributedNotificationCenter.default(), Notification.Name(name)) { service in
                service.screenLocked = name == "com.apple.screenIsLocked"
                service.controller.reset(requireNewInput: true)
            }
        }
        syncWithPreferences()
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name,
                         action: @escaping (IdleDisplayDimmingService) -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            action(self)
        }
        observers.append((center, token))
    }

    func syncWithPreferences() {
        let defaults = UserDefaults.standard
        let enabled = AppFeature.brightness.isAvailable
            && defaults.bool(forKey: DefaultsKey.idleDisplayDimmingEnabled)
        let minutes = IdleDisplayDimmingController.minutes(
            defaults.integer(forKey: DefaultsKey.idleDisplayDimmingMinutes))
        guard preferences?.enabled != enabled || preferences?.minutes != minutes else { return }
        preferences = (enabled, minutes)
        controller.reset(requireNewInput: true)
        waitingForInput = true
        if enabled {
            installTap()
            if timer == nil {
                let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
                RunLoop.main.add(timer, forMode: .common)
                self.timer = timer
            }
        } else {
            timer?.invalidate()
            timer = nil
            removeTap()
        }
    }

    private func installTap() {
        guard tap == nil, CGPreflightListenEventAccess() else { return }
        let types: [CGEventType] = [.keyDown, .keyUp, .flagsChanged, .mouseMoved,
            .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
            .otherMouseDown, .otherMouseUp, .leftMouseDragged, .rightMouseDragged,
            .otherMouseDragged, .scrollWheel, .tabletPointer, .tabletProximity]
        // NX_SYSDEFINED (14) includes real brightness and media keys.
        let mask = types.reduce(CGEventMask(1) << 14) { $0 | (CGEventMask(1) << $1.rawValue) }
        guard let tap = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap,
            options: .listenOnly, eventsOfInterest: mask, callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                let service = Unmanaged<IdleDisplayDimmingService>.fromOpaque(context).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    service.controller.reset(requireNewInput: true)
                    if let tap = service.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                } else {
                    service.controller.input(
                        sourcePID: event.getIntegerValueField(.eventSourceUnixProcessID),
                        sourceState: event.getIntegerValueField(.eventSourceStateID))
                }
                return Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            return
        }
        self.tap = tap
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func removeTap() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil
        source = nil
    }

    private func tick() {
        guard let preferences, preferences.enabled else { return }
        let access = CGPreflightListenEventAccess()
        if !access { removeTap() }
        if tap == nil, access { installTap() }
        let healthy = tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false
        if !healthy, let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastMediaCheck >= 2 {
            mediaInhibited = Self.cameraInUse() || Self.recognizedFullscreenVideo()
            lastMediaCheck = now
        }
        controller.tick(enabled: preferences.enabled, minutes: preferences.minutes,
                        monitoringHealthy: healthy,
                        inhibited: sleeping || sessionInactive || screenLocked
                            || IsSecureEventInputEnabled() || mediaInhibited)
        let waiting = !healthy || !controller.hasObservedInput
        if waitingForInput != waiting { waitingForInput = waiting }
    }

    func stop() {
        controller.reset(requireNewInput: true)
        timer?.invalidate()
        timer = nil
        removeTap()
        if let defaultsObserver { NotificationCenter.default.removeObserver(defaultsObserver) }
        defaultsObserver = nil
        observers.forEach { $0.0.removeObserver($0.1) }
        observers = []
        preferences = nil
    }

    private static func cameraInUse() -> Bool {
        let devices = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
            mediaType: .video, position: .unspecified).devices
        // This reads device status only. It never opens a capture session or
        // requests camera access. Include the app's own preview as well.
        return devices.contains(where: \.isInUseByAnotherApplication)
            || CameraPreviewService.shared.state == .running
    }

    private static func recognizedFullscreenVideo() -> Bool {
        guard let windows = NotchAppFullscreen.onScreenWindows() else { return false }
        let displays = NotchAppFullscreen.activeDisplays().values
        let owners = Set(windows.filter { window in
            window.alpha > 0 && window.layer == 0
                && displays.contains(where: { NotchAppFullscreen.covers(window.bounds, $0) })
        }.map(\.ownerPID))
        guard !owners.isEmpty else { return false }
        var assertions: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&assertions) == kIOReturnSuccess,
              let entries = assertions?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return false }
        for (pid, records) in entries where owners.contains(pid.int32Value) {
            let bundleID = NSRunningApplication(processIdentifier: pid.int32Value)?.bundleIdentifier
            guard pid.int32Value != ProcessInfo.processInfo.processIdentifier,
                  bundleID != "com.anthony.perk" else { continue }
            if records.contains(where: { record in
                IdleDisplayDimmingController.isVideoAssertion(
                    type: record[kIOPMAssertionTypeKey] as? String ?? "",
                    name: record[kIOPMAssertionNameKey] as? String ?? "",
                    level: (record[kIOPMAssertionLevelKey] as? NSNumber)?.intValue ?? 0)
            }) { return true }
        }
        return false
    }
}
