// The overhead district. On foot you can go anywhere that is not a wall or water, swing
// your weapon, and step onto an entrance to go inside. The vehicle keeps to the roads,
// shrugs off anything on foot, and its gun is the only thing that clears a barricade.
import { moveBox, clamp, sec } from '../physics.js';
import { PAL } from '../render.js';
import { drawHud } from './hud.js';

const DIRS = [[0, -1], [1, 0], [0, 1], [-1, 0]];

export class MapScene {
  constructor(g, marker, msg) {
    this.name = 'map'; this.g = g;
    const w = this.def = g.data.world;
    this.ts = w.tile; this.rows = w.tiles; this.w = this.rows[0].length; this.h = this.rows.length;
    this.ent = {}; this.spawns = [];
    for (let ty = 0; ty < this.h; ty++) for (let tx = 0; tx < this.w; tx++) {
      const c = this.rows[ty][tx];
      if (w.entrances[c]) this.ent[c] = { key: c, tx, ty, ...w.entrances[c] };
      if (w.spawns[c]) this.spawns.push({ type: w.spawns[c], ...this.centre(tx, ty), armed: true, live: null });
    }
    if (!g.mapState) {
      g.mapState = { mode: 'foot', foot: { ...this.centre(w.start.tx, w.start.ty), dir: 2 }, car: { ...this.centre(w.vehicle.tx, w.vehicle.ty), dir: 1 } };
    }
    this.s = g.mapState;
    if (marker && this.ent[marker]) { const e = this.ent[marker]; this.s.mode = 'foot'; Object.assign(this.s.foot, this.centre(e.tx, e.ty)); }
    // Standing on an entrance or beside the vehicle does nothing until you have stepped away once.
    this.hold = true; this.carHold = true;
    this.enemies = []; this.shots = []; this.atk = 0; this.inv = sec(1); this.cd = 0; this.t = 0;
    this.msg = msg ? { text: msg, t: 240 } : null;
    this.camX = 0; this.camY = 0; this.camera(true);
  }

  centre(tx, ty) { return { x: tx * this.ts + this.ts / 2, y: ty * this.ts + this.ts / 2 }; }
  tile(tx, ty) {
    const c = (this.rows[ty] || '')[tx] || '#';
    if (c === 'x') return this.g.broken[tx + ',' + ty] ? '.' : 'x';
    return this.def.spawns[c] ? '.' : c;
  }
  at(x, y) { return this.tile(Math.floor(x / this.ts), Math.floor(y / this.ts)); }
  footSolid = (x, y) => { const c = this.at(x, y); return c === '#' || c === 'w' || c === 'x'; };
  roadSolid = (x, y) => this.at(x, y) !== '.';
  carHere() { const v = this.def.vehicle; return !v.needs || !!this.g.flags[v.needs]; }
  camera(snap) {
    const f = this.s.mode === 'car' ? this.s.car : this.s.foot;
    const tx = clamp(f.x - 192, 0, this.w * this.ts - 384), ty = clamp(f.y - 116, 0, this.h * this.ts - 201);
    this.camX = snap ? tx : this.camX + (tx - this.camX) * 0.2;
    this.camY = snap ? ty : this.camY + (ty - this.camY) * 0.2;
  }

  hurt(dmg) {
    if (this.inv > 0 || this.s.mode === 'car') return;
    const g = this.g, was = g.active, res = g.hurtActive(dmg);
    this.inv = sec(1.5);
    if (res === 'over') g.gameOver();
    else if (res === 'captured') this.msg = { text: g.data.characters[was].name.toUpperCase() + ' CAPTURED', t: 180 };
  }

  updateEnemies() {
    const g = this.g, s = this.s, me = s.mode === 'car' ? s.car : s.foot;
    const near = (p, m) => p.x > this.camX - m && p.x < this.camX + 384 + m && p.y > this.camY - m && p.y < this.camY + 216 + m;
    for (const sp of this.spawns) {
      if (sp.live && sp.live.gone) sp.live = null;
      if (sp.live) { if (!near(sp.live, 120)) { sp.live.gone = true; sp.live = null; } continue; }
      if (!sp.armed) { if (!near(sp, 40)) sp.armed = true; continue; }
      if (near(sp, 16) && Math.hypot(sp.x - me.x, sp.y - me.y) > 56) {
        const d = this.def.mapEnemies[sp.type];
        sp.live = { type: sp.type, def: d, x: sp.x, y: sp.y, hp: d.hp, dir: 1, flash: 0, gone: false };
        sp.armed = false; this.enemies.push(sp.live);
      }
    }
    for (const e of this.enemies) {
      if (e.flash > 0) e.flash--;
      if (e.type === 'roller') { if (!moveBox(e, e.dir * e.def.speed, 0, 6, this.roadSolid)) e.dir = -e.dir; }
      else {
        const dx = me.x - e.x, dy = me.y - e.y;
        moveBox(e, Math.abs(dx) > 2 ? Math.sign(dx) * e.def.speed : 0, Math.abs(dy) > 2 ? Math.sign(dy) * e.def.speed : 0, 5, this.footSolid);
      }
      if (Math.abs(e.x - me.x) < 11 && Math.abs(e.y - me.y) < 11) {
        if (s.mode === 'car') { if (e.type !== 'roller') { e.gone = true; g.score += e.def.score; } }
        else { this.hurt(e.def.touch); if (g.scene !== this) return; }
      }
    }
    this.enemies = this.enemies.filter(e => !e.gone);
  }

  update(inp) {
    const g = this.g, s = this.s, ts = this.ts;
    this.t++;
    if (this.msg && --this.msg.t <= 0) this.msg = null;
    if (this.inv > 0) this.inv--;
    if (this.cd > 0) this.cd--;
    if (this.atk > 0) this.atk--;
    if (inp.pressed.start) { g.openStatus(); return; }
    const dirOf = () => (inp.mx ? (inp.mx > 0 ? 1 : 3) : inp.my ? (inp.my > 0 ? 2 : 0) : null);

    if (s.mode === 'car') {
      const car = s.car, d = dirOf();
      if (d !== null) { car.dir = d; moveBox(car, inp.mx * 1.9, inp.my * 1.9, 6, this.roadSolid); }
      if (inp.pressed.attack && this.cd <= 0) { this.cd = 24; const [dx, dy] = DIRS[car.dir]; this.shots.push({ x: car.x, y: car.y, dx, dy, life: 28 }); }
      if (inp.pressed.sub) { s.mode = 'foot'; Object.assign(s.foot, { x: car.x, y: car.y }); this.carHold = true; }
    } else {
      const f = s.foot, d = dirOf();
      if (d !== null) f.dir = d;
      moveBox(f, inp.mx * 1.25, inp.my * 1.25, 4, this.footSolid);
      if (inp.pressed.swap) { const o = g.nextAvailable(); if (o) g.active = o; }
      if (inp.pressed.attack && this.cd <= 0) {
        const W = g.data.characters[g.active].weapon, [dx, dy] = DIRS[f.dir];
        this.cd = W.cooldown; this.atk = W.time;
        const r = W.reach * 0.7, hx = f.x + dx * r / 2, hy = f.y + dy * r / 2;
        for (const e of this.enemies) if (Math.abs(e.x - hx) < r / 2 + 7 && Math.abs(e.y - hy) < r / 2 + 7) {
          e.hp -= W.damage; e.flash = 8; e.x += dx * 4; e.y += dy * 4;
          if (e.hp <= 0) { e.gone = true; g.score += e.def.score; }
        }
      }
      const tx = Math.floor(f.x / ts), ty = Math.floor(f.y / ts), here = this.ent[this.tile(tx, ty)];
      if (!here) this.hold = false;
      else if (!this.hold) { g.enterArea(here.area, here.door); return; }
      if (this.carHere()) {
        const close = Math.hypot(f.x - s.car.x, f.y - s.car.y) < 11;
        if (!close) this.carHold = false; else if (!this.carHold) s.mode = 'car';
      }
    }

    // The vehicle's gun: stops at the first wall, opens the first barricade.
    for (const b of this.shots) {
      b.x += b.dx * 5; b.y += b.dy * 5; b.life--;
      const tx = Math.floor(b.x / ts), ty = Math.floor(b.y / ts), c = this.tile(tx, ty);
      if (c === 'x') { g.broken[tx + ',' + ty] = true; b.life = 0; g.score += 100; }
      else if (c === '#') b.life = 0;
      for (const e of this.enemies) if (e.type !== 'roller' && Math.abs(e.x - b.x) < 9 && Math.abs(e.y - b.y) < 9) { e.gone = true; g.score += e.def.score; b.life = 0; }
    }
    this.shots = this.shots.filter(b => b.life > 0);

    this.updateEnemies();
    if (g.scene !== this) return;
    this.camera(false);
  }

  hint() {
    const s = this.s;
    if (s.mode === 'car') return 'Z: fire · X: get out';
    if (this.carHere() && Math.hypot(s.foot.x - s.car.x, s.foot.y - s.car.y) < 30) return 'walk into the truck to drive it';
    return '';
  }

  render(r) {
    const g = this.g, ts = this.ts, s = this.s, cx = Math.round(this.camX), cy = Math.round(this.camY) - 15;
    r.clear(PAL.ink);
    const tx0 = Math.floor(cx / ts), ty0 = Math.floor(cy / ts);
    for (let ty = ty0; ty <= ty0 + 14; ty++) for (let tx = tx0; tx <= tx0 + 24; tx++) {
      const c = this.tile(tx, ty), x = tx * ts - cx, y = ty * ts - cy, k = (tx * 7 + ty * 13) % 5;
      if (c === '#') { r.rect(x, y, ts, ts, k < 2 ? '#1c2138' : '#171b2f'); if (k === 0) r.rect(x + 3, y + 3, 4, 3, PAL.teal, 0.5); if (k === 3) r.rect(x + 8, y + 9, 5, 2, PAL.magenta, 0.5); }
      else if (c === 'w') { r.rect(x, y, ts, ts, '#0b3a52'); if ((tx + ty + (this.t >> 5)) % 3 === 0) r.rect(x + 3, y + 7, 8, 1, PAL.blue); }
      else if (c === ',') r.rect(x, y, ts, ts, '#3a3540');
      else {
        r.rect(x, y, ts, ts, '#2b2e3a');
        if (c === '.' && (tx + ty) % 2 === 0) r.rect(x + 7, y + 7, 2, 2, '#4a4e5e');
        if (c === 'x') { r.rect(x + 1, y + 4, 14, 8, PAL.gold); r.rect(x + 3, y + 6, 3, 4, PAL.ink); r.rect(x + 10, y + 6, 3, 4, PAL.ink); }
        const e = this.ent[c];
        if (e) { r.rect(x + 2, y + 2, 12, 12, PAL.ink); r.rect(x + 4, y + 4, 8, 8, PAL.teal, 0.8); r.text(e.label, x + 8, y - 8, PAL.cream, 'center', 7); }
      }
    }
    if (this.carHere()) {
      const v = s.car, horiz = v.dir % 2 === 1, w = horiz ? 18 : 12, h = horiz ? 12 : 18, [dx, dy] = DIRS[v.dir];
      r.block('vehicle', v.x - cx - w / 2, v.y - cy - h / 2, w, h, PAL.gold, '', v.dir === 3);
      r.rect(v.x - cx + dx * 6 - 3, v.y - cy + dy * 6 - 3, 6, 6, PAL.cream);
    }
    for (const e of this.enemies) r.block('map-' + e.type, e.x - cx - 6, e.y - cy - 6, 12, 12, e.flash > 0 ? PAL.cream : e.def.color, '');
    for (const b of this.shots) r.rect(b.x - cx - 2, b.y - cy - 2, 4, 4, PAL.cream);
    if (s.mode === 'foot' && !(this.inv > 0 && this.t % 6 < 3)) {
      const f = s.foot, c = g.data.characters[g.active], [dx, dy] = DIRS[f.dir];
      r.block(g.active + '-map', f.x - cx - 5, f.y - cy - 6, 10, 12, c.color, c.name[0]);
      if (this.atk > 0) { const R = c.weapon.reach * 0.7; r.rect(f.x - cx + (dx < 0 ? -R : dx > 0 ? 0 : -3), f.y - cy + (dy < 0 ? -R : dy > 0 ? 0 : -3), dx ? R : 6, dy ? R : 6, PAL.cream, 0.85); }
    }
    drawHud(r, g, this.def.name.toUpperCase());
    const hint = this.hint();
    if (hint) { r.rect(0, r.H - 12, r.W, 12, '#000000', 0.6); r.text(hint, r.W / 2, r.H - 10, PAL.cream, 'center', 7); }
    if (this.msg) { r.rect(30, 24, r.W - 60, 14, '#000000', 0.75); r.text(this.msg.text, r.W / 2, 27, PAL.gold, 'center', 8); }
  }
}
