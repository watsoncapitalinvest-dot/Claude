import { PAL } from '../render.js';
import { drawHud } from './hud.js';

const go = p => p.start || p.attack || p.jump;

export class TitleScene {
  constructor(g) { this.name = 'title'; this.g = g; this.t = 0; }
  update(inp) {
    this.t++;
    if (inp.pressed.sub && this.g.hasSave) this.g.wipe();
    if (go(inp.pressed)) this.g.toMap();
  }
  render(r) {
    r.clear(PAL.ink);
    for (let i = 0; i < 12; i++) r.rect(i * 34 - 8, 150 - ((i * 37) % 60), 26, 80, i % 2 ? '#1a2036' : '#161b2e');
    r.rect(0, 186, r.W, 30, '#0a0c14');
    r.rect(60, 52, 264, 2, PAL.magenta); r.rect(60, 96, 264, 2, PAL.teal);
    r.text('NIGHT SHIFT', r.W / 2, 62, PAL.gold, 'center', 24);
    r.text('placeholder build — every name, level and sprite is swappable', r.W / 2, 104, PAL.cream, 'center', 7);
    if (this.t % 60 < 40) r.text(this.g.hasSave ? 'ENTER: CONTINUE' : 'ENTER: START', r.W / 2, 132, PAL.cream, 'center', 8);
    if (this.g.hasSave) r.text('X: wipe save and start over', r.W / 2, 146, PAL.grey, 'center', 7);
    r.text('move arrows/WASD · jump SPACE · attack Z · sub-weapon X · swap SHIFT · status ENTER', r.W / 2, 196, PAL.grey, 'center', 7);
  }
}

// Pause and party screen: pick who is up. Captured characters cannot be picked.
export class StatusScene {
  constructor(g, parent) { this.name = 'status'; this.g = g; this.parent = parent; this.sel = g.roster.indexOf(g.active); this.px = 0; }
  update(inp) {
    const n = this.g.roster.length, mx = inp.mx;
    if (mx && mx !== this.px) this.sel = (this.sel + mx + n) % n;
    this.px = mx;
    if (inp.pressed.attack || inp.pressed.jump) { const id = this.g.roster[this.sel]; if (!this.g.party[id].captured) { this.g.active = id; this.g.scene = this.parent; } }
    else if (inp.pressed.start) this.g.scene = this.parent;
  }
  render(r) {
    const g = this.g;
    this.parent.render(r);
    r.rect(0, 0, r.W, r.H, '#000000', 0.8);
    r.text('PARTY', r.W / 2, 22, PAL.gold, 'center', 12);
    g.roster.forEach((id, i) => {
      const c = g.data.characters[id], m = g.party[id], x = 24 + i * 86, on = i === this.sel;
      r.rect(x, 50, 78, 104, on ? PAL.dim : '#141828');
      if (on) { r.rect(x, 50, 78, 2, PAL.gold); r.rect(x, 152, 78, 2, PAL.gold); }
      r.block(id, x + 29, 60, 20, 34, m.captured ? PAL.grey : c.color, '');
      r.text(c.name.toUpperCase(), x + 39, 100, PAL.cream, 'center', 8);
      r.text(c.weapon.name, x + 39, 112, PAL.grey, 'center', 7);
      if (m.captured) r.text('CAPTURED', x + 39, 126, PAL.blue, 'center', 8);
      else { r.rect(x + 7, 126, 64, 5, PAL.ink); r.rect(x + 7, 126, 64 * m.hp / m.max, 5, PAL.red); r.text('sub x' + m.ammo, x + 39, 136, PAL.cream, 'center', 7); }
      if (id === g.active) r.text('ACTIVE', x + 39, 54, PAL.gold, 'center', 6);
    });
    r.text('left/right: choose · Z: take over · ENTER: back', r.W / 2, 170, PAL.grey, 'center', 7);
    r.text(g.captives().length ? 'Captured characters are held in the ' + g.data.areas[g.data.world.captiveArea].name + '.' : '', r.W / 2, 184, PAL.blue, 'center', 7);
  }
}

export class GameOverScene {
  constructor(g) { this.name = 'gameover'; this.g = g; this.t = 0; }
  update(inp) {
    this.t++;
    if (this.t > 60 && go(inp.pressed)) { this.g.restoreParty(); this.g.mapState = null; this.g.toMap(null, 'Everyone is back on their feet.'); }
  }
  render(r) {
    r.clear(PAL.ink);
    r.text('ALL CAPTURED', r.W / 2, 80, PAL.blue, 'center', 20);
    r.text('score ' + this.g.score, r.W / 2, 112, PAL.cream, 'center', 8);
    if (this.t > 60 && this.t % 60 < 40) r.text('ENTER: continue from the start of the map', r.W / 2, 136, PAL.cream, 'center', 8);
  }
}

export class WinScene {
  constructor(g) { this.name = 'win'; this.g = g; this.t = 0; }
  update(inp) { this.t++; if (this.t > 60 && go(inp.pressed)) this.g.toMap(null, 'Nothing left to do tonight.'); }
  render(r) {
    r.clear(PAL.ink);
    r.rect(60, 60, 264, 2, PAL.gold);
    r.text('SHIFT OVER', r.W / 2, 72, PAL.gold, 'center', 20);
    r.text('That is everything in this build.', r.W / 2, 104, PAL.cream, 'center', 8);
    r.text('score ' + this.g.score, r.W / 2, 120, PAL.cream, 'center', 8);
    if (this.t > 60 && this.t % 60 < 40) r.text('ENTER: back to the map', r.W / 2, 144, PAL.grey, 'center', 8);
    drawHud(r, this.g);
  }
}
