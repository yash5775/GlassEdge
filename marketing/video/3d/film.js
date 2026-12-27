// The film: every scene, in bars of the song. Scenes start and end on a beat.
import { T, on, SIX, BAR, clamp, mix, mixes, hand, spring, toss, glide, fade, way, punch, scene, say, word, Slab, solid, face, unlit, floor, bar, ripple, trackpad, PAD, pane, lay, tex, paint, live, H, W } from './engine.js';
import { pics, walls, photo, sign, lie, desktop, menubar, macbook, glyph } from './sets.js';

export const LENGTH = 60;
const INK = '#161615', WHITE = '#ffffff', stabs = b => [0, 3, 6, 10].map(s => on(b, s)), bars = (a, b) => Array.from({ length: b - a }, (_, i) => stabs(a + i)).flat();
const col = c => new T.Color(c), blend = (a, b, t) => a.clone().lerp(b, clamp(t));

/* ---- 0 to 2: look closer. Four short, near looks at a MacBook ---- */
{
  let mac; const build = me => { me.mac ??= mac ??= macbook({ screen: false, }); me.s.add(me.mac); me.background = col('#dedfe2'); me.s.add(floor('#aeb0b5', -.95)); return () => {}; };
  const shot = (a, b, set) => { const me = scene(a, b, m => { const go = build(m); return (t, s) => { m.s.add(mac); go(t, s); set(t, m, mac); }; }); me.reach = 13; me.from = [-9, 10, -6]; me.wide = 3; me.key.intensity = 1.5; me.sky.intensity = .95; me.reflect = .72; return me; };
  const dark = (m, e, v) => { for (const k in m.bars) m.bars[k].set(0, { on: 0 }); for (const k in v) m.bars[k].set(v[k][0], { from: v[k][1] ?? 0, on: v[k][2] ?? 1, shine: 1.15 }); };
  const a = shot(0, on(0, 6), (t, m, mac) => { const p = t / on(0, 6); m.eye = [mix(-9.5, -6.2, p), 1.75, mix(.9, .3, p)]; m.look = [mix(-3.6, -.6, p), .15, -4.2]; m.lens = .16; m.focus = 5.6; m.cam.fov = 34; mac.keys.light(0); dark(mac, 0, {}); });
  say(a, 'Your Mac has', 110, 96, 190, .02, on(0, 6) - .02, { step: SIX, color: INK });
  const b = shot(on(0, 6), on(1, 0), (t, m, mac) => { const p = (t - on(0, 6)) / (10 * SIX); m.eye = [mix(11.4, 10.2, p), mix(3.4, 2.9, p), mix(13.4, 12.2, p)]; m.look = [mix(4.4, 4.1, p), 0, mix(6.4, 5.4, p)]; m.lens = .24; m.focus = 7.8; m.cam.fov = 30; dark(mac, 0, {}); });
  b.key.intensity = 1.15; say(b, 'four hidden', 110, 330, 190, on(0, 6), on(1, 0) - .02, { step: SIX * 4, color: INK });
  const c = shot(on(1, 0), on(1, 6), (t, m, mac) => { const p = (t - on(1, 0)) / (6 * SIX); m.eye = [mix(7.6, 7, p), 1.15, mix(12.8, 11, p)]; m.look = [mix(5, 5.1, p), 0, mix(5.8, 3, p)]; m.lens = .12; m.focus = 5; m.cam.fov = 38; dark(mac, 0, { r: [hand(t, on(1, 0) - .05, on(1, 5))] }); m.glow = .5; });
  say(c, 'controls.', 110, 96, 190, on(1, 0), on(1, 6) - .02, { color: INK });
  const d = shot(on(1, 6), on(2, 0), (t, m, mac) => { const p = glide(t, on(1, 6) - .1, .9), q = hand(t, on(1, 11), on(2, 1)); m.eye = [mix(0, 5.87, q), mix(mix(17, 22, p), 3, q), 6.35]; m.look = [mix(0, 5.87, q), 0, 6.3]; m.up = [0, 0, -1]; m.lens = .05; m.cam.fov = 30; const s = (k, i) => [1, 0, clamp((t - on(1, i)) / .05)]; dark(mac, 0, { r: s('r', 6), t: s('t', 8), l: s('l', 10), b: s('b', 12) }); m.glow = .5; m.reflect = .36; m.key.intensity = 1.1; });
}

/* ---- 2 to 4: the right edge. The louder, the higher ---- */
{
  const BLUE = '#1b5cff', N = [46, 34], GAP = 1.12, level = t => mix(.12, 1, .34 * spring(t, on(2, 0), .5) + .22 * spring(t, on(2, 6), .45) + .22 * spring(t, on(2, 12), .45) + .22 * spring(t, on(3, 0), .45));
  let stage; const set = () => stage ??= (() => {
    const g = new T.Group, mat = solid('#ffffff', .5, { envMapIntensity: .5 }), shape = new Slab(.98, .98, 9, .25, mat, mat, { rim: .1, rough: true }).geometry.clone(); shape.rotateX(-Math.PI / 2); const m = new T.InstancedMesh(shape, [mat, mat], N[0] * N[1]); m.castShadow = m.receiveShadow = true; m.frustumCulled = false; g.add(m);
    const pad = trackpad({ fill: '#0a7aff', ta: .08 }), hold = new T.Group; hold.add(lie(pad)); g.add(hold); const M4 = new T.Matrix4, C = new T.Color, low = col(BLUE), high = col('#dfe8ff');
    return { g, pad, go(t) {
      const L = level(t), hits = bars(2, 4);
      for (let i = 0; i < N[0]; i++) for (let j = 0; j < N[1]; j++) {
        const x = (i - N[0] / 2 + .5) * GAP, z = (j - N[1] / 2 + .5) * GAP, dx = x - 7.1, dz = Math.max(0, Math.abs(z) - 3.2), d = Math.hypot(dx, dz * 1.0); let y = 0;
        for (const h of hits) { const a = t - h; if (a < 0 || a > 1.4) continue; const front = 1.2 + a * 21, q = (d - front) / (1.5 + a * 2.2); y += Math.exp(-q * q) * Math.exp(-a / .55) * 3.4; }
        y = y * L + L * .5 * (.5 + .5 * Math.sin(i * 2.4 + j * 1.7 + t * 5)); const under = Math.max(Math.abs(x) - 9.0, Math.abs(z) - 6.0); y *= clamp(under / 1.6); M4.makeTranslation(x, y - 1.2, z); m.setMatrixAt(i * N[1] + j, M4); m.setColorAt(i * N[1] + j, C.copy(low).lerp(high, clamp(y / 3.2) ** .8));
      }
      m.instanceMatrix.needsUpdate = m.instanceColor.needsUpdate = true; pad.bars.r.set(L); pad.press(0, ...pad.end('r', L), 1); for (const h of ['l', 't', 'b']) pad.bars[h].set(0); hold.position.y = .15 + punch(t, hits, .12) * .22 * L;
    } };
  })();
  const base = me => { me.background = col(BLUE); me.s.fog = new T.Fog(BLUE, 34, 64); me.from = [-7, 12, 5]; me.reach = 24; me.wide = 2.4; me.key.intensity = 1.35; me.sky.intensity = .9; me.reflect = .7; };
  const a = scene(on(2, 0), on(3, 0), me => { base(me); const s = set(); return (t, m) => { m.s.add(s.g); s.go(t); const p = t - on(2, 0), z = 1 - glide(t, on(2, 0) - .22, .55); m.eye = [-7.5 + p * 1.1 - z * 9, 15.5 - p * .7 + z * 3, 24 - p * 1.2]; m.look = [-4.4 + p * .5, 0, .2]; m.cam.fov = 40; m.lens = .1; m.roll = -.05 + p * .012; }; });
  say(a, 'Volume', 104, 92, 270, on(2, 0), on(3, 0) - .02, { color: WHITE, weight: 640 });
  const b = scene(on(3, 0), on(4, 0), me => { base(me); const s = set(); return (t, m) => { m.s.add(s.g); s.go(t); const p = t - on(3, 0), q = hand(t, on(3, 13), on(4, 1)); m.eye = [2.2 + p * .7, 3.7 + p * .25, 11.5 - p * .8]; m.look = [8.2 - q * 8, .5, -1.2]; m.cam.fov = 34; m.lens = .2; m.focus = 9.6; }; });
  say(b, 'on the *right* edge', 104, 92, 190, on(3, 0), on(4, 0) - .16, { color: WHITE, step: .06 });
}

/* ---- 4 to 6: the left edge. Day becomes night ---- */
{
  const level = t => 1 - .93 * hand(t, on(4, 5), on(5, 3)), NIGHT = col('#0a1230'), DAY = col('#ffc53d'), DUSK = col('#f0563a');
  const me = scene(on(4, 0), on(6, 0), me => {
    const ground = floor('#ffffff', -5.4, 600, .34, { envMapIntensity: .2 }); me.s.add(ground);
    const pad = trackpad({ fill: '#ffffff', shine: 1.25, track: '#0b1430', ta: .1, body: solid('#ffffff', .3, { clearcoat: .6, clearcoatRoughness: .2 }) }); me.s.add(pad); pad.position.set(4.6, 0, 0);
    const sun = new T.Mesh(new T.SphereGeometry(1, 96, 64), new T.MeshBasicMaterial({ color: '#fff', fog: false })); me.s.add(sun);
    const moon = new T.Mesh(new T.SphereGeometry(1, 96, 64), solid('#dfe6ff', .95, { envMapIntensity: 0, emissive: '#8f9cc8', emissiveIntensity: .32 })); moon.castShadow = false; me.s.add(moon);
    const stars = new T.Points(new T.BufferGeometry, new T.PointsMaterial({ color: '#fff', size: 2.4, sizeAttenuation: false, transparent: true, fog: false })); { const q = []; let r = 7; const rnd = () => (r = r * 16807 % 2147483647) / 2147483647; for (let i = 0; i < 260; i++) q.push((rnd() - .5) * 230, rnd() * 62 - 3, -92 - rnd() * 6); stars.geometry.setAttribute('position', new T.Float32BufferAttribute(q, 3)); } me.s.add(stars);
    me.aim = [2, -2, 0]; me.reach = 19; me.lens = .07;
    return (t, m) => {
      const L = level(t), p = (t - on(4, 0)) / (2 * BAR), inn = 1 - glide(t, on(4, 0) - .22, .55), night = clamp((.62 - L) / .5), dusk = Math.exp(-(((L - .52) / .2) ** 2));
      const sky = blend(DAY, NIGHT, night).lerp(DUSK, dusk * .85); m.background.copy(sky); m.s.fog = m.s.fog ?? new T.Fog('#fff', 40, 120); m.s.fog.color.copy(sky);
      ground.material.color.copy(sky).multiplyScalar(mix(.8, 1.2, night)); const y = mix(-19, 9.5, L), size = mix(9, 7.4, L);
      sun.position.set(-13, y, -34); sun.scale.setScalar(size); sun.visible = L > .05; sun.material.color.copy(col('#fff6d8')).lerp(col('#ff9a4d'), dusk).multiplyScalar(mix(1.1, 1.75, L)); const up = hand(t, on(5, 0), on(5, 10)); moon.position.set(-17 + up * 2, mix(-11, 9.5, up), -36); moon.scale.setScalar(4.6); moon.visible = up > 0;
      stars.material.opacity = clamp(night * 1.3 - .3);
      m.from = night < .5 ? [-7, mix(3, 12, L), -9 + 14 * L] : [-13, 11, 8]; const w = Math.abs(night - .5) * 2; m.key.intensity = (night < .5 ? mix(1.2, 2.3, L) : 1.1) * clamp(w * 1.6 + .1); m.key.color.copy(night < .5 ? col('#fff2d2').lerp(col('#ff9a5a'), dusk) : col('#9db4ff')); m.sky.intensity = mix(1.25, .3, night); m.sky.color.copy(sky).lerp(col('#fff'), .55); m.reflect = mix(1, .25, night);
      pad.rotation.set(-.12, mix(.42, .16, glide(t, on(4, 0), 3.4)) + inn * .9, 0); pad.bars.l.set(L, { shine: mix(1.35, 3, night) }); for (const k of ['r', 't', 'b']) pad.bars[k].set(0); pad.press(0, ...pad.end('l', L), clamp((t - on(4, 1)) / .12)); pad.bars.l.u.fill.value.set(...col('#ff9d00').lerp(col('#cfdcff'), night).toArray());
      m.eye = [mix(-3.5, 1.2, p) - inn * 7, mix(1.2, 2.4, p), mix(27, 25, p)]; m.look = [mix(-3.4, -3, p) - inn * 4, .1, 0]; m.cam.fov = 36; m.glow = mix(.22, .6, night); m.over = 1; m.dark = .16;
    };
  });
  say(me, 'Brightness', 104, 812, 190, on(4, 0), on(4, 12.5), { color: INK, weight: 640 });
  say(me, 'on the *left*', 104, 822, 170, on(5, 0), on(6, 0) - .1, { color: WHITE, step: .06, weight: 640 });
}

/* ---- 6 to 8: the top edge. Light runs under the keys ---- */
{
  let mac; const set = me => { mac ??= macbook({ screen: false, color: '#777b84', cap: '#0b0c0e' }); me.background = col('#050608'); me.s.add(floor('#08090b', -.95)); me.reflect = .22; me.key.intensity = .5; me.sky.intensity = .22; me.key.color.set('#aebfff'); me.from = [-10, 9, -9]; me.reach = 17; me.glow = .55; me.over = .9; };
  const wave = t => hand(t, on(6, 2), on(7, 0)), put = (t, m, set2) => { m.s.add(mac); const p = wave(t); mac.keys.light(1, t < on(7, 0) ? mix(-17, 18, p) : 99, 5); for (const k in mac.bars) mac.bars[k].set(0, { on: 0 }); mac.bars.t.set(p, { on: 1, shine: 1.7, fill: '#fff1da' }); set2(t); };
  const a = scene(on(6, 0), on(7, 0), me => { set(me); return (t, m) => put(t, m, () => { const p = wave(t), i = 1 - glide(t, on(6, 0) - .2, .5); m.eye = [mix(-8, 7, p) + 1.5, 4.3 + i * 5, 6.2]; m.look = [mix(-6, 7.5, p), .8, -2.2]; m.cam.fov = 40; m.lens = .22; m.focus = 8.3; m.roll = mix(-.09, .05, p); }); });
  say(a, 'Keyboard light', 104, 92, 190, on(6, 0) + .05, on(7, 0) - .02, { color: WHITE, step: SIX * 3 });
  const b = scene(on(7, 0), on(8, 0), me => { set(me); return (t, m) => put(t, m, () => { const p = (t - on(7, 0)) / BAR, q = hand(t, on(7, 11), on(8, 1)); mac.keys.light(mix(.62, 1, p) + punch(t, stabs(7), .14) * .6 + q * 2); m.eye = [0, mix(28, 21, p) - q * 13, 1.2]; m.look = [0, 0, mix(1.4, .2, p) - 2.5 * q]; m.up = [Math.sin(mix(-.16, 0, p)), 0, -1]; m.cam.fov = 40; m.glow = .55 + q * 1.2; }); }); b.key.intensity = .26;
  say(b, 'up *top*', 960, 830, 200, on(7, 0), on(7, 12), { color: '#0c0d10', align: 'center', step: .07, weight: 620 });
}

/* ---- 8 to 10: the bottom edge. Tap to stop, slide to seek, tap at the end for the next song ---- */
{
  const PINK = '#ff3b69', art = ['shoal/andros', 'farland/iceland', 'farland/reef', 'shoal/lencois', 'farland/shark-bay', 'farland/exuma'], next = [on(9, 0), on(9, 6), on(9, 10)], stop = on(8, 3), go = on(8, 6), slide = [on(8, 8), on(8, 15)], pos = t => next.reduce((n, h) => n + toss(t, h, .4, .8), 0);
  let all; const set = me => {
    all ??= (() => {
      const g = new T.Group, tiles = art.map(n => { const m = new Slab(7, 7, .55, .72, face(photo(n)), solid('#ffffff', .4), { rim: .07 }); g.add(m); return m; }), pad = lie(trackpad({ fill: PINK, ta: .09, body: solid('#eff0f2', .24, { clearcoat: .7, clearcoatRoughness: .12, envMapIntensity: .3 }) })); g.add(pad);
      const sym = n => { const m = new T.Mesh(new T.PlaneGeometry(2.6, 2.6 * 1.14), unlit(sign(n, 'w'), { depthWrite: false })); m.renderOrder = 5; g.add(m); return m; }, pause = sym('pause.fill'), play = sym('play.fill');
      return { g, go(t, m) {
        const P = pos(t), still = clamp((t - stop) / .04) * (1 - clamp((t - go) / .04)), at = mix(.31, .84, hand(t, ...slide)) + (t > next[0] ? 0 : (t - 14.7) * .006), hits = [...bars(9, 10)], beat = t < stop || t > go ? punch(t, [on(8, 0), ...hits, go], .13) : 0;
        tiles.forEach((q, i) => { const d = i - P, a = Math.abs(d); q.visible = a < 3.4; q.position.set(Math.sign(d) * (Math.min(a, 1) * 6.7 + Math.max(0, a - 1) * 4.6), 4.1 + (a < .5 ? beat * .28 : 0), 1.2 - Math.min(a, 1) * 4.2 - Math.max(0, a - 1) * 2.4); q.rotation.set(-.04, -clamp(d, -1, 1) * .62, 0); q.scale.setScalar(a < .5 && t < on(9, 0) ? 1 - .05 * still + .02 * beat : 1); });
        for (const [q, h] of [[pause, stop], [play, go]]) { const e = clamp((t - h) / .05), o = e * (1 - clamp((t - h - .26) / .16)); q.visible = o > 0; q.position.set(0, 4.1, 1.75); q.scale.setScalar(mix(.7, 1, spring(t, h, .2)) + .5 * clamp((t - h - .26) / .2)); q.material.opacity = o; }
        const v = t < next[0] ? at : t < next[1] ? .02 : t < next[2] ? .015 : .01; pad.bars.b.set(v + (t >= next[0] ? 0 : 0)); for (const k of ['l', 'r', 't']) pad.bars[k].set(0);
        const down = (h, d = .13) => fade(t, h - .07, h + d, .05); let x, dn; if (t < on(8, 7.4)) { x = .5; dn = Math.max(down(stop), down(go)); } else if (t < on(8, 15.7)) { x = at; dn = fade(t, slide[0] - .05, slide[1] + .03, .05); } else { x = 1; dn = Math.max(...next.map(h => down(h))); } pad.press(0, ...pad.end('b', x), dn);
      } };
    })();
    me.background = col(PINK); me.s.fog = new T.Fog(PINK, 30, 60); me.s.add(floor(PINK, -.55, 600, .5)); me.from = [-6, 13, 9]; me.reach = 17; me.wide = 3; me.key.intensity = 1.4; me.sky.intensity = .9;
  };
  const a = scene(on(8, 0), on(9, 0), me => { set(me); return (t, m) => { m.s.add(all.g); all.go(t, m); const p = (t - on(8, 0)) / BAR, i = 1 - glide(t, on(8, 0) - .2, .5), q = hand(t, on(8, 8), on(8, 15)); m.eye = [mix(-7.5, -1.5, p) + q * 1.5, 6.4 + i * 5 - p, mix(20, 17.5, p)]; m.look = [mix(-3.6, -2.6, p), 2.7, 1]; m.cam.fov = 38; m.lens = .12; }; });
  say(a, 'Music', 104, 92, 236, on(8, 0), on(9, 0) - .02, { color: WHITE, weight: 640 });
  const time = live(560, 210, (c, v, w) => { c.font = '560 120px Int'; c.letterSpacing = '-6px'; c.fillStyle = '#fff'; c.fillText(`${v / 60 | 0}:${String(v % 60).padStart(2, '0')}`, 0, 120); }); time.position.set(112 + 280, 670, 0); a.hud.add(time);
  a.words.push(t => { const p = spring(t, on(8, 7), .35); time.visible = t > on(8, 7); time.material.opacity = clamp((t - on(8, 7)) / .08); time.position.y = 670 - 50 * (1 - p); time.show(Math.round(214 * mix(.31, .84, hand(Math.floor(t * 60 + .01) / 60, ...slide)))); // one time per picture, or its digits run into each other
 });
  const b = scene(on(9, 0), on(10, 0), me => { set(me); return (t, m) => { m.s.add(all.g); all.go(t, m); const p = (t - on(9, 0)) / BAR, q = hand(t, on(9, 12), on(10, 1)); m.eye = [mix(9, 6, p) + q * 9, mix(3.2, 4.2, p), mix(15.5, 17, p)]; m.look = [mix(1.2, .6, p) + q * 13, 5, 0]; m.cam.fov = 44; m.lens = .14; }; });
  say(b, 'along the *bottom*', 104, 80, 150, on(9, 0), on(10, 0) - .2, { color: WHITE, step: .06 });
}

/* ---- 10 to 13: the corners ---- */
{
  const TEAL = '#0b7a81', order = ['tl', 'tr', 'br', 'bl'];
  const me = scene(on(10, 0), on(11, 0), me => {
    const pad = lie(trackpad({ ta: .07 })); me.s.add(pad, floor(TEAL, -1.1, 600, .8)); me.background = col(TEAL); me.from = [-7, 12, -5]; me.reach = 14; me.key.intensity = 1.35; me.sky.intensity = .9;
    const rings = order.map(k => { const r = ripple(5.4, TEAL, 2); r.position.set(pad.dots[k].position.x, pad.dots[k].position.y, .03); pad.add(r); return r; });
    return (t, m) => {
      const h = stabs(10), n = h.filter(q => t >= q).length - 1, i = 1 - glide(t, on(10, 0) - .2, .5), q = hand(t, on(10, 11), on(11, 1)), k = order[Math.max(0, n)], dot = pad.dots[k].position;
      for (const e in pad.bars) pad.bars[e].set(0); order.forEach((o, j) => { const taps = [h[j], h[j] + SIX * 1.25]; rings[j].set(t, taps, .62); pad.dots[o].set(1, { on: clamp((t - h[j]) / .04), fill: TEAL }); });
      const d = t - h[n], dn = Math.max(fade(t, h[n] - .02, h[n] + .07, .04), fade(t, h[n] + SIX * 1.25 - .04, h[n] + SIX * 1.25 + .08, .04)); pad.press(0, dot.x, dot.y, d < .4 ? dn : 0);
      pad.rotation.x = -Math.PI / 2 + punch(t, h, .13) * .07 * Math.sign(dot.y); pad.rotation.y = punch(t, h, .13) * .06 * Math.sign(dot.x);
      const p = (t - on(10, 0)) / BAR; m.eye = [mix(-1.4, 1, p), mix(20, 18.4, p) - q * 12, 7.4 + i * 7 - q * 9]; m.look = [-6.6 * q, 0, .25 - 4 * q]; m.cam.fov = 38; m.lens = .1; m.roll = mix(-.06, .02, (t - on(10, 0)) / BAR);
    };
  });
  say(me, 'Double-tap', 960, 330, 170, on(10, 0), on(11, 0) - .2, { color: INK, align: 'center', weight: 620 }); say(me, 'any *corner*', 960, 508, 170, on(10, 3), on(11, 0) - .2, { color: INK, align: 'center', step: SIX * 3 });

  // Two taps in a corner of the picture, which is now the trackpad.
  const tap = (s, k, a) => { const g = ripple(760, '#ffffff', 2, .012), l = k[1] === 'l', u = k[0] === 't', dot = new T.Mesh(new T.CircleGeometry(300, 64), new T.MeshBasicMaterial({ color: '#fff', transparent: true, depthWrite: false })); g.position.set(l ? 0 : W, u ? H : 0, 5); dot.position.copy(g.position); s.hud.add(g, dot); const taps = [a, a + SIX * 1.5]; s.words.push(t => { g.set(t, taps, .55); dot.material.opacity = .55 * punch(t, taps, .07); dot.scale.setScalar(.6 + .4 * punch(t, taps, .12)); }); };
  const full = [18.6, 10.7], show = (me, wall, lift = 6) => { const d = desktop(wall, { size: full }); me.s.add(d); me.skyUp = 'z'; me.soft = 7; me.from = [-5, 7, 11]; me.reach = 13; me.up = [0, 1, 0]; me.background = col('#101418'); return d; };

  /* 11, first half: Mission Control */
  { const s = scene(on(11, 0), on(11, 8), me => { const d = show(me, 'desert'), F = [['safari', [1.2, 1.5, 9.4, 6.2], [1, .75, 5.1, 3.36]], ['notes', [6.2, 2.6, 7.2, 5.6], [6.8, .75, 4.6, 3.58]], ['photos', [8.4, 1.2, 8.6, 5.9], [12.1, .75, 5.2, 3.57]], ['music', [3.2, 3.4, 8.2, 5.8], [3, 4.66, 5, 3.54]], ['calendar', [9.3, 4, 7.8, 5.6], [9.7, 4.66, 5, 3.59]]]; F.forEach(([n, f], i) => d.add(n, ...f, .2 + i * .22));
      return (t, m) => { F.forEach(([n, f, to], i) => { const w = d.list[n], p = toss(t, on(11, 1.5) + i * .018, .44, .82), k = mix(1, to[2] / f[2], p), z = .2 + i * .22 + Math.sin(clamp(p) * Math.PI) * .5; w.position.set(mix(f[0] + f[2] / 2, to[0] + to[2] / 2, p), -mix(f[1] + f[3] / 2, to[1] + to[3] / 2, p), z); w.scale.setScalar(k); }); const p = (t - s.a) / (s.b - s.a), q = glide(t, s.a - .15, .7); m.eye = [mix(-2.6, -.5, q), mix(-2, -.5, q), mix(13.2, 14.6, q) - p * .3]; m.look = [0, 0, 0]; m.cam.fov = 37; }; }); tap(s, 'tl', on(11, 0)); say(s, 'Mission Control', 960, 906, 128, on(11, 1), on(11, 8), { color: WHITE, align: 'center', step: .05 }); }

  /* 11, second half: mute. The music stops with the picture */
  { const ORANGE = '#ff6a1f', s = scene(on(11, 8), on(12, 0), me => { me.background = col(ORANGE); me.s.fog = new T.Fog(ORANGE, 24, 60); me.s.add(floor(ORANGE, -5.2, 600, .6)); me.from = [-5, 12, 9]; me.reach = 20; const n = 27, mat = solid('#ffffff', .4), list = Array.from({ length: n }, (_, i) => { const m = new Slab(.72, .72, .72, .235, mat, mat, { rim: .23 }); m.position.x = (i - (n - 1) / 2) * 1.02; me.s.add(m); return m; });
      return (t, m) => { const gone = 1 - spring(t, on(11, 9.5), .2), T0 = t * 9; list.forEach((q, i) => { const c = 1 - Math.abs(i - 13) / 14.5, v = (.35 + .65 * Math.abs(Math.sin(T0 + i * 1.9) * Math.cos(T0 * .63 + i * .7))) * c * 8.4 + .72, h = mix(.72, v, gone); q.set(.72, h); q.position.y = -.2 + (h - .72) * .0; }); const p = (t - s.a) / (s.b - s.a), i = 1 - glide(t, s.a - .12, .5); m.eye = [mix(6, 4.6, p) - i * 8, 2.2, 19 - p * 1.2]; m.look = [.4 - i * 5, 0, 0]; m.cam.fov = 40; m.lens = .1; }; }); tap(s, 'tr', on(11, 8)); say(s, 'Mute', 104, 800, 230, on(11, 9.5), on(12, 0), { color: WHITE, weight: 640 }); }

  /* 12, first half: a screenshot */
  { const s = scene(on(12, 0), on(12, 8), me => { const d = show(me, 'reef'); d.add('photos', 1.6, 1.4, 9.2, 6.4, .2); d.add('notes', 8, 2.8, 8.4, 6.3, .5); const GREY = '#8f7dff'; me.s.add(Object.assign(new T.Mesh(new T.PlaneGeometry(200, 200), solid(GREY, .9)), { receiveShadow: true })); me.s.children.at(-1).position.z = -3.4; const rim = new Slab(full[0] + .7, full[1] + .7, .2, .5, solid('#ffffff', .5), undefined, { rim: .05 }); rim.position.z = -.06; const g = new T.Group; g.add(d, rim); me.s.add(g); me.background = col(GREY);
      return (t, m) => { const shot = on(12, 1.5), p = toss(t, shot + .03, .5, .74), k = mix(1, .5, p); g.scale.setScalar(k); g.position.set(mix(0, 3.4, p), mix(0, .5, p), mix(0, -1.2, p)); g.rotation.set(0, 0, -.1 * p); rim.visible = t > shot; const e = t - shot, w = e < 0 ? 0 : Math.exp(-e / .09); m.flash = null; m.key.intensity = 2 + w * 30; m.sky.intensity = 1.1 + w * 14; d.back.material.color.setScalar(1 + w * 7); for (const n in d.list) d.list[n].material[0].color.setScalar(1 + w * 7); m.eye = [0, 0, 15.6 - (t - s.a) * .4]; m.look = [0, 0, 0]; m.cam.fov = 38; m.glow = w * .8; m.reach = 15; }; }); tap(s, 'bl', on(12, 0)); say(s, 'Screenshot', 104, 830, 200, on(12, 2.5), on(12, 8), { color: WHITE, weight: 620 }); }

  /* 12, second half: the lock screen */
  { const s = scene(on(12, 8), on(13, 0), me => { const d = desktop('reef', { size: [24, 13.6] }); d.top.visible = false; me.s.add(d); me.skyUp = 'z'; me.soft = 7; me.from = [-5, 7, 11]; const clock = word('9:41', 520, '#ffffff', 640); clock.position.set(0, .8, 1.5); const day = word('Sunday 27 December', 74, '#ffffff', 560); day.position.set(0, 3.5, 1.5); day.scale.setScalar(.01); me.s.add(clock, day); const lock = new Slab(2, 2, .4, .45, solid('#ffffff', .3, { clearcoat: .6 }), undefined, { rim: .12 }), sig = new T.Mesh(new T.PlaneGeometry(.86, 1.03), unlit(sign('lock.fill'))); sig.position.z = .01; lock.add(sig); me.s.add(lock);
      return (t, m) => { const at = on(12, 9.5), p = spring(t, at, .34), i = t < at ? 0 : 1, q = hand(t, on(12, 13), on(13, 1)); clock.visible = day.visible = lock.visible = !!i; for (const c of [clock, day]) c.material.opacity = clamp((t - at) / .07); clock.scale.setScalar(mix(1.25, 1, p) * .01); lock.position.set(0, mix(-1.4, -3.1, p), mix(5, 1.7, p)); d.back.material.color.setScalar(mix(1, .62, p)); m.eye = [mix(-3, 0, glide(t, s.a - .1, .7)), 0, mix(17, 15.5, (t - s.a) / (s.b - s.a)) - q * 6]; m.look = [0, 0, 0]; m.cam.fov = 38; m.lens = .16; m.focus = m.eye[2] - 1.5; }; }); tap(s, 'br', on(12, 8)); }
}

/* ---- 13 to 16: windows. Pushed with two fingers, then resized together ---- */
{
  const A = { x: .14, y: .48, w: 15.72, h: 9.78 }, G = .14, X = A.x + A.w / 2, Y = A.y + A.h / 2, left = [A.x, A.y, X - A.x - G / 2, A.h], right = [X + G / 2, A.y, X - A.x - G / 2, A.h], q2 = [X + G / 2, A.y, X - A.x - G / 2, Y - A.y - G / 2], q4 = [X + G / 2, Y + G / 2, X - A.x - G / 2, Y - A.y - G / 2];
  const n0 = [1.2, 3.2, 7.2, 5.4], p0 = [5.6, 1.6, 7.6, 5.6], m0 = [3.4, 4.4, 7, 5], at = { n: on(13, 3), p: on(13, 11), q: on(14, 3), m: on(14, 11) }, drag = [on(15, 1), on(15, 5), on(15, 7), on(15, 12)];
  let all; const set = me => { all ??= (() => {
    const g = new T.Group, slab = new Slab(16.5, 10.9, .5, .5, solid('#101114', .4), solid('#b9bdc4', .35, { metalness: .85, envMapIntensity: .9 }), { rim: .08 }), d = desktop('desert'); d.position.z = .01; g.add(slab, d); for (const [n, f] of [['music', m0], ['notes', n0], ['photos', p0]]) d.add(n, ...f);
    const blue = solid('#0a7aff', .28, { clearcoat: .7 }), puck = Array.from({ length: 2 }, () => { const m = new Slab(.86, .86, .22, .29, blue, blue, { rim: .1 }); d.inside.add(m); return m; }), grip = new Slab(.16, 2, .12, .08, solid('#ffffff', .3), undefined, { rim: .05 }); d.inside.add(grip);
    const push = [[at.n, [6, 6.4], [-3.4, 0]], [at.p, [8.4, 5], [3.4, 0]], [at.q, [10.4, 7], [2.2, -2.6]], [at.m, [6.6, 6], [2.6, 2.6]]];
    return { g, go(t) {
      const move = (a, b, h) => mixes(a, b, toss(t, h, .38, .8)), up = h => Math.sin(clamp((t - h + .05) / .34) * Math.PI) * .75, shift = -2.5 * hand(t, drag[0], drag[1]) + 4.1 * hand(t, drag[2], drag[3]);
      let n = move(n0, left, at.n), p = t < at.q ? move(p0, right, at.p) : move(right, q2, at.q), m = move(m0, q4, at.m); n = [n[0], n[1], n[2] + shift, n[3]]; if (t > on(15, 0)) { p = [p[0] + shift, p[1], p[2] - shift, p[3]]; m = [m[0] + shift, m[1], m[2] - shift, m[3]]; }
      lay(d.list.notes, ...n, .42 + up(at.n)); lay(d.list.photos, ...p, .62 + up(at.p) + up(at.q)); lay(d.list.music, ...m, (t < at.m ? .22 : .22 + .4 * spring(t, at.m, .2)) + up(at.m) * 1.3);
      const hit = push.find(([h]) => t > h - .34 && t < h + .2), hold = fade(t, drag[0] - .16, drag[3] + .06, .09); puck.forEach((q, i) => { q.visible = !!hit || (i === 0 && hold > 0); if (hit) { const [h, [x, y], [dx, dy]] = hit, w = hand(t, h - .24, h + .12), o = fade(t, h - .3, h + .1, .07), l = Math.hypot(dx, dy), s = i ? 1 : -1; q.position.set(x + dx * w - dy / l * .62 * s, -(y + dy * w + dx / l * .62 * s), 1.5 + (1 - o) * 1.6); q.scale.setScalar(mix(.6, 1, o)); q.visible = o > .01; } else if (hold > 0 && !i) { q.position.set(X + shift, -Y, 1.05 + (1 - hold) * 1.6); q.scale.setScalar(mix(.6, 1, hold)); } });
      grip.visible = t > on(15, 0); grip.position.set(X + shift, -Y, .74);
    } }; })(); me.background = col('#ebeae6'); me.skyUp = 'z'; me.soft = 7; me.from = [-7, 8, 12]; me.reach = 13; me.wide = 2.6; me.key.intensity = 1.8; const wall = new T.Mesh(new T.PlaneGeometry(300, 300), solid('#ebeae6', .95, { envMapIntensity: .4 })); wall.position.z = -3.6; wall.receiveShadow = true; me.s.add(wall); };
  const a = scene(on(13, 0), on(14, 0), me => { set(me); return (t, m) => { m.s.add(all.g); all.go(t); const p = (t - m.a) / BAR, i = 1 - glide(t, m.a - .2, .5); m.eye = [mix(-9.5, -7, p), mix(-9, -7.4, p) - i * 6, mix(18.2, 19.6, p)]; m.look = [mix(-2.7, -3, p), mix(1.1, .9, p) - i * 3, 0]; m.cam.fov = 38; m.lens = .1; m.roll = mix(.1, .06, p); }; });
  say(a, 'Left.', 104, 80, 190, on(13, 2.5), on(13, 10), { color: INK, weight: 620 }); say(a, 'Right.', 104, 80, 190, on(13, 10.5), on(14, 0), { color: INK, weight: 620 });
  const b = scene(on(14, 0), on(15, 0), me => { set(me); return (t, m) => { m.s.add(all.g); all.go(t); const p = (t - m.a) / BAR; m.eye = [mix(11, 9, p), mix(-6.4, -5, p), mix(15.4, 16.2, p)]; m.look = [mix(-.6, -.5, p), mix(1.2, .9, p), 0]; m.cam.fov = 40; m.lens = .14; m.roll = mix(-.09, -.05, p); }; });
  say(b, 'Quarters.', 104, 72, 170, on(14, 2.5), on(15, 0), { color: INK, weight: 620 });
  const c = scene(on(15, 0), on(16, 0), me => { set(me); return (t, m) => { m.s.add(all.g); all.go(t); const p = (t - m.a) / BAR, q = hand(t, on(15, 12), on(16, 1)); m.eye = [mix(-1, 1, p), mix(-3.5, -2.4, p), mix(20.5, 19, p) + q * 6]; m.look = [0, 1.55, 0]; m.cam.fov = 38; m.lens = .08; }; });
  say(c, 'Resize them *together*', 960, 60, 150, on(15, 0), on(16, 0) - .12, { color: INK, align: 'center', step: .06, weight: 600 });
}

/* ---- 16 to 17: thirds, with three keys ---- */
{
  const VIOLET = '#6d3bff', press = [on(16, 0), on(16, 3), on(16, 6)], s = scene(on(16, 0), on(17, 0), me => {
    me.background = col(VIOLET); me.s.fog = new T.Fog(VIOLET, 34, 70); me.s.add(floor(VIOLET, -.02, 600, .5)); me.from = [-7, 13, 9]; me.reach = 18; me.key.intensity = 1.55; me.lens = .12;
    const cap = solid('#17181c', .42, { envMapIntensity: .3 }), key = (t2, x, small) => { const g = new T.Group, m = new Slab(3, 3, 1.1, .5, cap, cap, { rim: .16 }), l = word(t2, small ? 150 : 190, '#ffffff', 560); l.scale.setScalar(.0085); l.position.set(0, .02, .012); m.add(l); g.add(m); m.position.z = 1.1; lie(g); g.position.set(x, 0, 6.4); me.s.add(g); return m; };
    const mods = [key('⌃', -8.4, 1), key('⌥', -5, 1)], keys = ['D', 'F', 'G'].map((k, i) => key(k, i * 3.4 - .2 + 1.2)), wins = ['notes', 'safari', 'photos'].map((n, i) => { const w = pane(pics[n], 6.1, 7.6, [11.7, 7.6], { d: .3, r: .3 }); w.position.set((i - 1) * 6.5 + .8, 3.9, 0); me.s.add(w); return w; });
    return (t, m) => { mods.forEach(k => k.position.z = .72); keys.forEach((k, i) => { k.position.z = 1.1 - .5 * punch(t, [press[i]], .16) - (t < press[i] ? .5 * hand(t, press[i] - .06, press[i]) : 0); }); wins.forEach((w, i) => { const p = toss(t, press[i], .4, .72); w.visible = t >= press[i]; w.position.y = mix(18, 3.92, p); w.rotation.x = -.5 * (1 - clamp(p)); }); const p = (t - m.a) / BAR, i = 1 - glide(t, m.a - .2, .5), q = hand(t, on(16, 12), on(17, 1)); m.eye = [mix(-3.4, 2.2, p), mix(6.8, 6, p) + i * 5 - q * 3.4, mix(23.5, 22, p) - q * 7]; m.look = [.4, 4.5 - q * 3, 0]; m.cam.fov = 40; };
  });
  say(s, 'Or just press *keys*', 960, 56, 150, on(16, 0), on(16, 12), { color: WHITE, align: 'center', step: SIX, weight: 600 });
}

/* ---- 17 to 19: the Dock ---- */
{
  const SKY = '#a9d8ff', up = on(17, 6), next = on(18, 3), away = on(18, 10), APPS = ['finder', 'safari', 'messages', 'mail', 'maps', 'photos', 'calendar', 'notes', 'music', 'settings'], S1 = 2.5, me = scene(on(17, 0), on(19, 0), me => {
    me.background = col(SKY); me.s.fog = new T.Fog(SKY, 30, 64); me.s.add(floor(SKY, -.4, 600, .45)); me.from = [-6, 12, 9]; me.reach = 18; me.key.intensity = 1.7;
    const g = new T.Group; me.s.add(g); const w = APPS.length * S1 + .9, dock = new Slab(w, 3.3, .5, .85, solid('#ffffff', .16, { transparent: true, opacity: .62, clearcoat: 1, envMapIntensity: .6 }), undefined, { rim: .16 }); dock.position.y = 1.35; g.add(dock);
    const icons = APPS.map((n, i) => { const m = new T.Mesh(new T.PlaneGeometry(S1, S1), new T.MeshBasicMaterial({ map: tex(`../dock/${n}.webp`), transparent: true, alphaTest: .4, toneMapped: false })); m.castShadow = true; m.position.set((i - 4.5) * S1, 1.4, .34); g.add(m); return m; }), X = icons[5].position.x, blue = solid('#0a7aff', .28, { clearcoat: .7 }), puck = Array.from({ length: 2 }, () => { const m = new Slab(.8, .8, .22, .27, blue, blue, { rim: .1 }); g.add(m); return m; });
    const list = [['shoal/hero-tall', 0], ['farland/hero-tall', 1], ['farland/shark-bay', 2]].map(([n]) => { const m = photo(n), f = pane(m, 5.6, 7.2, n.includes('tall') ? [5.6, 8.65] : [7.2, 7.2], { d: .22, r: .34 }); f.castShadow = true; g.add(f); return f; });
    const moves = [[up, [X, 1.2], [0, 2.6]], [next, [X - 2, 6.6], [4, 0]], [away, [X, 4.6], [0, -2.8]]];
    return (t, m) => {
      const o = toss(t, up, .46, .78) * (1 - spring(t, away, .3)), n = toss(t, next, .42, .8); list.forEach((f, i) => { const slot = ((i - n) % 3 + 3) % 3, d = slot > 2.02 ? slot - 3 : slot, side = d <= 1 ? d : 2 - d === 0 ? -1 : mix(1, -1, d - 1); const x = X + side * 6.1, z = 1.6 - Math.abs(side) * 1.6 - (d > 1 ? Math.sin((d - 1) * Math.PI) * 3 : 0); f.visible = o > .004; f.position.set(mix(X, x, o), mix(1.2, 7.4, o), mix(.5, z, o)); f.scale.setScalar(mix(.12, .9 + .12 * (1 - Math.abs(side)), clamp(o, 0, 1.2))); f.rotation.set(0, -side * .34 * o, (1 - o) * side * .5); });
      icons.forEach((q, i) => { const b = i === 5 ? .34 * punch(t, [up, away], .16) : 0; q.position.y = 1.4 + b; q.scale.setScalar(1 + b * .3); });
      const hit = moves.find(([h]) => t > h - .34 && t < h + .2); puck.forEach((q, i) => { q.visible = !!hit; if (!hit) return; const [h, [x, y], [dx, dy]] = hit, w2 = hand(t, h - .24, h + .12), k = fade(t, h - .3, h + .1, .07), l = Math.hypot(dx, dy), s = i ? 1 : -1; q.position.set(x + dx * w2 - dy / l * .55 * s, y + dy * w2 + dx / l * .55 * s, 2.6 + (1 - k) * 1.5); q.scale.setScalar(mix(.6, 1, k)); q.visible = k > .01; });
      const p = (t - m.a) / (2 * BAR), i = 1 - glide(t, m.a - .2, .5), r = glide(t, up - .15, .9) * (1 - glide(t, away - .05, .7)); m.eye = [X + mix(-6.5, 5.5, p) - i * 7, mix(2.6, 4.4, r), mix(13.5, 24.5, r)]; m.look = [X + mix(-1.6, -.6, p) - 3.9 * r - i * 5, mix(2.1, 5.6, r), 0]; m.cam.fov = 38; m.lens = .16; };
  });
  say(me, 'Swipe the *Dock*', 104, 80, 190, on(17, 0), on(17, 5), { color: INK, step: .07, weight: 620 }); say(me, 'Show.', 104, 80, 190, on(17, 6.5), on(18, 2), { color: INK, weight: 620 }); say(me, 'Next.', 104, 80, 190, on(18, 2.5), on(18, 9), { color: INK, weight: 620 }); say(me, 'Hide.', 104, 80, 190, on(18, 9.5), on(19, 0), { color: INK, weight: 620 });
}

/* ---- 19 to 20 and a half: another monitor ---- */
{
  const MINT = '#8fe3bd', steps = [on(19, 6), on(19, 10), on(20, 0), on(20, 3)], me = scene(on(19, 0), on(20, 8), me => {
    me.background = col(MINT); me.s.fog = new T.Fog(MINT, 90, 190); me.s.add(floor(MINT, -.9, 900, .5)); me.from = [-20, 40, 26]; me.reach = 46; me.wide = 8; me.key.intensity = 1.6; me.key.shadow.normalBias = .06;
    const mac = macbook({ wall: 'desert' }); mac.scale.setScalar(.86); mac.position.set(-19, 0, 9); mac.rotation.y = .32; me.s.add(mac); for (const k in mac.bars) mac.bars[k].set(0, { on: 0 });
    const g = new T.Group; g.position.set(13, 17.6, -6); g.rotation.y = -.13; me.s.add(g); const metal = solid('#b3b7be', .34, { metalness: .88, envMapIntensity: .9 }), back = new Slab(43, 25.6, 1.3, 1.1, solid('#08090a', .25, { envMapIntensity: .3 }), metal, { rim: .14 }); g.add(back); const d = desktop('reef', { size: [18, 10.4] }); d.scale.setScalar(2.32); d.position.z = .03; g.add(d); d.add('safari', 1.1, 1, 8.8, 6.6); d.add('music', 8, 2.7, 8.6, 6.2, .42);
    const neck = new Slab(8, 14, .7, .6, metal, metal, { rim: .1 }); neck.position.set(0, -13.2, -2.2); g.add(neck); const foot = lie(new Slab(14, 11, .5, 1.2, metal, metal, { rim: .12 })); foot.position.set(13, -.4, -6.6); foot.rotation.z = -.13; me.s.add(foot);
    // Everything on the screen gets darker and brighter together. The materials are its own, so no other scene changes.
    const shown = []; d.traverse(q => { if (!q.isMesh) return; const own = m => { const c = m.clone(); if (c.color) shown.push([c, c.color.clone()]); return c; }; q.material = Array.isArray(q.material) ? q.material.map(own) : own(q.material); }); const lamp = new T.PointLight('#7fd4ff', 0, 90, 1.6); lamp.position.set(12, 13, 9); me.s.add(lamp);
    return (t, m) => { const L = clamp(.1 + .3 * spring(t, steps[0], .3) + .25 * spring(t, steps[1], .3) + .2 * spring(t, steps[2], .3) + .15 * spring(t, steps[3], .3)); for (const [c, full] of shown) c.color.copy(full).multiplyScalar(mix(.03, 1, L ** 1.5)); lamp.intensity = 900 * L; mac.bars.l.set(L, { on: 1, shine: 1.2, fill: '#0a7aff' }); const p = (t - m.a) / (1.5 * BAR), i = 1 - glide(t, m.a - .2, .55); m.eye = [mix(-20, -6, p) - i * 16, mix(15, 18, p), mix(64, 69, p)]; m.look = [mix(-3, 0, p) - i * 10, mix(12, 13.6, p), 0]; m.cam.fov = 36; m.lens = .3; m.glow = .2; };
  });
  say(me, 'External', 104, 76, 112, on(19, 0), on(20, 7), { color: INK, weight: 620 }); say(me, 'monitors, *too*', 104, 190, 112, on(19, 2), on(20, 7), { color: INK, step: SIX * 2, weight: 620 });
}

/* ---- 20 and a half to 22: haptics. Every step can be felt ---- */
{
  const RED = '#ff4b33', a0 = on(20, 9), a1 = on(21, 13), N = 45, me = scene(on(20, 8), on(22, 0), me => {
    me.background = col(RED); me.s.fog = new T.Fog(RED, 26, 60); me.s.add(floor(RED, -.02, 600, .5)); me.from = [-7, 11, 6]; me.reach = 17; me.key.intensity = 1.6;
    const mat = solid('#ffffff', .4), geo = lie(new Slab(.34, 3.4, .5, .16, mat, mat, { rim: .1 })).geometry, list = Array.from({ length: N }, (_, i) => { const m = new T.Mesh(geo, [mat, mat]); m.castShadow = m.receiveShadow = true; m.position.x = (i - (N - 1) / 2) * .66; m.rotation.x = -Math.PI / 2; me.s.add(m); return m; }), dark = solid('#17181c', .3, { clearcoat: .7 }), knob = lie(new Slab(1.9, 1.9, .5, .62, dark, dark, { rim: .2 })); me.s.add(knob);
    return (t, m) => { const w = hand(t, a0, a1), x = mix(-12.4, 12.4, w), step = .66, tick = Math.abs(((x / step) % 1 + 1.5) % 1 - .5) * 2; list.forEach((q, i) => { const d = q.position.x - x, e = Math.exp(-(d * d) / 3.4), i5 = i % 5 === 2; q.position.y = .5 + e * 1.35; q.position.z = i5 ? 0 : .6; q.scale.set(1, i5 ? 1.35 : 1, 1); }); knob.position.set(x, 2.5 + (1 - tick) * .1, -.2); const i = 1 - glide(t, m.a - .2, .5), q = hand(t, on(21, 12), on(22, 1)); m.eye = [x * .62 - 3.4 + i * -8, 6.2 + q * 12, 12.4]; m.look = [x * .8 + .3, 1.1, -.3 * 1]; m.cam.fov = 40; m.lens = .2; m.focus = 13; };
  });
  say(me, 'Feel every *step*', 104, 80, 190, on(20, 8), on(21, 13), { color: WHITE, step: SIX * 2, weight: 620 });
}

/* ---- 22 to 26: the panel. The song takes a breath ---- */
{
  const click = [on(22, 8), on(24, 0), on(24, 10)], U = .02, PW = 320 * U, PH = 511 * U, me = scene(on(22, 0), on(26, 0), me => {
    me.background = col('#ebeae6'); me.skyUp = 'z'; me.soft = 7; me.from = [-6, 8, 13]; me.reach = 19; me.aim = [-5, -4, 0]; me.wide = 2.6; me.key.intensity = 1.8; const wall = new T.Mesh(new T.PlaneGeometry(200, 200), solid('#ebeae6', .95)); wall.position.z = -2.2; wall.receiveShadow = true; me.s.add(wall);
    const strip = new Slab(70, .74, .16, .05, solid('#ffffff', .4), undefined, { rim: .02 }); me.s.add(strip);
    const items = new T.Mesh(new T.PlaneGeometry(6, .74), unlit(paint(2400, 296, (c, w, h) => { c.font = '540 104px Int'; c.letterSpacing = '-2px'; c.textBaseline = 'middle'; c.fillStyle = INK; c.fillText('Sun 27 Dec  9:41', 860, h / 2 + 4); }), { depthWrite: false })); items.position.set(2.55, 0, .012); me.s.add(items);
    for (const [n, x, w, h] of [['wifi', .84, .4, .3], ['switch.2', 1.42, .33, .31]]) { const q = new T.Mesh(new T.PlaneGeometry(w, h), unlit(sign(n), { depthWrite: false })); q.position.set(x, 0, .014); me.s.add(q); }
    const lamp = new Slab(.76, .56, .004, .13, solid('#dcdde0', .5), undefined, { rim: .001 }); lamp.position.z = .006; lamp.castShadow = false; me.s.add(lamp); const G = 720, icon = paint(G, G, c => glyph(c, 0, G)), mark = new T.Mesh(new T.PlaneGeometry(.42, .42), unlit(icon, { depthWrite: false })); mark.position.z = .02; me.s.add(mark); let shown = 0;
    const hinge = new T.Group; hinge.position.set(0, -.52, .1); me.s.add(hinge); const body = new Slab(PW, PH, .2, 26 * U, solid('#f6f7f9', .5), undefined, { rim: .05 }); body.position.set(0, -PH / 2, 0); hinge.add(body);
    const sheet = (n, o = {}) => { const m = new T.Mesh(new T.PlaneGeometry(PW, PH), unlit(tex(`../live/panel-${n}.webp`), { depthWrite: false, ...o })); m.position.z = .008; body.add(m); return m; }, main = sheet('main'), editor = sheet('editor'); const set = new Slab(PW, PH, .02, 26 * U, face(tex('../live/panel-settings.webp')), solid('#f6f7f9'), { rim: .004 }); body.add(set); set.castShadow = false; const part = 1842 / 5906; set.material[0].map.repeat.y = part;
    const arrow = new T.Mesh(new T.PlaneGeometry(.62, .9), new T.MeshBasicMaterial({ map: paint(248, 360, c => { c.scale(17, 17); c.translate(1.2, 1.2); const q = new Path2D('M1 1v14.2l3.3-3.100 2.200 5.100 2.500-1.100-2.200-5h4.700z'); c.lineJoin = 'round'; c.lineWidth = 2.6; c.strokeStyle = '#fff'; c.stroke(q); c.fillStyle = '#000'; c.fill(q); }), transparent: true, alphaTest: .5, toneMapped: false })); arrow.castShadow = true; me.s.add(arrow);
    const on3 = (u, v) => [(u - .5) * PW, -.52 - v * PH], tile = on3(.755, .726), gear = on3(.097, .958);
    return (t, m) => {
      const o = spring(t, click[0], .42), q = Math.round(o * 400) / 400; if (q !== shown) { shown = q; glyph(icon.image.getContext('2d'), q, G); icon.needsUpdate = true; } lamp.visible = t > click[0];
      const h = toss(t, click[0] + .02, .5, .74); hinge.visible = t > click[0]; hinge.rotation.x = -1.75 * (1 - h); hinge.scale.setScalar(mix(.7, 1, clamp(h)));
      const e = clamp((t - click[1]) / .1); editor.material.opacity = e; main.material.opacity = 1 - e; const s2 = spring(t, click[2], .34); set.visible = s2 > .001; set.position.set(0, 0, .03); set.material[0].map.offset.y = 1 - part - (1 - part) * .8 * hand(t, on(24, 14), on(26, 2)); set.set(Math.max(.9, PW * s2), PH); set.position.x = (PW - Math.max(.9, PW * s2)) / 2;
      const p1 = hand(t, on(22, 1), click[0] - .06), p2 = hand(t, on(23, 6), click[1] - .1), p3 = hand(t, on(24, 4), click[2] - .06); let a = mixes(mixes(mixes([1.9, -1.25], [.06, -.04], p1), tile, p2), gear, p3); const gone = clamp((t - click[2] - .3) / .12), d = click.reduce((n, c) => Math.max(n, fade(t, c - .05, c + .05, .05)), 0); arrow.visible = gone < 1; arrow.position.set(a[0] + .22, a[1] - .36, .75 - d * .3 + gone * 2); arrow.scale.setScalar(mix(.62, 1, clamp((t - click[0]) / .5)) * (1 - gone * .4));
      const r = glide(t, click[0] - .06, 1.15), p = (t - m.a) / (4 * BAR), z = hand(t, on(25, 4), on(26, 1)), i = 1 - glide(t, m.a - .1, .7);
      m.eye = [mix(-1.1, mix(-7.3, -1.9, glide(t, on(23, 0), 5)), r) - i * 1.2, mix(-.75, mix(-7.6, -4.4, glide(t, on(23, 0), 5)), r) - z * 3, mix(4.4 - .5 * clamp((t - m.a) / 1), 17.2, r) - z * 5]; m.look = [mix(.1, -5.2, r) + z * 5, mix(-.06, -5.35, r) - z * 1, 0]; m.cam.fov = 38; m.lens = mix(.05, .1, r); m.roll = mix(-.05, 0, r);
    };
  });
  say(me, 'It lives in your', 104, 660, 170, on(22, 0), on(22, 8) - .04, { color: INK, step: .07, weight: 620 }); say(me, '*menu* *bar*', 104, 836, 170, on(22, 3), on(22, 8) - .04, { color: INK, step: .07 });
  say(me, 'Everything', 104, 360, 148, on(23, 0), on(24, 0) - .1, { color: INK, weight: 620 }); say(me, 'one click *away*', 104, 516, 148, on(23, 2), on(24, 0) - .1, { color: INK, step: .08, weight: 620 });
  say(me, 'Pick the', 104, 360, 148, on(24, 0), on(24, 10), { color: INK, step: .07, weight: 620 }); say(me, '*corners*', 104, 516, 148, on(24, 2), on(24, 10), { color: INK });
  say(me, 'Tune', 104, 360, 148, on(24, 11), on(25, 7), { color: INK, weight: 620 }); say(me, 'every *detail*', 104, 516, 148, on(24, 13), on(25, 7), { color: INK, step: .08, weight: 620 });
}

/* ---- 26 to 28 and three quarters: eleven actions, one on every beat ---- */
const ACTIONS = [['speaker.slash.fill', 'Mute Sound', '#ff6a1f'], ['mic.slash.fill', 'Mute Microphone', '#e0318c'], ['playpause.fill', 'Play or Pause', '#ff3b69'], ['forward.fill', 'Next Track', '#7a3dff'], ['rectangle.3.group', 'Mission Control', '#1b5cff'], ['macwindow.on.rectangle', 'App Windows', '#0a93d6'], ['menubar.dock.rectangle', 'Show Desktop', '#0b8f8a'], ['magnifyingglass', 'Spotlight', '#1f9d55'], ['camera.viewfinder', 'Screenshot', '#f0a400'], ['lock.fill', 'Lock Screen', '#d8452e'], ['moon.fill', 'Sleep Display', '#2a2f6b']];
const SIZES = { 'speaker.slash.fill': [161, 188], 'mic.slash.fill': [124, 151], 'playpause.fill': [258, 142], 'forward.fill': [228, 142], 'rectangle.3.group': [246, 164], 'macwindow.on.rectangle': [178, 143], 'menubar.dock.rectangle': [169, 131], magnifyingglass: [179, 172], 'camera.viewfinder': [183, 172], 'lock.fill': [144, 172], 'moon.fill': [140, 142] };
{
  const STEP = 12, beat = ACTIONS.map((_, i) => on(26, i * 4)), me = scene(on(26, 0), on(28, 12), me => {
    me.skyUp = 'z'; me.soft = 7; me.from = [-6, 8, 12]; me.reach = 13; me.key.intensity = 1.75; me.lens = .1; const wall = new T.Mesh(new T.PlaneGeometry(600, 200), solid('#ffffff', .95)); wall.position.z = -4; wall.receiveShadow = true; me.s.add(wall);
    const tiles = ACTIONS.map(([n, , c]) => { const g = new T.Group, m = new Slab(6.2, 6.2, .9, 1.4, solid('#f3f4f6', .5, { envMapIntensity: .3 }), undefined, { rim: .2 }), [w, h] = SIZES[n], k = 2.9 / Math.sqrt(w * h), q = new T.Mesh(new T.PlaneGeometry(w * k, h * k), unlit(sign(n), { depthWrite: false })); q.position.z = .012; m.add(q); g.add(m); me.s.add(g); return g; }), colors = ACTIONS.map(a => col(a[2]));
    return (t, m) => { const n = clamp(Math.floor((t - m.a) / (4 * SIX) + 1e-6), 0, 10), at = beat.slice(1).reduce((s, b) => s + glide(t, b - .1, .26), 0), c = n ? blend(colors[n - 1], colors[n], (t - beat[n]) / .05) : colors[0]; m.background.copy(c); wall.material.color.copy(c); m.aim = [at * STEP, 0, 0]; wall.position.x = at * STEP; const pop = punch(t, beat, .12);
      tiles.forEach((g, i) => { const d = i - at; g.visible = Math.abs(d) < 1.6; g.position.set(i * STEP, 1.1 + Math.sin(d * 1.3) * (i % 2 ? 3 : -3), 0); g.rotation.set((i % 2 ? -.5 : .5) * d + .06 * pop, d * 1.5 - .18 + .1 * (t - beat[n]) / (4 * SIX), d * (i % 2 ? .5 : -.5)); g.scale.setScalar(1 + .06 * pop); }); m.eye = [at * STEP, .4, 21 - pop * .7]; m.look = [at * STEP, -.35, 0]; m.cam.fov = 38; };
  });
  ACTIONS.forEach(([, name], i) => say(me, name.replaceAll(' ', '\u00a0'), 960, 838, 150, beat[i], beat[i] + 4 * SIX, { color: WHITE, align: 'center', quick: .17, weight: 640, cut: true }));
}

/* ---- 28 and three quarters to the end: every edge, and the trackpad turns into the icon ---- */
{
  const start = on(28, 12), turn = on(29, 12), end = on(30, 0), lights = stabs(29), me = scene(start, 99, me => {
    me.background = col('#ebeae6'); me.skyUp = 'z'; me.soft = 7; me.from = [-6, 8, 12]; me.reach = 14; me.wide = 2.8; me.key.intensity = 1.8; me.lens = .08; const wall = new T.Mesh(new T.PlaneGeometry(400, 400), solid('#ebeae6', .95)); wall.position.z = -4; wall.receiveShadow = true; me.s.add(wall);
    const g = new T.Group; me.s.add(g); const white = solid('#f1f2f4', .5, { envMapIntensity: .3 }), pad = new Slab(16, 10, .45, 1.4, white, undefined, { rim: .16 }), back = new Slab(16, 10, .45, 1.4, face(tex('art/icon.webp')), white, { rim: .05 }); pad.position.z = .4; back.position.z = -.4; back.rotation.y = Math.PI; g.add(pad, back);
    const TEAL = '#0c7d83', edges = { r: bar(.92, 6.2, { ta: .06, fill: TEAL }), t: bar(12.2, .92, { ta: .06, fill: TEAL }), l: bar(.92, 6.2, { ta: .06, fill: TEAL }), b: bar(12.2, .92, { ta: .06, fill: TEAL }) }, K = ['r', 't', 'l', 'b']; edges.r.position.set(7.12, 0, .012); edges.l.position.set(-7.12, 0, .012); edges.t.position.set(0, 4.12, .012); edges.b.position.set(0, -4.12, .012); K.forEach(k => pad.add(edges[k])); const moon = new T.Mesh(new T.PlaneGeometry(2.9 * 140 / 141, 2.9 * 142 / 141), unlit(sign('moon.fill'), { depthWrite: false })); moon.position.z = .014; pad.add(moon);
    return (t, m) => {
      const o = toss(t, start - .02, .42, .8), f = hand(t, turn, end + .06), land = t < end ? 0 : Math.exp(-(t - end) / .16) * Math.sin((t - end) * 26), w = mix(mix(6.2, 16, o), 6.2, f), h = mix(mix(6.2, 10, o), 6.2, f); pad.set(w, h); back.set(w, h); moon.material.opacity = 1 - clamp((t - start) / .1); moon.visible = t < start + .1;
      K.forEach((k, i) => { edges[k].visible = t > start + .1; edges[k].scale.setScalar(1); edges[k].set(clamp(spring(t, lights[i] - .02, .26)), { on: t > lights[i] - .02 ? 1 : 0, ta: .06 * clamp((t - start - .15) / .15) }); }); pad.visible = f < .52; back.visible = f > .48;
      const hits = punch(t, lights, .12) * (t < turn ? 1 : 0), k = [...lights].filter(q => t >= q).length - 1, dx = [1, 0, -1, 0][Math.max(0, k)], dy = [0, 1, 0, -1][Math.max(0, k)]; const calm = t > end ? t - end : 0; g.rotation.set(-dy * hits * .09 - .04 * Math.sin(calm * .8) * clamp(calm), Math.PI * f + dx * hits * .1 + .05 * Math.sin(calm * .7) * clamp(calm), 0); g.position.set(0, mix(1.0, 2.35, f), Math.sin(f * Math.PI) * 3.4 + land * .9); g.scale.setScalar(mix(1, 1.04, f));
      const p = t - start; m.eye = [0, mix(.4, 0, clamp(p / 2)), 21 - .22 * p]; m.look = [0, -.35, 0]; m.cam.fov = 38;
    };
  });
  say(me, 'All from the *edge*', 960, 470 - 95, 130, on(29, 0) - .02, turn, { color: INK, align: 'center', step: [0, SIX * 3, SIX * 6, SIX * 10], weight: 620 });
  say(me, 'GlassEdge', 960, 640, 172, end, 99, { color: INK, align: 'center', weight: 640, quick: .5 }); say(me, 'Control your Mac from the *edge*', 960, 846, 58, end + SIX * 3, 99, { color: '#5b5c60', align: 'center', step: .045, weight: 500 });
}
