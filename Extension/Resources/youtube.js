// Lets GlassEdge do two things in YouTube that macOS has no command for, or that YouTube ignores: move through
// ads, and change the speed. Both arrive as the media controls' "go to this position". This runs as part of
// the page, which owns those controls.
(() => {
  if (!('mediaSession' in navigator)) return;

  const session = navigator.mediaSession;
  const setActionHandler = MediaSession.prototype.setActionHandler;

  let video;
  let adSpeed = 1;
  let lastSpeedChange = -Infinity;
  let lastMoveInAd = -Infinity;

  const isAd = video => !!video.closest('.html5-video-player.ad-showing');

  // MARK: Position

  function seek(details, seekInVideo) {
    const speed = speedSignal(details.seekTime);
    if (speed) return toggleSpeed(speed);

    const now = performance.now();
    const ad = document.querySelector('.html5-video-player.ad-showing video');
    if (ad) {
      lastMoveInAd = now;
      // There is no duration yet while the next ad loads.
      ad.currentTime = Math.min(details.seekTime, ad.duration || 0);
    } else if (now - lastMoveInAd < 1000) {
      // The ad ended under the finger. The rest of that slide isn't meant for the video after it.
      lastMoveInAd = now;
    } else {
      seekInVideo(details);
    }
  }

  MediaSession.prototype.setActionHandler = function (action, handler) {
    const own = action === 'seekto' && handler ? details => seek(details, handler) : handler;
    return setActionHandler.call(this, action, own);
  };

  // MARK: Speed

  // GlassEdge puts the speed in the fraction of the second: 0.00837 is 8×. See SpeedSignal in EdgeKit.
  function speedSignal(seconds) {
    const speed = (seconds % 1) * 1000 - 0.37;
    const whole = Math.round(speed);
    return whole > 1 && whole <= 16 && Math.abs(speed - whole) < 0.005 ? whole : undefined;
  }

  function toggleSpeed(speed) {
    // Two copies of GlassEdge would switch it on and off again.
    if (!video || performance.now() - lastSpeedChange < 600) return;
    lastSpeedChange = performance.now();
    setSpeed(video.playbackRate === speed ? 1 : speed);
    adSpeed = isAd(video) ? video.playbackRate : 1;
  }

  function setSpeed(speed) {
    video.playbackRate = speed;
    reportSpeed();
  }

  // Safari only tells macOS about a new speed much later.
  function reportSpeed() {
    if (!Number.isFinite(video.duration)) return;
    session.setPositionState({
      duration: video.duration,
      playbackRate: video.playbackRate,
      position: Math.min(video.currentTime, video.duration),
    });
  }

  // Every ad and video starts at normal speed again. The ads after a faster one stay fast, the video doesn't.
  document.addEventListener('playing', ({ target }) => {
    if (target.closest('#inline-preview-player')) return;
    video = target;
    if (adSpeed === 1) return;
    if (!isAd(video)) {
      adSpeed = 1;
      reportSpeed();
    } else if (video.playbackRate !== adSpeed) {
      setSpeed(adSpeed);
    }
  }, true);
})();
