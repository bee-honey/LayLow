# LayLow

An iOS app that shows how long your phone has sat untouched: a live clock for the current session, a total for today, and a day-by-day activity list.

**Status:** prototype. It builds, but the current always-on version hasn't been tested on a device yet.

## How it works

- **Recording:** on every launch and foreground, the app asks iOS to record the accelerometer for the next 12 hours (`CMSensorRecorder`, about 50 Hz). The system does the recording, so the app needn't be running and the power cost is very low.
- **Analysis:** when you open the app, it reads the last 12 hours and groups the samples into 10-second chunks. A chunk with almost no movement (below 0.03 g) counts as untouched. Runs of untouched chunks lasting 30 seconds or more become stretches, and one noisy chunk inside a stretch is tolerated.
- **Live clock (Now tab):** while the app is open, it reads the accelerometer at 10 Hz and counts time since the phone last moved. "Keep screen on" (default on) lets it keep counting.
- **Today:** the union of stored stretches and the live run, so nothing is counted twice.
- **Activity tab:** a weekly chart (tap a bar to pick a day) and the stretches for any day, saved on the device for 30 days. Data that lags at the end of the recorder history is assumed still until you opened the app.

## Requirements

- A real iPhone running iOS 17 or later. The simulator has no motion recorder.
- Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

## Build and run

```sh
xcodegen generate        # after adding or removing Swift files
open LayLow.xcodeproj
```

Choose your team under Signing & Capabilities, run on your iPhone and allow the Motion permission. Recording starts from the first launch, so use the phone normally, leave it alone for a few minutes, and reopen the app.

Command-line check (no signing):

```sh
xcodebuild -project LayLow.xcodeproj -scheme LayLow -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## Project layout

| File | Purpose |
|---|---|
| `project.yml` | XcodeGen spec and source of truth for the Xcode project |
| `LayLow/LayLowApp.swift` | App entry point |
| `LayLow/ContentView.swift` | UI |
| `LayLow/SessionStore.swift` | `LiveMotion` (live clock) and `StillnessStore` (recording, analysis, saved stretches) |
| `LayLow/StillnessAnalyzer.swift` | Bins samples and builds the stretches |

## Known limits

- The recorder keeps about 12 hours of history. Older data is lost unless the app saves it.
- Per-app screen time needs Apple's Family Controls entitlement, which requires approval.
- The magnetometer isn't used. Metal desks and cases disturb it, and the accelerometer is more reliable.

## Next tasks

1. **Validate on device.** Use the phone normally for a few hours, then compare the stretches with what you remember.
2. **Tune the detection.** Adjust the 0.03 g history threshold, the 0.02 g live threshold and the 30-second minimum. Check whether hand tremor counts as untouched, or vibrations break stretches.
3. **Measure battery.** Leave the phone unplugged for several hours and compare drain with and without LayLow.
4. **App Store.** Work through `docs/app-store.md`.
5. **Lock Screen clock.** Add a Live Activity or widget so a "time untouched" clock keeps ticking without the app open.
6. **Per-app time.** Apply for the Family Controls entitlement and try the Screen Time frameworks.
7. **Decide the first version.** A personal focus timer (suggested) or a game with friends and leaderboards.
8. **Housekeeping.** Check App Store and trademark availability for the name, and fix the Swift 6 concurrency warnings.
