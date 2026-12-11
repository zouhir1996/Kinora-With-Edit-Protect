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
        "com.screenrecorder.kinoraRedact.com.screenrecorder.kinoraRedact.BroadcastExtension",
        "com.screenrecorder.kinoraRedact.BroadcastExtension",
    ),
    (
        "com.screenrecorder.kinoraRedact.com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI",
        "com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI",
    ),
    (
        "com.screenrecorder.kinoraRedact.com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI",
        "com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI",
    ),
    (
        "PRODUCT_BUNDLE_IDENTIFIER = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI;",
        "PRODUCT_BUNDLE_IDENTIFIER = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI;",
    ),
    (
        "com.screenrecorder.kinoraRedact.BroadcastExtension/com.screenrecorder.kinoraRedact.BroadcastExtensionDebug.entitlements",
        "BroadcastUploadExtension/BroadcastUploadExtensionDebug.entitlements",
    ),
    (
        "com.screenrecorder.kinoraRedact.BroadcastExtension/com.screenrecorder.kinoraRedact.BroadcastExtension.entitlements",
        "BroadcastUploadExtension/BroadcastUploadExtension.entitlements",
    ),
    (
        "com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI/com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI.entitlements",
        "BroadcastUploadExtensionSetupUI/BroadcastUploadExtensionSetupUI.entitlements",
    ),
    (
        "com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI/com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI.entitlements",
        "BroadcastUploadExtensionSetupUI/BroadcastUploadExtensionSetupUI.entitlements",
    ),
    (
        "INFOPLIST_FILE = com.screenrecorder.kinoraRedact.BroadcastExtension/Info.plist",
        "INFOPLIST_FILE = BroadcastUploadExtension/Info.plist",
    ),
    (
        "INFOPLIST_FILE = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI/Info.plist",
        "INFOPLIST_FILE = BroadcastUploadExtensionSetupUI/Info.plist",
    ),
    (
        "INFOPLIST_FILE = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI/Info.plist",
        "INFOPLIST_FILE = BroadcastUploadExtensionSetupUI/Info.plist",
    ),
    (
        "path = com.screenrecorder.kinoraRedact.BroadcastExtension;",
        "path = BroadcastUploadExtension;",
    ),
    (
        "path = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI;",
        "path = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "path = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI;",
        "path = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "path = com.screenrecorder.kinoraRedact.BroadcastExtension.appex",
        "path = BroadcastUploadExtension.appex",
    ),
    (
        "path = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI.appex",
        "path = BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "path = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI.appex",
        "path = BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "name = com.screenrecorder.kinoraRedact.BroadcastExtension;",
        "name = BroadcastUploadExtension;",
    ),
    (
        "productName = com.screenrecorder.kinoraRedact.BroadcastExtension;",
        "productName = BroadcastUploadExtension;",
    ),
    (
        "remoteInfo = com.screenrecorder.kinoraRedact.BroadcastExtension;",
        "remoteInfo = BroadcastUploadExtension;",
    ),
    (
        "name = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI;",
        "name = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "name = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI;",
        "name = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "productName = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI;",
        "productName = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "productName = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI;",
        "productName = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "remoteInfo = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI;",
        "remoteInfo = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "remoteInfo = com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI;",
        "remoteInfo = BroadcastUploadExtensionSetupUI;",
    ),
    (
        'PBXNativeTarget "com.screenrecorder.kinoraRedact.BroadcastExtension"',
        'PBXNativeTarget "BroadcastUploadExtension"',
    ),
    (
        'PBXNativeTarget "com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI"',
        'PBXNativeTarget "BroadcastUploadExtensionSetupUI"',
    ),
    (
        'PBXNativeTarget "com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI"',
        'PBXNativeTarget "BroadcastUploadExtensionSetupUI"',
    ),
    (
        "/* com.screenrecorder.kinoraRedact.BroadcastExtension.appex",
        "/* BroadcastUploadExtension.appex",
    ),
    (
        "/* com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI.appex",
        "/* BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "/* com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI.appex",
        "/* BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "/* com.screenrecorder.kinoraRedact.BroadcastExtension */",
        "/* BroadcastUploadExtension */",
    ),
    (
        "/* com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI */",
        "/* BroadcastUploadExtensionSetupUI */",
    ),
    (
        "/* com.screenrecorder.kinoraRedact.BroadcastUploadExtensionSetupUI */",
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
  /usr/libexec/PlistBuddy -c "Set :ReplayKitBroadcastExtensionBundleId com.screenrecorder.kinoraRedact.BroadcastExtension" "$INFO_PLIST" 2>/dev/null \
    || /usr/libexec/PlistBuddy -c "Add :ReplayKitBroadcastExtensionBundleId string com.screenrecorder.kinoraRedact.BroadcastExtension" "$INFO_PLIST"
  echo "Set ReplayKitBroadcastExtensionBundleId in $INFO_PLIST"
fi
