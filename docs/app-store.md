# App Store submission

## Listing draft
- **Name (30 max):** LayLow (confirm availability in App Store Connect)
- **Subtitle (30 max):** See how long your phone rests
- **Category:** Productivity
- **Price:** Free
- **Keywords (100 max):** idle,focus,timer,screen time,digital wellbeing,unplug,phone free,stillness,study,break
- **Promotional text:** Put your phone down and see how long it stays there.

**Description**

LayLow shows how long your phone has sat untouched.

- A live clock for the current idle session
- A running total for today
- A weekly chart of your daily idle time
- A day-by-day list of idle stretches, kept for 30 days
- A Lock Screen Live Activity that keeps the clock in view

LayLow uses your iPhone's motion sensor to tell when the phone was left alone. There are no accounts, ads or tracking, and your data stays on your device.

Good to know: history recovered from motion recording can lag a few minutes, and covers up to 12 hours between visits. The Lock Screen clock keeps counting until you open LayLow or dismiss it.

## App Review notes (paste into App Store Connect)
LayLow needs a physical iPhone and the Motion & Fitness permission. No login is required.
To test: open the app, allow Motion access, set the phone flat and still for at least 30 seconds, then pick it up. The stretch appears in the Activity tab. To see the Live Activity, leave the phone still for 10 seconds or more, then lock it.
CMSensorRecorder is used to recover idle periods while the app is closed. The app declares no background modes and makes no network requests.

## App Privacy answers
Data collection: **Data Not Collected**. Tracking: **No**.

## Export compliance
`ITSAppUsesNonExemptEncryption` is false in Info.plist.

## Checklist
- [x] Paid Apple Developer Program membership is active
- [x] Bundle ID: `com.nakeer.laylow` (widgets: `com.nakeer.laylow.widgets`)
- [ ] Create the app record in App Store Connect
- [ ] Publish `privacy-policy.md` at a public URL, with date and contact filled in
- [ ] Provide a public support URL
- [ ] Screenshots: 6.9-inch iPhone (1320 × 2868 or 1290 × 2796), from a Release build so debug controls are hidden
- [ ] Age rating questionnaire
- [ ] Test the Release build on a device, including with Motion access denied
- [ ] Xcode: select "Any iOS Device", Product > Archive, then Distribute App > App Store Connect
- [ ] TestFlight pass, then submit for review
- [ ] For later uploads, raise `CURRENT_PROJECT_VERSION` and run `xcodegen generate`
