// After a stage: who did what, and a one-line verdict worked out from the same numbers.
import { PAL } from '../render.js';

export function verdict(s, names) {
  const [a, b] = names, ta = s.takedowns[a], tb = s.takedowns[b];
  const downs = s.downed[a] + s.downed[b];
  if (s.accidental > 0 && s.accidental >= ta) return 'Jack won his share by accident. He will tell it differently.';
  if (s.whiffs >= 3 && tb > ta) return 'Wang did the fighting. Jack did the swinging.';
  if (downs >= 2) return 'They got out. Nobody should ask how.';
  if (tb > ta) return 'Wang did the work. Jack drove.';
  if (ta > tb && downs === 0) return 'Jack carried it. Nobody is more surprised than Wang.';
  return 'Everybody walked out. Call it a win.';
}

export class ScoreScene {
  constructor(g, stage) {
    this.name = 'score'; this.g = g; this.door = stage.door; this.title = stage.def.name; this.stats = stage.stats; this.t = 0;
    this.line = verdict(this.stats, g.roster);
  }
  update(inp) {
    this.t++;
    const p = inp.pressed;
    if (this.t > 40 && (p.start || p.light || p.jump || p.heavy)) this.g.toMap(this.door, this.title + ' cleared');
  }
  render(r) {
    const g = this.g, s = this.stats;
    r.clear(PAL.ink);
    r.rect(40, 18, r.W - 80, 2, PAL.magenta);
    r.text(this.title.toUpperCase() + ' — CLEARED', r.W / 2, 26, PAL.gold, 'center', 12);
    let y = 54;
    const row = (label, val, col = PAL.cream) => { r.text(label, 96, y, PAL.grey, 'left', 8); r.text(String(val), 288, y, col, 'right', 8); y += 14; };
    for (const id of g.roster) row(g.data.characters[id].name + ' takedowns', s.takedowns[id], g.data.characters[id].color);
    row('Accidental takedowns', s.accidental, PAL.gold);
    row('Whiffs', s.whiffs, PAL.blue);
    for (const id of g.roster) row(g.data.characters[id].name + ' downed', s.downed[id], s.downed[id] ? PAL.blue : PAL.cream);
    r.rect(40, y + 4, r.W - 80, 2, PAL.teal);
    r.text(this.line, r.W / 2, y + 14, PAL.cream, 'center', 8);
    if (this.t > 40 && this.t % 60 < 40) r.text('Z / ENTER: back to the map', r.W / 2, r.H - 18, PAL.grey, 'center', 8);
  }
}
