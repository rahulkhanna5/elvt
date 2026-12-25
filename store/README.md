# Putting Deltoid on the Play Store

In this order. Steps marked **you** need your own name, money or password.

1. **You: ask Google which account to open.** Google says apps with medical features need an *organization* account. Fitness apps are not named either way. Ask Play Console support before you pay: "Is a personal account fine for a fitness app that uses Health Connect?"
2. **You: open a developer account.** It costs 25 US dollars, once. Google checks your ID.
3. **You: settle the name.** The app's ID, `com.deltoid.deltoid`, can never change after the first upload.
4. Make the app in Play Console and fill in [the listing](listing.md) and [the forms](answers.md).
5. **You: upload the signed app** to **Test and release, Testing, Closed testing**. How to make it is below.
6. **You: find 12 testers** and keep them for 14 days in a row. New personal accounts must do this before going public.
7. Ask for production access, then publish.

## Make the signed app

```bash
cd app && flutter build appbundle --release
```

The file ready now is `app/build/keep/Deltoid.aab` (25 December 2026). A new build lands in `app/build/app/outputs/bundle/release/app-release.aab`. Before each new upload, raise the number after `+` in `app/pubspec.yaml`.

**The signing key** is in `~/Deltoid-keys` on this Mac, never in this project. Copy that folder to a USB stick or a password manager today. If you lose it, Google has to reset it and that takes days. If someone else gets it, tell Google at once.

`app/android/key.properties` tells the build where the key is. Git leaves it out. Without it, the build uses a test key that the Play Store refuses.
