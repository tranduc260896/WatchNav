import SwiftUI

@main
struct VietWatchNavApp: App {
    private let isRunningUnitTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    var body: some Scene {
        WindowGroup {
            if isRunningUnitTests {
                Color.black
            } else {
                MainRootView()
            }
        }
    }
}

private struct MainRootView: View {
    @StateObject private var viewModel = NavigationViewModel()

    var body: some View {
        VietWatchNavHomeView(viewModel: viewModel)
            .preferredColorScheme(.dark)
    }
}
