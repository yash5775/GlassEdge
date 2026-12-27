'use client';

import Image from 'next/image';
import { type ReactNode, type Ref, useEffect, useRef, useState } from 'react';
import coast from '@/assets/coast.webp';
import { useStore } from '@/lib/store';
import { Icon } from '../Icon';
import { Desk, pairOf, SPLIT, TITLES, type Way, type WindowName } from './desk';

/** In the order of the grid. The message for screen readers fills its empty middle. */
const ARROWS: { way: Way; label: string; angle: number }[] = [
  { way: 'topLeft', label: 'Top left quarter', angle: -45 },
  { way: 'full', label: 'Fill the screen', angle: 0 },
  { way: 'topRight', label: 'Top right quarter', angle: 45 },
  { way: 'left', label: 'Left half', angle: -90 },
  { way: 'right', label: 'Right half', angle: 90 },
  { way: 'bottomLeft', label: 'Bottom left quarter', angle: -135 },
  { way: 'free', label: 'Back to its old size', angle: 180 },
  { way: 'bottomRight', label: 'Bottom right quarter', angle: 135 },
];

type Props = { desk: Desk };

/** A small desktop with windows that can be swiped and dragged, as in the app. */
export function Windows() {
  const [desk] = useState(() => new Desk());
  const root = useRef<HTMLDivElement>(null);
  const target = useRef<HTMLDivElement>(null);
  const divider = useRef<HTMLDivElement>(null);
  const notes = useRef<HTMLDivElement>(null);
  const notesBar = useRef<HTMLDivElement>(null);
  const photos = useRef<HTMLDivElement>(null);
  const photosBar = useRef<HTMLDivElement>(null);
  const hasTarget = useStore(desk.store, state => state.target !== null);

  useEffect(() => desk.mount({
    desk: root.current!,
    target: target.current!,
    divider: divider.current!,
    windows: { notes: notes.current!, photos: photos.current! },
    bars: { notes: notesBar.current!, photos: photosBar.current! },
  }), [desk]);

  return (
    <section className="windows wrap" id="windows" aria-labelledby="windows-title">
      <div className="head">
        <div>
          <h2 id="windows-title">Swipe windows <br />into <i>place</i></h2>
          <p>
            Point at the top of a window and swipe with two fingers.{' '}
            <span className="mouse">Do it right here, or use the arrows.</span>
            <span className="touch">Try it here with the arrows.</span>
          </p>
        </div>
        <Arrows desk={desk} />
      </div>

      <div className="desk" ref={root}>
        <MenuBar desk={desk} />
        <div className={hasTarget ? 'target on' : 'target'} ref={target} aria-hidden="true" />
        <DeskWindow desk={desk} name="notes" ref={notes} bar={notesBar}>
          <div className="side" aria-hidden="true">
            <span>Today</span><span>Ideas</span><span className="on">Trip</span><span>Recipes</span><span>Books</span>
          </div>
          <div className="text">
            <strong>Trip to the coast</strong>
            Leave before eight.<br />
            Ferry at 10:40, platform two.<br />
            Pack the film camera and the big towel.<br />
            Lunch by the harbour wall.<br />
            Low water at 15:20, walk out to the sandbank.<br />
            Last ferry back at 19:05.
          </div>
        </DeskWindow>
        <DeskWindow desk={desk} name="photos" ref={photos} bar={photosBar}>
          <Image src={coast} alt="Turquoise water over white sand, seen from space" draggable={false} />
        </DeskWindow>
        <Divider desk={desk} ref={divider} />
      </div>

      <ul className="facts">
        <li><b>Drag a window away</b> and it gets its old size back.</li>
        <li><b>Drag the border</b> between two windows and both change size.</li>
        <li><b>Feel a small tap</b> from the trackpad when a window finds its place.</li>
      </ul>
    </section>
  );
}

function Arrows({ desk }: Props) {
  const current = useStore(desk.store, ({ places, front }) => places[front]);
  const message = useStore(desk.store, state => state.message);
  const buttons = ARROWS.map(({ way, label, angle }) => (
    <button
      key={way}
      type="button"
      className={way === current ? 'on' : undefined}
      aria-label={label}
      onClick={() => desk.send(way)}
    >
      <Icon name="arrow" style={{ rotate: `${angle}deg` }} />
    </button>
  ));
  return (
    <div className="arrows" role="group" aria-label="Move the front window">
      {buttons.slice(0, 4)}
      <span className="told" role="status">{message}</span>
      {buttons.slice(4)}
    </div>
  );
}

function MenuBar({ desk }: Props) {
  const front = useStore(desk.store, state => state.front);
  return (
    <div className="menubar" aria-hidden="true">
      <b>{TITLES[front]}</b><span>File</span><span>Edit</span><span>View</span><span>Window</span>
      <em />
      <MenuBarIcon />
      <span>Sun 27 Dec 9:41</span>
    </div>
  );
}

type DeskWindowProps = Props & {
  name: WindowName;
  ref: Ref<HTMLDivElement>;
  bar: Ref<HTMLDivElement>;
  children: ReactNode;
};

function DeskWindow({ desk, name, ref, bar, children }: DeskWindowProps) {
  const isFront = useStore(desk.store, state => state.front === name);
  return (
    <div
      className={isFront ? `win ${name} front` : `win ${name}`}
      ref={ref}
      role="group"
      aria-label={`${TITLES[name]} window`}
      onPointerDown={() => desk.raise(name)}
    >
      <div
        className="bar"
        ref={bar}
        onPointerDown={event => desk.startDrag(name, event)}
        onPointerMove={event => desk.moveDrag(event)}
        onPointerUp={event => desk.endDrag(event)}
        onPointerCancel={event => desk.endDrag(event)}
      >
        <i /><i /><i />
      </div>
      {children}
    </div>
  );
}

function Divider({ desk, ref }: Props & { ref: Ref<HTMLDivElement> }) {
  const hasPair = useStore(desk.store, state => pairOf(state) !== null);
  const split = useStore(desk.store, state => state.split);
  return (
    <div
      className="divider"
      ref={ref}
      hidden={!hasPair}
      role="separator"
      tabIndex={0}
      aria-orientation="vertical"
      aria-label="Border between the two windows"
      aria-valuemin={SPLIT.min * 100}
      aria-valuemax={SPLIT.max * 100}
      aria-valuenow={split}
      onPointerDown={event => desk.grabDivider(event)}
      onPointerMove={event => desk.dragDivider(event)}
      onPointerUp={event => desk.releaseDivider(event)}
      onPointerCancel={event => desk.releaseDivider(event)}
      onKeyDown={event => desk.pressDividerKey(event)}
    />
  );
}

/** The icon of GlassEdge. */
function MenuBarIcon() {
  return (
    <svg viewBox="0 0 18 18">
      <path d="M11.664 3.75C12.985 3.75 13.645 3.75 14.356 3.975C15.132 4.257 15.743 4.868 16.025 5.644C16.25 6.355 16.25 7.015 16.25 8.336L16.25 9.664C16.25 10.985 16.25 11.645 16.025 12.356C15.743 13.132 15.132 13.743 14.356 14.025C13.645 14.25 12.985 14.25 11.664 14.25L6.336 14.25C5.015 14.25 4.355 14.25 3.644 14.025C2.868 13.743 2.257 13.132 1.975 12.356C1.75 11.645 1.75 10.985 1.75 9.664L1.75 8.336C1.75 7.015 1.75 6.355 1.975 5.644C2.257 4.868 2.868 4.257 3.644 3.975C4.355 3.75 5.015 3.75 6.336 3.75Z" fill="none" stroke="currentColor" strokeWidth="1.5" />
      <path d="M10 6.6h2.2c.8 0 1.3.5 1.3 1.3v2.3" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" />
    </svg>
  );
}
