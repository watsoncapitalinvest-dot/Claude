import { PAL } from '../render.js';

export class TitleScene {
  constructor(g) { this.name = 'title'; this.g = g; this.t = 0; }
  update(inp) {
    this.t++;
    if (inp.pressed.talk && this.g.hasSave) this.g.wipe();
    if (inp.pressed.start || inp.pressed.light || inp.pressed.jump) this.g.toMap();
  }
  render(r) {
    r.clear(PAL.ink);
    for (let i = 0; i < 12; i++) r.rect(i * 34 - 8, 150 - ((i * 37) % 60), 26, 80, i % 2 ? '#1a2036' : '#161b2e');
    r.rect(0, 186, r.W, 30, '#0a0c14');
    r.rect(60, 52, 264, 2, PAL.magenta); r.rect(60, 96, 264, 2, PAL.teal);
    r.text('LITTLE CHINA', r.W / 2, 62, PAL.gold, 'center', 24);
    r.text('one night, one truck — vertical slice', r.W / 2, 104, PAL.cream, 'center', 8);
    if (this.t % 60 < 40) r.text(this.g.hasSave ? 'ENTER / Z: CONTINUE' : 'ENTER / Z: START', r.W / 2, 132, PAL.cream, 'center', 8);
    if (this.g.hasSave) r.text('V: wipe save and start over', r.W / 2, 146, PAL.grey, 'center', 7);
    r.text('move arrows/WASD · jump SPACE · light Z · heavy X · grab C · talk V · swap SHIFT', r.W / 2, 196, PAL.grey, 'center', 7);
  }
}
