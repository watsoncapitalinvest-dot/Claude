# BTILC — upper world (Godot 4)

The overhead map, playable: walk Jack round Chinatown, get in the truck, drive it, go in a door, come back out.

## Play it

No Godot needed: download `dist/BigTrouble-windows.zip`, unzip, double-click `BigTrouble.exe`. Windows may say "unknown publisher" — More info → Run anyway. (A Mac build exports the same way with the macOS preset; it is too big to keep in this repository.)

Rebuild them with `godot --headless --path . --export-release Windows out.exe` (needs Godot's export templates).

## Run it from source

Open this folder in Godot 4.4 or later (Import → pick `project.godot`) and press F5.

| | keyboard | pad |
|---|---|---|
| move | arrows or WASD | d-pad / stick |
| get out of the truck | Z, J or Enter | X |
| go down (at the lift or the stairs) · punch | Z, J or Enter | X |
| kick | X or L | B |
| jump | Space or K | A |
| duck | down | down |
| through a door, into a lift, up a ladder | up | up |
| swap Jack and Wang | C or Tab | Y |
| back to the menu | Esc | Start |

Walk into the truck to get in. Stand at a door and push toward it to go in; walk back out through the doorway at the bottom of the room. On a touchscreen a pad and buttons appear.

## Test it

    godot --headless --path . --import      # once, after cloning
    godot --headless --path . -s tests/run_tests.gd

## What is where

- `map/`, `lantern/`, `vehicle/`, `data/locations.json`, `data/facades.json` — the handoff's art and data, unaltered (the map is cut into four tiles).
- `masks/upper.png`, `data/upperworld.json` — **generated**. Where Jack can walk (red channel), where the truck can drive (green), and the doors. Rebuild after any map change:
  `python3 tools/build_upperworld.py <path to BTILC_Current>`
- `scripts/world_logic.gd` — every rule of the map, no nodes in it. `scripts/upper_world.gd` draws it.
- `rooms/`, `masks/rooms/`, `data/rooms.json` — the twelve top-down rooms; masks and data are **generated** by `python3 tools/build_rooms.py <path to Interiors>`, which holds each room's floor plan.
- `cast/` — the Lo Pan and Three Storms pack, unaltered. `data/cast.json` says who stands in which room.
- `under/`, `swim/`, `data/underworld.json` — the underground strips, Jack's swim sheet, and the routes, ledges and fights; the JSON is **generated** by `python3 tools/build_underworld.py <Underworld> <Swim> <Allies> <Priority_1> <Film> <Side_Locations>`.
- `allies/`, `round2/` — the allies pack and the Round 2 pack, unaltered.
- `docs/art-brief.txt` — what is still asked of the graphics AI.
- `scripts/under_logic.gd`, `under.gd` — the rules and the screen underground.
- `scripts/room_logic.gd`, `room.gd` — the rules and the screen for a room.
- `scripts/interior_logic.gd`, `interior.gd` — the old stand-in room, unused.
- `DECISIONS.md` — every call made without being told, so each can be overruled.
