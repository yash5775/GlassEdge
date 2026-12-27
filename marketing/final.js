// The final pictures 3, 4 and 9 of the Tilted set in light: the MacBook and the Dock with real icons.
// strip.html loads this file and uses it for ?s=tilt&v=light&shot=3, 4 or 9. The helpers (say, tile, part, ...) are there.
// photos/final/scene-*.webp are the finished scenes without words and cards, dock-*.webp are the icons on the Dock.

const FINAL = (() => {
  const LEFT = { 3: 2880, 4: 4320, 9: 11520 }; // left side of each picture in the strip
  const scene = n => {
    document.head.insertAdjacentHTML('beforeend', '<style>.tile{box-shadow:none}.panel{box-shadow:inset 0 0 0 1px var(--rim)}</style>');
    R.setProperty('--bg', '#ebeae6'); R.setProperty('--glass', 'rgba(248,249,250,1)');
    return `<img class="a" src="photos/final/scene-${n}.webp" style="left:${LEFT[n]}px;top:0;width:1440px;height:900px">`;
  };
  const YELLOW = ['#f3c65b', '#2c2108', 'k'], BLUE = ['#0a7aff', '#fff', 'w'];

  // x, y and size as measured on the 1280 x 800 scene. The files have clear space around the icon.
  const icon = (n, x, y, size) => {
    const k = 1.125, z = size * 512 / 444;
    return `<img class="a" src="photos/final/dock-${n}.webp" style="left:${LEFT[9] + (x - 34 * z / 512) * k}px;top:${(y - 38 * z / 512) * k}px;width:${z * k}px">`;
  };
  const calendar = `<div class="a sq" style="--r:16px;left:${LEFT[9] + 1022}px;top:747.7px;width:71.2px;height:70.8px;background:linear-gradient(#232323,#0c0c0c);font-family:Int;text-align:center">`
    + '<div class="a" style="left:0;right:0;top:7.4px;font-size:15.6px;line-height:16px;font-weight:600;color:#ff3b3f">Sun</div>'
    + '<div class="a" style="left:0;right:0;top:20.2px;font-size:44.5px;font-weight:400;line-height:48px;letter-spacing:-1.5px;color:#f7f7f7">27</div></div>';
  const appWindow = ([dx, dy, turn, photo, shadow]) =>
    `<div class="a" style="left:${LEFT[9] + 576 + dx * .915 - 150}px;top:${436 + dy * .915 - 100}px;width:300px;height:200px;transform:rotate(${turn}deg) scale(.915)">`
    + `<div class="a sq" style="--r:14px;inset:0;overflow:hidden;${shadow}"><img src="photos/${photo}.jpg" style="width:100%;height:100%;object-fit:cover">`
    + `<div class="a" style="inset:0 0 auto 0;height:44px;background:linear-gradient(rgba(0,0,0,.4),transparent)"></div>${lights(.85)}</div></div>`;

  return {
    3: () => scene(3)
      + `<div class="a" style="left:${2880 + 1131.2 - 40.25}px;top:${463.2 - 224.5}px;transform-origin:40.25px 224.5px;transform:rotate(7deg)">${lines(200, 449, 40.5, 20, { k: 'l', lv: .72, only: 1 })}</div>`
      + tile(2880, 250, 210, 7, 'sun.max.fill', 'Left edge', YELLOW)
      + say(['*Brightness*', 'on the left'], 2964, 610, 124),
    4: () => scene(4)
      + say(['Keyboard', 'light up *top*'], 5676, 632, 112, { right: 1 })
      + part('key', 4994, 174, 592, MAP)
      + tile(5760, 440, 200, -6, 'light.max', 'Top edge', BLUE),
    9: () => scene(9)
      + '<div class="a" style="left:11520px;top:200px;width:190px;height:700px;background:linear-gradient(90deg,#ebeae6 145px,#ebeae600)"></div>'
      + pair(11000, 640, 1250, 660, -6)
      + [[-250, 40, -7, 'shoal/lencois', ''], [250, 40, 7, 'farland/iceland', ''],
         [0, 0, 0, 'shoal/hero-tall', 'box-shadow:0 20px 44px rgba(10,20,24,.12)']].map(appWindow).join('')
      + icon('finder', 241.19, 658.75, 72.75) + icon('launchpad', 320.19, 649.88, 82.31) + icon('safari', 408.12, 634, 98.75)
      + icon('mail', 512.12, 651.25, 80.75) + icon('notes', 598.94, 659.19, 72.12) + icon('music', 677.25, 661.81, 69.69)
      + icon('siri', 753.12, 661.75, 69.81) + icon('settings', 829.12, 661.75, 69.81) + calendar
      + cursor(11520 + 523.5, 770.5, 30)
      + swipe(11520 + 1242, 534, 290, 7, 1).replace(/,0 50px 90px rgba\([^)]*\),0 12px 26px rgba\([^)]*\)/, '')
      + say(['Swipe apps', 'in the *Dock*'], 12876, 60, 116, { right: 1 }),
  };
})();
