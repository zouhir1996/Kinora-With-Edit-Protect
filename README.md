# Kinora With Edit & Protect

Screen studio for iPhone. Record the screen, edit the clip, and protect sensitive parts before you share.

## What it does

- Capture — ReplayKit full-device recording with quality profiles, countdown, and tap-to-flag markers on the live REC banner
- Library — Photos-backed clips, working-set pins/notes, duration filters, and marker seek in the player
- Studio — trim, merge, annotate, guided zoom, and social export presets
- Review — optional on-device scan for emails and phone numbers, cover regions, and a safer export
- No account, and recordings are not uploaded by Kinora

## Identifiers

Signing and recording stay on the existing App Store identifiers:

- Display name: **Kinora With Edit & Protect**
- Bundle ID: `com.kinora.screenrecorder.redact`
- Broadcast extension: `com.kinora.screenrecorder.redact.BroadcastExtension`
- App Group: `group.com.kinora.screenrecorder.redact.capture`
- Privacy: `https://sites.google.com/view/privacy--az-recorder-/home`
- Support: `https://sites.google.com/view/sup-az-recorder-screen/home`
- Support email: `impro19dev@gmail.com`

The bundle ID and App Group are unchanged on purpose. ReplayKit, the shared recording container, and the current provisioning profiles depend on them.

## Language

The interface and system permission strings are English.

## Develop

```bash
flutter pub get
flutter test
flutter run
```

Full-device capture needs a physical iPhone.

See [docs/app_store_submission.md](docs/app_store_submission.md) for App Store copy.
