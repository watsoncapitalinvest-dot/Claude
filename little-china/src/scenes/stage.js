// A belt-scroll stage: walk right, the camera locks for each wave, clear it, move on.
// Layout, waves and objects all come from data/stages/<id>.json.
import { sec, clamp, inReach } from '../physics.js';
import { PAL } from '../render.js';
import { drawHud } from './hud.js';
import { makePlayer, updatePlayer, dropCarry } from '../entities/player.js';
import { makeEnemy, updateEnemy, hurtEnemy } from '../entities/enemy.js';
import { updateBoss } from '../entities/boss.js';
import { makeObject, updateObjects } from '../entities/pickup.js';

export class StageScene {
  constructor(g, id, door) {
    this.name = 'stage'; this.g = g; this.id = id; this.door = door;
    this.def = g.data.stages[id]; this.len = this.def.length; this.floor = this.def.floor;
    this.p = makePlayer(this.def.start);
    this.objects = (this.def.objects || []).map(o => makeObject(g, o));
    this.pickups = []; this.enemies = []; this.fx = [];
    this.waveIdx = 0; this.wave = null; this.nextId = 1;
    this.camX = 0; this.t = 0; this.hitstop = 0; this.shake = 0; this.banner = null;
    this.phase = 'play'; this.phaseT = 0;
    this.stats = { takedowns: {}, downed: {}, accidental: 0, whiffs: 0 };
    for (const c of g.roster) { this.stats.takedowns[c] = 0; this.stats.downed[c] = 0; }
  }

  minX() { return this.wave ? this.wave.lockX + 8 : 0; }
  maxX() { return this.wave ? this.wave.lockX + 376 : this.len - 8; }
  tokens() { let n = 0; for (const e of this.enemies) if (e.token && e.state !== 'dead') n++; return n; }
  float(at, text, color = PAL.cream) { this.fx.push({ x: at.x, y: at.y - 42 - (at.z || 0), text, color, t: 50 }); }
  say(text, t = 120) { this.banner = { text, t }; }
  credit(by, accidental) { if (accidental) this.stats.accidental++; else if (by) this.stats.takedowns[by]++; }

  // The active character's attack box against every enemy. Returns how many it hit.
  strike(reach, dmg, o = {}) {
    let n = 0;
    for (const e of this.enemies) {
      if (o.set && o.set.has(e)) continue;
      if (!inReach(this.p, e, reach)) continue;
      if (hurtEnemy(this, e, dmg, { dir: this.p.facing, by: this.g.active, knock: o.knock })) { n++; if (o.set) o.set.add(e); }
    }
    return n;
  }

  // The single way the player takes damage. Returns true if the hit counted.
  hitPlayer(dmg, dir, knock) {
    const p = this.p, m = this.g.party[this.g.active];
    if (this.phase !== 'play' || p.inv > 0 || p.state === 'down' || p.state === 'swap') return false;
    dropCarry(this);
    m.hp -= dmg;
    this.hitstop = Math.max(this.hitstop, 4); this.shake = Math.max(this.shake, 5);
    p.mega = false; p.combo = 0; p.airAtk = 0;
    if (m.hp <= 0) { m.hp = 0; this.capture(); return true; }
    if (knock) { p.state = 'down'; p.t = sec(0.7); p.vx = dir * 2; p.vz = 2.4; }
    else { p.state = 'hurt'; p.t = sec(0.3); p.vx = dir; p.inv = sec(0.6); }
    return true;
  }

  capture() {
    // Milestone 3 placeholder: Section 6 lands in milestone 4.
    this.stats.downed[this.g.active]++;
    this.phase = 'lost'; this.phaseT = sec(2); this.say('DOWN!', 200);
  }

  leave() { this.g.toMap(this.door, 'Left ' + this.def.name); }

  startWave(w) {
    const lockX = clamp(w.triggerX - 150, 0, this.len - 384);
    this.wave = { def: w, lockX, t: 0, pending: w.enemies.map(e => ({ ...e, at: sec(e.delay || 0) - 1 })) };
    if (w.boss) this.say('THE LIEUTENANT', 150);
  }

  updateWave() {
    const W = this.def.waves, p = this.p;
    if (!this.wave && this.waveIdx < W.length && p.x >= W[this.waveIdx].triggerX) this.startWave(W[this.waveIdx]);
    const w = this.wave;
    if (!w) return;
    w.t++;
    const quiet = this.enemies.every(e => e.state === 'dead');
    // Spawn on the timer, or at once if the floor has gone quiet: no standing around waiting.
    const due = w.pending.filter((e, i) => e.at <= w.t || (quiet && i === 0));
    for (const s of due) {
      w.pending.splice(w.pending.indexOf(s), 1);
      const e = makeEnemy(this, s.type, s.side === 'L' ? w.lockX - 14 : w.lockX + 398, clamp(s.y, this.floor.top, this.floor.bottom));
      this.enemies.push(e);
    }
    if (!w.pending.length && this.enemies.every(e => e.state === 'dead')) {
      this.wave = null; this.waveIdx++;
      if (this.waveIdx < W.length || this.def.exitX != null) this.say('GO →', 150);
    }
  }

  update(inp) {
    this.t++;
    if (this.banner && --this.banner.t <= 0) this.banner = null;
    for (const f of this.fx) { f.t--; f.y -= 0.3; }
    this.fx = this.fx.filter(f => f.t > 0);
    if (this.shake > 0) this.shake--;
    if (this.phase === 'cleared') { if (--this.phaseT <= 0) this.g.toScore(this); return; }
    if (this.phase === 'lost') {
      if (--this.phaseT <= 0) { this.g.restoreParty(); this.g.toMap(this.door, 'Everyone captured. Back at the truck, patched up.'); }
      return;
    }
    if (this.hitstop > 0) { this.hitstop--; return; }

    const p = this.p;
    updatePlayer(this, inp);
    if (this.g.scene !== this) return;
    p.x = clamp(p.x, this.minX(), this.maxX());
    p.y = clamp(p.y, this.floor.top, this.floor.bottom);

    this.updateWave();
    for (const e of this.enemies) (e.def.boss ? updateBoss : updateEnemy)(this, e);
    this.enemies = this.enemies.filter(e => !e.gone);
    updateObjects(this);
    this.afterBodies();

    const target = this.wave ? this.wave.lockX : clamp(p.x - 160, 0, this.len - 384);
    this.camX += (target - this.camX) * 0.12;

    if (this.phase === 'play' && !this.wave && this.waveIdx >= this.def.waves.length && (this.def.exitX == null || p.x >= this.def.exitX)) {
      this.phase = 'cleared'; this.phaseT = sec(1.5);
      this.g.markCleared(this.id);
      this.say('STAGE CLEAR', 200);
    }
  }

  afterBodies() {}

  // ---------- drawing: placeholder blocks, or art/ sprites where they exist ----------
  render(r) {
    const bg = this.def.bg, f = this.floor, g = this.g, p = this.p;
    const sh = this.shake > 0 ? (this.t % 2 ? 1 : -1) * Math.min(2, this.shake / 3) : 0;
    const cam = Math.round(this.camX + sh);
    r.clear(bg.wall);
    if (!r.image('bg-' + this.id, -cam, 0)) {
      for (let i = 0; i < this.len / 90 + 3; i++) r.rect(i * 90 - cam * 0.4, 44 + (i % 3) * 10, 58, f.top - 44 - (i % 3) * 10, bg.far);
      for (let i = 0; i < this.len / 140 + 3; i++) {
        r.rect(i * 140 - cam * 0.7, 70, 84, f.top - 84, bg.near);
        r.rect(i * 140 - cam * 0.7 + 8, 78, 68, 2, bg.accent, 0.7);
      }
      for (let x = 120; x < this.len; x += 400) { r.rect(x - cam, 28, 74, 14, PAL.ink); r.text(bg.sign, x - cam + 37, 31, bg.accent, 'center', 8); }
      r.rect(0, f.top - 14, r.W, 14, PAL.ink, 0.5);
      r.rect(0, f.top - 2, r.W, r.H - f.top + 2, bg.floor);
      for (let x = -(cam % 48); x < r.W; x += 48) r.rect(x, f.top - 2, 1, r.H - f.top + 2, '#000000', 0.25);
    }
    r.text('← EXIT', 6 - cam, f.top - 26, PAL.cream, 'left', 8);
    for (const h of this.def.hints || []) r.text(h.text, h.x - cam, 50 + (this.def.hints.indexOf(h) % 2) * 10, PAL.cream, 'left', 7);
    this.renderFixtures(r, cam);

    const items = [];
    for (const o of this.objects) if (o.state !== 'carried') items.push({ y: o.y, draw: () => this.drawObject(r, o, cam) });
    for (const k of this.pickups) items.push({ y: k.y, draw: () => { r.rect(k.x - cam - 5, k.y - 1, 10, 2, '#000000', 0.4); r.block(k.kind, k.x - cam - 4, k.y - 10 - Math.abs(Math.sin(this.t / 12)) * 3, 8, 8, k.def.color, k.def.label); } });
    for (const e of this.enemies) if (e.state !== 'held') items.push({ y: e.y, draw: () => this.drawEnemy(r, e, cam) });
    items.push({ y: p.y + 0.1, draw: () => this.drawPlayer(r, cam) });
    items.sort((a, b) => a.y - b.y);
    for (const it of items) it.draw();

    for (const fx of this.fx) r.text(fx.text, fx.x - cam, fx.y, fx.color, 'center', 8);
    if (p.say) {
      const w = p.say.text.length * 4.3 + 8, x = clamp(p.x - cam - w / 2, 2, r.W - w - 2), y = p.y - p.z - 62;
      r.rect(x, y, w, 12, PAL.cream); r.rect(clamp(p.x - cam - 2, 4, r.W - 8), y + 12, 4, 3, PAL.cream);
      r.text(p.say.text, x + w / 2, y + 3, PAL.ink, 'center', 7);
    }
    drawHud(r, g, this.def.name.toUpperCase());
    const boss = this.enemies.find(e => e.def.boss && e.state !== 'dead');
    if (boss) {
      r.rect(92, r.H - 10, 200, 6, '#000000', 0.7); r.rect(93, r.H - 9, 198 * boss.hp / boss.maxHp, 4, PAL.magenta);
      r.text(boss.def.name.toUpperCase(), 92, r.H - 19, PAL.cream, 'left', 7);
    }
    if (this.banner) {
      r.rect(0, 92, r.W, 20, '#000000', 0.65);
      r.text(this.banner.text, r.W / 2, 96, this.banner.t % 30 < 22 ? PAL.gold : PAL.cream, 'center', 12);
    }
    if (this.phase === 'lost') r.rect(0, 0, r.W, r.H, '#000000', 1 - this.phaseT / sec(2));
  }

  renderFixtures() {}

  drawObject(r, o, cam) {
    const d = o.def;
    if (o.z > 0) r.rect(o.x - cam - d.w / 2, o.y - 1, d.w, 2, '#000000', 0.4);
    r.block(o.kind, o.x - cam - d.w / 2, o.y - d.h - o.z, d.w, d.h, d.color, d.label);
  }

  drawEnemy(r, e, cam) {
    const d = e.def, x = e.x - cam, lying = (e.state === 'down' && e.z <= 0) || e.state === 'getup';
    const w = lying ? d.h : d.w, h = lying ? d.w * 0.7 : d.h, top = e.y - h - e.z;
    const tell = e.state === 'windup' || e.state === 'chargeWind';
    if (e.state === 'chargeWind' || e.state === 'charge') {
      const len = e.facing > 0 ? r.W - x : x;
      r.rect(e.facing > 0 ? x : 0, e.y - 9, len, 12, PAL.red, e.state === 'charge' ? 0.18 : (this.t % 10 < 5 ? 0.35 : 0.15));
    }
    r.rect(x - w / 2, e.y - 2, w, 3, '#000000', 0.4);
    let col = d.color, a = 1;
    if (e.flash > 0) col = PAL.cream;
    else if (tell) col = this.t % 8 < 4 ? '#ffe36b' : d.color;
    else if (e.state === 'winded') col = PAL.blue;
    if (e.state === 'dead') a = Math.max(0.15, e.t / sec(0.7));
    r.block(e.type, x - w / 2, top, w, h, col, d.boss ? 'BOSS' : 'THUG', e.facing < 0, a);
    if (tell) {
      // The tell: arm cocked back and a marker overhead for the whole wind-up.
      r.rect(x - e.facing * (d.w / 2 + 6), top + 6, 6, 6, '#ffe36b');
      r.text('!', x, top - 12, '#ffe36b', 'center', 12);
    }
    if (e.state === 'strike') r.rect(x + (e.facing > 0 ? d.w / 2 : -d.w / 2 - d.reach + 4), top + 9, d.reach - 4, 5, PAL.red);
    if (e.state === 'hurt' && d.grabbable !== false) r.text('stunned', x, top - 9, PAL.cream, 'center', 6);
    if (e.state === 'winded') r.text('WINDED', x, top - 10, PAL.cream, 'center', 7);
  }

  drawPlayer(r, cam) {
    const g = this.g, p = this.p, c = g.data.characters[g.active], x = p.x - cam;
    const lying = p.state === 'down' && p.z <= 0;
    const w = lying ? c.h : c.w, h = lying ? c.w * 0.7 : c.h, top = p.y - h - p.z;
    r.rect(x - 8, p.y - 2, 16, 3, '#000000', 0.4);
    if (p.inv > 0 && p.state === 'idle' && this.t % 6 < 3) return;
    const col = p.state === 'hurt' || p.state === 'down' ? PAL.cream : c.color;
    r.block(g.active, x - w / 2, top, w, h, col, c.name.toUpperCase(), p.facing < 0, p.state === 'swap' ? 0.5 : 1);
    const fist = (len, thick, colr) => r.rect(x + (p.facing > 0 ? c.w / 2 : -c.w / 2 - len), top + 9, len, thick, colr);
    if (p.state === 'light') fist(c.light.reach - 6, 4, PAL.cream);
    if (p.state === 'heavy') {
      const w0 = sec(c.heavy.windup);
      if (p.t < w0) r.rect(x - p.facing * (c.w / 2 + 7) - 3, top + 7, 7, 7, p.mega ? PAL.gold : PAL.cream);
      else if (p.mega) { const R = c.bluster.radius; r.rect(x - R, p.y - R * 0.6, R * 2, R * 1.2, PAL.gold, 0.35); }
      else fist(c.heavy.reach - 4, 7, PAL.gold);
    }
    if (p.state === 'airdash' || p.airAtk > 0) r.rect(x + (p.facing > 0 ? c.w / 2 : -c.w / 2 - 12), top + h - 10, 12, 5, PAL.cream);
    if (p.state === 'whiff') r.text('?!', x, top - 11, PAL.blue, 'center', 10);
    if (p.state === 'reach') fist(10, 3, PAL.grey);
    const carry = p.carry;
    if (carry && carry.obj) this.drawObject(r, carry.obj, cam);
    if (carry && carry.enemy) this.drawEnemy(r, carry.enemy, cam);
  }
}
