// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI
import UniformTypeIdentifiers

/// What the large files and duplicates tabs show about a scan's reach: a Full
/// Disk Access note when the app lacks it, and how many folders the last scan
/// could not open.
struct CleanerCoverageNote: View {
    /// Folders the last scan could not open; nil before any scan.
    var unreadableFolders: Int?
    var compact = false

    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared

    var body: some View {
        let strings = FeatureStrings.cleanerSafety(l10n.language)
        VStack(alignment: .leading, spacing: 8) {
            if !permissions.fullDiskAccess {
                FullDiskAccessNote(compact: compact, reason: strings.fullDiskAccessNote)
            }
            if let unreadableFolders, unreadableFolders > 0 {
                Label(String(format: strings.unreadableFoldersFormat, unreadableFolders),
                      systemImage: "folder.badge.questionmark")
                    .font(compact ? .system(size: 10.5) : .caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The extra lines a file's row carries: open in an app, kept in iCloud, or
/// sharing its space with another file. Nothing shows for a plain file.
struct FileCautionLabels: View {
    let caution: FileCaution
    let sharing: FreedSpace.Sharing
    /// A risky place already has its own red line; the iCloud line would repeat it.
    var hasPlacementRisk = false

    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let strings = FeatureStrings.cleanerSafety(l10n.language)
        if let app = caution.inUseBy {
            Label(String(format: strings.inUseFormat, app), systemImage: "lock.fill")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.orange)
                .lineLimit(1)
        }
        if caution.inCloud && !hasPlacementRisk {
            Label(strings.cloudCopy, systemImage: "icloud.fill")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.red)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        if CleanerSafetyText.sharesSpace(sharing) {
            Label(strings.sharedSpace, systemImage: "square.on.square.dashed")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

enum CleanerSafetyText {
    static func sharesSpace(_ sharing: FreedSpace.Sharing) -> Bool {
        switch sharing {
        case .clone, .hardLinked, .partlyShared: return true
        case .unshared, .unknown: return false
        }
    }

    /// A row with any caution gets a tinted background, like a risky place.
    static func needsTint(_ caution: FileCaution) -> Bool { caution.blocksAutoSelect }

    static func byteString(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    /// "1.2 GB", or "Up to 1.2 GB" when shared blocks make it uncertain.
    static func amount(_ estimate: FreedSpace.Estimate, strings: CleanerSafetyStrings) -> String {
        estimate.exact ? byteString(estimate.bytes)
            : String(format: strings.upToFormat, byteString(estimate.bytes))
    }

    /// The duplicates header: "Frees 1.2 GB" or "Frees up to 1.2 GB".
    static func frees(_ estimate: FreedSpace.Estimate, exactFormat: String, strings: CleanerSafetyStrings) -> String {
        String(format: estimate.exact ? exactFormat : strings.freesUpToFormat, byteString(estimate.bytes))
    }

    /// The done screen: "1.2 GB removed" or "Up to 1.2 GB removed".
    static func removed(_ estimate: FreedSpace.Estimate, exactFormat: String, strings: CleanerSafetyStrings) -> String {
        String(format: estimate.exact ? exactFormat : strings.removedUpToFormat, byteString(estimate.bytes))
    }

    /// Why a large file stayed. A file the Trash refused needs no line of
    /// its own: the heading above the list already says so.
    static func reason(_ reason: CleanerSafetySupport.SkipReason, strings: CleanerSafetyStrings,
                       changed: String) -> String? {
        switch reason {
        case .changed: return changed
        case .protected: return strings.skippedProtected
        case let .inUse(app): return String(format: strings.skippedInUseFormat, app)
        case .trashFailed: return nil
        }
    }
}

/// The startup tab's read-only sections: login items and background items as
/// System Settings lists them, and the system-wide launch daemons. Nothing
/// here can be switched; the state is shown as text and the Login Items
/// button in the header opens the pane where macOS lets it be changed.
struct StartupBackgroundSections: View {
    let entries: [BackgroundItemsSupport.Entry]
    let unreadable: Bool
    let daemons: [StartupItemsManager.Item]

    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared

    var body: some View {
        let strings = FeatureStrings.cleanerSafety(l10n.language)
        if unreadable || !entries.isEmpty {
            Section(strings.startupBackgroundSection) {
                if unreadable {
                    Label(strings.startupUnreadable, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    // macOS keeps the list in a folder only Full Disk Access opens.
                    if !permissions.fullDiskAccess {
                        FullDiskAccessNote(compact: true)
                    }
                }
                ForEach(entries) { entryRow($0, strings: strings) }
            }
        }
        if !daemons.isEmpty {
            Section(strings.startupDaemonSection) {
                ForEach(daemons) { daemonRow($0, strings: strings) }
            }
        }
    }

    private func entryRow(_ entry: BackgroundItemsSupport.Entry, strings: CleanerSafetyStrings) -> some View {
        let iconPath = (entry.kind == .app ? entry.itemURL : entry.ownerURL ?? entry.itemURL)?.path
        return HStack(spacing: 10) {
            Image(nsImage: iconPath.map { NSWorkspace.shared.icon(forFile: $0) }
                  ?? NSWorkspace.shared.icon(for: .applicationBundle))
                .resizable().frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.name).font(.system(size: 12.5)).lineLimit(1).truncationMode(.middle)
                Text(kindText(entry, strings: strings))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if let developer = entry.developer {
                    Text(developer).font(.system(size: 10.5)).foregroundStyle(.tertiary).lineLimit(1)
                }
            }
            Spacer()
            stateText(entry.isOn, strings: strings)
            if let url = entry.itemURL {
                revealButton(url)
            }
        }
        .padding(.vertical, 2)
        .help([entry.name, kindText(entry, strings: strings), entry.itemURL?.path ?? entry.id]
            .joined(separator: "\n"))
    }

    private func daemonRow(_ item: StartupItemsManager.Item, strings: CleanerSafetyStrings) -> some View {
        let path = StartupItemSupport.owningApp(ofProgram: item.program)?.path ?? item.program
        return HStack(spacing: 10) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                .resizable().frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.displayName).font(.system(size: 12.5)).lineLimit(1).truncationMode(.middle)
                Text(statusText(item.status))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(item.status == .leftover ? Color.orange : Color.secondary)
                    .lineLimit(1)
                Text(strings.startupDaemonSource)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1).truncationMode(.tail)
            }
            Spacer()
            stateText(item.isEnabled, strings: strings)
            revealButton(item.plistURL)
        }
        .padding(.vertical, 2)
        .help([item.displayName, item.label, item.program, strings.startupDaemonSource].joined(separator: "\n"))
    }

    private func kindText(_ entry: BackgroundItemsSupport.Entry, strings: CleanerSafetyStrings) -> String {
        let owner = entry.ownerName ?? entry.ownerBundleID ?? entry.name
        switch entry.kind {
        case .app: return strings.opensAtLogin
        case .loginItem: return String(format: strings.startupHelperFormat, owner)
        case .agent: return String(format: strings.startupAgentFormat, owner)
        case .daemon: return String(format: strings.startupDaemonFormat, owner)
        }
    }

    private func statusText(_ status: StartupItemSupport.Status) -> String {
        switch status {
        case .leftover: return l10n.s.startupLeftover
        case .atLogin: return l10n.s.startupAtLogin
        case .onDemand: return l10n.s.startupOnDemand
        }
    }

    private func stateText(_ isOn: Bool, strings: CleanerSafetyStrings) -> some View {
        Text(isOn ? strings.startupOn : strings.startupOff)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(isOn ? Color.green : Color.secondary)
    }

    private func revealButton(_ url: URL) -> some View {
        Button {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } label: {
            Image(systemName: "folder")
        }
        .buttonStyle(.plain)
        .help(l10n.s.cleanerRevealInFinder)
        .accessibilityLabel(l10n.s.cleanerRevealInFinder)
    }
}
