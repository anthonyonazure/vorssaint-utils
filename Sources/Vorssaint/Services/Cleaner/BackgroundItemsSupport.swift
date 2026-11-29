// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Darwin
import Foundation

/// Reads the login items and background items macOS lists under System
/// Settings › General › Login Items: apps set to open at login, the login
/// helpers and background agents apps register (SMAppService), and the
/// system-wide services they install. macOS keeps them in a store that an app
/// with Full Disk Access may read; without it the read is refused quietly, no
/// prompt appears, and nothing here asks for a password or changes anything. The store
/// is not a public format, so it is decoded strictly: anything unexpected
/// makes the read fail, and the tab then says so and offers the Settings pane.
enum BackgroundItemsSupport {
    static let storeFolder = URL(fileURLWithPath: "/private/var/db/com.apple.backgroundtaskmanagement", isDirectory: true)
    /// The store for system-wide services, kept under the "nobody" account.
    static let systemStoreUUID = "FFFFEEEE-DDDD-CCCC-BBBB-AAAAFFFFFFFE"

    /// One item as the store records it.
    struct Record: Equatable {
        var type: Int
        var disposition: Int
        var identifier: String?
        var name: String?
        var developer: String?
        var bundleID: String?
        var url: URL?
        var container: String?
        /// From the system-wide store. An app there is only the owner of a
        /// system-wide service, never an app that opens at login.
        var fromSystemStore = false
    }

    enum Kind: Int, Equatable, Comparable {
        /// An app set to open at login.
        case app
        /// A helper app inside another app that starts at login.
        case loginItem
        /// A background agent an app registered for this user.
        case agent
        /// A system-wide service an app registered.
        case daemon

        static func < (lhs: Kind, rhs: Kind) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// A row for the startup tab.
    struct Entry: Identifiable, Equatable {
        let id: String
        let kind: Kind
        let name: String
        let developer: String?
        /// The app the item belongs to, for helpers, agents and services.
        let ownerName: String?
        let ownerBundleID: String?
        let ownerURL: URL?
        /// The item itself on disk, when the store says where.
        let itemURL: URL?
        /// The bundle identifier of an app that opens at login.
        let bundleID: String?
        /// Turned on and allowed in System Settings.
        let isOn: Bool
    }

    // Bits from the store's type and disposition fields.
    static let typeApp = 0x2, typeLoginItem = 0x4, typeAgent = 0x8, typeDaemon = 0x10, typeLegacy = 0x10000
    static let enabled = 0x1, allowed = 0x2

    /// The rows worth showing. Legacy entries are the plist files in the
    /// LaunchAgents and LaunchDaemons folders, which the tab already lists
    /// from the folders themselves, so they are left out here. An app shows
    /// only when it is set to open at login.
    static func entries(from records: [Record]) -> [Entry] {
        var apps: [String: Record] = [:]
        for record in records where record.type & typeApp != 0 {
            if let identifier = record.identifier { apps[identifier] = record }
        }
        var result: [Entry] = []
        for record in records where record.type & typeLegacy == 0 {
            let kind: Kind
            if record.type & typeDaemon != 0 { kind = .daemon }
            else if record.type & typeAgent != 0 { kind = .agent }
            else if record.type & typeLoginItem != 0 { kind = .loginItem }
            else if record.type & typeApp != 0 { kind = .app }
            else { continue }
            let isOn = record.disposition & (enabled | allowed) == (enabled | allowed)
            if kind == .app && (record.disposition & enabled == 0 || record.fromSystemStore) { continue }
            let identifier = record.identifier ?? record.url?.path ?? UUID().uuidString
            let owner = record.container.flatMap { apps[$0] }
            let ownerURL = owner?.url.flatMap(absoluteFileURL)
            var itemURL = record.url.flatMap(absoluteFileURL)
            if itemURL == nil, let ownerURL, let path = record.url?.path, path.hasPrefix("/Contents/") {
                itemURL = ownerURL.appendingPathComponent(String(path.dropFirst()))
            }
            result.append(Entry(
                id: identifier, kind: kind,
                name: nonEmpty(record.name) ?? nonEmpty(owner?.name) ?? bundleID(fromIdentifier: identifier),
                developer: nonEmpty(record.developer) ?? nonEmpty(owner?.developer),
                ownerName: kind == .app ? nil : nonEmpty(owner?.name),
                ownerBundleID: record.container.map(bundleID(fromIdentifier:)),
                ownerURL: kind == .app ? nil : ownerURL,
                itemURL: itemURL,
                bundleID: kind == .app ? (nonEmpty(record.bundleID) ?? bundleID(fromIdentifier: identifier)) : nil,
                isOn: isOn))
        }
        return result.sorted {
            ($0.kind, $0.name.lowercased()) < ($1.kind, $1.name.lowercased())
        }
    }

    /// The apps that start with this user's session: apps set to open at
    /// login, and apps whose login helper or background agent is on.
    static func appsStartingAtLogin(_ entries: [Entry]) -> (bundleIDs: Set<String>, paths: Set<String>) {
        var ids = Set<String>()
        var paths = Set<String>()
        for entry in entries where entry.isOn {
            switch entry.kind {
            case .app:
                if let id = entry.bundleID { ids.insert(id.lowercased()) }
                if let url = entry.itemURL { paths.insert(url.standardizedFileURL.path) }
            case .loginItem, .agent:
                if let id = entry.ownerBundleID { ids.insert(id.lowercased()) }
                if let url = entry.ownerURL { paths.insert(url.standardizedFileURL.path) }
            case .daemon:
                break
            }
        }
        return (ids, paths)
    }

    /// "2.com.example.app" names an app record; the number is its type.
    static func bundleID(fromIdentifier identifier: String) -> String {
        guard let dot = identifier.firstIndex(of: "."),
              Int(identifier[..<dot]) != nil else { return identifier }
        return String(identifier[identifier.index(after: dot)...])
    }

    private static func absoluteFileURL(_ url: URL) -> URL? {
        guard url.isFileURL, url.path.hasPrefix("/"), !url.path.hasPrefix("/Contents/") else { return nil }
        return url
    }

    private static func nonEmpty(_ text: String?) -> String? {
        guard let text, !text.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return text
    }

    // MARK: - Reading the store

    enum ReadError: Error {
        case noStore
        case unreadable
    }

    /// The newest store file for an account: "BackgroundItems-v<n>-<uuid>.btm".
    static func storeURL(for uuid: String, in names: [String], folder: URL = storeFolder) -> URL? {
        var best: (version: Int, name: String)?
        let suffix = "-\(uuid.uppercased()).BTM"
        for name in names where name.hasPrefix("BackgroundItems-v") && name.uppercased().hasSuffix(suffix) {
            let middle = name.dropFirst("BackgroundItems-v".count).dropLast(suffix.count)
            guard let version = Int(middle) else { continue }
            if best == nil || version > best!.version { best = (version, name) }
        }
        return best.map { folder.appendingPathComponent($0.name) }
    }

    /// This user's account id, which names their store file. The membership
    /// call is part of the system library but not exposed to Swift, so it is
    /// looked up by name.
    static func currentUserUUID() -> String? {
        typealias UIDToUUID = @convention(c) (uid_t, UnsafeMutablePointer<UInt8>) -> Int32
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "mbr_uid_to_uuid") else { return nil }
        let call = unsafeBitCast(symbol, to: UIDToUUID.self)
        var uuid = [UInt8](repeating: 0, count: 16)
        guard call(getuid(), &uuid) == 0 else { return nil }
        return NSUUID(uuidBytes: uuid).uuidString
    }

    /// Every record in this user's store and the system-wide store.
    static func loadRecords(folder: URL = storeFolder) throws -> [Record] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        var stores: [(url: URL, system: Bool)] = []
        if let user = currentUserUUID(), let url = storeURL(for: user, in: names, folder: folder) {
            stores.append((url, false))
        }
        if let url = storeURL(for: systemStoreUUID, in: names, folder: folder) { stores.append((url, true)) }
        guard !stores.isEmpty else { throw ReadError.noStore }
        var records: [Record] = []
        for store in stores {
            guard let data = try? Data(contentsOf: store.url) else { throw ReadError.unreadable }
            records += try self.records(fromArchive: data).map { record in
                var marked = record
                marked.fromSystemStore = store.system
                return marked
            }
        }
        return records
    }

    /// Decodes one store file with secure coding on: only the classes named
    /// here may appear where they are read.
    static func records(fromArchive data: Data) throws -> [Record] {
        let unarchiver: NSKeyedUnarchiver
        do { unarchiver = try NSKeyedUnarchiver(forReadingFrom: data) } catch { throw ReadError.unreadable }
        unarchiver.requiresSecureCoding = true
        unarchiver.decodingFailurePolicy = .setErrorAndReturn
        unarchiver.setClass(StoreReader.self, forClassName: "BTMUserStore")
        unarchiver.setClass(RecordReader.self, forClassName: "ItemRecord")
        defer { unarchiver.finishDecoding() }
        guard let store = unarchiver.decodeObject(of: StoreReader.self, forKey: "userStore"),
              unarchiver.error == nil, store.decodedCleanly else { throw ReadError.unreadable }
        return store.records.map(\.record)
    }

    /// Stands in for the store's own class while decoding.
    @objc(VorssaintBackgroundItemsStoreReader)
    final class StoreReader: NSObject, NSSecureCoding {
        static var supportsSecureCoding: Bool { true }
        let records: [RecordReader]
        let decodedCleanly: Bool

        required init?(coder: NSCoder) {
            let allowed: [AnyClass] = [NSArray.self, NSDictionary.self, NSString.self, NSUUID.self, RecordReader.self]
            let value = coder.decodeObject(of: allowed, forKey: "records")
            if let list = value as? [RecordReader] {
                records = list
                decodedCleanly = true
            } else if let map = value as? [AnyHashable: RecordReader] {
                records = Array(map.values)
                decodedCleanly = true
            } else {
                records = []
                decodedCleanly = false
            }
            super.init()
        }

        func encode(with coder: NSCoder) {}
    }

    /// Stands in for one item record while decoding.
    @objc(VorssaintBackgroundItemsRecordReader)
    final class RecordReader: NSObject, NSSecureCoding {
        static var supportsSecureCoding: Bool { true }
        let record: Record

        required init?(coder: NSCoder) {
            func text(_ key: String) -> String? { coder.decodeObject(of: NSString.self, forKey: key) as String? }
            record = Record(type: coder.decodeInteger(forKey: "type"),
                            disposition: coder.decodeInteger(forKey: "disposition"),
                            identifier: text("identifier"), name: text("name"), developer: text("developerName"),
                            bundleID: text("bundleIdentifier"),
                            url: coder.decodeObject(of: NSURL.self, forKey: "url") as URL?,
                            container: text("container"))
            super.init()
        }

        func encode(with coder: NSCoder) {}
    }
}
