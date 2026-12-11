# Zeka Match

**Current version: 0.1.0**  
A modular, portrait-first Android match-three puzzle game built with **Godot 4.7.2 stable**.

## Version and releases

Zeka Match uses Semantic Versioning with Android version codes:

- **Major** (1.0.0): major redesigns or breaking changes.
- **Minor** (0.2.0): new player-facing features or substantial content.
- **Patch** (0.1.1): bug fixes, stability and small improvements.
- **Pre-release labels** (for example `0.2.0-beta.1`) identify testing builds.

Every published Android build must have a unique, increasing Android version code. The version name and code must be updated together in `VERSION`, `project.godot`, and both Android presets in `export_presets.cfg`. See [docs/VERSIONING.md](docs/VERSIONING.md) and [CHANGELOG.md](CHANGELOG.md).

## Project structure

- `scenes/Main.tscn` — main game scene.
- `scripts/ui/Main.gd` — screen composition and HUD.
- `scripts/ui/BoardView.gd` — touch-friendly board and tile interaction.
- `scripts/core/GameState.gd` — independent game rules, swaps, matches, gravity, score, and moves.
- `export_presets.cfg` — Android APK and Google Play AAB presets.
- `.github/workflows/android-build.yml` — automated Android build and test workflow.

## Build with Godot

1. Install Godot 4.7.2 stable and its matching export templates.
2. Install OpenJDK 17 and Android SDK components.
3. Import this folder (the one containing `project.godot`) in Godot.
4. Open Project > Export and confirm the Android presets.
5. Export the **Android APK** preset for device testing.
6. For Google Play, configure a private release keystore and export the **Google Play AAB** preset.

The project targets Android API 36 and has a minimum Android API level of 24. The game is offline-first and the initial export presets do not request Internet, location, contacts, camera, microphone, or storage permissions.

## Automatic APK builds

GitHub Actions runs the Android build workflow after pushes to `main`. A matching `v*` Git tag also builds the APK and publishes a GitHub Release with the APK and SHA-256 checksum. Open the repository's Releases page for published versions, or the Actions tab for test-build artifacts.

The signed APK artifact is for testing and controlled distribution. A public store release still requires the release checklist and store review.

## Store release

Google Play requires new apps to target Android 16 (API 36) or higher from 31 August 2026 and uses the signed Android App Bundle (AAB) publishing format. See [STORE_RELEASE_CHECKLIST.md](STORE_RELEASE_CHECKLIST.md) before preparing a public release.

A release keystore must remain private and must never be committed to this repository. The package ID `com.zekainstabot.zekamatch` is provisional and must be checked for global availability before the first publication.

## Current prototype limitations

This is an early playable prototype, not a finished commercial game. It still needs Godot/device testing, original production art and sound, level progression, save data, accessibility review, store listing assets, a public privacy policy, and a final release-signing setup.
