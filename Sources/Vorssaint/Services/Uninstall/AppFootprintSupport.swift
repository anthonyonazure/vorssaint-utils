// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// An app in use right now, which the uninstaller's list never treats as
/// abandoned, whatever its last-used date says.
enum AppActivity: Equatable {
    case running
    case opensAtLogin
}

/// How the uninstaller's app list reads and orders usage: the total space an
/// app takes (bundle plus its data), and when it was last used.
enum AppUsageOrder {
    /// What the row says about use. Nil while the app is still being measured.
    enum LastUsed: Equatable {
        case active(AppActivity)
        case date(Date)
        /// Spotlight has no record of the app being opened. That is not the
        /// same as long ago, so it is never sorted as the oldest.
        case unknown
    }

    static func lastUsed(_ app: InstalledApps.InstalledApp) -> LastUsed? {
        guard let usage = app.usage else { return nil }
        if let activity = app.activity { return .active(activity) }
        if let date = usage.lastUsed { return .date(date) }
        return .unknown
    }

    /// Whether an app is running now or starts with the session. Matched on
    /// the bundle's location first, then on its identifier.
    static func activity(of url: URL, bundleID: String?,
                         running: (paths: Set<String>, bundleIDs: Set<String>),
                         login: (paths: Set<String>, bundleIDs: Set<String>)) -> AppActivity? {
        let path = url.standardizedFileURL.path
        let id = bundleID?.lowercased()
        if running.paths.contains(path) || (id.map(running.bundleIDs.contains) ?? false) { return .running }
        if login.paths.contains(path) || (id.map(login.bundleIDs.contains) ?? false) { return .opensAtLogin }
        return nil
    }

    /// Ties always fall back to the name, so rows never swap places at random.
    private static func byName(_ lhs: InstalledApps.InstalledApp, _ rhs: InstalledApps.InstalledApp) -> Bool {
        lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
    }

    /// Biggest total first: the bundle plus the data it keeps elsewhere.
    /// An app whose size could not be read follows the measured ones, and
    /// apps still being measured sit last.
    static func bySize(_ apps: [InstalledApps.InstalledApp]) -> [InstalledApps.InstalledApp] {
        apps.sorted { lhs, rhs in
            let (a, b) = (lhs.totalSize ?? -1, rhs.totalSize ?? -1)
            if a != b { return a > b }
            if (lhs.usage == nil) != (rhs.usage == nil) { return lhs.usage != nil }
            return byName(lhs, rhs)
        }
    }

    /// Opened longest ago first, so the ones nobody needs are at the top.
    /// Apps in use come after every dated app, as if used just now; apps
    /// with no recorded date follow them, and apps still being measured
    /// come last.
    static func byLastUsed(_ apps: [InstalledApps.InstalledApp]) -> [InstalledApps.InstalledApp] {
        func rank(_ app: InstalledApps.InstalledApp) -> (group: Int, date: Date) {
            switch lastUsed(app) {
            case let .date(date)?: return (0, date)
            case .active?: return (1, .distantFuture)
            case .unknown?: return (2, .distantFuture)
            case nil: return (3, .distantFuture)
            }
        }
        return apps.sorted { lhs, rhs in
            let (a, b) = (rank(lhs), rank(rhs))
            if a.group != b.group { return a.group < b.group }
            if a.date != b.date { return a.date < b.date }
            return byName(lhs, rhs)
        }
    }
}

/// The data an app keeps outside its bundle, found with the uninstaller's own
/// folder list (`UninstallerSupport.searchFolders`) and matching rules
/// (`leftoverHitRecords`, container metadata), so the size the list shows is
/// what the uninstaller would select by default for that app. Folders only
/// related by name start unticked in the uninstaller and are not counted.
enum AppFootprint {
    /// One search folder as listed once for the whole app list.
    struct FolderListing {
        let folder: UninstallerSupport.SearchFolder
        let entries: [UninstallerSupport.DirListing]
        /// For container folders: each entry's identifier from its metadata.
        let containerIDs: [String: String]
    }

    /// Lists every search folder once. `list` and `containerID` are the
    /// uninstaller's own readers.
    static func listings(folders: [UninstallerSupport.SearchFolder],
                         list: (URL, Int) -> [UninstallerSupport.DirListing],
                         containerID: (URL) -> String?) -> [FolderListing] {
        folders.map { folder in
            let entries = list(folder.url, folder.extraChildDepth)
            var ids: [String: String] = [:]
            if folder.readsContainerMetadata {
                for entry in entries {
                    if let id = containerID(folder.url.appendingPathComponent(entry.name)) { ids[entry.name] = id }
                }
            }
            return FolderListing(folder: folder, entries: entries, containerIDs: ids)
        }
    }

    /// The identity the uninstaller matches an app's data with. Shared data
    /// is only claimed for an app in /Applications or ~/Applications whose
    /// identifiers no other listed app uses, as the uninstaller requires.
    static func identity(primaryBundleID: String, ownedBundleIDs: Set<String>, displayNames: [String],
                         teamIDs: Set<String>, groupIDs: Set<String>, trusted: Bool,
                         bundleIDsElsewhere: Set<String>, groupIDsElsewhere: Set<String>) -> UninstallerSupport.Identity {
        let lowered = Set(bundleIDsElsewhere.map { $0.lowercased() })
        let primaryShared = lowered.contains(primaryBundleID.lowercased())
        let mayClaim = trusted && !primaryShared
        let bundleIDs = mayClaim ? Set(ownedBundleIDs.filter { !lowered.contains($0.lowercased()) }) : []
        let groups = mayClaim ? groupIDs.subtracting(groupIDsElsewhere) : []
        return UninstallerSupport.identity(primaryBundleID: primaryBundleID, bundleIDs: bundleIDs,
                                           displayNames: displayNames, teamIDs: teamIDs, groupIDs: groups)
    }

    /// The data folders and files the uninstaller would tick by default.
    static func ownedData(identity: UninstallerSupport.Identity, listings: [FolderListing]) -> [URL] {
        var found: [URL] = []
        for listing in listings {
            let folder = listing.folder
            let matching: UninstallerSupport.Identity
            if folder.requiresSignedGroup {
                matching = UninstallerSupport.Identity(bundleIDs: [], nameTokens: [], teamIDs: [],
                                                       groupIDs: identity.groupIDs)
            } else {
                matching = folder.allowsNameMatches ? identity : UninstallerSupport.technicalIdentity(identity)
            }
            // Every match the uninstaller ticks by default names one of the
            // app's identifiers or groups, so entries that name none of them
            // (nor a team, which can claim an entry without ticking it) are
            // left out before the matcher runs. The answer is the same; it is
            // the difference between a minute and a few seconds for a full list.
            let needles = (matching.bundleIDs.union(matching.groupIDs).union(matching.teamIDs)).map { $0.lowercased() }
            guard matching.bundleIDs.count + matching.groupIDs.count > 0 else { continue }
            let entries = pruned(listing.entries, needles: needles)
            var claimed = Set<String>()
            for hit in UninstallerSupport.leftoverHitRecords(listings: entries, identity: matching,
                                                             extraChildDepth: folder.extraChildDepth,
                                                             crashReporter: folder.crashReporter) {
                claimed.insert(hit.path)
                guard hit.confidence == .exact, hasOwner(hit.path, identity: matching) else { continue }
                found.append(hit.path.split(separator: "/").reduce(folder.url) { $0.appendingPathComponent(String($1)) })
            }
            for entry in listing.entries where !claimed.contains(entry.name) {
                guard let id = listing.containerIDs[entry.name], contains(id, needles),
                      UninstallerSupport.containerMetadataMatches(id, identity: matching) == .exact,
                      hasOwner(id, identity: matching) || hasOwner(entry.name, identity: matching) else { continue }
                found.append(folder.url.appendingPathComponent(entry.name))
            }
        }
        return outermost(found)
    }

    /// The listing with only the entries that name one of `needles`, and the
    /// folders leading to them.
    private static func pruned(_ entries: [UninstallerSupport.DirListing],
                               needles: [String]) -> [UninstallerSupport.DirListing] {
        entries.compactMap { entry in
            let children = pruned(entry.children, needles: needles)
            let named = contains(entry.name, needles) || entry.bundleIdentifier.map { contains($0, needles) } == true
            guard named || !children.isEmpty else { return nil }
            return UninstallerSupport.DirListing(name: entry.name, children: children,
                                                 bundleIdentifier: entry.bundleIdentifier)
        }
    }

    private static func contains(_ text: String, _ needles: [String]) -> Bool {
        let lowered = text.lowercased()
        return needles.contains { lowered.contains($0) }
    }

    /// The uninstaller keeps a match only when it can name the owner: one of
    /// the app's identifiers, or one of its signed groups.
    private static func hasOwner(_ name: String, identity: UninstallerSupport.Identity) -> Bool {
        let last = (name as NSString).lastPathComponent
        return UninstallerSupport.matchingGroupID(last, identity: identity) != nil
            || UninstallerSupport.ownerBundleID(for: last, identity: identity) != nil
    }

    /// Each path once, and nothing inside another path already found.
    private static func outermost(_ urls: [URL]) -> [URL] {
        var kept: [URL] = []
        for url in urls.sorted(by: { $0.path.count < $1.path.count }) {
            let path = url.standardizedFileURL.path
            if kept.contains(where: { path == $0.path || path.hasPrefix($0.path + "/") }) { continue }
            kept.append(url.standardizedFileURL)
        }
        return kept
    }

    /// Disk space the items take, counted the way the uninstaller counts it
    /// (allocated size, links not followed). Nil once `cancel` is set, so a
    /// half-counted total is never shown.
    static func size(of urls: [URL], cancel: CleanerSupport.ScanCancellation) -> Int64? {
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey]
        func allocated(_ url: URL) -> Int64 {
            let values = try? url.resourceValues(forKeys: Set(keys))
            return Int64(values?.totalFileAllocatedSize ?? values?.fileAllocatedSize ?? 0)
        }
        var total: Int64 = 0
        for url in urls {
            if cancel.isCancelled { return nil }
            var isDirectory: ObjCBool = false
            if UninstallerSupport.isSymbolicLink(url) || !FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) {
                total += allocated(url)
                continue
            }
            guard isDirectory.boolValue else { total += allocated(url); continue }
            guard let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: keys,
                                                              options: [], errorHandler: nil) else { continue }
            for case let item as URL in walker {
                if cancel.isCancelled { return nil }
                if UninstallerSupport.isSymbolicLink(item) { continue }
                total += allocated(item)
            }
        }
        return total
    }

    /// The bundle identifiers of the code an app carries for itself: app
    /// extensions, XPC services and login items, as the uninstaller counts
    /// them, read from the usual places inside the bundle.
    static func ownedBundleIDs(in appURL: URL, primary: String?) -> Set<String> {
        var ids = Set(primary.map { [$0] } ?? [])
        let places = ["Contents/PlugIns", "Contents/Extensions", "Contents/XPCServices", "Contents/Library/LoginItems"]
        for place in places {
            let folder = appURL.appendingPathComponent(place, isDirectory: true)
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            for name in names {
                let ext = (name as NSString).pathExtension.lowercased()
                let owned = ext == "appex" || ext == "xpc" || (ext == "app" && place == "Contents/Library/LoginItems")
                guard owned, let id = UninstallerSupport.verifiedBundleID(
                    UninstallerSupport.bundleIdentifier(of: folder.appendingPathComponent(name))) else { continue }
                ids.insert(id)
            }
        }
        return ids
    }
}
