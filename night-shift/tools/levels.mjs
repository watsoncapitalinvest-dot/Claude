// Writes data/world.json and data/areas/*.json. The JSON is what the game loads;
// this is only a convenient way to draw the placeholder levels. Edit the JSON by hand if you prefer.
import { writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const OUT = fileURLToPath(new URL('../data/', import.meta.url));
const grid = (w, h, c = '.') => [...Array(h)].map(() => Array(w).fill(c));
const fill = (g, x0, y0, x1, y1, c) => { for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) g[y][x] = c; };
const put = (g, c, ...pts) => { for (const [x, y] of pts) g[y][x] = c; };
const rows = g => g.map(r => r.join(''));
const save = (name, obj) => writeFileSync(OUT + name, JSON.stringify(obj, null, 1));
const frame = (g) => { const h = g.length, w = g[0].length; fill(g, 0, 0, w - 1, 0, '#'); fill(g, 0, 0, 0, h - 1, '#'); fill(g, w - 1, 0, w - 1, h - 1, '#'); };

// ---- overworld ----
{
  const W = 40, H = 26, g = grid(W, H, '#');
  for (const y of [3, 11, 21]) fill(g, 1, y, 38, y + 1, '.');
  for (const x of [2, 12, 26, 36]) fill(g, x, 1, x + 1, 24, '.');
  fill(g, 6, 13, 7, 20, ','); fill(g, 30, 5, 33, 10, ','); fill(g, 15, 5, 16, 10, ',');
  fill(g, 19, 0, 20, 25, 'w');
  put(g, 'a', [15, 11]); put(g, 'b', [23, 11]); put(g, 'c', [30, 10]); put(g, 'd', [9, 20]); put(g, 'e', [32, 2]);
  put(g, 'x', [26, 7], [27, 7], [36, 7], [37, 7]);
  put(g, 'E', [10, 11], [34, 21], [5, 4]);
  put(g, 'R', [30, 21], [8, 3], [30, 3]);
  save('world.json', {
    name: 'The District', tile: 16, start: { tx: 5, ty: 22 },
    vehicle: { tx: 31, ty: 12, needs: 'boss1' },
    entrances: {
      a: { area: 'tunnel', door: '1', label: 'TUNNEL' }, b: { area: 'tunnel', door: '2', label: 'TUNNEL' },
      c: { area: 'warehouse', door: '1', label: 'WAREHOUSE' }, d: { area: 'lockup', door: '1', label: 'LOCKUP' },
      e: { area: 'flood', door: '1', label: 'PUMP HOUSE' },
    },
    spawns: { E: 'walker', R: 'roller' },
    mapEnemies: {
      walker: { name: 'GOON', color: '#6b7fd0', hp: 2, touch: 2, speed: 0.55, score: 50 },
      roller: { name: 'ROLLER', color: '#909090', hp: 99, touch: 6, speed: 1.3, score: 0 },
    },
    captiveArea: 'lockup',
    tiles: rows(g),
  });
}

// ---- tunnel: two ends, runs under the river ----
{
  const W = 64, H = 14, g = grid(W, H); frame(g);
  fill(g, 0, 1, W - 1, 1, '#'); fill(g, 0, 12, W - 1, 13, '#');
  for (const [lx, hx, ladder, door, id] of [[1, 6, 5, 3, '1'], [57, 62, 58, 60, '2']]) {
    fill(g, lx, 4, hx, 4, '#'); fill(g, ladder, 4, ladder, 11, 'H'); put(g, id, [door, 3]);
  }
  for (const [x0, x1] of [[16, 17], [30, 32], [44, 45]]) fill(g, x0, 12, x1, 12, '^');
  fill(g, 30, 10, 32, 10, '='); fill(g, 22, 10, 24, 10, '='); fill(g, 36, 11, 37, 11, '#'); fill(g, 50, 10, 52, 10, '=');
  put(g, 'g', [12, 11], [26, 11], [40, 11], [54, 11]); put(g, 'f', [28, 5], [48, 6]); put(g, 't', [42, 11]);
  put(g, 'p', [23, 9], [51, 9]); put(g, 's', [31, 9]);
  save('areas/tunnel.json', { name: 'Tunnel', bg: { wall: '#10131f', tile: '#3a4258', accent: '#19c8c0' },
    doors: { 1: { map: 'a' }, 2: { map: 'b' } }, tiles: rows(g) });
}

// ---- lockup: short, and the cell where captured characters are held ----
{
  const W = 32, H = 14, g = grid(W, H); frame(g);
  fill(g, 0, 1, W - 1, 1, '#'); fill(g, 0, 12, W - 1, 13, '#');
  put(g, '1', [2, 11]); fill(g, 12, 10, 15, 10, '='); put(g, 'p', [13, 9]);
  put(g, 'g', [10, 11], [19, 11]); put(g, 't', [23, 11]); put(g, 'C', [28, 11]);
  save('areas/lockup.json', { name: 'Lockup', bg: { wall: '#1a1420', tile: '#4a3c52', accent: '#e0389a' },
    doors: { 1: { map: 'd' } }, tiles: rows(g) });
}

// ---- warehouse: a climb, then the office at the top ----
{
  const W = 24, H = 30, g = grid(W, H); frame(g);
  fill(g, 0, 28, W - 1, 29, '#');
  const floors = [23, 18, 13, 8];
  floors.forEach((y, i) => { fill(g, 1, y, W - 2, y, '#'); const lx = i % 2 ? 2 : 21; fill(g, lx, y, lx, y + 4, 'H'); });
  put(g, '1', [2, 27]); put(g, '2', [12, 7]);
  put(g, 'g', [12, 27], [8, 22], [16, 12]); put(g, 'h', [14, 22], [10, 17], [12, 12]); put(g, 't', [6, 17], [18, 7]);
  fill(g, 8, 26, 10, 26, '='); put(g, 's', [9, 25]); fill(g, 14, 16, 16, 16, '='); put(g, 'p', [15, 15]); put(g, 'p', [6, 7]);
  save('areas/warehouse.json', { name: 'Warehouse', bg: { wall: '#17140f', tile: '#5a4a32', accent: '#d8b45a' },
    doors: { 1: { map: 'c' }, 2: { area: 'office', door: '1' } }, tiles: rows(g) });
}
{
  const W = 24, H = 14, g = grid(W, H); frame(g);
  fill(g, 0, 1, W - 1, 1, '#'); fill(g, 0, 12, W - 1, 13, '#'); fill(g, W - 1, 0, W - 1, H - 1, '#');
  put(g, '1', [2, 11]); put(g, '3', [21, 11]); put(g, 'B', [17, 11]);
  fill(g, 6, 10, 8, 10, '='); fill(g, 14, 10, 16, 10, '=');
  save('areas/office.json', { name: 'Office', bg: { wall: '#1f1010', tile: '#5a3232', accent: '#c20f16' },
    bossFlag: 'boss1', doors: { 1: { area: 'warehouse', door: '2' }, 3: { map: 'c', needs: 'boss1' } }, tiles: rows(g) });
}

// ---- pump house: flooded, on a clock, four valves to shut ----
{
  const W = 40, H = 20, g = grid(W, H); frame(g);
  fill(g, 0, H - 1, W - 1, H - 1, '#');
  fill(g, 8, 1, 8, 11, '#'); fill(g, 16, 7, 16, 18, '#'); fill(g, 24, 1, 24, 12, '#'); fill(g, 32, 6, 32, 18, '#');
  fill(g, 9, 14, 12, 14, '#'); fill(g, 25, 15, 28, 15, '#');
  fill(g, 17, 18, 23, 18, '^'); fill(g, 9, 1, 15, 1, '^'); fill(g, 33, 18, 38, 18, '^');
  put(g, '1', [2, 3]); put(g, 'o', [12, 3], [20, 15], [28, 3], [36, 15]);
  put(g, 'f', [12, 9], [20, 5], [28, 9], [36, 4]); put(g, 'p', [20, 10]);
  save('areas/flood.json', { name: 'Pump House', water: true, timer: 100, goalFlag: 'flood', goalName: 'VALVES',
    bg: { wall: '#08202a', tile: '#2c5a66', accent: '#0e8ab5' }, doors: { 1: { map: 'e' } }, tiles: rows(g) });
}
save('areas/index.json', ['tunnel', 'lockup', 'warehouse', 'office', 'flood']);
console.log('levels written');
