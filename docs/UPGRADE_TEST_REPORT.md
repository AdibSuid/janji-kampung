# Local upgrade evidence

Godot 4.7.2 stable, Apple M5 Pro, Mobile Metal, 1280×720. Baseline launched and captured 75 views. Original rules 43, systems 352, integration 480 passed. Integration and windowed runs reported shutdown leaks. Raw logs under upgrade/before. Uncapped desktop FPS in probe order were 692.0, 661.3, 661.9, 610.7, 667.7 and 625.6. These measurements do not predict Android performance.

Phases 1–4 passed 888 checks per run. Phases 5–6 passed 928 each. The new cases use a synthetic previous-format slot and check state changes for five new promises. Verbose shutdown traced remaining headless warnings to AudioStreamPlaybackWAV and AudioStreamWAV objects. The phase6 desktop pass measured 578–649 FPS with 69–136 draws. The home view rose to 181,903 primitives.

Street and warung passed 933 each. Phase 7 passed 43 + 352 + 486 + 63. New checks include six non-looping effects, wet and dry footfalls, teleport silence and switching the rendering profile. The final run of these suites had no ObjectDB warnings. Automated audio checks cannot establish how the mix sounds on a phone.

## Phase 8 · delivery and device evidence

Recovery re-ran all four suites at HEAD 9c51e40 + working tree on Godot 4.7.2 (Metal, M5 Pro): rules 43, systems 352, integration 486, upgrade 63 = 944/944 passed, no SCRIPT ERROR, no ObjectDB leak. Logs under docs/upgrade/recover.

Desktop perf probe (Metal, mobile renderer, 1280×720): d1_overcast_home 664.5 fps / worst 15.3 ms / 124 draws / 182,689 prims; d4_rain_village_centre 688.8 / 2.6 / 95; d11_heavy_rain_titi 674.7 / 2.7 / 78; d2_bendang_harvest 688.1 / 2.5 / 109; d21_kenduri_pekan 694.0 / 2.8 / 98; d21_pasar_kenduri_eve 685.7 / 2.7 / 112. Home (porch) is the heaviest frame, consistent with the known porch geometry cost; still far inside budget on desktop. Desktop numbers do not predict Android.

Mobile layout (tests/phone_views.gd, large text 1.4 + large buttons + battery saver), windowed Metal, four landscape aspect ratios: 16:9 (1280×720), 18:9 (1440×720), 19.5:9 (1560×720), 20:9 (1600×720) — all reported "Off-screen controls and capture errors 0". The pause menu reflows to two columns at wide ratios so every control stays on-screen. Captures under docs/upgrade/phone3/<ratio>/.

Desktop visual tour (tests/visual_tour.gd): 87 PNGs, [tour] DONE, no errors. Captures under docs/upgrade/phone3/tour/. Visually inspected and compared to docs/upgrade/before — see VISUAL_REVIEW.md Phase 8 section.

Save isolation: every file in user:// is test-prefixed (test_int_*, test_tour_save, test_perf_save, test_phone_views). The real player prefix user://janji_kampung_save has no slot on this machine; no player data was touched. save_system.gd uses atomic temp→validate→backup→rename with SHA-256 payload checksums, .bak recovery, and verified v1→v2 migration.

### Android emulator (AVD jk_phone, Android 15 / API 35, google_apis, arm64-v8a, hw.gpu.enabled=no)
Fresh debug APK: builds/JanjiKampung-phase8-debug.apk — 30,256,949 bytes, SHA-256 5135f1cc199d5c0909ed020a6a586a78e293729ae7bdcb3d26fc357e1d23c7ca. Signer CN=Android Debug (debug keystore preserved), cert SHA-256 623a6295bb2cc8fffb470ea2c4eb18d46b37bb6a8fc401b471453a534b02cf57. package com.bagogoat.janjikampung, versionName 1.0.1, versionCode 2, targetSdk 36, native arm64-v8a. apksigner verify: VERIFIED. Previous APKs under builds/ and releases/ preserved.

Installed and launched on emulator-5582. Renderer path confirmed in logcat: Vulkan vkEnumeratePhysicalDevices returns zero devices → Godot built-in fallback "switching to OpenGL 3" → renderer gl_compatibility over ANGLE 2.1.1 (SwiftShader software Vulkan). No SCRIPT ERROR, no FATAL, no SIGSEGV for the game process. One benign "Failed to load cached shader, recompiling" on first GL launch.

Device gameplay verified by touch + screen capture (docs/upgrade/phone3/phase8_*.png):
- Title renders (phase8_launch.png); Continue button shows real "Sambung — Hari 1, 07:00" (stale-Continue fixed, save persisted across reinstall).
- Tap Sambung → live gameplay with full HUD, joystick, Tidur button, all controls within 20:9 usable area (phase8_gameplay.png).
- Android Back → Pause ("Jeda", clock paused), app NOT closed, process alive (phase8_back_pause.png).
- Resume → gameplay; HOME background → process survives; re-launch → same process resumed, no restart (phase8_resume.png). Full lifecycle, no crash — v1.0.1 WAV loop fix holds.

Emulator sustained frame time ~83 ms (~12 FPS) is SOFTWARE rendering (SwiftShader, no GPU in AVD); it measures the CPU GL translator, NOT device performance. Physical-device rendering and FPS are UNVERIFIED (no physical device available). On real hardware with a Vulkan driver the native Mobile renderer would be used; emulator behaviour does not generalise to physical devices.
