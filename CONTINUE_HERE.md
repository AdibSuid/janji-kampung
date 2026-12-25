# Resume Janji Kampung

> For the current work see UPGRADE_CONTINUE.md in the project root and docs/UPGRADE_PROGRESS.md. The previous milestones below are historical. Keep all builds local.

**Checkpoint:** Version 1.0 implemented and verified on desktop (headless + windowed, Godot 4.7.2). Android debug APK exported, signed and verified. On-device Android testing is the only unfinished verification step (blocked: no device attached).

## Where things are

- **Entry scene:** `res://game/main.tscn` (single root `Node3D` + `game/main.gd`, which builds everything in code: `game/world/world.gd`, player, camera, vehicles, audio, HUD, dialogue, activity overlay, menus and panels).
- **Pure rules (unchanged starter):** `game/core/kampung_rules.gd`, tests `tests/test_rules.gd`.
- **Simulation core:** `game/core/game_data.gd`, `game_state.gd`, `save_system.gd`, `dialogue.gd`.
- **World & characters:** `game/world/{mesh_kit,world,human,player,camera_rig,vehicle_rig}.gd`.
- **UI:** `game/ui/{ui_kit,hud,dialogue_box,activity_overlay,menus}.gd`, `game/ui/panels/{modal_base,ledger_panel,bag_panel,map_canvas,map_panel,shop_panel,cargo_panel}.gd`.
- **Audio (synthesised):** `game/audio/audio_manager.gd`.
- **Tests:** `tests/test_rules.gd` (43), `tests/test_systems.gd` (352), `tests/test_integration.gd` (480, headless at fixed 60 fps), `tests/visual_tour.gd` (75 screenshots, windowed), `tests/perf_probe.gd` (windowed desktop FPS probe).
- **Build / Play release:** package `com.bagogoat.janjikampung`.
  - Debug: `builds/JanjiKampung-debug.apk` (signed with debug key, 27.4 MB, arm64-v8a, minSdk 24, v1.0.1 code 2; SHA-256 `ef9b59f9e4d0263927b806bfe3a7a98b519ebbd36960ddc066d79ed9e5a85e40`).
  - Release **v1.0.1 (code 2, launch-crash hotfix)**: `releases/janjikampung-v1.0.1-code2.aab` (26 869 177 B; SHA-256 `ea27f01723e78af4d62a36c621be769f2be11fe72c6cdf493db291eff5d8fb41`) and `releases/janjikampung-v1.0.1-code2.apk` (78 224 792 B; SHA-256 `dda9161f2fb3e9a90cbe506fdc848772742c2959aa3baeb9afd83334ed5911e8`), both signed with the upload key `CN=Janji Kampung` (SHA-1 `6A:E6:A5:01:AF:C9:2F:C1:2A:6D:13:6C:5D:57:71:F3:1E:DA:18:A8`). v1.0.0 (code 1) was uploaded to Closed testing but closed itself after a few seconds on Android (looping WAV `loop_end == frames` → SIGSEGV in the AudioTrack thread; fixed by `loop_end = frames - 1`, see `docs/TEST_REPORT.md` §4.2) — do not promote code 1.
  - Upload key (outside repo): `~/.android-keys/janjikampung-upload.jks`, `janjikampung-keystore.properties`, `janjikampung-upload-certificate.pem`, `README-BACKUP.txt`; encrypted backup `~/Documents/janjikampung-keystore-backup.zip`.
  - Build script: `tools/export_play.sh <versionName> <versionCode>`; key setup: `tools/setup_upload_key.sh`; Gradle template installed at `android/build/`.
  - Play listing: `store/listing/` (icon, feature graphic, 8 screenshots, ms-MY + en-US texts), `docs/privacy/index.html` (live: https://adibsuid.github.io/janji-kampung/privacy/), guide `docs/PLAY_STORE_RELEASE.md`.
  - Godot presets: `Android Debug`, `Android Release (Play Store)` (AAB), `Android Release (APK sideload)`.
- **Docs:** `README.md` (run / controls / test / export), `docs/TEST_REPORT.md`, `docs/ASSET_CREDITS.md`, `docs/PROGRESS.md`, `docs/screenshots/`.

## Last successful checks (2026-12-25)

```sh
godot --headless --path . --script tests/test_rules.gd                  # 43/43, exit 0
godot --headless --path . --script tests/test_systems.gd                # 352/352, exit 0
godot --headless --fixed-fps 60 --path . -s tests/test_integration.gd   # 480/480, exit 0
godot --path . --resolution 1280x720 -s tests/visual_tour.gd -- /tmp/jk_tour   # 75 PNGs, no script errors
godot --path . --resolution 1280x720 --disable-vsync -s tests/perf_probe.gd   # 530-675 FPS desktop, 87-180 draw calls
godot --headless --path . --export-debug "Android Debug" builds/JanjiKampung-debug.apk   # Signed; apksigner verify OK
```

Local toolchain notes (already configured): export templates in `~/Library/Application Support/Godot/export_templates/4.7.2.stable/`; Android SDK `/opt/homebrew/share/android-commandlinetools`; JDK Temurin 21; debug keystore `~/Library/Application Support/Godot/keystores/debug.keystore`; Godot editor settings (`editor_settings-4.7.tres`) point at these (backup `editor_settings-4.7.tres.bak-jk`).

## To resume on a new session

1. Run the three headless test commands above and confirm all pass and exit 0.
2. If anything fails, inspect the first `FAIL` line; rule tests must stay at 43/43.
3. Device work that remains: upload `releases/janjikampung-v1.0.1-code2.aab` to the Closed/Internal testing track (replaces 1.0.0 code 1), install on the phone, confirm it no longer closes after launch, run the first-trip route (deliver / accepted-no-catch / never-volunteered / friend-only) with sleep + app-kill reload, day-21 early sleep → day 22, check Back/edge swipes do not exit the app, and record device model, renderer and rain/harvest/kenduri FPS in `docs/TEST_REPORT.md`.
4. Google Play upload (manual, Play Console): follow `docs/PLAY_STORE_RELEASE.md` — create the app, fill App content, upload `releases/janjikampung-v1.0.0-code1.aab` to Internal testing, compare the upload-key fingerprints, test, promote to Production. Host `docs/privacy/index.html` (live: https://adibsuid.github.io/janji-kampung/privacy/) at a public URL first.
5. If you change code, re-run tests, refresh `tests/visual_tour.gd` screenshots if UI changed, bump the version and run `tools/export_play.sh <versionName> <versionCode>` (versionCode must increase for every Play upload).

## Known issues / notes

- No physical Android device is available here, so gameplay/touch/FPS on hardware are unverified. An Android 15 arm64 emulator (AVD `jk_phone`, in `~/.android/avd/`) was used to reproduce and verify the v1.0.1 launch crash and Back-key behaviour; note the emulator cannot present Godot's Vulkan frames on this Mac (black screen), so it is only useful for process/crash/lifecycle checks.
- Headless integration runs with `--fixed-fps 60`; the clock ticks one game minute per 60 simulated frames.
- Tests use `user://test_*` save prefixes and never touch the real slot `user://janji_kampung_save.json`.
- `tests/visual_tour.gd` and `tests/perf_probe.gd` set `scene.disable_focus_pause = true` so macOS focus events don't pause the automated tour; normal play pauses on focus loss/background as designed.
- Next optional task (not required for 1.0): on-device verification, then C-scope expansions listed in `docs/GAME_DESIGN.md` §9.3.
