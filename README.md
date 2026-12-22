# LNDL: the Laser Ninja Dragon Leagues app

The league site, [lndlstats.com](https://lndlstats.com), as a phone app for the App Store and Google Play, made with
Flutter. The app shows the site in **app mode** inside the phone's own web view, so every change to the site shows up in
the app at once, with no app update. Around it, the app adds what a website can't do on its own.

The site's code is in [kilps31/laser-ninja-dragon-league](https://github.com/kilps31/laser-ninja-dragon-league). The plan
for the app is the Modern League project's `flutter-app-plan-2026-12-21` document.

## What the app does

- **Opens the site in app mode:** `https://lndlstats.com/?app=android` (or `?app=ios`). In app mode the site leaves out
  the Proxy shop, with its vendor links, proxy prices and Print proxies, and Sign in with Google.
- **Marks every request as the app's:** `LNDLApp/android` (or `LNDLApp/ios`) goes at the end of the web view's user
  agent. The site's page and its server both read it, so the Proxy shop stays out of the app on every page the app opens,
  even one opened from a link.
- **Saving files:** when the page saves a file (a decklist, a picture, an export), the app takes it and opens the
  phone's share sheet: save to Files, send it, print it. A web view inside an app doesn't download files by itself.
- **Links that leave the site** (Scryfall, stores, Discord…) open in a browser sheet over the app; one tap comes back.
  Email, phone and authenticator links (two-step sign-in) open in their own apps.
- **Camera and microphone** for the card scanner, Help train and the Virtual Tables. On Android the app asks the phone
  first; on iPhones the phone asks the person itself.
- **Choosing files** for upload buttons (Android; iPhones show their own chooser).
- **Back:** Android's Back button walks the site's own history, and leaves the app from the first page. On iPhones, a
  swipe from the left edge goes back.
- **No connection:** the site's own offline page (same look and words), kept in the app. Try again, or coming back
  online, opens the page again.
- **Sign in with Google** is stopped with a note: Google refuses its sign-in page inside apps' web views. People sign in
  with their username and password; an account made with Google adds a password on the website first
  (Account → Set a password).

## The code

- `lib/main.dart`: the app: the web view, its settings, files, permissions, Back.
- `lib/links.dart`: where each link opens, and which failed loads mean "no connection".
- `lib/bridge.dart`: what the page and the app say to each other, and the small script the app runs in every page.
- `assets/offline.html`, `assets/icon-192.png`: the offline page.
- `test/`: tests for the link rules, the messages and the offline page.

## How the page and the app talk

The page sends JSON text through the `LNDLApp` channel: `{type: 'save', name, mime, data}` (data is base64),
`{type: 'open', url}` and `{type: 'retry'}`. The app's script sends those for the page: it catches links with a
download name and links or windows that leave the site. The app speaks to the page through `window.lndlAppSays(text)`,
which the site shows as its usual message line.

## Building and checking

- **Build** (GitHub Actions, every push): checks the code (`flutter analyze`), runs the tests, builds the Android app
  (kept 14 days as a download under the run's Artifacts) and the iPhone app (without signing for now). Free for a
  public repo.
- **Bootstrap (one time)**: made the Android and iPhone folders with `flutter create` and added the plugins at their
  newest versions. Don't run it again.
- **On a computer with Flutter:** `flutter test`, `flutter run`. To point a test build at a test copy of the site:
  `flutter run --dart-define=SITE=http://10.0.2.2:3994` (10.0.2.2 is the computer, from the Android emulator).

## App IDs

`com.lndlstats.app` for both stores, unless Google Play already has `org.colebox.magic` from the Dec 6 Android work. In
that case Android keeps that package, so the app is an update of it.

## Secrets

Signing keys, Apple certificates and Firebase's files are **never** in this repo. They go in GitHub › Settings › Secrets
and variables › Actions, set by the owner. Their names will be listed here as they're added.

## Still to do

- **The owner's steps:** Apple Developer Program, Google Play Console, a Firebase project.
- **On the phone:** icons and the start screen (mockup first), phone notifications (Firebase), and links that open the
  app (an Apple file on the site; Android's already exists).
- **The stores:** listings, the reviewer account, and the store rules in the plan (report and block, community rules).
