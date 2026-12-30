# Cars 3D — iPhone / Android wrapper

A tiny shell that loads https://cars-khairy-3d.pages.dev full screen in landscape, so the web game
can be installed as an app. Progress (best lap) is kept locally by the web view.

- `Sources/`, `Cars3D.xcodeproj`, `Info.plist` — iOS app (WKWebView, no storyboards, iOS 15+, landscape only)
- `android/` — Android app (WebView, minSdk 24, landscape, immersive), built without Gradle by `android/build.sh`
- `codemagic.yaml` — unsigned iOS IPA build on Codemagic (macOS M2, free tier)
- `.github/workflows/` — GitHub Actions: APK build, project validation, and an unsigned IPA build

## Building

**iOS IPA (Codemagic, the path that works):** app id `6b346166b1750f90e88a5845`, workflow `ios-unsigned`.
Start a build from the UI or with `POST https://api.codemagic.io/apps/<app_id>/builds`
(`{"appId":"...","workflowId":"ios-unsigned","branch":"main"}`, header `x-auth-token`).
The API token is kept in `.secrets/codemagic_token` (gitignored, never commit it).

**Android APK:** the `build-apk` GitHub Actions workflow, or run `bash android/build.sh` on any Linux
machine with the Android SDK (`ANDROID_HOME`). Output: `android/Cars3D.apk` (debug-signed).

**iOS IPA (GitHub Actions):** `build-ipa.yml` does the same unsigned build on a macOS runner, but
GitHub's hosted macOS runners have been capacity-starved since November 2026 — jobs are often
cancelled with "not acquired by Runner of type hosted" before a machine is assigned. Codemagic is
the reliable route.

## Changing the app

- Name, icon, orientation: `Info.plist` and `Assets.xcassets` (iOS), `AndroidManifest.xml` and
  `android/res/mipmap-*` (Android).
- Game URL: `Sources/GameViewController.swift` and `android/src/com/khairy/cars3d/MainActivity.java`.

## Notes

- The IPA is unsigned on purpose: sign it with your own certificate when sideloading.
- Deployment target is iOS 15.0 because Xcode 27 refuses anything lower.
- `tools/validate_project.py` checks the hand-written Xcode project on Linux before a Mac build runs.
