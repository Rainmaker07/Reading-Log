# Roadmap

Ideas agreed for later. Nothing here is built yet.

## Reading together

- **Finished-book notifications:** a push notification when someone in your group finishes a book.
- **Reactions:** let others react to your reading updates, such as finishing a book or filling a day.

Notes for building them:

- Both build on the existing group, so iCloud has to be set up first.
- Notifications need the push capability on the App ID and a CloudKit subscription.
- What is shared is encrypted, so a notification that names the person or the book has to be
  unlocked on the phone by a notification extension.
- Each needs a switch under "Invite and privacy".
