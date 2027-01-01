// Enemy bodies and their five behaviours. Numbers come from enemies.json.
import { GRAV, moveBody, sec } from '../physics.js';

export function makeEnemy(area, type, x, feetY, spawn) {
  const def = area.g.data.enemies[type], p = area.p;
  return {
    type, def, spawn, x: x - def.w / 2, y: feetY - def.h, w: def.w, h: def.h, vx: 0, vy: 0,
    facing: p.x + p.w / 2 < x ? -1 : 1, hp: def.hp, maxHp: def.hp, t: 0, flash: 0, baseY: feetY - def.h - (def.amp || 0),
    state: 'idle', onGround: false, through: false, gone: false, tell: 0,
  };
}

export function enemyShot(area, e, vx, vy, g = 0) {
  area.shots.push({ x: e.x + e.w / 2 - 3, y: e.y + e.h * 0.35, w: 6, h: 6, vx, vy, g, from: 'enemy', damage: e.def.shotDamage, life: 200 });
}

const AI = {
  // Walks, turns at walls and at the edge of whatever it is standing on.
  walker(area, e) {
    const d = e.def, ts = area.ts;
    e.vx = e.facing * d.speed; e.vy = Math.min(e.vy + GRAV, 6.5);
    const wasGround = e.onGround;
    moveBody(e, area);
    if (e.hitWall) e.facing = -e.hitWall;
    else if (e.onGround && wasGround) {
      const tx = Math.floor((e.facing > 0 ? e.x + e.w + 1 : e.x - 1) / ts), ty = Math.floor((e.y + e.h + 2) / ts);
      if (!area.solid(tx, ty) && !area.oneway(tx, ty)) e.facing = -e.facing;
    }
  },
  // Sits, then jumps at wherever the player is.
  hopper(area, e) {
    const d = e.def, p = area.p;
    e.vy = Math.min(e.vy + GRAV, 6.5);
    if (e.onGround) {
      e.vx = 0;
      if (++e.t >= sec(d.every)) { e.t = 0; e.facing = p.x + p.w / 2 < e.x + e.w / 2 ? -1 : 1; e.vy = -d.jump; e.vx = e.facing * d.speed; }
    }
    const vx = e.vx;
    moveBody(e, area);
    if (!e.onGround && !e.hitWall) e.vx = vx;
  },
  // Crosses on a wave and ignores the walls.
  flyer(area, e) {
    const d = e.def;
    e.t++;
    e.x += e.facing * d.speed;
    e.y = e.baseY + Math.sin(e.t / 18) * d.amp;
    if (e.x < 8 || e.x + e.w > area.w * area.ts - 8) e.facing = -e.facing;
  },
  // Fixed gun. Blinks for d.tell seconds before every shot.
  turret(area, e) {
    const d = e.def, p = area.p;
    e.vy = Math.min(e.vy + GRAV, 6.5); e.vx = 0;
    moveBody(e, area);
    const dx = p.x + p.w / 2 - (e.x + e.w / 2);
    e.facing = dx < 0 ? -1 : 1;
    const every = sec(d.every), tell = sec(d.tell);
    e.t++;
    e.tell = e.t >= every - tell ? 1 : 0;
    if (e.t >= every) { e.t = 0; if (Math.abs(dx) <= d.range) enemyShot(area, e, e.facing * d.shot, 0); }
  },
};

export function updateEnemy(area, e) {
  if (e.flash > 0) e.flash--;
  (AI[e.def.ai] || AI.walker)(area, e);
  if (e.y > area.h * area.ts + 40) e.gone = true; // fell out of the level
}

export function hurtEnemy(area, e, dmg, dir = 0) {
  e.hp -= dmg; e.flash = 8;
  if (!e.def.boss && dir) { e.x += dir * 3; }
  if (e.hp > 0) return;
  e.gone = true; e.dead = true;
  area.g.score += e.def.score || 0;
  const items = area.g.data.items, g = area.g;
  if (g.rand() < (e.def.drop || 0)) {
    const kind = g.rand() < items.dropOdds.food ? 'food' : 'ammo';
    area.pickups.push({ kind, def: items[kind], x: e.x + e.w / 2, y: e.y + e.h - 4, t: sec(8) });
  }
}
