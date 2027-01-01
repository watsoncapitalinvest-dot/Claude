// Milestone 2: a side-scrolling stage you can walk through, swap in, and leave by either end.
import { clamp } from '../physics.js';
import { PAL } from '../render.js';
import { drawHud } from './hud.js';
import { makePlayer, updatePlayer } from '../entities/player.js';

export class StageScene {
  constructor(g, id, door) {
    this.name = 'stage'; this.g = g; this.id = id; this.door = door;
    this.def = g.data.stages[id]; this.len = this.def.length; this.floor = this.def.floor;
    this.p = makePlayer(this.def.start);
    this.camX = 0; this.t = 0;
  }
  leave() { this.g.toMap(this.door, 'Left ' + this.def.name); }
  update(inp) {
    this.t++;
    updatePlayer(this, inp);
    if (this.g.scene !== this) return;
    const p = this.p;
    p.x = clamp(p.x, 0, this.len - 8); p.y = clamp(p.y, this.floor.top, this.floor.bottom);
    this.camX = clamp(p.x - 160, 0, this.len - 384);
    if (p.x >= this.len - 10) { this.g.markCleared(this.id); this.g.toScore(this); }
  }
  render(r) {
    const bg = this.def.bg, cam = Math.round(this.camX), f = this.floor, g = this.g, p = this.p;
    r.clear(bg.wall);
    for (let i = 0; i < this.len / 90 + 2; i++) r.rect(i * 90 - cam * 0.5, 40 + (i % 3) * 12, 60, f.top - 40 - (i % 3) * 12, bg.far);
    r.rect(0, f.top - 14, r.W, 14, bg.near);
    r.rect(0, f.top - 2, r.W, f.bottom - f.top + 14, bg.floor);
    for (let x = -(cam % 48); x < r.W; x += 48) r.rect(x, f.top - 2, 1, 86, '#000000', 0.25);
    r.text('← EXIT', 6 - cam, f.top - 26, PAL.cream, 'left', 8);
    const c = g.data.characters[g.active];
    r.rect(p.x - cam - 7, p.y - 2, 14, 3, '#000000', 0.4);
    r.block(g.active, p.x - cam - c.w / 2, p.y - c.h - p.z, c.w, c.h, c.color, c.name.toUpperCase(), p.facing < 0, p.state === 'swap' ? 0.5 : 1);
    drawHud(r, g, this.def.name.toUpperCase());
  }
}
