#!/usr/bin/env bash
set -euo pipefail
UDID="${1:?udid}"
LABEL="${2:?label}"
BUNDLE="${3:-com.kinora.screenrecorder.redact}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
OUT="docs/visual_qa_screenshots/${LABEL}"
rm -rf "$OUT"
mkdir -p "$OUT"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl uninstall "$UDID" "$BUNDLE" 2>/dev/null || true
# Grant read library only — also granting photos-add first can force the
# iOS "Requesting Additional Access" sheet and block automated screenshots.
xcrun simctl privacy "$UDID" reset photos "$BUNDLE" 2>/dev/null || true
xcrun simctl privacy "$UDID" reset photos-add "$BUNDLE" 2>/dev/null || true
xcrun simctl privacy "$UDID" grant photos "$BUNDLE" || true
if [[ -f docs/visual_qa_screenshots/_media/sample_clip.mp4 ]]; then
  xcrun simctl addmedia "$UDID" docs/visual_qa_screenshots/_media/sample_clip.mp4 || true
fi

# Wait for fresh PHASE:01, then run handshake capturer
(
  for i in $(seq 1 180); do
    APP_DATA=$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data 2>/dev/null || true)
    STATUS="$APP_DATA/Documents/visual_qa/STATUS.txt"
    if [[ -f "$STATUS" ]]; then
      CUR=$(cat "$STATUS" || true)
      echo "wait[$i]=$CUR"
      if [[ "$CUR" == "PHASE:01_record" ]]; then
        exec ./tool/visual_qa_capture.sh "$UDID" "$LABEL" "$BUNDLE"
      fi
    else
      echo "wait[$i]=no-status"
    fi
    sleep 1
  done
  echo "never saw PHASE:01_record" >&2
  exit 2
) >"$OUT/capture.log" 2>&1 &
CAP_PID=$!

flutter run -t lib/visual_qa_main.dart -d "$UDID" --debug >"$OUT/flutter.log" 2>&1 &
FLUTTER_PID=$!

wait "$CAP_PID"
CAP_EC=$?
kill "$FLUTTER_PID" 2>/dev/null || true
pkill -f "flutter run -t lib/visual_qa_main.dart -d $UDID" 2>/dev/null || true
xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true

echo "Capture exit=$CAP_EC"
ls -la "$OUT"
[[ -f "$OUT/LOG.txt" ]] && { echo "==== LOG ===="; cat "$OUT/LOG.txt"; }
exit "$CAP_EC"
