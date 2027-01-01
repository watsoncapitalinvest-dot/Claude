// Milestone 1 stub: the door works, the stage behind it is not built yet.
import { PAL } from '../render.js';
export class StageScene {
  constructor(g, id, door) { this.name = 'stage'; this.g = g; this.id = id; this.door = door; }
  update(inp) { if (inp.pressed.light || inp.pressed.start) this.g.toMap(this.door); }
  render(r) { r.clear(PAL.ink); r.text(this.g.data.stages[this.id].name + ' — Z to leave', r.W / 2, 100, PAL.cream, 'center', 8); }
}
