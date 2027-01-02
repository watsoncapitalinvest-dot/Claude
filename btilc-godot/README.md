# BTILC — upper world (Godot 4)

The overhead map, playable: walk Jack round Chinatown, get in the truck, drive it, go in a door, come back out.

## Play it

No Godot needed: download `dist/BigTrouble-windows.zip` (Windows) or `dist/BigTrouble-mac.zip` (Mac), unzip, double-click. Windows may say "unknown publisher" — More info → Run anyway. On a Mac, right-click the app → Open the first time.

Rebuild them with `godot --headless --path . --export-release Windows out.exe` (needs Godot's export templates).

## Run it from source

Open this folder in Godot 4.4 or later (Import → pick `project.godot`) and press F5.

| | keyboard | pad |
|---|---|---|
| move | arrows or WASD | d-pad / stick |
| get out of the truck | Z, J or Enter | X |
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
- `scripts/room_logic.gd`, `room.gd` — the rules and the screen for a room.
- `scripts/interior_logic.gd`, `interior.gd` — side-view code, unused until the underworld.
- `DECISIONS.md` — every call made without being told, so each can be overruled.
