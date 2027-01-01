// Capture and rescue, directly: down one character, confirm the forced swap,
// free them at the cell, confirm half health. Then down everyone.
import { inArea, onMap, walkTo, run, tick, press, assert, I, NONE } from './harness.mjs';
import { makeEnemy } from '../src/entities/enemy.js';

export default async function () {
  let g = await inArea('tunnel'), a = g.scene, p = a.p;
  a.spawns = []; a.enemies = [];
  // A real enemy does it: one health left, a goon walks into him.
  g.party.rook.hp = 1;
  p.x = 10 * 16; p.y = 192 - p.h; run(g, 5);
  a.enemies.push(makeEnemy(a, 'walker', p.x + 40, 192, null));
  for (let i = 0; i < 300 && !g.party.rook.captured; i++) tick(g, NONE);
  assert(g.party.rook.captured && g.party.rook.hp === 0, 'Rook was not captured at zero health');
  assert(g.active === 'vale', 'no forced swap: active is ' + g.active);
  assert(g.scene === a, 'capture of one character should not end the stage');
  assert(p.inv > 0, 'the character swapped in should get a moment of invulnerability');
  assert(g.party.vale.hp === g.party.vale.max, 'the swap should not touch the next character\'s health');
  press(g, 'swap'); press(g, 'swap'); press(g, 'swap'); press(g, 'swap');
  assert(g.active !== 'rook', 'swapped to a captured character');

  // Out to the map and into the lockup, on foot, the long way.
  a.enemies = []; p.x = a.doors['1'].tx * 16 + 3; p.y = 64 - p.h; p.hurtT = 0; run(g, 5); tick(g, I(0, -1));
  assert(g.scene.name === 'map', 'could not leave the tunnel');
  assert(g.party.rook.captured, 'capture should persist on the map');
  for (let tries = 0; g.scene.name !== 'area' && tries < 5; tries++) walkTo(g, 'd');
  assert(g.scene.name === 'area' && g.scene.id === 'lockup', 'did not reach the lockup');
  a = g.scene; p = a.p;
  assert(a.cell, 'lockup has no cell');
  a.spawns = []; a.enemies = []; a.shots = [];
  for (let i = 0; i < 1500 && g.party.rook.captured; i++) tick(g, I(1));
  assert(!g.party.rook.captured, 'walking to the cell did not free Rook');
  assert(g.party.rook.hp === g.party.rook.max / 2, 'freed at ' + g.party.rook.hp + ', expected half of ' + g.party.rook.max);
  press(g, 'swap'); press(g, 'swap'); press(g, 'swap');
  assert(g.active === 'rook', 'a freed character should be playable again');

  // Everyone down: game over, and continuing puts the whole party back.
  g = await inArea('tunnel'); a = g.scene; p = a.p; a.spawns = []; a.enemies = [];
  const order = [];
  for (let n = 0; n < 4; n++) { order.push(g.active); p.inv = 0; a.hurtPlayer(999, 1); }
  assert(order.join() === 'rook,vale,moss,pike', 'forced swaps went ' + order.join());
  assert(g.scene.name === 'gameover', 'all captured should be game over, got ' + g.scene.name);
  run(g, 70); press(g, 'start');
  assert(g.scene.name === 'map', 'continue did not return to the map');
  assert(g.roster.every(id => !g.party[id].captured && g.party[id].hp === g.party[id].max), 'continue did not restore everyone');
  return 'forced swap on capture, walk to the lockup, freed at half health (8 of 16), all four down → continue restores';
}
