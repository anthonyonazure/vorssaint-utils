// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Darwin
import Foundation

/// The large files and duplicates tools' safety checks, on real temporary
/// files where the disk is the point: files another program has open, folders
/// a scan cannot read, stores that are off limits, iCloud copies, and space
/// shared between APFS clones.
enum CleanerSafetyTests {
    static func run(_ suite: TestSuite) {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent("vorssaint-cleaner-safety-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        filesInUse(suite, root: root)
        unreadableFolders(suite, root: root)
        protectedStores(suite, root: root)
        iCloudCopies(suite)
        sharedSpace(suite, root: root)
    }

    // MARK: - 1. Files in use

    private static func filesInUse(_ suite: TestSuite, root: URL) {
        let held = root.appendingPathComponent("held.bin")
        let free = root.appendingPathComponent("free.bin")
        try? Data(repeating: 1, count: 4096).write(to: held)
        try? Data(repeating: 2, count: 4096).write(to: free)

        // A separate program keeps the file open, as an app editing it would.
        let child = Process()
        child.executableURL = URL(fileURLWithPath: "/bin/sh")
        child.arguments = ["-c", "exec 3<\"$1\"; exec /bin/sleep 30", "sh", held.path]
        child.standardOutput = FileHandle.nullDevice
        child.standardError = FileHandle.nullDevice
        try? child.run()
        var holder: String?
        for _ in 0..<50 {
            holder = FileUseSupport.holder(of: held, fallback: "another app")
            if holder != nil { break }
            usleep(20_000)
        }
        let usage = FileUseSupport.usage(of: [held, free], fallback: "another app")
        suite.expect(holder == "sleep" && usage[held] == "sleep" && usage[free] == nil,
                     "a file another program holds open is reported with that program's name, others are not")
        child.terminate()
        child.waitUntilExit()
        var released = false
        for _ in 0..<50 {
            if FileUseSupport.holder(of: held, fallback: "another app") == nil { released = true; break }
            usleep(20_000)
        }
        suite.expect(released, "once the program closes the file it is no longer reported as in use")

        // This app's own reads during a scan never count against a file.
        if let handle = FileHandle(forReadingAtPath: free.path), let key = FileUseSupport.key(of: free) {
            suite.expect(FileUseSupport.holder(of: free, fallback: "x") == nil
                         && FileUseSupport.openFiles(excluding: nil)[key]?.contains(getpid()) == true,
                         "the scanning app's own open files are left out, though the kernel table has them")
            try? handle.close()
        }
        let key = FileUseSupport.FileKey(device: 1, inode: 2)
        suite.expect(FileUseSupport.holders(of: [key], in: [key: [70, 40]], name: { $0 == 70 ? "Preview" : nil },
                                            fallback: "another app") == [key: "Preview"]
                     && FileUseSupport.holders(of: [key], in: [key: [40]], name: { _ in nil },
                                               fallback: "another app") == [key: "another app"],
                     "a holder is named when the program can be named, and generically otherwise")

        // Large files: the in-use check is the last one, right before the Trash.
        var asked: [String] = []
        var trashed: [String] = []
        let outcomes = CleanerSafetySupport.removeChosen(
            ["changed", "open", "plain", "repo"],
            isProtected: { asked.append("protected:\($0)"); return $0 == "repo" },
            mayRemove: { asked.append("unchanged:\($0)"); return $0 != "changed" },
            holder: { asked.append("holder:\($0)"); return $0 == "open" ? "Preview" : nil },
            trash: { trashed.append($0) })
        suite.expect(outcomes == [.skipped(.changed), .skipped(.inUse("Preview")), .trashed, .skipped(.protected)]
                     && trashed == ["plain"],
                     "a large file open in an app is refused with the app's name and never reaches the Trash")
        suite.expect(asked.filter { $0.hasSuffix(":open") } == ["protected:open", "unchanged:open", "holder:open"]
                     && !asked.contains("holder:changed") && !asked.contains("holder:repo"),
                     "whether a program holds the file is asked after every other check")

        // Duplicates: the same, after the kept copy is proven again.
        var order: [String] = []
        var thrown: [String] = []
        let result = DuplicateFileSupport.removeTicked(
            ["b", "c"], keeping: ["a"],
            mayRemove: { _ in true },
            verify: { order.append("verify:\($0)"); return $0 },
            holder: { order.append("holder:\($0)"); return $0 == "b" ? "Final Cut Pro" : nil },
            trash: { thrown.append($0) })
        suite.expect(result == [.skipped(.inUse("Final Cut Pro")), .trashed] && thrown == ["c"],
                     "a duplicate open in an app is refused with the app's name and never reaches the Trash")
        suite.expect(Array(order.prefix(3)) == ["verify:b", "verify:a", "holder:b"],
                     "a duplicate's holder is asked last, after the kept copy is proven again")

        // Nothing open in an app is ever ticked for the person.
        let home = URL(fileURLWithPath: "/Users/someone", isDirectory: true)
        let open = DuplicateFileSupport.Copy(url: home.appendingPathComponent("Downloads/clip.mov"),
                                             modified: Date(timeIntervalSince1970: 100),
                                             caution: FileCaution(inUseBy: "QuickTime Player"))
        let spare = DuplicateFileSupport.Copy(url: home.appendingPathComponent("Movies/clip.mov"),
                                              modified: Date(timeIntervalSince1970: 200))
        let modes: [DuplicateFileSupport.SelectMode] = [.keepBest, .keepNewest, .keepOldest, .temporaryOnly, .keep(1)]
        suite.expect(modes.allSatisfy { !DuplicateFileSupport.indicesToTick($0, copies: [open, spare], home: home).contains(0) },
                     "a copy open in an app is never ticked by a smart selection")
        suite.expect(!CleanerSafetySupport.autoSelectable(open.url, home: home, caution: open.caution)
                     && CleanerSafetySupport.autoSelectable(spare.url, home: home, caution: spare.caution),
                     "Select all leaves out a large file open in an app")
    }

    // MARK: - 2. Folders a scan cannot read

    private static func unreadableFolders(_ suite: TestSuite, root: URL) {
        let fm = FileManager.default
        let home = root.appendingPathComponent("walk-home", isDirectory: true)
        let locked = home.appendingPathComponent("Locked", isDirectory: true)
        let open = home.appendingPathComponent("Open", isDirectory: true)
        try? fm.createDirectory(at: locked, withIntermediateDirectories: true)
        try? fm.createDirectory(at: open, withIntermediateDirectories: true)
        try? Data(repeating: 3, count: 10).write(to: locked.appendingPathComponent("inside.bin"))
        try? Data(repeating: 4, count: 10).write(to: open.appendingPathComponent("visible.bin"))
        chmod(locked.path, 0o000)
        defer { chmod(locked.path, 0o755) }

        let report = CleanerSafetySupport.WalkReport(home: home)
        var seen: [String] = []
        if let walker = report.enumerator(keys: [.isRegularFileKey]) {
            for case let url as URL in walker { seen.append(url.lastPathComponent) }
        }
        suite.expect(report.unreadableFolders == 1 && seen.contains("visible.bin") && !seen.contains("inside.bin"),
                     "a folder the scan cannot open is counted, so the list never looks complete when it is not")
    }

    // MARK: - 3. Bare repositories and Lightroom catalogs

    private static func protectedStores(_ suite: TestSuite, root: URL) {
        let fm = FileManager.default
        let home = root.appendingPathComponent("home", isDirectory: true)
        let mirror = home.appendingPathComponent("Backups/site.git", isDirectory: true)
        let notRepo = home.appendingPathComponent("Notes", isDirectory: true)
        let catalog = home.appendingPathComponent("Pictures/Lightroom", isDirectory: true)
        let previews = catalog.appendingPathComponent("Catalog Previews.lrdata", isDirectory: true)
        let classicData = catalog.appendingPathComponent("Catalog.lrcat-data", isDirectory: true)
        let loose = home.appendingPathComponent("Pictures/Exports", isDirectory: true)
        for folder in [mirror.appendingPathComponent("objects/pack"), mirror.appendingPathComponent("refs/heads"),
                       notRepo, previews, classicData, loose] {
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try? Data("ref: refs/heads/main\n".utf8).write(to: mirror.appendingPathComponent("HEAD"))
        try? Data("[core]\n\tbare = true\n".utf8).write(to: mirror.appendingPathComponent("config"))
        try? Data(repeating: 5, count: 64).write(to: mirror.appendingPathComponent("objects/pack/pack-1.pack"))
        try? Data("not a repository\n".utf8).write(to: notRepo.appendingPathComponent("HEAD"))
        try? Data(repeating: 6, count: 64).write(to: notRepo.appendingPathComponent("todo.txt"))
        let catalogFile = catalog.appendingPathComponent("Catalog.lrcat")
        let beside = catalog.appendingPathComponent("Catalog-backup.zip")
        let preview = previews.appendingPathComponent("root-pixels.db")
        let export = loose.appendingPathComponent("beach.jpg")
        for file in [catalogFile, beside, preview, export] { try? Data(repeating: 7, count: 64).write(to: file) }

        suite.expect(LargeFileSupport.shouldSkipDirectory(mirror, home: home)
                     && !LargeFileSupport.shouldSkipDirectory(notRepo, home: home),
                     "a bare Git repository is never entered; a folder that merely holds a HEAD file still is")
        suite.expect(LargeFileSupport.shouldSkipDirectory(previews, home: home)
                     && LargeFileSupport.shouldSkipDirectory(classicData, home: home)
                     && !LargeFileSupport.shouldSkipDirectory(loose, home: home),
                     "Lightroom previews and catalog data folders are never entered, other photo folders are")

        let report = CleanerSafetySupport.WalkReport(home: home)
        report.noteFile(beside)
        report.noteFile(export)
        report.noteFile(catalogFile)
        suite.expect(report.excludes(beside) && report.excludes(catalogFile) && !report.excludes(export),
                     "everything beside a Lightroom catalog is left out of a scan, even files met before the catalog")

        suite.expect(!LargeFileSupport.mayRemoveResolved(mirror.appendingPathComponent("objects/pack/pack-1.pack"), home: home)
                     && !LargeFileSupport.mayRemoveResolved(beside, home: home)
                     && !LargeFileSupport.mayRemoveResolved(catalogFile, home: home)
                     && !LargeFileSupport.mayRemoveResolved(preview, home: home)
                     && LargeFileSupport.mayRemoveResolved(export, home: home)
                     && LargeFileSupport.mayRemoveResolved(notRepo.appendingPathComponent("todo.txt"), home: home),
                     "the last check before the Trash refuses files in bare repositories and Lightroom catalogs")
        suite.expect(CleanerSafetySupport.isProtectedFile(beside, home: home)
                     && CleanerSafetySupport.isProtectedFile(mirror.appendingPathComponent("config"), home: home)
                     && !CleanerSafetySupport.isProtectedFile(export, home: home),
                     "a refused file is reported as part of a repository or catalog, not as changed")
    }

    // MARK: - 4. iCloud Desktop and Documents

    private static func iCloudCopies(_ suite: TestSuite) {
        let home = URL(fileURLWithPath: "/Users/someone", isDirectory: true)
        let desktop = home.appendingPathComponent("Desktop", isDirectory: true)
        let documents = home.appendingPathComponent("Documents", isDirectory: true)
        let syncedByMac = { (url: URL) -> Bool? in url == desktop || url == documents ? true : nil }
        let synced = CleanerSafetySupport.iCloudSyncedFolders(home: home, isUbiquitous: syncedByMac)
        suite.expect(synced == [desktop, documents]
                     && CleanerSafetySupport.iCloudSyncedFolders(home: home, isUbiquitous: { _ in false }).isEmpty,
                     "Desktop and Documents count as iCloud folders only when macOS says iCloud syncs them")

        let nothing = { (_: URL) -> Bool? in nil }
        let inDocuments = documents.appendingPathComponent("Taxes/2025.pdf")
        let inDownloads = home.appendingPathComponent("Downloads/2025.pdf")
        let markedFile = home.appendingPathComponent("Projects/2025.pdf")
        suite.expect(CleanerSafetySupport.isICloudCopy(inDocuments, home: home, syncedFolders: synced, isUbiquitous: nothing)
                     && !CleanerSafetySupport.isICloudCopy(inDownloads, home: home, syncedFolders: synced, isUbiquitous: nothing)
                     && CleanerSafetySupport.isICloudCopy(markedFile, home: home, syncedFolders: [],
                                                          isUbiquitous: { $0 == markedFile ? true : nil })
                     && !CleanerSafetySupport.isICloudCopy(inDocuments, home: home, syncedFolders: [], isUbiquitous: nothing),
                     "a copy is an iCloud copy when its folder or the file itself is synced, and only then")

        // Anthony's layout: a spare download and a synced Documents copy.
        let modes: [DuplicateFileSupport.SelectMode] = [.keepBest, .keepNewest, .keepOldest, .temporaryOnly, .keep(0), .keep(1)]
        let download = DuplicateFileSupport.Copy(url: inDownloads, modified: Date(timeIntervalSince1970: 10))
        let cloud = DuplicateFileSupport.Copy(url: inDocuments, modified: Date(timeIntervalSince1970: 20),
                                              caution: FileCaution(inCloud: true))
        suite.expect(DuplicateFileSupport.indicesToTick(.keepBest, copies: [download, cloud], home: home) == [0]
                     && modes.allSatisfy { !DuplicateFileSupport.indicesToTick($0, copies: [download, cloud], home: home).contains(1) },
                     "with a Downloads copy and an iCloud copy, only the Downloads copy is ever ticked")
        let desktopCopy = DuplicateFileSupport.Copy(url: desktop.appendingPathComponent("2025.pdf"),
                                                    modified: Date(timeIntervalSince1970: 5),
                                                    caution: FileCaution(inCloud: true))
        suite.expect(modes.allSatisfy { DuplicateFileSupport.indicesToTick($0, copies: [desktopCopy, cloud], home: home).isEmpty },
                     "a set whose copies are all in iCloud is never ticked, not even the Desktop one")
        suite.expect(!CleanerSafetySupport.autoSelectable(inDocuments, home: home, caution: FileCaution(inCloud: true)),
                     "Select all leaves out a large file kept in iCloud")
    }

    // MARK: - 7. Space shared between copies

    private static func sharedSpace(_ suite: TestSuite, root: URL) {
        let fm = FileManager.default
        let original = root.appendingPathComponent("original.bin")
        let clone = root.appendingPathComponent("clone.bin")
        let copy = root.appendingPathComponent("copy.bin")
        let link = root.appendingPathComponent("link.bin")
        let size = 1_048_576
        try? Data((0..<size).map { UInt8(truncatingIfNeeded: $0 &* 31) }).write(to: original)
        _ = clonefile(original.path, clone.path, 0)
        // Written out anew, not copied: a Finder or FileManager copy would be a clone.
        if let data = try? Data(contentsOf: original) { try? data.write(to: copy) }
        try? fm.linkItem(at: copy, to: link)

        let originalSharing = FreedSpace.sharing(of: original)
        let cloneSharing = FreedSpace.sharing(of: clone)
        guard case let .clone(family) = cloneSharing, originalSharing == cloneSharing, family.members == 2 else {
            suite.expect(false, "the temporary folder must be on APFS so a clone shares its blocks (got \(cloneSharing))")
            return
        }
        let bytes = Int64(size)
        suite.expect(FreedSpace.estimate([(bytes, cloneSharing)]) == FreedSpace.Estimate(bytes: 0, exact: true),
                     "removing a clone while its original stays frees nothing")
        suite.expect(FreedSpace.estimate([(bytes, originalSharing), (bytes, cloneSharing)])
                     == FreedSpace.Estimate(bytes: bytes, exact: true),
                     "removing a whole clone family frees its space once")
        suite.expect(FreedSpace.sharing(of: copy) == .hardLinked
                     && FreedSpace.estimate([(bytes, .hardLinked)]).exact == false,
                     "a file with a second name cannot promise its space back, so it is counted as up to")
        try? fm.removeItem(at: link)
        suite.expect(FreedSpace.sharing(of: copy) == .unshared
                     && FreedSpace.estimate([(bytes, FreedSpace.sharing(of: copy))]) == FreedSpace.Estimate(bytes: bytes, exact: true),
                     "an independent copy frees its whole size")

        // Change part of the clone: now each shares only some of its blocks.
        if let handle = FileHandle(forWritingAtPath: clone.path) {
            try? handle.write(contentsOf: Data(repeating: 0xEE, count: 65_536))
            try? handle.synchronize()
            try? handle.close()
        }
        let partial = FreedSpace.sharing(of: clone)
        suite.expect(partial == .partlyShared
                     && FreedSpace.estimate([(bytes, partial)]) == FreedSpace.Estimate(bytes: bytes, exact: false),
                     "a clone that shares only part of its blocks is shown as up to its size")
        suite.expect(FreedSpace.sharing(of: root.appendingPathComponent("missing.bin")) == .unknown
                     && FreedSpace.sharing(extendedFlags: nil, cloneID: nil, cloneCount: nil, linkCount: 1, device: 1) == .unknown
                     && FreedSpace.estimate([(10, .unknown), (5, .unshared)]) == FreedSpace.Estimate(bytes: 15, exact: false),
                     "when the disk does not say, the estimate becomes up to")

        // The ranking uses what would really be freed.
        let ranked = DuplicateFileSupport.ranked([("clones", Int64(0)), ("copies", Int64(5)), ("big", Int64(9))],
                                                 reclaimable: { $0.1 })
        suite.expect(ranked.map(\.0) == ["big", "copies", "clones"],
                     "sets are ranked by the space their extra copies would really free")
    }
}
