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
- The twelve rooms from the interiors pack are top-down and walked with the overhead Jack, as you said. The underground is side-scrolling.
- Each is shown one painted pixel to one screen pixel, centred, with Jack and the cast at three quarters of their sheets' size (raised from half: they read too small) and Jack walking at 120 pixels a second.
- **Where Jack can walk in each room is my reading of the painting by eye** — the pack supplies no collision and says its markers are not collision. Every floor plan is written out in `tools/build_rooms.py` (`W` floor, `B` furniture) and is the first thing to correct if a room feels wrong.
- Jack arrives just inside marker 1 and leaves by walking back out through it, onto the pavement at the same door.
- Standing by a marked feature names it on screen. Nothing in a room does anything yet.
- The employee lift (U11) and the underground stairs (U15) are the two ways down. The concealed passage (U08) says "not built yet".
- **Guesses worth checking:** in the White Tiger I let Jack through the side walls between the gold-capped posts, into the dressing room and the bedroom. In the Black Pool I could find no painted doorway from the dining room into the kitchen or behind the bar, so neither can be walked into.
- Walled off or solid, so Jack can only walk up to them: the market's wager room, the airport garage's parking office, the basement crawl space, Wing Kong's front-desk booth, the pier office.
- **U04 has a door on the map and no room in the pack.** It says "locked".
- Jack is drawn over everything; he never walks behind furniture.

## The cast
- The whole Lo Pan and Three Storms pack is in `cast/`, unaltered.
- Four of them stand in rooms. **Who stands where is my choice** — one line each in `data/cast.json`, move or delete any:
  David Lo Pan (elder) and Lightning in the Wing Kong Exchange lobby, Thunder in the receiving department, Rain in the White Tiger parlor.
- They do not move or fight. They turn to face Jack (the pack has eight overhead facings and no overhead walk frames), he cannot walk through them, and standing close names them on screen.
- Sorcerer Lo Pan is not in any room: he is underground.
- Nobody stands on the street map.

## The underground
Built from the Beneath Chinatown pack, which is keyed to the film's scene order. **From the pack, used as given:** the rooms, their order, which strips read right to left (B, D, H, J), the two routes, and all 42 ledges.

- **Route one:** the employee lift in the Wing Kong lobby → A → B → C → D → E1 → E2 → up into the receiving department.
- **Route two:** the stairs in Egg Shen's garage → G → H → I → J → K → out into the street.
- Stand by the lift or the stairs and press Z to go down. Walking back out of the first room takes you back up.
- Jack walks the open lane painted along the bottom of every strip, jumps onto the ledges (landed on from above, jumped up through from below), and swims in A2 and D3 — the two rooms the pack calls "the main submerged side views".
- **Not playable, because the pack puts them on neither route:** E3–E4 (the separate abduction branch) and all of F (palace cutaways that "do not establish adjoining rooms"). Their art is in the project.
- **The pack says these are inferred, and I have followed it anyway:** room adjacency throughout; C4 the green-pillar garage sitting between the stone chamber and the warehouse; D1 and D2 being the same warehouse dry and flooded (they are walked through one after the other, not swapped in place); A2 and A3 being one chamber at two heights (likewise walked through in turn).

My calls, all in `tools/build_underworld.py`:
- **Where route two comes out:** the pack says "the exact surface destination is inferred". I put Jack on the street at the tenement's alley door (U06).
- **Where route one comes out:** in the receiving department beside the freight lift.
- **Only the ledges in the pack's data can be stood on.** Painted stairs, balconies, ladders and the rope in K3 are scenery; the pack says painted platforms exist but gives no tested collision for them.
- **Figures are drawn at one and a half times their sheets** ("the characters are too small" at 1). `FIGURE_SCALE`.
- Jack's feet rest at y 470 on the lane. He runs at 250 px a second and jumps about 146 px, because the pack's lowest ledges sit up to 140 above the lane.

## The fights
The cast pack ships "no hitboxes or gameplay scripts", so everything about how a fight works is mine.

- **Who and where** follows the pack's own room notes: Rain in J1 (the wedding hall battle), Lo Pan in J3 (the golden hall knife duel), Thunder in K1 ("the corridor where Thunder swells"), Lightning in K3 (the rope shaft). Route one has no fights: the pack mentions guards there and there is no guard art.
- Whoever holds a room wakes when Jack is well inside it, and the room shuts until he is beaten.
- Each walks up, **shows his attack for half a second before it lands**, strikes, then stands open for three quarters of a second. Attacks use the pack's own four-frame strips; Thunder's defeat plays his burst.
- Jack has a punch (Z, 1 damage) and a kick (X, 2 damage, longer and slower), and a second of safety after being hit.
- **Ducking avoids the eye beam and the lightning bolt**, which are painted at head height.
- Beaten, Jack gets up at the start of that strip with full health and the fights in it start over.
- **The menu's difficulty now does something:** enemy health ×0.7 / 1 / 1.4 / 2, enemy damage ×0.5 / 1 / 1 / 1.5, Jack's health 14 / 10 / 8 / 6 (Easy / Med / Hard / Call the President).
- Hit points, reach and damage per enemy are in the `BOSSES` table.
- Jack's knife, gun, throw and climb poses are in his sheet and unused.

## Not built, and why
- **No ordinary enemies** anywhere: no art for guards or creatures was supplied. Nothing on the street map or in the top-down rooms can hurt Jack.
- **The White Tiger's concealed passage** goes nowhere: the pack connects nothing to it.
- **Sorcerer Lo Pan's crossed-pinky gesture, elder Lo Pan's seated command** and the wedding itself are not staged. There is no story, dialogue or ending screen; finishing a route puts you back on the surface.
- No sound, no saving. What you have beaten is remembered only until you come back up.
- `scripts/interior.gd` and `interior_logic.gd` are the old stand-in side room, unused.

## Technical
- Godot 4.4, GDScript, Compatibility renderer, 960 × 540 stretched to fit.
- Collision is a lookup in the mask image, not physics bodies, so the map can be repainted and re-derived without touching a scene.
- The map is cut into four textures because some phones stop at 4096 pixels.
