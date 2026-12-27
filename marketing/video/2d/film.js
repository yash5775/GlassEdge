// The flat film: every scene, in bars of the song. White paper, one trackpad, and what it does to the Mac.
import { on, SIX, BAR, stabs, clamp, mix, mixes, hand, spring, toss, glide, fade, way, punch, load, pic, loaded, paper, once, sign, INK, BLUE, shape, round, setScale, shadow, plain, lay, text, width, say, SIDE, strips, tip, trackpad, rings, pane, photo, arrow, glyph, surface } from './tools.js';

export const LENGTH = 60, W = 1920, H = 1080;
const beats = (a, b) => Array.from({ length: b - a }, (_, i) => stabs(a + i)).flat();
for (const n of ['notes', 'photos', 'music', 'calendar', 'safari', 'icon', 'trackpad', 'keys', 'letters']) load(n, `art/${n}.webp`);
for (const n of ['speaker.slash.fill', 'mic.slash.fill', 'playpause.fill', 'forward.fill', 'rectangle.3.group', 'macwindow.on.rectangle', 'menubar.dock.rectangle', 'magnifyingglass', 'camera.viewfinder', 'lock.fill', 'moon.fill']) load(n, `art/sym/${n}.png`);
for (const n of ['speaker.wave.2.fill', 'sun.max.fill', 'light.max', 'pause.fill', 'play.fill', 'backward.fill', 'wifi', 'switch.2']) load(n, `../../sym/${n}-w.png`);
for (const n of ['speaker.fill', 'speaker.wave.2.fill', 'speaker.wave.3.fill', 'sun.min.fill', 'sun.max.fill', 'light.min', 'light.max', 'backward.fill', 'playpause.fill', 'forward.fill']) load('line/' + n, `../../sym/line/${n}.png`);
const COVERS = ['shoal/andros', 'farland/iceland', 'farland/reef', 'shoal/lencois', 'farland/shark-bay', 'farland/exuma'], APPS = ['finder', 'safari', 'messages', 'mail', 'maps', 'photos', 'calendar', 'notes', 'music', 'settings'];
for (const n of [...COVERS, 'shoal/hero-wide', 'farland/hero-wide', 'shoal/hero-tall', 'farland/hero-tall']) load(n, `../../photos/${n}.jpg`);
for (const n of APPS) load('dock/' + n, `../dock/${n}.webp`);
for (const n of ['main', 'editor', 'settings']) load('panel/' + n, `../live/panel-${n}.webp`);

/* ---- where the trackpad is: middle x, middle y, width. It never turns and never tilts ---- */
const PLACES = [
  [on(1, 0) - .14, [960, 540, 1180], .7], [on(2, 0) - .16, [1150, 660, 980], .7], [on(3, 0) - .14, [624, 664, 1040], .7], [on(4, 0) - .16, [1348, 640, 936], .75],
  [on(6, 0) - .22, [960, 1096, 1040], .5], [on(8, 0) - .16, [1330, 786, 800], .7], [on(10, 0) - .16, [960, 540, 1300], .65], [on(11, 0) - .12, [292, 886, 376], .5],
  [on(13, 0) - .16, [1602, 706, 428], .7], [on(16, 0) - .16, [1602, 1420, 428], .5], [on(16, 9), [330, 1420, 452], .3], [on(17, 0) - .16, [330, 836, 452], .6], [on(19, 0) - .16, [384, 806, 560], .6],
  [on(20, 8) - .16, [960, 1060, 1560], .7], [on(22, 0) - .16, [960, 1800, 1560], .7], [on(26, 0) - .34, [960, 446, 1000], .52], [on(28, 12) - .14, [960, 540, 1240], .6]];
const place = t => way(t, [960, 1480, 1180], PLACES);
const scenes = [], scene = (a, b, draw) => scenes.push([a, b, draw]);
const at = (p, k, v) => { const [x, y] = tip(k, v), [px, py, w] = p; return [px - w / 2 + x * w, py - w / SIDE / 2 + y * w]; };

/* ---- 0 to 2: four words, then the trackpad and its four edges ---- */
scene(0, on(2, 0), (c, t, p, pad) => {
  say(c, t, 'Your Mac has', 960, 420, 230, .02, on(0, 6) - .03, { align: 'center', step: SIX });
  say(c, t, 'four hidden', 960, 420, 230, on(0, 6), on(1, 0) - .12, { align: 'center', step: SIX * 2 });
  // The trackpad comes in plain. Then all four edges open together, from the middle to both ends, in one soft movement.
  const v = mix(.3, 1, hand(t, on(1, 3), on(1, 12))), a = hand(t, on(1, 3), on(1, 7)) * (1 - hand(t, on(1, 14) - .04, on(2, 0) - .02)); pad.idle = hand(t, on(1, 4), on(1, 12)); for (const k of 'rtlb') pad[k] = { v, a, mid: true };
  pad.over = () => say(c, t, 'controls.', 960, 454, 170, on(1, 0) + .04, on(2, 0) - .12, { align: 'center' });
});

/* ---- 2 to 4: the right edge. The louder, the wider the sound spreads ---- */
{
  const level = t => mix(.12, 1, .34 * spring(t, on(2, 0), .5) + .22 * spring(t, on(2, 6), .45) + .22 * spring(t, on(2, 12), .45) + .22 * spring(t, on(3, 0), .45)), GAP = 46, hits = beats(2, 4), SHADES = Array.from({ length: 33 }, (_, i) => { const p = i / 32, q = p < .5 ? mixes([224, 230, 241], [140, 180, 255], p * 2) : mixes([140, 180, 255], [10, 122, 255], p * 2 - 1); return `rgb(${q.map(Math.round)})`; });
  scene(on(2, 0) - .1, on(4, 0), (c, t, p, pad) => {
    const L = level(t), [px, py, w] = p, h = w / SIDE, ox = px + w / 2 - w * .05, half = h * .3, words = t < on(3, 0) - .05 ? 1010 : 1560, seen = glide(t, on(2, 0) - .1, .5) * (1 - hand(t, on(4, 0) - .3, on(4, 0) - .02));
    // Dots on white. A ring of sound runs through them on every hit, from the edge that is being moved.
    for (let i = -1; i < W / GAP + 1; i++) for (let j = -1; j < H / GAP / .88 + 1; j++) {
      const x = (i + (j % 2 ? .5 : 0)) * GAP + 10, y = j * GAP * .88 + 14, d = Math.hypot(x - ox, Math.max(0, Math.abs(y - py) - half)); let v = 0;
      for (const b of hits) { const a = t - b; if (a < 0 || a > 1.3) continue; const q = (d - 40 - a * 1150) / (62 + a * 90); if (q > 3 || q < -3) continue; v += Math.exp(-q * q) * Math.exp(-a / .52); }
      v = clamp((v + .05 * (.5 + .5 * Math.sin(i * 2.4 + j * 1.7 + t * 5))) * mix(.42, 1.12, L)); const behind = clamp((330 - y) / 90) * clamp((words - x) / 140); v *= 1 - .72 * behind; const out = Math.max(Math.abs(x - px) - w / 2, Math.abs(y - py) - h / 2); if (out < -10) continue;
      c.beginPath(); c.arc(x, y, (3.2 + 16.5 * v) * seen, 0, 7); c.fillStyle = SHADES[Math.round(v ** .8 * 32)]; c.fill();
    }
    pad.r = { v: L, a: clamp((t - on(2, 0) + .12) / .12) * (1 - clamp((t - on(4, 0) + .12) / .12)), ends: ['speaker.fill', 'speaker.wave.3.fill', 'speaker.wave.2.fill'] }; pad.touch = [[...tip('r', L), fade(t, on(2, 0) - .06, on(4, 0) - .16, .1)]];
    pad.over = () => { say(c, t, 'Volume', 104, 48, 270, on(2, 0), on(3, 0) - .06, { weight: 640 }); say(c, t, 'on the *right* edge', 104, 56, 190, on(3, 0), on(4, 0) - .2); };
  });
}

/* ---- 4 to 6: the left edge. The picture gets dark ---- */
scene(on(4, 0) - .1, on(6, 0), (c, t, p, pad) => {
  const L = 1 - .93 * hand(t, on(4, 5), on(5, 3)), i = glide(t, on(4, 0) - .1, .6), o = hand(t, on(6, 0) - .26, on(6, 0) - .02);
  photo(c, 'shoal/hero-wide', mix(-760, 104, i) - o * 900, 348, 690, 584, 34, { at: [.5, .5], dark: (1 - L) * .9 });
  pad.l = { v: L, a: fade(t, on(4, 0) - .02, on(6, 0) - .2, .1), ends: ['sun.min.fill', 'sun.max.fill'] }; pad.touch = [[...tip('l', L), fade(t, on(4, 1), on(5, 9), .1)]];
  say(c, t, 'Brightness', 104, 56, 210, on(4, 0), on(5, 0) - .06, { weight: 640 }); say(c, t, 'on the *left*', 104, 56, 210, on(5, 0), on(6, 0) - .18);
});

/* ---- 6 to 8: the top edge. Light runs under the letters of a real MacBook keyboard ---- */
{
  // keys and letters are cut from the photo in ../../photos/macbook, 2522 x 848. The photo has no words on the keys at the bottom.
  const S = 1500 / 2550, WW = 1500, HH = 876 * S, X0 = 210, Y0 = 222, PAD = 30;
  const letters = () => once('letters', () => paper(2522, 848, c => { c.drawImage(pic('letters'), 0, 0); const o = { weight: 460, color: '#ffffff' }, word = (s, x, y, align) => text(c, s, x, y, 31, { ...o, align });
    word('shift', 45, 636); word('shift', 2476, 636, 'right'); word('fn', 45, 805); word('control', 271, 805, 'center'); word('option', 446, 805, 'center'); word('command', 641, 805, 'center'); word('command', 1720, 805, 'center'); word('option', 1913, 805, 'center');
    c.strokeStyle = '#fff'; c.lineWidth = 1.5; c.lineCap = c.lineJoin = 'round'; const up = 'M4 9l4-4 4 4', alt = 'M2 4h3.5l5 9H14M9.5 4H14', cmd = 'M6 6V4.2A1.8 1.8 0 1 0 4.2 6H11.8A1.8 1.8 0 1 0 10 4.2V11.8A1.8 1.8 0 1 0 11.8 10H4.2A1.8 1.8 0 1 0 6 11.8Z'; for (const [d, x] of [[up, 295], [alt, 470], [cmd, 684], [cmd, 1640], [alt, 1852]]) { c.save(); c.translate(x, 702); c.scale(2.15, 2.15); c.stroke(new Path2D(d)); c.restore(); } }));
  const board = (lit, k) => once('board' + lit, () => paper((WW + 2 * PAD) * k, (HH + 2 * PAD) * k, c => { c.imageSmoothingQuality = 'high'; c.scale(k, k); c.translate(PAD, PAD); shape(c, 0, 0, WW, HH, 24); c.save(); c.clip(); const g = c.createLinearGradient(0, 0, WW * .3, HH); g.addColorStop(0, '#eceef0'); g.addColorStop(1, '#d9dbdf'); c.fillStyle = g; c.fillRect(0, 0, WW, HH); c.restore();
    c.lineWidth = 2; c.strokeStyle = 'rgba(255,255,255,.8)'; shape(c, 1.5, 1.5, WW - 3, HH - 3, 23); c.stroke(); c.lineWidth = 1; c.strokeStyle = 'rgba(70,74,84,.42)'; shape(c, .5, .5, WW - 1, HH - 1, 24); c.stroke();
    const all = (im, m = 14 * S) => c.drawImage(im, m, m, 2522 * S, 848 * S); if (lit) { c.shadowColor = 'rgba(255,255,255,1)'; c.shadowBlur = 11 * k; for (let i = 0; i < 3; i++) all(pic('keys')); } else { c.shadowColor = 'rgba(30,34,44,.5)'; c.shadowBlur = 3 * k; c.shadowOffsetY = 1.2 * k; } all(pic('keys')); c.shadowOffsetY = 0;
    if (!lit) { c.shadowColor = 'transparent'; c.globalAlpha = .3; all(letters()); return; } for (const [blur, a] of [[26, .55], [12, .9], [4, .9]]) { c.shadowColor = `rgba(222,234,255,${a})`; c.shadowBlur = blur * k; all(letters()); } c.shadowColor = 'transparent'; all(letters()); }));
  scene(on(6, 0) - .1, on(8, 0), (c, t, p, pad) => {
    const v = hand(t, on(6, 2), on(7, 0)), i = glide(t, on(6, 0) - .14, .46), o = hand(t, on(8, 0) - .24, on(8, 0)), x = X0, y = Y0 - 800 * (1 - i + o), k = Math.min(2, c.canvas.width / W), more = clamp(.76 + .24 * hand(t, on(7, 11), on(8, 0)) + .3 * punch(t, stabs(7), .16)), dark = board(0, k), light = board(1, k);
    lay(c, x, y, WW, HH, 24, '#e2e4e7', .9); c.drawImage(dark, x - PAD, y - PAD, WW + 2 * PAD, HH + 2 * PAD);
    // The light has a soft front: the lit board shows through a mask that moves with the finger.
    const m = once('mask', () => paper(light.width, light.height, () => {})), g = m.getContext('2d'), q = g.createLinearGradient(0, 0, m.width, 0), f = v * 1.14 - .07; g.globalCompositeOperation = 'copy'; g.drawImage(light, 0, 0); g.globalCompositeOperation = 'destination-in'; q.addColorStop(clamp(f - .06), `rgba(0,0,0,${f > -.06 ? more : 0})`); q.addColorStop(clamp(f + .06), `rgba(0,0,0,${f > .94 ? more * clamp((f - .94) / .12) : 0})`); g.fillStyle = q; g.fillRect(0, 0, m.width, m.height); c.drawImage(m, x - PAD, y - PAD, WW + 2 * PAD, HH + 2 * PAD);
    pad.t = { v, a: fade(t, on(6, 0) + .04, on(8, 0) - .2, .12), ends: ['light.min', 'light.max'] }; pad.touch = [[...tip('t', v), fade(t, on(6, 1), on(7, 1), .1)]];
    say(c, t, 'Keyboard light', 960, 34, 156, on(6, 2.6), on(7, 0) - .06, { step: SIX * 3, align: 'center' }); say(c, t, 'up *top*', 960, 34, 156, on(7, 0), on(7, 13), { step: .07, align: 'center' });
  });
}

/* ---- 8 to 10: the bottom edge. Tap to stop, slide to seek, tap at the end for the next song ---- */
{
  const next = [on(9, 0), on(9, 6), on(9, 10)], stop = on(8, 3), go = on(8, 6), slide = [on(8, 8), on(8, 15)], S = 420, CX = 1330, CY = 276;
  scene(on(8, 0) - .1, on(10, 0), (c, t, p, pad) => {
    const P = next.reduce((n, h) => n + toss(t, h, .4, .8), 0), still = clamp((t - stop) / .05) * (1 - clamp((t - go) / .05)), spot = mix(.31, .84, hand(t, ...slide)), i = glide(t, on(8, 0) - .1, .6), o = hand(t, on(10, 0) - .24, on(10, 0) - .02), beat = t < stop || t > go ? punch(t, [on(8, 0), go, ...beats(9, 10)], .13) : 0;
    [...COVERS.keys()].sort((a, b) => Math.abs(b - P) - Math.abs(a - P)).forEach(n => { const d = n - P, a = Math.abs(d); if (a > 1.7) return; const s = S * (mix(1, .7, clamp(a)) + (a < .5 ? beat * .022 - still * .045 : 0)), x = CX + Math.sign(d) * (Math.min(a, 1) * 398 + Math.max(0, a - 1) * 330), y = CY - (1 - i) * 620 - o * 640; c.globalAlpha = clamp((1.6 - a) / .5) * (d < 0 ? clamp(1.25 - a * .75) : 1); photo(c, COVERS[n], x - s / 2, y - s / 2, s, s, s * .07, { lift: mix(1, .6, clamp(a)) }); c.globalAlpha = 1; });
    for (const [n, h] of [['pause.fill', stop], ['play.fill', go]]) { const e = clamp((t - h) / .05) * (1 - clamp((t - h - .26) / .16)); if (e > 0) { c.save(); shadow(c, 4, 30, 'rgba(0,20,30,.45)'); sign(c, n, CX, CY, 150 * (mix(.7, 1, spring(t, h, .2)) + .4 * clamp((t - h - .26) / .2)), '#ffffff', e); c.restore(); } }
    const full = clamp((t - on(9, 0) + .05) / .1), down = (h, d = .13) => fade(t, h - .07, h + d, .05); pad.b = { v: mix(spot, 1, full), a: fade(t, on(8, 0), on(10, 0) - .2, .12), keys: full > .5 && [['backward.fill', .02, 0], ['playpause.fill', .5, 0], ['forward.fill', .98, Math.max(...next.map(h => fade(t, h - .02, h + .22, .06)))]] };
    const T = t < on(8, 7.4) ? [.5, Math.max(down(stop), down(go))] : t < on(8, 15.6) ? [spot, fade(t, slide[0] - .05, slide[1] + .02, .05)] : [.98, Math.max(...next.map(h => down(h)))]; pad.touch = [[...tip('b', T[0]), T[1]]];
    pad.over = () => { const [x, y] = at(p, 'b', T[0]); rings(c, x, y, t, [stop, go, ...next], 120); };
    say(c, t, 'Music', 104, 56, 230, on(8, 0), on(9, 0) - .06, { weight: 640 }); const s = Math.round(214 * mix(.31, .84, hand(Math.floor(t * 60 + .01) / 60, ...slide))) /* one time per picture, or its digits run into each other */, e = fade(t, on(8, 7), on(9, 0) - .08, .08); if (e > 0) text(c, `${s / 60 | 0}:${String(s % 60).padStart(2, '0')}`, 114, 480, 130, { weight: 480, alpha: e, color: '#8a8d94' });
    say(c, t, 'along the', 104, 66, 152, on(9, 0), on(10, 0) - .2); say(c, t, '*bottom*', 104, 228, 152, on(9, 0) + .12, on(10, 0) - .2);
  });
}

/* ---- 10 to 13: the corners ---- */
const CORNERS = { tl: 'rectangle.3.group', tr: 'speaker.slash.fill', br: 'lock.fill', bl: 'camera.viewfinder' };
{
  const order = ['tl', 'tr', 'br', 'bl'], h = stabs(10);
  scene(on(10, 0) - .05, on(11, 0), (c, t, p, pad) => {
    const n = h.filter(q => t >= q - .06).length - 1, q = strips(1); pad.dots = {}; order.forEach((k, i) => pad.dots[k] = [spring(t, h[i], .2) * (1 - clamp((t - on(11, 0) + .1) / .1)), CORNERS[k]]);
    if (n >= 0) { const [x, y] = q[order[n]]; pad.touch = [[x, y, Math.max(fade(t, h[n] - .05, h[n] + .04, .04), fade(t, h[n] + SIX * 1.25 - .03, h[n] + SIX * 1.25 + .05, .04)), .075]]; }
    pad.over = () => { order.forEach((k, i) => rings(c, p[0] - p[2] / 2 + q[k][0] * p[2], p[1] - p[2] / SIDE / 2 + q[k][1] * p[2], t, [h[i], h[i] + SIX * 1.25], 250, undefined, 7, .62)); say(c, t, 'Double-tap', 960, 334, 180, h[0], on(11, 0) - .14, { align: 'center' }); say(c, t, 'any *corner*', 960, 526, 180, h[1], on(11, 0) - .14, { align: 'center', step: SIX * 3 }); };
  });
  // The small trackpad stays where it is and shows which corner was tapped.
  const tapped = (c, t, p, pad, k, a, b, word) => { const q = strips(1), taps = [a, a + SIX * 1.5]; pad.dots = { [k]: [clamp((t - a) / .04) * (1 - clamp((t - b + .05) / .05)), CORNERS[k], .56] }; pad.over = () => rings(c, p[0] - p[2] / 2 + q[k][0] * p[2], p[1] - p[2] / SIDE / 2 + q[k][1] * p[2], t, taps, 120, undefined, 6, .5); say(c, t, word, 556, 800, 170, a + .06, b - .1, { step: .05, quick: .3 }); };

  /* 11, first half: Mission Control */
  const WIN = [['safari', [560, 60, 1000], [170, 44, 490]], ['notes', [330, 120, 900], [715, 44, 490]], ['photos', [720, 100, 940], [1260, 44, 490]], ['music', [430, 40, 880], [430, 404, 490]], ['calendar', [800, 150, 900], [985, 404, 490]]];
  scene(on(11, 0) - .08, on(11, 8), (c, t, p, pad) => {
    const i = glide(t, on(11, 0) - .08, .35), o = hand(t, on(11, 8) - .16, on(11, 8)); c.save(); c.globalAlpha = clamp(i * 1.4) * (1 - o);
    WIN.forEach(([n, f, g], k) => { const q = toss(t, on(11, 1.5) + k * .018, .44, .82), [x, y, w] = mixes(f, g, q); pane(c, n, x, y + 60 * (1 - i) - o * 60, w, w * .65, w / 1600, { r: 18 * w / 700, lift: .7 }); }); c.restore();
    tapped(c, t, p, pad, 'tl', on(11, 0), on(11, 8), 'Mission Control');
  });

  /* 11, second half: mute. The music stops with the picture */
  scene(on(11, 8), on(12, 0), (c, t, p, pad) => {
    const quiet = spring(t, on(11, 9.5), .22), i = clamp((t - on(11, 8)) / .06), o = hand(t, on(12, 0) - .14, on(12, 0)), n = 57, T = t * 9; c.save(); c.globalAlpha = 1 - o; c.fillStyle = INK;
    for (let k = 0; k < n; k++) { const e = 1 - Math.abs(k - (n - 1) / 2) / (n * .56), v = (.3 + .7 * Math.abs(Math.sin(T + k * 1.9) * Math.cos(T * .63 + k * .7))) * e * 600 * i + 14, h = mix(v, 14, quiet); round(c, 104 + k * (1712 - 14) / (n - 1), 390 - h / 2, 14, h); c.fill(); } c.restore();
    tapped(c, t, p, pad, 'tr', on(11, 8), on(12, 0), 'Mute');
  });

  const SCREEN = [410, 44, 1100, 688], screen = (c, x, y, w, h, bright = 0, windows = true) => { const k = w / SCREEN[2]; photo(c, 'farland/reef', x, y, w, h, 24 * k, { at: [.5, .4] }); if (windows) { pane(c, 'photos', x + 70 * k, y + 74 * k, 560 * k, 400 * k, .4 * k, { r: 14 * k, lift: .5 }); pane(c, 'notes', x + 470 * k, y + 190 * k, 520 * k, 420 * k, .46 * k, { r: 14 * k, lift: .6 }); } if (bright) { shape(c, x, y, w, h, 24 * k); c.fillStyle = `rgba(255,255,255,${bright})`; c.fill(); } };
  /* 12, first half: a screenshot */
  scene(on(12, 0) - .03, on(12, 8), (c, t, p, pad) => {
    const shot = on(12, 1.5), q = toss(t, shot + .05, .46, .76), i = glide(t, on(12, 0) - .03, .25), o = hand(t, on(12, 8) - .14, on(12, 8)), [x, y, w, h] = SCREEN, k = mix(1, .8, q), e = t - shot, light = e < 0 ? 0 : Math.exp(-e / .1) * .96; c.save(); c.globalAlpha = clamp(i * 1.5) * (1 - o); c.translate(x + w / 2, y + h / 2 - 50 * o); c.scale(k, k); if (e > 0) lay(c, -w / 2 - 18 * q, -h / 2 - 18 * q, w + 36 * q, h + 36 * q, 24 + 16 * q, '#ffffff', 1.4); screen(c, -w / 2, -h / 2, w, h, light);
    // The corners of the viewfinder close around the picture, then it is taken.
    const v = 1 - clamp((t - shot) / .06); if (v > 0) { const m = mix(46, 14, spring(t, on(12, 0), .22)), l = 74; c.globalAlpha *= v; c.lineWidth = 9; c.lineCap = c.lineJoin = 'round'; c.strokeStyle = INK; for (const [sx, sy] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) { const X = sx * (w / 2 + m), Y = sy * (h / 2 + m); c.beginPath(); c.moveTo(X - sx * l, Y); c.arcTo(X, Y, X, Y - sy * l, 34); c.lineTo(X, Y - sy * l); c.stroke(); } } c.restore();
    tapped(c, t, p, pad, 'bl', on(12, 0), on(12, 8), 'Screenshot');
  });

  /* 12, second half: the lock screen */
  scene(on(12, 8) - .03, on(13, 0), (c, t, p, pad) => {
    const h0 = on(12, 9.5), q = spring(t, h0, .34), a = clamp((t - h0) / .07), i = glide(t, on(12, 8) - .03, .25), o = hand(t, on(13, 0) - .2, on(13, 0)), [x, y, w, h] = SCREEN; c.save(); c.globalAlpha = clamp(i * 1.5) * (1 - o); c.translate(0, -60 * o); screen(c, x, y, w, h, 0, t < h0); shape(c, x, y, w, h, 24); c.fillStyle = `rgba(0,18,30,${.34 * q})`; c.fill();
    if (a > 0) { text(c, 'Sunday 27 December', 960, y + 130, 40, { color: '#fff', align: 'center', weight: 560, alpha: a }); const k = mix(1.14, 1, q); c.save(); c.translate(960, y + 330); c.scale(k, k); text(c, '9:41', 0, 0, 230, { color: '#fff', align: 'center', weight: 620, alpha: a }); c.restore(); sign(c, 'lock.fill', 960, y + 540 - 46 * (1 - q), 74 * mix(1.5, 1, q), '#ffffff', a); } c.restore();
    tapped(c, t, p, pad, 'br', on(12, 8), on(13, 0), 'Lock Screen');
  });
}

/* ---- 13 to 16: windows. Pushed with two fingers, then resized together ---- */
{
  const U = 75, DX = 104, DY = 236, A = { x: .14, y: .5, w: 15.72, h: 9.76 }, G = .14, X = A.x + A.w / 2, Y = A.y + A.h / 2, half = X - A.x - G / 2, low = Y - A.y - G / 2, left = [A.x, A.y, half, A.h], right = [X + G / 2, A.y, half, A.h], q2 = [X + G / 2, A.y, half, low], q4 = [X + G / 2, Y + G / 2, half, low];
  const n0 = [1.2, 3.2, 7.2, 5.4], p0 = [5.6, 1.6, 7.6, 5.6], m0 = [3.4, 4.2, 7, 5], push = [[on(13, 3), [5, 3.6], [-1, 0]], [on(13, 11), [8.4, 2], [1, 0]], [on(14, 3), [11.4, .9], [.75, -.66]], [on(14, 11), [6.6, 4.6], [.75, .66]]], drag = [on(15, 1), on(15, 5), on(15, 7), on(15, 12)];
  scene(on(13, 0) - .12, on(16, 0), (c, t, p, pad) => {
    const [hn, hp, hq, hm] = push.map(q => q[0]), move = (a, b, h) => mixes(a, b, toss(t, h, .38, .82)), shift = -2.5 * hand(t, drag[0], drag[1]) + 4.1 * hand(t, drag[2], drag[3]), i = glide(t, on(13, 0) - .12, .6), o = hand(t, on(16, 0) - .26, on(16, 0) - .02);
    let n = move(n0, left, hn), f = t < hq ? move(p0, right, hp) : move(right, q2, hq), m = move(m0, q4, hm); n = [n[0], n[1], n[2] + shift, n[3]]; if (t > on(15, 0)) { f = [f[0] + shift, f[1], f[2] - shift, f[3]]; m = [m[0] + shift, m[1], m[2] - shift, m[3]]; }
    c.save(); c.translate(DX - (1 - i) * 1400 - o * 1500, DY); photo(c, 'farland/hero-wide', 0, 0, 16 * U, 10.4 * U, 26, { at: [.4, .5] }); c.save(); shape(c, 0, 0, 16 * U, 10.4 * U, 26); c.clip(); c.fillStyle = 'rgba(255,255,255,.72)'; c.fillRect(0, 0, 16 * U, .36 * U); text(c, 'Finder', 26, 19.5, 15, { weight: 680 }); text(c, 'File    Edit    View    Go    Window    Help', 90, 19.5, 15, { weight: 480 }); text(c, 'Sun 27 Dec  9:41', 16 * U - 26, 19.5, 15, { weight: 480, align: 'right' });
    const win = (name, q, lift = .6) => pane(c, name, ...q.map(v => v * U), .71, { r: 16, lift }), up = h => .6 + 1.1 * Math.sin(clamp((t - h + .05) / .34) * Math.PI), list = [['notes', n, up(hn)], ['photos', f, Math.max(up(hp), up(hq))], ['music', m, up(hm)]]; if (t < hm) list.unshift(list.pop()); for (const q of list) win(...q);
    const hold = fade(t, drag[0] - .16, drag[3] + .06, .09), gx = (X + shift) * U, gy = Y * U; if (hold > 0) { c.globalAlpha = hold; shadow(c, 2, 8, 'rgba(0,0,0,.3)'); round(c, gx - 5, gy - 90, 10, 180); c.fillStyle = BLUE; c.fill(); plain(c); c.globalAlpha = 1; }
    // The pointer is on the window that is pushed, and on the border while it is dragged.
    const stops = push.map(([h, [x, y]]) => [h - .5, [x, y], .5]); stops.push([on(15, 0) - .3, [X, Y], .45]); let [ax, ay] = way(t, [9, 8], stops); if (t > on(15, 0)) ax += shift; arrow(c, ax * U, ay * U, 30, 1, hold); c.restore(); c.restore();
    const hit = push.find(([h]) => t > h - .34 && t < h + .2); if (hit) { const [h, , [dx, dy]] = hit, w = hand(t, h - .24, h + .12) - .5, a = fade(t, h - .3, h + .1, .07), D = .34, nx = -dy * .088, ny = dx * .088, cx = .5, cy = .3125; pad.touch = [[cx + dx * w * D + nx, cy + dy * w * D + ny, a, .15], [cx + dx * w * D - nx, cy + dy * w * D - ny, a, .15]]; } else if (hold > 0) pad.touch = [[.5 + shift * .055, .3125, hold, .15]];
    say(c, t, 'Left.', 104, 36, 160, on(13, 1.5), on(13, 9.5)); say(c, t, 'Right.', 104, 36, 160, on(13, 10.5), on(14, 0) + .04); say(c, t, 'Quarters.', 104, 36, 160, on(14, 2.5), on(15, 0) - .14); say(c, t, 'Resize them *together*', 104, 36, 160, on(15, 0), on(16, 0) - .2);
  });
}

/* ---- 16 to 17: thirds, with three keys ---- */
{
  const press = [on(16, 0), on(16, 3), on(16, 6)], S = 196, X = [367, 587, 917, 1137, 1357], Y = 812;
  // The same real keys as in the keyboard scene: [where in the photo, word, sign].
  const KEYS = [[194, 684, 155, 149, 'control', 'M4 9l4-4 4 4'], [368, 684, 155, 149, 'option', 'M2 4h3.5l5 9H14M9.5 4H14'], [672, 348, 155, 148], [845, 348, 155, 148], [1019, 348, 153, 148]];
  const key = (j, lit) => once('key' + j + lit, () => paper(2 * (S + 40), 2 * (S + 40), c => {
    const [x, y, w, h, word, sign] = KEYS[j], put = im => c.drawImage(im, x - 1, y - 1, w + 2, h + 2, 20, 20, S, S); c.imageSmoothingQuality = 'high'; c.scale(2, 2); if (!lit) return put(pic('keys'));
    if (!word) return put(pic('letters')); text(c, word, 20 + S / 2, S - 14, 33, { color: '#fff', weight: 460, align: 'center' }); c.translate(20 + S / 2 - 21, 42); c.scale(2.7, 2.7); c.strokeStyle = '#fff'; c.lineWidth = 1.5; c.lineCap = c.lineJoin = 'round'; c.stroke(new Path2D(sign));
  }));
  scene(on(16, 0) - .1, on(17, 0), (c, t) => {
    const o = hand(t, on(17, 0) - .24, on(17, 0) - .02), i = glide(t, on(16, 0) - .1, .45);
    ['notes', 'safari', 'photos'].forEach((n, k) => { const q = toss(t, press[k], .4, .76); if (t < press[k]) return; c.globalAlpha = clamp((t - press[k]) / .06) * (1 - o); pane(c, n, 104 + k * 580, 232 + 110 * (1 - q) - 60 * o, 552, 520, .5, { r: 20, lift: 1 }); c.globalAlpha = 1; });
    const dy = (1 - i) * 340 + o * 340, metal = (x, w) => { const m = 22, h = S + 2 * m; lay(c, x - m, Y - m + dy, w + 2 * m, h, 46, '#e2e4e7', .7); shape(c, x - m, Y - m + dy, w + 2 * m, h, 46); const g = c.createLinearGradient(0, Y + dy, 0, Y + h + dy); g.addColorStop(0, '#eceef0'); g.addColorStop(1, '#dcdee2'); c.fillStyle = g; c.fill(); c.lineWidth = 1; c.strokeStyle = 'rgba(70,74,84,.36)'; c.stroke(); };
    metal(X[0], X[1] - X[0] + S); metal(X[2], X[4] - X[2] + S);
    KEYS.forEach((k, j) => { const d = j < 2 ? hand(t, on(16, 0) - .12, on(16, 0)) : punch(t, [press[j - 2]], .22), s = 1 - .035 * d, z = S + 40; c.save(); c.translate(X[j] + S / 2, Y + S / 2 + dy + d * 2); c.scale(s, s); c.shadowColor = 'rgba(30,34,44,.5)'; c.shadowBlur = 5; c.shadowOffsetY = 2; c.drawImage(key(j, ''), -z / 2, -z / 2, z, z); c.shadowOffsetY = 0;
      for (const [blur, a] of [[26, .6], [9, .8]]) { c.shadowColor = `rgba(222,234,255,${a * d})`; c.shadowBlur = blur; c.globalAlpha = mix(.82, 1, d); c.drawImage(key(j, 1), -z / 2, -z / 2, z, z); } c.restore(); });
    text(c, '+', 850, Y + dy + 128, 84, { weight: 380, align: 'center', color: '#8a8d94' }); say(c, t, 'Or just press *keys*', 104, 36, 160, on(16, 0), on(17, 0) - .2, { step: SIX });
  });
}

/* ---- 17 to 19: the Dock ---- */
{
  const up = on(17, 6), next = on(18, 3), away = on(18, 10), S = 112, CX = 1196, Y = 884, X = CX + .5 * S, shots = [['shoal/hero-tall', [.5, .35]], ['farland/hero-tall', [.5, .5]], ['farland/shark-bay', [.5, .5]]];
  scene(on(17, 0) - .12, on(19, 0), (c, t, p, pad) => {
    const i = glide(t, on(17, 0) - .12, .55), out = hand(t, on(19, 0) - .24, on(19, 0) - .02), dy = (1 - i) * 300 + out * 320, o = toss(t, up, .46, .78) * (1 - spring(t, away, .3)), n = toss(t, next, .42, .84);
    const all = shots.map((s, k) => { const slot = ((k - n) % 3 + 3) % 3, d = slot > 2.02 ? slot - 3 : slot; return [s, d <= 1 ? d : mix(1, -1, d - 1), d > 1 ? Math.sin((d - 1) * Math.PI) : 0]; }).sort((a, b) => b[2] - a[2] || Math.abs(b[1]) - Math.abs(a[1]));
    if (o > .004) for (const [[name, spot], side, behind] of all) { const k = mix(.1, 1 - .16 * Math.abs(side) - .2 * behind, clamp(o, 0, 1.1)), w = 500 * k, h = 372 * k, x = mix(X, X + side * 405 - 60, o), y = mix(Y - 20, 470, o); c.globalAlpha = clamp(o * 2.2) * (1 - .5 * behind); photo(c, name, x - w / 2, y - h / 2, w, h, 20 * k + 1, { at: spot, lift: k }); ['#ff5f57', '#febc2e', '#28c840'].forEach((q, j) => { c.beginPath(); c.arc(x - w / 2 + (24 + j * 22) * k, y - h / 2 + 24 * k, 7 * k, 0, 7); c.fillStyle = q; c.fill(); }); c.globalAlpha = 1; }
    const w = APPS.length * S + 36; lay(c, CX - w / 2, Y - S / 2 - 16 + dy, w, S + 32, 42, '#f3f4f6', .8); shape(c, CX - w / 2, Y - S / 2 - 16 + dy, w, S + 32, 42); c.lineWidth = 1.5; c.strokeStyle = 'rgba(0,0,0,.09)'; c.stroke();
    APPS.forEach((n, k) => { const b = k === 5 ? punch(t, [up, away], .16) : 0, s = S * (1 + .1 * b); c.drawImage(pic('dock/' + n), CX + (k - 4.5) * S - s / 2, Y - s / 2 + dy - b * 14, s, s); }); arrow(c, X + 8, Y + 14 + dy, 40);
    const hit = [[up, 0, -1], [next, 1, 0], [away, 0, 1]].find(([h]) => t > h - .34 && t < h + .2); if (hit) { const [h, dx, dy2] = hit, q = hand(t, h - .24, h + .12) - .5, a = fade(t, h - .3, h + .1, .07); pad.touch = [1, -1].map(s => [.5 + dx * q * .34 + dy2 * .088 * s, .3125 + dy2 * q * .26 + dx * .088 * s, a, .15]); }
    say(c, t, 'Swipe the *Dock*', 104, 36, 160, on(17, 0), on(17, 5) - .1, { step: .07 }); say(c, t, 'Show.', 104, 36, 160, on(17, 6) - .06, on(18, 2) - .06); say(c, t, 'Next.', 104, 36, 160, on(18, 3) - .06, on(18, 9) - .06); say(c, t, 'Hide.', 104, 36, 160, on(18, 10) - .06, on(19, 0) - .16);
  });
}

/* ---- 19 to 20 and a half: another monitor ---- */
{
  const steps = [on(19, 6), on(19, 10), on(20, 0), on(20, 3)];
  scene(on(19, 0) - .12, on(20, 8), (c, t, p, pad) => {
    const L = clamp(.1 + .3 * spring(t, steps[0], .3) + .25 * spring(t, steps[1], .3) + .2 * spring(t, steps[2], .3) + .15 * spring(t, steps[3], .3)), i = glide(t, on(19, 0) - .12, .6), o = hand(t, on(20, 8) - .24, on(20, 8) - .02), x = 776 + (1 - i) * 1250 + o * 1250, y = 128, w = 1040, h = 604, B = 20;
    const metal = (a, b) => { const g = c.createLinearGradient(a, 0, b, 0); g.addColorStop(0, '#b9bcc2'); g.addColorStop(.18, '#dcdee1'); g.addColorStop(.8, '#d3d5d9'); g.addColorStop(1, '#aeb1b8'); return g; }, cx = x + w / 2;
    lay(c, cx - 190, 916, 380, 14, 6, '#c6c8cd', .5); c.fillStyle = metal(cx - 190, cx + 190); shape(c, cx - 190, 916, 380, 14, 6); c.fill(); c.fillStyle = metal(cx - 108, cx + 108); c.fillRect(cx - 108, y + h - 10, 216, 916 - y - h + 11); const s = c.createLinearGradient(0, y + h, 0, y + h + 70); s.addColorStop(0, 'rgba(30,34,42,.4)'); s.addColorStop(1, 'rgba(30,34,42,0)'); c.fillStyle = s; c.fillRect(cx - 108, y + h, 216, 70);
    lay(c, x, y, w, h, 22, '#c3c6cb', 1.1); shape(c, x + 3, y + 3, w - 6, h - 6, 20); c.fillStyle = '#0a0b0d'; c.fill(); c.save(); shape(c, x + B, y + B, w - 2 * B, h - 2 * B, 7); c.clip(); photo(c, 'farland/hero-wide', x + B, y + B, w - 2 * B, h - 2 * B, 1, { lift: 0, at: [.75, .5] }); pane(c, 'safari', x + 90, y + 74, 560, 400, .42, { r: 14, lift: .6 }); pane(c, 'music', x + 430, y + 170, 520, 366, .4, { r: 14, lift: .7 }); c.fillStyle = `rgba(3,5,9,${(1 - L) ** 1.15 * .94})`; c.fillRect(x, y, w, h); c.restore();
    pad.l = { v: L, a: fade(t, on(19, 0) + .06, on(20, 8) - .2, .12), ends: ['sun.min.fill', 'sun.max.fill'] }; pad.touch = [[...tip('l', L), fade(t, on(19, 3), on(20, 6), .1), .095]];
    say(c, t, 'External', 104, 84, 146, on(19, 0), on(20, 8) - .2); say(c, t, 'monitors,', 104, 240, 146, on(19, 2), on(20, 8) - .2); say(c, t, '*too*', 104, 396, 146, on(19, 4), on(20, 8) - .2);
  });
}

/* ---- 20 and a half to 22: haptics. A finger slides, and every step can be felt ---- */
{
  const a0 = on(20, 9), a1 = on(21, 13), N = 38, times = Array.from({ length: N }, (_, k) => { let a = a0, b = a1; for (let i = 0; i < 40; i++) { const m = (a + b) / 2; hand(m, a0, a1) < (k + .5) / N ? a = m : b = m; } return a; });
  scene(on(20, 8) - .1, on(22, 0), (c, t, p, pad) => {
    const v = hand(t, a0, a1), kick = punch(t, times, .045); p[1] += kick * 2.6; pad.t = { v, a: fade(t, on(20, 8), on(22, 0) - .16, .12) }; pad.touch = [[...tip('t', v), fade(t, on(20, 8) + .05, a1 + .1, .1), .082 - .006 * kick]];
    pad.over = () => times.forEach((h, k) => { if (t < h || t > h + .4) return; const [x, y] = at(p, 't', (k + .5) / N); rings(c, x, y, t, [h], 138, '10,122,255', 4.5, .4); }); say(c, t, 'Feel every *step*', 960, 168, 220, on(20, 8), on(22, 0) - .16, { step: SIX * 2, align: 'center' });
  });
}

/* ---- 22 to 26: the panel. The song takes a breath ---- */
{
  const click = [on(22, 8), on(24, 0), on(24, 10)], GX = 1476, BH = 54, PW = 572, PH = PW * 1842 / 1154, PX = GX - PW / 2, PY = 72, spot = (u, v) => [PX + u * PW, PY + v * PH], tile = spot(.755, .726), gear = spot(.097, .958);
  scene(on(22, 0) - .1, on(26, 0), (c, t) => {
    const r = glide(t, click[0] - .04, .95), z = mix(4.6, 1, r), fx = mix(960, GX, r), fy = mix(330, BH / 2, r), i = glide(t, on(22, 0) - .1, .6), o = hand(t, on(26, 0) - .36, on(26, 0) - .08), open = spring(t, click[0], .42);
    say(c, t, 'It lives in your', 104, 590, 190, on(22, 0), click[0] - .16, { step: .07 }); say(c, t, '*menu* *bar*', 104, 790, 190, on(22, 3), click[0] - .16, { step: .07 });
    c.save(); c.translate(fx, fy - (1 - i) * 620); c.scale(z, z); c.translate(-GX, -BH / 2); c.translate(0, -o * 1060);
    c.fillStyle = '#f1f2f4'; c.fillRect(-200, 0, 2400, BH); c.fillStyle = 'rgba(0,0,0,.1)'; c.fillRect(-200, BH - .75, 2400, .75);
    const m = (s, x, w = 480) => text(c, s, x, 35, 22, { weight: w }); m('Finder', 104, 680); ['File', 'Edit', 'View', 'Go', 'Window', 'Help'].reduce((x, s) => x + m(s, x) + 30, 210); m('Sun 27 Dec  9:41', GX + 158); sign(c, 'wifi', GX + 58, 27, 22, INK); sign(c, 'switch.2', GX + 112, 27, 21, INK);
    if (t > click[0]) { shape(c, GX - 23, 8, 46, BH - 16, 9); c.fillStyle = `rgba(0,0,0,${.1 * clamp((t - click[0]) / .04)})`; c.fill(); } glyph(c, open, GX, BH / 2, 31);
    const h = toss(t, click[0] + .02, .46, .8); if (t > click[0]) { const k = mix(.82, 1, h); c.save(); c.globalAlpha = clamp((t - click[0]) / .09); c.translate(GX, PY - 10 * (1 - h)); c.scale(k, k); c.translate(-GX, -PY); lay(c, PX, PY, PW, PH, 46, '#f6f7f9', 1.3); shape(c, PX, PY, PW, PH, 46); c.lineWidth = 1; c.strokeStyle = 'rgba(0,0,0,.14)'; c.stroke(); shape(c, PX, PY, PW, PH, 46); c.clip();
      const e = clamp((t - click[1]) / .1), s = spring(t, click[2], .34), show = (n, a, dx = 0) => { if (a <= 0) return; c.save(); c.globalAlpha *= a; c.drawImage(pic('panel/' + n), PX + dx, PY, PW, PH); c.restore(); }; show('main', 1 - e, -s * 90); show('editor', e, -s * 90);
      if (s > .001) { const X = PX + PW * (1 - s), img = pic('panel/settings'), part = 1842 / 5906, y = (1 - part) * .8 * hand(t, on(24, 14), on(26, 2)); c.save(); shadow(c, 0, 24, `rgba(20,24,34,${.2 * (1 - s)})`); c.fillStyle = '#f6f7f9'; c.fillRect(X, PY, PW, PH); plain(c); c.drawImage(img, 0, y * 5906, 1154, 1842, X, PY, PW, PH); c.restore(); } c.restore(); }
    const p1 = hand(t, on(22, 1), click[0] - .06), p2 = hand(t, on(23, 6), click[1] - .1), p3 = hand(t, on(24, 4), click[2] - .06), [ax, ay] = mixes(mixes(mixes([GX + 128, 78], [GX + 3, 31], p1), tile, p2), gear, p3), d = click.reduce((n, q) => Math.max(n, fade(t, q - .05, q + .05, .05)), 0); arrow(c, ax, ay, mix(17, 34, r), 1 - clamp((t - click[2] - .3) / .12), d); c.restore();
    const line = (a, b, s1, s2, d2) => { say(c, t, s1, 104, 366, 158, a, b, { step: .07 }); say(c, t, s2, 104, 532, 158, a + d2, b, { step: .08 }); }; line(on(23, 0), on(24, 0) - .14, 'Everything', 'one click *away*', SIX * 2); line(on(24, 0), on(24, 10) - .1, 'Pick the', '*corners*', SIX * 2); line(on(24, 11), on(26, 0) - .34, 'Tune', 'every *detail*', SIX * 2);
  });
}

/* ---- 26 to 28 and three quarters: eleven actions, one on every beat ---- */
{
  const ACTIONS = [['speaker.slash.fill', 'Mute Sound'], ['mic.slash.fill', 'Mute Microphone'], ['playpause.fill', 'Play or Pause'], ['forward.fill', 'Next Track'], ['rectangle.3.group', 'Mission Control'], ['macwindow.on.rectangle', 'App Windows'], ['menubar.dock.rectangle', 'Show Desktop'], ['magnifyingglass', 'Spotlight'], ['camera.viewfinder', 'Screenshot'], ['lock.fill', 'Lock Screen'], ['moon.fill', 'Sleep Display']], beat = ACTIONS.map((_, i) => on(26, i * 4)), order = ['tl', 'tr', 'br', 'bl'];
  scene(on(26, 0) - .04, on(28, 12), (c, t, p, pad) => {
    const pos = beat.slice(1).reduce((s, b) => s + glide(t, b - .07, .24), 0), n = clamp(beat.filter(b => t >= b).length - 1, 0, 10), k = order[n % 4], pop = punch(t, beat, .12), end = 1 - clamp((t - on(28, 12) + .1) / .1); pad.dots = { [k]: [clamp((t - beat[n]) / .03) * end, ACTIONS[n][0], .5] };
    pad.inside = (g, w, h) => ACTIONS.forEach(([s], i) => { const d = i - pos, a = clamp(1 - Math.abs(d) * 1.5); if (a > 0) sign(g, s, w / 2 + d * w * .34, h / 2, w * .235 * (1 - .3 * Math.abs(d) + .05 * pop), INK, a * end * clamp((t - on(26, 0) + .02) / .06)); });
    pad.over = () => { const q = strips(1)[k]; rings(c, p[0] - p[2] / 2 + q[0] * p[2], p[1] - p[2] / SIDE / 2 + q[1] * p[2], t, [beat[n]], 170, undefined, 6, .4); };
    ACTIONS.forEach(([, s], i) => say(c, t, s.replaceAll(' ', '\u00a0'), 960, 842, 150, beat[i], beat[i] + 4 * SIX - (i > 9 ? .1 : 0), { align: 'center', quick: .17, cut: i < 10 }));
  });
}

/* ---- 28 and three quarters to the end: one light runs once around the edge, and the trackpad becomes the logo ---- */
{
  // The logo is a pane of glass with a line around its corner. The trackpad turns into the pane, and the light into the line. Numbers in U are the ones in ../../icons/make.py.
  const run = [on(28, 13), on(29, 9.5)], turn = on(29, 8.5), end = on(30, 0), S = 372, U = S / 1024, X = 960 - S / 2, Y = 352 - S / 2, PAD = [340, 152.5, 1580, 927.5], EASE = Math.PI / 12;
  // The bend of the line in the logo, for a radius of 1: how far along, how far down, and the direction.
  const BEND = (() => { const ramp = 2 * EASE, all = Math.PI / 2 + ramp, n = 1200, list = [[0, 0, 0]], dir = s => s < ramp ? s * s / 2 / ramp : s < all - ramp ? EASE + s - ramp : Math.PI / 2 - (all - s) ** 2 / 2 / ramp; let u = 0, v = 0; for (let i = 0; i < n; i++) { const h = dir((i + .5) * all / n); u += Math.cos(h) * all / n; v += Math.sin(h) * all / n; if (i % 30 === 29) list.push([u, v, dir((i + 1) * all / n)]); } return list; })(), FAR = BEND[40][0];
  // The way around a box, clockwise from the middle of its top right corner. inset is how far inside the box it runs. Gives the place after s pixels, also for s below 0.
  const around = ([x0, y0, x1, y1], r, inset) => {
    const turn = (x, y, [ix, iy], [ox, oy]) => BEND.map(([u, v, h]) => { const a = (u - FAR) * r - Math.sin(h) * inset, b = v * r + Math.cos(h) * inset; return [x + ix * a + ox * b, y + iy * a + oy * b]; }), R = [1, 0], L = [-1, 0], T = [0, -1], D = [0, 1], first = turn(x1, y0, R, D);
    const list = [...first.slice(20), ...turn(x1, y1, D, L), ...turn(x0, y1, L, T), ...turn(x0, y0, T, R), ...first.slice(0, 21)], far = [0]; for (let i = 1; i < list.length; i++) far.push(far[i - 1] + Math.hypot(list[i][0] - list[i - 1][0], list[i][1] - list[i - 1][1]));
    const all = far.at(-1); return { all, at: s => { s = (s % all + all) % all; let a = 0, b = far.length - 1; while (b - a > 1) { const m = a + b >> 1; far[m] > s ? b = m : a = m; } const f = (s - far[a]) / (far[b] - far[a] || 1); return [mix(list[a][0], list[b][0], f), mix(list[a][1], list[b][1], f)]; } };
  };
  const HALF = (838 - 270 * FAR - 286 + ((Math.PI / 2 + 2 * EASE) * 270 - 52 * Math.PI / 2) / 2) * U; // half of the line in the logo
  const trace = (c, way, a, b, n) => { c.beginPath(); for (let i = 0; i <= n; i++) c[i ? 'lineTo' : 'moveTo'](...way.at(mix(a, b, i / n))); };
  scene(on(28, 12) - .05, 99, (c, t, p, pad) => {
    const m = hand(t, turn, end + .06), k = hand(t, turn + .06, end - .1), grow = (a, b) => a.map((v, i) => mix(v, b[i], m)), thick = mix(p[2] * .0115, 104 * U, m);
    const [px, py, pw] = p, ph = pw / SIDE, in0 = pw * .049 - pw * .0115 / 2, box = [px - pw / 2 + in0, py - ph / 2 + in0, px + pw / 2 - in0, py + ph / 2 - in0], way = around(grow(box, [X - 700 * U, Y + 186 * U, X + 838 * U, Y + 1700 * U]), mix(pw * .05, 270 * U, m), thick / 2);
    // The light: its head runs once around, its tail follows and closes up at the corner.
    const half = mix(330, HALF, m), head = mix(-way.all, half, hand(t, run[0], run[1])), tail = mix(-way.all, -half, hand(t, run[0] + .2, run[1] + .2)), born = clamp((t - run[0] - .04) / .16), thin = 1 - hand(t, run[1] - .22, run[1] + .2), long = head - tail, color = mixes([10, 122, 255], [11, 122, 130], k);
    const line = () => {
      if (born <= 0 || long < 1) return; const n = Math.max(12, Math.ceil(long / 9)), [hx, hy] = way.at(head); c.save(); c.lineCap = c.lineJoin = 'round';
      const g = c.createRadialGradient(hx, hy, 0, hx, hy, 340); for (let i = 0; i <= 8; i++) g.addColorStop(i / 8, `rgba(10,122,255,${.15 * born * thin * (1 - hand(i / 8, -.25, 1)) / .9})`); c.fillStyle = g; c.fillRect(hx - 340, hy - 340, 680, 680);
      // Its glow (later its shadow), stronger towards the head.
      const glow = thin > .01 ? 6 : 1; c.lineWidth = thick * .7; c.strokeStyle = `rgb(${color.map(Math.round)})`; for (let i = 0; i < glow; i++) { const far = mix(tail, head, thin * (.3 + .6 * i / 6)); trace(c, way, far, head, 40); c.globalAlpha = born / glow; shadow(c, mix(0, 4, m), mix(24, 12, m), `rgba(${mixes([10, 122, 255], [40, 70, 78], k).map(Math.round)},${mix(1, .28, k)})`); c.stroke(); } plain(c); c.globalAlpha = 1;
      // Opaque pieces that fade into the color of the glass, so that they can overlap.
      for (let i = 0; i < n; i++) { const f = (i + 1) / n, a = mix(1, f * f * (3 - 2 * f), thin) * born; trace(c, way, mix(tail, head, i / n), mix(tail, head, f), 2); c.lineWidth = thick * mix(1, .3 + .7 * f, thin); c.strokeStyle = `rgb(${mixes([231, 233, 236], color, a).map(Math.round)})`; c.stroke(); } c.restore();
    };
    const words = () => say(c, t, 'All from the *edge*', 960, 466, 126, on(28, 12), turn - .2, { align: 'center', step: SIX * 1.5 });
    if (m <= 0) { pad.idle = 1 - hand(t, run[0], on(29, 5)); pad.over = () => { c.save(); shape(c, px - pw / 2, py - ph / 2, pw, ph, pw * .03); c.clip(); line(); c.restore(); words(); }; }
    else {
      pad.gone = true; const rest = [px - pw / 2, py - ph / 2, px + pw / 2, py + ph / 2], [x, y, x1, y1] = grow(rest, [X, Y, X + S, Y + S]), w = x1 - x, h = y1 - y, r = mix(pw * .03, S * .2237, m), [gx, gy, gx1, gy1] = grow(rest, [X - 40, Y + 362 * U, X + 662 * U, Y + S + 40]), gw = gx1 - gx, gh = gy1 - gy, gr = mix(pw * .03, 96 * U, m);
      lay(c, x, y, w, h, r, '#ffffff', mix(1.1, .8, m)); c.save(); shape(c, x, y, w, h, r); c.clip(); const paper = c.createLinearGradient(0, y, 0, y + h); paper.addColorStop(.12, '#ffffff'); paper.addColorStop(1, '#d8dee1'); c.fillStyle = paper; c.fillRect(x, y, w, h);
      // The pane: the trackpad, on its way to the teal glass of the logo.
      shadow(c, 3, 14, `rgba(30,60,68,${.22 * m})`); shape(c, gx, gy, gw, gh, gr); c.fillStyle = '#e3e5e8'; c.fill(); plain(c); c.save(); shape(c, gx, gy, gw, gh, gr); c.clip(); c.drawImage(pic('trackpad'), gx, gy, gw, gh); let g = c.createLinearGradient(gx, gy, gx + gw * .35, gy + gh); g.addColorStop(0, 'rgba(255,255,255,.5)'); g.addColorStop(.55, 'rgba(255,255,255,.12)'); g.addColorStop(1, 'rgba(255,255,255,0)'); c.fillStyle = g; c.fillRect(gx, gy, gw, gh);
      c.globalAlpha = k; g = c.createLinearGradient(0, gy, 0, y + h); g.addColorStop(0, '#87bac0'); g.addColorStop(.5, '#92bfc4'); g.addColorStop(1, '#a8c8cb'); c.fillStyle = g; c.fillRect(gx, gy, gw, gh); c.globalAlpha = 1;
      shape(c, gx, gy, gw, gh, gr); c.lineWidth = mix(pw * .0072, 2.4, m); c.strokeStyle = `rgba(${mixes([255, 255, 255], [205, 250, 252], k).map(Math.round)},.75)`; c.stroke(); shape(c, gx, gy, gw, gh, gr); c.lineWidth = pw * .0034; c.strokeStyle = `rgba(141,144,150,${1 - m})`; c.stroke(); c.restore(); line();
      // The last step is the real icon, with its real glass. Then a light passes over it once.
      const a = hand(t, end - .06, end + .16); if (a > 0) { c.globalAlpha = a; c.drawImage(pic('icon'), x, y, w, h); c.globalAlpha = 1; }
      const q = (t - end - .12) / .8; if (q > 0 && q < 1) { const s = mix(-.5, 1.5, hand(q, 0, 1)) * S, b = c.createLinearGradient(X + s - 70, Y, X + s + 70, Y + 56); b.addColorStop(0, 'rgba(255,255,255,0)'); b.addColorStop(.5, 'rgba(255,255,255,.55)'); b.addColorStop(1, 'rgba(255,255,255,0)'); c.fillStyle = b; c.fillRect(X, Y, S, S); }
      c.restore(); shape(c, x, y, w, h, r); c.lineWidth = 1.5; c.strokeStyle = `rgba(20,40,46,${.1 * m})`; c.stroke(); words();
    }
    say(c, t, 'GlassEdge', 960, 578, 210, end, 99, { align: 'center', weight: 640 }); say(c, t, 'Control your Mac from the *edge*', 960, 814, 74, on(30, 3), 99, { align: 'center', step: .05, weight: 540 });
  });
}

/* ---- the camera ---- */
let sum, one, k = 1;
function draw(c, t) {
  c.setTransform(k, 0, 0, k, 0, 0); c.globalAlpha = 1; c.fillStyle = '#fff'; c.fillRect(0, 0, W, H); const p = place(t), pad = {};
  for (const [a, b, go] of scenes) if (t >= a && t < b) { delete pad.over; delete pad.inside; const before = { ...pad }; go(c, t, p, pad); if (pad.over && before.over) throw new Error('Two scenes'); }
  if (!pad.gone && p[1] - p[2] / SIDE / 2 < H + 60) trackpad(c, p, pad, pad.inside); if (!pad.gone) pad.over?.();
}
export async function start(canvas, scale = 1) { k = scale; setScale(k); canvas.width = W * k; canvas.height = H * k; sum = canvas.getContext('2d', { colorType: 'float16', alpha: false }); const o = document.createElement('canvas'); o.width = W * k; o.height = H * k; one = o.getContext('2d', { alpha: false }); for (const c of [one, sum]) c.imageSmoothingQuality = 'high'; await loaded(); }
/** One picture is the mean of n moments while the shutter is open, so fast things are soft and still things are sharp. */
export function picture(t, n = 12, open = .5) {
  if (n === 1) return draw(sum, t); sum.setTransform(1, 0, 0, 1, 0, 0); sum.globalCompositeOperation = 'source-over'; sum.fillStyle = '#000'; sum.fillRect(0, 0, W * k, H * k); sum.globalCompositeOperation = 'lighter';
  for (let i = 0; i < n; i++) { draw(one, t + i / n * open / 60); sum.globalAlpha = 1 / n; sum.drawImage(one.canvas, 0, 0); } sum.globalAlpha = 1; sum.globalCompositeOperation = 'source-over';
}
