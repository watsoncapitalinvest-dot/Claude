// The side-view body. Whoever is active supplies the speed, jump and weapon from characters.json.
import { GRAV, moveBody, clamp } from '../physics.js';

export const STAND = 22, CROUCH = 13, PW = 10;

export function makePlayer(x, y) {
  return {
    x, y, w: PW, h: STAND, vx: 0, vy: 0, facing: 1, onGround: false, through: false,
    ladder: false, crouch: false, atk: null, cd: 0, inv: 0, hurtT: 0, coyote: 0, jbuf: 0, drop: 0, swapT: 0,
    safe: { x, y }, safeT: 0,
  };
}

function setHeight(area, p, h) {
  if (p.h === h) return;
  if (h > p.h) { // standing up needs headroom
    const ty = Math.floor((p.y + p.h - h) / area.ts);
    for (let tx = Math.floor(p.x / area.ts); tx <= Math.floor((p.x + p.w - 0.01) / area.ts); tx++) if (area.solid(tx, ty)) return;
  }
  p.y += p.h - h; p.h = h;
}

// Where the weapon is, for the swing in progress. Forward, overhead, or downward.
export function attackBox(p, W, dir) {
  const cx = p.x + p.w / 2;
  if (dir === 'up') return { x: cx - 7, y: p.y - W.up, w: 14, h: W.up + 4 };
  if (dir === 'down') return p.onGround
    ? { x: p.facing > 0 ? cx : cx - W.reach * 0.8, y: p.y + p.h - 8, w: W.reach * 0.8, h: 8 }
    : { x: cx - 7, y: p.y + p.h - 4, w: 14, h: W.down + 4 };
  return { x: p.facing > 0 ? cx : cx - W.reach, y: p.y + 5, w: W.reach, h: W.thick };
}

export function updatePlayer(area, inp) {
  const g = area.g, p = area.p, c = g.data.characters[g.active], m = g.party[g.active], W = c.weapon;
  if (p.inv > 0) p.inv--;
  if (p.cd > 0) p.cd--;
  if (p.swapT > 0) p.swapT--;
  if (p.drop > 0) p.drop--;
  if (inp.pressed.jump) p.jbuf = 6; else if (p.jbuf > 0) p.jbuf--;
  if (p.onGround) p.coyote = 6; else if (p.coyote > 0) p.coyote--;
  const cx = () => p.x + p.w / 2;
  const water = area.isWater(cx(), p.y + p.h / 2);

  if (p.hurtT > 0) p.hurtT--;
  else {
    const onL = area.at(cx(), p.y + p.h - 1) === 'H' || area.at(cx(), p.y + 4) === 'H';
    const below = area.at(cx(), p.y + p.h + 2) === 'H';
    // Climbing off the top rung: step up onto it rather than dropping back down the ladder.
    const rung = Math.floor((p.y + p.h - 1) / area.ts);
    if (p.ladder && inp.my < 0 && p.y + p.h - rung * area.ts <= 4 && area.oneway(Math.floor(cx() / area.ts), rung)) {
      p.y = rung * area.ts - p.h; p.vy = 0; p.ladder = false; p.coyote = 6;
    } else if (p.ladder) {
      if (!onL) p.ladder = false;
      else {
        p.vx = 0; p.vy = inp.my * c.climb;
        if (inp.mx) p.facing = inp.mx;
        if (p.jbuf > 0) { p.jbuf = 0; p.ladder = false; p.vy = inp.my > 0 ? 0 : -c.jump * 0.7; p.vx = inp.mx * c.speed; }
      }
    } else if ((inp.my < 0 && onL && !(p.onGround && !below && area.at(cx(), p.y + 4) !== 'H' && area.at(cx(), p.y + p.h - 1) !== 'H')) || (inp.my > 0 && below && p.onGround)) {
      setHeight(area, p, STAND); p.crouch = false;
      p.ladder = true; p.x = Math.floor(cx() / area.ts) * area.ts + (area.ts - p.w) / 2; p.vx = 0; p.vy = inp.my * c.climb;
    }
    if (!p.ladder) {
      p.crouch = p.onGround && inp.my > 0 && !water;
      setHeight(area, p, p.crouch ? CROUCH : STAND);
      if (p.h === CROUCH) p.crouch = true; // no headroom: stay down
      p.vx = p.crouch ? 0 : inp.mx * c.speed * (water ? 0.6 : 1);
      if (inp.mx) p.facing = inp.mx;
      if (water) { if (inp.pressed.jump) p.vy = -c.swim; }
      else {
        if (p.jbuf > 0 && p.coyote > 0) {
          p.jbuf = 0; p.coyote = 0;
          if (p.crouch && area.onewayUnder(p)) p.drop = 10; else p.vy = -c.jump;
        }
        if (!inp.held.jump && p.vy < -1.6) p.vy = -1.6; // let go early for a short hop
      }
    }
    if (inp.pressed.attack && p.cd <= 0) {
      const dir = inp.my < 0 ? 'up' : inp.my > 0 && (p.crouch || !p.onGround) ? 'down' : 'fwd';
      p.atk = { dir, t: 0, hit: new Set() }; p.cd = W.cooldown;
    }
    if (inp.pressed.sub && m.ammo > 0 && p.cd <= 0) {
      m.ammo--; p.cd = 12;
      area.shots.push({ x: cx() - 3, y: p.y + 6, w: 6, h: 6, vx: p.facing * c.sub.speed, vy: 0, g: 0, from: 'player', damage: c.sub.damage, life: 90 });
    }
    if (inp.pressed.swap) { const o = g.nextAvailable(); if (o) { g.active = o; p.swapT = 12; } }
  }

  if (!p.ladder) {
    p.vy += water ? 0.07 : GRAV;
    if (water) { p.vy *= 0.97; p.vy = clamp(p.vy, -3, 1.1); } else p.vy = Math.min(p.vy, 6.5);
  }
  p.through = p.ladder || p.drop > 0;
  moveBody(p, area);
  if (p.ladder && p.onGround && inp.my > 0) p.ladder = false;

  // Last place he stood safely: where a fall puts him back.
  if (p.onGround && !area.touchingSpikes(p) && ++p.safeT >= 20) { p.safe = { x: p.x, y: p.y + p.h - STAND }; p.safeT = 0; }

  if (p.atk) {
    const a = p.atk, box = attackBox(p, W, a.dir);
    area.strike(box, W.damage, a.hit, a.dir === 'fwd' ? p.facing : 0);
    if (++a.t >= W.time) p.atk = null;
  }
}
