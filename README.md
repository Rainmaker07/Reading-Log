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

`GOOGLE_BOOKS_KEY` is optional: a Google Books API key, used when Open Library doesn't have a book.

The bundle ID is `com.rainmaker07.readinglog`. The app must exist in App Store Connect before the first upload.
