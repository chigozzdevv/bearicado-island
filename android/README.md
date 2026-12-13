# Bearicado Island for Android

The Kotlin app hosts the Godot game, connects to wallets through Mobile Wallet Adapter and brings island alerts to the home screen.

## Build the APK

Use JDK 17, Android SDK 36 with Build Tools 36.0.0, and Godot 4.6.1 with its export templates. Set `ANDROID_HOME` to the SDK directory. If Godot isn't on your path, set `GODOT_BIN` to the executable.

From the repository root, build the app and verify it with Python 3.11 or later.

```sh
cd android
./gradlew :app:assembleDebug
python3 ../tools/android/verify.py
```

If you already have Gradle 9.5.1 installed, you can use `gradle :app:assembleDebug` in place of the wrapper. The [verifier](../tools/android/verify.py) checks the signature, alignment, version and game assets.

Install on a connected ARM64 device running Android 8 or later.

```sh
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

Debug and release builds have different signatures. Uninstalling the app erases device-only saves.

## Try it on a phone

- **Settings → Graphics** offers Performance, Balanced and High. Android starts on Performance, which lowers the 3D resolution during slowdowns and restores it when play smooths out.
- **Play** opens the mission scroll on a new route. Tap **Proceed** to start preparing. Use the left stick to move, drag on the right to look and tap a glowing item or handle to pick it up. The hand button works too. Tap the minimap to face the next bend in the route.
- The number inside **Reload** counts refills, including a partial one. When the last round is gone, **Switch** glows.
- **Settings → Link wallet** opens a compatible wallet to sign a message. To claim a cleared territory, use the same account with [Devnet test SOL](https://faucet.solana.com/).
- **Settings → Island alerts** enables notifications. To see SOL and river conditions without opening the game, add **Bearicado Island** from the Android widget picker.

## Release configuration

The app uses the [hosted service](https://bearicado.termbook.xyz/health) by default. A signed release uses the keystore configured in [Gradle](app/build.gradle.kts). Publish [Digital Asset Links](../server/src/island/assetlinks.json) with the matching package and certificate on the wallet identity domain.

For push notifications, pass the Firebase Android client configuration through `-PislandFirebase`. The sender credential stays on the [server](../server/README.md). Without Firebase, Android can still check for changes periodically.

## Template

The December Android integration adapts Solana Mobile’s [Kotlin Compose Minimal template](https://github.com/solana-mobile/templates) to host the existing Godot game in a native activity. The [template record](package.json) lists the CLI version and source hashes.

[Back to Bearicado Island](../README.md)
