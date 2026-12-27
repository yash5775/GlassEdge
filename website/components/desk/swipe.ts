import type { Way } from './desk';

/** How far two fingers have to go before a swipe has a direction. */
const NEEDED = 40;
/** Older movement than this is forgotten, so a swipe can turn around. */
const REMEMBERED = 90;
/** How far past its border a direction still holds, in degrees. */
const HOLD = 6;

/** `spread` is how far a direction reaches to both sides. Corners are narrower than sides. */
const DIRECTIONS: { way: Way; angle: number; spread: number }[] = [
  { way: 'right', angle: 0, spread: 27 },
  { way: 'topRight', angle: 45, spread: 18 },
  { way: 'full', angle: 90, spread: 27 },
  { way: 'topLeft', angle: 135, spread: 18 },
  { way: 'left', angle: 180, spread: 27 },
  { way: 'bottomLeft', angle: -135, spread: 18 },
  { way: 'free', angle: -90, spread: 27 },
  { way: 'bottomRight', angle: -45, spread: 18 },
];

const angleBetween = (a: number, b: number) => {
  const difference = Math.abs(a - b) % 360;
  return Math.min(difference, 360 - difference);
};

/** Finds out which way two fingers go. The numbers are those of the app, see SwipeTracker.swift in EdgeKit. */
export class SwipeTracker {
  private x = 0;
  private y = 0;
  private direction: (typeof DIRECTIONS)[number] | null = null;

  /** @returns The direction so far, or null while the fingers haven't gone far enough. */
  add(dx: number, dy: number): Way | null {
    this.x += dx;
    this.y += dy;
    const distance = Math.hypot(this.x, this.y);
    if (distance > REMEMBERED) {
      this.x *= REMEMBERED / distance;
      this.y *= REMEMBERED / distance;
    }
    if (distance < NEEDED) {
      this.direction = null;
      return null;
    }
    const angle = (Math.atan2(this.y, this.x) * 180) / Math.PI;
    const outside = (d: (typeof DIRECTIONS)[number]) => angleBetween(angle, d.angle) - d.spread;
    if (!this.direction || outside(this.direction) > HOLD) {
      this.direction = DIRECTIONS.reduce((best, next) => (outside(next) < outside(best) ? next : best));
    }
    return this.direction.way;
  }
}
