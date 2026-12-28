// SPDX-License-Identifier: GPL-3.0-or-later
// Run only on a spare Mac: this deliberately shows a dimming overlay and
// posts input to its own white fixture window. Never run on an active desktop.
// Compile with production IdleDisplayOverlay, NotchOverlaySpace, and the
// production BrightnessSupport.softwareDimFactor method (no hardware writes).

import AppKit
import ScreenCaptureKit

final class IdleProbeView: NSView {
    var clicks = 0
    var keys = 0
    override var acceptsFirstResponder: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.white.setFill()
        NSBezierPath(rect: bounds).fill()
    }
    override func mouseDown(with event: NSEvent) { clicks += 1 }
    override func keyDown(with event: NSEvent) { keys += 1 }
}

@main
enum IdleDisplayOverlayProbe {
    static let overlay = IdleDisplayOverlay()
    static var fixture: NSWindow!
    static let receiver = IdleProbeView()
    static var original: NSRunningApplication?

    static func later(_ seconds: Double, _ work: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    static func sample(_ label: String) {
        guard CGPreflightScreenCaptureAccess() else {
            print("CAPTURE_SKIPPED", label)
            return
        }
        SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: true) { content, error in
            guard let display = content?.displays.first else {
                print("CAPTURE_ERROR", label, String(describing: error)); return
            }
            let config = SCStreamConfiguration()
            config.width = display.width
            config.height = display.height
            config.showsCursor = false
            let filter = SCContentFilter(display: display, excludingWindows: [])
            SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) { image, error in
                guard let image else { print("CAPTURE_ERROR", label, String(describing: error)); return }
                let bitmap = NSBitmapImageRep(cgImage: image)
                let color = bitmap.colorAt(x: image.width / 2, y: image.height / 2)?.usingColorSpace(.deviceRGB)
                print("CAPTURE_CENTER", label, color?.redComponent ?? -1)
                fflush(stdout)
            }
        }
    }

    static func main() {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        guard session?["CGSSessionScreenIsLocked"] as? Bool != true else {
            print("SKIPPED_LOCKED_DESKTOP")
            return
        }
        let app = NSApplication.shared
        original = NSWorkspace.shared.frontmostApplication
        guard let screen = NSScreen.screens.first else { print("NO_DISPLAY"); return }
        app.setActivationPolicy(.regular)
        fixture = NSWindow(contentRect: screen.visibleFrame,
                           styleMask: [.titled, .resizable, .closable], backing: .buffered, defer: false)
        fixture.title = "Idle dim validation fixture"
        fixture.backgroundColor = .white
        fixture.contentView = receiver
        fixture.collectionBehavior = [.fullScreenPrimary]
        fixture.makeKeyAndOrderFront(nil)
        fixture.makeFirstResponder(receiver)
        app.activate(ignoringOtherApps: true)
        print("PROBE_PID", ProcessInfo.processInfo.processIdentifier, "DISPLAYS", NSScreen.screens.count)
        later(1) { sample("baseline") }
        later(2) {
            print("SHOW", overlay.show(), "KEY_PRESERVED", NSApp.keyWindow === fixture)
            let panels = NSApp.windows.filter { $0 is NSPanel }
            print("PANELS", panels.count, "CLICK_THROUGH", panels.allSatisfy(\.ignoresMouseEvents),
                  "NONACTIVATING", panels.allSatisfy { $0.styleMask.contains(.nonactivatingPanel) })
            sample("dimmed")
        }
        if CommandLine.arguments.contains("--exit-with-overlay") {
            later(4) {
                // No hide/close call: process death must remove every overlay.
                print("EXIT_WITHOUT_RESTORE")
                original?.activate(options: [])
                exit(0)
            }
        } else {
            later(3) {
                guard CGPreflightPostEventAccess() else { print("INPUT_SKIPPED"); return }
                let center = CGPoint(x: screen.frame.midX, y: screen.frame.height - screen.frame.midY)
                for type in [CGEventType.leftMouseDown, .leftMouseUp] {
                    CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: center,
                            mouseButton: .left)?.post(tap: .cghidEventTap)
                }
                for down in [true, false] {
                    CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down)?.post(tap: .cghidEventTap)
                }
            }
            later(4) {
                print("RECEIVED_CLICKS", receiver.clicks, "RECEIVED_KEYS", receiver.keys)
                fixture.toggleFullScreen(nil)
            }
            later(7) {
                print("FULLSCREEN", fixture.styleMask.contains(.fullScreen))
                sample("fullscreen-dimmed")
            }
            later(8) { fixture.toggleFullScreen(nil) }
            later(10) { overlay.hide(); sample("restored") }
            later(12) {
                print("OVERLAYS_REMAINING", NSApp.windows.filter { $0 is NSPanel && $0.isVisible }.count)
                original?.activate(options: [])
                NSApp.terminate(nil)
            }
        }
        later(20) { exit(2) }
        app.run()
    }
}
