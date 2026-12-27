// The parts of the page that work: the trackpad at the top, and the windows you can swipe.
// line.js draws the sliders. It is the same file that draws them in the film and in the pictures.
(() => {
  const $ = id => document.getElementById(id), all = (s, from = document) => [...from.querySelectorAll(s)];
  const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t;
  const soft = x => { x = clamp(x); return x * x * (3 - 2 * x); };
  const calm = matchMedia('(prefers-reduced-motion: reduce)');

  // A spring without a bounce. It always starts from where it is now, so it can be stopped and turned around at any time.
  const spring = (x, response = .32) => ({
    x, to: x, v: 0, response,
    set(y) { this.x = this.to = y; this.v = 0; },
    step(dt) {
      const w = 2 * Math.PI / this.response, d = this.x - this.to, n = this.v + w * d, e = Math.exp(-w * dt);
      this.x = this.to + (d + n * dt) * e; this.v = (this.v - w * n * dt) * e;
      if (Math.abs(this.x - this.to) < .0005 && Math.abs(this.v) < .005) this.set(this.to);
      return this.x !== this.to;
    },
  });
  // Calls draw(dt) once per frame for as long as it returns true.
  const loop = draw => { let on = false, last = 0; const frame = now => { const dt = clamp((now - last) / 1000, 0, .05); last = Math.max(last, now); on = draw(dt); if (on) requestAnimationFrame(frame); }; return () => { if (on) return; on = true; last = performance.now() - 16; requestAnimationFrame(frame); }; };

  /* ---------------- the trackpad ---------------- */
  const line = globalThis.edgeLine, LOOK = 'glass', pad = $('pad'), lines = $('lines'), wave = $('wave'), hero = $('hero'), stage = $('stage');
  const NAMES = { r: 'Volume', l: 'Brightness', t: 'Keyboard light' }, SONGS = [['Low Tide', 'Harbour Lights'], ['Winter Road', 'Northern Rooms'], ['Shallow Water', 'Harbour Lights']];
  const level = { r: spring(.64, .3), l: spring(.8, .3), t: spring(.5, .3) }, shown = { r: spring(0, .24), l: spring(0, .24), t: spring(0, .24) }, press = { r: spring(0, .22), l: spring(0, .22), t: spring(0, .22) };
  const sound = spring(0, .5), near = spring(1, .4); // how much of the wave is seen; whether the trackpad is on the screen
  let run = 0, energy = 0; // where the rings of the wave are, and how fast they move
  let muted = false, song = 0, playing = true, active = null, size, box;

  function measure() {
    const w = pad.clientWidth, h = pad.clientHeight, s = w * .058, g = w * .02, k = Math.min(3, devicePixelRatio || 1), W = hero.clientWidth, H = hero.clientHeight, k2 = Math.min(2, k);
    size = { w, h, s, g, k, W, H, k2 };
    box = { r: [w - g - s, g * 2 + s, s, h - 4 * g - 2 * s], l: [g, g * 2 + s, s, h - 4 * g - 2 * s], t: [g * 2 + s, g, w - 4 * g - 2 * s, s] };
    lines.width = Math.round(w * k); lines.height = Math.round(h * k); wave.width = Math.round(W * k2); wave.height = Math.round(H * k2);
    const at = e => { const a = e.getBoundingClientRect(), b = hero.getBoundingClientRect(); return { l: a.left - b.left, t: a.top - b.top, r: a.right - b.left, b: a.bottom - b.top }; };
    size.pad = at(pad); size.words = at($('words')); size.edges = at($('edges'));
    wake();
  }

  function drawPad() {
    const c = lines.getContext('2d'), { w, h, s, g, k } = size; c.setTransform(k, 0, 0, k, 0, 0); c.clearRect(0, 0, w, h);
    for (const e of 'rlt') line.idle(c, LOOK, box[e], 1 - shown[e].x);
    for (const at of [[g + s / 2, g + s / 2], [g + s / 2, h - g - s / 2], [w - g - s / 2, h - g - s / 2]]) line.corner(c, LOOK, at, s);
    for (const e of 'rlt') line.draw(c, LOOK, box[e], { v: level[e].x, press: clamp(press[e].x), alpha: clamp(shown[e].x), k });
  }

  // Dots on paper. The louder, the wider the rings of sound spread from the right edge.
  const SHADES = Array.from({ length: 25 }, (_, i) => { const p = i / 24, a = p < .5 ? [[196, 209, 230], [128, 174, 250]] : [[128, 174, 250], [10, 122, 255]], q = p < .5 ? p * 2 : p * 2 - 1; return `rgb(${a[0].map((v, j) => Math.round(mix(v, a[1][j], q)))})`; });
  function drawWave() {
    const c = wave.getContext('2d'), { W, H, k2, pad: p, words, edges, w } = size; c.setTransform(k2, 0, 0, k2, 0, 0); c.clearRect(0, 0, W, H);
    const loud = level.r.x * sound.x; if (loud < .01) return;
    const side = W > 860, gap = w * .037, biggest = gap * .43, ox = p.r - w * .05, oy = (p.t + p.b) / 2, half = (p.b - p.t) * .3, far = w * mix(.12, .62, loud), long = w * .2, dots = SHADES.map(() => new Path2D);
    for (let j = 0, y = gap * .4; y < H; j++, y += gap * .88) for (let x = (j % 2 ? .5 : 0) * gap + gap * .3; x < W + gap; x += gap) {
      if (x > p.l - 4 && x < p.r + 4 && y > p.t - 4 && y < p.b + 4) continue;
      const d = Math.hypot(x - ox, Math.max(0, Math.abs(y - oy) - half));
      let v = Math.exp(-((d / far) ** 2) * .9) * (.42 + .58 * (.5 + .5 * Math.cos((d - run) / long * 2 * Math.PI))) * mix(.45, 1.1, loud);
      // It never runs through words.
      v *= side ? soft((x - words.r + 10) / (w * .2)) : soft((y - words.b - 6) / 70); v *= soft((edges.t + 6 - y) / 60) * soft((y - 58) / 60);
      if (v < .035) continue; const r = biggest * clamp(v) ** .8, q = dots[Math.round(clamp(v) ** .8 * 24)]; q.moveTo(x + r, y); q.arc(x, y, r, 0, 7);
    }
    dots.forEach((q, i) => { c.fillStyle = SHADES[i]; c.fill(q); });
  }

  let waveKey = '';
  const wake = loop(dt => {
    let more = false; for (const s of [...Object.values(level), ...Object.values(shown), ...Object.values(press), sound, near]) more = s.step(dt) || more;
    if (energy > 0) { energy = calm.matches ? 0 : energy * Math.exp(-dt / .5); if (energy < .02) energy = 0; run += energy * size.w * 1.1 * dt; more ||= energy > 0; }
    drawPad();
    const key = [level.r.x, sound.x, run, size.W, size.H, size.w].join(); if (key !== waveKey) { waveKey = key; drawWave(); }
    // 80 % is how the page normally looks. More makes the paper whiter, less makes everything darker.
    $('dim').style.opacity = (clamp((.8 - level.l.x) / .8) * .42 * near.x).toFixed(3); $('keys-on').style.opacity = level.t.x.toFixed(3);
    return more;
  });

  let told = '';
  function say(big, small, icon) { const [b, s] = $('value').children; if (told === big + small + icon) return; told = big + small + icon; if (icon) b.innerHTML = `<svg><use href="#${icon}"/></svg>`; else b.textContent = big; s.textContent = small; }
  const percent = e => Math.round(level[e].to * 100) + '%';
  let quiet; const rest = (ms = 1600) => { clearTimeout(quiet); quiet = setTimeout(() => say('', 'Slide an edge'), ms); };

  /** Shows what one edge does. Everything that belongs to another edge goes away. */
  function show(e) {
    clearTimeout(quiet); active = e; for (const k of 'rlt') shown[k].to = +(k === e);
    sound.to = +(e === 'r' && !muted); $('keys').classList.toggle('on', e === 't'); $('song').classList.toggle('on', e === 'b'); all('[data-show]').forEach(b => b.classList.toggle('on', b.dataset.show === e)); wake();
  }
  function change(e, v, now = true) {
    v = clamp(v); const before = level[e].to; if (now) level[e].set(v); else level[e].to = v;
    if (e === 'r') { if (muted) mute(false, false); energy = Math.max(energy, clamp(Math.abs(v - before) * 14, .25, 1)); }
    say(percent(e), NAMES[e]); const z = zone(e), n = Math.round(v * 100); if (+z.getAttribute('aria-valuenow') !== n) z.setAttribute('aria-valuenow', n); z.setAttribute('aria-valuetext', n + '%'); wake();
  }
  function mute(on, tell = true) { muted = on; $('corner').setAttribute('aria-pressed', on); if (!tell) { sound.to = 1; return; } show(on ? 'c' : 'r'); if (on) for (const k of 'rlt') shown[k].to = +(k === 'r'); all('[data-show]').forEach(b => b.classList.toggle('on', b.dataset.show === 'c')); if (!on) energy = 1; say('', on ? 'Sound off' : 'Sound on', on ? 'i-mute' : 'i-sound'); rest(); }
  function skip(by) {
    show('b'); if (by) { song = (song + by + SONGS.length) % SONGS.length; playing = true; } else playing = !playing;
    paint(); say('', by ? (by > 0 ? 'Next track' : 'Previous track') : playing ? 'Playing' : 'Paused', by ? (by > 0 ? 'i-next' : 'i-prev') : 'i-play'); $('told').textContent = `${playing ? 'Playing' : 'Paused'}: ${SONGS[song].join(', ')}`;
    const hit = all('[data-song]')[by + 1]; hit.classList.add('hit'); setTimeout(() => hit.classList.remove('hit'), 260); rest();
  }
  function paint() { all('.cover img').forEach((im, i) => im.classList.toggle('on', i === song)); const [name, by, track] = $('song').querySelector('.about').children; name.textContent = SONGS[song][0]; by.textContent = playing ? SONGS[song][1] : 'Paused'; track.firstElementChild.style.transform = `scaleX(${[.18, .46, .3][song]})`; }
  const zone = e => pad.querySelector(`[data-edge="${e}"]`);

  for (const e of 'rlt') {
    const z = zone(e), tall = e !== 't'; let id = null, off = 0, pull = null;
    const ends = () => [0, 1].map(v => line.where(LOOK, box[e], v)[tall ? 1 : 0]), at = ev => { const r = pad.getBoundingClientRect(); return tall ? ev.clientY - r.top : ev.clientX - r.left; };
    const move = ev => { const [a, b] = ends(); change(e, (at(ev) + off - a) / (b - a)); };
    z.addEventListener('pointerdown', ev => {
      if (id !== null || ev.button) return; id = ev.pointerId; z.setPointerCapture(id); stop(); show(e); press[e].to = 1;
      // A finger on the knob keeps its place on it. A finger anywhere else pulls the knob to itself.
      const [a, b] = ends(); off = mix(a, b, level[e].x) - at(ev); if (Math.abs(off) > size.s * .9) { const from = off, start = performance.now(); clearInterval(pull); if (calm.matches) off = 0; else { pull = setInterval(() => { const p = clamp((performance.now() - start) / 140); off = from * (1 - p) ** 3; if (id !== null) move(ev); if (p === 1) clearInterval(pull); }, 8); } z.addEventListener('pointermove', m => { ev = m; }, { signal: (z.stop = new AbortController).signal }); }
      move(ev);
    });
    z.addEventListener('pointermove', ev => { if (ev.pointerId === id) move(ev); });
    const up = ev => { if (ev.pointerId !== id) return; id = null; clearInterval(pull); z.stop?.abort(); press[e].to = 0; rest(); wake(); };
    z.addEventListener('pointerup', up); z.addEventListener('pointercancel', up);
    z.addEventListener('keydown', ev => {
      const step = { ArrowUp: .05, ArrowRight: .05, ArrowDown: -.05, ArrowLeft: -.05, PageUp: .2, PageDown: -.2, Home: -1, End: 1 }[ev.key]; if (!step) return;
      ev.preventDefault(); stop(); show(e); change(e, Math.round((level[e].to + step) * 20) / 20); rest();
    });
  }

  // The bottom edge: tap a third of it, or swipe along it.
  { let from = null, swiped = false; const m = $('media');
    m.addEventListener('pointerdown', ev => { from = ev.clientX; swiped = false; });
    addEventListener('pointerup', ev => { if (from !== null && Math.abs(ev.clientX - from) > 30) { swiped = true; stop(); skip(ev.clientX > from ? 1 : -1); setTimeout(() => swiped = false); } from = null; });
    addEventListener('pointercancel', () => from = null);
    all('button', m).forEach(b => b.addEventListener('click', () => { if (swiped) return; stop(); skip(+b.dataset.song); })); }

  // A corner wants two taps, as on the Mac. The keyboard and screen readers need only one press.
  { let last = -1e4; $('corner').addEventListener('click', ev => { stop(); if (ev.detail === 0 || performance.now() - last < 600) { last = -1e4; mute(!muted); } else { last = performance.now(); say('', 'Tap once more'); rest(1200); } }); }

  /* ---- what the buttons below the trackpad play, and the short start of the page ---- */
  let film = 0; const stop = () => { film++; for (const e of 'rlt') press[e].to = 0; };
  const sweep = (me, e, stops, each = 520) => new Promise(done => {
    show(e); if (calm.matches) { change(e, stops.at(-1)); return done(); }
    press[e].to = 1; const start = performance.now(), from = [level[e].x, ...stops];
    const frame = now => { if (me !== film) return; const p = clamp((now - start) / each, 0, stops.length), i = Math.min(stops.length - 1, Math.floor(p)), x = p - i; change(e, mix(from[i], from[i + 1], x < .5 ? 4 * x ** 3 : 1 - (2 - 2 * x) ** 3 / 2)); if (p < stops.length) requestAnimationFrame(frame); else { press[e].to = 0; wake(); done(); } }; requestAnimationFrame(frame);
  });
  const pause = ms => new Promise(r => setTimeout(r, ms));
  all('[data-show]').forEach(b => b.addEventListener('click', async () => {
    stop(); const me = film, e = b.dataset.show; if (e === 'c') return mute(!muted); if (e === 'b') return skip(1);
    await sweep(me, e, { r: [.2, .7], l: [.3, .8], t: [.05, 1] }[e]); if (me === film) rest();
  }));
  async function begin() {
    if (calm.matches) { show('r'); say('', 'Slide an edge'); return; }
    const me = film, go = async (e, stops, each) => { if (me === film) await sweep(me, e, stops, each); };
    level.t.set(.05); await pause(500); if (me !== film) return; await go('t', [1], 850); await pause(120); await go('l', [.36, .8], 520); if (me !== film) return; skip(1); await pause(900); if (me !== film) return;
    level.r.set(.1); await go('r', [.68], 900); if (me === film) rest(900);
  }

  addEventListener('pagehide', stop);
  new ResizeObserver(measure).observe(hero); measure(); paint();
  // A dark page would be strange further down, so it only stays dark while the trackpad can be seen.
  new IntersectionObserver(([i]) => { near.to = +i.isIntersecting; wake(); }).observe(stage);
  Promise.all([document.fonts?.ready, ...all('.keys img').map(i => i.decode().catch(() => {}))]).then(() => { measure(); const start = () => { if (document.hidden) return; document.removeEventListener('visibilitychange', start); scrollY < 200 ? begin() : show('r'); }; document.addEventListener('visibilitychange', start); start(); });

  /* ---------------- the windows ---------------- */
  const desk = $('desk'), target = $('target'), divider = $('divider'), wins = {};
  const PLACES = { u: 'Fills the screen', l: 'Left half', r: 'Right half', ul: 'Top left quarter', ur: 'Top right quarter', dl: 'Bottom left quarter', dr: 'Bottom right quarter' };
  // Free places are in parts of the desktop. They are what a window goes back to.
  const FREE = { note: { x: .1, y: .16, w: .44, h: .66 }, photo: { x: .56, y: .2, w: .32, h: .62 } }, FREE_TALL = { note: { x: .06, y: .1, w: .7, h: .5 }, photo: { x: .4, y: .46, w: .52, h: .46 } };
  let area, split = .5, front = 'photo', touched = false, high = 2;
  for (const el of all('.win')) { const n = el.dataset.win; wins[n] = { n, el, bar: el.querySelector('.bar'), place: n === 'note' ? 'l' : null, free: null, ...Object.fromEntries(['x', 'y', 'w', 'h'].map(k => [k, spring(0, .34)])) }; }

  const frameOf = p => { const { x, y, w, h, g } = area, a = (w - g) * split, b = (h - g) / 2, L = p.includes('l'), R = p.includes('r'), U = p.length > 1 && p[0] === 'u', D = p.length > 1 && p[0] === 'd'; return { x: R ? x + a + g : x, y: D ? y + b + g : y, w: L ? a : R ? w - g - a : w, h: U || D ? b : h }; };
  const goal = w => w.place ? frameOf(w.place) : { x: w.free.x * area.W, y: w.free.y * area.H, w: w.free.w * area.W, h: w.free.h * area.H };
  const put = (w, f, now) => { for (const k in f) now ? w[k].set(f[k]) : w[k].to = f[k]; };
  const paired = () => { const s = Object.values(wins), L = s.find(w => w.place === 'l'), R = s.find(w => w.place === 'r'); return L && R && [L, R]; };
  const wakeDesk = loop(dt => {
    let more = false; for (const w of Object.values(wins)) { w.drag?.(); for (const k of ['x', 'y', 'w', 'h']) { const s = w[k], far = s.x !== s.to; if (far) { s.step(dt); if (Math.abs(s.x - s.to) < .05 && Math.abs(s.v) < 2) s.set(s.to); more ||= s.x !== s.to; } } w.drag?.(); w.el.style.transform = `translate(${w.x.x}px,${w.y.x}px)`; w.el.style.width = w.w.x + 'px'; w.el.style.height = w.h.x + 'px'; }
    const two = paired(); divider.hidden = !two; if (two) { divider.style.transform = `translate(${two[1].x.x - area.g / 2}px,${area.y}px)`; divider.style.height = area.h + 'px'; }
    return more;
  });
  function lay(now = true) {
    const W = desk.clientWidth, H = desk.clientHeight, u = Math.max(W * .0112, 9.5), g = Math.round(u * .8), top = u * 2.6; desk.style.setProperty('--u', u + 'px'); area = { W, H, u, g, x: g, y: top + g, w: W - 2 * g, h: H - top - 2 * g };
    const free = H > W ? FREE_TALL : FREE; for (const w of Object.values(wins)) { if (!w.moved) w.free = { ...free[w.n] }; put(w, goal(w), now); } wakeDesk();
  }
  function raise(w) { front = w.n; w.el.style.zIndex = ++high; divider.style.zIndex = high + 1; target.style.zIndex = high; w.el.style.zIndex = high + 1; $('front').textContent = { note: 'Notes', photo: 'Photos' }[front]; mark(); }
  const mark = () => all('[data-go]').forEach(b => b.classList.toggle('on', b.dataset.go === wins[front].place));
  function place(w, p) {
    const back = p === 'd'; if (back && !w.place) return tell('Already free'); if (!back) { if (w.place === p) return tell(PLACES[p]); }
    if (!paired()) split = .5; w.place = back ? null : p; const s = calm.matches; put(w, goal(w), s); const two = paired(); if (two) two.forEach(q => put(q, goal(q), s));
    mark(); wakeDesk(); tell(back ? 'Old size' : PLACES[p]);
  }
  const tell = t => { $('moved').textContent = { note: 'Notes: ', photo: 'Photos: ' }[front] + t; };
  function aim(p, w) { const f = p && p !== 'd' ? frameOf(p) : null; target.classList.toggle('on', !!f); if (!f) return; Object.assign(target.style, { transform: `translate(${f.x}px,${f.y}px)`, width: f.w + 'px', height: f.h + 'px' }); if (!calm.matches && target.p !== p) target.animate([{ scale: '.97' }, { scale: '1' }], { duration: 220, easing: 'cubic-bezier(.23,1,.32,1)' }); target.p = p; }

  // Which way two fingers went. The same numbers as in the app, see EdgeKit/Sources/EdgeKit/SwipeTracker.swift.
  const WAYS = [['r', 0, 27], ['ur', 45, 18], ['u', 90, 27], ['ul', 135, 18], ['l', 180, 27], ['dl', -135, 18], ['d', -90, 27], ['dr', -45, 18]];
  const tracker = () => { let x = 0, y = 0, now = null; const gap = (a, b) => { const d = Math.abs(a - b) % 360; return Math.min(d, 360 - d); }; return (dx, dy) => {
    x += dx; y += dy; const long = Math.hypot(x, y); if (long > 90) { x *= 90 / long; y *= 90 / long; } if (long < 40) return now = null;
    const a = Math.atan2(y, x) * 180 / Math.PI; if (now && gap(a, now[1]) <= now[2] + 6) return now; return now = WAYS.reduce((m, s) => gap(a, s[1]) - s[2] < gap(a, m[1]) - m[2] ? s : m); }; };

  // A web page isn't told when the fingers leave the trackpad. The swipe is over when it stops, or when it only rolls out.
  let scrolled = 0, idleBar = null; addEventListener('wheel', ev => { if (!ev.defaultPrevented) scrolled = performance.now(); }, { passive: true }); addEventListener('scroll', () => scrolled = performance.now(), { passive: true });
  for (const w of Object.values(wins)) {
    let swipe = null, end; const finish = () => { clearTimeout(end); const p = swipe?.way?.[0]; aim(null); if (swipe && !swipe.done) { swipe.done = true; if (p) { const before = w.place; place(w, p); if (before === w.place) idleBar = w; } } };
    w.bar.addEventListener('pointermove', ev => { if (ev.movementX || ev.movementY) idleBar = null; });
    w.bar.addEventListener('wheel', ev => {
      // Somebody who scrolls the page over a window wants to go on scrolling.
      if (ev.ctrlKey || (!swipe && (performance.now() - scrolled < 260 || idleBar === w))) return; ev.preventDefault(); ev.stopPropagation(); touched = true;
      if (!swipe) { swipe = { track: tracker(), top: 0, fall: 0, last: 0, way: null, done: false }; raise(w); }
      const flip = ev.webkitDirectionInvertedFromDevice === false ? -1 : 1, unit = ev.deltaMode ? 16 : 1, dx = -ev.deltaX * flip * unit, dy = ev.deltaY * flip * unit, big = Math.hypot(dx, dy);
      if (!swipe.done) { swipe.way = swipe.track(dx, dy); aim(swipe.way?.[0], w); swipe.top = Math.max(swipe.top, big); swipe.fall = big < swipe.last ? swipe.fall + 1 : big > swipe.last ? 0 : swipe.fall; swipe.last = big; if (swipe.way && swipe.fall >= 4 && big < swipe.top * .5) finish(); }
      clearTimeout(end); end = setTimeout(() => { finish(); swipe = null; }, 130);
    }, { passive: false });

    // Drag by the title bar. A window that was put somewhere gets its old size back under the pointer.
    w.bar.addEventListener('pointerdown', ev => {
      if (ev.button || w.id != null) return; touched = true; raise(w); w.id = ev.pointerId; w.bar.setPointerCapture(w.id); const r = desk.getBoundingClientRect(), start = [ev.clientX, ev.clientY]; let px = ev.clientX - r.left, py = ev.clientY - r.top, gx = (px - w.x.x) / w.w.x, gy = py - w.y.x, going = false;
      const move = m => {
        if (m.pointerId !== w.id) return; const b = desk.getBoundingClientRect(); px = m.clientX - b.left; py = m.clientY - b.top; if (!going && Math.hypot(m.clientX - start[0], m.clientY - start[1]) < 4) return;
        if (!going) { going = true; if (w.place) { w.place = null; const f = goal(w); w.w.to = f.w; w.h.to = f.h; if (calm.matches) { w.w.set(f.w); w.h.set(f.h); } mark(); } w.drag = () => { w.x.set(px - gx * w.w.x); w.y.set(clamp(py - gy, area.y - area.g, area.H - 40)); }; } wakeDesk();
      };
      const up = m => { if (m.pointerId !== w.id) return; w.id = null; w.bar.removeEventListener('pointermove', move); w.bar.removeEventListener('pointerup', up); w.bar.removeEventListener('pointercancel', up); w.drag = null; if (going) { w.moved = true; const f = { w: w.w.to, h: w.h.to }; w.free = { x: (px - gx * f.w) / area.W, y: w.y.x / area.H, w: f.w / area.W, h: f.h / area.H }; put(w, goal(w)); wakeDesk(); } };
      w.bar.addEventListener('pointermove', move); w.bar.addEventListener('pointerup', up); w.bar.addEventListener('pointercancel', up);
    });
    w.el.addEventListener('pointerdown', () => { if (front !== w.n) raise(w); });
  }
  // The border between two windows moves both.
  const cut = v => { split = clamp(v, .28, .72); paired()?.forEach(w => put(w, frameOf(w.place), true)); divider.setAttribute('aria-valuenow', Math.round(split * 100)); wakeDesk(); };
  divider.addEventListener('pointerdown', ev => { if (ev.button) return; touched = true; divider.setPointerCapture(ev.pointerId); const from = ev.clientX, was = split, move = m => cut(was + (m.clientX - from) / (area.w - area.g)), up = () => { divider.removeEventListener('pointermove', move); divider.removeEventListener('pointerup', up); divider.removeEventListener('pointercancel', up); }; divider.addEventListener('pointermove', move); divider.addEventListener('pointerup', up); divider.addEventListener('pointercancel', up); });
  divider.addEventListener('keydown', ev => { const by = { ArrowLeft: -.04, ArrowRight: .04 }[ev.key]; if (by) { ev.preventDefault(); touched = true; cut(split + by); } });
  all('[data-go]').forEach(b => b.addEventListener('click', () => { touched = true; const w = wins[front]; raise(w); place(w, b.dataset.go); }));
  new ResizeObserver(() => lay()).observe(desk); lay(); raise(wins.photo);

  // Once, when the desktop is first seen: the photo window goes to its place, so that everybody knows what this is.
  new IntersectionObserver(async ([i], me) => { if (!i.isIntersecting) return; me.disconnect(); if (touched) return; await pause(500); if (touched) return; aim('r'); await pause(620); if (!touched) place(wins.photo, 'r'); aim(null); }, { threshold: .65 }).observe(desk);

  /* ---------------- the film ---------------- */
  // The cover has a title and one button. The controls of the video come when it plays, and the cover comes back at the end.
  { const film = document.querySelector('#screen video'), play = $('play'); film.controls = false; play.hidden = false;
    play.addEventListener('click', () => { play.classList.add('away'); $('screen').classList.add('on'); film.controls = true; film.play().catch(() => {}); film.focus({ preventScroll: true }); setTimeout(() => play.hidden = true, 220); });
    film.addEventListener('ended', () => { if (document.fullscreenElement) document.exitFullscreen(); film.controls = false; film.load(); play.hidden = false; play.classList.remove('away'); $('screen').classList.remove('on'); }); }

  /* ---------------- copy ---------------- */
  $('copy').addEventListener('click', async () => { const s = $('copy').querySelector('span'); try { await navigator.clipboard.writeText($('code').textContent); s.textContent = 'Copied'; } catch { getSelection().selectAllChildren($('code')); s.textContent = 'Press ⌘C'; } setTimeout(() => s.textContent = 'Copy', 1800); });
})();
