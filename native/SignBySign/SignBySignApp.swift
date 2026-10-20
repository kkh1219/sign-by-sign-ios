import SwiftUI
import SignBySignCore

@main
struct SignBySignApp: App {
    private let composition = AppCompositionRoot.live

    var body: some Scene {
        WindowGroup {
            LaunchView(loadInitialDestination: composition.loadInitialDestination)
        }
    }
}

private struct LaunchView: View {
    let loadInitialDestination: LoadInitialDestination

    @State private var destination: LaunchDestination?
    @State private var failedToLoad = false
    @State private var loadAttempt = 0

    var body: some View {
        VStack(spacing: 16) {
            Text("Sign by Sign")
                .font(.largeTitle.bold())
                .accessibilityIdentifier("brand.title")

            if failedToLoad {
                Text("Unable to open learning progress.")
                    .accessibilityIdentifier("launch.error")
                Button("Try again") {
                    loadAttempt += 1
                }
                .accessibilityIdentifier("launch.retry")
            } else if let destination {
                Text(destination == .onboarding ? "Read the city, one sign at a time." : "Continue learning")
                    .accessibilityIdentifier("launch.destination")
            } else {
                ProgressView()
                    .accessibilityIdentifier("launch.loading")
            }
        }
        .padding()
        .task(id: loadAttempt) {
            destination = nil
            failedToLoad = false
            do {
                destination = try await loadInitialDestination.execute()
            } catch {
                failedToLoad = true
            }
        }
    }
}
