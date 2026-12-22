# LNDL app: notes for Claude Code

The Laser Ninja Dragon Leagues phone app (Flutter): the site, lndlstats.com, in app mode inside the phone's web view,
plus what only an app can do. README.md says what it does in plain words. The site is kilps31/laser-ninja-dragon-league
(its CLAUDE.md has the site's own notes). The plan is the Modern League project's `flutter-app-plan-2026-12-21`.

## Rules from the owner (the same as the site's)

- **No layout or color changes without approval.** Anything people see that the site doesn't already show gets a mockup
  first and the owner's yes: the start screen, the offline page (now the site's own), notification choices, any native
  screen.
- **Never type API keys, passwords or secrets** into files, commits or forms. Signing keys, Apple certificates and
  Firebase files are GitHub Actions secrets, set by the owner.
- Write user-facing text in plain, friendly words, in American spelling; no jargon in the UI.
- Every change: update README.md, check it (the Build job must pass), then commit. End commit messages with the
  attribution lines the session gives you.
- **Pushing:** the owner allowed pushing to this repo without asking (Dec 21). It never touches the live site. Changes
  to the site repo still follow its batch rule: commit locally, push only when the owner says so.

## How the app and the site fit together

- App mode: the first page is `/?app=android|ios`. Every request carries `LNDLApp/<platform>` at the end of the user
  agent (set in `_start()`). The site reads both. Its page keeps `IN_APP`, and its server treats an app request as never
  allowed to order proxies and refuses the Proxy shop's routes. **The Proxy shop must never show in the app** (owner,
  Dec 21; Google Play doesn't allow apps that sell or promote counterfeit goods).
- Bridge: the `LNDLApp` channel (`lib/bridge.dart`): save / open / retry. `bridgeScript` runs after each page load. It
  catches `a[download]` clicks (the site's `saveFile()` makes one) and links or windows that leave the site.
  `window.lndlAppSays(text)` is the site's hook for the app's notes.
- Links (`lib/links.dart`): the site's hosts (and the old ones that forward) stay in the app. Mana Pool's sign-in stays
  in the app while "Link your Mana Pool account" runs. Google's sign-in is stopped (Google refuses it in web views).
  Everything else opens in a browser sheet.

## Building and testing

- The cloud workspace can't download Flutter (storage.googleapis.com and pub.dev are blocked there). Checks run in
  GitHub Actions (`.github/workflows/build.yml`): analyze, tests, Android debug build, iPhone build without signing. Read
  the runs with `gh run list` / `gh run view --log-failed`.
- `flutter analyze` fails on infos too, so keep the code lint-clean (flutter_lints + prefer_single_quotes).
- Plugins were added at their newest versions by the one-time Bootstrap job; `pubspec.lock` is in the repo.

## Notes

- Dec 21, 2026: repo made (owner), shell written: web view in app mode with the user agent mark, bridge (files to the
  share sheet, outside links), camera/microphone, Android file chooser, Back, offline page, Google sign-in note. Not
  yet: icons, start screen, notifications, links that open the app, signing.
- Dec 21, 2026: platform settings: name LNDL under the icon; IDs com.lndlstats.app (Android applicationId, the namespace stays
  com.lndlstats.lndl; iPhone bundle id); Android permissions (internet, camera, microphone) and link queries (https, Custom Tabs);
  iPhone texts for camera, microphone and photos, ITSAppUsesNonExemptEncryption false; start backgrounds #0F1115 (the site's own
  background color, values/colors.xml lndl_page and the launch storyboard). The icons are still Flutter's: the site's icon next.
- Dec 21, 2026: Build green (analyze, tests, Android debug APK, iPhone build without signing). Learned on the way: Flutter 3.50
  marks package:flutter/material.dart as leaving the core (deprecated, and `flutter analyze` fails on it), so the app is a plain
  `WidgetsApp` with no Material; flutter_test has its own `Retry` (the bridge's class is `TryAgain`); permission_handler_android
  needs compileSdk 37 (`maxOf(flutter.compileSdkVersion, 37)` in android/app/build.gradle.kts). Bot pushes (the Bootstrap job's)
  don't start the Build job: push something yourself to check them.
- Dec 21, 2026 (owner: "Start" on the icon and the links): the site's icon on the app (`tool/make_icons.py`: iPhone set and Android
  legacy squares from icon.svg drawn by Chromium at 1024 (identical to the site's own PNGs), Android 8+ adaptive icon = the site's
  icon-maskable-512.png in the middle 72 of a 108 dp layer, the background run continued to the edges; no alpha anywhere). Links
  that open the app: Android intent filter (autoVerify, https://lndlstats.com, path "/" only: every link the site makes is /?… or
  /#…), iPhone Runner.entitlements (applinks + webcredentials for lndlstats.com, CODE_SIGN_ENTITLEMENTS in the Runner target's three
  builds), FlutterDeepLinkingEnabled / flutter_deeplinking_enabled on. Flutter hands a link over as a route: `LinkCatcher`
  (lib/links.dart) is added as an observer BEFORE runApp so it answers every pushRouteInformation (WidgetsApp would otherwise
  pushNamed it and fail), `openedLink()` turns it into the site's page in app mode (on `siteAddress`), the page loads it; the cold
  start link is Android's first route (`startLink(defaultRouteName)`), iPhones push it after the first frame. WidgetsApp has no
  `home`: `onGenerateInitialRoutes` always gives the one screen (a non-"/" first route made `defaultGenerateInitialRoutes` report
  an error), `onGenerateRoute` only "/". The site side: /.well-known/apple-app-site-association from APPLE_TEAM_ID (+ IOS_BUNDLE_ID),
  assetlinks' default package now com.lndlstats.app (site commit, waits for a push like the rest).
- Dec 21, 2026 (owner on Google Play step 4, the upload key): `.github/workflows/release.yml` (workflow_dispatch only; input `practice`
  = a throwaway PKCS12 key made with keytool, nothing kept): secrets `ANDROID_UPLOAD_KEYSTORE` (base64 of the .jks) + `ANDROID_UPLOAD_PASSWORD`
  → $RUNNER_TEMP/upload.jks, alias read from the file (keytool -list), env LNDL_UPLOAD_STORE / LNDL_UPLOAD_PASSWORD / LNDL_UPLOAD_ALIAS
  → android/app/build.gradle.kts signingConfigs "upload" (release uses it when LNDL_UPLOAD_STORE is set, else the debug key, so local
  release builds still work). `flutter build appbundle --release --build-number=<minutes since 2026-01-01 UTC>` (always increasing);
  the job checks the bundle's signer against the key (keytool -printcert -jarfile) and writes the key's SHA-256 in the run summary;
  artifact `lndl-android-release` (30 days). The owner's steps to make the key are in README › Secrets. No Play upload by API yet
  (the first upload is by hand in Play Console anyway; later a service account key would let a job upload).
- Dec 21, 2026 (owner picked B of three mockups): Google Play's feature graphic, `store/feature-graphic-1024x500.png` (24-bit, no
  transparency): the dragon's laser cuts a giant LNDL. `store/feature-graphic.html` is its source (open at 1024 x 500; fonts from
  jsDelivr). Play's store listing also holds the texts and the icon (draft); phone screenshots are still to come.
- Dec 21, 2026 (owner: "Okay to add all 6"): `store/phone/` = Play's six phone screenshots, taken by Playwright (360 x 640 at 3x, the
  app's user agent mark) from a local copy of the site with a made-up league of six; no card art, "Back to top" hidden, mana
  symbols from the npm package mana-font (the cloud can't reach Scryfall).
- Dec 22, 2026 (owner): 1.0.0 (511530) promoted from Internal testing to Closed testing - Alpha (United States, email list "Alpha", feedback
  support@lndlstats.com) and the first 14 changes sent to Google for review at 12:23 AM. The owner set `ANDROID_CERT_SHA256` in Render (Play's app
  signing key); /.well-known/assetlinks.json answers with it. Next: 12+ testers on the Alpha list for 14 days, then the production application.
