# Native iPhone app (Phase 1)

Open `SignBySign.xcodeproj` and select the shared `SignBySign` scheme. This SwiftUI project is separate from the existing Capacitor prototype. Its development bundle ID is `com.signbysign.native.dev`.

`SignBySignCore` is a local Swift package. The app creates its dependencies in `AppCompositionRoot`; the onboarding status adapter is deliberately temporary until persisted settings arrive in Phase 3.

## Verify

From the repository root, with Xcode selected as the developer directory:

```sh
swift test --package-path native/SignBySignCore
xcodebuild -project native/SignBySign.xcodeproj -target SignBySign -sdk iphonesimulator CODE_SIGNING_ALLOWED=NO build
xcodebuild -project native/SignBySign.xcodeproj -target SignBySignUITests -sdk iphonesimulator CODE_SIGNING_ALLOWED=NO build
```

Run the shared scheme's UI test on an installed iPhone simulator. A simulator runtime is required to execute it; compiling the UI test target alone does not execute its assertions.
