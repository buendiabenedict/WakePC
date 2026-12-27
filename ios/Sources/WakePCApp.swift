import SwiftUI

@main
struct WakePCApp: App {
    @StateObject private var settings = SettingsStore()

    var body: some Scene {
        WindowGroup {
            ContentView(settings: settings)
        }
    }
}
