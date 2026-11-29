// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Darwin
import Foundation

/// Which running programs have a file open, read from the kernel's table of
/// open files for every process this user may inspect. Files are matched by
/// disk and file number, never by path, so a second name for the same file
/// (a hard link, a folder reached through a shortcut) is still recognised.
/// Processes of other users are not visible without administrator rights;
/// the files these tools offer live in the user's own home folder.
enum FileUseSupport {
    struct FileKey: Hashable {
        let device: UInt32
        let inode: UInt64
    }

    /// The file a path names now, read with lstat so a link is never followed.
    static func key(of url: URL) -> FileKey? {
        var info = stat()
        guard lstat(url.path, &info) == 0 else { return nil }
        return FileKey(device: UInt32(bitPattern: info.st_dev), inode: UInt64(info.st_ino))
    }

    /// Every open file of every visible process, with the processes holding
    /// it. `excluding` leaves out one process, normally this app, whose own
    /// reads during a scan are not a reason to keep a file.
    static func openFiles(excluding excluded: pid_t? = getpid()) -> [FileKey: [pid_t]] {
        var table: [FileKey: [pid_t]] = [:]
        for pid in allProcesses() where pid > 0 && pid != excluded {
            for key in openFileKeys(of: pid) {
                table[key, default: []].append(pid)
            }
        }
        return table
    }

    /// Who holds each of `keys` open, named for a person. A file nobody
    /// holds is absent from the result.
    static func holders(of keys: Set<FileKey>, in table: [FileKey: [pid_t]],
                        name: (pid_t) -> String?, fallback: String) -> [FileKey: String] {
        var result: [FileKey: String] = [:]
        for key in keys {
            guard let pids = table[key], !pids.isEmpty else { continue }
            let named = pids.sorted().lazy.compactMap(name).first
            result[key] = named ?? fallback
        }
        return result
    }

    /// The listing check: which of `urls` some program has open now, and by
    /// whom. One pass over the process table answers for all of them.
    static func usage(of urls: [URL], fallback: String) -> [URL: String] {
        let keys = Dictionary(urls.compactMap { url in key(of: url).map { (url, $0) } },
                              uniquingKeysWith: { first, _ in first })
        guard !keys.isEmpty else { return [:] }
        let held = holders(of: Set(keys.values), in: openFiles(), name: programName, fallback: fallback)
        return keys.compactMapValues { held[$0] }
    }

    /// The last check before the Trash, for one file, read fresh.
    static func holder(of url: URL, fallback: String) -> String? {
        guard let key = key(of: url) else { return nil }
        return holders(of: [key], in: openFiles(), name: programName, fallback: fallback)[key]
    }

    /// The name a person knows a process by: the app it belongs to, or its
    /// own program name when it is not part of an app.
    static func programName(_ pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        if length > 0 {
            let path = String(cString: buffer)
            if let app = StartupItemSupport.owningApp(ofProgram: path) {
                return InstalledApps.displayName(fromFinderName: FileManager.default.displayName(atPath: app.path))
            }
            let file = (path as NSString).lastPathComponent
            if !file.isEmpty { return file }
        }
        var name = [CChar](repeating: 0, count: 256)
        guard proc_name(pid, &name, UInt32(name.count)) > 0 else { return nil }
        let text = String(cString: name)
        return text.isEmpty ? nil : text
    }

    // MARK: - Process table

    private static func allProcesses() -> [pid_t] {
        let estimate = proc_listallpids(nil, 0)
        guard estimate > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(estimate) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        guard count > 0 else { return [] }
        return Array(pids.prefix(Int(count)))
    }

    /// The files one process has open. A process that cannot be inspected
    /// (another user's, or one that just quit) has none.
    private static func openFileKeys(of pid: pid_t) -> [FileKey] {
        let bytes = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard bytes > 0 else { return [] }
        let stride = MemoryLayout<proc_fdinfo>.stride
        var fds = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(bytes) / stride + 16)
        let filled = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fds, Int32(fds.count * stride))
        guard filled > 0 else { return [] }
        var keys: [FileKey] = []
        for fd in fds.prefix(Int(filled) / stride) where fd.proc_fdtype == UInt32(PROX_FDTYPE_VNODE) {
            var info = vnode_fdinfo()
            let size = Int32(MemoryLayout<vnode_fdinfo>.stride)
            guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDVNODEINFO, &info, size) == size else { continue }
            keys.append(FileKey(device: info.pvi.vi_stat.vst_dev, inode: info.pvi.vi_stat.vst_ino))
        }
        return keys
    }
}
