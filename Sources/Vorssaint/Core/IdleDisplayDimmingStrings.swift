// SPDX-License-Identifier: GPL-3.0-or-later

struct IdleDisplayDimmingStrings {
    let title: String
    let caption: String
    let delay: String
    let waiting: String
}

extension FeatureStrings {
    static func idleDisplayDimming(_ language: AppLanguage) -> IdleDisplayDimmingStrings {
        // Follow the string-table approach; untranslated languages use English.
        IdleDisplayDimmingStrings(
            title: "Dim displays when idle",
            caption: "Dim all displays without putting them to sleep. Real keyboard, pointer, or scroll input restores the picture. Pauses during camera use and recognized full screen video.",
            delay: "Minutes before dimming",
            waiting: "Waiting for physical input. If this persists, check Accessibility or Input Monitoring permission in System Settings.")
    }
}
