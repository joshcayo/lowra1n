//
//  l0wra1nApp.swift
//  l0wra1n
//
//  Main app entry point - 2009 skeuomorphic style
//

import SwiftUI
import l0wra1nCore

@main
struct l0wra1nApp: App {
    @StateObject private var iconPackManager = IconPackManager.shared
    @StateObject private var springBoardFS = SpringBoardFS.shared
    @StateObject private var customIconManager = CustomIconManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(iconPackManager)
                .environmentObject(springBoardFS)
                .environmentObject(customIconManager)
                .onAppear {
                    // Prepare sandbox escape on launch
                    Task {
                        do {
                            try await springBoardFS.prepare()
                        } catch {
                            print("Sandbox escape failed: \(error)")
                        }
                    }
                    // Load icon pack manifest
                    await iconPackManager.refreshManifest()
                }
        }
    }
}