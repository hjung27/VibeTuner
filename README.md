# VibeTuner

VibeTuner is a hands-free guitar and chromatic tuner for iPhone and iPad. Guitar mode finds the closest standard string. A firmer tap means flat, a softer tap means sharp, and taps get closer together as the pitch approaches the target. A confirmation vibration and short chime mark an in-tune note. Both can be switched off in Tuner Settings.

Microphone audio stays on the device. Tap Stop Listening to pause it. The [privacy policy](https://vibetunerapp.wordpress.com/privacy-policy/) is also available in the app.

## Build and test

Open `VibeTuner.xcodeproj` in Xcode 26 or later. Select the shared **VibeTuner** scheme and an iOS simulator. The app supports iOS and iPadOS 16 and later.

```sh
swift test -c release --package-path Packages/MicrophonePitchDetector
xcodebuild test -project VibeTuner.xcodeproj -scheme VibeTuner \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest' \
  -parallel-testing-enabled NO
```

## Release

- Use the existing [VibeTuner App Store record](https://apps.apple.com/ca/app/vibetuner/id6504888617) and its bundle ID `com.hj.vibetuner`. The candidate is version 1.1, build 16. Check that the build number is unused in App Store Connect.
- Select the owning Apple Developer team under Signing & Capabilities. Archive for a generic iOS device, validate the signed archive in Organizer, and upload it to TestFlight.
- On a physical iPhone, play all six guitar strings, verify vibration and chime with VoiceOver enabled, try microphone denial and recovery, and interrupt listening with a call or audio route change. Check layout on iPad and haptic fallback on equipment without haptics before releasing. Simulator tests cover the tuning math. The audio package tests cover synthesized input and recorded notes.
- Refresh screenshots and the store description to show Guitar and Chromatic, Stop Listening, and the feedback settings. App Privacy should reflect the shipped behavior. The existing privacy-policy URL works and describes no data collection.

App code based on [Zen Tuner](https://github.com/jpsim/ZenTuner) is credited in the bundled MIT license. The audio package's piano recordings are used by tests and are excluded from the app build.
