import { clamp, mix, smooth } from '@/lib/motion';

export type SoundLayout = {
  width: number;
  height: number;
  scale: number;
  pad: DOMRect;
  words: DOMRect;
  edges: DOMRect;
};

const STEPS = 24;
const QUIET = [196, 209, 230];
const MEDIUM = [128, 174, 250];
const LOUD = [10, 122, 255];
const SHADES = Array.from({ length: STEPS + 1 }, (_, i) => {
  const t = (i / STEPS) * 2;
  const [from, to] = t < 1 ? [QUIET, MEDIUM] : [MEDIUM, LOUD];
  return `rgb(${from.map((value, j) => Math.round(mix(value, to[j], t < 1 ? t : t - 1)))})`;
});

/**
 * Dots on paper. The louder, the wider the rings of sound spread from the right edge of the trackpad.
 * @param rings How far the rings have moved.
 */
export function drawSound(c: CanvasRenderingContext2D, layout: SoundLayout, volume: number, rings: number) {
  const { width, height, scale, pad, words, edges } = layout;
  c.setTransform(scale, 0, 0, scale, 0, 0);
  c.clearRect(0, 0, width, height);
  if (volume < 0.01 || !pad.width) return;

  const isWide = width > 860; // The words are beside the trackpad and not above it.
  const gap = pad.width * 0.037;
  const biggest = gap * 0.43;
  const x0 = pad.right - pad.width * 0.05;
  const y0 = (pad.top + pad.bottom) / 2;
  const half = pad.height * 0.3;
  const reach = pad.width * mix(0.12, 0.62, volume);
  const wave = pad.width * 0.2;
  const dots = SHADES.map(() => new Path2D());

  for (let row = 0, y = gap * 0.4; y < height; row++, y += gap * 0.88) {
    for (let x = (row % 2 ? 0.8 : 0.3) * gap; x < width + gap; x += gap) {
      const isUnderPad = x > pad.left - 4 && x < pad.right + 4 && y > pad.top - 4 && y < pad.bottom + 4;
      if (isUnderPad) continue;
      const distance = Math.hypot(x - x0, Math.max(0, Math.abs(y - y0) - half));
      const ring = 0.5 + 0.5 * Math.cos(((distance - rings) / wave) * 2 * Math.PI);
      let strength = Math.exp(-((distance / reach) ** 2) * 0.9) * (0.42 + 0.58 * ring) * mix(0.45, 1.1, volume);
      // It never runs through words.
      strength *= isWide
        ? smooth((x - words.right + 10) / (pad.width * 0.2))
        : smooth((y - words.bottom - 6) / 70);
      strength *= smooth((edges.top + 6 - y) / 60) * smooth((y - 58) / 60);
      if (strength < 0.035) continue;

      const size = clamp(strength) ** 0.8;
      const path = dots[Math.round(size * STEPS)];
      path.moveTo(x + biggest * size, y);
      path.arc(x, y, biggest * size, 0, 7);
    }
  }
  dots.forEach((path, i) => {
    c.fillStyle = SHADES[i];
    c.fill(path);
  });
}
