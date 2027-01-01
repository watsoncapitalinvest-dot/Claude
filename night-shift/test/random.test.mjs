// Sixty full runs: title → map → walk to an entrance → a stage played with random input → map.
// Fails on any exception, on a non-finite position, on a state that stops changing,
// or on a run that has not come back to the map inside the time limit.
import { newGame, walkTo, exitVia, tick, press, assert, randomInput, NONE } from './harness.mjs';
import { rng } from '../src/physics.js';

const RUNS = 60, LIMIT = 60 * 60 * 12; // 12 minutes of game time per run
const ENTRANCES = ['a', 'd', 'a', 'a', 'd'];

export default async function () {
  const how = {}, ticks = [];
  for (let run = 0; run < RUNS; run++) {
    const g = await newGame(1000 + run), rand = rng(7000 + run), tag = `run ${run}`;
    press(g, 'start');
    for (let i = 0; i < 90; i++) tick(g, randomInput(rand));      // fuzz the map a little first
    if (g.scene.name === 'status') press(g, 'start');
    let tries = 0;
    while (g.scene.name !== 'area') {
      assert(tries++ < 8, tag + ': could not get into a stage');
      if (g.scene.name === 'gameover') { for (let i = 0; i < 70; i++) tick(g, NONE); press(g, 'start'); }
      else if (g.scene.name === 'status') press(g, 'start');
      else if (g.scene.name === 'map') walkTo(g, ENTRANCES[run % ENTRANCES.length]);
    }
    const area = g.scene.id, deep = run % 3 !== 0;
    let t = 0, held = NONE, until = 0, sig = '', same = 0, end = '';
    const fuzz = 600 + Math.floor(rand() * 60 * 150); // then the run heads for the door like a player would
    while (true) {
      assert(t < LIMIT, `${tag} (${area}): never came back to the map — scene ${g.scene.name}`);
      if (t >= fuzz && g.scene.name === 'area') {
        const a = g.scene, before = g.ticks;
        const out = exitVia(g, '1');
        t += g.ticks - before;
        assert(out, `${tag} (${area}): could not walk back out of door 1 from ${a.p.x.toFixed(0)},${a.p.y.toFixed(0)}`);
        end = g.scene.name === 'map' ? 'walked out' : end;
        continue;
      }
      // Two-thirds of the runs push right and stay off "up" for a while, so they get past the door.
      if (t >= until) { held = randomInput(rand, deep ? 0.6 : 0, !deep || t > 900); until = t + 4 + Math.floor(rand() * 16); }
      tick(g, held); t++;
      const sc = g.scene;
      if (sc.name === 'map') { end = end || 'random door press'; break; }
      if (sc.name === 'status') { press(g, 'start'); continue; }
      if (sc.name === 'gameover') { end = 'all captured'; if (sc.t > 60) press(g, 'start'); continue; }
      if (sc.name === 'win') { end = 'win'; continue; }
      if (sc.name === 'area') {
        const p = sc.p;
        assert([p.x, p.y, p.vx, p.vy].every(Number.isFinite), `${tag}: player position went non-finite`);
        assert(p.x >= 0 && p.x <= sc.w * 16 && p.y > -64 && p.y < sc.h * 16 + 80, `${tag}: player left the level at ${p.x.toFixed(0)},${p.y.toFixed(0)}`);
        assert(!g.party[g.active].captured, `${tag}: playing as a captured character`);
        for (const id of g.roster) assert(g.party[id].hp >= 0 && g.party[id].hp <= g.party[id].max, `${tag}: ${id} health ${g.party[id].hp}`);
        for (const e of sc.enemies) assert(Number.isFinite(e.x) && Number.isFinite(e.y), `${tag}: enemy position went non-finite`);
        assert(sc.enemies.length <= sc.spawns.length && sc.shots.length < 200, `${tag}: entities piling up`);
        const s = `${sc.id}|${p.x.toFixed(1)}|${p.y.toFixed(1)}|${g.active}|${g.party[g.active].hp}`;
        same = s === sig ? same + 1 : 0; sig = s;
        assert(same < 60 * 45, `${tag}: nothing has changed for 45 s at ${s}`);
      }
    }
    assert(g.scene.name === 'map' && g.scene.s.mode === 'foot', tag + ': did not end on foot on the map');
    assert(g.roster.some(id => !g.party[id].captured), tag + ': back on the map with nobody free');
    for (let i = 0; i < 30; i++) tick(g, randomInput(rand));
    how[end] = (how[end] || 0) + 1; ticks.push(t);
  }
  ticks.sort((a, b) => a - b);
  return `${RUNS} runs — ended by ${Object.entries(how).map(([k, v]) => `${k} ${v}`).join(', ')}; stage time median ${(ticks[RUNS >> 1] / 60).toFixed(0)} s, longest ${(ticks[RUNS - 1] / 60).toFixed(0)} s`;
}
