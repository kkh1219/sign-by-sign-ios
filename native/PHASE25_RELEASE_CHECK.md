# Phase 25 release check record

Date: 2026-10-21. Target: SwiftUI iPhone app, `SignBySign` scheme. This is a reproducible check record, not release approval.

## Automated checks

Run from the repository root with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`:

```sh
xcrun swift test --package-path native/SignBySignCore
xcrun swift run --package-path native/SignBySignCore ValidateContent native/SignBySign/Localizable.xcstrings
npm run test:server
npm run test:release-audit
xcodebuild -project native/SignBySign.xcodeproj -scheme SignBySign \
  -destination 'platform=iOS Simulator,name=Sign by Sign iPhone 16' \
  -derivedDataPath /private/tmp/signbysign-phase25-ui \
  CODE_SIGNING_ALLOWED=NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES test
xcodebuild -project native/SignBySign.xcodeproj -scheme SignBySign \
  -configuration Release -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /private/tmp/signbysign-phase25-release \
  CODE_SIGNING_ALLOWED=NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES build
```

The first four checks passed locally: 91 XCTest and 49 Swift Testing cases, 241 translated en/ja UI strings, 21 cards/photos and 20 Typecast MP3, 26 server contract cases, and 6 release audit cases. The iPhone 16 simulator suite passed **27/27 UI cases**; unsigned Release builds for both simulator and iPhone passed, including `AppIcon`. After the `Info.plist` correction, a focused simulator launch test passed **1/1**. A separate unsigned build with a **test-only** HTTPS URL confirmed that `SIGN_ANALYSIS_BASE_URL` is present in the compiled `Info.plist` and the static audit reads it. That URL is not an operational service or live-smoke result. Without a real endpoint, the static release audit **fails closed** with `analysis_endpoint_invalid`.

The learning snapshot and preferences use schema version 1. There is no earlier native snapshot schema to migrate. Corrupt or unsupported files preserve their original bytes and surface a recovery error; tests cover both. Startup photo cleanup preserves referenced personal photos and removes orphan photos; its relaunch test passes.

## Operational smoke and device gates

After a trusted production HTTPS gateway is deployed and its private backend credentials are configured, set the Xcode build setting `SIGN_ANALYSIS_BASE_URL` to its `/v1/sign-analyses` URL. Rebuild the app, then audit the built `.app` and run the gateway smoke:

```sh
xcodebuild -project native/SignBySign.xcodeproj -scheme SignBySign \
  -configuration Release -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /private/tmp/signbysign-phase25-release \
  CODE_SIGNING_ALLOWED=NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES \
  SIGN_ANALYSIS_BASE_URL='https://YOUR-HOST/v1/sign-analyses' build
SIGN_ANALYSIS_BASE_URL='https://YOUR-HOST/v1/sign-analyses' \
  SIGN_ANALYSIS_APP_PATH='/private/tmp/signbysign-phase25-release/Build/Products/Release-iphonesimulator/SignBySign.app' \
  npm run release:audit
SIGN_ANALYSIS_SMOKE_URL='https://YOUR-HOST/v1/sign-analyses' \
  SIGN_ANALYSIS_GATEWAY_TOKEN='FROM_SECRET_STORE' \
  SIGN_ANALYSIS_SMOKE_IMAGE='/absolute/path/to/sign.jpg' npm run release:smoke
```

The smoke verifies unauthenticated 401, authenticated invalid-photo 415, and an authenticated photo response with the matching request ID and en/ja meanings. Then install the **signed** build on a paired iPhone, verify all five tabs and ten-to-full-card practice, move through cards by gesture and controls, take/select a photo, consent to online analysis, correct and save a personal card, reopen it after relaunch, and exercise offline OCR and error recovery. Repeat the essential learning/capture path in English and Japanese, including VoiceOver, large text, night mode, and reduced motion. Record results and any failure before release approval.

## Open release gates

1. No operational HTTPS gateway URL exists yet. Production authentication, live AI result, TLS, and error-response smoke cannot be certified. The app deliberately shows analysis unavailable when no URL is configured.
2. The connected iPhone is paired and Developer Mode is enabled. This Mac has no valid Apple Development code-signing identity or selected team. Signed installation and real-device continuous learning/capture checks remain open.
3. Independent native-speaker signoff of all English/Japanese learning explanations remains open from Phase 23.

Do not approve an App Store candidate until these gates pass. Secret values and photographed content should not be copied into this record.
