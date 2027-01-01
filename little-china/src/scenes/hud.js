import { PAL } from '../render.js';

// Party panels along the top: one health bar each, the active one keyed in gold.
export function drawHud(r, g, right = '') {
  g.roster.forEach((id, i) => {
    const c = g.data.characters[id], m = g.party[id], x = 3 + i * 94, on = id === g.active;
    r.rect(x, 2, 91, 13, '#000000', 0.7);
    if (on) { r.rect(x, 2, 91, 1, PAL.gold); r.rect(x, 14, 91, 1, PAL.gold); r.rect(x, 2, 1, 13, PAL.gold); r.rect(x + 90, 2, 1, 13, PAL.gold); }
    r.text(c.name.toUpperCase(), x + 3, 5, on ? PAL.cream : PAL.grey, 'left', 7);
    if (m.captured) { r.text('CAPTURED', x + 34, 5, PAL.blue, 'left', 7); return; }
    for (let k = 0; k < m.max; k++) r.rect(x + 34 + k * 6, 5, 5, 5, k < m.hp ? PAL.red : PAL.dim);
    if (c.bluster) {
      r.rect(x + 34, 11, 47, 2, PAL.dim);
      r.rect(x + 34, 11, 47 * m.bluster, 2, m.bluster >= 1 ? PAL.gold : PAL.magenta);
    }
  });
  if (right) r.text(right, r.W - 4, 5, PAL.cream, 'right', 7);
}
