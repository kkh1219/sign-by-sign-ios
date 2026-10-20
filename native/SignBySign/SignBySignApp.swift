import SwiftUI
import SignBySignCore
import SignBySignPersistence
import SignBySignDesignSystem

@main
struct SignBySignApp: App {
    private let composition = AppCompositionRoot.live

    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.arguments.contains("-design-system-preview") {
                DesignSystemPreview()
            } else {
                LaunchView(loadInitialDestination: composition.loadInitialDestination,
                           loadAppearance: composition.loadAppearance)
            }
        }
    }
}

private struct LaunchView: View {
    let loadInitialDestination: LoadInitialDestination
    let loadAppearance: LoadAppearance

    @State private var destination: LaunchDestination?
    @State private var failureKey: String?
    @State private var loadAttempt = 0
    @State private var appearance: Appearance = .light

    private var theme: SignTheme { SignTheme(appearance: appearance) }

    var body: some View {
        VStack(spacing: 16) {
            Text("brand.title")
                .font(SignType.title)
                .accessibilityIdentifier("brand.title")

            if let failureKey {
                Text(LocalizedStringKey(failureKey))
                    .accessibilityIdentifier("launch.error")
                SignSecondaryButton("common.retry", theme: theme) {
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(theme.ink.color)
        .background(SignScreenBackground(theme: theme))
        .preferredColorScheme(appearance == .dark ? .dark : .light)
        .task(id: loadAttempt) {
            destination = nil
            failureKey = nil
            do {
                let loadedDestination = try await loadInitialDestination.execute()
                let loadedAppearance = try await loadAppearance.execute()
                appearance = loadedAppearance
                destination = loadedDestination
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
