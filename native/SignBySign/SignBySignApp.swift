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
    @State private var failureMessage: String?
    @State private var loadAttempt = 0

    var body: some View {
        VStack(spacing: 16) {
            Text("Sign by Sign")
                .font(.largeTitle.bold())
                .accessibilityIdentifier("brand.title")

            if let failureMessage {
                Text(failureMessage)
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
            failureMessage = nil
            do {
                destination = try await loadInitialDestination.execute()
            } catch PersistenceError.corruptSnapshot {
                failureMessage = "Saved learning data could not be read. The file has been preserved. Try again or restore a backup."
            } catch PersistenceError.corruptPreferences {
                failureMessage = "App settings could not be read. Try again."
            } catch PersistenceError.unsupportedSchema {
                failureMessage = "Saved data uses a newer format. Update the app to continue."
            } catch {
                failureMessage = "Unable to open learning progress. Try again."
            }
        }
    }
}
