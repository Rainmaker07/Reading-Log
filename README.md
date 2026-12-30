# Reading Log

An iPhone app for reading goals. A creature, a book picture or a painted scene fills up as you read, and each book adds its own colour. Books can be print or audiobooks: it logs listening, it does not play audio. Needs iOS 26.

It keeps ratings, reviews and quotes, imports Goodreads and StoryGraph exports, looks back on a month or year, and saves everything to one backup file.

- `App` screens, `Shared` data, logic and artwork, `Widgets` widgets and the Live Activity
- The Xcode project is generated: `brew install xcodegen && xcodegen generate`
- Launch with `-demo` for sample data that is never saved

## TestFlight

Every push runs the tests on a GitHub Mac runner. If they pass, the build is signed and uploaded for internal testers once these repository secrets exist:

| Secret | Value |
| --- | --- |
| `ASC_KEY_P8` | Contents of the App Store Connect API key file |
| `ASC_KEY_ID` | The key's ID |
| `ASC_ISSUER_ID` | The issuer ID above the key list |
| `APPLE_TEAM_ID` | Your 10-character team ID |

`GOOGLE_BOOKS_KEY` is optional: a Google Books API key, for book search. Its results are shown first, filled in from Open Library.

The bundle ID is `com.rainmaker07.readinglog`. The app must exist in App Store Connect before the first upload.

## Reading together

Uses Apple's iCloud (CloudKit), and needs setting up once:

1. In the Apple developer site, under Identifiers, open `com.rainmaker07.readinglog`, tick **iCloud** with **CloudKit support**, and give it the container `iCloud.com.rainmaker07.readinglog`.
2. In the [CloudKit Console](https://icloud.developer.apple.com/dashboard), open that container. Under **Schema > Record Types**, add `Profile` with the fields `room` (String) and `sealed` (Bytes).
3. Under **Schema > Indexes**, add a **Queryable** index on `room` for `Profile`.
4. Choose **Deploy Schema Changes** to send it to Production.

Without step 1 the app is uploaded to TestFlight without reading together, and the run says so.
Each person's details are locked with the group's invite code before they leave the phone.
