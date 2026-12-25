# Upgrade checkpoint

Phase 8 complete and verified; production release v1.1.0 (code 3) packaged and verified. Read docs/UPGRADE_PROGRESS.md (section 8), docs/UPGRADE_TEST_REPORT.md (Phase 8), docs/VISUAL_REVIEW.md (Phase 8) and docs/PLAY_STORE_RELEASE.md (v1.1.0 release facts).

## Production release v1.1.0 (code 3) — built 2026-12-26
- 944/944 regression checks passed before export.
- AAB: releases/janjikampung-v1.1.0-code3.aab — 28,367,363 bytes, SHA-256 c351d2f9d33d258a5ccace621d0ce3f0a7627d45271035ed7ed1d430efdd7533 (upload this to Play Console).
- APK: releases/janjikampung-v1.1.0-code3.apk — 79,711,237 bytes, SHA-256 d0b2e8cb06ddae023308aab11d9544c9188b881a91733bc4cdd1bf78c9e58184.
- Both signed with the existing upload key (CN=Janji Kampung, SHA-256 D3:C6:DD:CD...EE:40). No new key. Package com.bagogoat.janjikampung, versionCode 3, versionName 1.1.0, targetSdk 36, minSdk 29, arm64-v8a, not debuggable, no permissions.
- AAB/APK signatures VERIFIED; bundletool 1.18.3 validate + universal build OK; release APK installed and smoke-tested on the Android 15 emulator (launch, New Game, no crash), then uninstalled.
- Previous releases (v1.0.0 code1, v1.0.1 code2 — AAB+APK each) preserved. export_presets.cfg restored to committed code 2 / 1.0.1.
- NOTE: tools/export_play.sh's version-patcher does not edit the `[preset.N.options]` version lines; set version in export_presets.cfg directly (or fix the patcher) when building the next release.
- Nothing uploaded or published. Manual Play Console upload steps are in docs/PLAY_STORE_RELEASE.md.

## Current state (phase 8 — delivered, device-verified on emulator)
- Branch main at 9c51e40 + working tree (uncommitted upgrade). Godot 4.7.2, Metal/M5 Pro desktop.
- Automated: 944/944 pass (rules 43, systems 352, integration 486, upgrade 63). Command: `bash tools/regression.sh <tag>`.
- Desktop perf: 664–694 fps, worst 15.3 ms (home scene). `godot --path . --resolution 1280x720 --fixed-fps 60 --disable-vsync -s tests/perf_probe.gd`.
- Visual tour: 87 PNGs, inspected. `bash tools/capture.sh <tag>` (runs windowed Metal, needs a GUI session — NOT --headless).
- Mobile layout: zero off-screen controls at 16:9/18:9/19.5:9/20:9 (large text + large buttons + battery saver).
- Fresh APK: builds/JanjiKampung-phase8-debug.apk (30,256,949 bytes, SHA-256 5135f1cc199d5c0909ed020a6a586a78e293729ae7bdcb3d26fc357e1d23c7ca), debug-signed, com.bagogoat.janjikampung v1.0.1 code 2, arm64-v8a. Previous builds preserved.
- Emulator AVD jk_phone (Android 15/API 35, arm64, hw.gpu.enabled=no): launch, touch gameplay, Back→Pause, resume, background/restore all verified, no crash. Renderer falls back Vulkan→OpenGL (emulator has no Vulkan ICD).

## Known / unresolved
- Physical-device rendering + FPS UNVERIFIED (no device). Emulator FPS (~12) is software SwiftShader only — do not quote as device performance.
- Minor cosmetic: shophouse boxes share proportions; some plantation foreground is open; stylised faces/fish. Not acceptance blockers.
- The two external briefs (Janji-Kampung-Senior-Review.md, Janji-Kampung-Upgrade-Prompt.txt) remain MISSING from disk/Git/filename search.

## Exact next task (optional, if continued)
1. Run builds/JanjiKampung-phase8-debug.apk on a physical arm64 Android device; confirm native Vulkan rendering and sustained 30 FPS; record device evidence separately.
2. If device profiling flags the home/porch scene, add porch LOD / reduce prims (home was 182,689 prims / 124 draws on desktop).
3. Optional art polish: vary shophouse forms (not just colour/awning), add plantation ground detail.

## Commands to resume (Android)
```
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
export JAVA_HOME=/Library/Java/JavaVirtualMachines/temurin-21.jdk/Contents/Home
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$JAVA_HOME/bin:$PATH"
# build debug APK (preserve prior): godot --headless --path . --import ; godot --headless --path . --export-debug "Android Debug" "$PWD/builds/JanjiKampung-phase8-debug.apk"
# emulator: emulator -avd jk_phone -gpu swiftshader_indirect &   (this AVD has no host GPU)
adb install -r builds/JanjiKampung-phase8-debug.apk
adb shell am start -n com.bagogoat.janjikampung/com.godot.game.GodotAppLauncher
adb exec-out screencap -p > /tmp/jk.png
```

## Guardrails (unchanged)
Preserve the local player slot (never used in tests — all slots are test-prefixed), signing config, releases/ and docs/upgrade/before. Keep the Android WAV loop bound (audio_manager.gd `loop_end = maxi(n-1,1)`) and Back handling (main.gd NOTIFICATION_WM_GO_BACK_REQUEST, quit_on_go_back=false). Application id com.bagogoat.janjikampung. Never push, publish, upload or replace a user installation. Optional route to day 22 preserved.
