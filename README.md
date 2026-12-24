# Deltoid

A fitness app that teaches the body, plans training and food, and connects athletes with trainers. *Know your body. Beat last time.*

Three portals in one Flutter app: **athlete**, **trainer** and **admin**. Guests can read the whole Learn library without an account.

## Run it

```bash
cd app && flutter pub get && flutter run -d chrome
```

On the login page, pick a sample account: Aarav (athlete), Meera (trainer, 13 clients) or Admin. The people are made up.

For the iPhone simulator, build and then open the app from Xcode or your editor:

```bash
cd app && flutter build ios --simulator --debug
```

If that stops with "Failed to launch AssetCatalogSimulatorAgent", Apple's icon tool is crashing, not the app. It happened with Xcode 16.2 on macOS 27. Update Xcode, or build without the icon for testing:

```bash
cd app && FLUTTER_XCODE_EXCLUDED_SOURCE_FILE_NAMES="*.xcassets" flutter build ios --simulator --debug
```

## What is where

| Folder | What it holds |
|---|---|
| `app/lib/content` | Everything the library teaches: muscles, exercises, guides, lessons, foods, sports |
| `app/lib/logic` | The sums: plans, next weight, race times, calories, rep counting |
| `app/lib/learn`, `athlete`, `trainer`, `admin` | The screens |
| `app/lib/pose` | The camera: MediaPipe on the web, Apple Vision on iPhone |
| `app/lib/store` | What people record. Kept on the device for now |
| `app/lib/ui/theme.dart` | The five colours and the type. No other file names a colour |
| `supabase` | Database tables, access rules and their tests. See [its guide](supabase/README.md). Not applied anywhere yet |
| `brand` | The logo files |

## Check it

```bash
cd app && sh tool/check.sh
```

```bash
cd supabase/test && npm install && npm test
```

## Before real people use it

- Connect the database. Until then accounts and chat stay on one device.
- Have a doctor, a dietitian and a qualified coach review the health content. Food values are approximate.
- Add payments, and push notifications for the alarm when the app is closed.
- Write a privacy policy and terms. The app handles health details.

## Credits

Body drawing adapted from react-native-body-highlighter (MIT). Type: Archivo (OFL). Pose model on the web: MediaPipe (Apache-2.0). Licences are listed in the app.
