// Shared by every test: load the real JSON off disk, build a real Game, drive it tick by tick.
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { Game } from '../src/game.js';
import { loadData } from '../src/data.js';
import { checkRenderer } from '../src/render.js';
import { rng } from '../src/physics.js';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
let cache = null;
export async function data() {
  if (!cache) cache = JSON.stringify(await loadData(async p => JSON.parse(await readFile(ROOT + p, 'utf8'))));
  return JSON.parse(cache);
}
export async function newGame(seed = 1, storage = null) { return new Game({ data: await data(), seed, storage }); }

export const R = checkRenderer();
export const NONE = { mx: 0, my: 0, b: {} };
// One tick, with a render every fourth so draw code is exercised too.
export function tick(g, raw = NONE) { g.step(raw); if (g.ticks % 4 === 0) g.render(R); }
export function run(g, n, raw = NONE) { for (let i = 0; i < n; i++) tick(g, raw); }
export function press(g, btn) { tick(g, { mx: 0, my: 0, b: { [btn]: true } }); tick(g, NONE); }
export function assert(ok, msg) { if (!ok) throw new Error('ASSERT: ' + msg); }

export function randomInput(rand, bias = 0) {
  const pick = () => (rand() < 0.33 ? -1 : rand() < 0.5 ? 0 : 1);
  let mx = pick(); if (bias && rand() < Math.abs(bias)) mx = Math.sign(bias);
  const b = {};
  for (const k of ['jump', 'light', 'heavy', 'grab', 'talk', 'swap']) b[k] = rand() < 0.3;
  return { mx, my: pick(), b };
}

// --- map navigation: breadth-first over (tile, on foot or in truck, where the truck is parked) ---
export function planRoute(map, doorKey) {
  const s = map.s, ts = map.ts, T = p => [Math.floor(p.x / ts), Math.floor(p.y / ts)];
  const d = map.doors[doorKey];
  const key = n => n.join(',');
  const [ttx, tty] = T(s.truck);
  const start = s.mode === 'truck' ? [ttx, tty, 1, ttx, tty] : [...T(s.foot), 0, ttx, tty];
  const seen = new Map([[key(start), null]]), q = [start];
  const footOk = c => c !== '#';
  while (q.length) {
    const n = q.shift(), [x, y, truck, px, py] = n;
    if (!truck && x === d.tx && y === d.ty) {
      const path = []; let k = key(n);
      while (seen.get(k)) { const e = seen.get(k); path.unshift(e.step); k = e.from; }
      return path;
    }
    const push = (m, step) => { const k = key(m); if (!seen.has(k)) { seen.set(k, { from: key(n), step }); q.push(m); } };
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const c = map.tile(x + dx, y + dy);
      if (truck ? c === '.' : footOk(c)) push(truck ? [x + dx, y + dy, 1, x + dx, y + dy] : [x + dx, y + dy, 0, px, py], { go: [x + dx, y + dy] });
    }
    if (truck) push([x, y, 0, x, y], { use: true });
    else {
      if (x === px && y === py) push([x, y, 1, x, y], { use: true });
      const to = map.tile(x, y) === 'm' && map.linked(x, y);
      if (to) push([to.tx, to.ty, 0, px, py], { use: true });
    }
  }
  return null;
}

// Follow a planned route to a door. Returns once the scene is no longer the map.
export function walkToDoor(g, doorKey, noise = null, limit = 6000) {
  const map = g.scene;
  const path = planRoute(map, doorKey);
  assert(path, 'no route to door ' + doorKey);
  let i = 0, t = 0;
  while (g.scene === map) {
    assert(t++ < limit, `map: never reached door ${doorKey} (step ${i}/${path.length})`);
    if (map.fade > 0) { tick(g, NONE); continue; }
    const step = path[i], s = map.s, me = s.mode === 'truck' ? s.truck : s.foot;
    const b = noise ? { jump: noise() < 0.3, heavy: noise() < 0.3, talk: noise() < 0.3, swap: noise() < 0.3 } : {};
    if (!step) { tick(g, NONE); continue; }
    if (step.use) {
      if (s.mode === 'foot' && map.tile(Math.floor(me.x / map.ts), Math.floor(me.y / map.ts)) !== 'm' && !map.nearTruck()) assert(false, 'map: nothing to use here');
      tick(g, { mx: 0, my: 0, b: { ...b, light: true } }); tick(g, NONE); i++; continue;
    }
    const c = map.centre(step.go[0], step.go[1]), dx = c.x - me.x, dy = c.y - me.y;
    if (Math.abs(dx) < 2 && Math.abs(dy) < 2) { i++; continue; }
    tick(g, { mx: Math.abs(dx) >= 2 ? Math.sign(dx) : 0, my: Math.abs(dy) >= 2 ? Math.sign(dy) : 0, b });
  }
}

// --- stage helpers ---
import { makeEnemy } from '../src/entities/enemy.js';

export async function inStage(id, seed = 1) {
  const g = await newGame(seed);
  press(g, 'start');
  for (const s of g.order) { if (s === id) break; g.markCleared(s); }
  g.enterStage(id, Object.values(g.data.map.doors).length ? Object.keys(g.data.map.doors).find(k => g.data.map.doors[k].stage === id) : null);
  return g;
}
// Put a live enemy on the floor relative to the player, already past its walk-on.
export function spawn(st, type, dx, dy = 0) {
  const e = makeEnemy(st, type, st.p.x + dx, st.p.y + dy);
  e.state = 'approach'; e.cool = 1e9; // passive unless a test hands it the go-ahead
  st.enemies.push(e);
  return e;
}
export function tap(g, btn, ticksAfter = 0) { tick(g, { mx: 0, my: 0, b: { [btn]: true } }); for (let i = 0; i < ticksAfter; i++) tick(g, NONE); }
export function untilIdle(g, limit = 600) { const st = g.scene; let n = 0; while (st.p.state !== 'idle' || st.hitstop > 0) { tick(g, NONE); assert(n++ < limit, 'player never returned to idle from ' + st.p.state); } }

// A plain fighting bot: line up, jab, throw what it is holding, step out of a tell.
export function botInput(st, k) {
  const p = st.p, b = {};
  let mx = 0, my = 0, best = null, bd = 1e9;
  for (const e of st.enemies) {
    if (['dead', 'held', 'thrown', 'enter'].includes(e.state)) continue;
    const d = Math.abs(e.x - p.x) + Math.abs(e.y - p.y) * 2;
    if (d < bd) { bd = d; best = e; }
  }
  if (p.carry) { if (best) { mx = Math.sign(best.x - p.x); if (Math.abs(best.y - p.y) < 10 && k % 6 === 0) b.grab = true; else my = Math.sign(best.y - p.y); } else if (k % 6 === 0) b.grab = true; return { mx, my, b }; }
  if (!best) return { mx: 1, my: 0, b };
  const dx = best.x - p.x, dy = best.y - p.y;
  const danger = ['windup', 'strike', 'chargeWind', 'charge'].includes(best.state);
  if (danger && Math.abs(dy) < 16) { my = (p.y > (st.floor.top + st.floor.bottom) / 2 ? -1 : 1); if (best.state.startsWith('charge')) return { mx: 0, my, b }; return { mx: -Math.sign(dx), my, b }; }
  if (danger) return { mx: 0, my: 0, b };
  if (Math.abs(dy) > 4) my = Math.sign(dy);
  if (Math.abs(dx) > 18) mx = Math.sign(dx);
  else if (Math.abs(dx) < 8) mx = -Math.sign(dx) || 1;
  else if (Math.sign(dx) !== p.facing) mx = Math.sign(dx);
  if (Math.abs(dx) <= 20 && Math.abs(dy) <= 8 && Math.sign(dx) === p.facing) { if (best.state === 'winded' && k % 8 === 0) b.heavy = true; else if (k % 4 === 0) b.light = true; }
  return { mx, my, b };
}
