// The gang lieutenant. One gimmick: after a couple of swings he lines you up and charges.
// The charge has the longest tell in the stage; get out of its lane (or jump it) and he
// runs himself into the wall and stands there winded. That is when to hit him.
import { sec } from '../physics.js';
import { updateEnemy, stepToward, tellTicks } from './enemy.js';

function bossThink(stage, e) {
  const p = stage.p, d = e.def, dx = p.x - e.x, dy = p.y - e.y;
  e.facing = dx >= 0 ? 1 : -1;
  if (e.cool > 0) { e.cool--; return; }
  if (p.state === 'down') return;
  if (e.swings >= d.swingsPerCharge && Math.abs(dy) <= 8 && Math.abs(dx) > 40) {
    e.swings = 0; e.state = 'chargeWind'; e.t = tellTicks(d.chargeWindup); return;
  }
  if (Math.abs(dx) <= d.reach + 4 && Math.abs(dy) <= 5) { e.swings++; e.state = 'windup'; e.t = tellTicks(d.windup); return; }
  // Wanting to charge, he backs off to make room; otherwise he closes in.
  const away = e.swings >= d.swingsPerCharge;
  stepToward(e, away ? e.x - e.facing * 30 : p.x - e.facing * (d.reach - 2), p.y, d.speed);
  if (away && (e.x <= stage.minX() + 1 || e.x >= stage.maxX() - 1)) e.swings = 0; // cornered: go back to swinging
}

export function updateBoss(stage, e) {
  const p = stage.p, d = e.def;
  switch (e.state) {
    case 'chargeWind':
      if (e.flash > 0) e.flash--;
      if (--e.t <= 0) { e.state = 'charge'; e.t = sec(d.chargeTime); e.hitDone = false; }
      return;
    case 'charge': {
      if (e.flash > 0) e.flash--;
      e.x += e.facing * d.chargeSpeed;
      if (!e.hitDone && Math.abs(p.x - e.x) < 16 && Math.abs(p.y - e.y) <= 10 && p.z < 14) e.hitDone = stage.hitPlayer(d.chargeDamage, e.facing, true);
      const wall = e.x <= stage.minX() || e.x >= stage.maxX();
      if (wall || --e.t <= 0) {
        e.x = Math.min(Math.max(e.x, stage.minX()), stage.maxX());
        e.state = 'winded'; e.t = sec(d.winded);
        if (wall) stage.shake = Math.max(stage.shake, 8);
        stage.float(e, 'WINDED', '#0e8ab5');
      }
      return;
    }
    case 'winded':
      if (e.flash > 0) e.flash--;
      if (--e.t <= 0) { e.state = 'approach'; e.cool = sec(0.3); }
      return;
    default:
      updateEnemy(stage, e, bossThink);
  }
}
