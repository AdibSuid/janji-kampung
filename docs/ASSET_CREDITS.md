# Asset credits and provenance — Janji Kampung 1.0

**Summary:** every visual, audio and textual asset in this project is original work authored for this game and produced locally inside the repository. No third-party models, textures, sound files, music, fonts, plugins or paid services are included or downloaded at runtime.

| Asset class | Where it lives | How it was made | Licence / provenance |
| --- | --- | --- | --- |
| 3D environment meshes (terrain plates, roads, bridges, water works, houses, kedai, warung, bengkel, surau, takraw court, bendang dikes, trees, palms, shophouses, pasar stalls, kenduri canopy, vehicles' static parts, utility poles, hills) | Built at runtime by `game/world/world.gd` using `game/world/mesh_kit.gd` (`MeshBuilder`) | Procedural low-poly primitives (boxes, gable roofs, cylinders/cones, low-poly spheres/ellipsoids, beams, ribbons) with flat per-face vertex colours. Large flat facets, solid colours, dusty teal / curry-yellow / sambal-red accents. | Original, generated in-engine by this project. No external mesh files. |
| Characters (Mat, Mak Cik Timah, Lan, Pak Din, Mak Cik Zaleha, Abang Rahim, Kak Suri) | `game/world/human.gd` | Procedural humanoid rig assembled from boxes/spheres/cylinders with distinct silhouettes: Mat (teal shirt, cap, yellow sling bag), Timah (selendang scarf, sarong colours), Lan (red jersey, cap), Din (white kopiah, white shirt, sarong green), Zaleha (pink hijab, purple baju kurung), Rahim (apron, tool belt, towel), Suri (conical caping hat, olive sleeves). Poses are procedural transform animation. | Original, generated in-engine. |
| Vehicles (bicycle, kapcai), jentuai harvester, perahu | `game/world/vehicle_rig.gd`, `game/world/world.gd` | Procedural frames, wheels, baskets, racks, cargo proxies. | Original, generated in-engine. |
| Rice plants, grass tufts, canopy trees | `game/world/world.gd` (`MultiMesh` instances) | Crossed-quad blade meshes with per-instance colour and scale; no per-plant scene nodes. | Original, generated in-engine. |
| Water surfaces | `game/world/world.gd` (`_make_water_material`) | Custom Godot spatial shader written for this project (ripple stripes, shallow/deep/muddy/foam mix, small vertex wave, high-water tint). | Original shader source in repo. |
| Sky, lighting, rain, puddles, ripples | `game/world/world.gd`, `game/world/mesh_kit.gd` | `ProceduralSkyMaterial` with per-weather colours, `DirectionalLight3D`, `WorldEnvironment` fog/tonemap, `CPUParticles3D` rain streaks, cylinder puddle meshes, pooled torus ripple meshes. | Built-in engine primitives configured in code. |
| UI art | `icon.svg`; all UI drawn with `Control` theme overrides and custom `_draw` code (`game/ui/ui_kit.gd`, `hud.gd`, `menus.gd` — title art and map canvas) | Hand-authored SVG app icon; the title illustration (sky bands, hills, paddy, stilt house, utility poles, dripping roof line) and the village map are drawn procedurally in `_draw`. | Original, authored in repo. |
| Fonts | Godot default fallback font (`ThemeDB.fallback_font` / project default) | Engine-provided default (Open Sans / Noto subset embedded with Godot). No font files added by this project. | Bundled with Godot Engine (MIT licence, © Godot Engine contributors). |
| Audio — ambience, drips, birds, rain, kapcai engine, splashes, reel ticks, chop, pluck, success/fail/coin stings, kenduri motif | `game/audio/audio_manager.gd` | Synthesised at startup into 16-bit PCM `AudioStreamWAV` buffers using sine/frequency sweeps, filtered noise and envelopes computed in GDScript. | Original synthesis code in repo; no sample files. |
| Dialogue, rumour text, UI strings | `game/core/dialogue.gd`, `game/core/game_data.gd`, UI panels | Written for this project in colloquial Kedah Malay (with the exact lines specified in `docs/GAME_DESIGN.md`). | Original text. |
| Design documents | `docs/GAME_DESIGN.md`, `docs/REVIEW.md`, `archive/LUDO_ORIGINAL.md`, `CLAUDE.md`, `START_HERE.md` | Provided with the project starter; preserved. `archive/LUDO_ORIGINAL.md` is untouched source material. | Provided by the project owner. |

## Tools used to produce assets

- **Godot Engine 4.7.2 stable** (MIT) — runtime engine and editor/importer.
- **Android SDK build-tools 36.0.0 / platform-tools / platforms 35 & 37**, **Temurin JDK 21**, **keytool** — only for packaging the debug APK (not part of the game content).
- **Godot 4.7.2 stable export templates** (MIT), fetched from the official Godot release page for Android export only.

No generative image/audio services, stock libraries, purchased packs, or AI content services were used.
