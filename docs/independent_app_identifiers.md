# Independent Kinora identifiers (not active)

These values are prepared for a standalone App Store product. The Xcode
project still uses **Active** identifiers so existing provisioning, the App
Group, and ReplayKit keep working.

## Active (signed today)

| Item | Value |
|------|-------|
| App | `com.kinora.screenrecorder.redact` |
| Broadcast | `com.kinora.screenrecorder.redact.BroadcastExtension` |
| Setup UI | `com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI` |
| App Group | `group.com.kinora.screenrecorder.redact.capture` |
| Channels | `azrecorder/replaykit`, `azrecorder/photos` |

## Target (independent Kinora)

| Item | Value |
|------|-------|
| App | `com.kinora.studio` |
| Broadcast | `com.kinora.studio.BroadcastExtension` |
| Setup UI | `com.kinora.studio.BroadcastSetupUI` |
| App Group | `group.com.kinora.studio.shared` |
| Channels | `kinora/replaykit`, `kinora/photos` |

Source of truth in code: `lib/core/platform/platform_ids.dart`  
Prepared xcconfig (not linked): `ios/Config/Kinora.Target.xcconfig`

## Cutover checklist (manual)

1. Create App IDs for app + both extensions in the Apple Developer portal.
2. Create App Group `group.com.kinora.studio.shared` and enable it on all three App IDs.
3. Create new Development / Distribution provisioning profiles for each target.
4. Update Codemagic (or local) signing to the new profiles.
5. In Xcode, set `PRODUCT_BUNDLE_IDENTIFIER` for Runner, BroadcastUploadExtension, and BroadcastUploadExtensionSetupUI to the Target values.
6. Replace App Group strings in every `.entitlements` file.
7. Set `ReplayKitBroadcastExtensionBundleId` in `ios/Runner/Info.plist` to `com.kinora.studio.BroadcastExtension`.
8. Change Flutter + Swift channel names together (`SceneDelegate`, `ReplayKitService`, `PhotosLauncherService`, `PlatformIds`).
9. Point `PlatformIds` / `ProductIdentity` at Target values and rebuild on a physical iPhone.
10. Verify: broadcast picker → record → stop → import → Studio export → ads still load.

Do **not** flip identifiers in a signed CI lane until steps 1–4 are done.
