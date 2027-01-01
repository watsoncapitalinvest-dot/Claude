import { newGame, press, run, tick, assert, walkToDoor } from './harness.mjs';

export default async function () {
  const g = await newGame(5);
  press(g, 'start');
  walkToDoor(g, '1');
  const st = g.scene;
  assert(st.name === 'stage', 'not in a stage');

  // Swap: the other character comes in, and each keeps their own health.
  g.party.jack.hp = 5;
  assert(g.active === 'jack', 'Jack should lead');
  press(g, 'swap');
  assert(g.active === 'wang', 'swap did not change character');
  assert(st.p.state === 'swap', 'swap should lock briefly');
  run(g, 18);
  assert(st.p.state === 'idle', 'swap lock should be 0.3 s');
  assert(g.party.jack.hp === 5 && g.party.wang.hp === g.party.wang.max, 'health bars are not separate');
  press(g, 'swap'); run(g, 20);
  assert(g.active === 'jack', 'swap back failed');

  // Jump leaves the floor and lands.
  press(g, 'jump'); run(g, 5);
  assert(st.p.z > 0, 'jump did not leave the floor');
  run(g, 60);
  assert(st.p.z === 0 && st.p.state === 'idle', 'jump did not land');

  // Leaving by the entrance returns to the map, on foot, outside the same door.
  for (let i = 0; i < 400 && g.scene === st; i++) tick(g, { mx: -1, my: 0, b: {} });
  assert(g.scene.name === 'map', 'walking out of the entrance did not return to the map');
  const m = g.scene, d = m.doors['1'], e = m.exitTile(d), c = m.centre(e.tx, e.ty);
  assert(m.s.mode === 'foot' && m.s.foot.x === c.x && m.s.foot.y === c.y, 'did not come back outside door 1');
  assert(!g.cleared.airport, 'leaving must not count as clearing');
  return 'swap 0.3 s with separate health, jump, leave returns outside the door';
}
