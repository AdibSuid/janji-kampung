# Upgrade log

## 0 · Baseline at 9c51e40

Read CLAUDE, README, GAME_DESIGN, REVIEW, PROGRESS and TEST_REPORT. No pre-existing AGENTS file. The named Senior Review and Upgrade Prompt were absent from the checkout, Git path history and local filename search. Requested copies. Working against the nine phases in the user request and the existing design. Recorded a separate test-only v1 slot from the original code. No changes to release assets or credentials.

Investigate floor collisions counted as vehicle impacts, rider facing, repeated spill rolls, save overwrite and fallback, invisible harvest collision, harvest payment before elapsed time saves, background activity rollback and introductory timers. Next implement and test the fixes and migration.

## 1 · Simulation fixes

Added schema 2, verified a captured v1 slot and preserved its bytes as backup. New play writes a validated slot. Fractional time survives load. Restored position and cast RNG on interruption, cleared cancelled barriers, settled harvest time with pay, corrected rider yaw and wall detection, applied wet track speeds, limited spill rolls to actual dirt turns and removed per-frame chain sound. All original suites and 13 new checks passed via bash tools/regression.sh phase1. Shutdown ObjectDB warnings still need investigation. Next replace the landscape, groves, porch and shops and capture matching views.

## 2 · Environment

Blender landscape GLBs and editable sources, clustered MultiMeshes, staggered groves, animated paddy, new raised houses, fabric and verandah detail, stocked shop, atmospheric sky, mottled ground, banks, water and night lighting. Fixed mixed UV submission and disabled vertex colours found in the first rendered pass. Reran the tour and 888 checks successfully. Next replace characters, camera and HUD. Open issues include angular puddles, flat terrain and cutoffs at long viewing distances.

## 3 · Cast, camera and interface

Seven original weighted GLB characters and Blender sources share a 13-joint rig and runtime AnimationTree. Blended locomotion, elbow and knee articulation, pedalling and pose layers. Reframed conversations and title on the live world. Reduced HUD occlusion and repeated notifications. Rig and first interface passes ran all 888 checks. The tour exposed counter clipping and a pole in the title, corrected by moving both shop positions and recomposing the title. Fixed stale tour slots and added 52b/52c field and porch captures. Next connect the opening and rod, float and line to the live world.

## 4 · Opening and fishing

Short interruptible move from Timah to the lane with spoken text, drip and bird cues. Live bank view, rod attached to the right hand, projected drag area, moving line, ripples, nodding float, struggling fish and compact tension display. Connected the missing world reference and corrected the anak sungai target. Phase 4 ran all 888 checks, including blocked water, cancellation and full bag. Next expand voluntary promises and village routines.

## 5 · Neighbours

Added five individual stories, two new Bisik leads, state-specific conversations, source and item validation, distinct memories, a Jiran ledger, schedule-aware markers and autonomous local walking and working. Separated the warung positions and corrected Timah's facing. Added 40 simulation checks covering each new transaction. bash tools/regression.sh phase5 passed 43 + 352 + 480 + 53 checks. The tour now covers Din's request, Jiran and two side views of the vehicles. Next author open wheels and vehicle frames, replace the jentuai, connect activities to the live scene and check rider seating.

## 6 · Transport and field work

Added hand-shaped vehicle bodies, separate wheel sets, carried sacks, tracked combine, marked rubber panels and a projected court and orchard interaction. The first tour completed and all 928 checks passed. One fruit sits behind a branch. Pasar and kenduri bodies stay solid out of hours. Next fix both, dress the five-foot ways and add working market residents.

## 6 · Community pass

Both market rows sell goods, event barriers now follow the opening calendar, and feeding Timah's chickens takes five minutes once a day. Three broods, market sellers, two walkers, kenduri guests, awnings, signs, pots, a new kawah and tea setting. Fixed concealed fruit, unsupported benches, roof camera and night stall lighting. Street and warung tours and 933 checks per pass completed. Next integrate location sounds, frame profiles, foliage distance budgets and mixer shutdown.

## 7 · Audio and frame budget

Added six PCM sounds and distance-based footsteps. The ambience bus now handles stream sounds, birds, wet roof, cups, chickens and night insects separately from movement. Cached synthesis across scene loads. Corrected the isolated reload harness to clear slots only before fresh runs. The first pass after cleaning filenames removed a slot needed for two cold-reload tests. Moved cleanup to fresh game creation, reran all 944 checks and verified no shutdown leak warnings after draining the threaded mixer. Added selectable frame limits, native-res UI, dynamic 3D scale and shorter shadow, rain and foliage budgets. Next run phase 8 import, Android build, isolated emulator, fresh desktop evidence and visual sign-off.

## 8 · Delivery, device verification and visual sign-off

Recovered the interrupted state: branch main at 9c51e40 with the full upgrade in the working tree. Re-ran all four suites — 944/944 passed (43+352+486+63), no errors, no ObjectDB leak. The two external briefs (Senior Review, Upgrade Prompt) remain absent from disk, Git history and filename search; recorded missing and proceeded on the handover.

Resolved the final Codex investigation (main.gd map/sync/hint): no defect — _sync/_sync_player/update_map_if_open/_update_hint are the per-frame HUD-waypoint and world-map refresh path; it runs clean (944 checks, no runtime errors on desktop or device).

Diagnosed the Android black-screen root cause from live logcat: the game requests Vulkan (project renderer=mobile); on the emulator vkEnumeratePhysicalDevices returns zero devices (no hardware Vulkan ICD — SwiftShader via ANGLE), so Godot's built-in fallback switches to OpenGL 3 / gl_compatibility and renders correctly. Cause is emulator GPU translation, not a project defect; it does not imply the same on physical devices with a real Vulkan driver. Left renderer=mobile (keeps native Vulkan on real hardware, auto-GL fallback where Vulkan is unavailable).

Built a fresh signed debug APK (builds/JanjiKampung-phase8-debug.apk), preserving the previous builds. Verified signature (debug keystore), package id, version and SHA-256. Installed and launched on the Android 15 emulator and verified by touch: title render, Continue (save persisted, stale-Continue fixed), gameplay + HUD at 20:9, Android Back→Pause without closing, resume, background/restore lifecycle — no crash. Confirmed the mobile layout zero-error result across 16:9/18:9/19.5:9/20:9 and inspected the desktop tour and device captures for visual sign-off.

Protected throughout: no player slot touched (all saves test-prefixed), WAV loop bound and Back handling intact, application id and keystore preserved, docs/upgrade/before untouched, nothing pushed or published.

Known limitations: physical-device rendering and FPS unverified (no device); emulator FPS is software-rendering only; minor cosmetic repetition in shophouse proportions and some open plantation foreground. Next (optional): run on a physical arm64 Android device to confirm native Vulkan rendering and sustained 30 FPS; consider shophouse form variation and porch LOD if device profiling flags the home scene.
