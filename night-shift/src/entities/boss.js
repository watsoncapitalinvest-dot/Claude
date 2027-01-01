// The end-of-area boss: walks you down, stops and blinks, throws a three-way spread,
// and every second cycle jumps to where you are standing.
import { GRAV, moveBody, sec } from '../physics.js';
import { enemyShot } from './enemy.js';

export function updateBoss(area, e) {
  const d = e.def, p = area.p;
  if (e.flash > 0) e.flash--;
  const dx = p.x + p.w / 2 - (e.x + e.w / 2);
  e.vy = Math.min(e.vy + GRAV, 6.5);
  e.tell = 0;
  switch (e.state) {
    case 'idle': e.state = 'walk'; e.t = sec(d.walk); e.cycle = 0; break;
    case 'walk':
      e.facing = dx < 0 ? -1 : 1; e.vx = e.facing * d.speed;
      if (--e.t <= 0) { e.state = 'tell'; e.t = sec(d.tell); }
      break;
    case 'tell':
      e.vx = 0; e.tell = 1;
      if (--e.t <= 0) {
        for (const [vx, vy, g] of [[d.shot, 0, 0], [d.shot * 0.8, -1.6, 0.06], [d.shot * 0.6, -3.2, 0.12]]) enemyShot(area, e, e.facing * vx, vy, g);
        e.cycle++;
        if (e.cycle % 2 === 0 && e.onGround) { e.state = 'jump'; e.vy = -d.jump; e.vx = Math.max(-2.2, Math.min(2.2, dx / 42)); }
        else { e.state = 'walk'; e.t = sec(d.walk); }
      }
      break;
    case 'jump': {
      const vx = e.vx;
      moveBody(e, area);
      if (e.onGround) { e.state = 'walk'; e.t = sec(d.walk); area.shake = 8; } else if (!e.hitWall) e.vx = vx;
      return;
    }
  }
  moveBody(e, area);
}
