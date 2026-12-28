// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit

/// The same process-owned overlay approach as ExtraBrightnessService. Unlike
/// a DDC write or a saved gamma ramp, this cannot strand a display after a kill.
/// Existing BrightnessService software dimming, automatic brightness, and
/// LidDisplayDimmer remain the owners of their own brightness state.
final class IdleDisplayOverlay {
    private var windows: [NSWindow] = []
    private var space: NotchOverlaySpace?

    @discardableResult
    func show() -> Bool {
        hide()
        guard !NSScreen.screens.isEmpty else { return false }
        space = NotchOverlaySpace()
        let alpha = 1 - Double(BrightnessSupport.softwareDimFactor(for: 0.2))
        for screen in NSScreen.screens {
            let window = NSPanel(contentRect: screen.frame,
                                 styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
            window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
            window.backgroundColor = NSColor.black.withAlphaComponent(alpha)
            window.isOpaque = false
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.hidesOnDeactivate = false
            window.isReleasedWhenClosed = false
            window.animationBehavior = .none
            // Best effort for legacy capture only. ScreenCaptureKit can
            // include this layer; this flag is not a capture exclusion promise.
            window.sharingType = .none
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary,
                                         .stationary, .ignoresCycle]
            space?.add(window)
            windows.append(window)
            window.orderFrontRegardless()
        }
        return true
    }

    func hide() {
        windows.forEach { $0.orderOut(nil); $0.close() }
        windows = []
        space?.close()
        space = nil
    }
}
