#!/usr/bin/env bash
# One-time setup of the Janji Kampung Android UPLOAD KEY for Google Play.
#
#   bash tools/setup_upload_key.sh
#
# Creates (outside the project repo):
#   ~/.android-keys/janjikampung-upload.jks              RSA 2048 upload keystore (valid ~27 years)
#   ~/.android-keys/janjikampung-keystore.properties     signing config read by tools/export_play.sh
#   ~/.android-keys/janjikampung-upload-certificate.pem  public certificate
#   ~/.android-keys/README-BACKUP.txt                    restore instructions + fingerprints + passwords
#   ~/Documents/janjikampung-keystore-backup.zip         encrypted backup of the four files above
#
# The keystore password is generated randomly. The backup zip password is read from the
# BACKUP_PASSWORD environment variable, or prompted for (twice) if not set.
# Every future Janji Kampung release MUST be signed with this key: keep the backup somewhere safe.
set -euo pipefail

KDIR="$HOME/.android-keys"
KS="$KDIR/janjikampung-upload.jks"
PROPS="$KDIR/janjikampung-keystore.properties"
PEM="$KDIR/janjikampung-upload-certificate.pem"
BACKUP_ZIP="$HOME/Documents/janjikampung-keystore-backup.zip"
ALIAS="janjikampung-upload"

if [ -f "$KS" ]; then
  echo "Upload keystore already exists: $KS"
  echo "Nothing to do. (Restore from $BACKUP_ZIP if you are on a new machine.)"
  exit 0
fi
command -v keytool >/dev/null 2>&1 || { echo "keytool not found. Install a JDK (e.g. Temurin 21) first."; exit 1; }
command -v zip >/dev/null 2>&1 || { echo "zip not found."; exit 1; }

mkdir -p "$KDIR"
chmod 700 "$KDIR"

KPW="$(python3 -c "import secrets,string; a=string.ascii_letters+string.digits; print(''.join(secrets.choice(a) for _ in range(24)))")"

echo "Generating RSA 2048 upload keystore..."
keytool -genkeypair -keystore "$KS" -alias "$ALIAS" -keyalg RSA -keysize 2048 -validity 10000 \
  -storepass "$KPW" -keypass "$KPW" -dname "CN=Janji Kampung, O=Bag O Goat, C=MY" -deststoretype pkcs12
keytool -export -rfc -keystore "$KS" -storepass "$KPW" -alias "$ALIAS" -file "$PEM" >/dev/null

SHA1="$(keytool -list -v -keystore "$KS" -storepass "$KPW" -alias "$ALIAS" 2>/dev/null | grep 'SHA1:' | head -1 | sed 's/.*SHA1: //')"
SHA256="$(keytool -list -v -keystore "$KS" -storepass "$KPW" -alias "$ALIAS" 2>/dev/null | grep 'SHA256:' | head -1 | sed 's/.*SHA256: //')"

cat > "$PROPS" <<EOF
# Janji Kampung Android upload signing config (kept OUTSIDE the project repo)
storeFile=$KS
storePassword=$KPW
keyAlias=$ALIAS
keyPassword=$KPW
EOF
chmod 600 "$PROPS" "$KS"

cat > "$KDIR/README-BACKUP.txt" <<EOF
Janji Kampung — Android Upload Signing Key Backup
=================================================

CRITICAL: This is the UPLOAD KEY for the Google Play app "Janji Kampung"
(package: com.bagogoat.janjikampung). Every future update you publish MUST
be signed with this key. If you lose it, request an upload-key reset in
Play Console (takes a couple of days) before you can publish again.

Keep this backup in at least two safe places (password manager + encrypted cloud).

Files in this backup
--------------------
- janjikampung-upload.jks              The Java KeyStore holding the upload key.
- janjikampung-keystore.properties     Signing config used by tools/export_play.sh (paths + passwords).
- janjikampung-upload-certificate.pem  Public cert (upload in Play Console > App signing if asked).
- README-BACKUP.txt                    This file.

Key details
-----------
Keystore file : janjikampung-upload.jks
Key alias     : $ALIAS
Store password: $KPW
Key password  : $KPW   (same as store password)
Algorithm     : RSA 2048, PKCS12, validity ~27 years

Upload key SHA-1 (must match Play Console > App integrity > Upload key certificate):
$SHA1

Upload key SHA-256:
$SHA256

How to build a release on this or a new machine
-----------------------------------------------
1. Restore all files to ~/.android-keys/ (or point JANJIKAMPUNG_KEYSTORE_PROPS at the .properties file).
2. From the JanjiKampung project root run:
      tools/export_play.sh 1.0.0 1
   (versionName, versionCode). It exports signed .aab and .apk into releases/ and verifies them.
3. Upload the .aab in Google Play Console (Internal testing first, then promote to Production).
   See docs/PLAY_STORE_RELEASE.md in the project for the full Console checklist.

Signing is done with Godot's Android exporter using the GODOT_ANDROID_KEYSTORE_RELEASE_*
environment variables set by tools/export_play.sh; secrets are never written into project files.
EOF

if [ -z "${BACKUP_PASSWORD:-}" ]; then
  read -r -s -p "Choose a password for the encrypted keystore backup zip: " BACKUP_PASSWORD; echo
  read -r -s -p "Repeat it: " BP2; echo
  [ "$BACKUP_PASSWORD" = "$BP2" ] || { echo "Passwords do not match."; exit 1; }
fi
[ -n "${BACKUP_PASSWORD:-}" ] || { echo "Backup password is empty."; exit 1; }

( cd "$KDIR" && rm -f "$BACKUP_ZIP" && zip -j -P "$BACKUP_PASSWORD" "$BACKUP_ZIP" \
    README-BACKUP.txt janjikampung-upload.jks janjikampung-keystore.properties janjikampung-upload-certificate.pem >/dev/null )
if unzip -t "$BACKUP_ZIP" >/dev/null 2>&1; then echo "ERROR: backup is not encrypted"; exit 1; fi

echo
echo "Done."
echo "  Keystore : $KS"
echo "  Config   : $PROPS"
echo "  Backup   : $BACKUP_ZIP (encrypted with the password you chose)"
echo "  SHA-1    : $SHA1"
echo "  SHA-256  : $SHA256"
echo
echo "Keystore password (also written to $KDIR/README-BACKUP.txt inside the zip):"
echo "  $KPW"
echo
echo "Next: tools/export_play.sh 1.0.0 1"
