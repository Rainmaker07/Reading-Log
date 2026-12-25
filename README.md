# Reading Log

An iPhone app for reading goals. A creature, a book picture or a painted scene fills up as you read, and each book adds its own colour. Books can be print or audiobooks: it logs listening, it does not play audio. Needs iOS 26.

- `App` screens, `Shared` data, logic and artwork, `Widgets` widgets and the Live Activity
- The Xcode project is generated: `brew install xcodegen && xcodegen generate`
- Launch with `-demo` for sample data that is never saved

## Android

This branch also holds the Android app, in `android`. It is a separate app in Kotlin and Jetpack Compose with the same pictures, goals and rules, and it needs Android 8 or later. It has no widgets, timer notification or barcode scanner yet.

- `model` rules and statistics, `art` pictures, `data` storage and book search, `ui` screens
- Pushing here builds nothing. A build starts only when `android/BUILD` is added or changed, and leaves an APK on the workflow run
- `ANDROID_KEY` (a base64 keystore with the alias `readinglog`) and `ANDROID_KEY_PASSWORD` sign the app. Without them, each build has to be installed from scratch

## TestFlight

Every push runs the tests on a GitHub Mac runner. If they pass, the build is signed and uploaded for internal testers once these repository secrets exist:

| Secret | Value |
| --- | --- |
| `ASC_KEY_P8` | Contents of the App Store Connect API key file |
| `ASC_KEY_ID` | The key's ID |
| `ASC_ISSUER_ID` | The issuer ID above the key list |
| `APPLE_TEAM_ID` | Your 10-character team ID |

The bundle ID is `com.rainmaker07.readinglog`. The app must exist in App Store Connect before the first upload.
