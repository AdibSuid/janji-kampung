# Resume Janji Kampung

**Checkpoint:** Version 1.0 implemented and verified on desktop (headless + windowed, Godot 4.7.2). Android debug APK exported, signed and verified. On-device Android testing is the only unfinished verification step (blocked: no device attached).

## Where things are

- **Entry scene:** `res://game/main.tscn` (single root `Node3D` + `game/main.gd`, which builds everything in code: `game/world/world.gd`, player, camera, vehicles, audio, HUD, dialogue, activity overlay, menus and panels).
- **Pure rules (unchanged starter):** `game/core/kampung_rules.gd`, tests `tests/test_rules.gd`.
- **Simulation core:** `game/core/game_data.gd`, `game_state.gd`, `save_system.gd`, `dialogue.gd`.
- **World & characters:** `game/world/{mesh_kit,world,human,player,camera_rig,vehicle_rig}.gd`.
- **UI:** `game/ui/{ui_kit,hud,dialogue_box,activity_overlay,menus}.gd`, `game/ui/panels/{modal_base,ledger_panel,bag_panel,map_canvas,map_panel,shop_panel,cargo_panel}.gd`.
- **Audio (synthesised):** `game/audio/audio_manager.gd`.
- **Tests:** `tests/test_rules.gd` (43), `tests/test_systems.gd` (352), `tests/test_integration.gd` (401, headless at fixed 60 fps), `tests/visual_tour.gd` (75 screenshots, windowed), `tests/perf_probe.gd` (windowed desktop FPS probe).
- **Build / Play release:** package `com.bagogoat.janjikampung`.
  - Debug: `builds/JanjiKampung-debug.apk` (signed with debug key, 28.7 MB, arm64-v8a, minSdk 24; SHA-256 `505842cd08f260571bdad058939d0e45ad621db3e1199854ae7006cea0ddb6c4`).
  - Release: `releases/janjikampung-v1.0.0-code1.aab` (26.9 MB; SHA-256 `7e9fd12b9ae1d4881ffb8e2f4e9c8829b3f03bf35d7704ac73c24fa91881ef5e`) and `releases/janjikampung-v1.0.0-code1.apk` (78.2 MB; SHA-256 `73bd55dffc0e779022173360e5cd9737d47ecdbbfc95b3669ef70af94ffc1793`), both signed with the upload key `CN=Janji Kampung` (SHA-1 `6A:E6:A5:01:AF:C9:2F:C1:2A:6D:13:6C:5D:57:71:F3:1E:DA:18:A8`).
  - Upload key (outside repo): `~/.android-keys/janjikampung-upload.jks`, `janjikampung-keystore.properties`, `janjikampung-upload-certificate.pem`, `README-BACKUP.txt`; encrypted backup `~/Documents/janjikampung-keystore-backup.zip`.
  - Build script: `tools/export_play.sh <versionName> <versionCode>`; key setup: `tools/setup_upload_key.sh`; Gradle template installed at `android/build/`.
  - Play listing: `store/listing/` (icon, feature graphic, 8 screenshots, ms-MY + en-US texts), `docs/privacy/index.html` (live: https://adibsuid.github.io/janji-kampung/privacy/), guide `docs/PLAY_STORE_RELEASE.md`.
  - Godot presets: `Android Debug`, `Android Release (Play Store)` (AAB), `Android Release (APK sideload)`.
- **Docs:** `README.md` (run / controls / test / export), `docs/TEST_REPORT.md`, `docs/ASSET_CREDITS.md`, `docs/PROGRESS.md`, `docs/screenshots/`.

## Last successful checks (2026-12-25)

```sh
godot --headless --path . --script tests/test_rules.gd                  # 43/43, exit 0
godot --headless --path . --script tests/test_systems.gd                # 352/352, exit 0
godot --headless --fixed-fps 60 --path . -s tests/test_integration.gd   # 401/401, exit 0
godot --path . --resolution 1280x720 -s tests/visual_tour.gd -- /tmp/jk_tour   # 75 PNGs, no script errors
godot --path . --resolution 1280x720 --disable-vsync -s tests/perf_probe.gd   # 530-675 FPS desktop, 87-180 draw calls
godot --headless --path . --export-debug "Android Debug" builds/JanjiKampung-debug.apk   # Signed; apksigner verify OK
```

Local toolchain notes (already configured): export templates in `~/Library/Application Support/Godot/export_templates/4.7.2.stable/`; Android SDK `/opt/homebrew/share/android-commandlinetools`; JDK Temurin 21; debug keystore `~/Library/Application Support/Godot/keystores/debug.keystore`; Godot editor settings (`editor_settings-4.7.tres`) point at these (backup `editor_settings-4.7.tres.bak-jk`).

## To resume on a new session

1. Run the three headless test commands above and confirm all pass and exit 0.
2. If anything fails, inspect the first `FAIL` line; rule tests must stay at 43/43.
3. Device work that remains: connect an authorised Android device, install `releases/janjikampung-v1.0.0-code1.apk` (release) or the debug APK, run the first-trip route (deliver / accepted-no-catch / never-volunteered / friend-only) with sleep + app-kill reload, day-21 early sleep → day 22, and record device model, renderer and rain/harvest/kenduri FPS in `docs/TEST_REPORT.md`.
4. Google Play upload (manual, Play Console): follow `docs/PLAY_STORE_RELEASE.md` — create the app, fill App content, upload `releases/janjikampung-v1.0.0-code1.aab` to Internal testing, compare the upload-key fingerprints, test, promote to Production. Host `docs/privacy/index.html` (live: https://adibsuid.github.io/janji-kampung/privacy/) at a public URL first.
5. If you change code, re-run tests, refresh `tests/visual_tour.gd` screenshots if UI changed, bump the version and run `tools/export_play.sh <versionName> <versionCode>` (versionCode must increase for every Play upload).

## Known issues / notes

- No Android device or emulator is available here, so install/launch/gameplay/FPS on hardware are unverified (see `docs/TEST_REPORT.md` §4–5).
- Headless integration runs with `--fixed-fps 60`; the clock ticks one game minute per 60 simulated frames.
- Tests use `user://test_*` save prefixes and never touch the real slot `user://janji_kampung_save.json`.
- `tests/visual_tour.gd` and `tests/perf_probe.gd` set `scene.disable_focus_pause = true` so macOS focus events don't pause the automated tour; normal play pauses on focus loss/background as designed.
- Next optional task (not required for 1.0): on-device verification, then C-scope expansions listed in `docs/GAME_DESIGN.md` §9.3.
