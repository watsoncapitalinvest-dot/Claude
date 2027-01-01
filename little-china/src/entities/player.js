// Milestone 2: one body on the belt floor, driven by whichever character is active.
import { sec, airStep } from '../physics.js';

export function makePlayer(start) {
  return { x: start.x, y: start.y, z: 0, vx: 0, vz: 0, facing: 1, state: 'idle', t: 0, inv: 0, hw: 7 };
}

export function updatePlayer(stage, inp) {
  const g = stage.g, p = stage.p, c = g.data.characters[g.active];
  const walk = k => { p.x += inp.mx * c.speed * k; p.y += inp.my * c.speed * 0.7 * k; if (inp.mx) p.facing = inp.mx > 0 ? 1 : -1; };
  if (p.state === 'idle') {
    walk(1);
    if (p.x <= 1 && inp.mx < 0) return stage.leave();
    if (inp.pressed.swap) { const o = g.nextAvailable(); if (o) { g.active = o; p.state = 'swap'; p.t = sec(0.3); } }
    else if (inp.pressed.jump) { p.state = 'jump'; p.vz = c.jump; }
  } else if (p.state === 'jump') {
    walk(0.9);
    if (airStep(p)) p.state = 'idle';
  } else if (p.state === 'swap') {
    if (--p.t <= 0) p.state = 'idle';
  }
}
