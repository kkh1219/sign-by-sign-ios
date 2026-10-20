# Native iPhone app (Phases 1–2)

Open `SignBySign.xcodeproj` and select the shared `SignBySign` scheme. This SwiftUI project is separate from the existing Capacitor prototype. Its development bundle ID is `com.signbysign.native.dev`.

`SignBySignCore` is a local Swift package. Phase 2 adds language-independent card, category, progress, session, summary, screen, and overlay models plus repository, clock, and ID ports. The app creates its dependencies in `AppCompositionRoot`; the onboarding status adapter is temporary until persisted settings arrive in Phase 3.

## Verify

From the repository root, point commands at Xcode (especially when `xcode-select -p` reports Command Line Tools):

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcrun swift test --package-path native/SignBySignCore
xcodebuild -project native/SignBySign.xcodeproj -target SignBySignUITests -sdk iphonesimulator CODE_SIGNING_ALLOWED=NO build
```

An iOS simulator runtime is required to run the shared scheme's UI test. Install one from Xcode Settings → Platforms or with `xcodebuild -downloadPlatform iOS`, then select an iPhone simulator in Xcode. The verified local simulator is **Sign by Sign iPhone 16** on iOS 18.3.1.

```sh
xcodebuild -project native/SignBySign.xcodeproj -scheme SignBySign \
  -destination 'platform=iOS Simulator,name=Sign by Sign iPhone 16' \
  -derivedDataPath "$PWD/native/.derivedData" ARCHS=arm64 ONLY_ACTIVE_ARCH=YES \
  CODE_SIGNING_ALLOWED=NO test
```

The scheme runs the launch UI test. The Swift package runs the domain tests separately.
