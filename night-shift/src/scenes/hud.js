import { PAL } from '../render.js';

// Top strip: who is up, their health and sub-weapon count, the rest of the party, score, clock.
export function drawHud(r, g, right = '') {
  const c = g.data.characters[g.active], m = g.party[g.active];
  r.rect(0, 0, r.W, 15, '#000000', 0.8);
  r.text(c.name.toUpperCase(), 4, 4, c.color, 'left', 8);
  for (let k = 0; k < m.max / 2; k++) {
    const v = m.hp - k * 2;
    r.rect(40 + k * 7, 4, 6, 7, PAL.dim);
    if (v > 0) r.rect(40 + k * 7, 4, v >= 2 ? 6 : 3, 7, PAL.red);
  }
  r.text('x' + m.ammo, 102, 4, m.ammo ? PAL.cream : PAL.grey, 'left', 8);
  g.roster.forEach((id, i) => {
    const o = g.party[id], x = 136 + i * 12;
    r.rect(x, 3, 9, 9, o.captured ? PAL.blue : g.data.characters[id].color, id === g.active ? 1 : 0.45);
    if (o.captured) r.text('x', x + 4, 3, PAL.ink, 'center', 8);
    if (id === g.active) r.rect(x, 13, 9, 1, PAL.cream);
  });
  r.text(String(g.score).padStart(6, '0'), 196, 4, PAL.cream, 'left', 8);
  if (right) r.text(right, r.W - 4, 4, PAL.cream, 'right', 8);
}
