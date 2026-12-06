// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The uninstaller's app list: apps with no recorded use are not sorted as
/// the oldest, apps in use are not abandoned, and the size is the whole
/// footprint, matching what the uninstaller itself would select by default.
enum AppFootprintTests {
    static func app(_ name: String, size: Int64?, data: Int64? = nil, lastUsed: Date? = nil,
                    activity: AppActivity? = nil) -> InstalledApps.InstalledApp {
        var app = InstalledApps.InstalledApp(id: "/Applications/\(name).app", name: name, bundleID: "org.example.\(name)",
                                             url: URL(fileURLWithPath: "/Applications/\(name).app"), isSystem: false)
        app.usage = size.map { InstalledApps.Usage(size: $0, lastUsed: lastUsed) }
        app.dataSize = data
        app.activity = activity
        return app
    }

    static func run(_ suite: TestSuite) {
        let old = Date(timeIntervalSince1970: 1_600_000_000)
        let recent = Date(timeIntervalSince1970: 1_800_000_000)
        let dated = app("Dated", size: 10, lastUsed: old)
        let fresh = app("Fresh", size: 10, lastUsed: recent)
        let never = app("Never", size: 10)
        let running = app("Running", size: 10, lastUsed: old, activity: .running)
        let atLogin = app("AtLogin", size: 10, activity: .opensAtLogin)
        let measuring = app("Measuring", size: nil)

        let order = AppUsageOrder.byLastUsed([never, measuring, running, fresh, atLogin, dated]).map(\.name)
        suite.expect(order.first == "Dated" && order.firstIndex(of: "Never")! > order.firstIndex(of: "Fresh")!,
                     "an app with no recorded use is sorted after every dated app, never as the oldest")
        suite.expect(order == ["Dated", "Fresh", "AtLogin", "Running", "Never", "Measuring"],
                     "apps running now or opening at login sort as in use, after the dated ones and before unknown")
        suite.expect(AppUsageOrder.lastUsed(never) == .unknown && AppUsageOrder.lastUsed(measuring) == nil
                     && AppUsageOrder.lastUsed(running) == .active(.running) && AppUsageOrder.lastUsed(dated) == .date(old),
                     "the row shows unknown, in use or the date, and nothing while still measuring")

        let paths: (paths: Set<String>, bundleIDs: Set<String>) = (["/Applications/Running.app"], [])
        let ids: (paths: Set<String>, bundleIDs: Set<String>) = ([], ["org.example.atlogin"])
        suite.expect(AppUsageOrder.activity(of: URL(fileURLWithPath: "/Applications/Running.app"), bundleID: nil,
                                            running: paths, login: ids) == .running
                     && AppUsageOrder.activity(of: URL(fileURLWithPath: "/Applications/AtLogin.app"),
                                               bundleID: "org.example.AtLogin", running: paths, login: ids) == .opensAtLogin
                     && AppUsageOrder.activity(of: URL(fileURLWithPath: "/Applications/Idle.app"),
                                               bundleID: "org.example.idle", running: paths, login: ids) == nil,
                     "an app running now or starting at login is recognised by location or identifier")

        let slim = app("Slim", size: 500, data: 0)
        let heavy = app("Heavy", size: 100, data: 900)
        let pending = app("Pending", size: nil)
        suite.expect(AppUsageOrder.bySize([slim, pending, heavy]).map(\.name) == ["Heavy", "Slim", "Pending"]
                     && heavy.totalSize == 1000,
                     "the size sort uses the bundle plus its data, not the bundle alone")

        UninstallerTrashTests.checkFootprintMatchesScan(suite)
    }
}

extension UninstallerTrashTests {
    /// Runs the uninstaller's real scan on a disposable home and checks that
    /// the footprint the app list shows is exactly what the scan ticks by
    /// default, so the two can never disagree about an app's data.
    static func checkFootprintMatchesScan(_ suite: TestSuite) {
        let fm = FileManager.default
        let home = fm.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent("footprint-\(UUID())", isDirectory: true)
        let model = AppUninstaller.shared
        let brew = HomebrewManager.shared
        fixtureHome = home
        defer {
            DispatchQueue.pending = []
            brew.callback = nil
            brew.operation = nil
            brew.checkedURL = nil
            model.reset()
            NSWorkspace.shared.registered = [:]
            NSWorkspace.shared.runningApplications = []
            NSWorkspace.shared.frontmostApplication = nil
            fixtureGroups = [:]
            fixtureSpotlightPaths = []
            fixtureHome = nil
            try? fm.removeItem(at: home)
        }
        do {
            let id = "org.fixture.editor"
            let apps = home.appendingPathComponent("Applications", isDirectory: true)
            let editor = apps.appendingPathComponent("Editor.app", isDirectory: true)
            let other = apps.appendingPathComponent("Other.app", isDirectory: true)
            try writeBundle(at: editor, id: id)
            try writeBundle(at: editor.appendingPathComponent("Contents/PlugIns/Share.appex"), id: "\(id).share")
            try writeBundle(at: other, id: "org.fixture.other")
            fixtureGroups[editor] = ["group.\(id)", "group.org.fixture.shared"]
            fixtureGroups[other] = ["group.org.fixture.shared"]

            let library = home.appendingPathComponent("Library", isDirectory: true)
            var sizes = 1
            func file(_ relative: String) throws {
                let url = library.appendingPathComponent(relative)
                try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                sizes += 1
                try Data(repeating: UInt8(sizes), count: 4096 * sizes).write(to: url)
            }
            try file("Preferences/\(id).plist")
            try file("Caches/\(id)/cache.db")
            try file("HTTPStorages/\(id)/storage")
            try file("Containers/\(id).share/Data/state.bin")
            try PropertyListSerialization.data(fromPropertyList: ["MCMMetadataIdentifier": "\(id).share"],
                                               format: .xml, options: 0)
                .write(to: library.appendingPathComponent("Containers/\(id).share/.com.apple.containermanagerd.metadata.plist"))
            try file("Group Containers/group.\(id)/shared.db")
            try file("Group Containers/group.org.fixture.shared/both.db")
            try file("Application Support/Editor/related.bin")
            try file("Preferences/org.fixture.other.plist")

            _ = model.select(appURL: editor)
            DispatchQueue.drain()
            brew.callback?(.success(nil))
            DispatchQueue.drain()
            let ticked = model.items.filter { $0.include && $0.category != .app }
            guard model.phase == .results, !ticked.isEmpty else {
                suite.expect(false, "the uninstaller fixture must finish its scan for the footprint comparison")
                return
            }

            let listings = AppFootprint.listings(
                folders: fixtureFolders(home: home, darwinCache: nil, darwinTemp: nil),
                list: { AppUninstaller.dirListings(at: $0, remainingDepth: $1, fm: FileManager()) },
                containerID: { AppUninstaller.containerMetadataIdentifier(at: $0) })
            let identity = AppFootprint.identity(
                primaryBundleID: id, ownedBundleIDs: AppFootprint.ownedBundleIDs(in: editor, primary: id),
                displayNames: ["Editor"], teamIDs: [], groupIDs: fixtureGroups[editor] ?? [],
                trusted: UninstallerSupport.applicationIsInTrustedInstallRoot(editor, home: home),
                bundleIDsElsewhere: AppFootprint.ownedBundleIDs(in: other, primary: "org.fixture.other"),
                groupIDsElsewhere: fixtureGroups[other] ?? [])
            let owned = AppFootprint.ownedData(identity: identity, listings: listings)
            let size = AppFootprint.size(of: owned, cancel: CleanerSupport.ScanCancellation())
            let scanned = ticked.reduce(Int64(0)) { $0 + $1.size }
            suite.expect(Set(owned.map(\.standardizedFileURL.path)) == Set(ticked.map(\.url.standardizedFileURL.path))
                         && size == scanned && scanned > 0,
                         "the app list's data size is exactly what the uninstaller ticks by default")
            suite.expect(owned.count == 5
                         && !owned.contains { $0.path.contains("group.org.fixture.shared") || $0.path.contains("Application Support") },
                         "preferences, caches, storage, containers and the app's own group count; shared and name-only folders do not")

            let stopped = CleanerSupport.ScanCancellation()
            stopped.cancel()
            suite.expect(AppFootprint.size(of: owned, cancel: stopped) == nil,
                         "a cancelled data measurement reports nothing rather than a partial size")
        } catch {
            suite.expect(false, "the footprint fixture could not be built: \(error)")
        }
    }
}
