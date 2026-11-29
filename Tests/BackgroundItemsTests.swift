// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The startup tab's read-only login items come from macOS's background items
/// store. These checks build synthetic stores (never a real one) with the same
/// archive shape, and pin which rows show, who they belong to, and that an
/// unexpected store is refused instead of guessed at.
enum BackgroundItemsTests {
    @objc(VorssaintTestBTMRecord)
    final class FakeRecord: NSObject, NSSecureCoding {
        static var supportsSecureCoding: Bool { true }
        let fields: [String: Any]
        init(_ fields: [String: Any]) { self.fields = fields }
        required init?(coder: NSCoder) { nil }
        func encode(with coder: NSCoder) {
            for (key, value) in fields {
                if let number = value as? Int { coder.encode(number, forKey: key) } else { coder.encode(value, forKey: key) }
            }
        }
    }

    @objc(VorssaintTestBTMStore)
    final class FakeStore: NSObject, NSSecureCoding {
        static var supportsSecureCoding: Bool { true }
        let records: Any
        init(_ records: Any) { self.records = records }
        required init?(coder: NSCoder) { nil }
        func encode(with coder: NSCoder) { coder.encode(records, forKey: "records") }
    }

    static func archive(_ records: Any) -> Data {
        let archiver = NSKeyedArchiver(requiringSecureCoding: false)
        archiver.setClassName("ItemRecord", for: FakeRecord.self)
        archiver.setClassName("BTMUserStore", for: FakeStore.self)
        archiver.encode(FakeStore(records), forKey: "userStore")
        archiver.finishEncoding()
        return archiver.encodedData
    }

    static func run(_ suite: TestSuite) {
        let docker = FakeRecord(["type": 0x2, "disposition": 0xb, "identifier": "2.org.example.docker",
                                 "name": "Docker", "developerName": "Example Inc",
                                 "url": NSURL(fileURLWithPath: "/Applications/Docker.app")])
        let idle = FakeRecord(["type": 0x2, "disposition": 0xa, "identifier": "2.org.example.idle",
                               "name": "Idle", "url": NSURL(fileURLWithPath: "/Applications/Idle.app")])
        let helper = FakeRecord(["type": 0x4, "disposition": 0x3, "identifier": "4.org.example.docker.helper",
                                 "name": "DockerHelper", "container": "2.org.example.docker",
                                 "url": NSURL(string: "/Contents/Library/LoginItems/DockerHelper.app")!])
        let agentOff = FakeRecord(["type": 0x8, "disposition": 0x1, "identifier": "8.org.example.idle.agent",
                                   "name": "IdleAgent", "container": "2.org.example.idle"])
        let legacy = FakeRecord(["type": 0x10008, "disposition": 0xb, "identifier": "8.org.example.legacy",
                                 "name": "Legacy", "url": NSURL(fileURLWithPath: "/Library/LaunchAgents/org.example.legacy.plist")])
        let quickLook = FakeRecord(["type": 0x800, "disposition": 0xb, "identifier": "2048.org.example.ql", "name": "QL"])

        let user = try? BackgroundItemsSupport.records(fromArchive: archive([docker, idle, helper, agentOff, legacy, quickLook]))
        suite.expect(user?.count == 6, "a store with the expected shape is read, every record kept")
        let entries = BackgroundItemsSupport.entries(from: user ?? [])
        suite.expect(entries.map(\.name) == ["Docker", "DockerHelper", "IdleAgent"],
                     "apps set to open at login, login helpers and agents show; idle apps, legacy plists and plug-ins do not")
        let row = entries.first { $0.name == "DockerHelper" }
        suite.expect(row?.kind == .loginItem && row?.ownerName == "Docker" && row?.isOn == true
                     && row?.itemURL?.path == "/Applications/Docker.app/Contents/Library/LoginItems/DockerHelper.app"
                     && entries.first { $0.name == "IdleAgent" }?.isOn == false,
                     "a helper names the app it belongs to and where it sits; enabled but not allowed reads as off")

        // The system-wide store: services, and the apps that own them.
        let owner = FakeRecord(["type": 0x2, "disposition": 0xb, "identifier": "2.org.example.fan",
                                "name": "FanApp", "url": NSURL(fileURLWithPath: "/Applications/FanApp.app")])
        let service = FakeRecord(["type": 0x10, "disposition": 0x3, "identifier": "16.org.example.fan.helper",
                                  "name": "FanHelper", "container": "2.org.example.fan"])
        var system = (try? BackgroundItemsSupport.records(fromArchive: archive([owner, service]))) ?? []
        for index in system.indices { system[index].fromSystemStore = true }
        let both = BackgroundItemsSupport.entries(from: (user ?? []) + system)
        suite.expect(both.contains { $0.kind == .daemon && $0.ownerName == "FanApp" && $0.isOn }
                     && !both.contains { $0.kind == .app && $0.name == "FanApp" },
                     "a system-wide service shows with its app, and that app is not mistaken for one that opens at login")

        let login = BackgroundItemsSupport.appsStartingAtLogin(both)
        suite.expect(login.bundleIDs == ["org.example.docker"] && login.paths == ["/Applications/Docker.app"],
                     "only apps that really start with the session count as starting at login")

        // Anything unexpected is refused, never guessed at.
        let odd = archive(NSArray(array: [docker, NSDate()]))
        suite.expect((try? BackgroundItemsSupport.records(fromArchive: odd)) == nil
                     && (try? BackgroundItemsSupport.records(fromArchive: Data("not a store".utf8))) == nil,
                     "a store holding unexpected objects, or not a store at all, fails the read")

        let folder = URL(fileURLWithPath: "/x", isDirectory: true)
        let uuid = "8C581A2E-48DD-46D7-85EA-D0CBC2D84293"
        let names = ["BackgroundItems-v16-\(uuid).btm", "BackgroundItems-v18-\(uuid).btm", "BackgroundItems-v18.btm",
                     "BackgroundItems-v19-\(BackgroundItemsSupport.systemStoreUUID).btm"]
        suite.expect(BackgroundItemsSupport.storeURL(for: uuid, in: names, folder: folder)?.lastPathComponent
                     == "BackgroundItems-v18-\(uuid).btm"
                     && BackgroundItemsSupport.storeURL(for: "00000000-0000-0000-0000-000000000000", in: names) == nil,
                     "the newest store for the account is read, and a missing one is reported as missing")
        suite.expect(BackgroundItemsSupport.bundleID(fromIdentifier: "2.com.example.app") == "com.example.app"
                     && BackgroundItemsSupport.bundleID(fromIdentifier: "Example Developer") == "Example Developer",
                     "a record id loses only its numeric type prefix")
    }
}
