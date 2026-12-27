// Small helpers for everything that moves. Moving parts are drawn directly and not through React, which would
// render the page again for every frame.

export const clamp = (x: number, min = 0, max = 1) => Math.min(max, Math.max(min, x));
export const mix = (a: number, b: number, t: number) => a + (b - a) * t;
export const smooth = (x: number) => {
  const t = clamp(x);
  return t * t * (3 - 2 * t);
};
export const pause = (ms: number) => new Promise<void>(done => setTimeout(done, ms));

/** Whether the visitor asked for less motion. */
export const isCalm = () => matchMedia('(prefers-reduced-motion: reduce)').matches;

/** A spring without a bounce. It always starts from where it is now, so it can be turned around at any time. */
export class Spring {
  target: number;
  velocity = 0;

  /** @param response How quickly it gets there, in seconds. */
  constructor(public value: number, private readonly response = 0.32) {
    this.target = value;
  }

  /** Goes there at once. */
  set(value: number) {
    this.value = this.target = value;
    this.velocity = 0;
  }

  /**
   * @param close How near counts as arrived. Smaller numbers are for values from 0 to 1, larger ones for pixels.
   * @returns Whether it still moves.
   */
  step(dt: number, close = 0.0005) {
    const w = (2 * Math.PI) / this.response;
    const distance = this.value - this.target;
    const n = this.velocity + w * distance;
    const decay = Math.exp(-w * dt);
    this.value = this.target + (distance + n * dt) * decay;
    this.velocity = (this.velocity - w * n * dt) * decay;
    if (Math.abs(this.value - this.target) < close && Math.abs(this.velocity) < close * 10) this.set(this.target);
    return this.value !== this.target;
  }
}

/** Calls `draw` once per frame for as long as it returns true. */
export class FrameLoop {
  private frame: number | null = null;
  private last = 0;

  constructor(private readonly draw: (dt: number) => boolean) {}

  wake = () => {
    if (this.frame !== null) return;
    this.last = performance.now() - 16;
    this.frame = requestAnimationFrame(this.next);
  };

  stop() {
    if (this.frame !== null) cancelAnimationFrame(this.frame);
    this.frame = null;
  }

  private next = (now: number) => {
    const dt = clamp((now - this.last) / 1000, 0, 0.05);
    this.last = Math.max(this.last, now);
    this.frame = this.draw(dt) ? requestAnimationFrame(this.next) : null;
  };
}
