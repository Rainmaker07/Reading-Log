# Reading Log

An iPhone app for reading goals. A creature, a book picture or a painted scene fills up as you read, and each book adds its own colour. Books can be print or audiobooks: it logs listening, it does not play audio. Needs iOS 26.

It keeps ratings, reviews and quotes, imports Goodreads and StoryGraph exports, looks back on a month or year, and saves everything to one backup file. A first-launch tour explains it all, and a "What's new" card follows big updates.

- `App` screens, `Shared` data, logic and artwork, `Widgets` widgets and the Live Activity
- The Xcode project is generated: `brew install xcodegen && xcodegen generate`
- Launch with `-demo` for sample data that is never saved

## TestFlight

Before each upload the build revokes the development certificates that earlier builds left behind
(`ci/revoke_certificates.py`), as Apple only allows a few.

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

Shares through Firebase, so iPhone and Android can be in one group. It needs setting up once:

1. A Firebase project with **Anonymous** sign-in switched on and a **Firestore** database with the rules in `server/firestore.rules`.
2. For notifications, a Cloudflare Worker running `server/push-worker.js`, with an APNs key and a Firebase service account. Connect the Worker to this repository to have `wrangler.toml` deploy it. Notifications name the sender.
3. These repository secrets: `FIREBASE_PROJECT_ID`, `FIREBASE_API_KEY`, `PUSH_URL`, and for Android `FIREBASE_SENDER_ID` and `FIREBASE_ANDROID_APP_ID`.

Without the first two secrets the app is built with reading together switched off, and the run says so.
Each person's details are locked with the group's invite code before they leave the phone. Your own log stays on your phone and in its backup.

Two people get an even Cheer and Nudge row; a bigger group gets buttons that ask who. Ten animals, from a meerkat to a narwhal, are earned only by reading with someone; the rules are in `Milestones`. News carries a small copy of the cover, and covers are marked with headphones or a book. A cheer makes the friend's animal jump, and a nudge throws a book at it.

