// Overhead Chinatown. The truck owns the streets; alleys, doors and manholes are on foot.
import { moveBox, clamp } from '../physics.js';
import { PAL } from '../render.js';
import { drawHud } from './hud.js';

const Y0 = 8; // map is 13 rows of 16 px; the spare 8 px sits under the HUD

export class MapScene {
  constructor(g, arriveDoor, msg) {
    this.name = 'map'; this.g = g;
    const m = g.data.map;
    this.ts = m.tile; this.rows = m.tiles; this.w = this.rows[0].length; this.h = this.rows.length;
    this.doors = {}; this.manholes = [];
    for (let ty = 0; ty < this.h; ty++) for (let tx = 0; tx < this.w; tx++) {
      const c = this.rows[ty][tx];
      if (m.doors[c]) this.doors[c] = { key: c, tx, ty, ...m.doors[c] };
      if (c === 'm') this.manholes.push({ tx, ty });
    }
    if (!g.mapState) {
      const s = this.centre(m.start.tx, m.start.ty);
      g.mapState = { mode: 'truck', truck: { x: s.x, y: s.y, dir: 1 }, foot: { x: s.x, y: s.y } };
    }
    this.s = g.mapState;
    if (arriveDoor && this.doors[arriveDoor]) {
      const e = this.exitTile(this.doors[arriveDoor]);
      this.s.mode = 'foot'; this.s.foot = this.centre(e.tx, e.ty);
    }
    this.msg = msg ? { text: msg, t: 240 } : null;
    this.fade = 0; this.t = 0;
    this.camX = this.camTarget();
  }

  centre(tx, ty) { return { x: tx * this.ts + this.ts / 2, y: ty * this.ts + this.ts / 2 }; }
  tile(tx, ty) { return (this.rows[ty] || '')[tx] || '#'; }
  at(x, y) { return this.tile(Math.floor(x / this.ts), Math.floor(y / this.ts)); }
  exitTile(d) {
    for (const [dx, dy] of [[0, 1], [0, -1], [1, 0], [-1, 0]]) if ('.,'.includes(this.tile(d.tx + dx, d.ty + dy))) return { tx: d.tx + dx, ty: d.ty + dy };
    return { tx: d.tx, ty: d.ty + 1 };
  }
  linked(tx, ty) {
    const i = this.manholes.findIndex(m => m.tx === tx && m.ty === ty);
    return i < 0 ? null : this.manholes[i ^ 1] || null;
  }
  footSolid = (x, y) => { const c = this.at(x, y); if (c === '#') return true; const d = this.doors[c]; return d ? !this.g.isUnlocked(d.stage) : false; };
  truckSolid = (x, y) => this.at(x, y) !== '.';
  nearTruck() { const s = this.s; return Math.hypot(s.foot.x - s.truck.x, s.foot.y - s.truck.y) < 14; }
  camTarget() { const f = this.s.mode === 'truck' ? this.s.truck : this.s.foot; return clamp(f.x - 192, 0, this.w * this.ts - 384); }

  update(inp) {
    this.t++;
    if (this.msg && --this.msg.t <= 0) this.msg = null;
    if (this.fade > 0) { this.fade--; this.camX = this.camTarget(); return; }
    const s = this.s, use = inp.pressed.light || inp.pressed.grab;
    if (s.mode === 'truck') {
      const sp = 1.8;
      if (inp.mx || inp.my) {
        moveBox(s.truck, inp.mx * sp, inp.my * sp, 6, this.truckSolid);
        s.truck.dir = Math.abs(inp.mx) >= Math.abs(inp.my) ? (inp.mx > 0 ? 1 : 3) : (inp.my > 0 ? 2 : 0);
      }
      if (use) { s.mode = 'foot'; s.foot = { x: s.truck.x, y: s.truck.y }; }
    } else {
      moveBox(s.foot, inp.mx, inp.my, 4, this.footSolid);
      const tx = Math.floor(s.foot.x / this.ts), ty = Math.floor(s.foot.y / this.ts), c = this.tile(tx, ty);
      const d = this.doors[c];
      if (d && this.g.isUnlocked(d.stage)) { this.g.enterStage(d.stage, d.key); return; }
      if (use) {
        const to = c === 'm' && this.linked(tx, ty);
        if (this.nearTruck()) s.mode = 'truck';
        else if (to) { s.foot = this.centre(to.tx, to.ty); this.fade = 18; }
      }
    }
    this.camX += (this.camTarget() - this.camX) * 0.2;
  }

  hint() {
    const s = this.s;
    if (s.mode === 'truck') return 'Z: get out';
    if (this.nearTruck()) return 'Z: drive';
    if (this.at(s.foot.x, s.foot.y) === 'm') return 'Z: down the manhole';
    for (const k in this.doors) {
      const d = this.doors[k], c = this.centre(d.tx, d.ty);
      if (!this.g.isUnlocked(d.stage) && Math.hypot(c.x - s.foot.x, c.y - s.foot.y) < 22) return 'LOCKED — clear the stage before it';
    }
    return '';
  }

  render(r) {
    const ts = this.ts, cam = Math.round(this.camX), s = this.s;
    r.clear(PAL.ink);
    const t0 = Math.floor(cam / ts);
    for (let ty = 0; ty < this.h; ty++) for (let tx = t0; tx <= t0 + 24 && tx < this.w; tx++) {
      const c = this.tile(tx, ty), x = tx * ts - cam, y = ty * ts + Y0, k = (tx * 7 + ty * 13) % 5;
      if (c === '#') {
        r.rect(x, y, ts, ts, k < 2 ? '#1c2138' : '#171b2f');
        if (k === 0) r.rect(x + 3, y + 3, 4, 3, PAL.teal, 0.5);
        if (k === 3) r.rect(x + 8, y + 9, 5, 2, PAL.magenta, 0.5);
      } else if (c === '.') {
        r.rect(x, y, ts, ts, '#2b2e3a');
        if ((tx + ty) % 2 === 0) r.rect(x + 7, y + 7, 2, 2, '#4a4e5e');
      } else {
        r.rect(x, y, ts, ts, '#3a2c2a');
        const d = this.doors[c];
        if (d) {
          const open = this.g.isUnlocked(d.stage), done = this.g.cleared[d.stage];
          r.rect(x + 2, y + 1, 12, 15, open ? (done ? PAL.gold : PAL.red) : PAL.grey);
          r.rect(x + 4, y + 4, 8, 12, PAL.ink);
          r.text(d.label + (done ? ' ✓' : open ? '' : ' (locked)'), x + 8, y - 8, open ? PAL.cream : PAL.grey, 'center', 7);
        } else if (c === 'm') {
          r.rect(x + 3, y + 3, 10, 10, '#11131c'); r.rect(x + 5, y + 5, 6, 6, PAL.teal, 0.6);
        }
      }
    }
    const tr = s.truck, horiz = tr.dir === 1 || tr.dir === 3, tw = horiz ? 18 : 12, th = horiz ? 12 : 18;
    r.block('truck', tr.x - cam - tw / 2, tr.y + Y0 - th / 2, tw, th, PAL.gold, '', tr.dir === 3);
    const nose = [[0, -1], [1, 0], [0, 1], [-1, 0]][tr.dir];
    r.rect(tr.x - cam + nose[0] * 6 - 3, tr.y + Y0 + nose[1] * 6 - 3, 6, 6, PAL.cream);
    if (s.mode === 'foot') {
      const c = this.g.data.characters[this.g.active];
      r.block(this.g.active + '-map', s.foot.x - cam - 4, s.foot.y + Y0 - 6, 8, 10, c.color, c.name[0]);
    }
    drawHud(r, this.g, 'CHINATOWN');
    const hint = this.hint();
    if (hint) { r.rect(0, r.H - 12, r.W, 12, '#000000', 0.6); r.text(hint, r.W / 2, r.H - 10, PAL.cream, 'center', 7); }
    if (this.msg) { r.rect(40, 24, r.W - 80, 14, '#000000', 0.75); r.text(this.msg.text, r.W / 2, 27, PAL.gold, 'center', 8); }
    if (this.fade > 0) r.rect(0, 0, r.W, r.H, '#000000', Math.min(1, this.fade / 12));
  }
}
