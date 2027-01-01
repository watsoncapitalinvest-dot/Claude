# Big Trouble in Little China: game design doc

Private fan project. Not for release: characters and story belong to the film's rights holders.

This doc is the build spec. Where it says "decision", the choice is made; change it here first, then in code.

## 1. Pitch

A 2D action game covering one night in San Francisco's Chinatown. You drive the truck around an overhead city map, enter buildings and tunnels, and fight through side-scrolling brawler stages. You swap between four characters. The lead, Jack Burton, believes he is the hero and is actually the sidekick; the systems make that joke playable.

References:
- Structure: Teenage Mutant Ninja Turtles (NES, 1989). Overhead map, enterable side-scroll stages, character swap, capture and rescue.
- Combat: TMNT: Shredder's Revenge (2022). Belt-scroll brawling with grabs, throws and crowd fights.

## 2. Pillars

1. Jack is unreliable and lucky. Wang is reliable and skilled. The contrast must be felt in the controls.
2. Short stages, one idea each, one boss each.
3. Fair difficulty. Do not copy the NES game's cheap hits or stiff controls.
4. Small scope: everything is 2D sprites on flat backgrounds.

## 3. Game structure

- **Overworld:** top-down Chinatown map, about 6 screens. Drive the truck on streets; walk in alleys. Doors and manholes lead into stages. Roaming gang cars start a short street fight on contact.
- **Stages:** side view with a shallow floor band for up/down movement (belt scroll). 3 to 5 minutes each. Each ends in a boss or set piece.
- **Progression:** linear. Clearing a stage unlocks the next door on the map. Two optional side doors hold health upgrades.
- **Save:** autosave on returning to the map.

## 4. Playable characters

Swap at any time with one button (0.3 s, not during hitstun). Each has a separate health bar.

| Character | Role | Light | Heavy | Special |
|---|---|---|---|---|
| Jack Burton | Brawler, guns | Reliable jab, weak | Big punch, 25% whiff | Bluster meter, Luck |
| Wang Chi | Martial artist | Fast 3-hit combo | Spin kick, never whiffs | Air dash kick |
| Egg Shen | Ranged magic | Thrown charm, arcs | Ground burst, slow | Potion: team buff, once per stage |
| Gracie Law | Agile support | Quick strikes | Shoulder throw | Revives a downed ally once per stage |

Decision: Jack and Wang from Stage 1. Egg Shen joins after Stage 2, Gracie after Stage 3.

## 5. Combat rules

Inputs: move, jump, light, heavy, grab/throw, talk, swap.

- **Light:** always lands in range. 1 damage.
- **Heavy:** 0.3 s wind-up, 3 damage, knockback.
- **Grab/throw:** pick up objects (luggage, crates, chairs) and throw for 2 damage plus knockdown. Grab a stunned enemy to throw them into others.
- **Jack's whiff:** his heavy misses 25% of the time and staggers him for 0.9 s.
- **Jack's Luck:** 35% of whiffs knock out the nearest enemy within reach anyway. Counted separately as "accidental".
- **Jack's Bluster:** the talk button plays a one-liner, locks him for 0.5 s and adds 25% meter. At 100% his next heavy becomes an area attack that cannot whiff.
- **Enemy tells:** every enemy attack has a visible wind-up of at least 0.4 s.
- **Health:** player characters 8, basic thugs 3. Tune from there.
- **Score screen:** after each stage, show takedowns per character, accidental takedowns, whiffs and times downed, with a one-line verdict.

These numbers come from the Beat 1 browser prototype and felt too easy there. Treat them as a starting point.

## 6. Capture and rescue

- A character at 0 health is captured, not dead. The game forces a swap.
- Captured characters are held in a cell in the current or next stage. Reaching the cell frees them at half health.
- All characters captured: restart the stage from the map with everyone restored.

## 7. Stage list

| # | Stage | One idea | Boss / set piece |
|---|---|---|---|
| 1 | Airport arrivals | Tutorial, throwable luggage | Gang lieutenant |
| 2 | Chinatown alley | Two gangs fight each other and you | Survive the Three Storms for 60 s |
| 3 | Brothel raid | Disguise sections, rescue one hostage | Rain |
| 4 | Wing Kong Exchange | Elevators and trap floors | Cell block escape |
| 5 | Sewers and tunnels | Darkness, one monster stalking you | The Wild Man |
| 6 | Lo Pan's halls | Gauntlet of all enemy types | Thunder, then Lightning |
| 7 | Wedding chamber | Boss rush finale | Lo Pan, two phases |

Driving set pieces: a chase after Stage 1 and the escape after Stage 7.

Vertical slice is the map, Stage 1, and a short second stage with a rescue cell.

## 8. Enemies

- **Thug:** walks up, punches. Fodder.
- **Hatchet man:** faster, 2-hit combo, blocks light attacks from the front.
- **Gunman:** keeps distance, fires with a long tell.
- **Sorcerer's guard:** armored, only heavy attacks and throws hurt.
- **Floating eye:** does no damage; if it sees you for 3 s, reinforcements arrive.

Bosses have one gimmick each:
- **Rain:** sword duel, parry windows.
- **Thunder:** shockwaves; swells when hit; overfill him to win.
- **Lightning:** teleports and fires bolts; drop ceiling rocks on him.
- **Lo Pan:** phase 1 ghost form, only magic hurts (Egg Shen). Phase 2 mortal form, one good knife throw ends it. Jack's Luck applies.

## 9. Tech

- HTML5 canvas, plain JavaScript modules, no framework and no build step. Runs from a static folder.
- Internal resolution 384 x 216, scaled by whole numbers. Nearest-neighbour filtering.
- Fixed 60 Hz update with a separate render step.
- Input: keyboard, gamepad, and on-screen touch controls.
- Stages, enemies and character stats live in JSON, not in code.
- Placeholder art is colored blocks until sprites exist. The game must be fully playable with placeholders.

Suggested layout:

```
index.html
src/   main.js  input.js  loop.js  render.js  physics.js
       entities/ player.js enemy.js boss.js pickup.js
       scenes/   title.js map.js stage.js score.js
data/  characters.json  enemies.json  stages/*.json
art/   sprites/  backgrounds/  ui/
test/  headless simulation that plays each stage with random input
```

## 10. Art spec

- Pixel art, 16-bit look.
- Characters about 48 px tall on a 64 x 64 frame. Bosses up to 96 x 96.
- Frames per character: idle 4, walk 6, light 3, heavy 5, hurt 2, down 2, grab 2, throw 3, special 6.
- Backgrounds 384 px tall strips, 2 parallax layers plus the floor.
- Palette: wet neon. Teal and magenta light on dark floors, red and gold accents.
- Sprite sheets as PNG with a JSON frame map.

## 11. Milestones

The NES-style structure comes first. Combat is built inside it, not before it.

1. **Map:** loop, input, overhead Chinatown map, truck driving on streets, walking in alleys, doors and manholes.
2. **Stages:** entering a door loads a side-scrolling stage and leaving returns to the map. Character swap with separate health bars.
3. **Combat:** Section 5 complete with Jack and Wang, thugs, throwables.
4. **Capture and rescue:** Section 6 complete.
5. **Vertical slice:** the map with two doors, Stage 1 start to finish with score screen, and a second short stage holding a rescue cell. Stop and playtest here.
6. **Content:** stages 2 to 7, remaining characters, bosses.
7. **Art and sound pass.**

## 12. Open decisions

- Co-op (two players, one screen) or single player only? Assumed single player.
- Jack's guns: limited ammo pickup or a cooldown? Assumed pickup.
- Pixel art or higher-resolution hand-drawn? Assumed pixel art.
- Target device: desktop browser first, phone second. Assumed.
