# Night Shift (placeholder name)

An engine for an overhead-city / side-view-stage action game with four swappable
characters, capture and rescue. Everything on screen is a coloured block and every
name, level and number is a placeholder meant to be replaced.

## Run

    cd night-shift
    python3 -m http.server 8080      # then open http://localhost:8080

It has to be served over http; opening index.html from disk will not load the JSON.

    node test/run.mjs                # all tests, no dependencies

## Controls

| | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Move, climb, crouch | arrows / WASD | d-pad or stick | left stick |
| Jump / swim stroke | Space or K | A | JUMP |
| Attack (hold up or down to aim) | Z or J | X | ATK |
| Sub-weapon | X or L | B | SUB |
| Swap character | Shift, Q or Tab | RB | SWAP |
| Party screen / pause | Enter or Esc | Start | START |

Doors: stand in one and press up. In the vehicle: attack fires, sub-weapon gets out.

## Changing things

- **Models:** drop a PNG in `art/sprites/` named after the key in the JSON
  (`rook.png`, `walker.png`, `boss.png`, `food.png`, `vehicle.png`, `cell.png`;
  `rook-map.png` and `map-walker.png` for the overhead view). It is drawn stretched
  to the body's box. No file, and the block stays. Backgrounds: `art/backgrounds/<area>.png`.
- **Characters:** `data/characters.json`: name, colour, health, speed, jump, weapon reach/damage/timing.
  Add or remove entries and the party, HUD and party screen follow.
- **Enemies:** `data/enemies.json`. `ai` is one of walker, hopper, flyer, turret, boss. `glyph` is the
  letter that places one in a level.
- **Levels:** `data/areas/*.json` are rows of characters, 16 px a tile:
  `#` wall, `=` one-way platform, `H` ladder, `^` spikes, `.` empty, digits are doors
  (see `doors` in the same file), enemy and item glyphs, `o` objective, `C` the cell.
  `"water": true` floods the whole area; `"timer"` puts it on a clock.
  `data/world.json` is the overhead map: `#` building, `.` road, `,` pavement, `w` water,
  `x` barricade, letters are entrances. `tools/levels.mjs` regenerates the placeholder set.
- **Items:** `data/items.json`.

See DECISIONS.md for every call made while building this.
