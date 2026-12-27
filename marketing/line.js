// The line on an edge of the trackpad, in six Apple looks. The film and the pictures draw it with this; website/lib/edge-line.ts is the glass look for the web page.
// A plain script, so that strip.html can use it too; tools.js imports it for its effect.
(() => {
  const BLUE = '#0a7aff', clamp = x => Math.min(1, Math.max(0, x)), mix = (a, b, t) => a + (b - a) * t;
  // knob: how long and how thick, in parts of the strip. line: how thick. ends: small pictures for less and more. dots: marks beside the line.
  // On a dark trackpad everything that is gray gets light.
  const LIGHT = { idle: [22, 30, 44, .085], soft: [22, 30, 44, .05], track: 'rgba(30,38,54,.17)', dots: 'rgba(40,46,60,.5)', sign: '#6d7078', glass: '#e9ebef', shine: 1, edge: 'rgba(20,26,40,.2)' }, DARK = { idle: [255, 255, 255, .11], soft: [255, 255, 255, .07], track: 'rgba(255,255,255,.2)', dots: 'rgba(255,255,255,.4)', sign: '#b4b7bd', glass: '#4b4e54', shine: .5, edge: 'rgba(0,0,0,.5)' };
  let P = LIGHT;
  const gray = ([r, g, b, o], a) => `rgba(${r},${g},${b},${o * a})`;
  const LOOKS = {
    mac: { knob: [.92, .74], line: .27, ends: true, dots: 7 },
    clean: { knob: [.78, .78], line: .17 },
    glass: { knob: [.86, .62], line: .21, glass: true },
    control: { bar: true },
    slim: { line: .22, grow: .5 },
    capsule: { knob: [.7, .54], line: .18, ends: true, shell: true },
  };
  const parts = ([x, y, w, h]) => { const tall = h > w, s = Math.min(w, h), long = Math.max(w, h); return { tall, s, long, at: (u, n = 0) => tall ? [x + w / 2 - n, y + h - u] : [x + u, y + h / 2 + n] }; };
  // The line runs from a to b. With pictures at its ends it is a little shorter.
  const run = (L, s, long) => { const m = L.bar || L.grow ? 0 : L.ends ? s * 1.02 : s * .12; return [m, long - m]; };
  const spot = (L, s, long, v) => { const [a, b] = run(L, s, long), k = L.knob ? L.knob[0] * s / 2 : L.bar ? s * .5 : s * .11; return mix(a + k, b - k, v); };
  /** Where the finger is for a value from 0 to 1. n is the side towards the middle of the trackpad: 1 or -1. */
  const where = (look, box, v) => { const p = parts(box); return p.at(spot(LOOKS[look], p.s, p.long, v)); };
  // A capsule along the strip, from u0 to u1.
  const cap = (c, p, u0, u1, t) => { const [x0, y0] = p.at(u0), [x1, y1] = p.at(u1); c.beginPath(); p.tall ? c.roundRect(x0 - t / 2, y1, t, y0 - y1, Math.min(t, y0 - y1) / 2) : c.roundRect(x0, y0 - t / 2, x1 - x0, t, Math.min(t, x1 - x0) / 2); };
  const shade = (c, k, y, blur, color) => { c.shadowColor = color; c.shadowOffsetY = y * k; c.shadowBlur = blur * k; }, flat = c => { c.shadowColor = 'transparent'; c.shadowBlur = c.shadowOffsetY = 0; };

  /** An edge that nobody touches. */
  const idle = (c, look, box, a = 1) => { const L = LOOKS[look], p = parts(box), [u0, u1] = run({ ...L, ends: false }, p.s, p.long); if (a <= 0) return; cap(c, p, u0, u1, L.bar || L.shell ? p.s : p.s * (L.line ?? .2)); c.fillStyle = gray(L.bar || L.shell ? P.soft : P.idle, a); c.fill(); };
  /**
   * The edge that is being moved. v: 0 to 1. press: how much the finger is down. mid: from the middle to both ends.
   * inner: on which side of the line the dots are. sign(name, x, y, size, color) draws an SF Symbol, ends are the names for less and more.
   * k: pixels to a unit, because shadows do not follow the scale of a canvas.
   */
  const draw = (c, look, box, { v, press = 1, mid = false, inner = 1, ends = [], sign, k = 1, alpha = 1 }) => {
    const L = LOOKS[look], p = parts(box), { s, long } = p, [u0, u1] = run(L, s, long), u = spot(L, s, long, v); if (alpha <= 0) return; c.save(); c.globalAlpha *= alpha;
    const thick = s * (L.line ?? 1) * (L.grow ? mix(1, L.grow / L.line, press) : 1), fill = mid ? [mix(long / 2, u0, v), mix(long / 2, u1, v)] : [u0, L.knob ? u : mix(u0 + thick, u1, v)];
    if (L.bar) {
      // Control Center: the whole strip is the slider, white is how full it is.
      cap(c, p, u0, u1, s); c.fillStyle = 'rgba(84,90,102,.3)'; c.fill(); c.save(); c.clip(); shade(c, k, 0, s * .12, 'rgba(20,26,40,.35)'); const top = mid ? fill[1] : mix(u0 + s, u1, v); cap(c, p, mid ? fill[0] : u0, top, s); c.fillStyle = '#fff'; c.fill(); flat(c); c.restore(); if (ends[1] && sign) sign(ends[2] ?? ends[1], ...p.at(s * .52), s * .44, BLUE); c.restore(); return;
    }
    if (L.shell) { shade(c, k, s * .1, s * .34, 'rgba(20,26,40,.26)'); cap(c, p, 0, long, s); c.fillStyle = 'rgba(252,252,254,.96)'; c.fill(); flat(c); c.lineWidth = Math.max(.75, s * .014); c.strokeStyle = 'rgba(30,36,50,.13)'; c.stroke(); }
    // Without a knob, a soft halo at the end of the line is the finger.
    if (L.grow && press > 0 && !mid) { const [x, y] = p.at(u), R = s * .95, g = c.createRadialGradient(x, y, 0, x, y, R); g.addColorStop(0, `rgba(10,122,255,${.3 * press})`); g.addColorStop(.55, `rgba(10,122,255,${.2 * press})`); g.addColorStop(1, 'rgba(10,122,255,0)'); c.fillStyle = g; c.fillRect(x - R, y - R, 2 * R, 2 * R); }
    cap(c, p, u0, u1, thick); c.fillStyle = P.track; c.fill();
    if (v > 0 || L.knob) { c.save(); c.clip(); cap(c, p, fill[0], fill[1], thick); c.fillStyle = BLUE; c.fill(); c.restore(); }
    if (L.dots) { const [a, b] = [spot(L, s, long, 0), spot(L, s, long, 1)]; c.fillStyle = P.dots; for (let i = 0; i < L.dots; i++) { const [x, y] = p.at(mix(a, b, i / (L.dots - 1)), inner * s * .38); c.beginPath(); c.arc(x, y, s * .042, 0, 7); c.fill(); } }
    if (L.ends && sign) { ends[0] && sign(ends[0], ...p.at(s * .46), s * (L.shell ? .32 : .4), P.sign); ends[1] && sign(ends[1], ...p.at(long - s * .46), s * (L.shell ? .44 : .55), P.sign); }
    if (L.knob && !mid) {
      const g = L.glass ? press : 0, big = L.glass ? mix(1, 1.5, press) : mix(1, 1.05, press), a = L.knob[0] * s * big, b = L.knob[1] * s * big;
      if (g < 1) { c.save(); c.globalAlpha *= 1 - g; shade(c, k, s * .05, s * .2, 'rgba(16,22,36,.36)'); cap(c, p, u - a / 2, u + a / 2, b); c.fillStyle = '#fff'; c.fill(); flat(c); c.lineWidth = Math.max(.6, s * .012); c.strokeStyle = 'rgba(20,26,40,.13)'; c.stroke(); c.restore(); }
      if (g > 0) {
        // Clear glass: the line under it looks larger, the rim catches the light.
        c.save(); c.globalAlpha *= g; shade(c, k, s * .1, s * .34, 'rgba(16,22,36,.34)'); cap(c, p, u - a / 2, u + a / 2, b); c.fillStyle = P.glass; c.fill(); flat(c); c.save(); c.clip();
        const t2 = thick * 1.7; cap(c, p, u - a, u + a, t2); c.fillStyle = P.track; c.fill(); cap(c, p, u - a, u + t2 * .5, t2); c.fillStyle = BLUE; c.fill();
        const [lx, ly] = p.at(u), light = c.createLinearGradient(lx - b * .5, ly - b * .6, lx + b * .5, ly + b * .6); light.addColorStop(0, `rgba(255,255,255,${.9 * P.shine})`); light.addColorStop(.26, 'rgba(255,255,255,0)'); light.addColorStop(.78, 'rgba(255,255,255,0)'); light.addColorStop(1, `rgba(255,255,255,${.7 * P.shine})`); cap(c, p, u - a / 2, u + a / 2, b); c.fillStyle = light; c.fill();
        c.lineWidth = s * .09; c.strokeStyle = `rgba(255,255,255,${.9 * P.shine})`; c.stroke(); c.restore(); cap(c, p, u - a / 2, u + a / 2, b); c.lineWidth = Math.max(.6, s * .013); c.strokeStyle = P.edge; c.stroke(); c.restore();
      }
    }
    c.restore();
  };
  /** A corner that nobody touches: smaller next to a thin line. */
  const corner = (c, look, [x, y], s, a = 1) => { const thick = LOOKS[look].bar || LOOKS[look].shell; c.beginPath(); c.arc(x, y, s * (thick ? .5 : .3), 0, 7); c.fillStyle = gray(thick ? P.soft : P.idle, a); c.fill(); };
  /** A finger that taps or swipes: a round of the same clear glass. */
  const touch = (c, x, y, r, a = 1, k = 1) => { if (a <= 0) return; const round = q => { c.beginPath(); c.arc(x, y, q, 0, 7); }; c.save(); c.globalAlpha *= a; round(r); c.save(); c.beginPath(); c.rect(x - r * 3, y - r * 3, r * 6, r * 6); c.moveTo(x + r, y); c.arc(x, y, r, 0, 2 * Math.PI, true); c.clip(); shade(c, k, r * .16, r * .55, 'rgba(16,22,36,.42)'); round(r); c.fillStyle = '#fff'; c.fill(); flat(c); c.restore();
    const g = c.createLinearGradient(x - r * .7, y - r * .8, x + r * .7, y + r * .8); g.addColorStop(0, 'rgba(255,255,255,.8)'); g.addColorStop(.3, 'rgba(255,255,255,.3)'); g.addColorStop(.74, 'rgba(255,255,255,.26)'); g.addColorStop(1, 'rgba(255,255,255,.62)'); round(r); c.fillStyle = g; c.fill(); round(r * .955); c.lineWidth = r * .09; c.strokeStyle = 'rgba(255,255,255,.92)'; c.stroke(); round(r); c.lineWidth = Math.max(.7, r * .022); c.strokeStyle = 'rgba(20,26,40,.26)'; c.stroke(); c.restore(); };
  /** The strip as buttons, for taps: list = [[name, 0 to 1, how much it is pressed]]. */
  const buttons = (c, look, box, list, sign, alpha = 1) => { const p = parts(box); if (alpha <= 0) return; c.save(); c.globalAlpha *= alpha; for (const [n, v, on] of list) { const at = p.at(mix(p.s * .5, p.long - p.s * .5, v)); sign(n, ...at, p.s * .5, P.sign); if (on > 0) { const a = c.globalAlpha; c.globalAlpha = a * on; sign(n, ...at, p.s * .5, BLUE); c.globalAlpha = a; } } c.restore(); };
  globalThis.edgeLine = { LOOKS, idle, corner, draw, where, touch, buttons, dark: on => { P = on ? DARK : LIGHT; } };
})();
