#!/usr/bin/env bash
set -euo pipefail

# sigdetect send script
# Builds the release APK and sends it to Dropbox/studio63
# Maintains a 'Previous + New' artifact policy.

DROPBOX="/Users/user/Library/CloudStorage/Dropbox"
APK_DIR="build/app/outputs/apk/release"
FLUTTER_APK_DIR="build/app/outputs/flutter-apk"
PUBSPEC="pubspec.yaml"

if [[ ! -d "$DROPBOX" ]]; then
  # Fallback for Windows-based bash environments (e.g. Git Bash)
  DROPBOX="/c/Users/user/Dropbox"
  if [[ ! -d "$DROPBOX" ]]; then
    echo "ERROR: Dropbox not found" >&2
    exit 1
  fi
fi

DEST="$DROPBOX/studio63"
mkdir -p "$DEST"

# Build number sync handled by agent before calling this, 
# but we'll check pubspec for naming.
VERSION_LINE=$(grep '^version: ' "$PUBSPEC")
VERSION=$(echo "$VERSION_LINE" | cut -d' ' -f2 | tr '+' 'b')

echo "Building sigdetect v$VERSION..."
flutter build apk --release --no-tree-shake-icons

# Ensure the release directory exists
mkdir -p "$APK_DIR"

# Standardize: Always take the fresh app-release.apk and rename it locally
# This fixes issues where Gradle renaming might be stale or Flutter builds to flutter-apk/
FRESH_APK="$FLUTTER_APK_DIR/app-release.apk"
TARGET_NAME="sigdetect-v$VERSION-rel.apk"
TARGET_PATH="$APK_DIR/$TARGET_NAME"

if [[ -f "$FRESH_APK" ]]; then
  cp "$FRESH_APK" "$TARGET_PATH"
  echo "Standardized fresh build to $TARGET_NAME"
fi

APK=$(find "$APK_DIR" -maxdepth 1 -name "sigdetect-v*-rel.apk" -print -quit)

if [[ -z "$APK" ]]; then
  echo "ERROR: No sigdetect APK found in $APK_DIR" >&2
  exit 1
fi

# --- Prune destination (Previous + New policy) ---
# We keep only the most recent existing file before copying the new one.
SEARCH_GLOB="sigdetect-v*-rel.apk"
shopt -s nullglob
dest_matches=("$DEST"/$SEARCH_GLOB)
shopt -u nullglob

if [[ ${#dest_matches[@]} -gt 1 ]]; then
  # Sort newest first, skip the first one (the current 'previous' build), delete the rest.
  sorted_dest_matches=$(ls -1t "${dest_matches[@]}")
  keep_first=true
  while IFS= read -r old; do
    [[ -n "$old" ]] || continue
    if $keep_first; then
      keep_first=false
      continue
    fi
    # Don't delete the file we are about to overwrite if it happens to be the same version
    if [[ "$(basename "$old")" == "$TARGET_NAME" ]]; then
       continue
    fi
    rm -f "$old"
    echo "Pruned old artifact: $(basename "$old")"
  done <<< "$sorted_dest_matches"
fi

cp "$APK" "$DEST/"
echo "Copied $(basename "$APK") to $DEST"
