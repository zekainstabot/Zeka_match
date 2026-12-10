# Zeka Match — Android store release checklist

This project is an offline-first puzzle game prototype. Store approval cannot be guaranteed by build settings alone; the final binary, assets, listing, age rating, privacy disclosures, and publisher account must all be reviewed.

## Technical baseline

- Engine: Godot 4.7.2 stable.
- Android target SDK: 36 (Android 16), required for new Google Play apps and updates from 31 August 2026.
- Minimum SDK: 23 (Android 6.0).
- APK: direct installation and device testing only.
- AAB: Google Play release format.
- Initial build requests no Internet, location, contacts, camera, microphone, or storage permissions.
- Version code must be increased for every store release.
- The package ID `com.zekainstabot.zekamatch` is provisional. Confirm global availability and freeze it before the first publication.

## Google Play checks before submission

- Use an adult publisher who meets Google Play Console's age, identity, payment, and account requirements. Do not share identity documents or signing passwords in chat.
- Upload a signed release AAB, not the debug APK.
- Complete Play Console app-content declarations accurately, including content rating, target audience, ads declaration, and Data safety.
- Publish a public, active, non-PDF privacy policy and link it both in the store listing and from inside the app. A privacy policy is required even if the app does not collect personal data.
- Keep the Data safety form consistent with the final binary and every included SDK.
- If accounts are added in a future version, implement the required in-app and web account/data deletion paths before enabling account creation.
- If children are selected as a target audience, review and satisfy the Google Play Families policy before adding ads, analytics, or third-party SDKs.
- Use only original or properly licensed game art, audio, fonts, icons, and store graphics. Do not copy Candy Crush branding, characters, artwork, sounds, levels, or distinctive presentation.
- Store title, description, screenshots, and feature claims must accurately represent the shipped game.
- Test on real Android devices, including app pause/resume, back navigation, different screen sizes, low-memory behavior, and offline operation.

## Current prototype limitations

- No ads, analytics, accounts, cloud save, or online features are included.
- No final privacy-policy URL or developer support contact has been supplied yet.
- No release keystore is stored in this repository. Never commit a keystore or its passwords.
- The release AAB cannot be signed until the publisher's private signing credentials are configured securely.
- The project has not yet been built and tested on a physical Android device.

## Release signing

For a store release, keep the release keystore and passwords in a secure password manager and protected CI secrets. Never put signing credentials in source files, commits, issues, or chat messages. The debug APK is not a store release.
