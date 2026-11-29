// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Why a listed file deserves extra care, beyond where it sits. Either reason
/// keeps a file out of every automatic selection; it can still be ticked by
/// hand, and the removal checks again at the last moment.
struct FileCaution: Equatable {
    /// The program that had the file open when the list was made.
    var inUseBy: String?
    /// Synced by iCloud: removing it here also removes it on other devices.
    var inCloud = false

    var blocksAutoSelect: Bool { inUseBy != nil || inCloud }
}

/// Rules shared by the large files and duplicates tools that go beyond the
/// path checks in `LargeFileSupport`: which stores are off limits, which
/// copies live in iCloud, and how much of the home folder a scan could read.
enum CleanerSafetySupport {
    // MARK: - Folders that are off limits

    /// A bare Git repository (a `name.git` folder kept for backups or as a
    /// mirror) has no `.git` inside: the repository files sit at its top.
    static func isBareGitRepository(_ folder: URL, exists: (String) -> Bool) -> Bool {
        func has(_ name: String) -> Bool { exists(folder.appendingPathComponent(name).path) }
        guard has("HEAD") else { return false }
        return has("config") && has("objects") && has("refs")
    }

    /// Lightroom keeps previews and catalog data in folders named after the
    /// catalog, whether or not macOS shows them as packages.
    private static let lightroomFolderSuffixes = [".lrdata", ".lrcat-data", ".lrlibrary"]
    /// The catalog itself and the files SQLite keeps beside it while it is open.
    private static let lightroomFileSuffixes = [".lrcat", ".lrcat-wal", ".lrcat-shm",
                                                ".lrcat-journal", ".lrcat.lock"]

    static func isLightroomFolder(_ folder: URL) -> Bool {
        let name = folder.lastPathComponent.lowercased()
        return lightroomFolderSuffixes.contains { name.hasSuffix($0) }
    }

    static func isLightroomFile(_ url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased()
        return lightroomFileSuffixes.contains { name.hasSuffix($0) }
    }

    /// Whether a folder is a store that is never entered: a bare repository
    /// or a Lightroom data folder. Normal repositories and database folders
    /// are recognised by `LargeFileSupport.protectedFolderMarkers`.
    static func isProtectedStore(_ folder: URL, exists: (String) -> Bool) -> Bool {
        isLightroomFolder(folder) || isBareGitRepository(folder, exists: exists)
    }

    /// Whether a folder holds a Lightroom catalog. Its previews, backups and
    /// everything else beside the catalog belong to it.
    static func isCatalogFolder(_ folder: URL, listing: (String) -> [String]?) -> Bool {
        listing(folder.path)?.contains { isLightroomFile(URL(fileURLWithPath: $0)) } ?? false
    }

    static func defaultListing(_ path: String) -> [String]? {
        try? FileManager.default.contentsOfDirectory(atPath: path)
    }

    /// The last check's view of catalogs: the file is one of a catalog's own
    /// files, or some folder between home and it holds a catalog. Home
    /// itself is not counted, as for repositories.
    static func isInsideCatalog(_ url: URL, home: URL,
                                listing: (String) -> [String]? = defaultListing) -> Bool {
        if isLightroomFile(url) { return true }
        let homePath = home.standardizedFileURL.path
        var folder = url.standardizedFileURL.deletingLastPathComponent()
        while folder.path.hasPrefix(homePath + "/") {
            if isLightroomFolder(folder) || isCatalogFolder(folder, listing: listing) { return true }
            folder = folder.deletingLastPathComponent()
        }
        return false
    }

    // MARK: - What a scan could not see

    /// Collects what one walk of the home folder learned besides the files:
    /// how many folders it could not open, and which folders hold a Lightroom
    /// catalog. Used by one walk on one thread.
    final class WalkReport {
        let home: URL
        private(set) var unreadableFolders = 0
        private(set) var catalogFolders = Set<String>()

        init(home: URL) { self.home = home }

        /// The folder walk both tools use. A folder that cannot be opened,
        /// usually for lack of Full Disk Access, is counted instead of being
        /// passed over in silence, so the list never looks complete when it
        /// is not.
        func enumerator(keys: [URLResourceKey]) -> FileManager.DirectoryEnumerator? {
            FileManager.default.enumerator(
                at: home, includingPropertiesForKeys: keys,
                options: [.skipsPackageDescendants, .skipsHiddenFiles],
                errorHandler: { [weak self] _, _ in
                    self?.unreadableFolders += 1
                    return true
                })
        }

        /// Records a regular file the walk met. A catalog can sit beside
        /// files the walk saw first, so the folder is remembered and the
        /// results are filtered once the walk is over.
        func noteFile(_ url: URL) {
            guard CleanerSafetySupport.isLightroomFile(url) else { return }
            let folder = url.standardizedFileURL.deletingLastPathComponent()
            if folder.path != home.standardizedFileURL.path { catalogFolders.insert(folder.path) }
        }

        /// Whether a found file must be left out: one of a catalog's files,
        /// or inside a folder that holds a catalog.
        func excludes(_ url: URL) -> Bool {
            if CleanerSafetySupport.isLightroomFile(url) { return true }
            var folder = url.standardizedFileURL.deletingLastPathComponent().path
            let homePath = home.standardizedFileURL.path
            while folder.hasPrefix(homePath + "/") {
                if catalogFolders.contains(folder) { return true }
                folder = (folder as NSString).deletingLastPathComponent
            }
            return false
        }
    }

    // MARK: - iCloud

    /// Desktop and Documents, when iCloud syncs them. Read from the folders
    /// themselves, so a Mac that does not sync them gets nothing.
    static func iCloudSyncedFolders(home: URL,
                                    isUbiquitous: (URL) -> Bool? = freshUbiquity) -> [URL] {
        ["Desktop", "Documents"].map { home.appendingPathComponent($0, isDirectory: true) }
            .filter { isUbiquitous($0) == true }
    }

    /// Whether a file is a copy iCloud keeps in sync: macOS says so for the
    /// file itself, it sits in a synced Desktop or Documents folder, or its
    /// real location is inside iCloud Drive.
    static func isICloudCopy(_ url: URL, home: URL, syncedFolders: [URL],
                             isUbiquitous: (URL) -> Bool? = freshUbiquity) -> Bool {
        if isUbiquitous(url) == true { return true }
        let path = url.standardizedFileURL.path
        if syncedFolders.contains(where: { path.hasPrefix($0.standardizedFileURL.path + "/") }) { return true }
        let real = url.resolvingSymlinksInPath().standardizedFileURL.path
        let drive = home.appendingPathComponent("Library/Mobile Documents", isDirectory: true)
            .standardizedFileURL.path
        return real.hasPrefix(drive + "/")
    }

    /// Read through a fresh URL: one handed out by a folder walk keeps the
    /// values it was listed with.
    static func freshUbiquity(_ url: URL) -> Bool? {
        try? URL(fileURLWithPath: url.path).resourceValues(forKeys: [.isUbiquitousItemKey]).isUbiquitousItem
    }

    // MARK: - Selecting

    /// Whether Select all, or a smart selection, may tick a file for the
    /// person: never one in a risky place, open in an app, or in iCloud.
    static func autoSelectable(_ url: URL, home: URL, caution: FileCaution) -> Bool {
        DuplicateFileSupport.placement(of: url, home: home).risk == nil && !caution.blocksAutoSelect
    }

    // MARK: - Removing large files

    /// Why a ticked large file was left where it is.
    enum SkipReason: Equatable {
        /// It changed, moved, or its folder now leads outside what the scan saw.
        case changed
        /// It belongs to a code repository, a database or a photo catalog.
        case protected
        /// A program has it open right now.
        case inUse(String)
        /// The Trash refused it.
        case trashFailed
    }

    enum RemovalOutcome: Equatable {
        case trashed
        case skipped(SkipReason)
    }

    /// Removes the chosen files one at a time and says what happened to each.
    /// Every check reads the disk again; whether a program holds the file
    /// open is asked last, right before the Trash, so a file opened while the
    /// list sat on screen is never pulled from under the app using it.
    static func removeChosen<Item>(
        _ chosen: [Item],
        isProtected: (Item) -> Bool,
        mayRemove: (Item) -> Bool,
        holder: (Item) -> String?,
        trash: (Item) throws -> Void
    ) -> [RemovalOutcome] {
        chosen.map { item in
            if isProtected(item) { return .skipped(.protected) }
            guard mayRemove(item) else { return .skipped(.changed) }
            if let app = holder(item) { return .skipped(.inUse(app)) }
            do {
                try trash(item)
                return .trashed
            } catch {
                return .skipped(.trashFailed)
            }
        }
    }

    /// Whether the real location of a file, resolved through any shortcut,
    /// is inside a repository, a database folder or a photo catalog.
    static func isProtectedFile(_ url: URL, home: URL) -> Bool {
        let real = url.deletingLastPathComponent().resolvingSymlinksInPath()
            .appendingPathComponent(url.lastPathComponent)
        let realHome = home.resolvingSymlinksInPath()
        return LargeFileSupport.isInsideProtectedFolder(real, home: realHome)
            || isInsideCatalog(real, home: realHome)
    }
}
