// Keyboard, gamepad and touch, merged into one raw state per tick:
//   { mx, my, b: { jump, light, heavy, grab, talk, swap, start } }
// Edge detection (pressed this tick) happens in Game.step, so tests feed the same shape.
export const BUTTONS = ['jump', 'light', 'heavy', 'grab', 'talk', 'swap', 'start'];

const KEYS = {
  ArrowLeft: 'left', ArrowRight: 'right', ArrowUp: 'up', ArrowDown: 'down',
  KeyA: 'left', KeyD: 'right', KeyW: 'up', KeyS: 'down',
  Space: 'jump', KeyZ: 'light', KeyJ: 'light', KeyX: 'heavy', KeyK: 'heavy',
  KeyC: 'grab', KeyL: 'grab', KeyV: 'talk', KeyI: 'talk',
  ShiftLeft: 'swap', ShiftRight: 'swap', KeyQ: 'swap', Tab: 'swap', Enter: 'start',
};
// Standard gamepad layout: A jump, X light, Y heavy, B grab, LB talk, RB swap, Start.
const PAD = { 0: 'jump', 2: 'light', 3: 'heavy', 1: 'grab', 4: 'talk', 5: 'swap', 9: 'start', 12: 'up', 13: 'down', 14: 'left', 15: 'right' };

export function makeInput(win, touchRoot) {
  const key = {}, touch = {}, stick = { x: 0, y: 0 };
  win.addEventListener('keydown', e => { const k = KEYS[e.code]; if (k) { key[k] = true; e.preventDefault(); } });
  win.addEventListener('keyup', e => { const k = KEYS[e.code]; if (k) { key[k] = false; e.preventDefault(); } });
  win.addEventListener('blur', () => { for (const k in key) key[k] = false; });

  if (touchRoot) {
    const show = () => touchRoot.classList.add('on');
    win.addEventListener('touchstart', show, { once: true, passive: true });
    if (win.matchMedia && win.matchMedia('(pointer: coarse)').matches) show();
    for (const el of touchRoot.querySelectorAll('[data-btn]')) {
      const b = el.dataset.btn;
      const set = v => e => { touch[b] = v; el.classList.toggle('down', v); e.preventDefault(); };
      el.addEventListener('pointerdown', set(true));
      for (const ev of ['pointerup', 'pointercancel', 'pointerleave']) el.addEventListener(ev, set(false));
    }
    const pad = touchRoot.querySelector('[data-stick]');
    if (pad) {
      const nub = pad.querySelector('i');
      const move = e => {
        const r = pad.getBoundingClientRect();
        let x = (e.clientX - r.left) / r.width * 2 - 1, y = (e.clientY - r.top) / r.height * 2 - 1;
        const m = Math.hypot(x, y); if (m > 1) { x /= m; y /= m; }
        stick.x = x; stick.y = y;
        if (nub) nub.style.transform = `translate(${x * 30}%, ${y * 30}%)`;
        e.preventDefault();
      };
      const end = e => { stick.x = stick.y = 0; if (nub) nub.style.transform = ''; e.preventDefault(); };
      pad.addEventListener('pointerdown', e => { pad.setPointerCapture(e.pointerId); move(e); });
      pad.addEventListener('pointermove', e => { if (pad.hasPointerCapture(e.pointerId)) move(e); });
      for (const ev of ['pointerup', 'pointercancel']) pad.addEventListener(ev, end);
    }
  }

  return {
    read() {
      const h = {};
      for (const k in key) if (key[k]) h[k] = true;
      for (const k in touch) if (touch[k]) h[k] = true;
      let ax = 0, ay = 0;
      const pads = win.navigator.getGamepads ? win.navigator.getGamepads() : [];
      for (const gp of pads) {
        if (!gp) continue;
        for (const i in PAD) if (gp.buttons[i] && gp.buttons[i].pressed) h[PAD[i]] = true;
        if (Math.abs(gp.axes[0]) > 0.3) ax = gp.axes[0];
        if (Math.abs(gp.axes[1]) > 0.3) ay = gp.axes[1];
      }
      let mx = (h.right ? 1 : 0) - (h.left ? 1 : 0) || ax || (Math.abs(stick.x) > 0.25 ? stick.x : 0);
      let my = (h.down ? 1 : 0) - (h.up ? 1 : 0) || ay || (Math.abs(stick.y) > 0.25 ? stick.y : 0);
      const b = {};
      for (const k of BUTTONS) b[k] = !!h[k];
      return { mx, my, b };
    },
  };
}
