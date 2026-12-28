// SPDX-License-Identifier: GPL-3.0-or-later

struct IdleDisplayDimmingStrings {
    let title: String
    let caption: String
    let delay: String
    let waiting: String
}

extension FeatureStrings {
    static func idleDisplayDimming(_ language: AppLanguage) -> IdleDisplayDimmingStrings {
        language == .nl ? .nl : .enUS
    }
}

extension IdleDisplayDimmingStrings {
    static let enUS = IdleDisplayDimmingStrings(
            title: "Dim displays when idle",
            caption: "Dim all displays without putting them to sleep. Real keyboard, pointer, or scroll input restores the picture. Pauses during camera use and recognized full screen video.",
            delay: "Minutes before dimming",
            waiting: "Waiting for physical input. If this persists, check Accessibility or Input Monitoring permission in System Settings.")

    static let nl = IdleDisplayDimmingStrings(
        title: "Beeldschermen dimmen bij inactiviteit",
        caption: "Dimt alle beeldschermen zonder ze in de sluimerstand te zetten. Invoer via het toetsenbord, de aanwijzer of scrollen herstelt het beeld. Pauzeert bij cameragebruik en herkende video op volledig scherm.",
        delay: "Minuten voordat de beeldschermen dimmen",
        waiting: "Wacht op fysieke invoer. Controleer bij aanhoudende problemen de rechten voor Toegankelijkheid of Invoercontrole in Systeeminstellingen.")
}
