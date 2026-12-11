# BroadcastUploadExtension setup (Kinora)

## Active identifiers (signed today)

| Target | Bundle ID |
|--------|-----------|
| App (Runner) | `com.screenrecorder.redact` |
| Broadcast Upload | `com.screenrecorder.redact.BroadcastExtension` |
| Setup UI | `com.screenrecorder.redact.BroadcastUploadExtensionSetupUI` |
| App Group | `group.com.screenrecorder.redact.shared` |

Independent Target IDs are prepared in `docs/independent_app_identifiers.md`
and `ios/Config/Kinora.Target.xcconfig`. Do not switch until new App IDs and
profiles exist.

## App Group

`group.com.screenrecorder.redact.shared` must be enabled on all three targets
(already present in the entitlements).

## Channels

- Flutter ↔ native ReplayKit: `azrecorder/replaykit` (`PlatformIds.replayKitChannel`)
- Photos launcher: `azrecorder/photos`

## Physical device

Full-device capture requires a physical iPhone. Simulator builds may fail to
link ML Kit’s device-only binaries.
