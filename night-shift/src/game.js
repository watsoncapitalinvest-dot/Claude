// The whole game state, with no DOM in it: the browser and the headless tests
// both drive it through step(raw) and render(r).
import { rng } from './physics.js';
import { BUTTONS } from './input.js';
import { TitleScene, StatusScene, GameOverScene, WinScene } from './scenes/menus.js';
import { MapScene } from './scenes/map.js';
import { AreaScene } from './scenes/stage.js';

const SAVE_KEY = 'night-shift-save-v1';

export class Game {
  constructor({ data, seed = 1, storage = null }) {
    this.data = data;
    this.roster = Object.keys(data.characters);
    this.rand = rng(seed);
    this.storage = storage;
    this.ticks = 0;
    this.prev = {}; this.prevUp = false;
    this.input = { mx: 0, my: 0, held: {}, pressed: {}, up: false };
    this.newGame();
    this.hasSave = this.load();
    this.scene = new TitleScene(this);
  }

  newGame() {
    this.party = {};
    for (const id of this.roster) { const c = this.data.characters[id]; this.party[id] = { hp: c.hp, max: c.hp, captured: false, ammo: 0 }; }
    this.active = this.roster[0];
    this.flags = {}; this.broken = {}; this.score = 0; this.mapState = null;
  }

  step(raw) {
    const b = raw.b || {}, pressed = {};
    for (const k of BUTTONS) { pressed[k] = !!b[k] && !this.prev[k]; this.prev[k] = !!b[k]; }
    const mx = Math.sign(raw.mx || 0), my = Math.sign(raw.my || 0);
    const up = my < 0 && !this.prevUp; this.prevUp = my < 0;
    this.input = { mx, my, held: b, pressed, up };
    this.scene.update(this.input);
    this.ticks++;
  }
  render(r) { this.scene.render(r); }

  // --- scenes ---
  toMap(marker, msg) { this.scene = new MapScene(this, marker, msg); this.save(); }
  enterArea(id, door) { this.scene = new AreaScene(this, id, door); }
  openStatus() { this.scene = new StatusScene(this, this.scene); }
  gameOver() { this.scene = new GameOverScene(this); }
  win() { this.scene = new WinScene(this); }

  // --- party ---
  nextAvailable() {
    const i = this.roster.indexOf(this.active);
    for (let k = 1; k < this.roster.length; k++) { const id = this.roster[(i + k) % this.roster.length]; if (!this.party[id].captured) return id; }
    return null;
  }
  captives() { return this.roster.filter(id => this.party[id].captured); }
  // The one place health comes off. 'ok', 'captured' (someone else took over) or 'over' (nobody left).
  hurtActive(dmg) {
    const m = this.party[this.active];
    m.hp -= dmg;
    if (m.hp > 0) return 'ok';
    m.hp = 0; m.captured = true;
    const next = this.nextAvailable();
    if (!next) return 'over';
    this.active = next;
    return 'captured';
  }
  freeCaptives() {
    const freed = this.captives();
    for (const id of freed) { const m = this.party[id]; m.captured = false; m.hp = Math.ceil(m.max / 2); }
    return freed;
  }
  restoreParty() {
    for (const id of this.roster) Object.assign(this.party[id], { hp: this.party[id].max, captured: false });
    this.active = this.roster[0];
  }

  // --- save: written every time the map comes back ---
  save() {
    if (!this.storage) return;
    try { this.storage.setItem(SAVE_KEY, JSON.stringify({ party: this.party, active: this.active, flags: this.flags, broken: this.broken, score: this.score })); } catch (e) { /* blocked or full: play on */ }
  }
  load() {
    if (!this.storage) return false;
    try {
      const s = JSON.parse(this.storage.getItem(SAVE_KEY) || 'null');
      if (!s || !s.party) return false;
      for (const id of this.roster) if (s.party[id]) Object.assign(this.party[id], s.party[id]);
      if (this.party[s.active] && !this.party[s.active].captured) this.active = s.active;
      if (this.captives().length === this.roster.length) this.restoreParty();
      else if (this.party[this.active].captured) this.active = this.nextAvailable();
      this.flags = s.flags || {}; this.broken = s.broken || {}; this.score = s.score || 0;
      return true;
    } catch (e) { return false; }
  }
  wipe() { this.newGame(); this.hasSave = false; if (this.storage) try { this.storage.removeItem(SAVE_KEY); } catch (e) { /* ignore */ } }
}
