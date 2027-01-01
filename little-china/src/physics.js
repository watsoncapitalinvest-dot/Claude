// Shared numbers and small helpers. Everything runs on a fixed 60 Hz tick.
export const TPS = 60;
export const sec = s => Math.max(1, Math.round(s * TPS));
export const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
export const GRAV = 0.22;
export const MIN_TELL = 0.4; // seconds. No enemy attack may show less wind-up than this.

// Seeded RNG (mulberry32) so a run can be replayed exactly in tests.
export function rng(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// Height above the floor. Returns true on the tick the body lands.
export function airStep(e) {
  if (e.z > 0 || e.vz > 0) {
    e.z += e.vz;
    e.vz -= GRAV;
    if (e.z <= 0) { e.z = 0; e.vz = 0; return true; }
  }
  return false;
}

// Is b inside a's forward reach on the belt floor?
export function inReach(a, b, reach, depth = 12) {
  const dx = (b.x - a.x) * a.facing;
  return dx > -8 && dx <= reach + (b.hw || 6) && Math.abs(b.y - a.y) <= depth;
}

// Overhead map: move a centred box against a solid(px,py) test, one axis at a time.
export function moveBox(b, dx, dy, half, solid) {
  const free = (x, y) =>
    !solid(x - half, y - half) && !solid(x + half, y - half) &&
    !solid(x - half, y + half) && !solid(x + half, y + half);
  let moved = false;
  if (dx && free(b.x + dx, b.y)) { b.x += dx; moved = true; }
  if (dy && free(b.x, b.y + dy)) { b.y += dy; moved = true; }
  return moved;
}
