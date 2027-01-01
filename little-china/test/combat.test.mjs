// Section 5, rule by rule, through the real input path.
import { inStage, spawn, tap, untilIdle, run, tick, assert, data, NONE } from './harness.mjs';

export default async function () {
  const D = await data(), notes = [];
  // Data: every enemy attack declares at least 0.4 s of wind-up.
  for (const [k, e] of Object.entries(D.enemies)) for (const f of ['windup', 'chargeWindup']) if (f in e) assert(e[f] >= 0.4, `${k}.${f} is ${e[f]} s, under the 0.4 s floor`);

  // Light always lands in range, 1 damage.
  let g = await inStage('airport', 11), st = g.scene;
  for (const who of ['jack', 'wang']) {
    g.active = who;
    for (let i = 0; i < 100; i++) {
      st.enemies = []; const e = spawn(st, 'thug', 16); st.p.facing = 1;
      tap(g, 'light', 6);
      assert(e.hp === e.maxHp - 1, `${who} light ${i} did ${e.maxHp - e.hp}, expected 1`);
      untilIdle(g);
    }
  }
  notes.push('200 lights, 200 landed');

  // Wang: three-hit combo, and a heavy that never whiffs: 3 damage and a knockdown after a 0.3 s wind-up.
  g.active = 'wang'; st.enemies = []; let e = spawn(st, 'thug', 16); e.hp = e.maxHp = 9;
  for (let i = 0; i < 40; i++) tick(g, { mx: 0, my: 0, b: { light: i % 4 < 2 } });
  assert(e.maxHp - e.hp >= 3, 'Wang combo landed ' + (e.maxHp - e.hp) + ' hits');
  untilIdle(g);
  for (let i = 0; i < 200; i++) {
    st.enemies = []; e = spawn(st, 'thug', 18); e.hp = e.maxHp = 9; st.p.facing = 1;
    tap(g, 'heavy', 16);
    assert(e.hp === 9, 'heavy landed before its 0.3 s wind-up');
    run(g, 4);
    assert(e.hp === 6 && e.state === 'down', `Wang heavy ${i}: hp ${e.hp}, state ${e.state}`);
    untilIdle(g);
  }
  assert(st.stats.whiffs === 0, 'Wang whiffed');
  notes.push('Wang 200 heavies, 0 whiffs');

  // Jack: whiff rate, stagger, Luck.
  g = await inStage('airport', 12); st = g.scene;
  let whiffs = 0, lucky = 0, N = 3000;
  for (let i = 0; i < N; i++) {
    st.enemies = []; e = spawn(st, 'thug', 18); st.p.facing = 1; st.fx = [];
    const acc = st.stats.accidental, td = st.stats.takedowns.jack;
    tap(g, 'heavy', 20);
    if (st.p.state === 'whiff') {
      whiffs++;
      let n = 0; while (st.p.state === 'whiff') { tick(g, NONE); n++; }
      assert(n >= 50 && n <= 56, 'whiff stagger was ' + n + ' ticks, expected about 54');
      if (e.state === 'dead') { lucky++; assert(st.stats.accidental === acc + 1 && st.stats.takedowns.jack === td, 'lucky knockout not counted as accidental'); }
      else assert(e.hp === e.maxHp, 'a whiff did damage without Luck');
    } else assert(e.state === 'dead' && st.stats.takedowns.jack === td + 1, 'a landed heavy should take out a 3 hp thug and be credited to Jack');
    untilIdle(g);
  }
  const wr = whiffs / N, lr = lucky / whiffs;
  assert(Math.abs(wr - 0.25) < 0.03, 'whiff rate ' + wr.toFixed(3));
  assert(Math.abs(lr - 0.35) < 0.06, 'luck rate ' + lr.toFixed(3));
  assert(st.stats.whiffs === whiffs, 'whiff counter disagrees');
  notes.push(`Jack ${N} heavies: ${(wr * 100).toFixed(1)}% whiff, ${(lr * 100).toFixed(1)}% of those lucky`);

  // Bluster: four talks fill it, each locks 0.5 s, and the next heavy is an area hit that cannot whiff.
  for (let i = 0; i < 60; i++) {
    st.enemies = []; g.party.jack.bluster = 0;
    for (let k = 0; k < 4; k++) {
      tap(g, 'talk');
      assert(st.p.state === 'talk' && st.p.say, 'talk did not play a line');
      let n = 1; while (st.p.state === 'talk') { tick(g, NONE); n++; }
      assert(n >= 29 && n <= 31, 'talk lock was ' + n + ' ticks');
      assert(Math.abs(g.party.jack.bluster - 0.25 * (k + 1)) < 1e-9, 'bluster meter at ' + g.party.jack.bluster);
    }
    const a = spawn(st, 'thug', 40), b = spawn(st, 'thug', -40), far = spawn(st, 'thug', 150);
    const w0 = st.stats.whiffs;
    tap(g, 'heavy', 24);
    assert(a.state === 'dead' && b.state === 'dead', 'bluster heavy missed someone beside him');
    assert(far.hp === far.maxHp, 'bluster heavy reached too far');
    assert(st.stats.whiffs === w0 && g.party.jack.bluster === 0, 'bluster heavy whiffed or kept its meter');
    untilIdle(g);
  }
  notes.push('bluster 60/60');

  // Throwables: pick up luggage, throw it: 2 damage and a knockdown.
  g = await inStage('airport', 13); st = g.scene;
  const bag = st.objects[0]; st.p.x = bag.x; st.p.y = bag.y; st.p.facing = 1;
  tap(g, 'grab', 2);
  assert(st.p.carry && st.p.carry.obj === bag, 'did not pick up the luggage');
  e = spawn(st, 'thug', 60);
  tap(g, 'grab', 30);
  assert(e.hp === e.maxHp - 2 && e.state === 'down', `thrown luggage: hp ${e.hp}, state ${e.state}`);
  assert(!st.objects.includes(bag), 'luggage should break');
  untilIdle(g);

  // Stunned enemy: jab, grab, throw into another.
  st.enemies = []; e = spawn(st, 'thug', 16); const other = spawn(st, 'thug', 70); st.p.facing = 1;
  tap(g, 'light', 12);
  assert(e.state === 'hurt', 'jab should stun');
  tap(g, 'grab', 2);
  assert(e.state === 'held' && st.p.carry.enemy === e, 'could not grab a stunned thug');
  tap(g, 'grab', 40);
  assert(other.hp === other.maxHp - 2, 'thrown thug did not hurt the one it hit');
  assert(e.hp === 0 || e.hp === e.maxHp - 3, 'thrown thug should take 2 on landing (had taken 1): hp ' + e.hp);
  untilIdle(g);

  // Enemy tell: time the wind-up on a real attack; damage only ever follows it.
  st.enemies = []; e = spawn(st, 'thug', 17); e.cool = 0;
  let wind = 0, hp0 = g.party[g.active].hp, hitAt = -1;
  for (let i = 0; i < 200 && hitAt < 0; i++) { tick(g, NONE); if (e.state === 'windup') wind++; if (g.party[g.active].hp < hp0) hitAt = i; }
  assert(hitAt >= 0, 'thug never attacked a standing target');
  assert(wind >= 24, 'thug wind-up was ' + wind + ' ticks, under 0.4 s');
  notes.push(`thug tell ${wind} ticks`);

  // No swap during hitstun.
  assert(st.p.state === 'hurt', 'expected hitstun after the punch');
  const was = g.active; tap(g, 'swap');
  assert(g.active === was, 'swapped during hitstun');
  return notes.join('; ');
}
