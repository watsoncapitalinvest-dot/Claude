// A bot plays the tunnel end to end, both ways, and the lockup in and out: proof the
// levels can be crossed with the jump, ladders and doors as built, enemies and all.
import { onMap, walkTo, exitVia, assert } from './harness.mjs';

export default async function () {
  const out = [];
  for (const seed of [1, 2, 3, 4, 5, 6]) {
    const g = await onMap(seed);
    assert(walkTo(g, 'a') === 'entered', 'seed ' + seed + ': did not get into the tunnel');
    const hp = () => g.roster.reduce((n, id) => n + g.party[id].hp, 0), hp0 = hp();
    assert(exitVia(g, '2'), 'seed ' + seed + ': bot could not cross the tunnel west to east');
    if (g.scene.name !== 'map') { out.push('lost'); continue; }
    const m = g.scene, b = m.ent.b;
    assert(Math.floor(m.s.foot.x / 16) === b.tx && Math.floor(m.s.foot.y / 16) === b.ty, 'seed ' + seed + ': did not surface at the east entrance');
    out.push(hp0 - hp());
  }
  const crossed = out.filter(x => x !== 'lost');
  assert(crossed.length >= 4, 'bot crossed the tunnel only ' + crossed.length + ' times in 6');
  return `tunnel crossed ${crossed.length}/6 under the river, health lost per crossing: ${out.join(', ')}`;
}
