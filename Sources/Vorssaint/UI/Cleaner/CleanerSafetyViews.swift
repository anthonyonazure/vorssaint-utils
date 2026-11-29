// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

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
