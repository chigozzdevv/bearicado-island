# Bearicado Island Android

## Template and native integration

For the December release we generated a fresh [official Kotlin scaffold](https://github.com/solana-mobile/templates) using Solana Mobile CLI 0.7.0. The following command reproduces that step in an empty working directory with the current CLI.

```sh
npx --yes solana-mobile@latest create island -t kotlin-compose-minimal --skip-git --skip-install --pm npm
```

[package.json](package.json) records the source template and hashes before adaptation. The Gradle project uses the template structure with pinned versions, a native `GameActivity` hosting Godot in place of the Compose demonstration screen and a Kotlin Mobile Wallet Adapter bridge. The game existed before this step. The scaffold records the December work and cannot establish which command first created the older project.

## Build

Use Godot **4.6.1** and its export templates, Android SDK 36 with Build Tools 36.0.0, and JDK 17. Set `ANDROID_HOME` to the SDK directory. From this directory, build the app and check the signed APK with Python 3.11 or newer.

```sh
./gradlew :app:assembleDebug -PbearricadeGodot=/absolute/path/to/Godot
python3 ../tools/android/verify.py
```

The ARM64 debug APK is written to `app/build/outputs/apk/debug/app-debug.apk`. Gradle reads the game version from `../game/project.godot`. The verifier checks the launcher, version, signature, alignment and game assets against the export produced during the build.

Tap **Play** to enter the island without a wallet. On a fresh save, use the left stick to walk toward the timber marker. Drag on the right to look around and tap the wooden pause icon to open the menu.

## Signed release

The default HTTPS backend is [Bearicado Island](https://bearicado.termbook.xyz). It also hosts [Digital Asset Links](https://bearicado.termbook.xyz/.well-known/assetlinks.json) for the Android release certificate. Wallet verification uses that certificate. Debug builds have a different identity. Android can reject an update across signing keys. Removing an old build erases its local save.

Gradle looks in `~/.android/bearicado-island/` for the release keystore `app.p12` (alias `bearicado`), its password file `access` and the Firebase Android client configuration `client.json`. Keep the signing files private and backed up outside the project. You can supply the client configuration with `-PislandFirebase=/absolute/path/to/client.json`. The push sender key belongs only on the server. Without client configuration the app can still refresh the widget and check events periodically.

```sh
./gradlew :app:assembleRelease -PbearricadeGodot=/absolute/path/to/Godot
python3 ../tools/android/verify.py --apk app/build/outputs/apk/release/app-release.apk
```

To test a different service, pass `-PbearricadeBackend=https://your-deployed-server.example`. Debug builds support `-PbearricadeBackend=http://10.0.2.2:8080` on the emulator. Use `-PbearricadeIdentity=https://your-app.example` for a separate wallet identity. Match the server's `BEARICADO_ORIGIN`, the wallet icon and the published signing certificate to that identity.

## Device checks

1. Enable **Island alerts** in Settings and add the widget. Compare the displayed price with the [current observation](https://bearicado.termbook.xyz/island/current).
2. Tap an alert while its condition is still active. Verify the right objective opens, then exit and resume the existing campaign checkpoint.
3. Choose **Settings → Link wallet**. Clear East Bank and confirm that cancelling the transaction leaves **Continue** locked. Choose **Claim territory** with the same account in a Devnet-capable wallet funded with test SOL. Confirm the mint in **View deed** matches the one restored on Mac.
4. During preparation, use **Pause → Trading Post → DeFi rewards**. Verify a qualifying mainnet transaction from that wallet. Check that a different signer fails and the restored account can equip the associated ability.
5. On a Seeker, check delivery during a market transition with the app closed and confirm that a wallet holding a Genesis Token unlocks the special appearance.
