//
//  AIEmotionsApp.swift
//  AIEmotions
//

import SwiftUI
import SwiftData
import TipKit

@main
struct AIEmotionsApp: App {
    init() {
        try? Tips.configure([
            .displayFrequency(.immediate)
        ])

        #if DEBUG
        // Keep tips visible while refining their presentation, even if the
        // TipKit datastore remembers a previous close or timeout.
        Tips.showAllTipsForTesting()
        #endif
    }

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([User.self, Post.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.writingService, APIConfiguration.writingService)
        }
        .modelContainer(sharedModelContainer)
    }
}
