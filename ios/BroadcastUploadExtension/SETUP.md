# BroadcastUploadExtension setup (Kinora)

## Active identifiers (signed today)

| Target | Bundle ID |
|--------|-----------|
| App (Runner) | `com.kinora.screenrecorder.redact` |
| Broadcast Upload | `com.kinora.screenrecorder.redact.BroadcastExtension` |
| Setup UI | `com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI` |
| App Group | `group.com.kinora.screenrecorder.redact.capture` |

Independent Target IDs are prepared in `docs/independent_app_identifiers.md`
and `ios/Config/Kinora.Target.xcconfig`. Do not switch until new App IDs and
profiles exist.

## App Group

`group.com.kinora.screenrecorder.redact.capture` must be enabled on all three targets
(already present in the entitlements).

## Channels

- Flutter ↔ native ReplayKit: `azrecorder/replaykit` (`PlatformIds.replayKitChannel`)
- Photos launcher: `azrecorder/photos`

## Physical device

Full-device capture requires a physical iPhone. Simulator builds may fail to
link ML Kit’s device-only binaries.
