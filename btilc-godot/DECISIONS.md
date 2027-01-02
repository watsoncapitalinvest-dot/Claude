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
One story in **script order** (John: "script"). Five chapters, each locked until the one before is done: the airport, the alley, the White Tiger, then the two descents. All in `tools/build_underworld.py`.

- **First descent**, from the receiving department: Ho Tai storeroom → dusty storeroom → the lift (ridden from inside; it stalls and floods) → Upside-Down Hell → grate → River of Ashes → passage → Hall → Iron Basin → passages → warehouse → lift up → detention → bath → pipe → water room → back up into the storeroom → out through receiving.
- **Second descent**, from Egg's garage with Egg and five fighters: firepole → vaults → dried-fish store → guard corridor → lift down → wedding hall → the Hall → Thunder's corridor → the shaft → up into the fleet garage.
- **Surface chapters** are side-on like the underground. Airport: one filler room. Alley: the three-screen foggy alley, with two Chang Sing beside you. White Tiger: the hall, then the cell; each swaps to its breached painting when the room is won.
- **Where each surface chapter is entered is mine and is the first thing to correct:** airport at marker 2 of SFO arrivals, alley at marker 2 of the tenement basement, White Tiger at marker 4 of its room. They end at the airport garage, the Dragon of the Black Pool and the White Tiger.
- **Filler rooms** are blank grey boxes with the room's name and "art pending": the arrivals hall and Lo Pan's office. I do not draw art.
- **Wide rooms** (alley, wedding hall) scroll behind the same window as you walk.
- The Side Locations "Existing" paintings replace G3, G4, J3, K1 and K2. Their old ledges are dropped.
- The Wedding Hall takes the place of I4 and J1: the men, then Rain, with the duel behind and the brides at the stair.
- **No turnarounds.** Every room is its own stop and is left by a door, a lift, a ladder, a rope, the water's surface or its open end. Press up at a door, lift or ladder.
- **Where each door and ladder is in a room is my reading of the painting by eye** (`DOORS`). Correct any x there.
- **Pack rooms not played:** A1, B4, D2, I4, J1 (newer paintings replace them), E3–E4 and F.
- **Script scenes with no room yet:** the Great Arcade's escalator and altar, the Mansion of the Disloyal, Lo Pan's office, the coarse shaft. The pack rooms nearest to them stand in.
- **The way down the first time is the freight lift marker** in the receiving room; the script has a stairway there, which that room does not paint.
- The lift's floor number, the water rising in it and the fade between rooms are drawn by the program. They are stand-ins.
- Figures are drawn at one and a half times their sheets ("the characters are too small" at 1).

## Jack and Wang
From the design plan: "Jack is unreliable and lucky. Wang is reliable and skilled." John: "jack wins by luck hes the sidekick that doesnt know it."

- Pick either on the menu; **C (Tab, or Y on a pad) swaps on the spot**. The other one fights beside you on his own.
- **Jack:** slower, 12 health. Z is a jab, 1 damage, always lands. X is a big punch, 4 damage, that **misses a quarter of the time; about a third of those misses floor the man anyway** (an ordinary man outright, a named one for 6). The bar counts "missed N, M by accident".
- **Wang:** faster, jumps higher, 8 health. Z three times is a three-hit combo (1 + 1 + 2). X is a spin kick, 2 damage, never misses. Z or X in the air is a flying kick.
- Each has his own health; it is kept while you play the other. Winning a room gives 2 back.
- John: "he follows you but he also fights other people." Between fights the partner stays at your side. In a fight he takes a man of his own — not the one you are nearest — and comes back when they are down.
- The partner cannot be hurt. Only the one you are playing is attacked.
- On the street map and in the top-down rooms it is still Jack whoever you picked.
- The hero page on the menu is plain text: there is no button art for it.

## The fights
None of the packs carry hitboxes or numbers, so these are mine (`BOSSES`, `FOE_TYPES`, `FOES`).

- **Ordinary men, where the script puts them:** three at the airport, six in the alley, two and two at the White Tiger; two at the ashes, two in the passage, three in the warehouse, two women guarding detention, seven through the storeroom door, security at the front; Wing Kong fighters on the second descent.
- A named one waits until his men are down. At most three in a room at a time, and **one swings at a time**.
- **John: "the good guys are yellow, bad guys are red."** The Red fighters are every Wing Kong man, and stand in for the airport gang. The yellow-turbaned hatchet men are not used: Priority 2 replaced them with Chang Sing allies, two of whom join the party.
- **Named ones:** Thunder in the Iron Basin; Rain, Lo Pan, Thunder and Lightning on the second descent.
- Everyone **shows his attack for half a second before it lands**. There is no body blocking: stepping through to a man's back avoids his swing. Ducking avoids the eye beam and the lightning bolt.
- A room's way out opens when everyone in it is down. Beaten, you get up where you came into that room.
- **Endings:** Lo Pan goes down to the pack's knife strip, and Jack throws whoever landed the last blow. Thunder inflates, then bursts. Rain and Lightning are simply beaten: there is no art for the altar or the statue.
- Egg pours the potion in I2. The brides stand at the wedding and follow the party afterwards. They do not fight.
- The magic duel (Egg's beam and knight against Lo Pan's) plays behind the fight in J1. Its positions are mine.
- Difficulty: named enemies' health ×0.7 / 1 / 1.4 / 2, damage ×0.5 / 1 / 1 / 1.5, hero health ×1.4 / 1 / 0.8 / 0.6.

## The opening and the airport (rebuilt top-down)
John: "side scrolling should only be for the underground maps."

- **No hero choice.** Difficulty, then you are Jack. The swap button is off until the alley is done.
- **Two lines of talk** open the game at the market. All talk is in `story/lines.txt`; the words are placeholders for John to replace.
- **Wang follows** on the map and in rooms, walking the way you walked. He walks to the truck and gets in when you do.
- **The mission marker** spins at the door of the next place. It is a plain gold disc: no logo has been supplied.
- **The airport ambush** is in `data/encounters.json` and `scripts/brawl.gd`. Walk up the room toward the two women and six men come in from the edges. Two carry Miao Yin out and cannot be stopped; Gracie is shoved down; the other four have to be beaten. Knocked out, it starts again from the walk in. You cannot leave mid-fight.
- **Mine:** where the six come in, the size of the trigger, every number (enemy health 3, speed, damage 1, Jack's jab 1 and big punch 4 with the same miss and luck as underground, 12 health).
- **Stand-ins:** the gang are green Jacks labelled GANG (John: "for characters we don't have yet use an all green Jack"). A hit is a lunge and a flash. Gracie on the ground is her standing sprite, greyed.
- Wang cannot be hurt here yet. Knock-down and revive for all stars is not built.
- The test player wins the ambush in about four seconds, so it is too easy as it stands.

## The chase, the scene in the road, the walk to the Dragon (all on the street map)
Code in `scripts/street.gd`; who stands where and every number in `data/street.json`; talk in `story/lines.txt`.

- **The chase.** Leaving the airport puts a car outside. It waits until you are in the truck near it, then drives to the funeral alley. It eases off while you are behind it. Fall 520 units behind and it is lost: the truck and the car go back to where the chase began. Getting ahead of it loses nothing.
- **The scene.** When the car has gone and the truck reaches the end of its route, the truck is held: no driving, no getting out. Fourteen seconds play out in the road ahead of it — six mourners cross, two lines of four fight, the three Storms arrive one by one, then Lo Pan stands in the road. A line tells you to go and the truck is freed. Drive into him: white screen.
- **The walk.** The truck is gone. You are Wang; Jack walks behind, dark, marked CAN'T SEE. Green arrows run along the pavement to the Dragon. There are four fights on the way, of two or three men. A man who reaches Jack hurts you: there is one health bar. Knocked out, you go back to where that fight began. You cannot enter any door until you reach the Dragon, and not while a fight is unfinished.
- **Arriving** gives control back to Jack and opens the swap underground. Playing Wang in rooms above ground is not built yet.
- **Mine:** every timing and position in the scene, the car's speeds, how far is "lost", four fights and where, enemy health 2, Wang's strike (1) and kick (2), that Jack shares your health rather than having his own.
- **Stand-ins:** the car is a green box; the mourners are green Jacks; the fighting lines only sway; the Storms and Lo Pan stand still because only a standing pose exists top-down.
- **Too easy and too short as it stands:** the test player does the walk in ten seconds. It is about 450 units from the alley to the Dragon.
- The old side-on foggy alley chapter is removed. Its painting is unused.

## The Dragon, the White Tiger, Gracie's place (top-down, talk first)
Who stands where and what they say is `data/scenes.json` and `story/lines.txt`. Walk up, press Z.

- **The Dragon.** Uncle Chu, Eddie and a waiter are there. Once all three have been spoken to, Gracie comes in; talking to her moves the story on. Eddie lends a car, which is parked outside.
- **The car** is the truck's handling under a brown box. From here until Gracie's place Wang is not with you.
- **The White Tiger.** Jack alone. Talk to the madam and the three Storms walk in. Two carry Miao Yin out and cannot be stopped; Rain fights you and cannot be hurt. It ends after twelve seconds or when you are down to your last point of health, with Jack on the floor, and cuts to Gracie's place.
- **Gracie's place.** Wang, Eddie and Margo, then Gracie. Talking to her opens the way down under the Wing Kong and brings Wang back.
- **Mine:** every line of talk, where everyone stands, "speak to everyone before she arrives", the twelve seconds.
- **Stand-ins:** Eddie, Chu, Margo, the waiter, the madam and the girls are green Jacks. The Storms walk in rather than coming through the roof.
- The old side-on White Tiger chapter is removed.

## Under the Wing Kong, first trip, to the agreed plan
Everything the plan adds is in `data/under_extra.json`, so it can be changed without touching the rooms.

- **Air.** A blue bar in any room with water. Eighteen seconds. Empty, and the room starts again — the flooded chamber starts again from the lift stalling.
- **The lift.** It stalls and fills. Hold up (or jump) to stay at the air gap; let go and the air goes in three seconds.
- **The race.** Seven hanging figures between you and the grate on the far side, somewhere different every time, never walling the water off. Swim into one: tangled for most of a second and a breath lost. Z knocks one aside and costs half as much.
- **The capture** is four stills with a line each, shown over existing room paintings. The rooms between the grate and the Iron Basin are no longer walked.
- **Thunder in the Iron Basin.** To half health, then the reflex moment: one of Z, X or JUMP, three quarters of a second, everything stops. Right: he is shut in. Wrong or late: he gets a quarter of his health back.
- **Every boss** now ends on a reflex moment: Thunder here at half; Rain, Lo Pan (two in a row), Thunder and Lightning in the second descent at nothing left. On a touch screen the button is in the middle of the screen and a tap on it counts.
- **Eddie** joins in the Iron Basin, fights a man of his own now and then, and is never played.
- **The way to detention:** two men in the first passage and three at the doorway by the lift are fixed. The rooms between have nought to two or three men at random and can be run through.
- **Detention.** Jack crosses under the walkway. The guards look down every three seconds or so, with a warning; move while they look and it starts again. Then the two guards. Then the main lock (eight girls and Margo come out) and Gracie's cell. Nobody leaves until both are open.
- **Gracie** is gone from the last room, with a line saying so. The chapter ends outside receiving with a line about Egg's bus.
- **Mine:** every number above, which rooms are fixed and which random, where the locks are, all the lines.
- **Not done from the plan:** guns are out as agreed; the "seven at the storeroom door" is as first built; the bath and pipe are as first built but now on the air bar; Egg's bus is a line of talk, not a thing you see; followers can't be hurt.

## Systems switched on from data
Built as systems only, with no scene of mine using them: a third playable fighter with revive, edge battles, a room to hide in, a room on a clock, a boost, reflex moments that are not a boss, who is present, and a drive out on the street map. How to switch each on is in `docs/systems.txt`. Every number in them is mine. None is on in the game as built.

## Sound
Twenty-two of the fifty sounds you sent are in: swings, kicks, hits, being hit, going down, a boss going down, the reflex moment met and missed, jumping, knocking something aside in the water, and the truck hitting something. Enemies whoosh when they swing whether or not it lands; blades and sticks have their own sound when they do; the party's swings and the edge battles are heard; any of the three you play makes a sound when hit. Which sound goes on what is mine. They are converted to small files in `sounds/`. You told me the pack is under an open licence, so they are in the repository with the rest. A name with no file plays nothing. No music.

## Still the interim versions
- The second descent is as first built, plus the reflex moment on each boss. Three playable stars with revive, the edge battles, the creature, the statue corridor, the eye, the potion boost, Egg's duel, the timed run, the security fight, driving out through the wall, the pier and the closing scene are not built yet.

## Not built, and why
- Any dialogue, the ending, the wheelchairs, guns, creatures.
- Delivered and unused: overhead sheets, the elder's rise, the sorcerer's fade, Egg's hand lightning, Chang Sing pistol, the plain-clothes brides, the Bridal Test room, the Basin's breached state.
- From the Round 2 pack, delivered and not used yet: the wheelchair, crawl, hang, pistol, sword and knife-throw poses; Wang without his hat; the door, grate and pipe openings (only the pole is placed).
- No sound, no saving.
- `scripts/interior.gd` and `interior_logic.gd` are the old stand-in side room, unused.

## Technical
- Godot 4.4, GDScript, Compatibility renderer, 960 × 540 stretched to fit.
- Collision is a lookup in the mask image, not physics bodies, so the map can be repainted and re-derived without touching a scene.
- The map is cut into four textures because some phones stop at 4096 pixels.

## Browser build
- `dist/BigTrouble-web.zip` is the game for a phone browser (John: "browser"). It is a folder of files that has to be served by a web host; opening `index.html` straight off a disk does not work.
- It is not on the repo's public Pages site. Where it is hosted is John's call.
- Checked here in a phone-sized Chromium: it loads and the menu takes taps. Not checked on a real phone.
