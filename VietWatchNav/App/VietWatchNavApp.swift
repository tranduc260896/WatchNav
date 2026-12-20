import SwiftUI

@main
struct VietWatchNavApp: App {
    @StateObject private var viewModel = NavigationViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .preferredColorScheme(.dark)
        }
    }
}
