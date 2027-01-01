import { onMap, walkTo, run, tick, assert, I, NONE, data } from './harness.mjs';
export default async function () {
  const d = await data();
  for (const [id, a] of Object.entries({ world: d.world, ...d.areas })) assert(a.tiles.every(r => r.length === a.tiles[0].length), id + ': rows are not all the same width');
  const g = await onMap(2);
  assert(walkTo(g, 'a') === 'entered' && g.scene.id === 'tunnel', 'entrance a did not load the tunnel');
  const a = g.scene, p = a.p;
  run(g, 30);
  assert(p.onGround, 'player is not standing at the door');
  tick(g, I(0, -1)); // up in the doorway: back out
  assert(g.scene.name === 'map', 'up at the door did not return to the map');
  return 'map → tunnel → map';
}
