// Time, shapes, words and the trackpad of the flat film. film.js puts them in their places.
import '../../line.js';

/* ---- time ---- */
// The song has exactly 130 beats a minute. Everything in the film is counted in its bars and sixteenths.
export const BAR = 240 / 130, SIX = BAR / 16, on = (bar, six = 0) => bar * BAR + six * SIX, stabs = b => [0, 3, 6, 10].map(s => on(b, s));
export const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, mixes = (a, b, t) => a.map((v, i) => mix(v, b[i], t));
// Starts and stops softly.
export const hand = (t, a, b) => { const x = clamp((t - a) / (b - a)); return x * x * x * (x * (6 * x - 15) + 10); };
// Apple's spring without a bounce, and with a small one for things that were thrown. response is in seconds.
export const spring = (t, at, response = .4) => { const x = (t - at) * 2 * Math.PI / response; return x <= 0 ? 0 : 1 - (1 + x) * Math.exp(-x); };
export const toss = (t, at, response = .4, damping = .8) => { const w = 2 * Math.PI / response, x = t - at, d = w * Math.sqrt(1 - damping * damping); return x <= 0 ? 0 : 1 - Math.exp(-damping * w * x) * (Math.cos(d * x) + damping * w / d * Math.sin(d * x)); };
// A softer start, for the trackpad on its way to another place. Settles after about d seconds.
export const glide = (t, at, d = 1) => { const x = (t - at) * 10 / d; return x <= 0 ? 0 : 1 - Math.exp(-x) * (1 + x + x * x / 2 + x * x * x / 6); };
export const fade = (t, a, b, quick = .12) => clamp((t - a) / quick) * (1 - clamp((t - b) / quick));
export const way = (t, first, stops) => stops.reduce((v, [at, to, d], i) => { const from = i ? stops[i - 1][1] : first, p = glide(t, at, d ?? .6); return v.map((x, k) => x + (to[k] - from[k]) * p); }, [...first]);
// Nearly 1 on a hit of the song, then gone.
export const punch = (t, hits, d = .16) => hits.reduce((m, h) => { const x = t - h, a = clamp(x / .04); return x < 0 ? m : Math.max(m, a * a * (3 - 2 * a) * Math.exp(-x / d)); }, 0);

/* ---- pictures ---- */
const wait = [], pictures = {};
export const load = (name, src) => { const im = new Image; im.src = src; pictures[name] = im; wait.push(im.decode().catch(() => { throw new Error('No picture ' + src); })); };
export const pic = name => { const p = pictures[name]; if (!p) throw new Error('Not loaded: ' + name); return p; };
export const loaded = async () => { await Promise.all([...wait, ...[['Int', 'inter-latin-opsz-normal', { weight: '100 900' }], ['News', 'newsreader-latin-opsz-italic', { weight: '200 800', style: 'italic' }]].map(([n, u, o]) => new FontFace(n, `url(../../fonts/${u}.woff2)`, o).load().then(f => document.fonts.add(f)))]); };
const kept = new Map, keep = (key, make) => { if (!kept.has(key)) kept.set(key, make()); return kept.get(key); };
export const paper = (w, h, draw) => { const c = document.createElement('canvas'); c.width = Math.ceil(w); c.height = Math.ceil(h); draw(c.getContext('2d'), c.width, c.height); return c; };
/** An SF Symbol in any colour. `size` is the side of a square with the same area, so that all of them look equally large. */
export function sign(c, name, x, y, size, color = INK, alpha = 1) { if (alpha <= 0) return; const im = keep(name + color, () => { const p = pic(name); return paper(p.naturalWidth, p.naturalHeight, (g, w, h) => { g.drawImage(p, 0, 0); g.globalCompositeOperation = 'source-in'; g.fillStyle = color; g.fillRect(0, 0, w, h); }); }), k = size / Math.sqrt(im.width * im.height), a = c.globalAlpha; c.globalAlpha = a * alpha; c.drawImage(im, x - im.width * k / 2, y - im.height * k / 2, im.width * k, im.height * k); c.globalAlpha = a; }

/* ---- shapes ---- */
export const INK = '#161615', BLUE = '#0a7aff';
// Apple's corner: it starts to bend early, so there is no point where the line suddenly turns.
const BEND = [[1.528665, 0], [1.08849, 0], [.868407, 0], [.631494, .074911], [.372824, .16906], [.16906, .372824], [.074911, .631494], [0, .868407], [0, 1.08849], [0, 1.528665]];
export function shape(c, x, y, w, h, r) {
  const most = Math.min(w, h) / 2 / r, bend = (cx, cy, [ix, iy], [ox, oy], first) => { const p = BEND.map(([a, b]) => [Math.min(a, most) * r, Math.min(b, most) * r]).map(([a, b]) => [cx - ix * a + ox * b, cy - iy * a + oy * b]); first ? c.moveTo(...p[0]) : c.lineTo(...p[0]); for (const i of [1, 4, 7]) c.bezierCurveTo(...p[i], ...p[i + 1], ...p[i + 2]); }, R = [1, 0], L = [-1, 0], U = [0, -1], D = [0, 1];
  c.beginPath(); bend(x + w, y, R, D, true); bend(x + w, y + h, D, L); bend(x, y + h, L, U); bend(x, y, U, R); c.closePath();
}
export const round = (c, x, y, w, h) => { c.beginPath(); c.roundRect(x, y, w, h, Math.min(w, h) / 2); };
// Shadows are drawn at a fixed size in pixels, so they have to know the scale.
let K = 1; export const setScale = k => K = k;
export const shadow = (c, y, blur, color) => { c.shadowColor = color; c.shadowOffsetY = y * K; c.shadowBlur = blur * K; }, plain = c => { c.shadowColor = 'transparent'; c.shadowBlur = c.shadowOffsetY = 0; };
// A thing that lies on the white: a wide soft shadow and a small near one.
export function lay(c, x, y, w, h, r, color, lift = 1) { for (const [dy, b, a] of [[26, 60, .17], [4, 10, .1]]) { shadow(c, dy * lift, b * lift, `rgba(24,28,36,${a})`); shape(c, x, y, w, h, r); c.fillStyle = color; c.fill(); } plain(c); }

/* ---- words ---- */
const styles = (s, size, weight) => s[0] === '*' ? [`italic 420 ${size * 1.1}px News`, -.035 * size * 1.1] : [`${weight} ${size}px Int`, -(size > 90 ? .052 : .034) * size];
export const width = (c, s, size, weight = 620) => { const [f, l] = styles(s, size, weight); return keep([s, size, weight].join('|'), () => { c.save(); c.font = f; c.letterSpacing = l + 'px'; const w = c.measureText(s.replace(/\*/g, '')).width - l; c.restore(); return w; }); };
export function text(c, s, x, y, size, { weight = 620, color = INK, align = 'left', alpha = 1 } = {}) { const [f, l] = styles(s, size, weight), w = width(c, s, size, weight); c.save(); c.globalAlpha *= alpha; c.font = f; c.letterSpacing = l + 'px'; c.fillStyle = color; c.fillText(s.replace(/\*/g, ''), x - (align === 'left' ? 0 : align === 'right' ? w : w / 2), y); c.restore(); return w; }
/** Words from a to b. They rise out of their own line, one after the other, and leave upwards. *word* is set in the italic serif. x is the left side, the middle or the right side; y is a little above the capitals. */
export function say(c, t, line, x, y, size, a, b, { color = INK, weight = 620, align = 'left', step = .06, quick = .42, cut = false } = {}) {
  if (t < a || t > b + .21) return; const list = line.split(' '), gap = size * .235, wide = list.map(s => width(c, s, size, weight)), all = wide.reduce((n, w) => n + w, 0) + gap * (list.length - 1); let at = x - (align === 'left' ? 0 : align === 'right' ? all : all / 2);
  list.forEach((s, i) => { const from = a + i * step, p = spring(t, from, quick), o = cut ? +(t > b) : hand(t, b - .01, b + .2), alpha = clamp((t - from) / .07) * (cut ? 1 - o : 1 - clamp((t - b) / .17)); if (alpha > 0) { c.save(); c.beginPath(); c.rect(at - size * .2, y - size * .18, wide[i] + size * .4, size * 1.4); c.clip(); text(c, s, at, y + size * .867 + ((1 - p) - o) * .85 * size, size, { weight, color, alpha }); c.restore(); } at += wide[i] + gap; });
}

/* ---- the trackpad ---- */
// Where things are on a trackpad that is w wide: the strip along every edge, and the corners between them.
export const SIDE = 1.6, strips = w => { const h = w / SIDE, s = w * .058, g = w * .02; return { h, s, g, r: [w - g - s, g * 2 + s, s, h - 4 * g - 2 * s], l: [g, g * 2 + s, s, h - 4 * g - 2 * s], t: [g * 2 + s, g, w - 4 * g - 2 * s, s], b: [g * 2 + s, h - g - s, w - 4 * g - 2 * s, s], tl: [g + s / 2, g + s / 2], tr: [w - g - s / 2, g + s / 2], bl: [g + s / 2, h - g - s / 2], br: [w - g - s / 2, h - g - s / 2] }; };
// The end of what is filled, in parts of the trackpad's width.
// LOOK is one of the looks in ../../line.js. The glass knob was chosen; film.html?line=mac shows another one.
export const LOOK = new URLSearchParams(location.search).get('line') ?? 'glass', line = globalThis.edgeLine;
export const tip = (k, v) => line.where(LOOK, strips(1)[k], v);
export function surface(c, x, y, w, h, r, alpha = 1) {
  c.save(); c.globalAlpha *= alpha; lay(c, x, y, w, h, r, '#d9dadd', clamp(w / 900, .4, 1.1));
  shape(c, x, y, w, h, r); c.save(); c.clip(); c.drawImage(pic('trackpad'), x, y, w, h); const g = c.createLinearGradient(x, y, x + w * .35, y + h); g.addColorStop(0, 'rgba(255,255,255,.5)'); g.addColorStop(.55, 'rgba(255,255,255,.12)'); g.addColorStop(1, 'rgba(255,255,255,0)'); c.fillStyle = g; c.fillRect(x, y, w, h);
  // The bright bevel of the glass, inside the thin dark gap around it.
  shape(c, x, y, w, h, r); c.lineWidth = Math.max(3, w * .0072); c.strokeStyle = 'rgba(255,255,255,.75)'; c.stroke(); shape(c, x, y, w, h, r); c.lineWidth = Math.max(2, w * .0034); c.strokeStyle = '#8d9096'; c.stroke(); c.restore(); c.restore();
}
/** state: r l t b = { v, a, mid, ends } how far a slider is (mid: from the middle to both ends; ends: signs for less and more) or { a, keys } for buttons, idle how much the empty edges show, dots = { tl: [alpha, sign] }, touch = [[x, y, alpha, size]] in parts of the width. */
export function trackpad(c, [x, y, w], state = {}, inside) {
  const q = strips(w), L = x - w / 2, T = y - q.h / 2; surface(c, L, T, w, q.h, w * .03);
  c.save(); c.translate(L, T);
  // The four edges and the four corners, only just visible.
  for (const k of 'rltb') line.idle(c, LOOK, q[k], (state.idle ?? 1) * (1 - clamp(state[k]?.keys ? 0 : state[k]?.a ?? 0)) * (state[k]?.keys ? 1 - .75 * clamp(state[k].a) : 1)); for (const k of ['tl', 'tr', 'bl', 'br']) line.corner(c, LOOK, q[k], q.s, state.idle ?? 1);
  // A finger that is on a strip that is being moved.
  const holds = ([x, y]) => [...'rltb'].find(k => { const [a, b, d, e] = q[k]; if (!(state[k]?.a > 0) || state[k].keys) return; const [m, n] = line.where(LOOK, q[k], state[k].v); return Math.hypot(x * w - m, y * w - n) < q.s * .9; }), press = k => Math.max(0, ...(state.touch ?? []).filter(m => holds(m) === k).map(m => m[2]));
  for (const k of 'rltb') { const b = state[k], named = (n, ...a) => sign(c, 'line/' + n, ...a); if (!b || !(b.a > 0)) continue; if (b.keys) line.buttons(c, LOOK, q[k], b.keys, named, b.a); else line.draw(c, LOOK, q[k], { v: b.v, mid: b.mid, alpha: b.a, press: press(k), inner: k === 'r' ? -1 : 1, ends: b.ends, sign: named, k: K }); }
  for (const k in state.dots ?? {}) { const [a, n, k2 = .5] = state.dots[k]; if (a <= 0) continue; const [dx, dy] = q[k]; c.save(); c.globalAlpha *= clamp(a); c.beginPath(); c.arc(dx, dy, q.s / 2 * mix(.7, 1, clamp(a)), 0, 7); c.fillStyle = BLUE; c.fill(); if (n) sign(c, n, dx, dy, q.s * k2, '#ffffff'); c.restore(); }
  inside?.(c, w, q.h);
  // A finger that taps or swipes. On a slider, the knob is the finger.
  for (const m of state.touch ?? []) { const [tx, ty, a, size = .088] = m; if (a > 0 && !holds(m)) line.touch(c, tx * w, ty * w, w * size / 2 * mix(1.35, 1, a), a, K); }
  c.restore();
}
// Rings that spread from a tap.
export function rings(c, x, y, t, taps, far, color = '10,122,255', wide = 5, d = .6) { for (const h of taps) { const p = clamp((t - h) / d); if (p <= 0 || p >= 1) continue; const e = 1 - (1 - p) ** 3; c.beginPath(); c.arc(x, y, mix(far * .1, far, e), 0, 7); c.lineWidth = mix(wide, .6, p); c.strokeStyle = `rgba(${color},${(1 - p) ** 1.4 * .85})`; c.stroke(); } }

/* ---- windows ---- */
/** A Mac window with the top left of its picture. k is the size of its content. */
export function pane(c, name, x, y, w, h, k = .5, { r = 14, lift = .8, light = 0 } = {}) {
  lay(c, x, y, w, h, r, '#ffffff', lift); const p = pic(name), s = p.naturalWidth / 1600; c.save(); shape(c, x, y, w, h, r); c.clip(); c.drawImage(p, 0, 0, w / k * s, h / k * s, x, y, w, h); if (light) { c.fillStyle = `rgba(255,255,255,${light})`; c.fillRect(x, y, w, h); } c.restore(); shape(c, x, y, w, h, r); c.lineWidth = 1; c.strokeStyle = 'rgba(0,0,0,.16)'; c.stroke();
}
/** A photo that fills its place. */
export function photo(c, name, x, y, w, h, r, { lift = .9, at = [.5, .5], dark = 0 } = {}) { const p = pic(name), k = Math.max(w / p.naturalWidth, h / p.naturalHeight), sw = w / k, sh = h / k; if (lift) lay(c, x, y, w, h, r, '#c8ccd2', lift); c.save(); shape(c, x, y, w, h, r); c.clip(); c.drawImage(p, (p.naturalWidth - sw) * at[0], (p.naturalHeight - sh) * at[1], sw, sh, x, y, w, h); if (dark) { c.fillStyle = `rgba(4,6,12,${dark})`; c.fillRect(x, y, w, h); } c.restore(); }
export function arrow(c, x, y, size, alpha = 1, press = 0) { if (alpha <= 0) return; const p = keep('arrow', () => new Path2D('M1 1v14.2l3.3-3.1 2.2 5.1 2.5-1.1-2.2-5h4.7z')); c.save(); c.globalAlpha *= alpha; c.translate(x, y); c.scale(size / 18 * (1 - .12 * press), size / 18 * (1 - .12 * press)); c.translate(-1, -1); shadow(c, 3, 8, 'rgba(0,0,0,.35)'); c.lineJoin = 'round'; c.lineWidth = 2.4; c.strokeStyle = '#fff'; c.stroke(p); plain(c); c.fillStyle = '#000'; c.fill(p); c.restore(); }
// The icon in the menu bar, from the closed panel (0) to the open one (1).
const ease = (v, a, b) => { const x = clamp((v - a) / (b - a)); return x * x * (3 - 2 * x); };
export function glyph(c, progress, x, y, size, color = INK) {
  const im = keep('glyph' + Math.round(progress * 200), () => paper(720, 720, c => { const move = ease(progress, .1, 1), to = (a, b) => a + (b - a) * move; c.scale(40, 40); c.fillStyle = c.strokeStyle = color;
    const pad = [1, to(6, 3), to(12.5, 16), to(9.5, 12)], radius = to(2.5, 3.75), p2 = new Path2D, add = (...a) => { const q = { beginPath() {}, moveTo: (...v) => p2.moveTo(...v), lineTo: (...v) => p2.lineTo(...v), bezierCurveTo: (...v) => p2.bezierCurveTo(...v), closePath: () => p2.closePath() }; shape(q, ...a); }; add(...pad, radius); let hole = [pad[0] + 1.5, pad[1] + 1.5, pad[2] - 3, pad[3] - 3]; hole = [hole[0] + hole[2] * (1 - move), hole[1], hole[2] * move, hole[3]]; if (move > 0) add(...hole, Math.min(radius - 1.5, hole[2] / 2)); c.fill(p2, 'evenodd');
    const left = to(7, 8.8), right = to(16, 12.875), top = to(3.5, 4), bottom = to(12.25, 10.875), r = to(5, 2), p = BEND.map(([a, b]) => [right - a * r, top + b * r]), arm = p[0][0] - left + 2.62074 * r, all = arm + bottom - p[9][1], cut = ease(progress, 0, .75) * arm;
    c.globalCompositeOperation = 'xor'; c.lineWidth = to(2, 2.75); c.lineCap = 'round'; c.setLineDash([all, all * 3]); c.lineDashOffset = -cut; c.beginPath(); c.moveTo(left, top); c.lineTo(...p[0]); for (const i of [1, 4, 7]) c.bezierCurveTo(...p[i], ...p[i + 1], ...p[i + 2]); c.lineTo(right, bottom); c.stroke(); })); c.drawImage(im, x - size / 2, y - size / 2, size, size);
}
export const once = keep;
