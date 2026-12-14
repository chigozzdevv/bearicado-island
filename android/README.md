# Bearicado Island for Android

[Download the signed APK](https://github.com/chigozzdevv/bearicado-island/releases/download/v0.27.1/Bearicado-Island-0.27.1.apk) to play on an ARM64 device running Android 8 or later. The Kotlin app hosts the Godot game and connects to the [island service](https://bearicado.termbook.xyz/health).

## Requirements

| Tool | Version or setup |
| --- | --- |
| JDK | 17 |
| Android SDK | Platform 36, Build Tools 36.0.0 and Platform Tools |
| Godot | 4.6.1 on your `PATH` |
| Python | 3.11 or later for APK verification |

Set `ANDROID_HOME` to your SDK directory. Add its `platform-tools` directory to your `PATH` for `adb`. The Gradle wrapper selects the build version.

## Build and install

From the repository root, import the game and build a debug APK.

```sh
godot --headless --path game --editor --import
cd android
./gradlew :app:assembleDebug
python3 ../tools/android/verify.py
```

If Godot is outside your `PATH`, set `GODOT_BIN` to its executable and use `"$GODOT_BIN"` for the import command. Gradle reads the same variable.

Enable USB debugging on the phone, connect it and accept the device prompt. From `android/`, run the following.

```sh
adb devices
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

**Keep your saves.** Debug and release builds use different signatures. Use a separate device or ARM64 emulator for development if the signed game is already installed. Uninstalling erases device-only progress.

## First launch

| Goal | Control |
| --- | --- |
| Start the first mission | **Play → Proceed** |
| Move and look | Left stick to move, drag on the right to look |
| Follow a route | Tap the compass, then hold the stick forward |
| Interact | Tap a glowing object, its handle or the hand button |
| Adjust graphics | **Settings → Graphics**. Android defaults to Performance. |
| Connect a wallet | **Settings → Link wallet**. Use a Mobile Wallet Adapter wallet with Devnet support. |
| Receive alerts | **Settings → Island alerts** |
| Add the widget | Select **Bearicado Island** in the Android widget picker |

## Verify a build

From `android/`, run `./gradlew :app:testDebugUnitTest` for the wallet tests. The [APK verifier](../tools/android/verify.py) checks the package, signature, alignment, version and exported game assets.

For a signed release, configure the local signer in [Gradle](app/build.gradle.kts) and publish the matching [Digital Asset Links](../server/src/island/assetlinks.json) on the wallet identity domain.

```sh
./gradlew :app:assembleRelease
python3 ../tools/android/verify.py --apk app/build/outputs/apk/release/app-release.apk
```

Push alerts use Firebase Android client configuration via `-PislandFirebase`. The sender credential stays on the [server](../server/README.md). Without Firebase, Android checks for changes periodically.

## Template

The app adapts Solana Mobile’s [Kotlin Compose Minimal template](https://github.com/solana-mobile/templates) to launch Godot in a native activity. The [template record](package.json) lists the CLI version and source hashes.

[Gameplay and rewards](../README.md) · [Full credits](../art/credits.md)
