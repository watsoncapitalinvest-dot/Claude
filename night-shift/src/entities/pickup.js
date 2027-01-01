// Things to collect in a stage, and everything that flies.
import { overlap } from '../physics.js';
import { hurtEnemy } from './enemy.js';

export function updatePickups(area) {
  const g = area.g, p = area.p, m = g.party[g.active];
  area.pickups = area.pickups.filter(k => {
    if (k.t !== undefined && --k.t <= 0) return false; // dropped items do not wait for ever
    if (!overlap(p, { x: k.x - 6, y: k.y - 10, w: 12, h: 12 })) return true;
    if (k.def.heal) { if (m.hp >= m.max) return true; m.hp = Math.min(m.max, m.hp + k.def.heal); }
    if (k.def.ammo) m.ammo = Math.min(99, m.ammo + k.def.ammo);
    area.float(k.x, k.y - 14, k.def.heal ? '+' + k.def.heal : 'x' + k.def.ammo);
    return false;
  });
  area.goals = area.goals.filter(o => {
    if (!overlap(p, { x: o.x - 7, y: o.y - 12, w: 14, h: 14 })) return true;
    area.float(o.x, o.y - 14, 'SHUT'); g.score += 500;
    return false;
  });
}

export function updateShots(area) {
  const p = area.p, ts = area.ts;
  for (const s of area.shots) {
    s.x += s.vx; s.vy += s.g; s.y += s.vy; s.life--;
    if (s.life <= 0 || area.solid(Math.floor((s.x + 3) / ts), Math.floor((s.y + 3) / ts))) { s.gone = true; continue; }
    if (s.from === 'enemy') {
      if (overlap(s, p) && area.hurtPlayer(s.damage, Math.sign(s.vx) || 1)) s.gone = true;
    } else {
      for (const e of area.enemies) if (!e.gone && overlap(s, e)) { hurtEnemy(area, e, s.damage, Math.sign(s.vx)); s.gone = true; break; }
    }
  }
  area.shots = area.shots.filter(s => !s.gone);
}
