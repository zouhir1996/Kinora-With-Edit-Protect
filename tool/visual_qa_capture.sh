#!/usr/bin/env bash
# Captures simctl screenshots with PHASE/CAPTURED handshake.
set -euo pipefail

UDID="${1:?device udid}"
LABEL="${2:?label e.g. se}"
BUNDLE="${3:-com.kinora.screenrecorder.redact}"
OUT_DIR="docs/visual_qa_screenshots/${LABEL}"
mkdir -p "$OUT_DIR"

echo "Waiting for app data container ($BUNDLE on $UDID)…"
APP_DATA=""
for _ in $(seq 1 120); do
  APP_DATA=$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data 2>/dev/null || true)
  if [[ -n "$APP_DATA" && -d "$APP_DATA/Documents" ]]; then
    break
  fi
  sleep 1
done
if [[ -z "$APP_DATA" ]]; then
  echo "No app container yet" >&2
  exit 1
fi

STATUS="$APP_DATA/Documents/visual_qa/STATUS.txt"
CAPTURED="$APP_DATA/Documents/visual_qa/CAPTURED.txt"
LAST=""
SEEN_DONE=0

echo "Polling $STATUS"
for _ in $(seq 1 300); do
  if [[ -f "$STATUS" ]]; then
    CUR=$(cat "$STATUS" || true)
    if [[ "$CUR" != "$LAST" ]]; then
      echo "STATUS=$CUR"
      if [[ "$CUR" == PHASE:* ]]; then
        NAME="${CUR#PHASE:}"
        # Settle one frame, then capture, then ack.
        sleep 0.35
        xcrun simctl io "$UDID" screenshot "$OUT_DIR/${NAME}.png"
        echo "Wrote $OUT_DIR/${NAME}.png"
        printf '%s' "$NAME" > "$CAPTURED"
      fi
      if [[ "$CUR" == DONE || "$CUR" == NO_CLIPS || "$CUR" == ERROR* ]]; then
        echo "$CUR" > "$OUT_DIR/STATUS.txt"
        # Copy log if present
        if [[ -f "$APP_DATA/Documents/visual_qa/LOG.txt" ]]; then
          cp "$APP_DATA/Documents/visual_qa/LOG.txt" "$OUT_DIR/LOG.txt" || true
        fi
        SEEN_DONE=1
        break
      fi
      LAST="$CUR"
    fi
  fi
  sleep 0.2
done

if [[ "$SEEN_DONE" -ne 1 ]]; then
  echo "Timed out waiting for DONE" >&2
  xcrun simctl io "$UDID" screenshot "$OUT_DIR/timeout_live.png" || true
  exit 2
fi

ls -la "$OUT_DIR"
echo "Capture complete for $LABEL"
