# Janji Kampung · Start in VS Code

Open the extracted **JanjiKampung** folder in VS Code. The folder containing this file is the intended Godot project root. Open Claude Code here with your configured DeepSeek Flash model. The design is already in place. No more Ludo export or prompt is needed.

## Paste once to start

```text
Read CLAUDE.md, docs/PROGRESS.md and docs/GAME_DESIGN.md in this folder. Build Janji Kampung here. Start with A1, run the existing rules tests, then create the actual playable 3D trip through A4. Save a checkpoint and test each step. Continue through B8 for version 1.0 as instructed in CLAUDE.md. Preserve the original design archive, use the tested rules, and report actual desktop and Android results separately. Begin implementation now.
```

## After an interruption

```text
Read CLAUDE.md, CONTINUE_HERE.md and docs/PROGRESS.md. Verify the existing work, run the tests and resume the first open step. Continue through version 1.0 without restarting. Update the checkpoint before stopping.
```

## What to expect

The starter contains the cleaned design, build instructions, a small GDScript rules module and its tests. The model will create project.godot and the playable scenes. No APK or ready-to-play game is included yet.

The first useful playtest is a rainy morning at home, the walk to the kedai, a choice about Zaleha’s fish, time with Lan at the titi, a trip home and a different greeting after sleep and reload. The player should recognise the way back from the bridge by sight.

The reference checks can run from this folder with a Godot 4 executable available on your PATH.

```sh
godot --headless --path . --script tests/test_rules.gd
```

Read [review decisions](docs/REVIEW.md) for tuning assumptions. Read the [live checklist](docs/PROGRESS.md) to see what is still outstanding.
