// Browser boot: load the JSON, size the canvas by whole numbers, run the loop.
import { Game } from './game.js';
import { loadData } from './data.js';
import { makeInput } from './input.js';
import { makeRenderer, loadSprites, W, H } from './render.js';
import { runLoop } from './loop.js';

const canvas = document.getElementById('c');
const ctx = canvas.getContext('2d');
ctx.imageSmoothingEnabled = false;
function fit() {
  const s = Math.max(1, Math.floor(Math.min(innerWidth / W, innerHeight / H)));
  canvas.style.width = W * s + 'px'; canvas.style.height = H * s + 'px';
}
addEventListener('resize', fit); fit();

try {
  const data = await loadData(p => fetch(p).then(r => { if (!r.ok) throw new Error(p + ' ' + r.status); return r.json(); }));
  // One PNG per thing, named after its key in the JSON. Missing files stay coloured blocks.
  const sprites = loadSprites([
    ...Object.keys(data.characters).flatMap(k => [[k, `sprites/${k}.png`], [k + '-map', `sprites/${k}-map.png`]]),
    ...Object.keys(data.enemies).map(k => [k, `sprites/${k}.png`]),
    ...Object.keys(data.world.mapEnemies).map(k => ['map-' + k, `sprites/map-${k}.png`]),
    ...Object.keys(data.items).filter(k => data.items[k].glyph).map(k => [k, `sprites/${k}.png`]),
    ['vehicle', 'sprites/vehicle.png'], ['cell', 'sprites/cell.png'],
    ...Object.keys(data.areas).map(k => ['bg-' + k, `backgrounds/${k}.png`]),
  ]);
  let storage = null;
  try { storage = window.localStorage; } catch (e) { /* private mode: no save */ }
  const game = new Game({ data, seed: (Date.now() & 0xffffff) || 1, storage });
  const input = makeInput(window, document.getElementById('touch'));
  const r = makeRenderer(ctx, sprites);
  window.__game = game;
  runLoop(() => game.step(input.read()), () => game.render(r));
} catch (e) {
  document.getElementById('err').textContent = 'Could not start: ' + e.message + '\nServe this folder over http (python3 -m http.server) rather than opening the file directly.';
  throw e;
}
