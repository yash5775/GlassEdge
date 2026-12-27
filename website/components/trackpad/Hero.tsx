'use client';

import Image from 'next/image';
import { type ReactNode, useEffect, useRef, useState } from 'react';
import coverAndros from '@/assets/cover-andros.webp';
import coverIceland from '@/assets/cover-iceland.webp';
import coverReef from '@/assets/cover-reef.webp';
import keysOff from '@/assets/keys-off.webp';
import keysOn from '@/assets/keys-on.webp';
import { useStore } from '@/lib/store';
import { Icon, type IconName } from '../Icon';
import { type Feature, type Slider, SONGS, Trackpad } from './trackpad';

const COVERS = [coverAndros, coverIceland, coverReef];

const EDGES: { slider: Slider; side: string; label: string; orientation: 'vertical' | 'horizontal' }[] = [
  { slider: 'volume', side: 'right', label: 'Volume, right edge', orientation: 'vertical' },
  { slider: 'brightness', side: 'left', label: 'Brightness of this page, left edge', orientation: 'vertical' },
  { slider: 'keyLight', side: 'up', label: 'Keyboard light, top edge', orientation: 'horizontal' },
];

const MUSIC_BUTTONS: { step: number; icon: IconName; label: string }[] = [
  { step: -1, icon: 'previous', label: 'Previous track' },
  { step: 0, icon: 'play', label: 'Play or pause' },
  { step: 1, icon: 'next', label: 'Next track' },
];

/** The buttons below the trackpad. `mark` shows the place on a small trackpad. */
const FEATURES: { feature: Feature; name: string; place: string; mark: string }[] = [
  { feature: 'volume', name: 'Volume', place: 'right edge', mark: 'M29 6.5v11' },
  { feature: 'brightness', name: 'Brightness', place: 'left edge', mark: 'M5 6.5v11' },
  { feature: 'keyLight', name: 'Keyboard light', place: 'top edge', mark: 'M8 5h18' },
  { feature: 'music', name: 'Music', place: 'bottom edge', mark: 'M8 19h18' },
  { feature: 'mute', name: 'Mute', place: 'tap a corner twice', mark: 'M28.5 5.5h.01' },
];

type Props = { trackpad: Trackpad };

/** The start of the page, with a trackpad that works. The children are the words beside it. */
export function Hero({ children }: { children: ReactNode }) {
  const [trackpad] = useState(() => new Trackpad());
  const hero = useRef<HTMLElement>(null);
  const sound = useRef<HTMLCanvasElement>(null);
  const words = useRef<HTMLDivElement>(null);
  const stage = useRef<HTMLDivElement>(null);
  const lightKeys = useRef<HTMLImageElement>(null);
  const pad = useRef<HTMLDivElement>(null);
  const sliders = useRef<HTMLCanvasElement>(null);
  const edges = useRef<HTMLDivElement>(null);
  const dim = useRef<HTMLDivElement>(null);
  const active = useStore(trackpad.store, state => state.active);
  const announcement = useStore(trackpad.store, state => state.announcement);

  useEffect(() => trackpad.mount({
    hero: hero.current!,
    sound: sound.current!,
    words: words.current!,
    stage: stage.current!,
    lightKeys: lightKeys.current!,
    pad: pad.current!,
    sliders: sliders.current!,
    edges: edges.current!,
    dim: dim.current!,
  }), [trackpad]);

  return (
    <section className="hero" ref={hero}>
      <canvas className="wave" ref={sound} aria-hidden="true" />
      <div className="wrap hero-grid">
        <div className="words" ref={words}>{children}</div>

        <div className="stage" ref={stage}>
          <div className={active === 'keyLight' ? 'keys on' : 'keys'} aria-hidden="true">
            <Image src={keysOff} alt="" loading="eager" />
            <Image src={keysOn} alt="" loading="eager" ref={lightKeys} />
          </div>
          <div className="pad" ref={pad} role="group" aria-label="A trackpad to try">
            <canvas ref={sliders} aria-hidden="true" />
            <Value trackpad={trackpad} />
            {EDGES.map(edge => <Edge key={edge.slider} trackpad={trackpad} {...edge} />)}
            <MusicEdge trackpad={trackpad} />
            <MuteCorner trackpad={trackpad} />
          </div>
          <NowPlaying trackpad={trackpad} />
          <p className="hidden" role="status">{announcement}</p>
        </div>

        <div className="edges" ref={edges} role="group" aria-label="Show what each edge does">
          {FEATURES.map(({ feature, name, place, mark }) => (
            <button
              key={feature}
              type="button"
              className={active === feature ? 'on' : undefined}
              onClick={() => trackpad.playDemo(feature)}
            >
              <svg viewBox="0 0 34 24" aria-hidden="true">
                <rect x="1" y="1" width="32" height="22" rx="4.5" />
                <path d={mark} />
              </svg>
              <span><b>{name}</b> {place}</span>
            </button>
          ))}
        </div>
      </div>
      {/* Not in the stage: a container would hold this in place instead of the window. */}
      <div className="dim" ref={dim} aria-hidden="true" />
    </section>
  );
}

function Value({ trackpad }: Props) {
  const { value, icon, label } = useStore(trackpad.store, state => state.message);
  return (
    <div className="value" aria-hidden="true">
      <b>{icon ? <Icon name={icon} /> : value}</b>
      <span>{label}</span>
    </div>
  );
}

function Edge({ trackpad, slider, side, label, orientation }: Props & (typeof EDGES)[number]) {
  const percent = useStore(trackpad.store, state => state.levels[slider]);
  return (
    <div
      className={`zone ${side}`}
      role="slider"
      tabIndex={0}
      aria-label={label}
      aria-orientation={orientation}
      aria-valuemin={0}
      aria-valuemax={100}
      aria-valuenow={percent}
      aria-valuetext={`${percent}%`}
      onPointerDown={event => trackpad.grab(slider, event)}
      onPointerMove={event => trackpad.drag(slider, event)}
      onPointerUp={event => trackpad.release(slider, event)}
      onPointerCancel={event => trackpad.release(slider, event)}
      onKeyDown={event => trackpad.pressKey(slider, event)}
    />
  );
}

function MusicEdge({ trackpad }: Props) {
  const pressed = useStore(trackpad.store, state => state.pressed);
  return (
    <div className="zone down" onPointerDown={event => trackpad.startSwipe(event)}>
      {MUSIC_BUTTONS.map(({ step, icon, label }) => (
        <button
          key={step}
          type="button"
          className={pressed === step ? 'hit' : undefined}
          aria-label={label}
          onClick={() => trackpad.tapSong(step)}
        >
          <Icon name={icon} />
        </button>
      ))}
    </div>
  );
}

function MuteCorner({ trackpad }: Props) {
  const isMuted = useStore(trackpad.store, state => state.isMuted);
  return (
    <button
      type="button"
      className="corner"
      aria-label="Mute, top right corner"
      aria-pressed={isMuted}
      onClick={event => trackpad.tapCorner(event.detail === 0)}
    >
      <Icon name="mute" />
    </button>
  );
}

function NowPlaying({ trackpad }: Props) {
  const isShown = useStore(trackpad.store, state => state.active === 'music');
  const song = useStore(trackpad.store, state => state.song);
  const isPlaying = useStore(trackpad.store, state => state.isPlaying);
  const { title, artist, progress } = SONGS[song];
  return (
    <div className={isShown ? 'song on' : 'song'} aria-hidden="true">
      <span className="cover">
        {COVERS.map((cover, i) => (
          <Image key={cover.src} src={cover} alt="" loading="eager" className={i === song ? 'on' : undefined} />
        ))}
      </span>
      <span className="about">
        <b>{title}</b>
        <span>{isPlaying ? artist : 'Paused'}</span>
        <span className="track"><u style={{ transform: `scaleX(${progress})` }} /></span>
      </span>
    </div>
  );
}
