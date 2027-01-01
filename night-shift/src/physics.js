// Fixed 60 Hz tick. Shared numbers and collision for both views.
export const TPS = 60;
export const sec = s => Math.max(1, Math.round(s * TPS));
export const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
export const GRAV = 0.3;

// Seeded RNG (mulberry32) so a run can be replayed exactly.
export function rng(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export const overlap = (a, b) => a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;

// Side view. e is a top-left box {x,y,w,h,vx,vy}; a supplies solid(tx,ty), oneway(tx,ty), ts.
// One-way tiles only catch a body that was above them and is not passing through on purpose.
export function moveBody(e, a) {
  const ts = a.ts;
  e.hitWall = 0; e.onGround = false; e.hitCeil = false;
  if (e.vx) {
    e.x += e.vx;
    const tx = Math.floor((e.vx > 0 ? e.x + e.w - 0.01 : e.x) / ts);
    const y0 = Math.floor(e.y / ts), y1 = Math.floor((e.y + e.h - 0.01) / ts);
    for (let ty = y0; ty <= y1; ty++) {
      if (a.solid(tx, ty)) { e.x = e.vx > 0 ? tx * ts - e.w : (tx + 1) * ts; e.hitWall = Math.sign(e.vx); e.vx = 0; break; }
    }
  }
  const bottom0 = e.y + e.h;
  e.y += e.vy;
  const x0 = Math.floor(e.x / ts), x1 = Math.floor((e.x + e.w - 0.01) / ts);
  if (e.vy >= 0) {
    const ty = Math.floor((e.y + e.h - 0.01) / ts);
    for (let tx = x0; tx <= x1; tx++) {
      if (a.solid(tx, ty) || (!e.through && a.oneway(tx, ty) && bottom0 <= ty * ts + 0.01)) { e.y = ty * ts - e.h; e.vy = 0; e.onGround = true; break; }
    }
  } else {
    const ty = Math.floor(e.y / ts);
    for (let tx = x0; tx <= x1; tx++) if (a.solid(tx, ty)) { e.y = (ty + 1) * ts; e.vy = 0; e.hitCeil = true; break; }
  }
}

// Overhead view. b is a centred box; moves one axis at a time against solid(px,py).
export function moveBox(b, dx, dy, half, solid) {
  const free = (x, y) =>
    !solid(x - half, y - half) && !solid(x + half, y - half) && !solid(x - half, y + half) && !solid(x + half, y + half);
  let moved = false;
  if (dx && free(b.x + dx, b.y)) { b.x += dx; moved = true; }
  if (dy && free(b.x, b.y + dy)) { b.y += dy; moved = true; }
  return moved;
}
