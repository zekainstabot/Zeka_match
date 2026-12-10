# Zeka Match

A modular, portrait-first Android match-three puzzle game built with **Godot 4.7.2 stable**.

## Project structure

- `scenes/Main.tscn` — main game scene.
- `scripts/ui/Main.gd` — screen composition and HUD.
- `scripts/ui/BoardView.gd` — touch-friendly board and tile interaction.
- `scripts/core/GameState.gd` — independent game rules, swaps, matches, gravity, score, and moves.
- `export_presets.cfg` — Android APK and Google Play AAB presets.
- `.github/workflows/android-build.yml` — builds a debug APK automatically on pushes to the default branch.

## Build with Godot

1. Install Godot 4.7.2 stable and its matching export templates.
2. Install OpenJDK 17 and Android SDK components.
3. Import this folder (the one containing `project.godot`) in Godot.
4. Open Project > Export and confirm the Android presets.
5. Export the **Android APK** preset for device testing.
6. For Google Play, configure a private release keystore and export the **Google Play AAB** preset.

The project targets Android API 36 and has a minimum Android API level of 23. The game is offline-first and the initial export presets do not request Internet, location, contacts, camera, microphone, or storage permissions.

## Automatic APK builds

GitHub Actions runs the Android build workflow after pushes to `main`. Open the repository's Actions tab, select the latest **Android builds** run, and download the `ZekaMatch-debug-apk` artifact when the run succeeds.

The debug APK is for installation/testing only. It is not a production store release.

## Store release

Google Play requires new apps to target Android 16 (API 36) or higher from 31 August 2026 and uses the signed Android App Bundle (AAB) publishing format. See [STORE_RELEASE_CHECKLIST.md](STORE_RELEASE_CHECKLIST.md) before preparing a public release.

A release keystore must remain private and must never be committed to this repository. The package ID `com.zekainstabot.zekamatch` is provisional and must be checked for global availability before the first publication.

## Current prototype limitations

This is an early playable prototype, not a finished commercial game. It still needs Godot/device testing, original production art and sound, level progression, save data, accessibility review, store listing assets, a public privacy policy, and a final release-signing setup.
