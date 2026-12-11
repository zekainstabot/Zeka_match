# Zeka Match versioning and release policy

Zeka Match follows Semantic Versioning: `MAJOR.MINOR.PATCH`.

## What each number means

- **MAJOR**: a major product milestone, substantial redesign, or incompatible change.
- **MINOR**: a new feature, game mode, progression system, or substantial player-facing content.
- **PATCH**: bug fixes, stability improvements, performance fixes, and small polish.

While the game is still in development, pre-release identifiers may be used, such as `0.2.0-alpha.1`, `0.2.0-beta.1`, and `0.2.0-rc.1`. A release candidate is not automatically a public stable release.

## Android version code

Android also requires a monotonically increasing integer version code. Never reuse a version code for a different APK/AAB. Increase it for every distributed Android build, even if the change is only a patch.

## Files that must agree

Before a release, update all of these in one commit:

1. `VERSION` — canonical semantic version.
2. `project.godot` — `config/version`.
3. `export_presets.cfg` — `version/name` in both Android presets.
4. `export_presets.cfg` — `version/code` in both Android presets, incremented above the last distributed build.
5. `CHANGELOG.md` — user-facing changes and known issues.
6. `README.md` — current version, if it is being changed.

The Android build workflow checks that the canonical version matches the Godot project and export preset. It labels the APK artifact with the version and publishes a SHA-256 checksum beside it.

## Release quality gates

A build is not considered release-ready just because it compiles. The Android workflow must pass:

- GDScript parse/syntax validation.
- Headless game tests.
- Main-scene startup smoke test.
- Signed APK export.
- APK signature verification.
- SHA-256 checksum generation.

Before public store publication, also complete `STORE_RELEASE_CHECKLIST.md`, test on physical Android devices, verify upgrade/install behavior, and prepare the production AAB with the permanent private signing key.

## Git tags and release notes

When a build is approved for distribution, create and push an annotated Git tag matching the version with a `v` prefix (for example `v0.1.1`). The Android workflow runs its full test/build pipeline for that tag and publishes a GitHub Release containing the signed APK and SHA-256 checksum. The tag must exactly match `VERSION`; mismatches fail the workflow. Do not tag an untested build. Release notes should be taken from the matching `CHANGELOG.md` section and include known issues. Keep every published APK/AAB associated with its exact tag, version code, workflow run, and checksum.

## Current baseline

- Version: `0.1.0`
- Android version code: `1`
- Status: early prototype / testing build, not a stable public release.
