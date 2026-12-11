#!/usr/bin/env bash
# Codemagic `xcode-project use-profiles` rewrites extension paths to bundle-id
# folder names that do not exist. Restore real source/entitlements paths only.
set -euo pipefail

PBXPROJ="${1:-ios/Runner.xcodeproj/project.pbxproj}"

if [[ ! -f "$PBXPROJ" ]]; then
  echo "Missing $PBXPROJ" >&2
  exit 1
fi

python3 - "$PBXPROJ" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text()

replacements = [
    (
        "com.kinora.screenrecorder.redact.com.kinora.screenrecorder.redact.capture",
        "com.kinora.screenrecorder.redact.capture",
    ),
    (
        "com.kinora.screenrecorder.redact.com.kinora.screenrecorder.redact.setup",
        "com.kinora.screenrecorder.redact.setup",
    ),
    (
        "com.kinora.screenrecorder.redact.com.kinora.screenrecorder.redact.setup",
        "com.kinora.screenrecorder.redact.setup",
    ),
    (
        "PRODUCT_BUNDLE_IDENTIFIER = com.kinora.screenrecorder.redact.setup;",
        "PRODUCT_BUNDLE_IDENTIFIER = com.kinora.screenrecorder.redact.setup;",
    ),
    (
        "com.kinora.screenrecorder.redact.capture/com.kinora.screenrecorder.redact.captureDebug.entitlements",
        "BroadcastUploadExtension/BroadcastUploadExtensionDebug.entitlements",
    ),
    (
        "com.kinora.screenrecorder.redact.capture/com.kinora.screenrecorder.redact.capture.entitlements",
        "BroadcastUploadExtension/BroadcastUploadExtension.entitlements",
    ),
    (
        "com.kinora.screenrecorder.redact.setup/com.kinora.screenrecorder.redact.setup.entitlements",
        "BroadcastUploadExtensionSetupUI/BroadcastUploadExtensionSetupUI.entitlements",
    ),
    (
        "com.kinora.screenrecorder.redact.setup/com.kinora.screenrecorder.redact.setup.entitlements",
        "BroadcastUploadExtensionSetupUI/BroadcastUploadExtensionSetupUI.entitlements",
    ),
    (
        "INFOPLIST_FILE = com.kinora.screenrecorder.redact.capture/Info.plist",
        "INFOPLIST_FILE = BroadcastUploadExtension/Info.plist",
    ),
    (
        "INFOPLIST_FILE = com.kinora.screenrecorder.redact.setup/Info.plist",
        "INFOPLIST_FILE = BroadcastUploadExtensionSetupUI/Info.plist",
    ),
    (
        "INFOPLIST_FILE = com.kinora.screenrecorder.redact.setup/Info.plist",
        "INFOPLIST_FILE = BroadcastUploadExtensionSetupUI/Info.plist",
    ),
    (
        "path = com.kinora.screenrecorder.redact.capture;",
        "path = BroadcastUploadExtension;",
    ),
    (
        "path = com.kinora.screenrecorder.redact.setup;",
        "path = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "path = com.kinora.screenrecorder.redact.setup;",
        "path = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "path = com.kinora.screenrecorder.redact.capture.appex",
        "path = BroadcastUploadExtension.appex",
    ),
    (
        "path = com.kinora.screenrecorder.redact.setup.appex",
        "path = BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "path = com.kinora.screenrecorder.redact.setup.appex",
        "path = BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "name = com.kinora.screenrecorder.redact.capture;",
        "name = BroadcastUploadExtension;",
    ),
    (
        "productName = com.kinora.screenrecorder.redact.capture;",
        "productName = BroadcastUploadExtension;",
    ),
    (
        "remoteInfo = com.kinora.screenrecorder.redact.capture;",
        "remoteInfo = BroadcastUploadExtension;",
    ),
    (
        "name = com.kinora.screenrecorder.redact.setup;",
        "name = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "name = com.kinora.screenrecorder.redact.setup;",
        "name = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "productName = com.kinora.screenrecorder.redact.setup;",
        "productName = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "productName = com.kinora.screenrecorder.redact.setup;",
        "productName = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "remoteInfo = com.kinora.screenrecorder.redact.setup;",
        "remoteInfo = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "remoteInfo = com.kinora.screenrecorder.redact.setup;",
        "remoteInfo = BroadcastUploadExtensionSetupUI;",
    ),
    (
        'PBXNativeTarget "com.kinora.screenrecorder.redact.capture"',
        'PBXNativeTarget "BroadcastUploadExtension"',
    ),
    (
        'PBXNativeTarget "com.kinora.screenrecorder.redact.setup"',
        'PBXNativeTarget "BroadcastUploadExtensionSetupUI"',
    ),
    (
        'PBXNativeTarget "com.kinora.screenrecorder.redact.setup"',
        'PBXNativeTarget "BroadcastUploadExtensionSetupUI"',
    ),
    (
        "/* com.kinora.screenrecorder.redact.capture.appex",
        "/* BroadcastUploadExtension.appex",
    ),
    (
        "/* com.kinora.screenrecorder.redact.setup.appex",
        "/* BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "/* com.kinora.screenrecorder.redact.setup.appex",
        "/* BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "/* com.kinora.screenrecorder.redact.capture */",
        "/* BroadcastUploadExtension */",
    ),
    (
        "/* com.kinora.screenrecorder.redact.setup */",
        "/* BroadcastUploadExtensionSetupUI */",
    ),
    (
        "/* com.kinora.screenrecorder.redact.setup */",
        "/* BroadcastUploadExtensionSetupUI */",
    ),
]

for old, new in replacements:
    text = text.replace(old, new)

path.write_text(text)
print(f"Patched extension paths in {path}")
PY

INFO_PLIST="ios/Runner/Info.plist"
if [[ -f "$INFO_PLIST" ]]; then
  /usr/libexec/PlistBuddy -c "Set :ReplayKitBroadcastExtensionBundleId com.kinora.screenrecorder.redact.capture" "$INFO_PLIST" 2>/dev/null \
    || /usr/libexec/PlistBuddy -c "Add :ReplayKitBroadcastExtensionBundleId string com.kinora.screenrecorder.redact.capture" "$INFO_PLIST"
  echo "Set ReplayKitBroadcastExtensionBundleId in $INFO_PLIST"
fi
