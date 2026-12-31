# Notes for working on Reading Log

- When you add a feature people should know about, add it to `News.all` in `App/Views/TourView.swift`
  (and the Android list in `ui/Tour.kt` on the `android` branch) with the next version number, so it is
  shown once after the update. If it changes what the app can do, add it to the tour's pages too.
- Android lives on the `android` branch and is only built (by changing `android/BUILD`) when asked for.
