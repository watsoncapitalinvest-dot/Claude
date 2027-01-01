# Decisions

What was asked for: the gameplay mechanics of an overhead-map / side-view-stage game,
built so models and everything else can be changed. These are the calls made where
that left room. Each is one line to change; where it lives is in brackets.

## Not copied
- Name, characters, enemies, levels, art and text are original placeholders. No music or sound yet.

## Structure
- Overhead map you walk and fight on; entrances drop into side-view areas; an area can have
  two ends that surface at different places (the tunnel under the river). [world.json, areas/*.json]
- Four areas in the placeholder set: tunnel, lockup (the cell), warehouse + office (boss), pump house (timed swim).
- Beating the boss sets a flag that unlocks the office exit and puts the vehicle on the map. [office.json bossFlag, world.json vehicle.needs]
- The vehicle keeps to roads, is immune on the map, runs over walkers, and its gun (no ammo limit, 0.4 s between shots) is the only way through barricades. [scenes/map.js]
- Shutting all four valves in the pump house is the end of this build. [flood.json goalFlag]

## Party
- Swap is instant on one button and cycles; Start opens a party screen to pick directly. [entities/player.js, scenes/menus.js]
- Health 16 each (8 pips of 2). Sub-weapon ammo is per character. [characters.json]
- At zero health a character is captured and the next free one takes over on the spot with 1.5 s of invulnerability.
- Captured characters are all held in one place, the lockup; touching the cell frees every one of them at half health. [world.json captiveArea, game.js freeCaptives]
- All captured is game over; continuing restores everyone and restarts from the map start, flags kept, unlimited continues. [scenes/menus.js]
- Beating the boss refills everyone who is free. Nothing else heals except food.

## Side view
- 384 x 216, 16 px tiles, fixed 60 Hz. [render.js, loop.js]
- Jump 5.2 px/tick against 0.3 gravity (about 43 px, 2.7 tiles); release early for a short hop; 6 ticks of coyote time and jump buffering. [characters.json, entities/player.js]
- Attack forward, up (hold up) or down (crouching, or in the air). A swing also knocks enemy shots out of the air.
- Taking a hit knocks you back and gives 1.5 s of invulnerability. Spikes do 4. Falling out of a level does 4 and puts you on the last safe ground.
- Enemies spawn when their point scrolls into view, are put away when far off screen, and come back once the point has been out of sight. A beaten boss stays beaten. [scenes/stage.js updateSpawns]
- Turrets and the boss blink before every shot (0.5 s and 0.6 s). [enemies.json tell]
- Water: slow sink, each jump press is a stroke, movement at 60 %. Running out the clock captures the swimmer and returns to the map. [entities/player.js, scenes/stage.js]
- Drops: enemies leave food or ammo by the odds in the JSON; drops vanish after 8 s. [enemies.json drop, items.json dropOdds]

## Files
- Added to the usual layout: src/game.js (state, no DOM, so tests can run it), src/data.js (the JSON list),
  src/scenes/menus.js (title, party, game over, ending), src/scenes/hud.js, tools/levels.mjs.
- One static image per sprite key for now; animation frames are not wired up.
- Save is localStorage, written each time the map comes back.
