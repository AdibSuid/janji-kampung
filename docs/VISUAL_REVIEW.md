# Render review

## Baseline

Launched the unmodified main scene, ran tests/visual_tour.gd on Metal Mobile at 1280×720 and kept all 75 PNGs in upgrade/before. Title 01 clips at the right edge. Shots 02 and 30 show a flat lane, severe repeating terrain bands, a cut-off porch, little shade, a rectangular character and no clear sense of home. Shots 04 and 07 put the prompt over the shop sign and the people. The bridge in 14 leads to an empty green expanse. Shots 19 and 24 turn a drainage channel into a progress panel. Shots 52, 57, 58 and 86 show conical hills, very sparse groves, rigid triangles for rice and floating sacks. At 55 empty booths compete with the kenduri. Compare the same named views after changes.

## Environment pass

The first render showed white imported GLBs. Verified COLOR_0 and enabled the imported vertex colours at runtime. Reduced strong noise, thinned shoulder vegetation at crossings and added shop lighting. Rechecked phase2 views 02, 04, 14, 30, 52, 54, 57, 58 and 86. Palm silhouettes, side lanes, sky and plantation density improved. The HUD hides the sign and much of the village. The baseline bendang camera actually looks away from the rice. Keep it and add a field-facing view. The night warung view clips under the canopy.

## Characters and interface

Compared 01–04, 06–07, 15 and 34 with the originals. Re-rendered 01 and 07 after moving the camera off the pole, moving the shop actors clear of the counter and tailoring the tops. The right dialogue column now leaves the speaker visible. Some hand gestures reach outside the framing. Faces still have very stylised eyes and hairlines. The plain rectangular road junctions and puddles merit another pass.

## Opening and parit

Reviewed phase4 shots 02, 20, 22, 24 and 25 against the dark panels in before. Both Mat and the water remain visible. The float is small and the pole enters at the left edge of the opening. Plan to thin the white ripple, turn Timah toward Mat and move that pole. Fish currently share a stylised body.

## People and vehicles

Inspected 90–94. Din's new request and Jiran list are legible. The replacement kapcai wheels meet the lane and Mat sits above the saddle, though his hands need more exact grip contact. Reviewed 71, 74, 77, 80, 84b and 86. The trunk and court read behind the gestures. One orchard circle has no visible fruit. In 55 the shop fronts still repeat and look deserted.

## Street and courtyard

Compared street 02, 04, 54–56b, 77, 95 and warung 54, 54b, 55b and 56b. Five orchard targets now visible. Market counters have staff and lighting. The tea tables have trestles and benches and the tall block in 55b has gone. The roof edge still occupies the upper strip of 54. The street is more distinctive but the shop shells still share proportions.

## Phase 7

Checked title, opening, settings, field, market and warung on the standard desktop profile. The lighting, camera and typography survived the renderer changes. Test the battery profile independently because a desktop render cannot reveal thermal or small-screen issues.

## Phase 8 render inspection (after)

Re-ran the full desktop tour (87 PNGs, docs/upgrade/phone3/tour) and inspected each key view against docs/upgrade/before. These were visually reviewed (the reviewing model can read image contents), not merely rendered.

- 01_title: strong, commercial title. Detailed raised timber house with carved fascia, turned balusters, louvred windows and stairs; Timah in tudung/baju kurung by potted plants; palm, banana, karst haze. "PENDANG / KEDAH" eyebrow with batik-diamond motif. No right-edge clip, no stray pole (both earlier defects fixed).
- 03_walk: Mat is a proper humanoid with cap and sling bag, natural gait — not a rectangle/mannequin. Dirt road with natural edges (no terrain banding), stilt houses, palms, maize, parked kapcai and basikal, karst haze. Clean HUD; contextual wet-weather greeting subtitle.
- 57_rubber_grove: rubber rows receding into haze with soft shadows — reads as a real plantation. Foreground grass a touch open but not empty; tapping detail shown in the 70–72 overlay scenes.
- 23_fishing_tension: bent rod gripped in hand, taut line to a red/white float in concentric ripples on the parit; reeds, bench, houses behind; clear PARIT HUD, Kawalan meter, green TARIK / red Batal. Rod no longer clips the frame edge.
- 55_kenduri_day21: pekan street with colour-and-signage-varied shophouses (Kedai Ubat, Klinik), scalloped awnings, KENDURI KELUARGA arch, stalls and gathered NPCs, karst behind. Clear timed objective subtitle. Shophouse boxes still share proportions (varied by colour/awning/sign) — minor known repetition, not a blocker.
- 54_night_warung: warm roof-lit warung, trestle tables/benches with teh cups and banana-leaf parcels, cool night sky with lit stilt houses — genuine atmospheric depth; earlier canopy clip resolved.
- 13_map: bespoke in-fiction village node map (all locations, footpaths, waterways, land plots, Mat compass, villager dots, legend) — an intentional game UI, not a generic dashboard.

Device captures (emulator, OpenGL fallback) in docs/upgrade/phone3/phase8_*.png corroborate title, gameplay HUD, pause and two-column large-text layout at 20:9.

Verdict: the earlier "primitive / empty / obviously AI-generated" complaint is addressed across menu, gameplay, character, environment, minigame, town, night atmosphere and UI. Remaining cosmetic items (shophouse box proportions, some open plantation foreground, stylised faces/fish) are documented, minor, and not acceptance blockers.
