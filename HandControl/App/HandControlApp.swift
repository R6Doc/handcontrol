import SwiftUI

@main
struct HandControlApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup("HandControl") {
            DashboardView()
                .environment(appState)
                .frame(minWidth: 900, minHeight: 600)
        }

        Settings {
            SettingsView()
                .environment(appState)
        }
    }
}
