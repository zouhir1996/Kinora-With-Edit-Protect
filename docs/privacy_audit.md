# Privacy declarations vs SDK behavior

Date: 2026-03-08  
App: Kinora With Edit & Protect (`com.kinora.screenrecorder.redact` active signing)

## Verdict

| Claim | Status |
|-------|--------|
| No ATT / Tracking = No | **Accurate** — no `NSUserTrackingUsageDescription`, `NSPrivacyTracking` = false, ConsentManager always unauthorized |
| Facebook/Meta tracking off | **Accurate** — `facebookiOSTrackingEnabled: false`; Facebook network stripped from remote config before MultiAds init |
| AdMob non-personalized | **Accurate** — every `AdRequest` in `admob_ad.dart` sets `nonPersonalizedAds: true` |
| Ads blocked while recording | **Accurate** — `AdService._canPresent` checks `recordingStatusController` |
| Videos not uploaded by Kinora | **Accurate** — capture writes to Photos / App Group only |
| PrivacyInfo lists advertising data | **Required** when AdMob / AppLovin / ironSource can run — do **not** answer “Data Not Collected” in ASC |

## Partners that may collect data when remote ads config enables them

- Google AdMob  
- AppLovin  
- ironSource / LevelPlay  

Facebook Audience Network is **not** initialized in this build path.

## Required App Store Connect answers

Mirror `ios/Runner/PrivacyInfo.xcprivacy`:

- Tracking: **No**
- Collected (linked, not used for tracking): Device ID, Advertising Data, Product Interaction, Coarse Location  
- Diagnostics: Crash, Performance, Other  

## Code anchors

- `lib/services/ad_service.dart` — sanitizeConfig blocks Facebook; fail-open presentation  
- `packages/multiads/lib/src/consent/consent_manager.dart` — no ATT package  
- `packages/multiads/lib/src/networks/admob/admob_ad.dart` — NPA requests  
- `lib/core/privacy/privacy_audit.dart` — machine-readable summary for settings UI  
