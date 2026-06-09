//
//  JunoCompanionApp.swift
//  JunoCompanion
//

import SwiftUI

@main
struct JunoCompanionApp: App {
    @State private var engine = SymptomEngine.shared
    @State private var recognizer = VoiceLogRecognizer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(engine)
                .environment(recognizer)
        }
    }
}
