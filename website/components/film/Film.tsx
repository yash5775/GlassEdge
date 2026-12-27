'use client';

import { useEffect, useRef, useState } from 'react';
import { flushSync } from 'react-dom';
import cover from '@/assets/film-cover.webp';

const FILM = '/film.mp4';

/**
 * The film behind a cover with a title and one button. The controls of the video come when it plays, and the cover
 * comes back at the end. Without JavaScript there are only the controls.
 */
export function Film() {
  const [state, setState] = useState<'plain' | 'cover' | 'playing'>('plain');
  const video = useRef<HTMLVideoElement>(null);
  useEffect(() => setState('cover'), []);

  const play = () => {
    // The video can only get the focus once it has its controls.
    flushSync(() => setState('playing'));
    video.current?.play().catch(() => {});
    video.current?.focus({ preventScroll: true });
  };

  const showCover = () => {
    if (document.fullscreenElement) document.exitFullscreen();
    video.current?.load();
    setState('cover');
  };

  return (
    <section className="film wrap" id="film" aria-labelledby="film-title">
      <div className={state === 'playing' ? 'screen on' : 'screen'}>
        <video
          ref={video}
          controls={state !== 'cover'}
          preload="none"
          playsInline
          poster={cover.src}
          width={1600}
          height={900}
          aria-label="The GlassEdge film, one minute. It has music and words on the screen, but no voice."
          onEnded={showCover}
        >
          <source src={FILM} type="video/mp4" />
          <a href={FILM}>Download the film</a>
        </video>
        <h2 id="film-title">The <i><span>f</span>ilm</i></h2>
        <button
          type="button"
          className="play"
          aria-label="Play the film, one minute"
          hidden={state === 'plain'}
          onClick={play}
        >
          <span className="pill">
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <path d="M7 4.6v14.8c0 .9 1 1.5 1.8 1l11.6-7.4c.7-.5.7-1.5 0-2L8.8 3.6C8 3.1 7 3.7 7 4.6Z" />
            </svg>
            Play<span className="time">1:00</span>
          </span>
        </button>
      </div>
    </section>
  );
}
