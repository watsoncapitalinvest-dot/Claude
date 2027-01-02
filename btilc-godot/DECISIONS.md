# Decisions made without being told

Each of these is mine, not the handoff's. Say the word and any of them changes.

## From the handoff, followed as written
- World is 2200 × 2000 units, origin top left; art is two pixels a unit; nearest-neighbour sampling.
- Sprite sheets used as supplied: 128 cells, feet at (64, 120), the `.tres` clips unchanged.
- Labels on the marked map are **not** used for doors, collision or spawns.
- Wing Kong keeps two separate entrances (U11 loading, U12 receiving).
- Nothing underground is built.

## Where you can go
- **Walkable and drivable areas are read off the map's own SVG**, not drawn by hand: the tarmac strokes are road; pavement strokes, paved alleys, the plaza and the roads are walkable. Checked against the painting: the unwidened road mask lay 92% on painted tarmac and the foot mask 91% on painted paving.
- Jack can walk on the road. The truck cannot leave the road and does not fit down alleys.
- Parked cars, trees and street furniture painted on the map are **not** obstacles.
- The piers and runways are walkable only where the SVG has a paved path.

## Doors
- One door per building front, 13 in all; 12 have a room behind them. **Where each door sits across its front is my reading of the facade art by eye** (`DOORS` in `tools/build_upperworld.py`). U07 lands within a few units of the handoff's worked example.
- To go in: stand on the pavement at the door and push toward it. No button.
- The airport (X03) is entered from the paved path on its east side, because that is the only paving that reaches it.
- Coming out puts Jack back on that doorstep; he has to step off before the door works again.

## Jack and the truck
- Jack starts at the wholesale market (X02) with the truck parked beside him. Nobody specified a start.
- Jack walks at 80 units a second. Drawn at 0.3 of the sheet's size — about as tall as a ground-floor door.
- The truck is the Pork Chop Express sheet from the v2 handoff, drawn at its stated 64 × 64 units. It drives at 150 units a second in **eight** directions, one sprite per heading.
- Held diagonally into a kerb it slides along the street. Where a street has no room for it at an angle, it straightens onto whichever half of the diagonal is open and keeps driving.
- Jack moves in eight directions too, but his sheet has only four facings (south, west, east, north), so on a diagonal he shows the nearest one.
- Its footprint on the road is 26 × 56 units — the body, not the exhaust stacks, as the vehicle README asks.
- **The drivable road is 5 units wider on each side than the painted tarmac** ("expand the roads a little wider"), so the truck can run a little onto the kerb. The painting itself is unchanged; wider painted streets would need new map art. `ROAD_EXTRA` in `tools/build_upperworld.py`.
- Walk into the truck to get in; the action button gets out, driver's side first.
- A turn started a little early or late still takes: the truck is slid up to 20 units along the road, and carried into the new street, to find the lane.
- The truck never runs Jack's doors, and Jack cannot be run over by anything, because there is nothing else on the map.

## The menu
- Your menu pack, laid out from its `layout.json`. Mouse, keyboard, pad and touch all work it.
- New Game → difficulty → starts on the map. **The difficulty is stored and changes nothing yet**, because there is nothing on the map to be difficult.
- Load Game and Options are there and say "No saved game yet" / "Nothing to set yet". There is nothing behind either.
- Escape in the game goes back to the menu; New Game starts over from the market.

## The rooms
- The twelve rooms from the interiors pack are top-down and walked with the overhead Jack, as you said. Side-scrolling is kept for the underworld.
- Each is shown one painted pixel to one screen pixel, centred, with Jack at half his sheet's size and walking at 120 pixels a second.
- **Where Jack can walk in each room is my reading of the painting by eye** — the pack supplies no collision and says its markers are not collision. Every floor plan is written out in `tools/build_rooms.py` (`W` floor, `B` furniture) and is the first thing to correct if a room feels wrong.
- Jack arrives just inside marker 1 and leaves by walking back out through it, onto the pavement at the same door.
- Standing by a marked feature names it on screen. Nothing in a room does anything yet.
- The employee lift (U11), the underground stairs (U15) and the concealed passage (U08) say "the way down — not built yet".
- **Guesses worth checking:** in the White Tiger I let Jack through the side walls between the gold-capped posts, into the dressing room and the bedroom. In the Black Pool I could find no painted doorway from the dining room into the kitchen or behind the bar, so neither can be walked into.
- Walled off or solid, so Jack can only walk up to them: the market's wager room, the airport garage's parking office, the basement crawl space, Wing Kong's front-desk booth, the pier office.
- **U04 has a door on the map and no room in the pack.** It says "locked".
- Jack is drawn over everything; he never walks behind furniture.

## The cast
- The whole Lo Pan and Three Storms pack is in `cast/`, unaltered.
- Four of them stand in rooms. **Who stands where is my choice** — one line each in `data/cast.json`, move or delete any:
  David Lo Pan (elder) and Lightning in the Wing Kong Exchange lobby, Thunder in the receiving department, Rain in the White Tiger parlor.
- They do not move or fight. They turn to face Jack (the pack has eight overhead facings and no overhead walk frames), he cannot walk through them, and standing close names them on screen.
- Sorcerer Lo Pan is not placed anywhere: he belongs underground. Everything side-view in the pack (walks, attacks, the crossed-pinky gesture) is stored and unused until the underworld.
- Nobody stands on the street map.

## Not built, and why
- **No enemies, roadblocks or pickups** on the map or in the rooms. No art or design for them was supplied.
- **Nothing underground.** The side-view code and Jack's side sheet (`scripts/interior.gd`, `interior_logic.gd`, `lantern/side.*`) are still in the project, unused, for when it is.
- No sound, no saving.

## Technical
- Godot 4.4, GDScript, Compatibility renderer, 960 × 540 stretched to fit.
- Collision is a lookup in the mask image, not physics bodies, so the map can be repainted and re-derived without touching a scene.
- The map is cut into four textures because some phones stop at 4096 pixels.
