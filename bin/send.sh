#!/usr/bin/env bash
set -euo pipefail

# sigdetect send script
# Builds the release APK and copies it to a distribution directory.
# Maintains a 'Previous + New' artifact policy.
#
# WHY THE DESTINATION IS A VARIABLE: this script used to hardcode one machine's
# home directory, which is meaningless to anyone else and publishes the operator's
# local paths in a public repository. The destination now comes from the
# environment, with a sensible default per platform.

APK_DIR="build/app/outputs/apk/release"
FLUTTER_APK_DIR="build/app/outputs/flutter-apk"
PUBSPEC="pubspec.yaml"

# SIGDETECT_DEST — where the built artifact is copied.
#   macOS/Linux: a directory, e.g. ~/Downloads/sigdetect
#   Windows (Git Bash): a Windows path, e.g. C:/Users/you/Downloads/sigdetect
if [[ -n "${SIGDETECT_DEST:-}" ]]; then
  DEST="$SIGDETECT_DEST"
elif [[ "$OSTYPE" == "darwin"* ]]; then
  DEST="$HOME/Downloads/sigdetect"
else
  DEST="$HOME/Downloads/sigdetect"
fi

if [[ ! -d "$(dirname "$DEST")" ]]; then
  echo "ERROR: parent of \$SIGDETECT_DEST does not exist: $(dirname "$DEST")" >&2
  echo "  Set SIGDETECT_DEST to the directory the APK should be copied to." >&2
  exit 1
fi

mkdir -p "$DEST"

# Build number sync handled by agent before calling this,
# but we'll check pubspec for naming.
VERSION_LINE=$(grep '^version: ' "$PUBSPEC")
VERSION=$(echo "$VERSION_LINE" | cut -d' ' -f2 | tr '+' 'b')

echo "Building sigdetect v$VERSION..."
# WHY no --no-tree-shake-icons: that flag keeps the icon font whole, which makes
# a LARGER binary for the SAME version code — so the artifact this script drops
# next to the published one differed from it while claiming the same build.
# One build, one binary, wherever it lands.
flutter build apk --release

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

# --- The Play upload bundle ---
#
# WHY the second artifact: Google Play takes an app bundle, not an APK. The
# bundle carries the same build (same versionCode, same package id), so the two
# are the same app — but only the bundle can be uploaded. Leaving it out means
# the one file the submission needs is the one file not in the folder.
#
# The name carries "-play-" so the upload artifact is unmistakable in a folder
# that also holds the installable one. It is not signed with the upload key by
# this script: Gradle signs the bundle with it when the bundle is built.
BUNDLE="build/app/outputs/bundle/release/app-release.aab"
if [[ -f "$BUNDLE" ]]; then
  BUNDLE_TARGET="sigdetect-v$VERSION-play.aab"
  cp "$BUNDLE" "$DEST/$BUNDLE_TARGET"
  echo "Copied $BUNDLE_TARGET to $DEST"
else
  echo "NOTE: $BUNDLE not found — build it with 'flutter build appbundle --release'" >&2
fi
