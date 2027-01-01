// The whole game state, with no DOM in it: the browser and the headless tests
// both drive it through step(raw) and render(r).
import { rng, clamp } from './physics.js';
import { BUTTONS } from './input.js';
import { TitleScene } from './scenes/title.js';
import { MapScene } from './scenes/map.js';
import { StageScene } from './scenes/stage.js';
import { ScoreScene } from './scenes/score.js';

const SAVE_KEY = 'little-china-save-v1';

export class Game {
  constructor({ data, seed = 1, storage = null }) {
    this.data = data;
    this.order = data.order;               // stage ids, in unlock order
    this.roster = Object.keys(data.characters);
    this.rand = rng(seed);
    this.storage = storage;
    this.ticks = 0;
    this.prev = {};
    this.input = { mx: 0, my: 0, held: {}, pressed: {} };
    this.newGame();
    this.hasSave = this.load();
    this.scene = new TitleScene(this);
  }

  newGame() {
    this.party = {};
    for (const id of this.roster) {
      const c = this.data.characters[id];
      this.party[id] = { hp: c.hp, max: c.hp, captured: false, heldIn: null, bluster: 0 };
    }
    this.active = this.roster[0];
    this.cleared = {};
    this.mapState = null;
  }

  step(raw) {
    const b = raw.b || {}, pressed = {};
    for (const k of BUTTONS) { pressed[k] = !!b[k] && !this.prev[k]; this.prev[k] = !!b[k]; }
    const dz = v => (Math.abs(v || 0) < 0.25 ? 0 : clamp(v, -1, 1));
    this.input = { mx: dz(raw.mx), my: dz(raw.my), held: b, pressed };
    this.scene.update(this.input);
    this.ticks++;
  }

  render(r) { this.scene.render(r); }

  // --- scene changes ---
  toMap(doorKey, msg) {
    this.scene = new MapScene(this, doorKey, msg);
    this.save();
  }
  enterStage(id, doorKey) { this.scene = new StageScene(this, id, doorKey); }
  toScore(stage) { this.scene = new ScoreScene(this, stage); }

  // --- party ---
  available() { return this.roster.filter(id => !this.party[id].captured); }
  nextAvailable() {
    const i = this.roster.indexOf(this.active);
    for (let k = 1; k < this.roster.length; k++) {
      const id = this.roster[(i + k) % this.roster.length];
      if (!this.party[id].captured) return id;
    }
    return null;
  }
  restoreParty() {
    for (const id of this.roster) Object.assign(this.party[id], { hp: this.party[id].max, captured: false, heldIn: null, bluster: 0 });
    this.active = this.roster[0];
  }
  healFree() { for (const id of this.available()) this.party[id].hp = this.party[id].max; }

  // --- progression ---
  isUnlocked(id) { const i = this.order.indexOf(id); return i <= 0 || !!this.cleared[this.order[i - 1]]; }
  markCleared(id) { this.cleared[id] = true; }
  // Section 6: held in a cell in the current stage, else the next stage that has one.
  cellStageFor(cur) {
    const n = this.order.length, i = Math.max(0, this.order.indexOf(cur));
    for (let k = 0; k < n; k++) { const id = this.order[(i + k) % n]; if (this.data.stages[id].cell) return id; }
    return null;
  }

  // --- save: written every time the map comes back ---
  save() {
    if (!this.storage) return;
    try { this.storage.setItem(SAVE_KEY, JSON.stringify({ party: this.party, active: this.active, cleared: this.cleared })); } catch (e) { /* storage full or blocked: play on */ }
  }
  load() {
    if (!this.storage) return false;
    try {
      const s = JSON.parse(this.storage.getItem(SAVE_KEY) || 'null');
      if (!s || !s.party) return false;
      for (const id of this.roster) if (s.party[id]) Object.assign(this.party[id], s.party[id]);
      if (this.party[s.active] && !this.party[s.active].captured) this.active = s.active;
      if (!this.available().length) this.restoreParty();
      this.cleared = s.cleared || {};
      return true;
    } catch (e) { return false; }
  }
  wipe() { this.newGame(); this.hasSave = false; if (this.storage) try { this.storage.removeItem(SAVE_KEY); } catch (e) { /* ignore */ } }
}
