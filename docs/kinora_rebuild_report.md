# Kinora rebuild report (v2.1.0)

## Changed

### Architecture
- Added `lib/core/platform` (`PlatformIds`, Active vs Target, `NativeChannels`)
- Added `lib/core/storage/preference_keys.dart` with legacy `shrec_*` migration
- Added `lib/core/privacy/privacy_audit.dart`
- Added feature modules: `features/capture`, `features/library`, `shared/widgets`
- Moved masthead/dock into `lib/shared/widgets` (compat shims kept for old imports)
- Removed empty `screens/ai_studio`, `screens/audio`, and obsolete `util/global.dart` ad globals
- Centralized ReplayKit/Photos channels through `NativeChannels` (active values unchanged)

### Product features
- **Capture markers**: tap the live REC banner to flag moments; markers attach to the newest Photos clip after import; player seek chips
- **Library duration filters**: under 1 min / 1–5 / over 5
- Settings **Data & ads summary** grounded in the privacy audit

### Independent app prep (not activated)
- Target IDs: `com.kinora.studio` (+ extensions + `group.com.kinora.studio.shared`)
- Docs: `docs/independent_app_identifiers.md`
- xcconfig stub: `ios/Config/Kinora.Target.xcconfig` (not linked into Xcode)

### Privacy
- Verified vs SDK: no ATT, Facebook stripped, AdMob NPA, ads blocked while recording
- Report: `docs/privacy_audit.md`
- In-app copy no longer claims Meta as an active partner

## Tested
- `flutter test` — 41 passed
- `flutter analyze` — no errors/warnings in app code (existing info lints in QA harness / multiads prints)
- `flutter build ios --no-codesign --debug` — device build

## Manual configuration still required
1. Create Apple App IDs + App Group + profiles for Target identifiers before flipping Xcode / Codemagic
2. Replace sample AdMob App ID in `ios/Runner/Info.plist` for production
3. Align App Store Connect privacy answers with `PrivacyInfo.xcprivacy` (not “Data Not Collected”)
4. Physical iPhone pass: record → tap markers → stop → import → Library flags → player seek → Studio export → ads
5. Update public privacy policy page wording to Kinora if the Google Sites page still uses the old product name
