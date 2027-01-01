# BTILC — upper world (Godot 4)

The overhead map, playable: walk Jack round Chinatown, get in the truck, drive it, go in a door, come back out.

## Run it

Open this folder in Godot 4.4 or later (Import → pick `project.godot`) and press F5.

| | keyboard | pad |
|---|---|---|
| move | arrows or WASD | d-pad / stick |
| get out of the truck · punch | Z, J or Enter | X |
| jump (indoors) | Space or K | A |
| kick (indoors) | X or L | B |

Walk into the truck to get in. Stand at a door and push toward it to go in. On a touchscreen a pad and buttons appear.

## Test it

    godot --headless --path . --import      # once, after cloning
    godot --headless --path . -s tests/run_tests.gd

## What is where

- `map/`, `lantern/`, `vehicle/`, `data/locations.json`, `data/facades.json` — the handoff's art and data, unaltered (the map is cut into four tiles).
- `masks/upper.png`, `data/upperworld.json` — **generated**. Where Jack can walk (red channel), where the truck can drive (green), and the doors. Rebuild after any map change:
  `python3 tools/build_upperworld.py <path to BTILC_Current>`
- `scripts/world_logic.gd` — every rule of the map, no nodes in it. `scripts/upper_world.gd` draws it.
- `scripts/interior_logic.gd`, `interior.gd` — the stand-in room behind each door.
- `DECISIONS.md` — every call made without being told, so each can be overruled.
