// Drawing at the internal 384 x 216. Scenes only ever talk to this small API,
// so the headless tests can swap in checkRenderer() and still run every render.
export const W = 384, H = 216;
export const PAL = {
  ink: '#0d0f1a', night: '#141828', cream: '#fffdfb', teal: '#19c8c0', magenta: '#e0389a',
  red: '#c20f16', gold: '#d8b45a', blue: '#0e8ab5', grey: '#5a6072', dim: '#2a2f42',
};

// Try art/<path> for each key. Anything that fails to load stays a coloured block.
export function loadSprites(entries, base = 'art/') {
  const sprites = {};
  for (const [key, path] of entries) {
    const im = new Image();
    im.onload = () => { sprites[key] = im; };
    im.onerror = () => {};
    im.src = base + path;
  }
  return sprites;
}

export function makeRenderer(ctx, sprites = {}) {
  const R = Math.round;
  const r = {
    W, H,
    clear(c) { ctx.globalAlpha = 1; ctx.fillStyle = c; ctx.fillRect(0, 0, W, H); },
    rect(x, y, w, h, c, a = 1) {
      ctx.globalAlpha = a; ctx.fillStyle = c; ctx.fillRect(R(x), R(y), R(w), R(h)); ctx.globalAlpha = 1;
    },
    text(s, x, y, c = PAL.cream, align = 'left', size = 8) {
      ctx.font = `${size}px monospace`; ctx.textAlign = align; ctx.textBaseline = 'top';
      ctx.fillStyle = c; ctx.fillText(String(s), R(x), R(y));
    },
    // A sprite if art exists for the key, otherwise a labelled block.
    block(key, x, y, w, h, c, label, flip = false, a = 1) {
      const im = sprites[key];
      if (im) {
        ctx.globalAlpha = a;
        if (flip) { ctx.save(); ctx.translate(R(x + w), R(y)); ctx.scale(-1, 1); ctx.drawImage(im, 0, 0, R(w), R(h)); ctx.restore(); }
        else ctx.drawImage(im, R(x), R(y), R(w), R(h));
        ctx.globalAlpha = 1;
        return;
      }
      r.rect(x, y, w, h, c, a);
      if (label) r.text(label, x + w / 2, y + 2, PAL.ink, 'center', 6);
    },
    image(key, x, y) {
      const im = sprites[key];
      if (!im) return false;
      ctx.drawImage(im, R(x), R(y));
      return true;
    },
  };
  return r;
}

// Headless stand-in: draws nothing, but throws on a NaN coordinate or a missing colour.
export function checkRenderer() {
  const num = (...v) => { for (const n of v) if (!Number.isFinite(n)) throw new Error('render: non-finite coordinate ' + v.join(',')); };
  const col = c => { if (typeof c !== 'string' || !c) throw new Error('render: bad colour ' + c); };
  return {
    W, H, calls: 0,
    clear(c) { col(c); this.calls++; },
    rect(x, y, w, h, c, a = 1) { num(x, y, w, h, a); col(c); this.calls++; },
    text(s, x, y, c = '#fff') { num(x, y); col(c); if (s === undefined || s === null) throw new Error('render: empty text'); this.calls++; },
    block(key, x, y, w, h, c, label, flip, a = 1) { num(x, y, w, h, a); col(c); this.calls++; },
    image() { return false; },
  };
}
