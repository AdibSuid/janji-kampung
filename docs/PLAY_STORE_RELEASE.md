# Publishing Janji Kampung to Google Play

This mirrors how AskDoc was released: a release **AAB signed with an upload key kept outside the repo**, an encrypted key backup in `~/Documents`, verified release artifacts, and a **manual upload in Play Console** (there are no Play Developer API credentials on this machine, so nothing is uploaded automatically).

Everything except the Console upload is prepared in this repository.

## 0. What is already prepared

| Item | Location |
| --- | --- |
| Permanent app ID (package) | `com.bagogoat.janjikampung` (same convention as AskDoc's `com.bagogoat.askdoc`) |
| App name | **Janji Kampung** |
| Version | **`1.0.1` · versionCode `2`** (launch-crash hotfix; supersedes 1.0.0 / code 1) · minSdk 29 (Gradle release build) · targetSdk 36 · arm64-v8a · no INTERNET permission · not debuggable |
| Release export presets | `export_presets.cfg` → **Android Release (Play Store)** (AAB) and **Android Release (APK sideload)** (APK). Keystore fields are intentionally empty; secrets are supplied through environment variables by the build script. |
| Signed release artifacts | `releases/janjikampung-v1.0.1-code2.aab` (26 869 177 bytes, SHA-256 `ea27f01723e78af4d62a36c621be769f2be11fe72c6cdf493db291eff5d8fb41`) — **upload this**; `releases/janjikampung-v1.0.1-code2.apk` (78 224 792 bytes, SHA-256 `dda9161f2fb3e9a90cbe506fdc848772742c2959aa3baeb9afd83334ed5911e8`) for sideload/testing. Both verified with `jarsigner` / `apksigner`. v1.0.0 (code 1) in `releases/` is superseded — it closed itself after a few seconds on Android |
| Upload key fingerprints | SHA-1 `6A:E6:A5:01:AF:C9:2F:C1:2A:6D:13:6C:5D:57:71:F3:1E:DA:18:A8` · SHA-256 `D3:C6:DD:CD:00:B1:76:2A:D0:22:71:63:D1:11:C3:5A:05:D0:F2:B7:E8:F9:18:C1:72:1B:39:B2:51:49:EE:40` (owner `CN=Janji Kampung, O=Bag O Goat, C=MY`) |
| Upload key (outside repo) | `~/.android-keys/janjikampung-upload.jks` + `janjikampung-keystore.properties` + `janjikampung-upload-certificate.pem` + `README-BACKUP.txt` |
| Encrypted key backup | `~/Documents/janjikampung-keystore-backup.zip` (password chosen at creation — keep it in your password manager) |
| Build one command | `tools/export_play.sh 1.0.1 2` (uses Godot's Gradle build; the Android build template is installed in-project at `android/build/` with `android/.build_version` = `4.7.2.stable`, and `android_source.zip` sits in the export-templates folder) — run from the project root with `JAVA_HOME` and `ANDROID_HOME` set (the script detects both) |
| One-time key setup | Done on 2026-12-25 with `bash tools/setup_upload_key.sh`; run it again only on a new machine after restoring the backup |
| Store graphics | `store/listing/icon_512.png` (512×512), `store/listing/feature_graphic_1024x500.png`, `store/listing/screenshots/phone/*.png` (8 × 1280×720 real captures) |
| Listing text | `store/listing/text/ms-MY/` (primary, Malay) and `en-US/`: `title.txt`, `short_description.txt`, `full_description.txt`, `release_notes_1.0.0.txt`, `release_notes_1.0.1.txt` |
| Privacy policy | `docs/privacy/index.html`, published by GitHub Pages at **https://adibsuid.github.io/janji-kampung/privacy/** + `docs/PRIVACY_POLICY.md` |
| Source repository | https://github.com/AdibSuid/janji-kampung (public). `releases/`, `builds/`, `android/build/`, `.godot/` are git-ignored; the v1.0.0 and v1.0.1 AAB/APK are attached to GitHub Releases `v1.0.0` and `v1.0.1` |

> **Permanent decision:** the package name `com.bagogoat.janjikampung` is baked into the AAB. Once the first AAB is uploaded it can never change. If you prefer another ID (for example `my.kampung.janjikampung` or `com.bagogoat.janjikampung.game`), say so **before the first upload**; it is a one-line change in `export_presets.cfg` plus a rebuild. (The older debug APK that used `my.kampung.janjikampung` was replaced and is only a debug artifact.)

## Release facts — v1.1.0 (code 3), built 2026-12-26 (current)

Production release carrying the full Phase 8 upgrade (new environments, cast, animation, fishing, neighbours, transport/field work, audio, mobile UI). Built from the upgraded working tree after all 944 regression checks passed. Signed with the same upload key as 1.0.0/1.0.1 — no new key.

| Field | Value |
| --- | --- |
| Package / version | `com.bagogoat.janjikampung` · **1.1.0 (code 3)** |
| AAB | `releases/janjikampung-v1.1.0-code3.aab` · 28 367 363 bytes · SHA-256 `c351d2f9d33d258a5ccace621d0ce3f0a7627d45271035ed7ed1d430efdd7533` — **upload this** |
| Release APK (sideload) | `releases/janjikampung-v1.1.0-code3.apk` · 79 711 237 bytes · SHA-256 `d0b2e8cb06ddae023308aab11d9544c9188b881a91733bc4cdd1bf78c9e58184` |
| AAB manifest | package `com.bagogoat.janjikampung` · versionCode 3 · versionName 1.1.0 · minSdk 29 · targetSdk 36 · arm64-v8a |
| APK manifest | versionCode 3 · versionName 1.1.0 · minSdk 29 · targetSdk 36 · compileSdk 36 · arm64-v8a · label "Janji Kampung" · not debuggable · no permissions |
| Signatures | AAB VERIFIED (jarsigner); APK VERIFIED (apksigner, v2 scheme). Both owner `CN=Janji Kampung, O=Bag O Goat, C=MY`, SHA-256 `D3:C6:DD:CD:00:B1:76:2A:D0:22:71:63:D1:11:C3:5A:05:D0:F2:B7:E8:F9:18:C1:72:1B:39:B2:51:49:EE:40` |
| bundletool | 1.18.3 `validate` OK (base module); `build-apks --mode=universal` produced a signed, VERIFIED universal.apk (versionCode 3 / 1.1.0) |
| Device smoke test | Installed on Android 15 arm64 emulator: launched, rendered title (Vulkan→OpenGL fallback, emulator has no Vulkan ICD), New Game entered live gameplay, no crash / SIGSEGV / SCRIPT ERROR. Captures docs/upgrade/phone3/release_v110_*.png. Test package uninstalled afterwards. |
| Build command | `tools/export_play.sh 1.1.0 3` — NOTE: its Python version-patcher did not update the preset (version lines live in the `[preset.N.options]` block); the build was produced by setting `version/code=3` / `version/name="1.1.0"` in export_presets.cfg, running `godot --export-release` for both presets, then restoring the committed numbers. Fix the patcher before relying on the one-command path. |

Version code 3 was the next unused code after 1 and 2; if Play Console already shows a code 3, use the next free code and rename the files to match.

> The preset bump for the build is transient; export_presets.cfg is committed at code 2 / 1.0.1. Keystore fields in the preset remain blank; signing came from `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars populated from `~/.android-keys/janjikampung-keystore.properties`.

## Release facts — v1.0.1 (code 2), built 2026-12-25 (superseded)

| Field | Value |
| --- | --- |
| Package / version | `com.bagogoat.janjikampung` · **1.0.1 (code 2)** |
| AAB | 26 869 177 bytes · SHA-256 `ea27f01723e78af4d62a36c621be769f2be11fe72c6cdf493db291eff5d8fb41` |
| Release APK (sideload) | 78 224 792 bytes · SHA-256 `dda9161f2fb3e9a90cbe506fdc848772742c2959aa3baeb9afd83334ed5911e8` |
| Release APK manifest | minSdk 29 · targetSdk 36 · compileSdk 36 · arm64-v8a · label "Janji Kampung" · not debuggable · no permissions |
| Upload key certificate | `CN=Janji Kampung, O=Bag O Goat, C=MY` · SHA-1 `6A:E6:A5:01:AF:C9:2F:C1:2A:6D:13:6C:5D:57:71:F3:1E:DA:18:A8` · SHA-256 `D3:C6:DD:CD:00:B1:76:2A:D0:22:71:63:D1:11:C3:5A:05:D0:F2:B7:E8:F9:18:C1:72:1B:39:B2:51:49:EE:40` |
| Keystore files | `~/.android-keys/janjikampung-upload.jks`, `janjikampung-keystore.properties`, `janjikampung-upload-certificate.pem`, `README-BACKUP.txt` (contains the keystore password) |
| Encrypted backup | `~/Documents/janjikampung-keystore-backup.zip` (4 files, password-protected; the zip password is not stored in the project) |

### What changed in 1.0.1 (vs the broken 1.0.0 in Closed testing)

- **Fixed the launch crash**: looping audio streams had `AudioStreamWAV.loop_end` equal to the sample count; Godot 4.7.2's Android mixer reads past the buffer there and crashes (`SIGSEGV` in the AudioTrack thread, upstream `godotengine/godot#126555`). Loop end is now `frames - 1`.
- **Back button / gesture no longer closes the app**: `quit_on_go_back=false` + in-game Back handling (closes panels, acts as *Batal* in activities, returns through menus, opens pause in free play unless it was an accidental edge swipe).
- Action buttons, **Batal** and the title menu card moved inward from the screen edges.
- Verified on an Android 15 arm64 emulator: release APK alive 60+ s with zero crashes and survived repeated Back and edge-swipe input (v1.0.0 crashed in ~2 s every launch).

### Superseded — v1.0.0 (code 1), built 2026-12-25 18:00

| Field | Value |
| --- | --- |
| AAB | 26 867 202 bytes · SHA-256 `7e9fd12b9ae1d4881ffb8e2f4e9c8829b3f03bf35d7704ac73c24fa91881ef5e` |
| Release APK | 78 222 812 bytes · SHA-256 `73bd55dffc0e779022173360e5cd9737d47ecdbbfc95b3669ef70af94ffc1793` |

Do not promote code 1 to production.

> A Gradle release build defaults to **minSdk 29 (Android 10)** in Godot 4.7; the debug APK (prebuilt template) reports minSdk 24. Both target SDK 36.

## 1. Before uploading (one-time, ~15 minutes in Play Console)

1. Open <https://play.google.com/console> under the **same developer account** you used for AskDoc.
2. **Create app**:
   - App name: `Janji Kampung`
   - Default language: **Malay (Malaysia)** (add English (United States) later as an additional listing if you like)
   - App or game: **Game** · Free or paid: **Free**
   - Accept the developer programme declarations.
3. **Set up your app** (left menu → Dashboard tasks):
   - **App access**: *All functionality in my app is available without restrictions* (no login).
   - **Ads**: *No, my app does not contain ads.*
   - **Content ratings**: fill the IARC questionnaire — category **Game**; answer **No** to violence, sexuality, language, controlled substances, gambling, user interaction, location sharing, digital purchases and ads. Expected outcome: everyone / PEGI 3–7 type rating.
   - **Target audience**: **13+** (or 18+ — either avoids the Families policy requirements; the game has no ads, purchases or data collection). You do **not** want the app labelled as child-directed.
   - **Data safety**: *No, my app does not collect or share any user data*; data types: none; encrypted in transit: not applicable; deletion request: not applicable. (Matches the privacy policy and the manifest, which declares no permissions.)
   - **Government app / Financial features / Health**: No.
   - **Privacy policy**: paste the public URL where you hosted `store/privacy_policy.html` (already live at **https://adibsuid.github.io/janji-kampung/privacy/** — served from `docs/privacy/index.html` via GitHub Pages, `main` / `/docs`). Play requires this link.
4. **Store listing** (Grow → Store presence → Main store listing):
   - App name: `Janji Kampung`
   - Short description (≤80): copy `store/listing/text/ms-MY/short_description.txt`
   - Full description (≤4000): copy `store/listing/text/ms-MY/full_description.txt`
   - App icon: `store/listing/icon_512.png`
   - Feature graphic: `store/listing/feature_graphic_1024x500.png`
   - Phone screenshots: upload the 8 files in `store/listing/screenshots/phone/` (1280×720, 16:9)
   - Optional: add the `en-US` texts as a second translated listing.
   - Category: **Games → Simulation**; tags: simulation, life, offline story.

## 2. Upload the AAB (Internal testing first — same as AskDoc)

1. **Test and release → Testing → Internal testing → Create new release**.
2. If prompted about **Play App Signing**, accept it (Google manages the app signing key; this keystore is your **upload key**).
3. Upload `releases/janjikampung-v1.0.1-code2.aab` (if you already have code 1 in Closed/Internal testing from before, create a **new release** in the same track — Play will show "2 (1.0.1)" replacing "1 (1.0.0)").
4. Play Console shows the **upload key certificate** fingerprints. Confirm they match the ones printed by `tools/export_play.sh` (also stored in `~/.android-keys/README-BACKUP.txt`):
   - SHA-1 `6A:E6:A5:01:AF:C9:2F:C1:2A:6D:13:6C:5D:57:71:F3:1E:DA:18:A8` and SHA-256 `D3:C6:DD:CD:00:B1:76:2A:D0:22:71:63:D1:11:C3:5A:05:D0:F2:B7:E8:F9:18:C1:72:1B:39:B2:51:49:EE:40` (also in `~/.android-keys/README-BACKUP.txt`).
5. Release name: `1.0.1 (code 2)`; release notes: copy `store/listing/text/ms-MY/release_notes_1.0.1.txt` (and `en-US` if you added an English listing).
6. **Save → Review release → Start rollout to Internal testing**, add your own email as a tester, and install from the opt-in link on your device.
7. Run the device acceptance checks from `docs/TEST_REPORT.md` §4 (first-trip four outcomes, sleep/reload, day-21 early sleep, day-22 free play, background/kill save recovery, FPS on rain / harvest / kenduri) and record the device model, renderer and FPS there.

## 3. Promote to Production

1. **Production → Create new release** (or **Promote** from Internal testing).
2. Confirm the AAB `janjikampung-v1.0.1-code2.aab` is attached, release notes filled, countries/regions selected.
3. **Send for review**. The first review of a new app usually takes a few days. (If your Play account is a newer *personal* account without production access yet, Play requires a closed test with at least 12 testers for 14 continuous days first — the same rule that applied when AskDoc went live; your account already has production access from AskDoc, so this normally does not apply to the same account.)

## 4. Later updates

```sh
# In the JanjiKampung project root:
tools/export_play.sh 1.0.2 3      # versionName, versionCode  (versionCode MUST increase every upload)
# -> releases/janjikampung-v1.0.2-code3.aab  (upload this in Play Console > Production > Create new release)
```

- Always increase `versionCode` (2, 3, …). Never reuse a code, and never upload a build signed with a different key.
- If `~/.android-keys/` is missing on a new machine, restore the four files from `~/Documents/janjikampung-keystore-backup.zip` (or point `JANJIKAMPUNG_KEYSTORE_PROPS` at the restored `.properties`).

## 5. What was done for AskDoc vs. here

| AskDoc (Capacitor / Gradle) | Janji Kampung (Godot) |
| --- | --- |
| `./gradlew clean bundleRelease` produced `app-release.aab` | `tools/export_play.sh <ver> <code>` runs Godot's Gradle export (Android build template installed in `android/build/`): `godot --export-release "Android Release (Play Store)"` produces the Gradle App Bundle `.aab` and `"Android Release (APK sideload)"` the release-signed `.apk`. (Godot's prebuilt template can only produce APKs; AAB needs Gradle.) |
| Signing config read from `~/.android-keys/askdoc-keystore.properties` | Same pattern: `~/.android-keys/janjikampung-keystore.properties`, read by the script and passed to Godot via `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars |
| `keytool` RSA 2048 upload key, `zip -e` encrypted backup in `~/Documents` | Same: `janjikampung-upload.jks`, `~/Documents/janjikampung-keystore-backup.zip` |
| Artifacts copied to `releases/` as `askdoc-v<ver>-code<code>.aab/.apk` | `releases/janjikampung-v<ver>-code<code>.aab/.apk` |
| Icon 512 + listing text files | `store/listing/icon_512.png`, `feature_graphic_1024x500.png`, screenshots, `text/ms-MY` + `text/en-US`, privacy policy HTML |
| Manual upload in Play Console + promote | Same (no Play API credentials exist in this environment) |

## 6. Do not commit / share

- `~/.android-keys/*` and `~/Documents/janjikampung-keystore-backup.zip` never go into the project or git.
- `export_presets.cfg` contains no passwords; keystore fields are blank on purpose.
- If you ever paste console output publicly, hide the keystore password from `README-BACKUP.txt`.
