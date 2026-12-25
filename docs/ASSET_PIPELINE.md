# Local production

Godot 4.7.2 and Blender 5.2.2 LTS are installed. The original project generated meshes and PCM at runtime, with a single main scene, no imported character assets, and a water shader embedded in world.gd. Keep original sources, generator settings and import sidecars. Docs and source-only assets stay outside the Android pack.

Run Blender in background from this root with --factory-startup --python-exit-code 1 -P art/landscape.py. atelier.py builds metre-scale meshes, bakes corner pigments in sRGB and exports one material per GLB. The script and .blend files under art/ are original source. Run godot --headless --import after regeneration. The GLB data is linear, so imported meshes use a separate vertex material from the procedural sRGB geometry.

Run the same Blender command with art/people.py for the cast. Named bones have an upright local Y axis. Each mesh is weighted to the same hierarchy, with blended rings at elbows and knees. human.gd builds two keyed clips in an AnimationLibrary and blends through AnimationTree. Additional joint rotations respond to activity state and wheel speed. Changing rest axes requires updating the pose code.

Run Blender with art/transport.py to generate basikal, kapcai, roda_besi, roda_moto, guni and jentuai. Wheel origins are local axles. VehicleRig places two instances and rotates them using travel speed. The carry pose and the pile on the batas reuse guni.

art/halaman.py exports the hens, chicks, ribbed flowerpot, trestle table with coffee and banana-leaf packets, kettle and curry cauldron. The regular people.py run includes four supporting cast members. Use -- --extras after the script argument to rebuild just the supporting cast.
