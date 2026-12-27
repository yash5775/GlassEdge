// Draws the sliders on the edges of the trackpad. This is the glass look from ../../marketing/line.js, which
// draws them in the film and the pictures. Change both together.

import { clamp, mix } from './motion';

export type Box = [x: number, y: number, width: number, height: number];

const BLUE = '#0a7aff';
const TRACK = 'rgba(30, 38, 54, .17)';
const GLASS = '#e9ebef';
const RIM = 'rgba(20, 26, 40, .2)';
const idleColor = (alpha: number) => `rgba(22, 30, 44, ${0.085 * alpha})`;

// In parts of the strip's width.
const KNOB = { length: 0.86, width: 0.62 };
const LINE = 0.21;
const MARGIN = 0.12;

function strip([x, y, w, h]: Box) {
  const isTall = h > w;
  const width = Math.min(w, h);
  const length = Math.max(w, h);
  return {
    isTall,
    width,
    length,
    start: width * MARGIN,
    end: length - width * MARGIN,
    /** A point on the middle of the strip. Tall strips start at the bottom. */
    at: (u: number): [number, number] => (isTall ? [x + w / 2, y + h - u] : [x + u, y + h / 2]),
  };
}
type Strip = ReturnType<typeof strip>;

const knobAt = (s: Strip, value: number) => {
  const half = (KNOB.length * s.width) / 2;
  return mix(s.start + half, s.end - half, value);
};

/** Where the finger is for a value from 0 to 1. */
export function pointFor(box: Box, value: number) {
  const s = strip(box);
  return s.at(knobAt(s, value));
}

/** A rounded line along the strip. */
function capsule(c: CanvasRenderingContext2D, s: Strip, from: number, to: number, width: number) {
  const [x0, y0] = s.at(from);
  const [x1, y1] = s.at(to);
  c.beginPath();
  if (s.isTall) c.roundRect(x0 - width / 2, y1, width, y0 - y1, Math.min(width, y0 - y1) / 2);
  else c.roundRect(x0, y0 - width / 2, x1 - x0, width, Math.min(width, x1 - x0) / 2);
}

/** @param scale Pixels to a unit, because shadows don't follow the scale of a canvas. */
function castShadow(c: CanvasRenderingContext2D, scale: number, y: number, blur: number, color: string) {
  c.shadowColor = color;
  c.shadowOffsetY = y * scale;
  c.shadowBlur = blur * scale;
}

function clearShadow(c: CanvasRenderingContext2D) {
  c.shadowColor = 'transparent';
  c.shadowBlur = c.shadowOffsetY = 0;
}

/** An edge that nobody touches. */
export function drawIdleEdge(c: CanvasRenderingContext2D, box: Box, alpha: number) {
  if (alpha <= 0) return;
  const s = strip(box);
  capsule(c, s, s.start, s.end, s.width * LINE);
  c.fillStyle = idleColor(alpha);
  c.fill();
}

/** A corner that nobody touches. */
export function drawCorner(c: CanvasRenderingContext2D, x: number, y: number, width: number) {
  c.beginPath();
  c.arc(x, y, width * 0.3, 0, 7);
  c.fillStyle = idleColor(1);
  c.fill();
}

type Slider = {
  value: number;
  /** How much the finger is down, from 0 to 1. The knob turns into glass. */
  press: number;
  alpha: number;
  scale: number;
};

/** The edge that is being moved. */
export function drawSlider(c: CanvasRenderingContext2D, box: Box, { value, press, alpha, scale }: Slider) {
  if (alpha <= 0) return;
  const s = strip(box);
  const u = knobAt(s, value);
  const line = s.width * LINE;
  c.save();
  c.globalAlpha *= alpha;

  capsule(c, s, s.start, s.end, line);
  c.fillStyle = TRACK;
  c.fill();
  c.save();
  c.clip();
  capsule(c, s, s.start, u, line);
  c.fillStyle = BLUE;
  c.fill();
  c.restore();

  const size = mix(1, 1.5, press);
  const length = KNOB.length * s.width * size;
  const width = KNOB.width * s.width * size;
  const knob = () => capsule(c, s, u - length / 2, u + length / 2, width);
  if (press < 1) drawWhiteKnob(c, s, knob, 1 - press, scale);
  if (press > 0) drawGlassKnob(c, s, knob, { u, length, width, line: line * 1.7, alpha: press, scale });
  c.restore();
}

function drawWhiteKnob(c: CanvasRenderingContext2D, s: Strip, knob: () => void, alpha: number, scale: number) {
  c.save();
  c.globalAlpha *= alpha;
  castShadow(c, scale, s.width * 0.05, s.width * 0.2, 'rgba(16, 22, 36, .36)');
  knob();
  c.fillStyle = '#fff';
  c.fill();
  clearShadow(c);
  c.lineWidth = Math.max(0.6, s.width * 0.012);
  c.strokeStyle = 'rgba(20, 26, 40, .13)';
  c.stroke();
  c.restore();
}

type Glass = { u: number; length: number; width: number; line: number; alpha: number; scale: number };

/** Clear glass: the line under it looks larger, and the rim catches the light. */
function drawGlassKnob(
  c: CanvasRenderingContext2D, s: Strip, knob: () => void, { u, length, width, line, alpha, scale }: Glass,
) {
  c.save();
  c.globalAlpha *= alpha;
  castShadow(c, scale, s.width * 0.1, s.width * 0.34, 'rgba(16, 22, 36, .34)');
  knob();
  c.fillStyle = GLASS;
  c.fill();
  clearShadow(c);

  c.save();
  c.clip();
  capsule(c, s, u - length, u + length, line);
  c.fillStyle = TRACK;
  c.fill();
  capsule(c, s, u - length, u + line / 2, line);
  c.fillStyle = BLUE;
  c.fill();

  const [x, y] = s.at(u);
  const light = c.createLinearGradient(x - width * 0.5, y - width * 0.6, x + width * 0.5, y + width * 0.6);
  light.addColorStop(0, 'rgba(255, 255, 255, .9)');
  light.addColorStop(0.26, 'rgba(255, 255, 255, 0)');
  light.addColorStop(0.78, 'rgba(255, 255, 255, 0)');
  light.addColorStop(1, 'rgba(255, 255, 255, .7)');
  knob();
  c.fillStyle = light;
  c.fill();
  c.lineWidth = s.width * 0.09;
  c.strokeStyle = 'rgba(255, 255, 255, .9)';
  c.stroke();
  c.restore();

  knob();
  c.lineWidth = Math.max(0.6, s.width * 0.013);
  c.strokeStyle = RIM;
  c.stroke();
  c.restore();
}
