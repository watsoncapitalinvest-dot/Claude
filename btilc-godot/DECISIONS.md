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
- One door per building front, 13 in all. **Where each door sits across its front is my reading of the facade art by eye** (`DOORS` in `tools/build_upperworld.py`). U07 lands within a few units of the handoff's worked example.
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

## Not built, and why
- **No enemies, roadblocks or pickups on the map.** No art or design for them was supplied.
- **Behind every door is the same stand-in room**: flat floor, Jack's side sheet (idle, run, jump, duck, punch, kick), walk left to leave. It shows the door's id, event and scene numbers from `locations.json`. The real interiors are the next piece of work.
- No sound, no saving.

## Technical
- Godot 4.4, GDScript, Compatibility renderer, 960 × 540 stretched to fit.
- Collision is a lookup in the mask image, not physics bodies, so the map can be repainted and re-derived without touching a scene.
- The map is cut into four textures because some phones stop at 4096 pixels.
