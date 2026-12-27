import type { KeyboardEvent, PointerEvent } from 'react';
import { clamp, FrameLoop, isCalm, pause, Spring } from '@/lib/motion';
import { Store } from '@/lib/store';
import { SwipeTracker } from './swipe';

export type WindowName = 'notes' | 'photos';
export type Place = 'full' | 'left' | 'right' | 'topLeft' | 'topRight' | 'bottomLeft' | 'bottomRight';
/** Where a swipe or an arrow sends a window. `free` gives it its old size back. */
export type Way = Place | 'free';

export const TITLES: Record<WindowName, string> = { notes: 'Notes', photos: 'Photos' };
const PLACES: Record<Place, { label: string; column?: 'left' | 'right'; row?: 'top' | 'bottom' }> = {
  full: { label: 'Fills the screen' },
  left: { label: 'Left half', column: 'left' },
  right: { label: 'Right half', column: 'right' },
  topLeft: { label: 'Top left quarter', column: 'left', row: 'top' },
  topRight: { label: 'Top right quarter', column: 'right', row: 'top' },
  bottomLeft: { label: 'Bottom left quarter', column: 'left', row: 'bottom' },
  bottomRight: { label: 'Bottom right quarter', column: 'right', row: 'bottom' },
};
export const SPLIT = { min: 0.28, max: 0.72 };

type Frame = { x: number; y: number; width: number; height: number };

/** Where the windows are when they are free, in parts of the desktop. */
const FREE: Record<WindowName, Frame> = {
  notes: { x: 0.1, y: 0.16, width: 0.44, height: 0.66 },
  photos: { x: 0.56, y: 0.2, width: 0.32, height: 0.62 },
};
/** The same for a desktop that is taller than wide. */
const FREE_TALL: Record<WindowName, Frame> = {
  notes: { x: 0.06, y: 0.1, width: 0.7, height: 0.5 },
  photos: { x: 0.4, y: 0.46, width: 0.52, height: 0.46 },
};

export type DeskState = {
  front: WindowName;
  places: Record<WindowName, Place | null>;
  /** The place that is shown while two fingers swipe. */
  target: Place | null;
  /** Where the border between two windows is, in percent. */
  split: number;
  message: string;
};

export type DeskElements = {
  desk: HTMLElement;
  target: HTMLElement;
  divider: HTMLElement;
  windows: Record<WindowName, HTMLElement>;
  bars: Record<WindowName, HTMLElement>;
};

/** The windows next to each other, if there are two that share the desktop. */
export function pairOf({ places }: DeskState): { left: WindowName; right: WindowName } | null {
  if (places.notes === 'left' && places.photos === 'right') return { left: 'notes', right: 'photos' };
  if (places.photos === 'left' && places.notes === 'right') return { left: 'photos', right: 'notes' };
  return null;
}

class DeskWindow {
  readonly springs = {
    x: new Spring(0, 0.34),
    y: new Spring(0, 0.34),
    width: new Spring(0, 0.34),
    height: new Spring(0, 0.34),
  };
  /** Somebody dragged it, so it keeps this free place. */
  wasMoved = false;

  constructor(public free: Frame) {}

  moveTo(frame: Partial<Frame>, isInstant: boolean) {
    for (const side of Object.keys(frame) as (keyof Frame)[]) {
      const to = frame[side]!;
      if (isInstant) this.springs[side].set(to);
      else this.springs[side].target = to;
    }
  }
}

type Drag = {
  name: WindowName;
  pointer: number;
  start: { x: number; y: number };
  /** Where the pointer is on the desktop. */
  x: number;
  y: number;
  /** Where it holds the title bar: a part of the width, and a distance from the top. */
  grabX: number;
  grabY: number;
  isMoving: boolean;
};

type Swipe = {
  name: WindowName;
  tracker: SwipeTracker;
  way: Way | null;
  fastest: number;
  last: number;
  /** For how many events in a row it got slower. */
  slowing: number;
  isDone: boolean;
};

/** The desktop with two windows. React shows its state, and it moves the windows by itself. */
export class Desk {
  readonly store = new Store<DeskState>({
    front: 'photos',
    places: { notes: 'left', photos: null },
    target: null,
    split: 50,
    message: '',
  });

  private readonly windows: Record<WindowName, DeskWindow> = {
    notes: new DeskWindow(FREE.notes),
    photos: new DeskWindow(FREE.photos),
  };
  private elements!: DeskElements;
  private size = { width: 0, height: 0 };
  /** Where windows can be: the desktop without the menu bar and the gaps. */
  private area: Frame & { gap: number } = { x: 0, y: 0, width: 0, height: 0, gap: 0 };
  private split = 0.5;
  private wasUsed = false;
  private drag: Drag | null = null;
  private dividerDrag: { pointer: number; x: number; split: number } | null = null;
  private swipe: Swipe | null = null;
  private swipeEnd?: ReturnType<typeof setTimeout>;
  private lastScroll = -Infinity;
  /** The last swipe on this title bar changed nothing, so the next one scrolls the page. */
  private idleBar: WindowName | null = null;
  private readonly loop = new FrameLoop(dt => this.drawFrame(dt));

  // MARK: - Start and end

  /** @returns Stops everything. */
  mount(elements: DeskElements) {
    this.elements = elements;
    const page = new AbortController();
    const { signal } = page;
    // React can't keep the page from scrolling, because its wheel events are passive.
    for (const name of ['notes', 'photos'] as const) {
      elements.bars[name].addEventListener('wheel', event => this.scroll(name, event), { passive: false, signal });
    }
    const noteScroll = () => (this.lastScroll = performance.now());
    addEventListener('wheel', noteScroll, { passive: true, signal });
    addEventListener('scroll', noteScroll, { passive: true, signal });

    const resizing = new ResizeObserver(() => this.measure());
    resizing.observe(elements.desk);
    const seeing = new IntersectionObserver(([entry]) => {
      if (!entry.isIntersecting) return;
      seeing.disconnect();
      this.playStart(signal);
    }, { threshold: 0.65 });
    seeing.observe(elements.desk);
    this.measure();

    return () => {
      page.abort();
      resizing.disconnect();
      seeing.disconnect();
      clearTimeout(this.swipeEnd);
      this.loop.stop();
    };
  }

  private measure() {
    const { desk } = this.elements;
    const width = desk.clientWidth;
    const height = desk.clientHeight;
    const unit = Math.max(width * 0.0112, 9.5);
    const gap = Math.round(unit * 0.8);
    const menuBar = unit * 2.6;
    desk.style.setProperty('--u', `${unit}px`);
    this.size = { width, height };
    this.area = { x: gap, y: menuBar + gap, width: width - 2 * gap, height: height - menuBar - 2 * gap, gap };

    const free = height > width ? FREE_TALL : FREE;
    for (const name of ['notes', 'photos'] as const) {
      const window = this.windows[name];
      if (!window.wasMoved) window.free = free[name];
      window.moveTo(this.goal(name), true);
    }
    this.loop.wake();
  }

  /** Once, when the desktop is first seen: the photo window goes to its place, which shows what this is about. */
  private async playStart(signal: AbortSignal) {
    const isOver = () => this.wasUsed || signal.aborted;
    if (isOver()) return;
    await pause(500);
    if (isOver()) return;
    this.aim('right');
    await pause(620);
    if (!isOver()) this.place('photos', 'right');
    this.aim(null);
  }

  // MARK: - Places

  private frameFor(place: Place): Frame {
    const { x, y, width, height, gap } = this.area;
    const { column, row } = PLACES[place];
    const left = (width - gap) * this.split;
    const half = (height - gap) / 2;
    return {
      x: column === 'right' ? x + left + gap : x,
      y: row === 'bottom' ? y + half + gap : y,
      width: column === 'left' ? left : column === 'right' ? width - gap - left : width,
      height: row ? half : height,
    };
  }

  /** Where a window belongs. */
  private goal(name: WindowName): Frame {
    const place = this.store.get().places[name];
    if (place) return this.frameFor(place);
    const { x, y, width, height } = this.windows[name].free;
    return {
      x: x * this.size.width,
      y: y * this.size.height,
      width: width * this.size.width,
      height: height * this.size.height,
    };
  }

  /** @returns Whether the window wasn't there already. */
  private place(name: WindowName, way: Way) {
    const { places } = this.store.get();
    if (way === (places[name] ?? 'free')) {
      this.say(name, way === 'free' ? 'Already free' : PLACES[way].label);
      return false;
    }
    if (!pairOf(this.store.get())) this.setSplit(0.5);
    this.store.set({ places: { ...places, [name]: way === 'free' ? null : way } });
    const isInstant = isCalm();
    this.windows[name].moveTo(this.goal(name), isInstant);
    const pair = pairOf(this.store.get());
    if (pair) for (const side of Object.values(pair)) this.windows[side].moveTo(this.goal(side), isInstant);
    this.say(name, way === 'free' ? 'Old size' : PLACES[way].label);
    this.loop.wake();
    return true;
  }

  private setSplit(split: number) {
    this.split = clamp(split, SPLIT.min, SPLIT.max);
    this.store.set({ split: Math.round(this.split * 100) });
  }

  private say(name: WindowName, message: string) {
    this.store.set({ message: `${TITLES[name]}: ${message}` });
  }

  raise(name: WindowName) {
    this.store.set({ front: name });
  }

  /** An arrow button. */
  send(way: Way) {
    this.wasUsed = true;
    this.place(this.store.get().front, way);
  }

  /** Shows where the window would go. */
  private aim(way: Way | null) {
    const place = way === 'free' ? null : way;
    const before = this.store.get().target;
    if (place === before) return;
    this.store.set({ target: place });
    if (!place) return;
    const { target } = this.elements;
    const { x, y, width, height } = this.frameFor(place);
    target.style.transform = `translate(${x}px, ${y}px)`;
    target.style.width = `${width}px`;
    target.style.height = `${height}px`;
    if (isCalm()) return;
    target.animate([{ scale: '.97' }, { scale: '1' }], { duration: 220, easing: 'cubic-bezier(.23, 1, .32, 1)' });
  }

  // MARK: - Drawing

  private drawFrame(dt: number) {
    let isMoving = false;
    for (const name of ['notes', 'photos'] as const) {
      const { springs } = this.windows[name];
      for (const spring of Object.values(springs)) {
        if (spring.value !== spring.target) isMoving = spring.step(dt, 0.05) || isMoving;
      }
      if (this.drag?.name === name && this.drag.isMoving) this.followPointer(this.drag);
      const { style } = this.elements.windows[name];
      style.transform = `translate(${springs.x.value}px, ${springs.y.value}px)`;
      style.width = `${springs.width.value}px`;
      style.height = `${springs.height.value}px`;
    }
    const pair = pairOf(this.store.get());
    if (pair) {
      const { style } = this.elements.divider;
      style.transform = `translate(${this.windows[pair.right].springs.x.value - this.area.gap / 2}px, ${this.area.y}px)`;
      style.height = `${this.area.height}px`;
    }
    return isMoving;
  }

  // MARK: - Drag a window by its title bar

  private pointOnDesk(event: PointerEvent) {
    const { left, top } = this.elements.desk.getBoundingClientRect();
    return { x: event.clientX - left, y: event.clientY - top };
  }

  startDrag(name: WindowName, event: PointerEvent) {
    if (event.button || this.drag) return;
    this.wasUsed = true;
    event.currentTarget.setPointerCapture(event.pointerId);
    const { springs } = this.windows[name];
    const { x, y } = this.pointOnDesk(event);
    this.drag = {
      name, x, y,
      pointer: event.pointerId,
      start: { x: event.clientX, y: event.clientY },
      grabX: (x - springs.x.value) / springs.width.value,
      grabY: y - springs.y.value,
      isMoving: false,
    };
  }

  moveDrag(event: PointerEvent) {
    if (event.movementX || event.movementY) this.idleBar = null;
    const { drag } = this;
    if (drag?.pointer !== event.pointerId) return;
    Object.assign(drag, this.pointOnDesk(event));
    if (!drag.isMoving) {
      if (Math.hypot(event.clientX - drag.start.x, event.clientY - drag.start.y) < 4) return;
      drag.isMoving = true;
      this.free(drag.name);
    }
    this.loop.wake();
  }

  /** A window that is dragged away from its place gets its old size back, under the pointer. */
  private free(name: WindowName) {
    const { places } = this.store.get();
    if (!places[name]) return;
    this.store.set({ places: { ...places, [name]: null } });
    const { width, height } = this.goal(name);
    this.windows[name].moveTo({ width, height }, isCalm());
  }

  private followPointer({ name, x, y, grabX, grabY }: Drag) {
    const { springs } = this.windows[name];
    springs.x.set(x - grabX * springs.width.value);
    springs.y.set(clamp(y - grabY, this.area.y - this.area.gap, this.size.height - 40));
  }

  endDrag(event: PointerEvent) {
    const { drag } = this;
    if (drag?.pointer !== event.pointerId) return;
    this.drag = null;
    if (!drag.isMoving) return;
    const window = this.windows[drag.name];
    const width = window.springs.width.target;
    const height = window.springs.height.target;
    window.wasMoved = true;
    window.free = {
      x: (drag.x - drag.grabX * width) / this.size.width,
      y: window.springs.y.value / this.size.height,
      width: width / this.size.width,
      height: height / this.size.height,
    };
    window.moveTo(this.goal(drag.name), false);
    this.loop.wake();
  }

  // MARK: - Swipe on a title bar with two fingers

  private scroll(name: WindowName, event: WheelEvent) {
    // Somebody who scrolls the page over a window wants to go on scrolling.
    const isScrolling = performance.now() - this.lastScroll < 260;
    if (event.ctrlKey || (!this.swipe && (isScrolling || this.idleBar === name))) return;
    event.preventDefault();
    event.stopPropagation();
    this.wasUsed = true;
    if (!this.swipe) {
      this.swipe = { name, tracker: new SwipeTracker(), way: null, fastest: 0, last: 0, slowing: 0, isDone: false };
      this.raise(name);
    }
    if (!this.swipe.isDone) this.followSwipe(this.swipe, event);

    // A web page isn't told when the fingers leave the trackpad, so the swipe is over when it stops.
    clearTimeout(this.swipeEnd);
    this.swipeEnd = setTimeout(() => {
      this.finishSwipe();
      this.swipe = null;
    }, 130);
  }

  private followSwipe(swipe: Swipe, event: WheelEvent) {
    // Only Safari says whether scrolling is turned around. It is on nearly every Mac.
    const isTurned = (event as { webkitDirectionInvertedFromDevice?: boolean }).webkitDirectionInvertedFromDevice;
    const unit = (event.deltaMode ? 16 : 1) * (isTurned === false ? -1 : 1);
    const speed = Math.hypot(event.deltaX, event.deltaY) * Math.abs(unit);
    swipe.way = swipe.tracker.add(-event.deltaX * unit, event.deltaY * unit);
    this.aim(swipe.way);

    // It is also over when the fingers are gone and it only rolls out.
    if (speed !== swipe.last) swipe.slowing = speed < swipe.last ? swipe.slowing + 1 : 0;
    swipe.fastest = Math.max(swipe.fastest, speed);
    swipe.last = speed;
    if (swipe.way && swipe.slowing >= 4 && speed < swipe.fastest * 0.5) this.finishSwipe();
  }

  private finishSwipe() {
    const { swipe } = this;
    if (!swipe || swipe.isDone) return;
    swipe.isDone = true;
    this.aim(null);
    if (swipe.way && !this.place(swipe.name, swipe.way)) this.idleBar = swipe.name;
  }

  // MARK: - The border between two windows moves both

  private moveDivider(split: number) {
    this.wasUsed = true;
    this.setSplit(split);
    const pair = pairOf(this.store.get());
    if (pair) for (const side of Object.values(pair)) this.windows[side].moveTo(this.goal(side), true);
    this.loop.wake();
  }

  grabDivider(event: PointerEvent) {
    if (event.button || this.dividerDrag) return;
    event.currentTarget.setPointerCapture(event.pointerId);
    this.wasUsed = true;
    this.dividerDrag = { pointer: event.pointerId, x: event.clientX, split: this.split };
  }

  dragDivider(event: PointerEvent) {
    const drag = this.dividerDrag;
    if (drag?.pointer !== event.pointerId) return;
    this.moveDivider(drag.split + (event.clientX - drag.x) / (this.area.width - this.area.gap));
  }

  releaseDivider(event: PointerEvent) {
    if (this.dividerDrag?.pointer === event.pointerId) this.dividerDrag = null;
  }

  pressDividerKey(event: KeyboardEvent) {
    const step = { ArrowLeft: -0.04, ArrowRight: 0.04 }[event.key];
    if (!step) return;
    event.preventDefault();
    this.moveDivider(this.split + step);
  }
}
