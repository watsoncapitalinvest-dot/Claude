// A side-view area: tiles, ladders, one-way platforms, spikes, water, doors, enemies that
// come back when their spawn point scrolls out of sight, a boss, a cell, a clock.
// Everything is read out of data/areas/<id>.json.
import { sec, clamp, overlap } from '../physics.js';
import { PAL } from '../render.js';
import { drawHud } from './hud.js';
import { makePlayer, updatePlayer, attackBox, STAND, PW } from '../entities/player.js';
import { makeEnemy, updateEnemy, hurtEnemy } from '../entities/enemy.js';
import { updateBoss } from '../entities/boss.js';
import { updatePickups, updateShots } from '../entities/pickup.js';

const TERRAIN = '#=H^~X';

export class AreaScene {
  constructor(g, id, doorId) {
    this.name = 'area'; this.g = g; this.id = id;
    const def = this.def = g.data.areas[id];
    this.ts = 16; this.w = def.tiles[0].length; this.h = def.tiles.length;
    const glyphE = {}, glyphI = {};
    for (const [k, e] of Object.entries(g.data.enemies)) glyphE[e.glyph] = k;
    for (const [k, it] of Object.entries(g.data.items)) if (it.glyph) glyphI[it.glyph] = k;
    this.grid = []; this.doors = {}; this.spawns = []; this.pickups = []; this.goals = []; this.cell = null;
    for (let ty = 0; ty < this.h; ty++) for (let tx = 0; tx < this.w; tx++) {
      const c = def.tiles[ty][tx], x = tx * 16 + 8, feet = (ty + 1) * 16;
      this.grid.push(TERRAIN.includes(c) ? c : '.');
      if (def.doors[c]) this.doors[c] = { id: c, tx, ty, ...def.doors[c] };
      else if (glyphE[c]) {
        const boss = !!g.data.enemies[glyphE[c]].boss;
        if (!(boss && def.bossFlag && g.flags[def.bossFlag])) this.spawns.push({ type: glyphE[c], x, y: feet, armed: true, live: null, boss });
      } else if (glyphI[c]) this.pickups.push({ kind: glyphI[c], def: g.data.items[glyphI[c]], x, y: feet - 2 });
      else if (c === 'o' && !(def.goalFlag && g.flags[def.goalFlag])) this.goals.push({ x, y: feet - 2 });
      else if (c === 'C') this.cell = { x, y: feet };
    }
    const d = this.doors[doorId] || Object.values(this.doors)[0];
    this.entry = d;
    this.p = makePlayer(d.tx * 16 + (16 - PW) / 2, (d.ty + 1) * 16 - STAND);
    this.enemies = []; this.shots = []; this.fx = [];
    this.t = 0; this.shake = 0; this.banner = null; this.done = 0;
    this.timeLeft = def.timer ? sec(def.timer) : 0;
    this.goalTotal = this.goals.length;
    this.camX = 0; this.camY = 0; this.camera(true);
  }

  // --- tiles ---
  tile(tx, ty) { return tx < 0 || tx >= this.w || ty < 0 ? '#' : ty >= this.h ? '.' : this.grid[ty * this.w + tx]; }
  at(x, y) { return this.tile(Math.floor(x / 16), Math.floor(y / 16)); }
  solid(tx, ty) { const c = this.tile(tx, ty); return c === '#' || (c === 'X' && !this.g.flags[this.def.lock]); }
  oneway(tx, ty) { const c = this.tile(tx, ty); return c === '=' || (c === 'H' && this.tile(tx, ty - 1) !== 'H' && !this.solid(tx, ty - 1)); }
  isWater(x, y) { const c = this.at(x, y); return c === '~' || (!!this.def.water && c !== '#'); }
  onewayUnder(b) { const ty = Math.floor((b.y + b.h + 1) / 16); for (let tx = Math.floor(b.x / 16); tx <= Math.floor((b.x + b.w - 0.01) / 16); tx++) if (this.solid(tx, ty)) return false; return true; }
  touchingSpikes(b) {
    for (const [x, y] of [[b.x + 1, b.y + b.h - 1], [b.x + b.w - 1, b.y + b.h - 1], [b.x + 1, b.y + 1], [b.x + b.w - 1, b.y + 1], [b.x + b.w / 2, b.y + b.h / 2]]) if (this.at(x, y) === '^') return true;
    return false;
  }

  float(x, y, text, color = PAL.cream) { this.fx.push({ x, y, text, color, t: 50 }); }
  say(text, t = 150) { this.banner = { text, t }; }

  // The player's weapon against everything it overlaps, once per swing.
  strike(box, dmg, hit, dir) {
    for (const e of this.enemies) if (!e.gone && !hit.has(e) && overlap(box, e)) { hit.add(e); hurtEnemy(this, e, dmg, dir); }
    for (const s of this.shots) if (s.from === 'enemy' && overlap(box, s)) s.gone = true; // a swing knocks a shot out of the air
  }

  // The single way the player takes damage in a stage. Returns true if it counted.
  hurtPlayer(dmg, dir) {
    const p = this.p, g = this.g;
    if (p.inv > 0 || this.done) return false;
    const was = g.active, res = g.hurtActive(dmg);
    p.inv = sec(1.5); p.hurtT = 14; p.ladder = false; p.atk = null;
    p.vx = dir * 1.6; p.vy = this.isWater(p.x, p.y) ? -1 : -2.6;
    this.shake = 5;
    if (res === 'over') { g.gameOver(); return true; }
    if (res === 'captured') this.say(g.data.characters[was].name.toUpperCase() + ' CAPTURED');
    return true;
  }

  useDoor(d) {
    const g = this.g;
    if (d.needs && !g.flags[d.needs]) { this.float(d.tx * 16 + 8, d.ty * 16 - 6, 'LOCKED'); return; }
    if (d.map) g.toMap(d.map); else g.enterArea(d.area, d.door);
  }

  updateSpawns() {
    const cam = { x: this.camX, y: this.camY, w: 384, h: 216 };
    const near = (s, m) => s.x > cam.x - m && s.x < cam.x + cam.w + m && s.y > cam.y - m && s.y < cam.y + cam.h + m + 16;
    for (const s of this.spawns) {
      if (s.live && s.live.gone) { if (s.boss && s.live.dead) s.dead = true; s.live = null; }
      if (s.dead) continue;
      if (s.live) {
        // Far enough off screen, an ordinary enemy is put away until you come back.
        const e = s.live;
        if (!s.boss && (e.x < cam.x - 140 || e.x > cam.x + cam.w + 140 || e.y < cam.y - 140 || e.y > cam.y + cam.h + 140)) { e.gone = true; s.live = null; }
        continue;
      }
      if (!s.armed) { if (!near(s, 48)) s.armed = true; continue; }
      if (near(s, 24) && Math.abs(s.x - (this.p.x + 5)) > 40) {
        s.live = makeEnemy(this, s.type, s.x, s.y, s); s.armed = false;
        this.enemies.push(s.live);
        if (s.boss) this.say(s.live.def.name);
      }
    }
  }

  camera(snap) {
    const p = this.p, tx = clamp(p.x + p.w / 2 - 192, 0, Math.max(0, this.w * 16 - 384)), ty = clamp(p.y + p.h / 2 - 116, 0, Math.max(0, this.h * 16 - 216));
    this.camX = snap ? tx : this.camX + (tx - this.camX) * 0.2;
    this.camY = snap ? ty : this.camY + (ty - this.camY) * 0.2;
  }

  update(inp) {
    const g = this.g, p = this.p;
    this.t++;
    if (this.banner && --this.banner.t <= 0) this.banner = null;
    for (const f of this.fx) { f.t--; f.y -= 0.3; }
    this.fx = this.fx.filter(f => f.t > 0);
    if (this.shake > 0) this.shake--;
    if (this.done) { if (--this.done <= 0) g.win(); return; }
    if (inp.pressed.start) { g.openStatus(); return; }

    updatePlayer(this, inp);
    p.x = clamp(p.x, 0, this.w * 16 - p.w);

    // doors: press up while standing in one
    if (inp.up && p.hurtT <= 0) {
      for (const d of Object.values(this.doors)) {
        if (overlap(p, { x: d.tx * 16 + 2, y: d.ty * 16, w: 12, h: 16 })) { this.useDoor(d); if (g.scene !== this) return; break; }
      }
    }

    this.updateSpawns();
    for (const e of this.enemies) (e.def.boss ? updateBoss : updateEnemy)(this, e);
    updateShots(this);
    if (g.scene !== this) return;
    for (const e of this.enemies) {
      if (!e.gone && overlap(e, p)) { this.hurtPlayer(e.def.touch, p.x + p.w / 2 < e.x + e.w / 2 ? -1 : 1); if (g.scene !== this) return; }
    }
    for (const e of this.enemies) if (e.gone && e.dead && e.def.boss && this.def.bossFlag && !g.flags[this.def.bossFlag]) {
      g.flags[this.def.bossFlag] = true; this.say('THE WAY IS OPEN', 240); this.shake = 20;
      for (const id of g.roster) if (!g.party[id].captured) g.party[id].hp = g.party[id].max;
    }
    this.enemies = this.enemies.filter(e => !e.gone);
    updatePickups(this);

    // hazards
    if (this.touchingSpikes(p) && this.hurtPlayer(4, -p.facing)) { if (g.scene !== this) return; p.vy = this.def.water ? -1.5 : -4.2; }
    if (p.y > this.h * 16 + 24) {
      const ok = this.hurtPlayer(4, 0) || p.inv > 0;
      if (g.scene !== this) return;
      if (ok) { p.x = p.safe.x; p.y = p.safe.y; p.vx = p.vy = 0; p.h = STAND; }
    }

    // the cell
    if (this.cell && Math.abs(p.x + p.w / 2 - this.cell.x) < 18 && Math.abs(p.y + p.h - this.cell.y) < 20) {
      const freed = g.freeCaptives();
      if (freed.length) this.say(freed.map(id => g.data.characters[id].name.toUpperCase()).join(', ') + ' FREED', 200);
    }

    // timed areas
    if (this.def.timer) {
      if (this.goalTotal && !this.goals.length && !g.flags[this.def.goalFlag]) { g.flags[this.def.goalFlag] = true; this.done = sec(2.5); this.say('ALL ' + this.def.goalName + ' SHUT', 200); return; }
      if (!g.flags[this.def.goalFlag] && --this.timeLeft <= 0) {
        const was = g.active, res = g.hurtActive(999);
        if (res === 'over') { g.gameOver(); return; }
        g.toMap(Object.values(this.doors).find(d => d.map).map, 'Out of time. ' + g.data.characters[was].name + ' did not make it out.');
        return;
      }
    }
    this.camera(false);
  }

  // ---------- drawing: placeholder blocks, or art/ sprites where they exist ----------
  render(r) {
    const g = this.g, p = this.p, bg = this.def.bg;
    const sh = this.shake > 0 ? (this.t % 2 ? 1 : -1) : 0;
    const cx = Math.round(this.camX) + sh, cy = Math.round(this.camY);
    r.clear(bg.wall);
    r.image('bg-' + this.id, -cx, -cy);
    const tx0 = Math.floor(cx / 16), ty0 = Math.floor(cy / 16);
    for (let ty = ty0; ty <= ty0 + 14; ty++) for (let tx = tx0; tx <= tx0 + 24; tx++) {
      const c = this.tile(tx, ty), x = tx * 16 - cx, y = ty * 16 - cy;
      if (c === '#' || (c === 'X' && this.solid(tx, ty))) { r.rect(x, y, 16, 16, bg.tile); r.rect(x, y, 16, 2, '#ffffff', 0.08); r.rect(x, y + 15, 16, 1, '#000000', 0.3); }
      else if (c === '=') { r.rect(x, y, 16, 4, bg.accent); r.rect(x, y + 4, 16, 1, '#000000', 0.4); }
      else if (c === 'H') { r.rect(x + 3, y, 2, 16, PAL.gold); r.rect(x + 11, y, 2, 16, PAL.gold); r.rect(x + 3, y + 3, 10, 2, PAL.gold); r.rect(x + 3, y + 11, 10, 2, PAL.gold); }
      else if (c === '^') { for (let i = 0; i < 4; i++) { r.rect(x + i * 4, y + 8, 4, 8, PAL.cream, 0.9); r.rect(x + i * 4 + 1, y + 3, 2, 5, PAL.cream, 0.9); } }
    }
    for (const d of Object.values(this.doors)) {
      const x = d.tx * 16 - cx, y = d.ty * 16 - cy, locked = d.needs && !g.flags[d.needs];
      r.rect(x + 1, y - 6, 14, 22, locked ? PAL.grey : bg.accent); r.rect(x + 3, y - 3, 10, 19, PAL.ink);
      r.text(locked ? 'LOCKED' : d.map ? 'EXIT ↑' : 'DOOR ↑', x + 8, y - 16, locked ? PAL.grey : PAL.cream, 'center', 7);
    }
    if (this.cell) {
      const x = this.cell.x - cx, y = this.cell.y - cy, held = g.captives();
      r.block('cell', x - 14, y - 30, 28, 30, '#20242e', '');
      for (let i = 0; i < 5; i++) r.rect(x - 13 + i * 6, y - 30, 2, 30, PAL.grey);
      r.text(held.length ? held.map(id => g.data.characters[id].name).join(' ') : 'empty', x, y - 40, held.length ? PAL.blue : PAL.grey, 'center', 7);
    }
    for (const o of this.goals) { r.rect(o.x - cx - 6, o.y - cy - 12, 12, 12, PAL.gold); r.rect(o.x - cx - 2, o.y - cy - 8, 4, 4, PAL.ink); }
    for (const k of this.pickups) if (k.t === undefined || k.t > 90 || this.t % 6 < 3) r.block(k.kind, k.x - cx - 5, k.y - cy - 10, 10, 10, k.def.color, k.def.label);
    for (const e of this.enemies) {
      const col = e.flash > 0 ? PAL.cream : e.tell && this.t % 8 < 4 ? '#ffe36b' : e.def.color;
      r.block(e.type, e.x - cx, e.y - cy, e.w, e.h, col, e.def.name, e.facing < 0);
      if (e.tell) r.text('!', e.x + e.w / 2 - cx, e.y - cy - 12, '#ffe36b', 'center', 10);
    }
    for (const s of this.shots) r.rect(s.x - cx, s.y - cy, s.w, s.h, s.from === 'enemy' ? PAL.magenta : PAL.cream);

    const c = g.data.characters[g.active];
    if (!(p.inv > 0 && p.hurtT <= 0 && this.t % 6 < 3)) {
      r.block(g.active, p.x - cx - 1, p.y - cy, p.w + 2, p.h, p.hurtT > 0 ? PAL.cream : c.color, c.name[0], p.facing < 0, p.swapT > 0 ? 0.5 : 1);
      r.rect(p.x - cx + (p.facing > 0 ? p.w - 2 : -1), p.y - cy + 4, 3, 3, PAL.ink);
    }
    if (p.atk) { const b = attackBox(p, c.weapon, p.atk.dir); r.rect(b.x - cx, b.y - cy, b.w, b.h, PAL.cream, 0.85); }
    if (this.def.water) r.rect(0, 0, r.W, r.H, PAL.blue, 0.22);
    for (const f of this.fx) r.text(f.text, f.x - cx, f.y - cy, f.color, 'center', 8);

    let right = this.def.name.toUpperCase();
    if (this.def.timer) {
      const s = Math.max(0, Math.ceil(this.timeLeft / 60));
      right = `${this.def.goalName} ${this.goalTotal - this.goals.length}/${this.goalTotal}  ${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
    }
    drawHud(r, g, right);
    const boss = this.enemies.find(e => e.def.boss);
    if (boss) { r.rect(92, r.H - 10, 200, 6, '#000000', 0.7); r.rect(93, r.H - 9, 198 * boss.hp / boss.maxHp, 4, PAL.magenta); r.text(boss.def.name, 92, r.H - 19, PAL.cream, 'left', 7); }
    if (this.banner) { r.rect(0, 92, r.W, 20, '#000000', 0.7); r.text(this.banner.text, r.W / 2, 96, PAL.gold, 'center', 12); }
  }
}
