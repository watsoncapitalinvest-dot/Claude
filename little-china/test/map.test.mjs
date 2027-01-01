import { newGame, press, run, tick, assert, walkToDoor, data, NONE } from './harness.mjs';

export default async function () {
  const d = await data();
  const w = d.map.tiles[0].length;
  assert(d.map.tiles.every(r => r.length === w), 'map rows are not all the same width');
  assert(w * d.map.tile >= 384 * 2, 'map is narrower than two screens');

  const g = await newGame(3);
  assert(g.scene.name === 'title', 'does not start on the title');
  press(g, 'start');
  assert(g.scene.name === 'map', 'start did not reach the map');
  const map = g.scene, s = map.s;
  assert(s.mode === 'truck', 'does not start in the truck');

  // The truck cannot leave the street: drive at the alley mouth above the start and it stays put.
  const alley = { tx: 6, ty: 9 };
  assert(map.tile(alley.tx, alley.ty) === ',', 'expected an alley at 6,9');
  while (Math.abs(s.truck.x - map.centre(alley.tx, 0).x) > 1) tick(g, { mx: Math.sign(map.centre(alley.tx, 0).x - s.truck.x), my: 0, b: {} });
  run(g, 120, { mx: 0, my: -1, b: {} });
  assert(map.at(s.truck.x, s.truck.y - 6) === '.', 'truck drove into an alley');

  // On foot the same move goes in, and the locked second door stays shut.
  press(g, 'light');
  assert(s.mode === 'foot', 'could not get out of the truck');
  run(g, 40, { mx: 0, my: -1, b: {} });
  assert(map.at(s.foot.x, s.foot.y) === ',', 'could not walk into the alley');
  assert(!g.isUnlocked('alley') && g.isUnlocked('airport'), 'door locks are wrong at the start');

  // Door 1 loads its stage.
  walkToDoor(g, '1');
  assert(g.scene.name === 'stage' && g.scene.id === 'airport', 'door 1 did not load the airport');

  // Door 2 is only reachable through the manhole; unlock it and go.
  g.markCleared('airport'); g.toMap('1');
  assert(g.scene.s.mode === 'foot', 'should come back on foot outside the door');
  walkToDoor(g, '2');
  assert(g.scene.name === 'stage' && g.scene.id === 'alley', 'door 2 did not load the alley');
  return 'truck held to streets, alley on foot, door 1 and the manhole route to door 2 both load';
}
