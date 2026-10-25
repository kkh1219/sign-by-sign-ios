# Native iPhone app

Open `SignBySign.xcodeproj` and select the shared `SignBySign` scheme. This SwiftUI project is separate from the existing Capacitor prototype. Its development bundle ID is `com.signbysign.native.dev`.

`SignBySignCore` is a local Swift package. Phase 2 adds language-independent card, category, progress, session, summary, screen, and overlay models plus repository, clock, and ID ports. Phase 3 adds a separate `SignBySignPersistence` adapter target: a versioned learning snapshot under Application Support and settings in UserDefaults. `AppCompositionRoot` injects these adapters and the clock/ID services at launch.

The learning file is `Application Support/SignBySign/learning.json` inside the app container. Its `schemaVersion` is currently 1. A corrupt or unsupported file is preserved and reported at startup; it is never silently replaced by an empty snapshot.

`SignBySignContent` bundles 145 curated sign cards and photos, Korean speech resources, and independent en/ja learning text. `nosmoking` uses Korean TTS. `Localizable.xcstrings` contains en/ja UI text.

## Verify

From the repository root, point commands at Xcode (especially when `xcode-select -p` reports Command Line Tools):

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcrun swift test --package-path native/SignBySignCore
xcrun swift run --package-path native/SignBySignCore ValidateContent native/SignBySign/Localizable.xcstrings
xcodebuild -project native/SignBySign.xcodeproj -target SignBySignUITests -sdk iphonesimulator CODE_SIGNING_ALLOWED=NO build
```

An iOS simulator runtime is required to run the shared scheme's UI test. Install one from Xcode Settings → Platforms or with `xcodebuild -downloadPlatform iOS`, then select an iPhone simulator in Xcode. The verified local simulator is **Sign by Sign iPhone 16** on iOS 18.3.1.

```sh
xcodebuild -project native/SignBySign.xcodeproj -scheme SignBySign \
  -destination 'platform=iOS Simulator,name=Sign by Sign iPhone 16' \
  -derivedDataPath "$PWD/native/.derivedData" ARCHS=arm64 ONLY_ACTIVE_ARCH=YES \
  CODE_SIGNING_ALLOWED=NO test
```

The scheme runs the full UI regression suite. The Swift package runs the domain and adapter tests separately.

## Private Mac AI demo

The photo classifier can be tested without cloud accounts or charges using Ollama on this Mac. Install `qwen3-vl:4b-instruct`, run `ollama serve`, then run `node server/local-demo.mjs`. The backend and demo gateway use separate temporary tokens; the state file in the system temporary directory has mode 0600. For the simulator, run `node scripts/build-local-simulator-demo.mjs`, install its printed `.app` with `xcrun simctl install booted`, and launch `com.signbysign.native.dev`. `node scripts/test-local-simulator-demo.mjs` runs a real photo picker → consent → AI result UI check. The first Photos image on the verified simulator is a convenience-store sign.

For a private iPhone test while the phone and Mac share a local network, set `SIGN_ANALYSIS_DEMO_HOST` to the Mac's private IPv4 address and `SIGN_ANALYSIS_ALLOWED_CLIENT` to the phone's private IPv4 address before starting `node server/local-demo.mjs`. The server binds only that Mac address and rejects all clients except the selected phone; the temporary token is also required. Run `node scripts/build-local-device-demo.mjs` and install its signed app with `xcrun devicectl device install app`. This route sends the photo directly from the iPhone to this Mac over the local network, using HTTP for temporary testing. On first use, iOS may ask for local network access after the initial request has already failed; allow it and tap **Try analysis again**. The gateway serves `/demo-sample.jpg` to the allowed device so Safari can save a known test photo. Keep the Mac, phone, and demo server on the same network while testing. Stop the demo server when done and use a trusted HTTPS gateway for deployment. The public Cloudflare tunnel route is not part of this private demo.

## Phase 25 release checks

Run `npm run test:release-audit` and `npm run test:server` for the release audit and gateway contracts. After building with a real public HTTPS `/v1/sign-analyses` endpoint, set `SIGN_ANALYSIS_BASE_URL` and `SIGN_ANALYSIS_APP_PATH` (the built `.app` directory), then run `npm run release:audit`. The audit compares the configured URL to the actual app `Info.plist` and checks the bundled icon. The selected icon is the 1024×1024 opaque export of `assets/app-icon-favorites/07-swipe-soft-blush.png`, included in the Xcode asset catalog as `native/SignBySign/Assets.xcassets/AppIcon.appiconset/AppIcon.png`. The home header uses the same export in `native/SignBySign/Assets.xcassets/BrandMark.imageset/BrandMark.png`.

After deploying the gateway with private credentials, use `SIGN_ANALYSIS_SMOKE_URL`, `SIGN_ANALYSIS_GATEWAY_TOKEN`, and `SIGN_ANALYSIS_SMOKE_IMAGE` (a local JPEG fixture) with `npm run release:smoke`. The smoke checks unauthenticated rejection, malformed-photo rejection, and a real image analysis response. These variables belong in the shell or a secret store, not the repository. See [the Phase 25 check record](PHASE25_RELEASE_CHECK.md) for commands and outstanding gates.

## Photo analysis gateway (Phase 19)

Set the Xcode build setting `SIGN_ANALYSIS_BASE_URL` to a trusted HTTPS gateway URL ending in `/v1/sign-analyses`. The app sends a normalized JPEG only after the user explicitly agrees on the photo preview screen. Its request includes a UUID and English/Japanese language tags. It carries no OpenAI key or server gateway secret. The gateway must authenticate iPhone requests and forward them with its own private credential to the Phase 17 backend. Without a configured URL, the preview reports that analysis is unavailable; the photo remains on device.

## Offline Korean text fallback (Phase 20)

The injected `KoreanTextRecognizer` port uses Apple's Vision adapter on device. Vision's supported-language list is checked at runtime before Korean recognition. After online analysis fails or finds no sign, the app attempts OCR and offers up to five Korean text candidates. A user can also start OCR before consenting to online analysis. OCR never supplies a meaning or category: selecting a candidate opens a text draft with those fields blank. With online consent, the selected Korean text can be sent as a focus hint for a fresh image-grounded analysis. Retry analysis, choose a new photo, and direct entry remain available. On-device translation is omitted because the iOS 16 deployment target cannot guarantee it; no literal translation is shown as a verified sign meaning.

## Personal sign editing and saving (Phase 21)

S10 lets users correct Korean text, their current-language meaning, category, place, and optional note. AI alternatives are selectable, but choosing a different Korean phrase clears the old meaning and category. The save use case checks Hangul and 80/120/80/240 character limits before moving a staged photo into the final directory. It then writes the personal card to the versioned learning snapshot. A failed metadata write moves the photo back to its draft path, so the user can retry. Navigation to My signs occurs only after both writes succeed. The current-language meaning is `userConfirmed`; a matching analysis's other-language result is `aiDraft`, otherwise `missing`. Personal cards are included in All signs and My signs practice after relaunch.
