#!/usr/bin/env bash
# Captures editor QA phases; injects local sample MP4s into app Documents.
set -euo pipefail

UDID="${1:?device udid}"
LABEL="${2:?label e.g. se}"
BUNDLE="${3:-com.kinora.screenrecorder.redact}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OUT_DIR="docs/visual_qa_screenshots/${LABEL}_editors"
MEDIA_SRC="docs/visual_qa_screenshots/_media"
mkdir -p "$OUT_DIR"

echo "Waiting for editors STATUS (app may still be building)…"
APP_DATA=""
STATUS=""
for _ in $(seq 1 240); do
  APP_DATA=$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data 2>/dev/null || true)
  if [[ -n "$APP_DATA" ]]; then
    STATUS="$APP_DATA/Documents/visual_qa_editors/STATUS.txt"
    if [[ -f "$STATUS" ]]; then
      echo "Found $STATUS"
      break
    fi
  fi
  sleep 1
done
if [[ -z "$STATUS" || ! -f "$STATUS" ]]; then
  echo "No editors STATUS yet" >&2
  exit 1
fi

CAPTURED="$APP_DATA/Documents/visual_qa_editors/CAPTURED.txt"
SAMPLES="$APP_DATA/Documents/qa_samples"
LAST=""
SEEN_DONE=0
MEDIA_INJECTED=0

echo "Polling $STATUS"
for _ in $(seq 1 400); do
  # Refresh container path in case of reinstall mid-run
  NEW_DATA=$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data 2>/dev/null || true)
  if [[ -n "$NEW_DATA" && "$NEW_DATA" != "$APP_DATA" ]]; then
    APP_DATA="$NEW_DATA"
    STATUS="$APP_DATA/Documents/visual_qa_editors/STATUS.txt"
    CAPTURED="$APP_DATA/Documents/visual_qa_editors/CAPTURED.txt"
    SAMPLES="$APP_DATA/Documents/qa_samples"
    MEDIA_INJECTED=0
    LAST=""
  fi
  if [[ -f "$STATUS" ]]; then
    CUR=$(cat "$STATUS" || true)
    if [[ "$CUR" != "$LAST" ]]; then
      echo "STATUS=$CUR"
      if [[ "$CUR" == "WAITING_MEDIA" && "$MEDIA_INJECTED" -eq 0 ]]; then
        mkdir -p "$SAMPLES"
        cp -f "$MEDIA_SRC/sample_landscape.mp4" "$SAMPLES/sample_landscape.mp4"
        if [[ -f "$MEDIA_SRC/sample_portrait.mp4" ]]; then
          cp -f "$MEDIA_SRC/sample_portrait.mp4" "$SAMPLES/sample_portrait.mp4"
        elif [[ -f "$MEDIA_SRC/sample_portrait_src.mp4" ]]; then
          cp -f "$MEDIA_SRC/sample_portrait_src.mp4" "$SAMPLES/sample_portrait.mp4"
        else
          cp -f "$MEDIA_SRC/sample_landscape.mp4" "$SAMPLES/sample_portrait.mp4"
        fi
        ls -la "$SAMPLES"
        MEDIA_INJECTED=1
      fi
      if [[ "$CUR" == PHASE:* ]]; then
        NAME="${CUR#PHASE:}"
        sleep 0.55
        xcrun simctl io "$UDID" screenshot "$OUT_DIR/${NAME}.png"
        echo "Wrote $OUT_DIR/${NAME}.png"
        printf '%s' "$NAME" > "$CAPTURED"
      fi
      if [[ "$CUR" == DONE || "$CUR" == ERROR* ]]; then
        echo "$CUR" > "$OUT_DIR/STATUS.txt"
        [[ -f "$APP_DATA/Documents/visual_qa_editors/LOG.txt" ]] && \
          cp "$APP_DATA/Documents/visual_qa_editors/LOG.txt" "$OUT_DIR/LOG.txt" || true
        SEEN_DONE=1
        break
      fi
      LAST="$CUR"
    fi
  fi
  sleep 0.25
done

if [[ "$SEEN_DONE" -ne 1 ]]; then
  echo "Timed out" >&2
  xcrun simctl io "$UDID" screenshot "$OUT_DIR/timeout_live.png" || true
  exit 2
fi

ls -la "$OUT_DIR"
echo "Editors capture complete for $LABEL"
