#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Vorssaint

"""Prove the Cleaner and uninstaller safety tests fail without their fixes.

Each entry puts back the old behaviour of one fix in a temporary copy of the
repository and must make its test fail with the expected message. Uses the
runner from mutation_checks.py; the working checkout stays untouched.
"""
from pathlib import Path
import subprocess
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parent))
from mutation_checks import ROOT, run  # noqa: E402

CLEANER = "Sources/Vorssaint/Services/Cleaner/"
UNINSTALL = "Sources/Vorssaint/Services/Uninstall/"

MUTATIONS = [
    # 1. Files in use
    ("open files are not looked up", CLEANER + "FileUseSupport.swift",
     "        for pid in allProcesses() where pid > 0 && pid != excluded {",
     "        for pid in allProcesses() where pid < 0 && pid != excluded {",
     "a file another program holds open is reported with that program's name"),
    ("a large file open in an app still goes to the Trash", CLEANER + "CleanerSafetySupport.swift",
     "            if let app = holder(item) { return .skipped(.inUse(app)) }\n", "",
     "a large file open in an app is refused with the app's name and never reaches the Trash"),
    ("a duplicate open in an app still goes to the Trash", CLEANER + "DuplicateFileSupport.swift",
     "            if let app = holder(copy) { return .skipped(.inUse(app)) }\n", "",
     "a duplicate open in an app is refused with the app's name and never reaches the Trash"),
    ("a copy open in an app is auto-selected", CLEANER + "CleanerSafetySupport.swift",
     "    var blocksAutoSelect: Bool { inUseBy != nil || inCloud }",
     "    var blocksAutoSelect: Bool { inCloud }",
     "a copy open in an app is never ticked by a smart selection"),
    # 2. Folders a scan cannot read
    ("unreadable folders are passed over in silence", CLEANER + "CleanerSafetySupport.swift",
     "                    self?.unreadableFolders += 1\n", "",
     "a folder the scan cannot open is counted"),
    # 3. Bare repositories and Lightroom catalogs
    ("bare repositories and Lightroom folders are entered", CLEANER + "LargeFileSupport.swift",
     "            || CleanerSafetySupport.isProtectedStore(folder, exists: exists)\n", "",
     "a bare Git repository is never entered"),
    ("the last check lets catalog files through", CLEANER + "LargeFileSupport.swift",
     "            && !CleanerSafetySupport.isInsideCatalog(real, home: realHome)\n", "",
     "the last check before the Trash refuses files in bare repositories and Lightroom catalogs"),
    # 4. iCloud
    ("an iCloud copy is auto-selected", CLEANER + "CleanerSafetySupport.swift",
     "    var blocksAutoSelect: Bool { inUseBy != nil || inCloud }",
     "    var blocksAutoSelect: Bool { inUseBy != nil }",
     "with a Downloads copy and an iCloud copy, only the Downloads copy is ever ticked"),
    ("a synced Desktop or Documents is not recognised", CLEANER + "CleanerSafetySupport.swift",
     "        if syncedFolders.contains(where: { path.hasPrefix($0.standardizedFileURL.path + \"/\") }) { return true }\n", "",
     "a copy is an iCloud copy when its folder or the file itself is synced"),
    # 5. Last used
    ("an app with no recorded use sorts as the oldest", UNINSTALL + "AppFootprintSupport.swift",
     "            case .unknown?: return (2, .distantFuture)",
     "            case .unknown?: return (0, .distantPast)",
     "an app with no recorded use is sorted after every dated app, never as the oldest"),
    ("an app in use is judged by its date", UNINSTALL + "AppFootprintSupport.swift",
     "        if let activity = app.activity { return .active(activity) }\n", "",
     "apps running now or opening at login sort as in use"),
    # 6. Footprint
    ("the size sort uses the bundle alone", UNINSTALL + "AppFootprintSupport.swift",
     "            let (a, b) = (lhs.totalSize ?? -1, rhs.totalSize ?? -1)",
     "            let (a, b) = (lhs.size ?? -1, rhs.size ?? -1)",
     "the size sort uses the bundle plus its data, not the bundle alone"),
    ("the footprint counts folders the uninstaller leaves unticked", UNINSTALL + "AppFootprintSupport.swift",
     "                guard hit.confidence == .exact, hasOwner(hit.path, identity: matching) else { continue }",
     "                guard hit.confidence != .none, hasOwner(hit.path, identity: matching) else { continue }",
     "the app list's data size is exactly what the uninstaller ticks by default"),
    # 7. Shared space
    ("a clone is counted as freeing its whole size", CLEANER + "FreedSpaceSupport.swift",
     "        for (family, removedMembers) in families where removedMembers.count >= family.members {",
     "        for (family, removedMembers) in families where removedMembers.count >= 1 || family.members == 0 {",
     "removing a clone while its original stays frees nothing"),
    ("partly shared space is stated as exact", CLEANER + "FreedSpaceSupport.swift",
     "                bytes += file.size\n                exact = false\n",
     "                bytes += file.size\n",
     "a clone that shares only part of its blocks is shown as up to its size"),
    # 8. Startup items
    ("legacy and plug-in records show as login items", CLEANER + "BackgroundItemsSupport.swift",
     "        for record in records where record.type & typeLegacy == 0 {",
     "        for record in records {",
     "apps set to open at login, login helpers and agents show"),
    ("a service's owner app shows as opening at login", CLEANER + "BackgroundItemsSupport.swift",
     " || record.fromSystemStore) { continue }", ") { continue }",
     "a system-wide service shows with its app, and that app is not mistaken"),
]


def main():
    with tempfile.TemporaryDirectory(prefix="vorss-blind-spots-") as temporary:
        directory = Path(temporary)
        tracked = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode().split("\0")
        for name in sorted({path.split("/")[0] for path in tracked if path}):
            subprocess.run(["/bin/cp", "-cRp", str(ROOT / name), str(directory / name)], check=True)
        for name in ["objects/tests", "generated-tests", "metrics-tests"]:
            source = ROOT / "build" / name
            if source.exists():
                target = directory / "build" / name
                target.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run(["/bin/cp", "-cRp", str(source), str(target)], check=True)
        print("Checking the unmodified baseline…", flush=True)
        status, output = run(directory, ["--test-suite=app-management"])
        if status != 0 or "TESTS OK" not in output:
            raise RuntimeError("Baseline failed:\n" + output[-8000:])
        for name, relative, before, after, diagnostic in MUTATIONS:
            path = directory / relative
            original = path.read_text()
            if original.count(before) != 1:
                raise RuntimeError(f"Mutation fixture needs updating: {name}")
            print(f"Checking: {name}…", flush=True)
            try:
                path.write_text(original.replace(before, after))
                status, output = run(directory, ["--test-suite=app-management"])
                if status != 1 or "TESTS FAILED" not in output or diagnostic not in output:
                    raise RuntimeError(f"Not caught by its test: {name}\n{output[-8000:]}")
                print(f"DETECTED: {name}", flush=True)
            finally:
                path.write_text(original)
        print(f"BLIND SPOT CHECKS OK ({len(MUTATIONS)} regressions detected)", flush=True)


if __name__ == "__main__":
    main()
