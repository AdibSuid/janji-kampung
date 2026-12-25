# Janji Kampung — Version 1.0

A third-person 3D rural life simulation set in a fictional kampung near Pendang, Kedah.
Built with **Godot 4.7.2 stable**, typed GDScript, Mobile renderer, offline single-player, landscape Android primary.

> Mat Salim wakes on his porch at 07:00 after overnight rain. Walk to the kedai, overhear (or ignore) a neighbour's need, choose whether to give his word, meet Lan at the titi, fish the parit, go home, sleep — and see how tomorrow changes because of what he chose.

Everything in the project is original and generated locally: low-poly meshes are built from GDScript primitives (`game/world/mesh_kit.gd`), characters are procedural rigs (`game/world/human.gd`), water is a small custom shader, and every sound is synthesised into PCM at startup (`game/audio/audio_manager.gd`). There are no third-party assets, network calls or paid services. See `docs/ASSET_CREDITS.md`.

## Current status

| Area | State |
| --- | --- |
| Milestones R0, A1–A4, B1–B8 | Implemented and verified on desktop / headless (see `docs/PROGRESS.md`, `docs/TEST_REPORT.md`) |
| Rules tests | 43/43 pass (unchanged `game/core/kampung_rules.gd`) |
| Simulation tests | 352/352 pass |
| Main-scene integration tests | 480/480 pass (real scene, real input events, save/load, day-21 kenduri, audio-loop safety, Android Back navigation) |
| Visual tour | 75 screenshots captured from the real game (copy in `docs/screenshots/`) |
| Android debug APK | Exported, signed and signature-verified: `builds/JanjiKampung-debug.apk` (28.7 MB, arm64-v8a, `com.bagogoat.janjikampung`) |
| Google Play release | **v1.0.1 (code 2)** — launch-crash hotfix. Signed release AAB + APK built and verified with the upload key: `releases/janjikampung-v1.0.1-code2.aab` / `.apk`. (v1.0.0 / code 1, which closed itself after a few seconds on Android, is superseded — see `docs/TEST_REPORT.md` §4.) Store listing assets in `store/listing/`, Console guide in `docs/PLAY_STORE_RELEASE.md`. **Upload in Play Console is manual** (no Play API credentials here, same as AskDoc). |
| Android emulator validation | v1.0.1 release APK ran 60+ s on an Android 15 arm64 emulator with 0 crashes (v1.0.0 crashed in ~2 s every time) and survived Back key/edge swipe. Visual gameplay and FPS on a physical device remain **not performed** (no device attached; emulator Vulkan could not present frames). |

## Requirements

- **Godot 4.7.2 stable** (the project uses 4.7 features; 4.7.2 is installed at `/usr/local/bin/godot`).
- Desktop run: macOS, Windows or Linux with a GPU supporting the Mobile (Vulkan/Metal) renderer. `gl_compatibility` also works if needed.
- Android export only: Android SDK (build-tools + platform-tools + a platform), JDK 17+, and Godot's `4.7.2.stable` export templates. All are installed on this machine — see "Export" below for the exact local setup that was used.
- No internet connection is needed to play or build at runtime.

## Run

From this folder (the Godot project root):

```sh
# Play (window 1280×720)
godot --path .

# Or open the editor
godot --path . -e
```

Press **Main Baru** on the title screen. The game starts at Hari 1, 07:00 on Mat's porch steps.

### Controls

| Action | Touch (Android, landscape) | Keyboard / mouse (desktop) |
| --- | --- | --- |
| Move | Left virtual stick (drag anywhere in the lower-left region) | `W A S D` / arrow keys |
| Camera | Drag anywhere in the right region (works simultaneously with a movement finger) | Drag with left mouse in the right region, or right/middle mouse button anywhere; wheel = zoom; `Q` / `R` rotate |
| Context action | Round buttons at lower right (**Cakap, Naik, Mancing, Menoreh, Kutip, Tidur…**). Tap while moving — separate fingers never cancel movement. Some buttons must be **held** (e.g. **Dengar** for 3 s). | `E` / `Enter` / `Space` triggers the primary action; or click the button |
| Dialogue | Tap the panel or **Seterusnya**; tap a choice | `E`/`Enter`/`Space` advance, `1`–`9` choose |
| Bag / Ledger / Map / Pause | **Beg**, **Janji**, **Peta**, **Jeda** buttons at top right | `B`, `Tab`, `M`, `Esc` |
| Screenshot | — | `F12` (saved to `user://screenshots/`) |

Riding: **Naik** near the bicycle or kapcai, steer with the stick, **Turun** to stop.
Pause → **Bantu saya** offers **Kembali ke jalan (+10 min)** and, while at home, **Panggil basikal / kapcai (+30 min)**.

### Settings & accessibility

Title screen or pause → **Tetapan**: camera sensitivity, camera distance, text size, SFX/ambience volume, swap left/right control regions, larger buttons, reduced camera motion, camera follow assist, slower fishing tension, tutorial hints on/off, direction marker on/off, shadows on/off, rain/ripple effects on/off. The fishing tension bar shows a ✓/✗ icon and word in addition to colour.

## The first playable trip (about 5 minutes)

1. 07:00 — Mat's porch. Timah greets him; optional chat gives no objective. A subtle direction arrow points to the kedai (disable in Settings).
2. Walk home → kedai along the main lane (≈35 s of motion). At the kedai, Pak Din and Mak Cik Zaleha are talking: hold **Dengar** for 3 s to record the rumour (**Catatan didengar**).
3. Talk to **Mak Cik Zaleha** → *Tanya* flow: *"Saya cuba bawa sebelum pukul sebelas esok."* → confirmation showing **Hari 2, 11:00** → *Ya, saya janji* creates the promise (**Janji diterima**). Refusing or asking only never creates an obligation.
4. Kedai → titi (≈25 s). **Lan** offers company: *Duduk dengan Lan* (20-minute lepak scene, memory recorded, no money), *Jom mancing* (hint), or leave.
5. At the parit bank beside the titi: **Mancing** → drag from the rod to the water zone → wait 4–8 s → hold **Tarik** while the bar is green (✓), release while red (✗) → 5 s control lands a fish (30 min). No bite costs 10 min. A full bag shows **Ruang penuh** and leaves the fish at a visible pickup point; free a slot and **Kutip** it once.
6. Return home, talk to Timah or use **Tidur → Tidur sampai esok**. The morning summary reports what changed — a kept promise gives thanks and trust +1; an accepted-but-unmet promise is still active until 11:00 and can be rescheduled once or delivered; a missed promise costs trust once and can be repaired with **Maaf**; never volunteering leaves everything neutral.
7. The same slide is the whole game: the game is saved automatically on waking, promises, purchases, completed activities and when the app goes to the background.

## Version 1.0 content

- **Map** (≈ 320 × 510 m playable): home and Timah, kedai runcit + warung, bengkel (Rahim), surau + Zaleha's home, titi + parit, takraw court + padang, bendang (3 staggered paddy fields, tali air, batas shortcut), rubber / fruit / sawit groves, anak sungai + small bridge, sungai + bridge, pekan street with pasar malam and the day-21 kenduri canopy.
- **Six neighbours** with normal and rainy schedules, movement between posts, memory-aware dialogue and invitations: Mak Cik Timah, Lan, Pak Din, Mak Cik Zaleha, Abang Rahim, Kak Suri.
- **Janji (promise) system** from Sections 1–2: overheard note (2/day cap, 3-morning expiry, day-1 fish lead closes overnight) → confirmed need → accepted promise with explicit deadline → keep / reschedule once / miss / repair. Ledger tabs **Janji**, **Catatan**, **Selesai** with **Tunjuk arah**.
- **Activities**: fishing at four water types (four species, seeded outcome, 25 % no-bite), rubber tapping (curved stroke within 6 s, two strokes, 180-min latex timer), sawit fruit (3 clusters in 10 s, 2 sacks/day, sack = 2 rack slots), fruit gathering (2/day), paddy harvest with Suri (free-roam lift/carry/stack, jentuai in a blocked lane, RM8 per field per day), takraw, lepak, kenduri setup.
- **Vehicles & cargo**: bicycle (4 slots = 2 front + 2 rear) and kapcai (6 slots); upgrades (bag 6, bicycle 6, kapcai 8, kapcai handling); transfer panel **Pindah muatan**; bicycle imbalance slows steering/speed and can spill one item on a wet dirt track (Rules-checked, 30-min cooldown); footpath rules (bicycle pushed slowly, kapcai blocked); batas is walking-only and closes at high water.
- **Environment**: 21-day authored weather then a 7-day loop; wet/dry ground (puddles, darker light), high/normal water (water mesh level, muddy tint, batas gate), three paddy fields on staggered 12-day cycles, rain / heavy rain particles, dusk and night lighting, drifting perahu.
- **Shops**: Pak Din buys fish/fruit/latex/sawit and sells meals and the bag upgrade (07:00–17:00 while at the kedai); Rahim sells the three vehicle upgrades at the bengkel; warung meals; pasar malam food and kuih stalls on days divisible by 3, 18:00–22:00 (including day 21 evening).
- **Kenduri (day 21)**: optional pre-kenduri contributions from days 15–20 (two fish, or pledge to help set up), voluntary attendance from 12:00, a guard that intercepts any time jump (sleep, auto-sleep at 23:00, activity cost) crossing 18:00 — plays the setup if pledged, records attendance once and saves, resumes the pending sleep, and never allows day 22 before attendance. Day 22 onward is open-ended free play.
- **Saving**: one versioned slot `user://janji_kampung_save.json` written via a validated temporary file, with `user://janji_kampung_save.bak.json` as automatic backup. Corruption or checksum mismatch falls back to the backup.

## Tests

All test commands run from the project root. The headless suites write **only** to `user://test_*` prefixes and delete them afterwards; they never read or overwrite the player's real save.

```sh
# 1. Pure rules — 43 checks (unchanged starter module)
godot --headless --path . --script tests/test_rules.gd

# 2. Simulation core — 352 checks (clock, promises, notes, inventory, vehicles, activities, day-21 guard, save/backup/checksum, RNG persistence)
godot --headless --path . --script tests/test_systems.gd

# 3. Full main-scene integration — 480 checks (real world/player/HUD/dialogue/overlay/panels,
#    raw multi-touch + mouse events pushed through the viewport, four first-trip routes,
#    activities, vehicles, shops, interruption rollback, kenduri, settings, overwrite protection)
godot --headless --fixed-fps 60 --path . -s tests/test_integration.gd

# 4. Optional: windowed visual tour — drives the real game and saves 75 PNGs to /tmp/jk_tour
godot --path . --resolution 1280x720 -s tests/visual_tour.gd -- /tmp/jk_tour

# 5. Optional: desktop performance probe (NOT a device measurement)
godot --path . --resolution 1280x720 --disable-vsync -s tests/perf_probe.gd
```

All four headless/integration commands exit 0 on success and non-zero on any failed check. Latest results and desktop measurements are recorded in `docs/TEST_REPORT.md`.

## Export (Android debug APK)

`export_presets.cfg` contains three presets, all with package `com.bagogoat.janjikampung`, label "Janji Kampung", arm64-v8a and no internet permission: **Android Debug** (prebuilt template → APK, minSdk 24), **Android Release (Play Store)** (Gradle build → AAB, minSdk 29) and **Android Release (APK sideload)** (Gradle build → APK for sideload testing). Keystore fields are blank on purpose; secrets are supplied at build time through environment variables.

Local toolchain used for the export in `builds/`:

| Requirement | Location / value |
| --- | --- |
| Export templates | `~/Library/Application Support/Godot/export_templates/4.7.2.stable/` (`android_debug.apk`, `android_release.apk`, `android_source.zip`, `version.txt` from `Godot_v4.7.2-stable_export_templates.tpz`) |
| Android build template | Installed into the project at `android/build/` (extracted from `android_source.zip`, version marker `android/.build_version` = `4.7.2.stable`). Required for Gradle builds (AAB). `android/build/build/` is disposable Gradle output. |
| Android SDK | `/opt/homebrew/share/android-commandlinetools` (build-tools 35/36, platform-tools, platforms android-35 / android-37) |
| JDK | `/Library/Java/JavaVirtualMachines/temurin-21.jdk/Contents/Home` (Temurin 21) |
| Debug keystore | `~/Library/Application Support/Godot/keystores/debug.keystore` (standard `androiddebugkey`, store/key password `android`, generated with `keytool`; it is a debug key outside the project) |
| Godot editor settings | `export/android/android_sdk_path`, `export/android/java_sdk_path` and `export/android/debug_keystore` point to the above (a backup of the previous settings file is at `editor_settings-4.7.tres.bak-jk`) |

Commands:

```sh
# Export (run from the project root)
godot --headless --path . --export-debug "Android Debug" builds/JanjiKampung-debug.apk

# Verify signature and manifest
/opt/homebrew/share/android-commandlinetools/build-tools/36.0.0/apksigner verify --verbose builds/JanjiKampung-debug.apk
/opt/homebrew/share/android-commandlinetools/build-tools/36.0.0/aapt2 dump badging builds/JanjiKampung-debug.apk | head -20

# Install on an authorised device (not run here — no device was attached)
/opt/homebrew/share/android-commandlinetools/platform-tools/adb install -r builds/JanjiKampung-debug.apk
```

Do **not** commit signing secrets.

### Google Play release (AAB)

The release is built exactly like AskDoc's: a release **AAB signed with an upload key kept outside the repo**, an encrypted key backup in `~/Documents`, artifacts in `releases/`, and a manual upload in Play Console. Full Console checklist: **`docs/PLAY_STORE_RELEASE.md`**.

```sh
# One-time: create the upload key (~/.android-keys/janjikampung-upload.jks + properties + cert),
# an encrypted backup (~/Documents/janjikampung-keystore-backup.zip) and a restore README.
bash tools/setup_upload_key.sh

# Build release artifacts: signed AAB for Play + signed APK for sideload/testing, with verification.
tools/export_play.sh 1.0.1 2        # versionName, versionCode (increase code on every upload)
# -> releases/janjikampung-v1.0.1-code2.aab   upload this in Play Console
# -> releases/janjikampung-v1.0.1-code2.apk
```

- `tools/export_play.sh` reads `~/.android-keys/janjikampung-keystore.properties` (override with `JANJIKAMPUNG_KEYSTORE_PROPS`) and passes the keystore to Godot only via `GODOT_ANDROID_KEYSTORE_RELEASE_PATH / _USER / _PASSWORD`. No password is written into project files.
- Upload key certificate (must match Play Console → App integrity → Upload key certificate): **SHA-1** `6A:E6:A5:01:AF:C9:2F:C1:2A:6D:13:6C:5D:57:71:F3:1E:DA:18:A8`, **SHA-256** `D3:C6:DD:CD:00:B1:76:2A:D0:22:71:63:D1:11:C3:5A:05:D0:F2:B7:E8:F9:18:C1:72:1B:39:B2:51:49:EE:40`.
- Store assets: `store/listing/icon_512.png`, `feature_graphic_1024x500.png`, `screenshots/phone/` (8), `text/ms-MY` + `text/en-US`. The privacy policy is `docs/privacy/index.html`, published by GitHub Pages at **https://adibsuid.github.io/janji-kampung/privacy/**. Regenerate graphics with `python3 tools/make_store_assets.py` after a new visual tour.
- Source repository: **https://github.com/AdibSuid/janji-kampung** (public). `releases/` and `builds/` are git-ignored; the signed AAB/APK are attached to the GitHub Releases `v1.0.0` and `v1.0.1`.
- The keystore backup zip's password is not stored anywhere in the project — keep it in your password manager together with the zip.

## Project layout

```text
project.godot               Godot 4.7 project (Mobile renderer, 1280×720 canvas, sensor-landscape, no autoloads)
export_presets.cfg          Android Debug, Android Release (Play Store / AAB), Android Release (APK sideload) presets
android/                    Godot Android build template installed in-project (needed for Gradle AAB builds)
releases/                   Signed release artifacts for Google Play (latest: janjikampung-v1.0.1-code2.aab / .apk; v1.0.0 kept for history)
store/                      Google Play listing assets (icon 512, feature graphic, screenshots, texts)
docs/privacy/index.html     Privacy policy, served by GitHub Pages (Settings → Pages → main /docs)
tools/                      export_play.sh, setup_upload_key.sh, make_store_assets.py, make_store_assets.py
default_bus_layout.tres     Master / SFX / Ambience buses
icon.svg                    Original app icon
game/
  main.tscn                 Single entry scene (root Node3D + game/main.gd)
  main.gd                   Orchestrator: input routing, interactions, dialogue actions, activities,
                            clock, riding, sleep/wake, kenduri guard, autosave, settings
  core/
    kampung_rules.gd        UNCHANGED starter pure rules (43 checks)
    game_data.gd            Stable IDs: items, upgrades, NPCs, schedules, locations, spots, fields, rumours
    game_state.gd           Serializable simulation: clock, inventory, vehicles, notes, promises, memories,
                            rubber/sawit/fruit/paddy state, pickups, kenduri, RNG, settings
    save_system.gd          Versioned slot, checksummed envelope, validated temp write, backup fallback
    dialogue.gd             State-driven dialogue blocks for all six villagers + sleep/kenduri blocks
  world/
    mesh_kit.gd             Procedural low-poly mesh builder (vertex colours, boxes, gables, cylinders, ribbons)
    world.gd                Whole kampung: terrain, roads, water, buildings, groves, paddy, pekan, props, NPCs, rain/lighting sync
    human.gd                Procedural character rig with pose animation (walk, talk, sit, cast, reel, carry, ride…)
    player.gd               CharacterBody3D controller (walking, riding hand-off, carrying)
    camera_rig.gd           Third-person obstruction-aware camera (raycast pull-in, zoom, follow assist, reduced motion)
    vehicle_rig.gd          Bicycle & kapcai meshes with spinnable wheels and visible cargo
  audio/audio_manager.gd    Synthesised ambience, drip, birds, rain, kapcai engine and one-shot SFX
  ui/
    ui_kit.gd               Palette + control factories (cream / teal / curry / sambal)
    hud.gd                  Top cards, hint, toasts, direction arrow, multitouch stick + camera region + action buttons + hold ring
    dialogue_box.gd         Bottom dialogue panel with choices
    activity_overlay.gd     Fishing, rubber tapping, sawit, fruit, takraw and kenduri setup mini-activities
    menus.gd                Title (with drawn art), pause, settings, guide, wake summary, confirm dialog
    panels/                 ledger, bag, map (+canvas), shop, cargo transfer, modal base
tests/
  test_rules.gd             Starter 43 checks
  test_systems.gd           352 core simulation checks
  test_integration.gd       401 main-scene checks (headless, fixed 60 fps step)
  visual_tour.gd            Windowed screenshot tour (75 captures, test-only save prefix)
  perf_probe.gd             Windowed desktop FPS / draw-call probe
docs/
  GAME_DESIGN.md, REVIEW.md Design baseline and decisions (from the starter, preserved)
  PROGRESS.md               Milestone checklist, evidence and outstanding items
  TEST_REPORT.md            Test evidence, desktop measurements, Android export facts, blockers
  ASSET_CREDITS.md          Provenance of every asset (all original / generated in-engine)
  screenshots/              Representative captures from tests/visual_tour.gd
builds/
  JanjiKampung-debug.apk    Signed debug APK (arm64-v8a)
```

## Save data

- Slot: `user://janji_kampung_save.json` (on macOS: `~/Library/Application Support/Godot/app_userdata/Janji Kampung/`).
- Backup: `user://janji_kampung_save.bak.json`; temporary write: `user://janji_kampung_save.tmp.json` (removed after validation).
- Envelope: `{"format":"janji_kampung_save","version":1,"checksum":<sha256 of payload_json>,"payload_json":"…"}`.
- Loading validates checksum + structure (into a scratch state) before touching live state; a corrupt main file falls back to the backup and restores it.
- A new game started from the title with an existing save asks for confirmation before overwriting.

## Design clarifications made during implementation (reversible)

These were minor ambiguities resolved conservatively; all live in data tables or single functions:

- **Walk speed 4.0 m/s** with lane geometry home→kedai ≈ 136 m, kedai→titi ≈ 100 m, titi→home via surau lane ≈ 150 m, giving ≈ 34 s / 25 s / 38 s of motion (targets 35 / 25 / 40).
- **Fish handover** opens a confirmation block (*Serah* / *Batal*) while the clock is frozen; expiry is processed before the handover is validated, so 10:59 succeeds and 11:00 has already become *missed*.
- **Reschedule** extends to the next day 11:00 (rule helper), one use per promise; no trust change.
- **Day-1 fish lead**: the note (overheard or confirmed) closes quietly on the first morning if no promise was accepted; a kept/missed/repaired promise keeps its note in Catatan for history.
- **Note expiry**: an unconfirmed note created on day D expires when waking on day D+3 (three morning resets).
- **Lepak** with any available villager advances 20 game minutes and records a social memory; Lan's day-1 scene uses the exact scripted lines. Shared meals with Timah (from 18:00) and Zaleha (trust ≥ 1) are the same 20-minute lepak with their own memory.
- **Meals** are eaten immediately (RM3; counters/flags only), as the design says Mat does not need food to survive.
- **Fruit** gathering overlay shows five ripe clusters; tapping any three within the limit completes one fruit (15 min); a 2-per-day cap and bag space are checked when settling.
- **Sawit**: a sack loads into the nearest bicycle/kapcai parked within ~9 m of the pickup point if one rack has two free slots; otherwise it waits at the pickup point (max 2 waiting, max 2 made per day). **Pindah muatan** loads waiting sacks explicitly.
- **Rubber**: each marked tree can be tapped once per dry day; latex matures 180 elapsed minutes after that tree's tap (sleep counts); ready latex blocks re-tapping until collected.
- **Paddy harvest**: fields A/B/C are 34×26 m; collection point on the north edge lane (red flag) and stack point 20 m away (green flag), 3 sacks; the jentuai lane is fenced and has a physics barrier. Completion pays RM8 once per ready field per day.
- **Bicycle footpath**: on the surau footpath (away from the three lanes) a bicycle is limited to 2 m/s (pushed) and a kapcai is stopped with a one-time hint; the batas bund blocks vehicles always and walkers while water is high.
- **Spill**: on a wet day, a sharp turn (accumulated steering demand) at speed > 3 m/s with upgraded-bike imbalance 3 gives a 60 % roll to drop one random item from the fuller rack as a world pickup (30-minute cooldown via `Rules.spill_eligible`). Not designed to fire on normal riding.
- **Day-21 kenduri** starts at 12:00 on the pekan street; all six NPCs move there from noon. Any time jump crossing 18:00 stops at 18:00, and being past 18:00 without attendance also triggers it before sleep can finish.
- **Night lighting**: golden dusk from 17:30, deep blue night from 19:15; days always begin at 07:00.

## Known limitations / not yet verified

- **Android device gameplay is unverified.** No physical device or emulator is attached (see `docs/TEST_REPORT.md` → Blockers). The APK exports, signs and verifies; installation, launch, touch feel, save behaviour across app kills, audio and real-device frame rate still need a device run.
- Frame rate was measured on the desktop (Apple M5 Pro, Metal, Mobile renderer) only; the 30 FPS mid-range Android target must be confirmed on target hardware. Primitive counts are kept modest (≈ 100–135 k primitives, 87–180 draw calls per frame) with MultiMeshes for rice and vegetation.
- **v1.0.0 launch crash (fixed in v1.0.1):** the first upload (code 1) closed itself a few seconds after opening on Android. Cause: the synthesised looping audio streams had `AudioStreamWAV.loop_end` equal to the sample count, which makes Godot 4.7.2's Android mixer read past the buffer and crash (`SIGSEGV` in the AudioTrack thread; upstream `godotengine/godot#126555`). v1.0.1 keeps `loop_end` strictly inside the sample data, and also disables `quit_on_go_back` (Android Back/edge-swipe gestures no longer close the app) and moves edge controls inward. Upload `releases/janjikampung-v1.0.1-code2.aab` (versionCode 2) to supersede code 1.
- The release AAB has **not been uploaded to Play Console** — that step is manual and uses your Play account (no Play Developer API credentials exist on this machine). The `com.bagogoat.janjikampung` package ID and the upload keystore are permanent once the first AAB is uploaded.
- Audio is synthesised and plays without script errors, but was not auditioned by ear in this environment.
- No gamepad bindings (not required by the design).
- C (future expansions) is intentionally out of scope; only the day-1 fish rumour template is authored for play (three test-only IDs exist for the two-note cap tests).
