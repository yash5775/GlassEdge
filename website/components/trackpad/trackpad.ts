import type { KeyboardEvent, PointerEvent } from 'react';
import { type Box, drawCorner, drawIdleEdge, drawSlider, pointFor } from '@/lib/edge-line';
import { clamp, FrameLoop, isCalm, mix, pause, Spring } from '@/lib/motion';
import { Store } from '@/lib/store';
import type { IconName } from '../Icon';
import { drawSound, type SoundLayout } from './sound';

export type Slider = 'volume' | 'brightness' | 'keyLight';
/** What one part of the trackpad does. */
export type Feature = Slider | 'music' | 'mute';

const SLIDERS: Slider[] = ['volume', 'keyLight', 'brightness'];
const NAMES: Record<Slider, string> = { volume: 'Volume', brightness: 'Brightness', keyLight: 'Keyboard light' };
export const SONGS = [
  { title: 'Low Tide', artist: 'Harbour Lights', progress: 0.18 },
  { title: 'Winter Road', artist: 'Northern Rooms', progress: 0.46 },
  { title: 'Shallow Water', artist: 'Harbour Lights', progress: 0.3 },
];
/** What the buttons below the trackpad play. */
const DEMOS: Record<Slider, number[]> = { volume: [0.2, 0.7], brightness: [0.3, 0.8], keyLight: [0.05, 1] };
/** This brightness is how the page normally looks. */
const NORMAL_BRIGHTNESS = 0.8;

type Message = { value?: string; icon?: IconName; label: string };

export type TrackpadState = {
  active: Feature | null;
  /** In percent. */
  levels: Record<Slider, number>;
  isMuted: boolean;
  song: number;
  isPlaying: boolean;
  /** The music button that was just used: -1, 0 or 1. */
  pressed: number | null;
  message: Message;
  /** For screen readers. */
  announcement: string;
};

export type TrackpadElements = {
  hero: HTMLElement;
  words: HTMLElement;
  stage: HTMLElement;
  pad: HTMLElement;
  edges: HTMLElement;
  sliders: HTMLCanvasElement;
  sound: HTMLCanvasElement;
  lightKeys: HTMLElement;
  dim: HTMLElement;
};

/** A finger on a slider. */
type Grip = {
  pointer: number;
  /** Where the finger is along the edge. */
  at: number;
  /** From the finger to the knob. */
  offset: number;
  /** Set while the knob is on its way to the finger. */
  pull?: { from: number; start: number };
};

type Size = { width: number; height: number; edge: number; gap: number; scale: number };

const springs = (values: Record<Slider, number>, response: number): Record<Slider, Spring> => ({
  volume: new Spring(values.volume, response),
  brightness: new Spring(values.brightness, response),
  keyLight: new Spring(values.keyLight, response),
});
const IDLE: Message = { label: 'Slide an edge' };
const START = { volume: 0.64, brightness: NORMAL_BRIGHTNESS, keyLight: 0.5 };
const NONE = { volume: 0, brightness: 0, keyLight: 0 };

/** The trackpad at the top of the page. React shows its state, and it draws everything that moves by itself. */
export class Trackpad {
  readonly store = new Store<TrackpadState>({
    active: null,
    levels: { volume: 64, brightness: 80, keyLight: 50 },
    isMuted: false,
    song: 0,
    isPlaying: true,
    pressed: null,
    message: IDLE,
    announcement: '',
  });

  private readonly level = springs(START, 0.3);
  private readonly shown = springs(NONE, 0.24);
  private readonly press = springs(NONE, 0.22);
  /** How much of the sound around the trackpad is seen. */
  private readonly sound = new Spring(0, 0.5);
  /** Whether the trackpad is on the screen. */
  private readonly near = new Spring(1, 0.4);
  /** Where the rings of sound are, and how fast they move. */
  private rings = 0;
  private ringSpeed = 0;

  private elements!: TrackpadElements;
  private size!: Size;
  private boxes!: Record<Slider, Box>;
  private soundLayout!: SoundLayout;
  private drawnSound = '';

  private readonly grips = new Map<Slider, Grip>();
  private swipeStart: number | null = null;
  private didSwipe = false;
  private lastCornerTap = -Infinity;
  /** Counts up when somebody does something, which ends every demo. */
  private demo = 0;
  private resting?: ReturnType<typeof setTimeout>;
  private readonly loop = new FrameLoop(dt => this.drawFrame(dt));

  // MARK: - Start and end

  /** @returns Stops everything. */
  mount(elements: TrackpadElements) {
    this.elements = elements;
    const page = new AbortController();
    const { signal } = page;
    addEventListener('pagehide', this.stopDemo, { signal });
    addEventListener('pointerup', this.endSwipe, { signal });
    addEventListener('pointercancel', () => (this.swipeStart = null), { signal });

    const resizing = new ResizeObserver(() => this.measure());
    resizing.observe(elements.hero);
    // A dark page would be strange further down, so it only stays dark while the trackpad can be seen.
    const seeing = new IntersectionObserver(([entry]) => {
      this.near.target = Number(entry.isIntersecting);
      this.loop.wake();
    });
    seeing.observe(elements.stage);
    this.measure();

    const pictures = [...elements.stage.querySelectorAll<HTMLImageElement>('.keys img')];
    Promise.all([document.fonts.ready, ...pictures.map(picture => picture.decode().catch(() => {}))]).then(() => {
      if (signal.aborted) return;
      this.measure();
      const start = () => {
        if (document.hidden || this.demo > 0) return;
        document.removeEventListener('visibilitychange', start);
        if (scrollY < 200) this.playStart();
        else this.show('volume');
      };
      document.addEventListener('visibilitychange', start, { signal });
      start();
    });

    return () => {
      page.abort();
      resizing.disconnect();
      seeing.disconnect();
      this.stopDemo();
      this.demo = 0;
      this.loop.stop();
      clearTimeout(this.resting);
    };
  }

  private measure() {
    const { hero, words, pad, edges, sliders, sound } = this.elements;
    const width = pad.clientWidth;
    const height = pad.clientHeight;
    const edge = width * 0.058;
    const gap = width * 0.02;
    const scale = Math.min(3, devicePixelRatio || 1);
    this.size = { width, height, edge, gap, scale };

    const start = gap * 2 + edge;
    const tall = height - 4 * gap - 2 * edge;
    this.boxes = {
      volume: [width - gap - edge, start, edge, tall],
      brightness: [gap, start, edge, tall],
      keyLight: [start, gap, width - 4 * gap - 2 * edge, edge],
    };

    const origin = hero.getBoundingClientRect();
    const place = (element: HTMLElement) => {
      const { left, top, right, bottom } = element.getBoundingClientRect();
      return new DOMRect(left - origin.left, top - origin.top, right - left, bottom - top);
    };
    this.soundLayout = {
      width: hero.clientWidth,
      height: hero.clientHeight,
      scale: Math.min(2, scale),
      pad: place(pad),
      words: place(words),
      edges: place(edges),
    };

    sliders.width = Math.round(width * scale);
    sliders.height = Math.round(height * scale);
    sound.width = Math.round(this.soundLayout.width * this.soundLayout.scale);
    sound.height = Math.round(this.soundLayout.height * this.soundLayout.scale);
    this.drawnSound = '';
    this.loop.wake();
  }

  // MARK: - Drawing

  private drawFrame(dt: number) {
    this.pullKnobs();
    let isMoving = [...this.grips.values()].some(grip => grip.pull);
    const all = [this.level, this.shown, this.press].flatMap(group => Object.values(group));
    for (const spring of [...all, this.sound, this.near]) isMoving = spring.step(dt) || isMoving;

    if (this.ringSpeed > 0) {
      this.ringSpeed = isCalm() ? 0 : this.ringSpeed * Math.exp(-dt / 0.5);
      if (this.ringSpeed < 0.02) this.ringSpeed = 0;
      this.rings += this.ringSpeed * this.size.width * 1.1 * dt;
      isMoving ||= this.ringSpeed > 0;
    }

    this.drawSliders();
    const volume = this.level.volume.value;
    const sound = [volume, this.sound.value, this.rings].join();
    if (sound !== this.drawnSound) {
      this.drawnSound = sound;
      const c = this.elements.sound.getContext('2d');
      if (c) drawSound(c, this.soundLayout, volume * this.sound.value, this.rings);
    }

    // Less than normal makes everything darker.
    const darkness = clamp((NORMAL_BRIGHTNESS - this.level.brightness.value) / NORMAL_BRIGHTNESS) * 0.42;
    this.elements.dim.style.opacity = (darkness * this.near.value).toFixed(3);
    this.elements.lightKeys.style.opacity = this.level.keyLight.value.toFixed(3);
    return isMoving;
  }

  private drawSliders() {
    const c = this.elements.sliders.getContext('2d');
    if (!c) return;
    const { width, height, edge, gap, scale } = this.size;
    c.setTransform(scale, 0, 0, scale, 0, 0);
    c.clearRect(0, 0, width, height);

    for (const slider of SLIDERS) drawIdleEdge(c, this.boxes[slider], 1 - this.shown[slider].value);
    // The top right corner has a button instead.
    const near = gap + edge / 2;
    drawCorner(c, near, near, edge);
    drawCorner(c, near, height - near, edge);
    drawCorner(c, width - near, height - near, edge);
    for (const slider of SLIDERS) {
      drawSlider(c, this.boxes[slider], {
        value: this.level[slider].value,
        press: clamp(this.press[slider].value),
        alpha: clamp(this.shown[slider].value),
        scale,
      });
    }
  }

  // MARK: - What is shown

  /** Shows what one part does. Everything that belongs to another part goes away. */
  private show(feature: Feature) {
    clearTimeout(this.resting);
    this.store.set({ active: feature });
    for (const slider of SLIDERS) this.shown[slider].target = Number(slider === feature);
    this.sound.target = Number(feature === 'volume' && !this.store.get().isMuted);
    this.loop.wake();
  }

  private say(message: Message) {
    const now = this.store.get().message;
    if (now.value === message.value && now.icon === message.icon && now.label === message.label) return;
    this.store.set({ message });
  }

  private rest(ms = 1600) {
    clearTimeout(this.resting);
    this.resting = setTimeout(() => this.say(IDLE), ms);
  }

  // MARK: - Sliders

  private change(slider: Slider, to: number) {
    const value = clamp(to);
    const before = this.level[slider].target;
    this.level[slider].set(value);
    if (slider === 'volume') {
      if (this.store.get().isMuted) {
        this.store.set({ isMuted: false });
        this.sound.target = 1;
      }
      this.ringSpeed = Math.max(this.ringSpeed, clamp(Math.abs(value - before) * 14, 0.25, 1));
    }

    const percent = Math.round(value * 100);
    const { levels } = this.store.get();
    if (levels[slider] !== percent) this.store.set({ levels: { ...levels, [slider]: percent } });
    this.say({ value: `${percent}%`, label: NAMES[slider] });
    this.loop.wake();
  }

  private axis(slider: Slider) {
    const axis = slider === 'keyLight' ? 0 : 1;
    return {
      start: pointFor(this.boxes[slider], 0)[axis],
      end: pointFor(this.boxes[slider], 1)[axis],
      of: (event: PointerEvent) => {
        const { left, top } = this.elements.pad.getBoundingClientRect();
        return axis ? event.clientY - top : event.clientX - left;
      },
    };
  }

  private follow(slider: Slider, grip: Grip) {
    const { start, end } = this.axis(slider);
    this.change(slider, (grip.at + grip.offset - start) / (end - start));
  }

  /** A finger on the knob keeps its place on it. A finger anywhere else pulls the knob to itself. */
  grab(slider: Slider, event: PointerEvent) {
    if (this.grips.has(slider) || event.button) return;
    event.currentTarget.setPointerCapture(event.pointerId);
    this.stopDemo();
    this.show(slider);
    this.press[slider].target = 1;

    const { start, end, of } = this.axis(slider);
    const at = of(event);
    const offset = mix(start, end, this.level[slider].value) - at;
    const grip: Grip = { pointer: event.pointerId, at, offset };
    if (Math.abs(offset) > this.size.edge * 0.9) {
      if (isCalm()) grip.offset = 0;
      else grip.pull = { from: offset, start: performance.now() };
    }
    this.grips.set(slider, grip);
    this.follow(slider, grip);
  }

  drag(slider: Slider, event: PointerEvent) {
    const grip = this.grips.get(slider);
    if (grip?.pointer !== event.pointerId) return;
    grip.at = this.axis(slider).of(event);
    this.follow(slider, grip);
  }

  release(slider: Slider, event: PointerEvent) {
    if (this.grips.get(slider)?.pointer !== event.pointerId) return;
    this.grips.delete(slider);
    this.press[slider].target = 0;
    this.rest();
    this.loop.wake();
  }

  private pullKnobs() {
    for (const [slider, grip] of this.grips) {
      if (!grip.pull) continue;
      const progress = clamp((performance.now() - grip.pull.start) / 140);
      grip.offset = grip.pull.from * (1 - progress) ** 3;
      if (progress === 1) grip.pull = undefined;
      this.follow(slider, grip);
    }
  }

  pressKey(slider: Slider, event: KeyboardEvent) {
    const steps: Record<string, number> = {
      ArrowUp: 0.05, ArrowRight: 0.05, ArrowDown: -0.05, ArrowLeft: -0.05,
      PageUp: 0.2, PageDown: -0.2, Home: -1, End: 1,
    };
    const step = steps[event.key];
    if (!step) return;
    event.preventDefault();
    this.stopDemo();
    this.show(slider);
    this.change(slider, Math.round((this.level[slider].target + step) * 20) / 20);
    this.rest();
  }

  // MARK: - Music: tap a third of the bottom edge, or swipe along it

  startSwipe(event: PointerEvent) {
    this.swipeStart = event.clientX;
    this.didSwipe = false;
  }

  private endSwipe = (event: globalThis.PointerEvent) => {
    const start = this.swipeStart;
    this.swipeStart = null;
    if (start === null || Math.abs(event.clientX - start) <= 30) return;
    this.didSwipe = true;
    this.stopDemo();
    this.playSong(event.clientX > start ? 1 : -1);
    // The click that follows belongs to the swipe.
    setTimeout(() => (this.didSwipe = false));
  };

  tapSong(step: number) {
    if (this.didSwipe) return;
    this.stopDemo();
    this.playSong(step);
  }

  /** @param step -1 for the previous song, 1 for the next one, 0 to play or pause. */
  private playSong(step: number) {
    this.show('music');
    const state = this.store.get();
    const song = (state.song + step + SONGS.length) % SONGS.length;
    const isPlaying = step ? true : !state.isPlaying;
    const { title, artist } = SONGS[song];
    this.store.set({
      song, isPlaying, pressed: step,
      announcement: `${isPlaying ? 'Playing' : 'Paused'}: ${title}, ${artist}`,
    });
    if (step > 0) this.say({ icon: 'next', label: 'Next track' });
    else if (step < 0) this.say({ icon: 'previous', label: 'Previous track' });
    else this.say({ icon: 'play', label: isPlaying ? 'Playing' : 'Paused' });
    setTimeout(() => this.store.set({ pressed: null }), 260);
    this.rest();
  }

  // MARK: - Mute

  /** A corner wants two taps, as on the Mac. The keyboard and screen readers need only one press. */
  tapCorner(isKeyboard: boolean) {
    this.stopDemo();
    if (isKeyboard || performance.now() - this.lastCornerTap < 600) {
      this.lastCornerTap = -Infinity;
      this.toggleMute();
    } else {
      this.lastCornerTap = performance.now();
      this.say({ label: 'Tap once more' });
      this.rest(1200);
    }
  }

  private toggleMute() {
    const isMuted = !this.store.get().isMuted;
    this.store.set({ isMuted });
    this.show('mute');
    this.shown.volume.target = 1;
    this.sound.target = Number(!isMuted);
    if (!isMuted) this.ringSpeed = 1;
    this.say(isMuted ? { icon: 'mute', label: 'Sound off' } : { icon: 'sound', label: 'Sound on' });
    this.rest();
  }

  // MARK: - Demos

  private stopDemo = () => {
    this.demo++;
    for (const slider of SLIDERS) this.press[slider].target = 0;
  };

  async playDemo(feature: Feature) {
    this.stopDemo();
    if (feature === 'mute') return this.toggleMute();
    if (feature === 'music') return this.playSong(1);
    if (await this.sweep(this.demo, feature, DEMOS[feature])) this.rest();
  }

  /** The short start of the page. */
  private async playStart() {
    if (isCalm()) return this.show('volume');
    const me = this.demo;
    const isMine = () => me === this.demo;
    this.level.keyLight.set(0.05);
    await pause(500);
    if (!isMine() || !(await this.sweep(me, 'keyLight', [1], 850))) return;
    await pause(120);
    if (!isMine() || !(await this.sweep(me, 'brightness', [0.36, 0.8]))) return;
    this.playSong(1);
    await pause(900);
    if (!isMine()) return;
    this.level.volume.set(0.1);
    if (await this.sweep(me, 'volume', [0.68], 900)) this.rest(900);
  }

  /**
   * Moves a slider from stop to stop, the way a finger does.
   * @returns Whether it got to the end. Any touch ends it earlier.
   */
  private sweep(me: number, slider: Slider, stops: number[], msPerStop = 520) {
    this.show(slider);
    if (isCalm()) {
      this.change(slider, stops[stops.length - 1]);
      return Promise.resolve(true);
    }
    this.press[slider].target = 1;
    const start = performance.now();
    const points = [this.level[slider].value, ...stops];
    return new Promise<boolean>(done => {
      const frame = (now: number) => {
        if (me !== this.demo) return done(false);
        const progress = clamp((now - start) / msPerStop, 0, stops.length);
        const i = Math.min(stops.length - 1, Math.floor(progress));
        const t = progress - i;
        const eased = t < 0.5 ? 4 * t ** 3 : 1 - (2 - 2 * t) ** 3 / 2;
        this.change(slider, mix(points[i], points[i + 1], eased));
        if (progress < stops.length) return requestAnimationFrame(frame);
        this.press[slider].target = 0;
        this.loop.wake();
        done(true);
      };
      requestAnimationFrame(frame);
    });
  }
}
