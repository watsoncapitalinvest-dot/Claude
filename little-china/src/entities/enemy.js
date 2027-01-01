// Thugs. Every attack goes approach -> windup -> strike -> recover, and the windup is
// never shorter than MIN_TELL whatever the JSON says. Only maxAttackers of them may be
// winding up or closing at once; the rest hang back, so a crowd reads as a crowd and not a blender.
import { sec, airStep, inReach, clamp, MIN_TELL } from '../physics.js';

export const tellTicks = s => sec(Math.max(MIN_TELL, s));

export function makeEnemy(stage, type, x, y) {
  const def = stage.g.data.enemies[type];
  return {
    id: stage.nextId++, type, def, x, y, z: 0, vx: 0, vz: 0, facing: -1, hp: def.hp, maxHp: def.hp,
    state: 'enter', t: 0, token: false, cool: 0, flash: 0, hw: def.w / 2, hit: null, by: null, swings: 0, hitDone: false, gone: false,
  };
}

// The single way an enemy takes damage. Returns true if the hit counted.
export function hurtEnemy(stage, e, dmg, o = {}) {
  if (e.state === 'dead' || e.state === 'held' || e.state === 'thrown') return false;
  if ((e.state === 'down' || e.state === 'getup') && !o.force) return false;
  const boss = !!e.def.boss, dir = o.dir || 1;
  e.hp -= o.ko ? (boss ? 3 : e.hp) : dmg;
  e.flash = 8;
  stage.hitstop = Math.max(stage.hitstop, o.knock ? 5 : 3);
  if (e.hp <= 0) {
    e.hp = 0; e.state = 'dead'; e.t = sec(0.7); e.vx = dir * 2.6; e.vz = 2.6; e.token = false;
    stage.credit(o.by, o.accidental);
    stage.shake = Math.max(stage.shake, 6);
    return true;
  }
  if (boss) return true; // armoured: he takes the damage and keeps coming. "Winded" is the safe window.
  e.token = false;
  if (o.knock) { e.state = 'down'; e.t = sec(0.8); e.vx = dir * 2.2; e.vz = 2.4; }
  else { e.state = 'hurt'; e.t = sec(e.def.hitstun); e.vx = dir * 0.6; }
  return true;
}

export function stepToward(e, tx, ty, speed) {
  const dx = tx - e.x, dy = ty - e.y;
  if (Math.abs(dx) > 1) e.x += Math.sign(dx) * Math.min(speed, Math.abs(dx));
  if (Math.abs(dy) > 1) e.y += Math.sign(dy) * Math.min(speed * 0.7, Math.abs(dy));
}

function thugThink(stage, e) {
  const p = stage.p, d = e.def, dx = p.x - e.x, dy = p.y - e.y;
  e.facing = dx >= 0 ? 1 : -1;
  if (e.cool > 0) e.cool--;
  if (!e.token && e.cool <= 0 && stage.tokens() < stage.def.maxAttackers) e.token = true;
  if (e.token) {
    if (Math.abs(dx) <= d.reach + 4 && Math.abs(dy) <= 5 && p.state !== 'down') { e.state = 'windup'; e.t = tellTicks(d.windup); return; }
    stepToward(e, p.x - e.facing * (d.reach - 2), p.y, d.speed);
  } else {
    const side = e.x >= p.x ? 1 : -1;
    stepToward(e, p.x + side * (58 + (e.id % 3) * 12), p.y + (e.id % 2 ? 16 : -16), d.speed * 0.7);
  }
}

export function updateEnemy(stage, e, think = thugThink) {
  const p = stage.p, d = e.def;
  if (e.flash > 0) e.flash--;
  switch (e.state) {
    case 'dead':
      e.x += e.vx; e.vx *= 0.92; airStep(e);
      if (--e.t <= 0) e.gone = true;
      return;
    case 'enter': {
      const lo = stage.minX() + 16, hi = stage.maxX() - 16;
      if (e.x > lo && e.x < hi) { e.state = 'approach'; break; }
      e.facing = e.x <= lo ? 1 : -1;
      e.x += e.facing * d.speed * 1.5;
      return;
    }
    case 'held':
      e.x = p.x; e.y = p.y; e.z = 34; e.facing = p.facing;
      if (--e.t <= 0) { e.state = 'approach'; e.z = 0; e.x = p.x + p.facing * 14; e.cool = sec(0.5); p.carry = null; stage.float(e, 'BROKE FREE', '#0e8ab5'); }
      break;
    case 'thrown': {
      e.x += e.vx;
      const landed = airStep(e), dir = Math.sign(e.vx) || 1;
      for (const o of stage.enemies) {
        if (o !== e && !e.hit.has(o) && Math.abs(o.x - e.x) < 16 && Math.abs(o.y - e.y) < 14 && o.z < 24) {
          e.hit.add(o);
          hurtEnemy(stage, o, d.thrownDamage, { dir, knock: true, by: e.by });
        }
      }
      if (e.x <= stage.minX() || e.x >= stage.maxX()) e.vx = 0;
      if (landed) { e.state = 'approach'; hurtEnemy(stage, e, d.thrownDamage, { dir, knock: true, by: e.by }); }
      break;
    }
    case 'hurt': e.x += e.vx; e.vx *= 0.8; if (--e.t <= 0) e.state = 'approach'; break;
    case 'down':
      e.x += e.vx; e.vx *= 0.93; airStep(e);
      if (e.z <= 0 && --e.t <= 0) { e.state = 'getup'; e.t = sec(0.35); }
      break;
    case 'getup': if (--e.t <= 0) { e.state = 'approach'; e.cool = sec(0.4); } break;
    case 'approach': think(stage, e); break;
    case 'windup': if (--e.t <= 0) { e.state = 'strike'; e.t = sec(d.active); e.hitDone = false; } break;
    case 'strike':
      if (!e.hitDone && inReach(e, p, d.reach, 10) && p.z < 14) e.hitDone = stage.hitPlayer(d.damage, e.facing, d.knock);
      if (--e.t <= 0) { e.state = 'recover'; e.t = sec(d.recover); }
      break;
    case 'recover':
      if (--e.t <= 0) { e.state = 'approach'; e.token = false; e.cool = sec(d.cooldown + stage.g.rand() * 0.6); }
      break;
  }
  e.x = clamp(e.x, stage.minX(), stage.maxX());
  e.y = clamp(e.y, stage.floor.top, stage.floor.bottom);
}
