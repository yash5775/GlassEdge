// Things that stand in more than one scene: the MacBook and what is on its screen.
import { T, Slab, solid, face, unlit, tex, paint, pane, lay, bar } from './engine.js';

const M = '../../';
export const pics = Object.fromEntries(['notes', 'photos', 'music', 'calendar', 'safari'].map(n => [n, tex(`art/${n}.webp`)]));
export const walls = { desert: tex(M + 'photos/farland/hero-wide.jpg'), reef: tex(M + 'photos/shoal/hero-wide.jpg') };
export const photo = n => tex(`${M}photos/${n}.jpg`);
export const signs = {}, sign = (n, c = 'k') => signs[n + c] ??= tex(`${M}sym/${n}-${c}.png`);
export const lie = m => { m.rotation.x = -Math.PI / 2; return m; };

/* ---- a Mac desktop, 16 x 10 units, one unit is 100 points ---- */
export const SHOWN = [16, 10.4];
export function menubar(w = 16, h = .34) {
  const map = paint(3200, 68, (c, W, H) => { c.fillStyle = 'rgba(0,0,0,.2)'; c.fillRect(0, 0, W, H); c.fillStyle = '#fff'; c.textBaseline = 'middle'; c.letterSpacing = '-.6px'; let x = 96; c.font = '700 29px Int'; c.fillText('Finder', x, H / 2 + 1); x += 132; c.font = '500 29px Int'; for (const s of ['File', 'Edit', 'View', 'Go', 'Window', 'Help']) { c.fillText(s, x, H / 2 + 1); x += c.measureText(s).width + 40; } c.textAlign = 'right'; c.fillText('Sun 27 Dec  9:41', W - 32, H / 2 + 1); });
  const g = new T.Group, m = new T.Mesh(new T.PlaneGeometry(w, h), unlit(map)); g.add(m);
  const put = (n, x, s) => { const p = new T.Mesh(new T.PlaneGeometry(1, 1), unlit(sign(n, 'w'))); p.position.set(x - w / 2, 0, .002); p.scale.set(...s, 1); g.add(p); return p; };
  put('apple.logo', .3, [.125, .16]); put('wifi', w - 1.78, [.19, .14]); put('switch.2', w - 2.12, [.16, .15]); return g;
}
export function desktop(wall, { notch = false, size = SHOWN } = {}) {
  const g = new T.Group, [w, h] = size, map = walls[wall].clone(), a = 2440 / 1200, want = w / h; map.repeat.set(want / a, 1); map.offset.set((1 - want / a) * (wall === 'reef' ? .5 : .72), 0); map.needsUpdate = true;
  const back = new T.Mesh(new T.PlaneGeometry(w, h), face(map)); g.add(back); const shade = new T.Mesh(new T.PlaneGeometry(w, h), new T.ShadowMaterial({ opacity: .34 })); shade.position.z = .004; shade.receiveShadow = true; g.add(shade);
  const inside = new T.Group; inside.position.set(-w / 2, h / 2, 0); g.add(inside); const top = menubar(w); top.position.set(0, h / 2 - .17, .012); g.add(top);
  if (notch) { const n = new Slab(1.5, .5, .01, .1, face(null, { color: '#050506' })); n.position.set(0, h / 2 - .06, .016); n.castShadow = false; g.add(n); }
  const list = {}; const add = (name, x, y, ww, hh, z = .2) => { const p = pane(pics[name], ww, hh, SHOWN, { d: .1, r: .22 }); inside.add(p); list[name] = p; lay(p, x, y, ww, hh, z); return p; };
  return Object.assign(g, { back, map, inside, top, list, add });
}

/* ---- the MacBook. Its deck lies in y = 0, x to the right, z to whoever sits in front of it ---- */
export const KEY = 1.9, KEYS = { y: 3.75, w: 14.5 * KEY, h: 6 * KEY };
const ROWS = [[['esc', 1.5], ...['F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8', 'F9', 'F10', 'F11', 'F12', ''].map(s => [s, 1])], [...'`1234567890-='].map(s => [s, 1]).concat([['delete', 1.5]]), [['tab', 1.5], ...[...'QWERTYUIOP[]\\'].map(s => [s, 1])], [['caps lock', 1.75], ...[...'ASDFGHJKL;\''].map(s => [s, 1]), ['return', 1.75]], [['shift', 2.25], ...[...'ZXCVBNM,./'].map(s => [s, 1]), ['shift', 2.25]], [['fn', 1], ['control', 1], ['option', 1], ['command', 1.25], ['', 5], ['command', 1.25], ['option', 1], ['◀', 1], ['▲▼', 1], ['▶', 1]]];
export function keyboard({ cap = '#101114', dim = .34 } = {}) {
  const g = new T.Group, body = solid(cap, .55, { envMapIntensity: .16 }), shapes = {}, spots = [];
  ROWS.forEach((row, j) => { let x = -KEYS.w / 2; for (const [s, u] of row) { const w = u * KEY - .26, h = KEY - .26, cx = x + u * KEY / 2, cy = KEYS.h / 2 - (j + .5) * KEY; const geo = shapes[u] ??= new Slab(w, h, .16, .2, body, body, { rim: .05 }).geometry, k = new T.Mesh(geo, [body, body]); k.castShadow = k.receiveShadow = true; k.position.set(cx, cy, .2); g.add(k); spots.push({ s, u, x: cx, y: cy, w, h, k }); x += u * KEY; } });
  const PX = 100, W = KEYS.w * PX, H = KEYS.h * PX, at = p => [(p.x + KEYS.w / 2) * PX, (KEYS.h / 2 - p.y) * PX];
  const draw = c => { c.fillStyle = '#fff'; c.textBaseline = 'middle'; spots.forEach((p, i) => { const [x, y] = at(p); if (!p.s) return; if (p.s.length > 2 || p.s === 'fn' || p.s === '▲▼') { if (p.s === '▲▼') { c.font = '500 30px Int'; c.textAlign = 'center'; c.fillText('▲', x, y - 34); c.fillText('▼', x, y + 34); return; } if (p.s[0] === 'F') { c.font = '500 34px Int'; c.textAlign = 'center'; c.fillText(p.s, x, y + 2); return; } const right = p.x > 5.5; c.font = '460 31px Int'; c.letterSpacing = '-.6px'; c.textAlign = right ? 'right' : 'left'; c.fillText(p.s, x + (right ? 1 : -1) * (p.w * PX / 2 - 20), y + p.h * PX / 2 - 30); c.letterSpacing = '0px'; } else { c.font = '430 62px Int'; c.textAlign = 'center'; c.fillText(p.s, x, y + 4); } }); };
  const legend = paint(W, H, draw), halo = paint(W / 2, H / 2, c => { c.scale(.5, .5); c.filter = 'blur(9px)'; c.fillStyle = '#fff'; for (const p of spots) { const [x, y] = at(p), w = p.w * PX + 14, h = p.h * PX + 14; c.beginPath(); c.roundRect(x - w / 2, y - h / 2, w, h, 26); c.fill(); } });
  // The light under the keys. It can come on from left to right.
  const u = { map: { value: legend }, halo: { value: halo }, level: { value: 0 }, edge: { value: 99 }, soft: { value: 3 }, dim: { value: dim }, tint: { value: new T.Color('#fff4e2') }, wide: { value: KEYS.w } };
  const light = (frag, z) => { const m = new T.Mesh(new T.PlaneGeometry(KEYS.w, KEYS.h), new T.ShaderMaterial({ uniforms: u, transparent: true, depthWrite: false, vertexShader: 'varying vec2 v;void main(){v=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: `varying vec2 v;uniform sampler2D map,halo;uniform float level,edge,soft,dim,wide;uniform vec3 tint;void main(){float x=(v.x-.5)*wide,on=level*(1.-smoothstep(edge-soft,edge,x));${frag}}` })); m.position.z = z; g.add(m); return m; };
  light('float a=texture2D(map,v).a;gl_FragColor=vec4(mix(vec3(.86),tint*2.6,on),a*mix(dim,1.,on));', .212);
  const h2 = light('float a=texture2D(halo,v).a;gl_FragColor=vec4(tint*1.5*on*a,0.);', .02); h2.material.blending = T.CustomBlending; h2.material.blendSrc = T.OneFactor; h2.material.blendDst = T.OneFactor;
  return Object.assign(g, { spots, light: (level, edge = 99, soft = 3) => { u.level.value = level; u.edge.value = edge; u.soft.value = soft; } });
}
export function macbook({ wall = 'desert', color = '#aeb2b9', open = 108, screen = true, cap } = {}) {
  const g = new T.Group, metal = solid(color, .38, { metalness: .9, envMapIntensity: .95 }), top = lie(new T.Group); g.add(top);
  top.add(new Slab(30.4, 21.6, .85, 1.15, metal, metal, { rim: .12 }));
  const well = new Slab(KEYS.w + .34, KEYS.h + .34, .02, .5, solid('#0b0c0e', .7)); well.position.set(0, KEYS.y, .012); well.castShadow = false; top.add(well);
  const keys = keyboard({ cap }); keys.position.set(0, KEYS.y, .01); top.add(keys);
  const pw = 13, ph = 8, py = -6.3, gap = new Slab(pw + .07, ph + .07, .01, .62, solid('#54575c', .8)); gap.position.set(0, py, .006); gap.castShadow = false; top.add(gap);
  const pad = new Slab(pw, ph, .01, .6, solid('#b9bdc4', .3, { metalness: .8, envMapIntensity: .95 })); pad.position.set(0, py, .012); pad.castShadow = false; top.add(pad);
  // The four edges, drawn on the trackpad.
  const edges = new T.Group; edges.position.set(0, py, .03); top.add(edges); const b = .66, i = .3, len = 1.5, o = { ta: 0, shine: 1 }, bars = { r: bar(b, ph - len * 2, o), t: bar(pw - len * 2, b, o), l: bar(b, ph - len * 2, o), b: bar(pw - len * 2, b, o) };
  bars.r.position.x = pw / 2 - i - b / 2; bars.l.position.x = -bars.r.position.x; bars.t.position.y = ph / 2 - i - b / 2; bars.b.position.y = -bars.t.position.y; Object.values(bars).forEach(m => edges.add(m));
  const lid = new T.Group; lid.position.set(0, .05, -10.7); lid.rotation.x = -(open - 90) * Math.PI / 180; g.add(lid); let desk = null;
  if (screen) { const back = new Slab(30.4, 20.9, .42, 1.15, solid('#060607', .22, { envMapIntensity: .5 }), metal, { rim: .05 }); back.position.set(0, 10.55, 0); lid.add(back); desk = desktop(wall, { notch: true }); desk.scale.setScalar(29.5 / 16); desk.position.set(0, 10.85, .02); lid.add(desk); }
  return Object.assign(g, { top, keys, pad, bars, edges, lid, desk, PADY: 6.3 });
}

/* ---- the icon in the menu bar, drawn as the app draws it (App/Panel/MenuBarGlyph.swift). 0 is normal, 1 is while the panel is open ---- */
const BEND = [[1.528665, 0], [1.08849, 0], [.868407, 0], [.631494, .074911], [.372824, .16906], [.16906, .372824], [.074911, .631494], [0, .868407], [0, 1.08849], [0, 1.528665]];
const ease = (v, a, b) => { const x = Math.min(1, Math.max(0, (v - a) / (b - a))); return x * x * (3 - 2 * x); };
function round(c, x, y, w, h, r) { const most = Math.min(w, h) / 2 / r, bend = (cx, cy, [ix, iy], [ox, oy], first) => { const p = BEND.map(([a, b]) => [Math.min(a, most) * r, Math.min(b, most) * r]).map(([a, b]) => [cx - ix * a + ox * b, cy - iy * a + oy * b]); first ? c.moveTo(...p[0]) : c.lineTo(...p[0]); for (const i of [1, 4, 7]) c.bezierCurveTo(...p[i], ...p[i + 1], ...p[i + 2]); }, R = [1, 0], L = [-1, 0], U = [0, -1], D = [0, 1]; bend(x + w, y, R, D, true); bend(x + w, y + h, D, L); bend(x, y + h, L, U); bend(x, y, U, R); c.closePath(); }
export function glyph(c, progress, size, color = '#161615') {
  const move = ease(progress, .1, 1), to = (a, b) => a + (b - a) * move; c.save(); c.clearRect(0, 0, size, size); c.scale(size / 18, size / 18); c.fillStyle = c.strokeStyle = color; c.beginPath();
  const pad = [1, to(6, 3), to(12.5, 16), to(9.5, 12)], radius = to(2.5, 3.75); round(c, ...pad, radius); let hole = [pad[0] + 1.5, pad[1] + 1.5, pad[2] - 3, pad[3] - 3]; hole = [hole[0] + hole[2] * (1 - move), hole[1], hole[2] * move, hole[3]]; if (move > 0) round(c, ...hole, Math.min(radius - 1.5, hole[2] / 2)); c.fill('evenodd');
  const left = to(7, 8.8), right = to(16, 12.875), top = to(3.5, 4), bottom = to(12.25, 10.875), r = to(5, 2), p = BEND.map(([a, b]) => [right - a * r, top + b * r]), arm = p[0][0] - left + 2.62074 * r, all = arm + bottom - p[9][1], cut = ease(progress, 0, .75) * arm;
  c.globalCompositeOperation = 'xor'; c.lineWidth = to(2, 2.75); c.lineCap = 'round'; c.setLineDash([all, all * 3]); c.lineDashOffset = -cut; c.beginPath(); c.moveTo(left, top); c.lineTo(...p[0]); for (const i of [1, 4, 7]) c.bezierCurveTo(...p[i], ...p[i + 1], ...p[i + 2]); c.lineTo(right, bottom); c.stroke(); c.restore();
}
