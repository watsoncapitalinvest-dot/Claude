// The body on the belt floor. One entity; the active character decides what it can do.
// Jack is unreliable and lucky, Wang is reliable and skilled, and both read their numbers from characters.json.
import { sec, airStep, inReach } from '../physics.js';
import { hurtEnemy } from './enemy.js';

const BUFFER = 8; // ticks a press is remembered, so a button hit a moment early still counts

export function makePlayer(start) {
  return {
    x: start.x, y: start.y, z: 0, vx: 0, vz: 0, facing: 1, state: 'idle', t: 0, inv: 0, hw: 7,
    combo: 0, queued: false, carry: null, buf: null, say: null, hit: null, airUsed: false, airAtk: 0, mega: false,
  };
}

export function dropCarry(stage) {
  const p = stage.p, c = p.carry;
  if (!c) return;
  if (c.obj) Object.assign(c.obj, { state: 'ground', x: p.x, y: p.y, z: 0 });
  if (c.enemy && c.enemy.state === 'held') Object.assign(c.enemy, { state: 'approach', z: 0, x: p.x + p.facing * 14 });
  p.carry = null;
}

function startLight(p, step) { p.state = 'light'; p.t = 0; p.combo = step; p.queued = false; }

function tryGrab(stage) {
  const p = stage.p;
  let best = null, bd = 1e9;
  for (const o of stage.objects) {
    const d = Math.abs(o.x - p.x);
    if (o.state === 'ground' && d < 18 && Math.abs(o.y - p.y) < 12 && d < bd) { best = o; bd = d; }
  }
  if (best) { best.state = 'carried'; p.carry = { obj: best }; return; }
  for (const e of stage.enemies) {
    const d = Math.abs(e.x - p.x);
    if (e.state === 'hurt' && e.def.grabbable !== false && inReach(p, e, 20) && d < bd) { best = e; bd = d; }
  }
  if (best) { best.state = 'held'; best.t = sec(3); best.token = false; p.carry = { enemy: best }; return; }
  p.state = 'reach'; p.t = sec(0.15);
}

function throwCarry(stage) {
  const p = stage.p, c = p.carry, by = stage.g.active;
  if (c.obj) Object.assign(c.obj, { state: 'thrown', x: p.x, y: p.y, z: 30, vx: p.facing * 4, vz: 0.8, by });
  if (c.enemy) Object.assign(c.enemy, { state: 'thrown', x: p.x, y: p.y, z: 30, vx: p.facing * 4.2, vz: 1.6, by, hit: new Set() });
  p.carry = null; p.state = 'throw'; p.t = sec(0.25);
}

function resolveHeavy(stage, c, m) {
  const g = stage.g, p = stage.p, id = g.active, H = c.heavy;
  if (p.mega) {
    // Bluster paid off: everything near him goes down, and this one cannot whiff.
    const B = c.bluster; m.bluster = 0;
    for (const e of stage.enemies) {
      if (Math.abs(e.x - p.x) <= B.radius && Math.abs(e.y - p.y) <= B.radius * 0.6) hurtEnemy(stage, e, B.damage, { dir: e.x >= p.x ? 1 : -1, knock: true, by: id });
    }
    stage.shake = 10; stage.float(p, 'BIG TALK!', '#d8b45a');
    return;
  }
  if (H.whiff && g.rand() < H.whiff) {
    stage.stats.whiffs++;
    p.state = 'whiff'; p.t = sec(H.whiffStagger);
    stage.float(p, 'WHIFF', '#0e8ab5');
    if (g.rand() < H.luck) {
      let best = null, bd = H.luckReach;
      for (const e of stage.enemies) {
        const d = Math.hypot(e.x - p.x, (e.y - p.y) * 2);
        if (d <= bd && !['dead', 'held', 'thrown'].includes(e.state)) { best = e; bd = d; }
      }
      if (best && hurtEnemy(stage, best, 0, { ko: true, accidental: true, knock: true, force: true, dir: best.x >= p.x ? 1 : -1, by: id })) stage.float(best, 'LUCKY!', '#d8b45a');
    }
    return;
  }
  if (stage.strike(H.reach, H.damage, { knock: true })) stage.shake = Math.max(stage.shake, 4);
}

export function updatePlayer(stage, inp) {
  const g = stage.g, p = stage.p, id = g.active, c = g.data.characters[id], m = g.party[id];
  if (p.inv > 0) p.inv--;
  if (p.say && --p.say.t <= 0) p.say = null;
  for (const b of ['light', 'heavy', 'jump', 'grab']) if (inp.pressed[b]) p.buf = { b, t: BUFFER };
  const want = b => { if (p.buf && p.buf.b === b) { p.buf = null; return true; } return false; };
  const walk = k => { p.x += inp.mx * c.speed * k; p.y += inp.my * c.speed * 0.7 * k; if (inp.mx) p.facing = inp.mx > 0 ? 1 : -1; };

  switch (p.state) {
    case 'idle': {
      walk(p.carry ? 0.8 : 1);
      if (!stage.wave && p.x <= 1 && inp.mx < 0) { dropCarry(stage); return stage.leave(); }
      if (p.carry) { if (want('grab') || want('light') || want('heavy')) throwCarry(stage); break; }
      if (inp.pressed.swap) {
        const o = g.nextAvailable();
        if (o) { g.active = o; p.state = 'swap'; p.t = sec(0.3); } else stage.float(p, 'NOBODY TO SWAP TO', '#0e8ab5');
        break;
      }
      if (inp.pressed.talk) {
        const k = c.bluster || c.talk;
        p.say = { text: c.lines[Math.floor(g.rand() * c.lines.length)], t: sec(1.8) };
        p.state = 'talk'; p.t = sec(k.lock);
        if (c.bluster) m.bluster = Math.min(1, m.bluster + c.bluster.gain);
        break;
      }
      if (want('jump')) { p.state = 'jump'; p.vz = c.jump; p.airUsed = false; p.airAtk = 0; p.hit = null; break; }
      if (want('grab')) { tryGrab(stage); break; }
      if (want('light')) { startLight(p, 0); break; }
      if (want('heavy')) { p.state = 'heavy'; p.t = 0; p.mega = !!c.bluster && m.bluster >= 1; }
      break;
    }
    case 'light': {
      const L = c.light, s = sec(L.startup);
      p.t++;
      if (p.t === s) {
        const last = L.combo > 1 && p.combo === L.combo - 1;
        if (stage.strike(L.reach, L.damage, { knock: last })) p.x += p.facing * 2;
      }
      if (p.t > s && want('light')) p.queued = true;
      if (p.t >= s + sec(L.recover)) {
        if (p.queued && p.combo + 1 < L.combo) startLight(p, p.combo + 1);
        else { p.state = 'idle'; p.combo = 0; if (p.queued) p.buf = { b: 'light', t: 2 }; }
      }
      break;
    }
    case 'heavy': {
      const w = sec(c.heavy.windup);
      p.t++;
      if (p.t === w) { resolveHeavy(stage, c, m); if (p.state !== 'heavy') break; }
      if (p.t >= w + sec(c.heavy.recover)) { p.state = 'idle'; p.mega = false; }
      break;
    }
    case 'jump': {
      walk(0.9);
      if (want('light') && !p.hit) { p.hit = new Set(); p.airAtk = sec(0.25); }
      if (p.airAtk > 0) { p.airAtk--; stage.strike(18, 1, { set: p.hit }); }
      if (c.airDash && want('heavy') && !p.airUsed) { p.airUsed = true; p.state = 'airdash'; p.t = sec(c.airDash.time); p.hit = new Set(); p.vz = 0; break; }
      if (airStep(p) || (p.z <= 0 && p.vz <= 0)) { p.state = 'idle'; p.z = 0; p.airAtk = 0; }
      break;
    }
    case 'airdash': {
      p.x += p.facing * c.airDash.speed;
      stage.strike(16, c.airDash.damage, { knock: true, set: p.hit });
      if (--p.t <= 0) p.state = 'jump';
      break;
    }
    case 'hurt': p.x += p.vx; p.vx *= 0.8; airStep(p); if (--p.t <= 0 && p.z <= 0) p.state = 'idle'; break;
    case 'down':
      p.x += p.vx; p.vx *= 0.92; airStep(p);
      if (p.z <= 0 && --p.t <= 0) { p.state = 'idle'; p.inv = sec(1); }
      break;
    default: // whiff, talk, swap, throw, reach: timed locks
      airStep(p);
      if (--p.t <= 0) { p.state = 'idle'; p.mega = false; }
  }
  if (p.buf && --p.buf.t <= 0) p.buf = null;
}
