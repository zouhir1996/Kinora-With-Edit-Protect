# Kinora With Edit & Protect — App Store submission

iPhone only. English interface.

## Bundle IDs

These identifiers are unchanged so existing signing, the App Group, and ReplayKit keep working.

| Target | Bundle ID |
|--------|-----------|
| App | `com.kinora.screenrecorder.redact` |
| Broadcast | `com.kinora.screenrecorder.redact.BroadcastExtension` |
| Setup UI | `com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI` |

App Group (all three): `group.com.kinora.screenrecorder.redact.capture`

Set the Development Team in Xcode before archiving. Do not rename the bundle IDs unless new provisioning profiles and a new App Group are created in the developer account and wired through the extension.

---

## Listing

**Name:** Kinora With Edit & Protect  
**Subtitle:** Record, edit & protect  
**Version:** 2.1.0  

Independent bundle IDs are prepared but **not** active — see
`docs/independent_app_identifiers.md`.

**Support URL:** `https://sites.google.com/view/sup-az-recorder-screen/home`  
**Privacy Policy URL:** `https://sites.google.com/view/privacy--az-recorder-/home`  
**Support email:** `impro19dev@gmail.com`

**Promotional text:**
```
Capture your iPhone, flag moments while recording, pin a working set, and finish the clip with trim, merge, notes, and an optional privacy review. Recordings stay in Photos.
```

**Description:**
```
Kinora With Edit & Protect is a screen studio for iPhone. Record what is on screen, keep the clips you are finishing close at hand, and export a cleaner version when you are ready.

CAPTURE
• Full-device recording through Apple’s broadcast control
• Quality profiles — High, Standard, and Efficient — applied in the recorder
• Optional countdown before the system broadcast menu
• Microphone guidance for broadcast, and an in-app microphone toggle for in-app capture
• Session summary with the resolution, codec, bitrate, and frame rate that were actually used
• Kinora cannot start or stop a full-device recording by itself. You stop broadcast from the status bar or Control Center.

LIBRARY
• Clips from Photos
• Pin a working set and add a short note stored only on this iPhone
• Search, sort, play, share, and delete

STUDIO
• Trim and aspect presets
• Merge clips
• Text and shape annotations
• Guided zoom
• Social export presets

OPTIONAL REVIEW
• On-device scan for emails and phone numbers
• Privacy score and cover regions
• Safer export before you share
• You can turn the post-recording prompt off. Review never blocks your clips.

PRIVACY
• No account
• Kinora does not upload your videos
• Photos access is used to save and open clips you choose
• Microphone access is optional, and only for recording with audio
• The camera is not used
• Kinora may show ads from partners such as Google, AppLovin, and ironSource when a remote configuration enables them. Those partners can receive device and advertising data for ads and analytics. Kinora does not use App Tracking Transparency and does not enable Meta tracking. Ads are not shown during an active recording.

Full-device capture needs a physical iPhone. A recording cannot be sharper than the screen.
```

**Keywords:**
```
screen recorder,screen studio,ReplayKit,trim video,merge clips,privacy,export,iPhone
```

---

## App Privacy

Match App Store Connect to `ios/Runner/PrivacyInfo.xcprivacy`.

- Tracking: No
- Data used for advertising and analytics when ads are enabled: device ID, advertising data, product interaction, coarse location
- Diagnostics: crash data, performance data, other diagnostic data
- Videos, photos, and microphone audio are not collected by Kinora
- Do not answer “Data Not Collected”

---

## Review notes

```
PRIMARY PURPOSE: Screen studio for iPhone (capture, library, edit, optional redaction).

1. Open Kinora With Edit & Protect. First launch shows a new introduction, then the Capture tab.
2. Choose a quality profile, optional countdown, then Start Recording. Apple’s broadcast picker appears. The extension is Kinora With Edit & Protect.
3. Stop the broadcast from Control Center or the status bar. Reopen the app. The clip imports to Photos.
4. Library: pin a clip and add a session note. Pins are local and do not modify the Photos file.
5. Studio: trim, merge, annotate, or guided zoom, then export to Photos.
6. Review is optional. It scans on device and can export a covered copy.

Ads may appear from a remote configuration. They are skipped when no ad is ready, and they are not shown while recording.

No login. Recordings are not uploaded by the app.
Do not claim 4K or 60 fps unless that session’s summary shows it.
```

---

## Checklist

- [ ] Public privacy and support page (no login wall)
  - Privacy: `https://sites.google.com/view/privacy--az-recorder-/home`
  - Support: `https://sites.google.com/view/sup-az-recorder-screen/home`
  - Email: `impro19dev@gmail.com`
- [ ] App Privacy matches the privacy manifest, including advertising data
- [ ] Screenshots show Capture, Library working set, Studio, and Review
- [ ] Name = Kinora With Edit & Protect
- [ ] Physical iPhone: record, import, pin, edit, export, share
- [ ] Version in `pubspec.yaml` is 2.1.0 or newer for this product
