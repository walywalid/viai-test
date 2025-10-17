import SwiftUI

@main
struct IJAIApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootTabsView()
                .environmentObject(model)
        }
    }
}
