// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Foundation

/// Measures the data each app in the uninstaller's list keeps outside its
/// bundle. The uninstaller's search folders are listed once for the whole
/// list, and every app is matched against that listing with the uninstaller's
/// own rules (see `AppFootprint`). Without Full Disk Access the sandboxed
/// containers of other apps are left alone, so macOS never asks about them,
/// and the total is marked as partial.
final class AppFootprintScanner {
    private let listings: [AppFootprint.FolderListing]
    let isPartial: Bool
    private let home: URL
    // Keyed by bundle path: two copies of one app share an identifier.
    private var bundleIDs: [String: Set<String>] = [:]
    private var groups: [String: Set<String>] = [:]
    private var teams: [String: Set<String>] = [:]

    /// Reads the folders and every listed app's identifiers. Call it off the
    /// main thread.
    init(apps: [InstalledApps.InstalledApp], includeContainers: Bool,
         cancel: CleanerSupport.ScanCancellation) {
        home = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        isPartial = !includeContainers
        let folders = UninstallerSupport.searchFolders(
            home: home,
            darwinCache: AppUninstaller.darwinUserDirectory(_CS_DARWIN_USER_CACHE_DIR),
            darwinTemp: AppUninstaller.darwinUserDirectory(_CS_DARWIN_USER_TEMP_DIR))
            .filter { includeContainers || $0.kind != .containers }
        listings = cancel.isCancelled ? [] : AppFootprint.listings(
            folders: folders,
            list: { AppUninstaller.dirListings(at: $0, remainingDepth: $1, fm: FileManager()) },
            containerID: { AppUninstaller.containerMetadataIdentifier(at: $0) })
        for app in apps where !app.isSystem {
            if cancel.isCancelled { return }
            let path = app.url.standardizedFileURL.path
            let primary = UninstallerSupport.verifiedBundleID(UninstallerSupport.bundleIdentifier(of: app.url))
            bundleIDs[path] = AppFootprint.ownedBundleIDs(in: app.url, primary: primary)
            let signing = AppUninstaller.codeSigningIdentity(at: app.url, requireValidSignature: false)
            groups[path] = signing.groupIDs
            teams[path] = signing.teamIDs
        }
    }

    /// The data size of one app, or nil when it was cancelled part way.
    func dataSize(of app: InstalledApps.InstalledApp, cancel: CleanerSupport.ScanCancellation) -> Int64? {
        guard !app.isSystem, let primary = UninstallerSupport.verifiedBundleID(
            UninstallerSupport.bundleIdentifier(of: app.url)) else { return 0 }
        let path = app.url.standardizedFileURL.path
        let key = path + (isPartial ? "#partial" : "")
        Self.cacheLock.lock()
        let cached = Self.cache[key]
        Self.cacheLock.unlock()
        if let cached, Date().timeIntervalSince(cached.measured) < 600 { return cached.size }

        var elsewhereIDs = Set<String>()
        var elsewhereGroups = Set<String>()
        for (other, owned) in bundleIDs where other != path { elsewhereIDs.formUnion(owned) }
        for (other, claimed) in groups where other != path { elsewhereGroups.formUnion(claimed) }
        let info = UninstallerSupport.infoDictionary(of: app.url)
        var names = UninstallerSupport.displayNames(
            localizedName: FileManager.default.displayName(atPath: app.url.path),
            fileName: app.url.lastPathComponent,
            bundleName: info?["CFBundleName"] as? String,
            bundleDisplayName: info?["CFBundleDisplayName"] as? String)
        if let executable = info?["CFBundleExecutable"] as? String { names.append(executable) }
        let identity = AppFootprint.identity(
            primaryBundleID: primary, ownedBundleIDs: bundleIDs[path] ?? [primary], displayNames: names,
            teamIDs: teams[path] ?? [], groupIDs: groups[path] ?? [],
            trusted: UninstallerSupport.applicationIsInTrustedInstallRoot(app.url, home: home),
            bundleIDsElsewhere: elsewhereIDs, groupIDsElsewhere: elsewhereGroups)
        let owned = AppFootprint.ownedData(identity: identity, listings: listings)
        guard let size = AppFootprint.size(of: owned, cancel: cancel) else { return nil }
        Self.cacheLock.lock()
        Self.cache[key] = (size, Date())
        Self.cacheLock.unlock()
        return size
    }

    /// Data sizes kept for ten minutes, like the bundle sizes, so reopening
    /// the picker does not walk every app's data again.
    private static let cacheLock = NSLock()
    private static var cache: [String: (size: Int64, measured: Date)] = [:]

    /// The apps that start with this session: set to open at login, or with a
    /// login helper or background agent turned on, or one of the user's own
    /// launch agents that runs at login from inside the app. If the login
    /// items store cannot be read, only the user's launch agents count, so an
    /// app is never called abandoned because the store was unreadable.
    static func appsStartingAtLogin() -> (paths: Set<String>, bundleIDs: Set<String>) {
        var paths = Set<String>()
        var ids = Set<String>()
        if let records = try? BackgroundItemsSupport.loadRecords() {
            let login = BackgroundItemsSupport.appsStartingAtLogin(BackgroundItemsSupport.entries(from: records))
            paths = login.paths
            ids = login.bundleIDs
        }
        let agents = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/LaunchAgents")
        let plists = (try? FileManager.default.contentsOfDirectory(at: agents, includingPropertiesForKeys: nil)) ?? []
        for url in plists where url.pathExtension == "plist" {
            guard let plist = NSDictionary(contentsOf: url) as? [String: Any],
                  let entry = StartupItemSupport.entry(from: plist), entry.runAtLoad, !entry.plistDisabled,
                  let app = StartupItemSupport.owningApp(ofProgram: entry.program) else { continue }
            paths.insert(URL(fileURLWithPath: app.path).standardizedFileURL.path)
        }
        return (paths, ids)
    }

    /// The apps running now. Read on the main thread.
    static func runningApps() -> (paths: Set<String>, bundleIDs: Set<String>) {
        let running = NSWorkspace.shared.runningApplications
        return (Set(running.compactMap { $0.bundleURL?.standardizedFileURL.path }),
                Set(running.compactMap { $0.bundleIdentifier?.lowercased() }))
    }
}
