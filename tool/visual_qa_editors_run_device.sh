#!/usr/bin/env bash
set -euo pipefail
UDID="${1:?udid}"
LABEL="${2:?label}"
BUNDLE="${3:-com.kinora.screenrecorder.redact}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
OUT="docs/visual_qa_screenshots/${LABEL}_editors"
rm -rf "$OUT"
mkdir -p "$OUT"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
# Simulator-only: grant Photos read so plugin probes don't block screenshots.
# Production builds still use the normal permission UX.
xcrun simctl privacy "$UDID" grant photos "$BUNDLE" || true
xcrun simctl ui "$UDID" appearance dark 2>/dev/null || true

chmod +x tool/visual_qa_editors_capture.sh

flutter run -t lib/visual_qa_editors_main.dart -d "$UDID" --debug >"$OUT/flutter.log" 2>&1 &
FLUTTER_PID=$!

echo "Waiting for Flutter run on $LABEL…"
READY=0
for _ in $(seq 1 180); do
  if grep -q "Flutter run key commands" "$OUT/flutter.log" 2>/dev/null; then
    READY=1
    break
  fi
  if grep -q "Error\|BUILD FAILED\|Could not find" "$OUT/flutter.log" 2>/dev/null; then
    echo "Flutter failed to start" >&2
    tail -40 "$OUT/flutter.log" >&2 || true
    kill "$FLUTTER_PID" 2>/dev/null || true
    exit 1
  fi
  sleep 1
done
if [[ "$READY" -ne 1 ]]; then
  echo "Timed out waiting for Flutter run" >&2
  tail -40 "$OUT/flutter.log" >&2 || true
  kill "$FLUTTER_PID" 2>/dev/null || true
  exit 1
fi

./tool/visual_qa_editors_capture.sh "$UDID" "$LABEL" "$BUNDLE" >"$OUT/capture.log" 2>&1
CAP_EC=$?

kill "$FLUTTER_PID" 2>/dev/null || true
pkill -f "flutter run -t lib/visual_qa_editors_main.dart -d $UDID" 2>/dev/null || true
xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true

echo "Editors capture exit=$CAP_EC"
ls -la "$OUT"
[[ -f "$OUT/LOG.txt" ]] && cat "$OUT/LOG.txt"
exit "$CAP_EC"
