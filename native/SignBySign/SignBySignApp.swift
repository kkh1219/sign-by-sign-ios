import SwiftUI
import SignBySignCore
import SignBySignPersistence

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
    @State private var failureKey: String?
    @State private var loadAttempt = 0

    var body: some View {
        VStack(spacing: 16) {
            Text("brand.title")
                .font(.largeTitle.bold())
                .accessibilityIdentifier("brand.title")

            if let failureKey {
                Text(LocalizedStringKey(failureKey))
                    .accessibilityIdentifier("launch.error")
                Button("common.retry") {
                    loadAttempt += 1
                }
                .accessibilityIdentifier("launch.retry")
            } else if let destination {
                Text(LocalizedStringKey(destination == .onboarding ? "launch.tagline" : "launch.continue"))
                    .accessibilityIdentifier("launch.destination")
            } else {
                ProgressView()
                    .accessibilityIdentifier("launch.loading")
            }
        }
        .padding()
        .task(id: loadAttempt) {
            destination = nil
            failureKey = nil
            do {
                destination = try await loadInitialDestination.execute()
            } catch PersistenceError.corruptSnapshot {
                failureKey = "launch.error.corruptSnapshot"
            } catch PersistenceError.corruptPreferences {
                failureKey = "launch.error.corruptPreferences"
            } catch PersistenceError.unsupportedSchema {
                failureKey = "launch.error.unsupportedSchema"
            } catch {
                failureKey = "launch.error.generic"
            }
        }
    }
}
