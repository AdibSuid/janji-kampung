# Janji Kampung · Build checklist

> For the current work see UPGRADE_CONTINUE.md in the project root and docs/UPGRADE_PROGRESS.md. The previous milestones below are historical. Keep all builds local.

**Current state** · Version 1.0 implemented (milestones R0, A1–A4, B1–B8). Verified on desktop (headless + windowed); Android debug APK exported, signed and signature-verified; **on-device Android testing is outstanding** (no device attached). C is future scope and not started.

| ID | Playable or testable result | Status | Evidence |
|---|---|---|---|
| R0 | Starter GDScript helpers pass 43 checks in headless Godot. Rerun locally. | **Verified** | Godot 4.7.2: `Kampung rules: 43/43 checks passed` (exit 0). `game/core/kampung_rules.gd` and `tests/test_rules.gd` unchanged. |
| A1 | Play as Mat from the porch, walk home → kedai → titi in about 60 seconds of motion. Touch movement and camera coexist. Return home without markers. | **Verified (desktop/headless)** · device run pending | `tests/test_integration.gd`: 35 s walk home→kedai (≈136 m, clock +34 min), 25 s kedai→titi (clock ≈ 60 min), parit bank blocks walking, titi bridge crossable, raw multi-touch test (joystick finger 0 + camera finger 1 + action finger 2 simultaneous), home return with no objective markers (only a subtle toggle-able tutorial arrow). Visual: `docs/screenshots/02_start.png`. |
| A2 | Timah, Din, Zaleha and Lan appear on schedule. Hold Dengar, confirm or decline, review Janji and handle a deadline, extension or apology. | **Verified (desktop/headless)** · device run pending | Integration: real 3.2 s HUD hold records the note (1.2 s release records nothing), Zaleha's need line, three choices, deadline confirmation (Hari 2, 11:00), accept; ledger pauses the clock; reschedule once to Hari 3 11:00; miss at the 11:00 clock tick (trust −1); Conversation C (Maaf / Saya kena pi dulu) → repaired (trust 0). Systems: full promise matrix incl. floor/cap/boundary. Visually: `docs/screenshots/07_zaleha_choices.png`, ledger in tour. |
| A3 | Fish at the parit, see ripples and bite feedback, deliver or sit with Lan. Resolve a full bag without losing the fish. | **Verified (desktop/headless)** · device run pending | Integration: drag-cast → wait → bite → tension hold loop → landed (30 min); no bite 10 min; cancel before/after bite 10/20 min; blocked high-water sungai costs nothing; full bag → pickup at spot, disabled action while full, collected once after freeing a slot. Lan lepak scene (+20 min, `M_LAN_LEPAK`, no money) and warm day-2 greeting. Ripples/bite visuals in tour shots 20–25; tension UI has ✓/✗ words. |
| A4 | Sleep, save, close, reload and verify kept, no catch, never volunteered and friend-only outcomes. Attempt Android debug export and device test. | **Verified (desktop/headless) for the four routes and reload** · **APK exported & signature-verified** · **device test BLOCKED (no device attached)** | Integration: deliver→kept→autosave→title→continue→thanks line & no double reward; accepted-no-catch→sleep→still active→reschedule/miss/repair; never-volunteered→neutral "Pagi, Mat. Hang dah makan?"; friend-only→warm Lan greeting; RNG sequence preserved across reload. `builds/JanjiKampung-debug.apk` (28.7 MB, arm64-v8a, v2+v3 signed, no INTERNET permission). Install/launch/gameplay on hardware not performed. |
| B1 | Walk remaining map and shortcuts. Park and recover safely. | **Implemented & verified (desktop/headless)** · device run pending | Whole map built (pekan, groves, bendang, surau, bengkel, takraw/padang, sungai + bridges, anak sungai bridge, kenduri canopy). Integration: batas gate physics (closed high water, open walkers on normal water, blocks vehicles); surau footpath (bicycle ≤ 2.1 m/s pushed, kapcai blocked); pause → Kembali ke jalan (+10 min) to nearest parking, loses nothing; Panggil basikal at home (+30 min) returns vehicle and cargo. Visual: tour shots 50–63, 61b, 51b. |
| B2 | Show wetness, weather, water and staggered paddies. Verify days 1, 3, 4, 11 and 13. | **Implemented & verified** (logic + desktop visuals) · device run pending | Systems: day 1 overcast/wet/high; day 4 rain → wet, normal water, batas open, no rubber; day 11 heavy → high water; day 13 dry/normal; fields A/B/C staggered cycles. World sync: puddles, darker overcast/rain lighting, raised muddy water mesh, rain streaks (light/heavy), sky/fog/dusk/night, rice MultiMeshes recoloured/scaled young/growing/ready, jentuai. Visual: shots 02, 51, 51b, 52, 53, 54. |
| B3 | Ride bicycle and kapcai, transfer cargo and recover a spill. | **Implemented & verified** (spill through Rules + GsSpill roll; full physics-triggered spill not automated) · device run pending | Integration: ride/dismount both vehicles (real physics + speed), parking name, cargo panel bag ↔ front/rear racks, base rack cap 2, upgrade to 3, `GsSpill` true at imbalance 3 on wet dirt / false when balanced, RM0, kapcai/bag/handling upgrades. Visual: vehicles at home, cargo proxies. |
| B4 | Tap and collect, load sawit, help Suri harvest. Checkpoint after each. | **Implemented & verified** · device run pending | Rubber: stroke overlay (6 s, 2 strokes) +10 min, 180-min latex timer incl. sleep, collect → bag, rainy disabled. Sawit: 3 clusters in 10 s +30 min, loads to nearby bicycle/kapcai rack else waits (max 2 waiting, 2/day). Fruit: 3 of 5 clusters +15 min, 2/day, full-bag handling. Suri harvest: free-roam Angkat/Letak ×3, carry slows walking, jentuai + fenced lane, RM8 + 60 min once per field per day, cancel = no pay/no time. Visual: 71, 72, 74, 77, 80, 85, 86, 87. |
| B5 | All six neighbours follow schedules, remember choices and offer invitations. | **Implemented & verified** (schedules + dialogue variants tested; not every line exercised in-game) · device run pending | Systems: normal + rainy schedules for all six, 22:00 absence, day-21 kenduri. Integration: Lan lepak memory/warm greeting; Zaleha kept/missed/repaired lines & shared meal at trust ≥ 1; Timah day-1 line, evening meal invitation, days 15–20 prep + contributions; Suri harvest offer/memory; Rahim upgrade offer; Din lepak/meal/shelter; takraw only at court in dry weather; Suri at home in rain. |
| B6 | Trade, upgrade, gather fruit, join takraw or lepak, visit pasar malam, recover at RM0. | **Implemented & verified** · device run pending | Integration: kedai sell totals (fish/latex/fruit), workshop upgrades, fruit gathering, takraw (+30 min, memory, no money), Lan lepak, pasar malam stalls (days divisible by 3, 18:00–22:00) → pasar shop panel, RM0 fishing/selling. Shop UI screenshots 43–45. |
| B7 | Attend kenduri with either contribution or none. Early sleep cannot skip the event. Continue on day 22. | **Implemented & verified** · device run pending | Integration: early sleep day 21 → stop at 18:00 → welcome → attendance saved once → pending sleep resumes → day 22 07:00 with cash/bag/upgrades/memories intact; reload at interruption; auto-sleep at 23:00 path; voluntary attendance from 12:00 stays on day 21; fish + setup contributions change the event line; no second welcome; day-22 fishing available. Systems: repeated guard tests. |
| B8 | Polish, accessibility, regression tests, profiling, debug APK, test notes and run instructions. | **Done on desktop; device profiling pending** | Settings (11 options) applied live & persisted; settings/guide/wake/confirm screens; test report (`docs/TEST_REPORT.md`), asset credits, README, 75-shot visual tour, desktop perf probe (530–675 FPS uncapped, 87–180 draw calls), debug APK exported & verified. On-device FPS not measured. |

| Play | Play Store release: upload key outside repo, encrypted backup, signed AAB + APK, listing assets, privacy policy at https://adibsuid.github.io/janji-kampung/privacy/, Console guide. Owner uploaded **v1.0.0 (code 1)** to Closed testing; it closed itself after a few seconds on Android. **Fixed in v1.0.1 (code 2)**: confirmed root cause on an Android 15 emulator (looping WAV `loop_end == frames` → SIGSEGV in AudioTrack thread, godotengine/godot#126555), fixed `loop_end = frames - 1`, stopped Back/edge-swipe from exiting the app, added regression tests. | **v1.0.1 built, signed and emulator-verified; owner to upload code 2 to supersede code 1; physical-device gameplay still pending** | `releases/janjikampung-v1.0.1-code2.aab` (26 869 177 B, SHA-256 `ea27f017…fb41`) + `.apk`; emulator: v1.0.1 release APK alive 60+ s, 0 crashes, Back/edge-swipe safe (v1.0.0: SIGSEGV in ~2 s). Tests: rules 43/43, systems 352/352, integration **480/480** (incl. `test_audio_stream_safety`, `test_android_back_navigation`). Details: `docs/TEST_REPORT.md` §4. |

## Evidence commands (run from the project root)

```sh
godot --headless --path . --script tests/test_rules.gd                     # 43/43, exit 0
godot --headless --path . --script tests/test_systems.gd                   # 352/352, exit 0
godot --headless --fixed-fps 60 --path . -s tests/test_integration.gd      # 480/480, exit 0
godot --path . --resolution 1280x720 -s tests/visual_tour.gd -- /tmp/jk_tour   # 75 PNGs
godot --path . --resolution 1280x720 --disable-vsync -s tests/perf_probe.gd   # desktop fps table
godot --headless --path . --export-debug "Android Debug" builds/JanjiKampung-debug.apk
tools/export_play.sh 1.0.1 2        # signed Play AAB + release APK -> releases/, verified
```

## Checkpoints saved during this build

1. Core simulation — `game/core/{game_data,game_state,save_system}.gd`, `tests/test_systems.gd` (352 checks).
2. World, characters, camera, player, vehicles — procedural mesh kit, kampung world, human rig, vehicle rigs.
3. UI layer — HUD/touch controls, dialogue box, activity overlay, menus, ledger/bag/map/shop/cargo panels.
4. Orchestrator — `game/main.gd` + `game/main.tscn` wiring every system; dialogue, activities, riding, sleep/wake, kenduri.
5. First-trip route verified end to end (visual tour + integration).
6. Activity checkpoint: rubber tapping; fruit gathering; sawit picking & load; takraw.
7. Activity checkpoint: paddy harvest with Suri (free-roam lift/place, cancel).
8. Version 1.0 regression: rules 43/43, systems 352/352, integration 401/401 (480/480 after the v1.0.1 tests were added), perf probe, Android debug APK export + signature verification.
9. Documentation: README, TEST_REPORT, ASSET_CREDITS, PROGRESS, CONTINUE_HERE, screenshots.
10. Google Play release: upload key created (outside repo) + encrypted backup, upload-key-signed AAB and release APK built and verified (`releases/`), listing assets + texts + privacy policy + Play Console guide (`docs/PLAY_STORE_RELEASE.md`). Privacy policy + landing page published on GitHub Pages (public repo AdibSuid/janji-kampung).
11. v1.0.1 hotfix: launch crash reproduced on Android 15 emulator (SIGSEGV in AudioTrack thread from looping WAV `loop_end == frames`), fixed in `game/audio/audio_manager.gd` (`loop_end = frames - 1`), Android Back/edge-swipe no longer exits the app, edge controls moved inward, 480 integration checks, release v1.0.1 (code 2) built + signed + emulator-verified.

## Outstanding (manual)

- Upload `releases/janjikampung-v1.0.0-code1.aab` in Google Play Console (Internal testing → verify upload-key fingerprints → test → promote to Production) following `docs/PLAY_STORE_RELEASE.md`; host `docs/privacy/index.html` (GitHub Pages: https://adibsuid.github.io/janji-kampung/privacy/) at a public URL first.

## Outstanding (device-only)

- Install and launch `builds/JanjiKampung-debug.apk` on an authorised Android device; run the four first-trip outcomes, day-21 early sleep, day-22 free play, background/kill save recovery, touch feel & safe area; measure rain / harvest / kenduri FPS and record device model + renderer in `docs/TEST_REPORT.md`.
- A human playtest of audio balance and the feel of walk speed (4 m/s) and fishing tension timing.

Keep pending checks visible until performed.
