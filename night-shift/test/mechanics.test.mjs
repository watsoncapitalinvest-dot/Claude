// The side-view rules, one at a time, through the real input path.
import { inArea, onMap, run, tick, press, assert, I, NONE } from './harness.mjs';
import { makeEnemy, hurtEnemy } from '../src/entities/enemy.js';

const feet = p => p.y + p.h;
function put(a, tx, ty) { const p = a.p; p.x = tx * 16 + 3; p.y = (ty + 1) * 16 - p.h; p.vx = p.vy = 0; p.ladder = false; a.camera(true); }
function foe(a, type, x, feetY) { const e = makeEnemy(a, type, x, feetY, null); a.enemies.push(e); return e; }
const quiet = a => { a.spawns = []; a.enemies = []; a.shots = []; };

export default async function () {
  const notes = [];
  let g = await inArea('tunnel'), a = g.scene, p = a.p;
  quiet(a);

  // Standing, and a full jump against a short hop.
  put(a, 10, 11); run(g, 10);
  assert(p.onGround && feet(p) === 192, 'not standing on the floor: feet at ' + feet(p));
  let top = feet(p);
  for (let i = 0; i < 60; i++) { tick(g, I(0, 0, 'jump')); top = Math.min(top, feet(p)); }
  const full = 192 - top;
  run(g, 5); top = 192; tick(g, I(0, 0, 'jump'));
  for (let i = 0; i < 60; i++) { tick(g, NONE); top = Math.min(top, feet(p)); }
  const hop = 192 - top;
  assert(full > 36 && full < 56, 'full jump height ' + full);
  assert(hop < full - 10, `short hop ${hop} is not clearly lower than a full jump ${full}`);
  assert(p.onGround && feet(p) === 192, 'did not land');
  notes.push(`jump ${full.toFixed(0)} px, hop ${hop.toFixed(0)} px`);

  // Ladder: down from the ledge, back up, and the ladder top holds you.
  put(a, 5, 3); run(g, 10);
  assert(p.onGround && feet(p) === 64, 'ladder top should be standable: feet ' + feet(p));
  for (let i = 0; i < 400 && feet(p) < 192; i++) tick(g, I(0, 1));
  assert(feet(p) === 192 && !p.ladder, 'did not climb down to the floor');
  for (let i = 0; i < 400 && !(p.onGround && feet(p) === 64); i++) tick(g, I(0, -1));
  assert(p.onGround && feet(p) === 64, 'did not climb back up: feet ' + feet(p));

  // One-way platform: up through it, stand on it, crouch + jump to drop back through.
  put(a, 23, 11); run(g, 5);
  for (let i = 0; i < 80 && !(p.onGround && feet(p) === 160); i++) tick(g, I(0, 0, 'jump'));
  assert(p.onGround && feet(p) === 160, 'did not land on the platform: feet ' + feet(p));
  run(g, 5, I(0, 1)); assert(p.crouch && p.h < 22, 'crouch did not shrink the body');
  tick(g, I(0, 1, 'jump')); run(g, 40, I(0, 1));
  assert(feet(p) === 192, 'crouch + jump did not drop through the platform');

  // Spikes: 4 damage, then a spell of invulnerability.
  put(a, 17, 10); const hp0 = g.party[g.active].hp; run(g, 30);
  assert(g.party[g.active].hp === hp0 - 4, 'spikes did ' + (hp0 - g.party[g.active].hp));
  assert(p.inv > 0, 'no invulnerability after a hit');

  // Weapon reach differs by character: at 24 px the pole connects and the chain does not.
  const swing = (who, gap, dir = [0, 0]) => {
    g.active = who; quiet(a); put(a, 8, 11); p.facing = 1; p.inv = 0; p.cd = 0; run(g, 3);
    const e = foe(a, 'turret', p.x + p.w / 2 + gap + 7, 192); e.hp = 99;
    tick(g, I(dir[0], dir[1], 'attack')); run(g, 12);
    return 99 - e.hp;
  };
  assert(swing('moss', 24) === 3, 'pole should reach 24 px for 3');
  assert(swing('vale', 24) === 0, 'chain should not reach 24 px');
  assert(swing('vale', 8) === 1 && swing('pike', 6) === 4 && swing('rook', 14) === 2, 'weapon damage is wrong');
  // Up and down swings.
  g.active = 'rook'; quiet(a); put(a, 8, 11); run(g, 3);
  let e = foe(a, 'flyer', p.x + 5, p.y - 4); e.def = { ...e.def, ai: 'turret', every: 99, tell: 0.5 }; e.vy = -0.3; e.hp = 9;
  tick(g, I(0, -1, 'attack')); assert(e.hp === 7, 'upward swing missed something overhead');
  notes.push('reach: pole 32, baton 20, chain 15, hooks 12');

  // Sub-weapon: needs ammo, spends it, hurts at range.
  quiet(a); put(a, 8, 11); run(g, 20); p.cd = 0; p.facing = 1;
  e = foe(a, 'turret', p.x + 90, 192); e.hp = 99; g.party.rook.ammo = 0;
  press(g, 'sub'); assert(!a.shots.some(s => s.from === 'player'), 'threw with no ammo');
  g.party.rook.ammo = 3; p.cd = 0; press(g, 'sub'); run(g, 40);
  assert(g.party.rook.ammo === 2 && e.hp === 96, `sub-weapon: ammo ${g.party.rook.ammo}, target hp ${e.hp}`);

  // Swap cycles through whoever is free and skips the captured.
  quiet(a); g.party.vale.captured = true; g.active = 'rook';
  press(g, 'swap'); assert(g.active === 'moss', 'swap should skip a captured character, got ' + g.active);
  press(g, 'swap'); press(g, 'swap'); assert(g.active === 'rook', 'swap did not come back round');
  g.party.vale.captured = false;
  // And the status screen does the same job by choice.
  press(g, 'start'); assert(g.scene.name === 'status', 'start did not open the party screen');
  tick(g, I(1)); tick(g, NONE); press(g, 'attack');
  assert(g.scene === a && g.active === 'vale', 'party screen did not hand over to the chosen character');

  // Enemies come back once their spawn point has been out of sight.
  g = await inArea('tunnel'); a = g.scene; p = a.p;
  put(a, 8, 11); run(g, 5);
  const sp = a.spawns.find(s => s.type === 'walker' && s.x < 240);
  assert(sp.live, 'walker did not spawn as it came into view');
  hurtEnemy(a, sp.live, 99); run(g, 3);
  assert(!sp.live && !sp.armed, 'a killed enemy should stay gone while its spot is on screen');
  put(a, 50, 11); run(g, 30); assert(sp.armed, 'spawn did not re-arm off screen');
  put(a, 8, 11); run(g, 5); assert(sp.live, 'enemy did not come back');
  notes.push('respawn on re-entry');

  // Turret: blinks before every shot.
  quiet(a); put(a, 8, 11); run(g, 3); p.inv = 1e6;
  e = foe(a, 'turret', p.x + 60, 192);
  let tell = 0, fired = false;
  for (let i = 0; i < 300 && !fired; i++) { tick(g, NONE); if (e.tell) tell++; fired = a.shots.length > 0; }
  assert(fired && tell >= 24, `turret fired after ${tell} ticks of warning`);

  // Water: you sink slowly and each press is a stroke upward.
  g = await inArea('flood'); a = g.scene; p = a.p; quiet(a);
  const y0 = p.y; run(g, 30); const sunk = p.y - y0;
  assert(sunk > 2 && sunk < 40, 'sinking ' + sunk + ' px in half a second');
  const y1 = p.y; for (let i = 0; i < 30; i++) tick(g, I(0, 0, ...(i % 10 === 0 ? ['jump'] : [])));
  assert(p.y < y1 - 10, 'swimming did not gain height');

  // The clock: run it out and whoever was in the water is captured and put back on the map.
  a.timeLeft = 3; run(g, 5);
  assert(g.scene.name === 'map' && g.party.rook.captured && g.active === 'vale', 'timer expiry should capture the swimmer and return to the map');
  // Shut every valve in time and the build's ending plays.
  g = await inArea('flood'); a = g.scene; quiet(a);
  for (const o of [...a.goals]) { a.p.x = o.x - 5; a.p.y = o.y - 14; a.p.vy = 0; tick(g, NONE); }
  assert(g.flags.flood && a.goals.length === 0, 'valves did not all register');
  run(g, 200); assert(g.scene.name === 'win', 'clearing the timed area did not reach the ending');
  press(g, 'start'); run(g, 70); press(g, 'start'); assert(g.scene.name === 'map', 'ending did not return to the map');
  notes.push('water, clock, ending');

  // Boss: beating it sets the flag, unlocks the exit, and puts the vehicle on the map.
  g = await inArea('office'); a = g.scene; p = a.p;
  assert(!a.def.doors['3'] || a.doors['3'].needs === 'boss1', 'office exit should need the boss flag');
  p.x = a.doors['3'].tx * 16 + 3; run(g, 5, NONE); p.inv = 1e6;
  tick(g, I(0, -1)); assert(g.scene === a, 'locked exit let the player out');
  const boss = a.enemies.find(x => x.def.boss); assert(boss, 'boss did not appear');
  let shots = 0; for (let i = 0; i < 400; i++) { tick(g, NONE); shots = Math.max(shots, a.shots.length); }
  assert(shots >= 3, 'boss never threw its spread');
  hurtEnemy(a, boss, 999); run(g, 3);
  assert(g.flags.boss1, 'boss flag not set');
  p.x = a.doors['3'].tx * 16 + 3; p.y = 192 - p.h; p.hurtT = 0; run(g, 3); tick(g, I(0, -1));
  assert(g.scene.name === 'map', 'exit did not open after the boss');
  const m = g.scene; assert(m.carHere(), 'vehicle should be on the map after the boss');
  g.enterArea('office', '1'); run(g, 60); assert(!g.scene.enemies.some(x => x.def.boss), 'a beaten boss came back');

  // Vehicle: walk in to board, roads only, and its gun opens the barricade.
  g.toMap('c'); const map = g.scene, s = map.s;
  Object.assign(s.foot, { x: s.car.x - 30, y: s.car.y }); map.enemies = []; map.spawns = [];
  for (let i = 0; i < 100 && s.mode !== 'car'; i++) tick(g, I(1));
  assert(s.mode === 'car', 'walking into the vehicle did not board it');
  const bx = 26, by = 7;
  assert(map.tile(bx, by) === 'x', 'expected a barricade at 26,7');
  Object.assign(s.car, map.centre(bx, by + 3));
  run(g, 60, I(0, -1)); assert(s.car.y > by * 16 + 16, 'vehicle drove through a barricade');
  run(g, 40, I(1)); assert(map.at(s.car.x + 6, s.car.y) === '.', 'vehicle left the road');
  Object.assign(s.car, map.centre(bx, by + 3)); tick(g, I(0, -1)); press(g, 'attack'); run(g, 30);
  assert(map.tile(bx, by) === '.', 'shell did not open the barricade');
  run(g, 90, I(0, -1)); assert(s.car.y < by * 16, 'vehicle could not pass the opened barricade');
  press(g, 'sub'); assert(s.mode === 'foot', 'could not get out of the vehicle');
  notes.push('boss gate, vehicle, barricade');
  return notes.join('; ');
}
