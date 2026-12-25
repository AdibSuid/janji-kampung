# Janji Kampung 1.0 — Test report

Date: 2026-12-25 · Engine: Godot 4.7.2.stable.official.ed1daf0bf · Machine: macOS 27.3, Apple M5 Pro (arm64)
Results below are kept separate: **headless automated** vs **windowed desktop** vs **Android**.

## 1. Environment inspection (recorded)

| Item | Found |
| --- | --- |
| Godot executable | `/usr/local/bin/godot` → `/Applications/Godot.app/Contents/MacOS/Godot`, version 4.7.2.stable |
| Project | `project.godot` created in this folder (Mobile renderer, 1280×720 canvas `canvas_items`/`expand`, sensor landscape, no autoloads), `game/main.tscn` main scene |
| Export templates | Initially absent. Official `Godot_v4.7.2-stable_export_templates.tpz` downloaded to `/tmp/godot_tpl_472`; `version.txt`, `android_debug.apk`, `android_release.apk` installed to `~/Library/Application Support/Godot/export_templates/4.7.2.stable/` |
| Android SDK | `/opt/homebrew/share/android-commandlinetools` (build-tools 35.0.0 & 36.0.0, platform-tools with adb 1.0.41, platforms android-35 & android-37.0, cmdline-tools) |
| JDK | Temurin 21.0.13.1 at `/Library/Java/JavaVirtualMachines/temurin-21.jdk/Contents/Home` |
| Debug keystore | Editor settings referenced a missing file; generated the standard debug keystore at `~/Library/Application Support/Godot/keystores/debug.keystore` (alias `androiddebugkey`, password `android`) with `keytool` |
| Editor settings change | `export/android/android_sdk_path` (was a non-existent `~/Library/Android/sdk`) and `export/android/java_sdk_path` (was empty) pointed at the installed toolchains. Previous file backed up beside it as `editor_settings-4.7.tres.bak-jk` |
| Devices | `adb devices` → no devices/emulators attached |

## 2. Headless automated tests (final run, all exit code 0)

| Command | Result |
| --- | --- |
| `godot --headless --path . --script tests/test_rules.gd` | **Kampung rules: 43/43 checks passed** — starter `game/core/kampung_rules.gd` and `tests/test_rules.gd` unchanged |
| `godot --headless --path . --script tests/test_systems.gd` | **Janji Kampung systems: 352/352 checks passed** |
| `godot --headless --fixed-fps 60 --path . -s tests/test_integration.gd` | **Janji Kampung integration: 480/480 checks passed** (401 before the v1.0.1 audio-loop-safety and Back-navigation tests were added) |

Exit codes for the three commands: `0`, `0`, `0` (verified with `echo $?`). Test-only save prefixes (`user://test_*`) are deleted by the tests; the player's real slot is never read or written by any test.

### What `tests/test_systems.gd` (352 checks) covers

- New-game defaults (Hari 1 07:00, RM20, 4-slot bag, bicycle 4 slots = 2+2, kapcai 6, trust 0, overcast/wet/high water), 35-minute walk clock, auto-sleep at 23:00 and activity jumps reported at 23:00.
- Fish note: record / rehear (`existing`) / 2-per-day cap using three test-only rumour IDs `R_TEST_A/B/C` (third → `full`, next morning resets, rehearing never consumes the cap) / unconfirmed expiry after three morning resets / confirmed notes persist / day-1 fish lead closes overnight with no penalty.
- Promise lifecycle via `Rules.fish_promise_change`: accept → deadline `Rules.stamp(2,11)`; sleep without catch keeps it accepted; reschedule once to day 3 11:00; second reschedule refused; deliver removes fish, trust +1 once, memory kept, no cash; repeated delivery/reload cannot pay again; missed at deadline by tick, by jump, and by sleep skip; trust −1 once; apology repairs and restores the actual loss once; trust floor −2 loses 0 and apology restores 0; trust cap +3; 10:59 handover succeeds, 11:00 handover is refused and the fish is not consumed.
- Full bag: `grant_fish` → pickup at the spot, `collect_pickup` refuses while full, succeeds once after freeing a slot, second collect missing; bag upgrade to 6.
- Seeded RNG: identical seeds → identical roll sequences; different seed differs; state persists through save/load; 400-roll sample checks the 25 % no-bite band and that only eligible day-1 parit species (puyu, haruan) appear.
- Save system: write/read round-trip of every field; backup holds the previous good save; corrupt JSON main slot falls back to backup and restores it; tampered payload fails the checksum and falls back; no-save case; temp file removed.
- Day-21 guard: sleep on day 21 07:00 intercepts at 18:00 with pending target day 22 07:00; attend → resume → day 22 07:00 with cash/bag/upgrade/memories intact; no second guard after attendance; activity jump crossing 18:00 intercepted and resumed; auto-sleep path guarded; both contributions and the three kenduri lines; contribution window days 15–20 only.
- Environment: day 4 rain → wet, normal water, batas open, no rubber; day 11 heavy → high water; day 13 dry/normal; field A ready day 1, B day 5, C day 9, cycle; workable unless raining or already paid today.
- Rubber (tappable on dry day only; 180-min delay including sleep; container blocks re-tapping; collected once), sawit (rack capacity 2/2 base, 3/3 upgraded; sack needs 2 free slots in one rack; one free slot in each rack → waiting; 2 waiting and 2/day limits; kapcai rack), fruit (2/day limit, full bag leaves fruit on tree), spill eligibility rules via `Rules`.
- Shops (sell prices puyu 300, sepat 200, latex 400, haruan 500, lampam 400, fruit 200, sack 600; meal 300; upgrades RM12/RM15/RM20/RM15; owned/poor refusals), schedules for all six NPCs in normal and rainy weather including 22:00 absence and day-21 kenduri.
- Interruption persistence through save/load (pending event, attendance saved, resume to day 22, no double attendance).
- RM0 survival (cannot buy meal; can roll a cast, sell a fish for RM3), fishing-spot eligibility (high-water sungai empty, parit day 1 vs day 3, tali air, anak sungai).

### What `tests/test_integration.gd` (480 checks) covers

Drives the real `game/main.tscn` (world, player physics, camera, HUD, dialogue box, activity overlay, panels, menus, save) at a fixed 60 fps step in headless mode.

- Boot/title/new game; **first-trip route timing**: walking home→kedai ≈ 136 m in 35 s (clock +34–35 min), kedai→titi in 25 s (≈ 60 min total); parit bank blocks walking, titi bridge is crossable; Zaleha at kedai and Lan at titi at the expected times.
- **Bisik Warung via real HUD controls**: early release at 1.2 s records nothing; a 3.2 s hold completes through the ring and records the note; action disappears afterwards.
- **Dialogue branch A**: need line exact, note confirmed on open, 3 choices, clock paused, accepting path shows deadline and creates an accepted promise due day 2 11:00; ledger pauses clock.
- **Sleep without catch**: real sleep action at home → wake summary → day 2 07:00, promise still active; Zaleha present at kedai → exact no-catch line → reschedule (once only, second not offered) → deliver offered if a fish is in the bag → real clock tick at 11:00 on day 3 marks it missed (trust −1, memory) → Zaleha at her home 11:00+ → exact missed line and both Conversation-C choices → apology repairs (trust 0, repaired memory) → no second apology.
- **Deliver route**: Serah → confirm → kept, fish removed, trust +1, exact thanks line, no cash; autosave → title → continue restores it; second talk cannot reward again; RNG sequence identical across reload.
- **Never-volunteered route**: sleep → day 2 → exact neutral greeting, no promise, trust 0.
- **Friend-only route**: Lan's day-1 line, 3 choices, scripted lepak scene (3 lines) → +20 min, `M_LAN_LEPAK`, no money, no promise; sleep → day 2 warm greeting and invitation to sit again.
- **Fishing**: high-water sungai blocked with no time cost; real overlay drag-cast → wait → tension hold loop lands a fish (+30 min, bag); no-bite +10; cancel before bite +10; cancel after bite +20; full bag → `Ruang penuh` path → world pickup disabled while full, collectible and collected exactly once after freeing a slot, attempt still costs 30 min.
- **Rubber / fruit / sawit**: dry-day tap overlay with two curved strokes (+10 min, container, 180-min wait as disabled action, collect → latex, rainy day disabled), fruit overlay (5 clusters, 3 taps, +15 min, 2/day limit), sawit (3 clusters in 10 s, waiting at pickup, loading straight onto a bicycle parked at the grove, 2/day + 2 waiting limits, waiting sack loaded through the cargo panel).
- **Takraw, harvest, paddy**: Lan at court 17:30 offers takraw → 3 kicks → +30 min, memory, no money; Suri at bendang offers *Tolong tuai* → free-roam Angkat/Letak ×3 with sack carried on shoulder → RM8, +60 min, field paid once, Suri's memory line, no repeat offer that day; second day cancel → no pay, no time cost, field workable again.
- **Vehicles & cargo**: ride bicycle (real physics), dismount beside it with parking name saved; cargo panel transfers bag↔front/rear racks, base rack capacity, imbalance 3 spill roll via `GsSpill` (and false when balanced); kapcai ride & dismount; shop sale totals; bag/kapcai/handling upgrades; RM0 checks.
- **Background interruption**: autosave, begin fishing, background → overlay rolled back, no fish, no time charged, autosave exists; no time passes while backgrounded; resume → pause menu; killed-process simulation (new main instance, continue) → no partial reward. (HUD release on pause/dialogue/activity/background verified.)
- **Day 21**: early sleep on day 21 07:00 → intercepted at 18:00, welcome dialogue, attendance recorded once, pending sleep stored, day still 21 → close welcome → day 22 07:00 wake summary with cash/bag/upgrade/memories intact, day 22 sunny, fishing available; reload at the interruption restores the flow and still reaches day 22; no second welcome; auto-sleep at 23:00 path; voluntary attendance at pekan from 12:00 stays on day 21 and leaves the pasar malam available in the evening; Timah reachable at the kenduri.
- **Contributions**: day 16 Timah at home → two fish handed over (bag updated), setup pledge; day 21 sleep → setup overlay first (attendance not yet recorded), 3 taps → setup done → welcome mentions both ("Ikan dan tenaga") → day 22.
- **Pasar malam & settings**: open day 18 19:00, stall action → pasar shop panel, closed day 19; settings apply live (large buttons, swap regions, shadows, slow tension, reduced motion); overwrite protection: new game with an existing save shows a confirm, cancel keeps title/save, confirm starts fresh; direction marker and tutorial hints can be disabled.
- **Raw input events** (pushed through the viewport with `Viewport.push_input`): finger 0 joystick drives movement; finger 1 drags the camera region simultaneously while movement continues; finger 2 taps a context action button without cancelling movement and starts fishing; releases clear state; emulated mouse events from touch (`device == -1`) are ignored by raw handlers; desktop mouse drag rotates the camera; keyboard/axis fallback moves Mat.
- **Audio loop safety & Android Back navigation (added in v1.0.1)**: every looping `AudioStreamWAV` has `loop_begin = 0` and `0 < loop_end < frames`, every one-shot has looping disabled, `quit_on_go_back` is off; Back in gameplay opens pause, a Back request right after a touch that started in the screen-edge band is ignored, Back closes Ledger/Bag/Map/Shop/Cargo, returns from Settings/Guide to Pause, resumes Pause, leaves dialogue untouched, cancels activities like **Batal** (fishing +10 min), never quits the title screen, cancels the overwrite confirm; action buttons and **Batal** sit clear of the right screen edge.
- **Map/recovery/shortcuts/dialogue variants**: batas gate closed on high water (physics blocks), open for walkers on normal water (physics crosses), open visual bund, blocks vehicles; **Kembali ke jalan** moves Mat to the nearest parking point, costs +10 min, loses nothing; **Panggil basikal** at home returns the bike and its cargo, +30 min; bicycle limited to ≤ 2.1 m/s on the surau footpath, kapcai blocked there; dialogue variants built from live state for Timah evening meal invitation (from 18:00), Zaleha shared meal (trust ≥ 1), Timah days 15–20 preparation and contribution choices, Lan takraw invitation, Din rainy shelter lepak, Suri harvest offer, Rahim workshop offer, Lan rainy-day shelter/bengkel lines, rainy schedules at 11:00.

Note on test determinism: the integration test uses the real `GameState.roll_cast` where the outcome is the subject (blocked cast), and substitutes a fixed roll payload for the overlay-timing tests so that landing/no-bite/cancel paths are deterministic. The seeded randomness itself is covered in `test_systems.gd`.

## 3. Windowed desktop results (not Android)

### Visual tour (`tests/visual_tour.gd`, 1280×720, Metal / Forward Mobile)

- Ran the real game: title → new game → day-1 route (walk, listen, confirm, accept, ledger, bag, map, Lan lepak, fish catch & delivery, sleep, wake, day-2 thanks) → rubber, sawit, fruit, takraw, paddy harvest activities → pause, settings, guide, shop buy/sell, workshop → scene visits across days 3, 4 (rain), 11 (heavy rain), 18 (pasar malam), 21 (kenduri), plus rubber/sawit groves, surau, bengkel, takraw court, anak sungai bridge, sungai bridge and pekan.
- **75 screenshots** produced; zero script errors in the final run. Ten representative captures are stored in `docs/screenshots/`.
- Real gameplay reachability checks driven by the same tour log: actions offered = `listen` at the kedai, `fish:SPOT_PARIT` at the parit, `sleep` at home, `rubber:TREE_R1` in the rubber grove, `fruit:TREE_F1` in the fruit grove; fish landed (`ITEM_PUYU`), delivered (`kept`, trust 1), woke on day 2 ("wake" summary).

### Desktop performance probe (`tests/perf_probe.gd`, 1280×720, uncapped, vsync off, Mobile renderer)

| Scene | Avg FPS | Worst frame | Draw calls | Primitives | Objects |
| --- | ---: | ---: | ---: | ---: | ---: |
| Day 1 overcast at home | 529.6 | 16.8 ms (warm-up) | 180 | 114 920 | 305 |
| Day 4 rain, village centre (kedai/warung) | 607.5 | 4.2 ms | 111 | 98 096 | 165 |
| Day 11 heavy rain at titi | 677.1 | 3.2 ms | 87 | 133 727 | 147 |
| Day 2 bendang during harvest (jentuai + 3 fields) | 649.7 | 3.5 ms | 126 | 109 989 | 278 |
| Day 21 12:30 kenduri at pekan | 675.1 | 3.6 ms | 159 | 103 161 | 342 |
| Day 21 19:00 pasar malam + kenduri (night) | 593.7 | 3.5 ms | 159 | 106 544 | 295 |

These are **desktop numbers only** and say nothing about mid-range Android; the in-game frame cap is 60 FPS (`application/run/max_fps=60`). Vegetation and rice are batched with `MultiMesh`; static geometry is merged per building/area; the world shares one vertex-colour material, one water shader and a small material cache; rain is one `CPUParticles3D`; ripples use an 8-mesh pool.

## 4. Android

Package ID for every Android build: **`com.bagogoat.janjikampung`** (label "Janji Kampung"), arm64-v8a, landscape, no `uses-permission` entries (no INTERNET).

### 4.1 Release history

| Version | Code | Status |
| --- | ---: | --- |
| 1.0.0 | 1 | Uploaded to Closed testing. **Broken on device:** the app opened and closed itself after a few random seconds. Root cause found and fixed (see 4.2). Superseded. |
| **1.0.1** | **2** | **Hotfix — upload this one.** Same features, launch crash fixed, Android Back/edge-gesture no longer exits the app. Built, signed, verified on an Android 15 arm64 emulator. |

### 4.2 v1.0.1 crash investigation (2026-12-25)

**Symptom (reported from the phone on the Closed testing track):** the game opens, then after a few random seconds the app closes; reopening repeats it.

**Reproduction:** the Android emulator (Pixel 6 AVD, Android 15 / API 35, arm64-v8a, Vulkan) was installed with `adb`, the Android Emulator package and a system image added to the local SDK. Release APK v1.0.0 was installed and launched with `am start`:

- Process died 5 out of 5 launches, 2–12 s after start.
- Tombstone (`logcat -b crash`): `Fatal signal 11 (SIGSEGV), code 2, in tid <n> (AudioTrack)` — stack: `android::AudioTrackCallback::onMoreData` (`libwilhelm.so`) → `android::AudioTrack::processAudioBuffer` → frames in `libgodot_android.so` (same 5-frame signature every time).
- An instrumented build writing audio events to a file showed the crash always happened right after `AudioManager._ready` started the three looping ambience players (`ambience` 4.0 s, `rain` 3.0 s, `motor` 1.2 s) — before any one-shot sound had played. Log line: `loop_end=88200 frames=88200`.

**Root cause:** `AudioManager._wav()` created looping `AudioStreamWAV` streams with `loop_begin = 0` and `loop_end = sample_count`. Godot 4.7.2's WAV mixer (`AudioStreamPlaybackWAV::_mix_internal`) does not clamp the loop end to the sample data; when playback reaches the end the Android audio thread reads past the buffer and segfaults. This is the crash tracked upstream as [godotengine/godot#126555](https://github.com/godotengine/godot/issues/126555) (confirmed, reproducible in 4.7.2 and 4.8; hundreds of affected SoCs; not reproducible on desktop Linux/macOS, which is why the desktop tests never saw it).

**A/B verification on the emulator (same AVD, same session):**

| Build | Audio setting | Result |
| --- | --- | --- |
| v1.0.0 release APK | `loop_end = frames` (88200) | Killed by `SIGSEGV` in `AudioTrack` thread every launch (~2 s after main loop start) |
| Instrumented debug (control) | `loop_end = frames` (88200) | Killed by `SIGSEGV` in `AudioTrack` thread within 20 s; crash buffer shows the same stack |
| Instrumented debug (fix) | `loop_end = frames - 1` (88199) | Alive 35+ s; AudioTrack thread actively mixing (CPU time increasing); no crash entries |
| **v1.0.1 release APK (code 2)** | `loop_end = frames - 1` | **Alive 60+ s**, 0 crash-buffer entries; survived **3× Back key** and a **left-edge inward swipe** while staying focused; `versionName=1.0.1 versionCode=2` |

**Fix shipped in v1.0.1 (`game/audio/audio_manager.gd`):**

- `w.loop_end = maxi(n - 1, 1)` — the loop stays strictly inside the buffer (one sample skipped at 22 kHz, inaudible). Regression test added: `test_audio_stream_safety()` in `tests/test_integration.gd` asserts every looping stream has `0 < loop_end < frames` and every one-shot has looping disabled.
- Hardening in the same release (found during the investigation, also a cause of the app "closing by itself" on gesture-navigation phones):
  - `application/config/quit_on_go_back=false` in `project.godot`. Godot's default makes Android's **Back button / back gesture close the app instantly**, and inward swipes from the left or right screen edge *are* the Back gesture on Android 10+ gesture navigation — exactly where the joystick and camera are dragged.
  - `main.gd` now handles `NOTIFICATION_WM_GO_BACK_REQUEST`: it closes panels/shop/cargo, behaves like **Batal** in activities, cancels a paddy harvest, steps back out of Settings/Guide/Confirm, returns from the pause menu, and during free play opens the pause menu only for a deliberate Back press — a back request that follows a touch starting in the screen-edge band within 550 ms (i.e. an accidental edge swipe) is ignored.
  - Layout moved inward from the screen edges: action buttons (52 px gap), **Batal** (44 px gap), joystick default position, and the title screen's right-hand menu card (previously flush with the right edge).
- Tests: `tests/test_integration.gd` grew from 401 to **480 checks** (new `test_android_back_navigation()` + `test_audio_stream_safety()`); rules 43/43 and systems 352/352 unchanged and passing.

**Emulator limitation (honest note):** on this Mac the Android emulator could not present Godot's Vulkan swapchain (`Couldn't present to Vulkan queue (VkResult error 5)`, black `screencap`), so the title screen and gameplay could not be visually inspected on the emulator. The crash reproduction and fix are verified by process lifetime, crash-buffer analysis and thread activity; visual gameplay, touch feel and FPS still need a physical device pass.

- Emulator used: AVD `jk_phone` (Pixel 6 profile, 1080×2400, Android 15 / API 35 Google APIs arm64-v8a), installed under `~/.android/avd/` with SDK `emulator` 37.3.10 and `system-images;android-35;google_apis;arm64-v8a` in `/opt/homebrew/share/android-commandlinetools` (added for this investigation; not required to build).

### 4.3 Build verification (v1.0.1)

| Step | Result |
| --- | --- |
| Debug APK export (`godot --headless --path . --export-debug "Android Debug" builds/JanjiKampung-debug.apk`, prebuilt template) | Success, exit 0, signed with the Godot debug keystore (versionCode 2 / 1.0.1). minSdk 24, targetSdk 36, debuggable (debug build) |
| Android build template | `android_source.zip` from the 4.7.2 templates extracted into `android/build/` with `android/.build_version` = `4.7.2.stable` (required for Gradle builds / AAB). `android/build/build/` intermediates are disposable |
| **Play release AAB** (`tools/export_play.sh 1.0.1 2` → Gradle build, upload key via `GODOT_ANDROID_KEYSTORE_RELEASE_*`) | **Success**, exit 0. `releases/janjikampung-v1.0.1-code2.aab`, 26 869 177 bytes, SHA-256 `ea27f01723e78af4d62a36c621be769f2be11fe72c6cdf493db291eff5d8fb41` |
| AAB signature | `jarsigner -verify` → verified. Signer `CN=Janji Kampung, O=Bag O Goat, C=MY`; SHA-1 `6A:E6:A5:01:AF:C9:2F:C1:2A:6D:13:6C:5D:57:71:F3:1E:DA:18:A8`; SHA-256 `D3:C6:DD:CD:00:B1:76:2A:D0:22:71:63:D1:11:C3:5A:05:D0:F2:B7:E8:F9:18:C1:72:1B:39:B2:51:49:EE:40` |
| AAB contents | Gradle App Bundle with `assetPackInstallTime` install-time asset pack: `assets/game/**` (51 entries), `assets.sparsepck`, native `libgodot_android.so` (arm64-v8a); no native debug symbols |
| **Release APK (sideload)** (`"Android Release (APK sideload)"`, same upload key) | **Success**, exit 0. `releases/janjikampung-v1.0.1-code2.apk`, 78 224 792 bytes, SHA-256 `dda9161f2fb3e9a90cbe506fdc848772742c2959aa3baeb9afd83334ed5911e8`. `apksigner verify` → verified |
| Release APK manifest (`aapt2 dump badging`) | package `com.bagogoat.janjikampung`, versionCode 2, versionName 1.0.1, label "Janji Kampung", minSdk 29, targetSdk 36, compileSdk 36, native-code `arm64-v8a`; **not debuggable**; no `uses-permission` entries |
| Keystore / secrets hygiene | `~/.android-keys/janjikampung-upload.jks` + `janjikampung-keystore.properties` + `janjikampung-upload-certificate.pem` + `README-BACKUP.txt` live outside the project; encrypted backup `~/Documents/janjikampung-keystore-backup.zip`. `export_presets.cfg` keystore fields are blank; grep of the whole project for the keystore password → 0 matches |
| Store listing assets | `store/listing/icon_512.png` (512×512 RGBA), `feature_graphic_1024x500.png` (1024×500 RGB), `screenshots/phone/` (8 × 1280×720 real captures), `text/ms-MY` + `text/en-US` incl. `release_notes_1.0.1.txt`; privacy policy `docs/privacy/index.html` at https://adibsuid.github.io/janjikampung/privacy/ |
| Play Console upload (v1.0.1) | **Not performed** — manual step in the owner's Play Console (no Play Developer API credentials here). v1.0.0 (code 1) was uploaded by the owner to Closed testing; upload `releases/janjikampung-v1.0.1-code2.aab` as the new release to replace it |
| Physical device | **Not performed** — no device attached; installing on a physical device requires the owner's authorisation |

### Release facts — v1.0.1 (keep with the keystore backup)

| Field | Value |
| --- | --- |
| Package | `com.bagogoat.janjikampung` |
| Version | **1.0.1 (versionCode 2)** |
| AAB | `releases/janjikampung-v1.0.1-code2.aab` · 26 869 177 bytes · SHA-256 `ea27f01723e78af4d62a36c621be769f2be11fe72c6cdf493db291eff5d8fb41` |
| Release APK | `releases/janjikampung-v1.0.1-code2.apk` · 78 224 792 bytes · SHA-256 `dda9161f2fb3e9a90cbe506fdc848772742c2959aa3baeb9afd83334ed5911e8` |
| Superseded | v1.0.0 (code 1): AAB `7e9fd12b…ef5e`, APK `73bd55df…1793` — launch crash on Android, do not promote |
| Debug APK | `builds/JanjiKampung-debug.apk` · 28 713 716 bytes · SHA-256 `ef9b59f9e4d0263927b806bfe3a7a98b519ebbd36960ddc066d79ed9e5a85e40` (v1.0.1, versionCode 2) |
| Upload key certificate | CN=Janji Kampung, O=Bag O Goat, C=MY · SHA-1 `6A:E6:A5:01:AF:C9:2F:C1:2A:6D:13:6C:5D:57:71:F3:1E:DA:18:A8` · SHA-256 `D3:C6:DD:CD:00:B1:76:2A:D0:22:71:63:D1:11:C3:5A:05:D0:F2:B7:E8:F9:18:C1:72:1B:39:B2:51:49:EE:40` |
| Rebuild | `tools/export_play.sh 1.0.1 2` (reads `~/.android-keys/janjikampung-keystore.properties`) |

To complete the device checks, install `releases/janjikampung-v1.0.1-code2.apk` (or the Play build) on an authorised device and run the acceptance route: new game → all four first-trip outcomes, sleep and reload; then day-21 early sleep and day-22 free play; press Back / swipe from the screen edges during play to confirm the app never closes; record device model, renderer and FPS in the table below.

| Device model | Renderer | Rain village centre FPS | Harvest FPS | Kenduri FPS | Notes |
| --- | --- | ---: | ---: | ---: | --- |
| Android 15 emulator (Pixel 6 AVD, arm64) | Vulkan (Mobile) | n/a — emulator cannot present Vulkan frames | n/a | n/a | v1.0.1 release APK: alive 60+ s, 0 crashes, Back/edge-swipe safe (v1.0.0: SIGSEGV in AudioTrack ~2 s) |
| _physical device pending_ | | | | | |

## 5. Not covered by automated tests (honest gaps)

- Physical-device Android behaviour of every kind (installation, launch, touchscreen hardware IDs, safe-area insets on a notch, background/resume via the OS lifecycle, real audio output, sustained thermals/FPS).
- Full end-to-end steering spill through real bicycle physics (eligibility and the 60 % roll are unit-tested via `Rules.spill_eligible` and `GsSpill`; the physics trigger needs manual play on a wet day with the upgraded bicycle).
- Visual verification of every lighting combination (dusk/night were captured; heavy rain on device, glare and colour-blind readability were reviewed by construction — ✓/✗ icons and words accompany tension colour — but not by a human playtester).
- Listening quality of synthesised audio.
- Real-time feel of fishing and rubber timing by a human player; the tension window is the designed 1.16 s green / 0.84 s red cycle (× 1.55 when "Tarik ikan lebih perlahan" is on).
- Windows, Linux, iOS and web builds.
