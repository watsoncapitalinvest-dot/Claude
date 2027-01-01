// Things on the floor: throwables (luggage, crates) and what falls out of them.
import { GRAV } from '../physics.js';
import { hurtEnemy } from './enemy.js';

export function makeObject(g, d) {
  return { kind: d.type, def: g.data.objects[d.type], x: d.x, y: d.y, z: 0, vx: 0, vz: 0, state: 'ground', drop: d.drop || null, by: null };
}

export function updateObjects(stage) {
  const g = stage.g, p = stage.p;
  for (const o of stage.objects) {
    if (o.state === 'carried') { o.x = p.x; o.y = p.y; o.z = 34; continue; }
    if (o.state !== 'thrown') continue;
    o.x += o.vx; o.z += o.vz; o.vz -= GRAV;
    let broke = o.z <= 0 || o.x < stage.minX() - 8 || o.x > stage.maxX() + 8;
    for (const e of stage.enemies) {
      if (Math.abs(e.x - o.x) < 14 && Math.abs(e.y - o.y) < 14 && e.z < 24 && hurtEnemy(stage, e, o.def.damage, { dir: Math.sign(o.vx) || 1, knock: true, by: o.by })) { broke = true; break; }
    }
    if (broke) {
      o.state = 'broken';
      const x = Math.min(Math.max(o.x, stage.minX() + 6), stage.maxX() - 6);
      if (o.drop) stage.pickups.push({ kind: o.drop, def: g.data.objects[o.drop], x, y: o.y });
      stage.float({ x, y: o.y, z: 0 }, 'CRASH', '#fffdfb');
    }
  }
  stage.objects = stage.objects.filter(o => o.state !== 'broken');
  const m = g.party[g.active];
  stage.pickups = stage.pickups.filter(k => {
    if (p.z > 0 || Math.abs(k.x - p.x) > 12 || Math.abs(k.y - p.y) > 10 || m.hp >= m.max) return true;
    m.hp = Math.min(m.max, m.hp + k.def.heal);
    stage.float(p, '+' + k.def.heal, '#c20f16');
    return false;
  });
}
