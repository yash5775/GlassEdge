// The camera, the light and the building blocks of the film. film.js puts them on stage.
import * as T from './three.module.min.js';
export { T };

/* ---- time ---- */
// The song has exactly 130 beats a minute. Everything in the film is counted in its bars and sixteenths.
export const BAR = 240 / 130, SIX = BAR / 16, on = (bar, six = 0) => bar * BAR + six * SIX;
export const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, mixes = (a, b, t) => a.map((v, i) => mix(v, b[i], t));
// Starts and stops softly.
export const hand = (t, a, b) => { const x = clamp((t - a) / (b - a)); return x * x * x * (x * (6 * x - 15) + 10); };
// Apple's spring without a bounce. response is in seconds.
export const spring = (t, at, response = .4) => { const x = (t - at) * 2 * Math.PI / response; return x <= 0 ? 0 : 1 - (1 + x) * Math.exp(-x); };
// With a small bounce, for things that were thrown.
export const toss = (t, at, response = .4, damping = .72) => { const w = 2 * Math.PI / response, x = t - at, d = w * Math.sqrt(1 - damping * damping); return x <= 0 ? 0 : 1 - Math.exp(-damping * w * x) * (Math.cos(d * x) + damping * w / d * Math.sin(d * x)); };
// For the camera: a softer start. Settles after about d seconds.
export const glide = (t, at, d = 1) => { const x = (t - at) * 10 / d; return x <= 0 ? 0 : 1 - Math.exp(-x) * (1 + x + x * x / 2 + x * x * x / 6); };
export const fade = (t, a, b, quick = .12) => clamp((t - a) / quick) * (1 - clamp((t - b) / quick));
// Values on a way through several places. Every new place adds its own motion, so nothing jumps.
export const way = (t, first, stops, d = 1) => stops.reduce((v, [at, to, own], i) => { const from = i ? stops[i - 1][1] : first, p = glide(t, at, own ?? d); return v.map((x, k) => x + (to[k] - from[k]) * p); }, [...first]);
// Nearly 1 on a hit of the song, then gone. It takes two pictures to get there: a jump would show everything twice.
export const punch = (t, hits, d = .16) => hits.reduce((m, h) => { const x = t - h, a = clamp(x / .04); return x < 0 ? m : Math.max(m, a * a * (3 - 2 * a) * Math.exp(-x / d)); }, 0);

/* ---- the camera ---- */
export const W = 1920, H = 1080;
const K = +(new URLSearchParams(location.search).get('scale') ?? 1);
const gl = new T.WebGLRenderer({ antialias: false, preserveDrawingBuffer: true, powerPreference: 'high-performance' });
gl.setPixelRatio(1); gl.setSize(W * K, H * K, false); gl.autoClear = false;
gl.shadowMap.enabled = true; gl.shadowMap.type = T.PCFShadowMap;
// Every dot of the picture looks at a shadow from a slightly other place in every sample, so the edge of a shadow is smooth and not made of steps.
{ const k = 'shadowmap_pars_fragment', z = 'shadowCoord.z += shadowBias;', c = T.ShaderChunk[k]; if (!c.includes(z)) throw new Error('No shadow code'); T.ShaderChunk[k] = c.replace(z, z + ' float shq = fract( sin( dot( gl_FragCoord.xy, vec2( 12.9898, 78.233 ) ) + fract( shadowRadius * 100.0 ) * 40.0 ) * 43758.5453 ); shadowCoord.xy += ( vec2( shq, fract( shq * 91.37 ) ) - 0.5 ) * shadowRadius * 1.3 / shadowMapSize;'); }
export const canvas = gl.domElement, renderer = gl;
gl.getContext().getExtension('EXT_float_blend');
const target = (w, h, type = T.HalfFloatType, depth = false) => new T.WebGLRenderTarget(w, h, { type, depthBuffer: depth, minFilter: T.LinearFilter, magFilter: T.LinearFilter });
const one = target(W * K, H * K, T.HalfFloatType, true), sum = target(W * K, H * K, T.FloatType), glowA = target(W / 4, H / 4), glowB = target(W / 4, H / 4);
const flat = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1), pass = (fragmentShader, uniforms, extra = {}) => { const m = new T.ShaderMaterial({ vertexShader: 'varying vec2 v;void main(){v=uv;gl_Position=vec4(position.xy,0.,1.);}', fragmentShader: 'varying vec2 v;' + fragmentShader, uniforms, depthTest: false, depthWrite: false, ...extra }), s = new T.Scene(); s.add(new T.Mesh(new T.PlaneGeometry(2, 2), m)); m.go = to => { gl.setRenderTarget(to); gl.render(s, flat); }; return m; };
const add = pass('uniform sampler2D a;uniform float w;void main(){gl_FragColor=vec4(texture2D(a,v).rgb*w,1.);}', { a: { value: one.texture }, w: { value: 1 } }, { blending: T.CustomBlending, blendSrc: T.OneFactor, blendDst: T.OneFactor, blendEquation: T.AddEquation, transparent: true });
// What is brighter than white shines onto its surroundings.
const bright = pass('uniform sampler2D a;uniform float from;void main(){vec3 c=vec3(0.);for(int x=0;x<4;x++)for(int y=0;y<4;y++)c+=max(min(texture2D(a,v+(vec2(x,y)-1.5)/vec2(1920.,1080.)).rgb,12.)-from,0.);gl_FragColor=vec4(c/16.,1.);}', { a: { value: sum.texture }, from: { value: 1 } });
const blur = pass('uniform sampler2D a;uniform vec2 d;void main(){vec3 c=vec3(0.);float n=0.;for(int i=-24;i<=24;i++){float x=float(i)/9.,g=exp(-.5*x*x)+.12*exp(-abs(x)*.8);c+=texture2D(a,v+d*float(i)).rgb*g;n+=g;}gl_FragColor=vec4(c/n,1.);}', { a: { value: null }, d: { value: new T.Vector2 } });
const print = pass('uniform sampler2D a,g;uniform float glow,dark,seed;uniform vec3 flash;float h(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233))+seed)*43758.5453);}void main(){vec3 c=texture2D(a,v).rgb+texture2D(g,v).rgb*glow;vec2 q=v-.5;c*=1.-dark*dot(q,q)*1.6;c=mix(c,flash,flash.r>=0.?1.:0.);c=mix(c,.88+.12*(1.-exp(-(c-.88)/.12)),step(.88,c));c=mix(12.92*c,1.055*pow(max(c,0.),vec3(1./2.4))-.055,step(.0031308,c));c+=(h(v*1000.)-.5)/255.*1.6;gl_FragColor=vec4(c,1.);}', { a: { value: sum.texture }, g: { value: glowA.texture }, glow: { value: 0 }, dark: { value: 0 }, seed: { value: 0 }, flash: { value: new T.Vector3(-1, -1, -1) } });

/* ---- light ---- */
// A studio that can only be seen in reflections: a pale room with soft boxes.
const room = new T.Scene(), box = (x, y, z, w, h, v) => { const m = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshBasicMaterial({ color: new T.Color(v, v, v), side: T.DoubleSide })); m.position.set(x, y, z); m.lookAt(0, 0, 0); room.add(m); };
room.add(new T.Mesh(new T.SphereGeometry(40, 32, 16), new T.ShaderMaterial({ side: T.BackSide, vertexShader: 'varying float y;void main(){y=normalize(position).y;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: 'varying float y;void main(){gl_FragColor=vec4(vec3(mix(.32,.78,smoothstep(-.4,.9,y))),1.);}' })));
box(0, 18, 0, 20, 12, 4.2); box(-20, 8, 6, 9, 16, 2.6); box(20, 7, -4, 6, 18, 2.2); box(0, 5, -24, 30, 5, 1.6);
export const studio = (() => { const p = new T.PMREMGenerator(gl), e = p.fromScene(room, .02).texture; p.dispose(); return e; })();
// Points that fill a square evenly. Every picture uses the same ones, so nothing flickers.
const radical = (i, b) => { let f = 1, r = 0; for (i++; i > 0; i = Math.floor(i / b)) { f /= b; r += f * (i % b); } return r; };
const disc = (u, v) => { const r = Math.sqrt(u), a = v * 2 * Math.PI; return [r * Math.cos(a), r * Math.sin(a)]; };

/* ---- scenes ---- */
export const scenes = [], paper = new T.Color('#ebeae6');
/** A scene lasts from a to b. pose(t, stage) puts everything in its place. */
export function scene(a, b, build) {
  const s = new T.Scene(), hud = new T.Scene(), cam = new T.PerspectiveCamera(30, W / H, .1, 400);
  const key = new T.DirectionalLight('#fff', 2), sky = new T.DirectionalLight('#fff', 1.1);
  for (const [l, n] of [[key, 2048], [sky, 1024]]) { l.castShadow = true; l.shadow.mapSize.set(n, n); l.shadow.bias = -.0004; l.shadow.normalBias = .03; l.shadow.radius = 2.2; s.add(l, l.target); }
  const me = { a, b, s, hud, cam, key, sky, words: [], background: paper.clone(), look: [0, 0, 0], eye: [0, 0, 30], roll: 0, focus: null, lens: 0, from: [4, 9, 7], wide: 2.2, reach: 14, aim: [0, 0, 0], up: [0, 1, 0], glow: 0, over: 1, dark: 0, flash: null, reflect: 1, soft: 0 };
  scenes.push(me); me.pose = build(me); return me;
}
export const HUD = new T.OrthographicCamera(0, W, H, 0, -100, 100);
const V = () => new T.Vector3, r = V(), u = V(), f = V(), e = V(), c = V(), l = V(), zero = V();
function shoot(me, t, i, n) {
  me.pose(t, me); for (const w of me.words) w(t);
  const { cam, key, sky } = me;
  // The lens: the eye moves over a small disc and keeps looking at what is sharp.
  e.set(...me.eye); l.set(...me.look); f.copy(l).sub(e); const far = f.length(); f.normalize(); r.crossVectors(f, u.set(...me.up)).normalize(); u.crossVectors(r, f);
  if (me.roll) { const cr = Math.cos(me.roll), sr = Math.sin(me.roll), r0 = r.clone(); r.multiplyScalar(cr).addScaledVector(u, sr); u.multiplyScalar(cr).addScaledVector(r0, -sr); }
  const sharp = me.focus ?? far, [lx, ly] = disc(radical(i, 2), radical(i, 3)); c.copy(e).addScaledVector(f, sharp);
  const dx = lx * me.lens, dy = ly * me.lens; e.addScaledVector(r, dx).addScaledVector(u, dy);
  cam.matrixAutoUpdate = false; cam.position.copy(e); cam.matrix.makeBasis(r, u, f.clone().negate()).setPosition(e); cam.matrixWorldNeedsUpdate = true; cam.updateProjectionMatrix();
  // A window onto the sharp plane that stays where it is while the eye moves, and half a pixel of wobble against stair steps.
  const px = (radical(i, 5) - .5) * 2 / (W * K), py = (radical(i, 7) - .5) * 2 / (H * K), P = cam.projectionMatrix.elements; P[8] += -dx * P[0] / sharp + px; P[9] += -dy * P[5] / sharp + py; cam.projectionMatrixInverse.copy(cam.projectionMatrix).invert();
  HUD.left = -px * W / 2; HUD.right = W - px * W / 2; HUD.bottom = -py * H / 2; HUD.top = H - py * H / 2; HUD.updateProjectionMatrix();
  // The lamp is as wide as a window, and the sky lights from everywhere, a little from each side per sample.
  const [kx, ky] = disc(radical(i, 3), radical(i, 2)), from = c.set(...me.from), d = from.length(), z = from.clone().normalize(), x = V().crossVectors(z, Math.abs(z.y) > .95 ? l.set(1, 0, 0) : l.set(0, 1, 0)).normalize(), y = V().crossVectors(x, z);
  key.position.set(...me.aim).add(from).addScaledVector(x, kx * me.wide).addScaledVector(y, ky * me.wide); key.target.position.set(...me.aim);
  const [sx, sy] = disc(((i * 7 % n) + .5) / n * .93, radical(i, 2)), up = me.skyUp ?? 'y', sz = Math.sqrt(1 - sx * sx - sy * sy);
  sky.position.set(...me.aim); sky.target.position.set(...me.aim); up === 'y' ? sky.position.add(l.set(sx * d, sz * d, sy * d)) : sky.position.add(l.set(sx * d, sy * d, sz * d));
  for (const q of [key, sky]) { const s = q.shadow.camera, m = me.reach; if (s.right !== m || s.far !== d * 2 + m) { s.left = s.bottom = -m; s.right = s.top = m; s.near = .1; s.far = d * 2 + m; s.updateProjectionMatrix(); } const soft = me.soft * (q === sky ? 1.5 : 1); q.shadow.radius = Math.round(2.2 + soft) + (i + .5) / n / 100; q.shadow.bias = -.0004 - soft * .0009; q.target.updateMatrixWorld(); }
  if (!i) for (const [m, v] of mirrors) m.envMapIntensity = v * me.reflect;
  gl.setRenderTarget(one); gl.setClearColor(me.background, 1); gl.clear(); gl.render(me.s, cam);
  if (me.hud.children.length) { gl.clearDepth(); gl.render(me.hud, HUD); }
}
/** Takes one picture. n is how many samples it is made of, open how much of 1/60 s the shutter is open. */
export function picture(t, n = 24, open = .55) {
  const me = scenes.find(s => t >= s.a - 1e-6 && t < s.b - 1e-6) ?? scenes.at(-1);
  gl.setRenderTarget(sum); gl.setClearColor(0, 1); gl.clear(); add.uniforms.w.value = 1 / n;
  for (let i = 0; i < n; i++) { const j = i * 5 % n; shoot(me, clamp(t + (n % 5 ? j : i) / n * open / 60, me.a, me.b - 1e-5), i, n); add.go(sum); }
  if (me.glow) { bright.uniforms.from.value = me.over; bright.go(glowA); for (let k = 0; k < 2; k++) { const s = k ? 2.6 : 1; blur.uniforms.a.value = glowA.texture; blur.uniforms.d.value.set(s * 4 / W, 0); blur.go(glowB); blur.uniforms.a.value = glowB.texture; blur.uniforms.d.value.set(0, s * 4 / H); blur.go(glowA); } }
  print.uniforms.glow.value = me.glow; print.uniforms.dark.value = me.dark; print.uniforms.seed.value = t * 7 % 1; me.flash ? print.uniforms.flash.value.set(...me.flash) : print.uniforms.flash.value.set(-1, -1, -1); print.go(null);
}

/* ---- pictures and words ---- */
const wait = []; export const loaded = async () => { while (wait.length) await wait.shift(); };
export const tex = src => { const x = new T.Texture; x.colorSpace = T.SRGBColorSpace; x.anisotropy = 8; const im = new Image; im.src = src; x.image = im; wait.push(im.decode().then(() => { x.needsUpdate = true; gl.initTexture(x); }, () => { throw new Error('No picture ' + src); })); return x; };
export const fonts = Promise.all([['Int', 'url(../../fonts/inter-latin-opsz-normal.woff2)', { weight: '100 900' }], ['News', 'url(../../fonts/newsreader-latin-opsz-italic.woff2)', { weight: '200 800', style: 'italic' }]].map(([n, u, o]) => new FontFace(n, u, o).load().then(f => document.fonts.add(f))));
export const paint = (w, h, draw) => { const c = document.createElement('canvas'); c.width = w; c.height = h; draw(c.getContext('2d'), w, h); const x = new T.CanvasTexture(c); x.colorSpace = T.SRGBColorSpace; x.anisotropy = 8; return x; };
export const unlit = (map, o = {}) => new T.MeshBasicMaterial({ map, transparent: true, toneMapped: false, ...o });
// A word on its own plane. *word* is set in the italic serif.
const words = {}, FINE = 2;
export function word(text, size, color = '#161615', weight = 560) {
  const serif = text[0] === '*', s = text.replace(/\*/g, ''), z = size * FINE * (serif ? 1.1 : 1), font = serif ? `italic 420 ${z}px News` : `${weight} ${z}px Int`, space = `${-(serif ? .035 : size > 90 ? .052 : .034) * z}px`, key = [text, size, color, weight].join();
  const w = words[key] ??= (() => { const g = document.createElement('canvas').getContext('2d'); g.font = font; g.letterSpacing = space; const m = g.measureText(s), pad = Math.ceil(z * .16), wide = Math.ceil(m.width + pad * 2), high = Math.ceil(z * 1.36); return { w: wide / FINE, h: high / FINE, pad: pad / FINE, width: (m.width - parseFloat(space) * 1) / FINE, map: paint(wide, high, c => { c.font = font; c.letterSpacing = space; c.fillStyle = color; c.textBaseline = 'alphabetic'; c.fillText(s, pad, high * .77); }) }; })();
  const map = w.map.clone(); map.needsUpdate = true; const me = new T.Mesh(new T.PlaneGeometry(w.w, w.h), unlit(map, { depthWrite: false })); return Object.assign(me, { size: w, slide: v => { map.offset.y = v; } });
}
/** Words on the picture, in pixels. They rise out of their own line, one after the other, and leave upwards. x is the left side, the middle or the right side. */
export function say(me, text, x, y, size, a, b, { color, weight, align = 'left', step = SIX, quick = .42, down = 1, into = me.hud, order = 0, z = 0, cut = false } = {}) {
  const list = text.split(' ').map(s => word(s, size, color, weight)), gap = size * .235, all = list.reduce((n, w) => n + w.size.width, 0) + gap * (list.length - 1); let at = x - (align === 'left' ? 0 : align === 'right' ? all : all / 2);
  list.forEach(w => { w.home = [at - w.size.pad + w.size.w / 2, H - y - size * .5]; w.position.set(...w.home, z); at += w.size.width + gap; w.renderOrder = order; into.add(w); });
  me.words.push(t => list.forEach((w, i) => { const s = Array.isArray(step) ? step[i] ?? 0 : i * step, p = spring(t, a + s, quick), o = hand(t, b - .01, b + .2); w.visible = t >= a + s && t < b + (cut ? 0 : .21); if (!w.visible) return; w.slide(down * ((1 - p) * .8) - down * o * .8); w.material.opacity = clamp((t - a - s) / .07) * (1 - clamp((t - b) / .17)); }));
  return list;
}

// Text that changes while the film runs.
export function live(w, h, draw, o = {}) { let now; const map = paint(w * 2, h * 2, () => { }), m = new T.Mesh(new T.PlaneGeometry(w, h), unlit(map, { depthWrite: false, ...o })), c = map.image.getContext('2d'); return Object.assign(m, { show: v => { if (v === now) return; now = v; c.setTransform(1, 0, 0, 1, 0, 0); c.clearRect(0, 0, w * 2, h * 2); c.scale(2, 2); draw(c, v, w, h); map.needsUpdate = true; } }); }

/* ---- solid things ---- */
// Apple's corner: it starts to bend early, so there is no point where the line suddenly turns.
const BEND = [[1.528665, 0], [1.08849, 0], [.868407, 0], [.631494, .074911], [.372824, .16906], [.16906, .372824], [.074911, .631494], [0, .868407], [0, 1.08849], [0, 1.528665]];
const corner = fine => { const p = []; for (let s = 0; s < 3; s++) for (let i = 0; i < fine; i++) { const q = i / fine, [a, b, c, d] = BEND.slice(s * 3, s * 3 + 4), k = [(1 - q) ** 3, 3 * q * (1 - q) ** 2, 3 * q * q * (1 - q), q ** 3]; p.push([0, 1].map(j => a[j] * k[0] + b[j] * k[1] + c[j] * k[2] + d[j] * k[3])); } p.push([0, 1.528665]); return p; }, CORNER = corner(6), ROUGH = corner(2);
/** A slab with Apple's corners and a rounded rim. Its face looks along +z and lies at z = 0. set(w, h) changes its size without stretching the corners. map sizes: `shown` is how large the whole picture on its face is; the picture starts at the top left. */
export class Slab extends T.Mesh {
  constructor(w, h, d, r, face, side = face, { rim = Math.min(d * .45, r * .5), shown = null, middle = false, rough = false } = {}) {
    const steps = rough ? 2 : 5, bend = rough ? ROUGH : CORNER, n = bend.length * 4, rings = [[0, 0, 0, 1]]; for (let i = 0; i <= steps; i++) { const a = i / steps * Math.PI / 2; rings.push([rim * (1 - Math.sin(a)), -rim * (1 - Math.cos(a)), Math.sin(a), Math.cos(a)]); } rings.push([0, -d, 1, 0]);
    const g = new T.BufferGeometry, count = 1 + n * rings.length, idx = [], sideIdx = []; for (let i = 0; i < n; i++) idx.push(0, 1 + i, 1 + (i + 1) % n);
    for (let k = 0; k < rings.length - 1; k++) for (let i = 0; i < n; i++) { const a = 1 + k * n + i, b = 1 + k * n + (i + 1) % n, c = a + n, e = b + n; sideIdx.push(a, c, b, b, c, e); }
    g.setAttribute('position', new T.BufferAttribute(new Float32Array(count * 3), 3)); g.setAttribute('normal', new T.BufferAttribute(new Float32Array(count * 3), 3)); g.setAttribute('uv', new T.BufferAttribute(new Float32Array(count * 2), 2));
    g.setIndex([...idx, ...sideIdx]); g.addGroup(0, idx.length, 0); g.addGroup(idx.length, sideIdx.length, 1); super(g, [face, side]); Object.assign(this, { r, rings, shown, middle, bend }); this.castShadow = this.receiveShadow = true; this.set(w, h);
  }
  set(w, h, shown = this.shown) {
    const key = w + ',' + h; if (key === this.now) return this; this.now = key; this.w = w; this.h = h;
    const P = this.geometry.attributes.position.array, N = this.geometry.attributes.normal.array, U = this.geometry.attributes.uv.array, most = Math.min(w, h) / 2 / this.r, line = [];
    for (const [sx, sy, turn] of [[1, 1, 0], [-1, 1, 1], [-1, -1, 0], [1, -1, 1]]) { const c = turn ? this.bend : [...this.bend].reverse(); for (const [a, b] of c) line.push([sx, sy, Math.min(a, most), Math.min(b, most)]); }
    const n = line.length, [sw, sh] = shown ?? [w, h], r = this.r; let at = 0; const put = (x, y, z, nx, ny, nz) => { P.set([x, y, z], at * 3); N.set([nx, ny, nz], at * 3); U.set(this.middle ? [.5 + x / sw, .5 + y / sh] : [(x + w / 2) / sw, 1 - (h / 2 - y) / sh], at * 2); at++; };
    const edge = line.map(([sx, sy, a, b]) => [sx * (w / 2 - a * r), sy * (h / 2 - b * r)]), out = edge.map((_, i) => { let j = 1; let p, q, x, y, l; do { p = edge[(i + n - j) % n]; q = edge[(i + j) % n]; x = q[1] - p[1]; y = p[0] - q[0]; l = Math.hypot(x, y); j++; } while (l < 1e-6 && j < 6); return [x / l, y / l]; });
    put(0, 0, 0, 0, 0, 1); for (const [inset, z, side, up] of this.rings) edge.forEach(([x, y], i) => { const [nx, ny] = out[i], q = inset === 0 && up === 1 && z === 0 ? this.rings[1][0] : inset; put(x - nx * q, y - ny * q, z, nx * side, ny * side, up); });
    for (const a of ['position', 'normal', 'uv']) this.geometry.attributes[a].needsUpdate = true; this.geometry.computeBoundingSphere(); return this;
  }
}
// Every material mirrors the studio as much as it wants to, times what the scene allows.
const mirrors = [];
export const solid = (color, roughness = .5, o = {}) => { const m = new T.MeshPhysicalMaterial({ color, roughness, metalness: 0, envMap: studio, envMapIntensity: .42, shadowSide: T.DoubleSide, ...o }); mirrors.push([m, m.envMapIntensity]); return m; };
export const face = (map, o = {}) => new T.MeshBasicMaterial({ map, toneMapped: false, shadowSide: T.DoubleSide, ...o });
export const floor = (color, y = 0, size = 600, rough = .9, o = {}) => { const m = new T.Mesh(new T.PlaneGeometry(size, size), solid(color, rough, { envMapIntensity: .5, ...o })); m.rotation.x = -Math.PI / 2; m.position.y = y; m.receiveShadow = true; return m; };
// A flat bar with round ends that fills up. Colours can be brighter than white.
export function bar(w, h, { track = '#0b1420', ta = .07, fill = '#0a7aff', shine = 1, vertical = h > w } = {}) {
  const u = { s: { value: new T.Vector2(w, h) }, level: { value: 0 }, from: { value: 0 }, track: { value: new T.Vector4(...new T.Color(track).toArray(), ta) }, fill: { value: new T.Vector3(...new T.Color(fill).toArray()) }, shine: { value: shine }, fa: { value: 1 } };
  const m = new T.Mesh(new T.PlaneGeometry(w, h), new T.ShaderMaterial({ transparent: true, depthWrite: false, uniforms: u, vertexShader: 'varying vec2 p;uniform vec2 s;void main(){p=(uv-.5)*s;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: `varying vec2 p;uniform vec2 s;uniform float level,from,shine,fa;uniform vec4 track;uniform vec3 fill;float cap(vec2 q,float a,float b){float r=min(s.x,s.y)*.5;q=${vertical ? 'q.yx' : 'q'};q.x-=clamp(q.x,a+r,max(a+r,b-r));return length(q)-r;}void main(){float L=max(s.x,s.y),e=fwidth(p.x)+fwidth(p.y);float all=1.-smoothstep(-.5*e,.5*e,cap(p,-L*.5,L*.5));float r=min(s.x,s.y);float f=(1.-smoothstep(-.5*e,.5*e,cap(p,-L*.5+from*(L-r),-L*.5+r+level*(L-r))))*fa*step(.0001,level-from);vec3 c=mix(track.rgb,fill*shine,f);gl_FragColor=vec4(c,mix(track.a,1.,f)*all);}` }));
  return Object.assign(m, { set: (level, o = {}) => { u.level.value = level; u.from.value = o.from ?? 0; u.fa.value = o.on ?? 1; if (o.shine !== undefined) u.shine.value = o.shine; if (o.fill) u.fill.value.set(...new T.Color(o.fill).toArray()); if (o.ta !== undefined) u.track.value.w = o.ta; }, u });
}
// Rings that run outwards from a tap.
export function ripple(size, color = '#0a7aff', count = 2, thick = .035) {
  const g = new T.Group, list = Array.from({ length: count }, () => { const m = new T.Mesh(new T.RingGeometry(1 - thick * 2, 1, 96), new T.MeshBasicMaterial({ color, transparent: true, depthWrite: false })); g.add(m); return m; });
  return Object.assign(g, { set: (t, taps, d = .6) => list.forEach((m, i) => { const q = clamp((t - (taps[i] ?? 1e9)) / d); m.visible = q > 0 && q < 1; const p = 1 - (1 - q) ** 3; m.scale.setScalar(size * mix(.16, 1, p)); m.material.opacity = (1 - q) ** 1.4; }) });
}

/* ---- the trackpad ---- */
export const PAD = { w: 16, h: 10, r: .95, bar: .92, in: .42, gap: 1.9 };
export function trackpad({ body = solid('#eff0f2', .34, { clearcoat: .3, clearcoatRoughness: .5, envMapIntensity: .3 }), side = solid('#b4b8bf', .34, { metalness: .85, envMapIntensity: .9 }), track, ta, fill, shine, deep = .55, knob = '#ffffff' } = {}) {
  const g = new T.Group, { w, h, r, bar: b, in: i, gap } = PAD; g.add(new Slab(w, h, deep, r, body, side, { rim: .09 }));
  const o = { track, ta, fill, shine }, bars = { r: bar(b, h - gap * 2, o), l: bar(b, h - gap * 2, o), t: bar(w - gap * 2, b, o), b: bar(w - gap * 2, b, o) }, x = w / 2 - i - b / 2, y = h / 2 - i - b / 2;
  bars.r.position.set(x, 0, .012); bars.l.position.set(-x, 0, .012); bars.t.position.set(0, y, .012); bars.b.position.set(0, -y, .012); Object.values(bars).forEach(m => g.add(m));
  const dots = {}; for (const [k, sx, sy] of [['tl', -1, 1], ['tr', 1, 1], ['bl', -1, -1], ['br', 1, -1]]) { const d = bar(b, b, { ...o, vertical: false }); d.position.set(sx * x, sy * y, .012); g.add(d); dots[k] = d; }
  // Where the touch is: a round, flat button that lies on the glass.
  const touch = Array.from({ length: 2 }, () => { const m = new Slab(1.16, 1.16, .2, .39, solid(knob, .35, { clearcoat: .5, envMapIntensity: .3 }), undefined, { rim: .09 }); m.visible = false; g.add(m); return m; });
  const end = (k, v) => k === 'r' || k === 'l' ? [k === 'r' ? x : -x, mix(-(h - gap * 2) / 2 + b / 2, (h - gap * 2) / 2 - b / 2, v)] : [mix(-(w - gap * 2) / 2 + b / 2, (w - gap * 2) / 2 - b / 2, v), k === 't' ? y : -y];
  return Object.assign(g, { bars, dots, touch, x, y, end, press: (j, px, py, down) => { const m = touch[j]; m.visible = down > .01; m.position.set(px, py, .2 + (1 - down) * 1.5); m.scale.setScalar(mix(.7, 1, down)); } });
}

/* ---- windows ---- */
/** A Mac window made of a picture. shown is the size of the whole picture; smaller windows cut it off at the right and at the bottom. */
export const pane = (map, w, h, shown, { d = .12, r = .28, o = {} } = {}) => new Slab(w, h, d, r, face(map, o), solid('#e9eaec', .5), { rim: .02, shown });
export const lay = (m, x, y, w, h, z) => { m.set(w, h); m.position.set(x + w / 2, -(y + h / 2), z); };
