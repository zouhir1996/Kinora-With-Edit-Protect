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
        "com.kinora.screenrecorder.redact.com.kinora.screenrecorder.redact.BroadcastExtension",
        "com.kinora.screenrecorder.redact.BroadcastExtension",
    ),
    (
        "com.kinora.screenrecorder.redact.com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI",
        "com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI",
    ),
    (
        "com.kinora.screenrecorder.redact.com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI",
        "com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI",
    ),
    (
        "PRODUCT_BUNDLE_IDENTIFIER = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI;",
        "PRODUCT_BUNDLE_IDENTIFIER = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI;",
    ),
    (
        "com.kinora.screenrecorder.redact.BroadcastExtension/com.kinora.screenrecorder.redact.BroadcastExtensionDebug.entitlements",
        "BroadcastUploadExtension/BroadcastUploadExtensionDebug.entitlements",
    ),
    (
        "com.kinora.screenrecorder.redact.BroadcastExtension/com.kinora.screenrecorder.redact.BroadcastExtension.entitlements",
        "BroadcastUploadExtension/BroadcastUploadExtension.entitlements",
    ),
    (
        "com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI/com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI.entitlements",
        "BroadcastUploadExtensionSetupUI/BroadcastUploadExtensionSetupUI.entitlements",
    ),
    (
        "com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI/com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI.entitlements",
        "BroadcastUploadExtensionSetupUI/BroadcastUploadExtensionSetupUI.entitlements",
    ),
    (
        "INFOPLIST_FILE = com.kinora.screenrecorder.redact.BroadcastExtension/Info.plist",
        "INFOPLIST_FILE = BroadcastUploadExtension/Info.plist",
    ),
    (
        "INFOPLIST_FILE = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI/Info.plist",
        "INFOPLIST_FILE = BroadcastUploadExtensionSetupUI/Info.plist",
    ),
    (
        "INFOPLIST_FILE = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI/Info.plist",
        "INFOPLIST_FILE = BroadcastUploadExtensionSetupUI/Info.plist",
    ),
    (
        "path = com.kinora.screenrecorder.redact.BroadcastExtension;",
        "path = BroadcastUploadExtension;",
    ),
    (
        "path = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI;",
        "path = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "path = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI;",
        "path = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "path = com.kinora.screenrecorder.redact.BroadcastExtension.appex",
        "path = BroadcastUploadExtension.appex",
    ),
    (
        "path = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI.appex",
        "path = BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "path = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI.appex",
        "path = BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "name = com.kinora.screenrecorder.redact.BroadcastExtension;",
        "name = BroadcastUploadExtension;",
    ),
    (
        "productName = com.kinora.screenrecorder.redact.BroadcastExtension;",
        "productName = BroadcastUploadExtension;",
    ),
    (
        "remoteInfo = com.kinora.screenrecorder.redact.BroadcastExtension;",
        "remoteInfo = BroadcastUploadExtension;",
    ),
    (
        "name = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI;",
        "name = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "name = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI;",
        "name = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "productName = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI;",
        "productName = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "productName = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI;",
        "productName = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "remoteInfo = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI;",
        "remoteInfo = BroadcastUploadExtensionSetupUI;",
    ),
    (
        "remoteInfo = com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI;",
        "remoteInfo = BroadcastUploadExtensionSetupUI;",
    ),
    (
        'PBXNativeTarget "com.kinora.screenrecorder.redact.BroadcastExtension"',
        'PBXNativeTarget "BroadcastUploadExtension"',
    ),
    (
        'PBXNativeTarget "com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI"',
        'PBXNativeTarget "BroadcastUploadExtensionSetupUI"',
    ),
    (
        'PBXNativeTarget "com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI"',
        'PBXNativeTarget "BroadcastUploadExtensionSetupUI"',
    ),
    (
        "/* com.kinora.screenrecorder.redact.BroadcastExtension.appex",
        "/* BroadcastUploadExtension.appex",
    ),
    (
        "/* com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI.appex",
        "/* BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "/* com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI.appex",
        "/* BroadcastUploadExtensionSetupUI.appex",
    ),
    (
        "/* com.kinora.screenrecorder.redact.BroadcastExtension */",
        "/* BroadcastUploadExtension */",
    ),
    (
        "/* com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI */",
        "/* BroadcastUploadExtensionSetupUI */",
    ),
    (
        "/* com.kinora.screenrecorder.redact.BroadcastUploadExtensionSetupUI */",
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
  /usr/libexec/PlistBuddy -c "Set :ReplayKitBroadcastExtensionBundleId com.kinora.screenrecorder.redact.BroadcastExtension" "$INFO_PLIST" 2>/dev/null \
    || /usr/libexec/PlistBuddy -c "Add :ReplayKitBroadcastExtensionBundleId string com.kinora.screenrecorder.redact.BroadcastExtension" "$INFO_PLIST"
  echo "Set ReplayKitBroadcastExtensionBundleId in $INFO_PLIST"
fi
