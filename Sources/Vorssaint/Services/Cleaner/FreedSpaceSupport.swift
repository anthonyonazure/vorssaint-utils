// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Darwin
import Foundation

/// How much space removing files would really give back. On APFS a copy made
/// in the Finder is usually a clone: it shares its blocks with the original
/// and takes no space of its own, so removing it frees nothing while the
/// original stays. Hard links share one file the same way. When sharing
/// cannot be ruled out, the estimate says "up to".
enum FreedSpace {
    /// Files that share every block with each other. APFS gives every member
    /// the same clone id and counts the members.
    struct CloneFamily: Hashable {
        let device: UInt64
        let cloneID: UInt64
        let members: Int
    }

    /// What a file shares with others, read when it was listed.
    enum Sharing: Equatable {
        /// Only this file uses its blocks.
        case unshared
        /// A clone that still shares all of its blocks with its family.
        case clone(CloneFamily)
        /// Shares some blocks with files that are not known here.
        case partlyShared
        /// Another name (hard link) for a file that has more than one.
        case hardLinked
        /// The disk did not say.
        case unknown
    }

    struct Estimate: Equatable {
        let bytes: Int64
        /// False when some of the space depends on files outside the
        /// selection, so `bytes` is only an upper limit.
        let exact: Bool

        static let zero = Estimate(bytes: 0, exact: true)
    }

    // Values from <sys/stat.h>.
    static let mayShareBlocks: UInt64 = 0x1
    static let sharesAllBlocks: UInt64 = 0x40

    /// The pure decision, from what the disk reported. Each value is nil when
    /// the disk did not return it.
    static func sharing(extendedFlags: UInt64?, cloneID: UInt64?, cloneCount: UInt32?,
                        linkCount: Int, device: UInt64) -> Sharing {
        if linkCount > 1 { return .hardLinked }
        guard let flags = extendedFlags else { return .unknown }
        guard flags & mayShareBlocks != 0 else { return .unshared }
        if flags & sharesAllBlocks != 0, let cloneID, cloneID != 0, let cloneCount, cloneCount > 1 {
            return .clone(CloneFamily(device: device, cloneID: cloneID, members: Int(cloneCount)))
        }
        return .partlyShared
    }

    /// What the disk says about one file now, without following a link.
    static func sharing(of url: URL) -> Sharing {
        var info = stat()
        guard lstat(url.path, &info) == 0 else { return .unknown }
        let attributes = cloneAttributes(of: url.path)
        return sharing(extendedFlags: attributes?.flags, cloneID: attributes?.cloneID,
                       cloneCount: attributes?.count, linkCount: Int(info.st_nlink),
                       device: UInt64(UInt32(bitPattern: info.st_dev)))
    }

    /// The space freed by removing every file in `removed` together. A clone
    /// family frees its blocks once, and only when all of its members go;
    /// anything whose sharing is unknown counts in full and makes the
    /// estimate an upper limit.
    static func estimate(_ removed: [(size: Int64, sharing: Sharing)]) -> Estimate {
        var bytes: Int64 = 0
        var exact = true
        var families: [CloneFamily: (count: Int, size: Int64)] = [:]
        for file in removed {
            switch file.sharing {
            case .unshared:
                bytes += file.size
            case let .clone(family):
                let seen = families[family] ?? (0, 0)
                families[family] = (seen.count + 1, max(seen.size, file.size))
            case .partlyShared, .hardLinked, .unknown:
                bytes += file.size
                exact = false
            }
        }
        for (family, removedMembers) in families where removedMembers.count >= family.members {
            bytes += removedMembers.size
        }
        return Estimate(bytes: bytes, exact: exact)
    }

    // MARK: - Reading the disk

    /// getattrlist's extended common attributes: the file's extended flags,
    /// its clone id and how many files share that id. Asked with packed
    /// invalid attributes, so the layout is fixed and the returned mask says
    /// which values are real.
    private static func cloneAttributes(of path: String) -> (flags: UInt64?, cloneID: UInt64?, count: UInt32?)? {
        let privateSize: attrgroup_t = 0x0000_0008  // ATTR_CMNEXT_PRIVATESIZE
        let cloneIDBit: attrgroup_t = 0x0000_0100   // ATTR_CMNEXT_CLONEID
        let flagsBit: attrgroup_t = 0x0000_0200     // ATTR_CMNEXT_EXT_FLAGS
        let countBit: attrgroup_t = 0x0000_1000     // ATTR_CMNEXT_CLONE_REFCNT
        var request = attrlist()
        request.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        request.commonattr = attrgroup_t(ATTR_CMN_RETURNED_ATTRS)
        request.forkattr = privateSize | cloneIDBit | flagsBit | countBit
        // length (4) + returned set (20) + private size (8) + clone id (8)
        // + flags (8) + clone count (4), in bit order.
        var buffer = [UInt8](repeating: 0, count: 64)
        let options = UInt32(FSOPT_NOFOLLOW) | UInt32(FSOPT_PACK_INVAL_ATTRS) | UInt32(FSOPT_ATTR_CMN_EXTENDED)
        guard getattrlist(path, &request, &buffer, buffer.count, options) == 0 else { return nil }
        return buffer.withUnsafeBytes { raw -> (UInt64?, UInt64?, UInt32?) in
            // The returned set is commonattr, volattr, dirattr, fileattr, forkattr.
            let returned = raw.loadUnaligned(fromByteOffset: 4 + 16, as: attrgroup_t.self)
            let cloneID = raw.loadUnaligned(fromByteOffset: 32, as: UInt64.self)
            let flags = raw.loadUnaligned(fromByteOffset: 40, as: UInt64.self)
            let count = raw.loadUnaligned(fromByteOffset: 48, as: UInt32.self)
            return (returned & flagsBit != 0 ? flags : nil,
                    returned & cloneIDBit != 0 ? cloneID : nil,
                    returned & countBit != 0 ? count : nil)
        }
    }
}

extension DuplicateFileSupport {
    /// Largest real saving first, trimmed to the cap. `reclaimable` is what
    /// removing a set's extra copies would free (see `FreedSpace.estimate`).
    static func ranked<T>(_ groups: [T], reclaimable: (T) -> Int64) -> [T] {
        let scored = groups.map { (group: $0, bytes: reclaimable($0)) }
        return Array(scored.sorted { $0.bytes > $1.bytes }.prefix(maxGroups).map(\.group))
    }
}
