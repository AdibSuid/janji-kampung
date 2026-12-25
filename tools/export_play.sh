#!/usr/bin/env bash
# Build verified, upload-key-signed Janji Kampung release artifacts for Google Play.
#
#   tools/export_play.sh [versionName] [versionCode]
#   tools/export_play.sh 1.0.0 1
#
# Reads the upload key from ~/.android-keys/janjikampung-keystore.properties
# (override with JANJIKAMPUNG_KEYSTORE_PROPS=/path/to/file). Secrets stay outside the repo:
# they are passed to Godot only through GODOT_ANDROID_KEYSTORE_RELEASE_* environment variables.
#
# Outputs:
#   releases/janjikampung-v<versionName>-code<versionCode>.aab   upload this to Play Console
#   releases/janjikampung-v<versionName>-code<versionCode>.apk   same release build, sideload/testing use
# export_presets.cfg is restored to its committed version numbers after the build.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION_NAME="${1:-1.0.0}"
VERSION_CODE="${2:-1}"
PROPS="${JANJIKAMPUNG_KEYSTORE_PROPS:-$HOME/.android-keys/janjikampung-keystore.properties}"
GODOT="${GODOT_BIN:-godot}"

if [ ! -f "$PROPS" ]; then
  echo "Missing signing config: $PROPS"
  echo "Run tools/setup_upload_key.sh once, or restore your keystore backup to ~/.android-keys/."
  exit 1
fi
get() { grep -E "^$1=" "$PROPS" | head -1 | cut -d= -f2- ; }
KS="$(get storeFile)"
KALIAS="$(get keyAlias)"
KPASS="$(get storePassword)"
[ -f "$KS" ] || { echo "Keystore not found: $KS"; exit 1; }
[ -n "$KS" ] && [ -n "$KALIAS" ] && [ -n "$KPASS" ] || { echo "Signing config $PROPS is incomplete"; exit 1; }

if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/keytool" ]; then
  KEYTOOL="$JAVA_HOME/bin/keytool"; JARSIGNER="$JAVA_HOME/bin/jarsigner"
else
  JH="$(/usr/libexec/java_home 2>/dev/null || true)"
  KEYTOOL="${JH:+$JH/bin/}keytool"; JARSIGNER="${JH:+$JH/bin/}jarsigner"
  command -v "$KEYTOOL" >/dev/null 2>&1 || KEYTOOL=keytool
  command -v "$JARSIGNER" >/dev/null 2>&1 || JARSIGNER=jarsigner
fi

export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KS"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$KALIAS"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KPASS"

# Gradle needs a JDK. Prefer JAVA_HOME if already set, otherwise ask macOS for the installed JDK.
if [ -z "${JAVA_HOME:-}" ]; then
  JH_DETECTED="$(/usr/libexec/java_home 2>/dev/null || true)"
  if [ -n "$JH_DETECTED" ]; then
    export JAVA_HOME="$JH_DETECTED"
    export PATH="$JAVA_HOME/bin:$PATH"
  fi
fi
# Godot's editor settings already point at the Android SDK; mirror it for Gradle if unset.
if [ -z "${ANDROID_HOME:-}" ] && [ -d "/opt/homebrew/share/android-commandlinetools" ]; then
  export ANDROID_HOME="/opt/homebrew/share/android-commandlinetools"
  export ANDROID_SDK_ROOT="$ANDROID_HOME"
fi

mkdir -p "$ROOT/releases"
NAME="janjikampung-v${VERSION_NAME}-code${VERSION_CODE}"
AAB="$ROOT/releases/$NAME.aab"
APK="$ROOT/releases/$NAME.apk"
PRESET="$ROOT/export_presets.cfg"
PRESET_BAK="$(mktemp)"
cp "$PRESET" "$PRESET_BAK"
restore_preset() { cp "$PRESET_BAK" "$PRESET"; rm -f "$PRESET_BAK"; }
trap restore_preset EXIT

python3 - "$PRESET" "$VERSION_NAME" "$VERSION_CODE" <<'PY'
import re, sys
path, name, code = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(path).read()
# Update version/code inside the two release presets only (Android Release sections).
out = []
section = ""
for line in s.splitlines(keepends=True):
    m = re.match(r'^\[(.+?)\]\s*$', line.strip())
    if m:
        section = line.strip()
    if section.startswith("[preset.") or "name=\"Android Release" in line:
        pass
    out.append(line)
s = "".join(out)
# Split by preset sections and patch release presets by their name= line.
parts = re.split(r'(?=\n\[preset\.)', s)
for i, part in enumerate(parts):
    if 'name="Android Release' in part:
        part = re.sub(r'(?m)^version/code=.*$', 'version/code=%s' % code, part)
        part = re.sub(r'(?m)^version/name=.*$', 'version/name="%s"' % name, part)
        parts[i] = part
open(path, "w").write("".join(parts))
PY

echo "== Importing project (ensures resources are up to date)"
"$GODOT" --headless --path "$ROOT" --import >/dev/null 2>&1 || true

echo "== Exporting signed AAB -> $AAB"
"$GODOT" --headless --path "$ROOT" --export-release "Android Release (Play Store)" "$AAB" >/tmp/jk_export_aab.log 2>&1 || { echo "AAB export failed:"; tail -25 /tmp/jk_export_aab.log; exit 1; }
[ -s "$AAB" ] || { echo "AAB not produced"; tail -25 /tmp/jk_export_aab.log; exit 1; }

echo "== Exporting signed release APK -> $APK"
"$GODOT" --headless --path "$ROOT" --export-release "Android Release (APK sideload)" "$APK" >/tmp/jk_export_apk.log 2>&1 || { echo "APK export failed:"; tail -25 /tmp/jk_export_apk.log; exit 1; }
[ -s "$APK" ] || { echo "APK not produced"; tail -25 /tmp/jk_export_apk.log; exit 1; }

echo "== Verifying AAB signature"
"$JARSIGNER" -verify "$AAB" >/dev/null 2>&1 && echo "AAB signature: VERIFIED" || { echo "AAB signature verification FAILED"; exit 1; }
"$KEYTOOL" -printcert -jarfile "$AAB" 2>/dev/null | grep -E "Owner:|SHA1:|SHA256:" | sed 's/^/  /' | head -4

echo "== Verifying APK signature"
BT="$(ls -d /opt/homebrew/share/android-commandlinetools/build-tools/* 2>/dev/null | sort -V | tail -1 || true)"
if [ -n "$BT" ] && [ -x "$BT/apksigner" ]; then
  "$BT/apksigner" verify "$APK" && echo "APK signature: VERIFIED (apksigner)"
else
  "$JARSIGNER" -verify "$APK" >/dev/null 2>&1 && echo "APK signature: VERIFIED (jarsigner)"
fi

echo "== Artifact summary"
ls -la "$AAB" "$APK"
echo "AAB SHA-256: $(shasum -a 256 "$AAB" | cut -d' ' -f1)"
echo "APK SHA-256: $(shasum -a 256 "$APK" | cut -d' ' -f1)"
echo "Done. Upload $AAB in Google Play Console (see docs/PLAY_STORE_RELEASE.md)."
