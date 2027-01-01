// Shared by every test: load the real JSON off disk, build a real Game, drive it tick by tick.
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { Game } from '../src/game.js';
import { loadData } from '../src/data.js';
import { checkRenderer } from '../src/render.js';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
let cache = null;
export async function data() {
  if (!cache) cache = JSON.stringify(await loadData(async p => JSON.parse(await readFile(ROOT + p, 'utf8'))));
  return JSON.parse(cache);
}
export async function newGame(seed = 1, storage = null) { return new Game({ data: await data(), seed, storage }); }

export const R = checkRenderer();
export const NONE = { mx: 0, my: 0, b: {} };
export const I = (mx = 0, my = 0, ...btns) => ({ mx, my, b: Object.fromEntries(btns.map(k => [k, true])) });
// One tick, with a render every fourth so the draw code is exercised too.
export function tick(g, raw = NONE) { g.step(raw); if (g.ticks % 4 === 0) g.render(R); }
export function run(g, n, raw = NONE) { for (let i = 0; i < n; i++) tick(g, raw); }
export function press(g, btn, mx = 0, my = 0) { tick(g, I(mx, my, btn)); tick(g, NONE); }
export function assert(ok, msg) { if (!ok) throw new Error('ASSERT: ' + msg); }
export async function onMap(seed = 1) { const g = await newGame(seed); press(g, 'start'); assert(g.scene.name === 'map', 'start did not reach the map'); return g; }
export async function inArea(id, door = '1', seed = 1) { const g = await onMap(seed); g.enterArea(id, door); return g; }

export function randomInput(rand, bias = 0, allowUp = true) {
  const pick = () => (rand() < 0.33 ? -1 : rand() < 0.5 ? 0 : 1);
  let mx = pick(); if (bias && rand() < Math.abs(bias)) mx = Math.sign(bias);
  let my = pick(); if (!allowUp && my < 0) my = 0;
  const b = {};
  for (const k of ['jump', 'attack', 'sub', 'swap']) b[k] = rand() < 0.3;
  b.start = rand() < 0.02;
  return { mx, my, b };
}

// Overhead map: shortest walk on foot to an entrance, avoiding the other entrances.
export function routeTo(map, key) {
  const ts = map.ts, f = map.s.foot, goal = map.ent[key];
  const start = [Math.floor(f.x / ts), Math.floor(f.y / ts)], k = p => p[0] + ',' + p[1];
  const seen = new Map([[k(start), null]]), q = [start];
  while (q.length) {
    const n = q.shift();
    if (n[0] === goal.tx && n[1] === goal.ty) { const path = []; let c = n; while (seen.get(k(c))) { path.unshift(c); c = seen.get(k(c)); } return path; }
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const m = [n[0] + dx, n[1] + dy], c = map.tile(m[0], m[1]);
      if (seen.has(k(m)) || c === '#' || c === 'w' || c === 'x') continue;
      if (map.ent[c] && c !== key) continue;
      seen.set(k(m), n); q.push(m);
    }
  }
  return null;
}
// Walk it. Swings at anything close. Returns 'entered', or the scene name if something else happened.
export function walkTo(g, key, limit = 8000) {
  const map = g.scene;
  const path = routeTo(map, key);
  assert(path, 'map: no walking route to entrance ' + key);
  let i = 0;
  for (let t = 0; g.scene === map; t++) {
    assert(t < limit, `map: never reached entrance ${key} (step ${i}/${path.length})`);
    const f = map.s.foot, step = path[i];
    if (!step) { tick(g, NONE); continue; }
    const c = map.centre(step[0], step[1]), dx = c.x - f.x, dy = c.y - f.y;
    if (Math.abs(dx) < 2 && Math.abs(dy) < 2) { i++; continue; }
    tick(g, { mx: Math.abs(dx) >= 2 ? Math.sign(dx) : 0, my: Math.abs(dx) < 2 && Math.abs(dy) >= 2 ? Math.sign(dy) : 0, b: { attack: t % 12 === 0 } });
  }
  return g.scene.name === 'area' ? 'entered' : g.scene.name;
}

// --- a plain side-view bot: head for a column, jump what is in the way, swing as it goes ---
export function botStep(a, targetX, k) {
  const p = a.p, cx = p.x + p.w / 2, dir = Math.sign(targetX - cx) || 1, b = {};
  const feetTy = Math.floor((p.y + p.h - 1) / 16), ahead = d => Math.floor((cx + dir * d) / 16);
  const wall = a.solid(ahead(9), feetTy) || a.solid(ahead(9), feetTy - 1);
  const bad = d => { const tx = ahead(d); return a.tile(tx, feetTy) === '^' || a.tile(tx, feetTy + 1) === '^' || (!a.solid(tx, feetTy + 1) && !a.oneway(tx, feetTy + 1) && !a.solid(tx, feetTy + 2) && !a.oneway(tx, feetTy + 2)); };
  // Hold jump through the whole arc; let go on landing so the next press registers.
  if (!p.onGround && p.vy < 0) b.jump = true;
  else if (p.onGround && (wall || bad(10)) && k % 2 === 0) b.jump = true;
  if (k % 9 === 0) b.attack = true;
  return { mx: dir, my: 0, b };
}
// Get to a door and go through it: find the ladder that serves its floor if it is above us.
export function exitVia(g, doorId, limit = 60 * 150) {
  const a = g.scene, p = a.p, d = a.doors[doorId];
  const doorFeet = (d.ty + 1) * 16, doorX = d.tx * 16 + 8;
  let ladderX = null;
  for (let tx = 0; tx < a.w; tx++) if (a.tile(tx, d.ty + 1) === 'H' && a.oneway(tx, d.ty + 1) && (ladderX === null || Math.abs(tx * 16 + 8 - doorX) < Math.abs(ladderX - doorX))) ladderX = tx * 16 + 8;
  for (let k = 0; g.scene === a; k++) {
    if (k >= limit) return false;
    const cx = p.x + p.w / 2, feet = p.y + p.h;
    if (Math.abs(feet - doorFeet) < 2 && p.onGround) {
      if (Math.abs(cx - doorX) < 4) { tick(g, I(0, -1)); tick(g, NONE); } else tick(g, botStep(a, doorX, k));
    } else if (feet > doorFeet && ladderX !== null) {
      if (p.ladder || Math.abs(cx - ladderX) < 3) tick(g, I(0, -1)); else tick(g, botStep(a, ladderX, k));
    } else tick(g, botStep(a, doorX, k));
  }
  return true;
}
