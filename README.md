# Deltoid

A fitness app that teaches the body, plans training and food, and connects athletes with trainers. *Know your body. Beat last time.*

Three portals in one Flutter app: **athlete**, **trainer** and **admin**. Guests can read the whole Learn library without an account.

Open it: **https://deltoid-app.vercel.app**

## Run it

```bash
cd app && flutter pub get && flutter run -d chrome
```

Create an account to use the real thing: it is saved in the Deltoid project on Supabase, and works on every device you log in on. With no connection you can keep logging, and it is saved later. Details are in [the database guide](supabase/README.md).

To look around first, pick a sample account on the login page: Aarav (athlete), Meera (trainer, 13 clients) or Admin. Those people are made up and stay on your device.

For the iPhone simulator, build and then open the app from Xcode or your editor:

```bash
cd app && flutter build ios --simulator --debug
```

If that stops with "Failed to launch AssetCatalogSimulatorAgent", Apple's icon tool is crashing, not the app. It happened with Xcode 16.2 on macOS 27. Update Xcode, or build without the icon for testing:

```bash
cd app && FLUTTER_XCODE_EXCLUDED_SOURCE_FILE_NAMES="*.xcassets" flutter build ios --simulator --debug
```

## Publish the website

It lives in the Vercel project `deltoid-app` (free plan, for non-commercial use only). Log in once with `npx vercel login`. Then, after the checks below pass:

```bash
npx vercel build --prod && npx vercel deploy --prebuilt --prod
```

The web alarm rings only while its page is open and showing. The page keeps the screen on and says so plainly when a browser refuses, or when it needs one tap before it may make sound.

The privacy policy (`/privacy`) and account-deletion page (`/delete-account`) are plain pages in `app/web`, linked from sign-up and every profile. Publishing stops until both hold a real contact email in place of `CONTACT_EMAIL`. Keep them true: when the app saves, shows or deletes something new, change them too.

`vercel.json` holds the settings. To publish on every push instead, give Vercel access to this repository on GitHub and connect it in the project's Git settings.

## Make the Android app

Needs Java 17 or later and Google's Android tools in `~/Library/Android/sdk`: platform tools, Android 36, build tools 36.0.0, NDK 28.2.13676358 and CMake 3.22.1. They take about 3.5 GB, and a build needs about 3 GB more.

```bash
cd app && flutter build apk --release --target-platform android-arm,android-arm64
```

The app file is `app/build/app/outputs/flutter-apk/app-release.apk`. Send it to an Android 7 phone or newer and open it there. It is signed with this computer's test key, so it is for trying out only. The Play Store needs its own signing key, and a phone must remove the test app before it takes the store one.

Different on Android for now: reps are counted by tapping, not by the camera, and the alarm rings only while its page is open.

If Gradle cannot download itself, one of GitHub's addresses may be unreachable from your network. Try again later or on another network.

## What is where

| Folder | What it holds |
|---|---|
| `app/lib/content` | Everything the library teaches: muscles, exercises, guides, lessons, foods, sports |
| `app/lib/logic` | The sums: plans, next weight, race times, calories, rep counting |
| `app/lib/learn`, `athlete`, `trainer`, `admin` | The screens |
| `app/lib/pose` | The camera: MediaPipe on the web, Apple Vision on iPhone |
| `app/lib/store` | What people record. `server.dart` talks to Supabase, `live.dart` keeps both sides the same, `rows.dart` maps one to the other |
| `app/lib/ui/theme.dart` | The five colours and the type. No other file names a colour |
| `supabase` | Database tables, access rules and their tests. See [its guide](supabase/README.md) |
| `brand` | The logo files |

## Check it

```bash
cd supabase/test && npm install && npm test
```

```bash
cd app && sh tool/check.sh
```

The second one signs up several people at once and has them train, chat, book and report each other. It uses a stand-in for Supabase on your own computer that runs the real tables and rules, so no real account is touched.

## Before real people use it

- Turn email confirmation back on in Supabase, connect an email service, and add "forgot password". [How](supabase/README.md#before-launch)
- Take the sample Admin off the login page.
- Have a doctor, a dietitian and a qualified coach review the health content. Food values are approximate.
- Add payments, and push notifications for the alarm when the app is closed.
- Have a lawyer read the privacy policy, and write terms of use. The app stores health details.

## Credits

Body drawing adapted from react-native-body-highlighter (MIT). Type: Archivo (OFL). Pose model on the web: MediaPipe (Apache-2.0). Licences are listed in the app.
