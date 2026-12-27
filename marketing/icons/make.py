"""Draws every icon option as an Icon Composer file and renders it with Apple's ictool, so the glass is real.
Usage: python3 make.py <folder for the pictures> [pixels]"""
import json, math, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
XCODE = subprocess.run(['xcode-select', '-p'], capture_output=True, text=True).stdout.strip()
TOOL = XCODE + '/../Applications/Icon Composer.app/Contents/Executables/ictool'

# Apple's continuous corner (G2), as SwiftUI's RoundedRectangle(style: .continuous) draws it for a radius of 1:
# how far each point is from the corner, along the way in and along the way out.
BEND = [(1.528665, 0), (1.08849, 0), (.868407, 0), (.631494, .074911), (.372824, .16906), (.16906, .372824),
        (.074911, .631494), (0, .868407), (0, 1.08849), (0, 1.528665)]
STEP = {'R': (1, 0), 'L': (-1, 0), 'U': (0, -1), 'D': (0, 1)}

def bend(x, y, r, way):
    """A line to the corner at x, y and around it. way is the direction in and out, for example 'RD'."""
    (ix, iy), (ox, oy) = STEP[way[0]], STEP[way[1]]
    at = [f'{x - ix * a * r + ox * b * r:.3f} {y - iy * a * r + oy * b * r:.3f}' for a, b in BEND]
    return f'L{at[0]}C{" ".join(at[1:4])}C{" ".join(at[4:7])}C{" ".join(at[7:])}'

def box(x, y, w, h, r):
    d = bend(x + w, y, r, 'RD') + bend(x + w, y + h, r, 'DL') + bend(x, y + h, r, 'LU') + bend(x, y, r, 'UR')
    return 'M' + d[1:] + 'Z'

def follow(x, y, r, inset=0, back=False, ease=15, parts=16):
    """Around the top right corner at x, y like bend, but every inset runs exactly parallel to the others.
    The turn tightens over the first `ease` degrees to the radius r, and loosens over the last ones. back draws it from the right side to the top."""
    a = math.radians(ease); ramp = 2 * a * r; hold = (math.pi / 2 - 2 * a) * r; length = 2 * ramp + hold; n = parts * 250
    def heading(s):
        if s < ramp: return s * s / (2 * ramp * r)
        return a + (s - ramp) / r if s < ramp + hold else math.pi / 2 - (length - s) ** 2 / (2 * ramp * r)
    line, u, v = [(0, 0, 0)], 0, 0
    for i in range(n):
        h = heading((i + .5) * length / n); u += math.cos(h) * length / n; v += math.sin(h) * length / n
        line.append((u, v, heading((i + 1) * length / n)))
    at = [(x - u + px - math.sin(h) * inset, y + py + math.cos(h) * inset, h) for px, py, h in line[::n // parts]]
    if back: at.reverse()
    d = f'L{at[0][0]:.3f} {at[0][1]:.3f}'
    for (ax, ay, ah), (bx, by, bh) in zip(at, at[1:]):
        k = math.hypot(bx - ax, by - ay) / (3 * math.cos((bh - ah) / 4) ** 2) * (-1 if back else 1)
        d += f'C{ax + math.cos(ah) * k:.3f} {ay + math.sin(ah) * k:.3f} {bx - math.cos(bh) * k:.3f} {by - math.sin(bh) * k:.3f} {bx:.3f} {by:.3f}'
    return d

def path(d): return f'<path d="{d}" {{f}}/>'

# Each layer: its shape, how see-through it is, and whether it is glass. The first one lies on top.
ICONS = {
    'pane': [('<rect x="530" y="340" width="220" height="520" rx="110" {f}/>', 1, 0),
             (path('M-80 200' + bend(640, 200, 190, 'RD') + 'V1104H-80Z'), .45, 1)],
    'frame': [('<rect x="736" y="306" width="150" height="412" rx="75" {f}/>', 1, 0),
              ('<g {f}><rect x="138" y="306" width="150" height="412" rx="75"/><rect x="306" y="138" width="412" height="150" rx="75"/><rect x="306" y="736" width="412" height="150" rx="75"/></g>', .5, 1)],
    # The band is 104 wide and the pane keeps 72 from it, around the corner too.
    'corner': [(path('M286 186' + follow(838, 186, 270) + 'V738A52 52 0 0 1 734 738' + follow(838, 186, 270, 104, back=True) + 'H286A52 52 0 0 1 286 186Z'), 1, 0),
               (path('M-80 362' + follow(838, 186, 270, 176) + 'V1104H-80Z'), .45, 1)],
    'panes': [(path(box(-120, 376, 768, 768, 176)), .62, 1),
              (path(box(376, -120, 768, 768, 176)), .9, 1)],
    'ripple': [('<circle cx="800" cy="224" r="150" {f}/>', 1, 0),
               ('<circle cx="800" cy="224" r="372" {f}/>', .5, 1),
               ('<circle cx="800" cy="224" r="610" {f}/>', .3, 1)],
    'g': [('<rect x="520" y="462" width="306" height="140" rx="70" {f}/>', 1, 0),
          (path('M610 198C708 198 790 262 817 352A70 70 0 0 1 683 393C672 359 648 338 610 338' + bend(338, 338, 60, 'LD') + bend(338, 686, 60, 'DR')
              + bend(686, 686, 60, 'RU') + 'V532A70 70 0 0 1 826 532' + bend(826, 826, 192, 'DL') + bend(198, 826, 192, 'LU') + bend(198, 198, 192, 'UR') + 'Z'), .55, 1)],
}
COLORS = {  # top and bottom of the background, and what the shapes are filled with
    'teal': ('#28C7AA', '#075568', '#fff'), 'blue': ('#4DB1FF', '#0A47C4', '#fff'),
    'graphite': ('#5B636B', '#16181B', '#fff'), 'silver': ('#FFFFFF', '#D9E0E2', '#0B7A83'),
}
DARK = {'teal': '#3FD9BE', 'blue': '#5CB4FF', 'graphite': '#E9EEF0', 'silver': '#4CC3BE'}
LOOKS = {'default': 'Default', 'dark': 'Dark', 'clear': 'ClearLight'}

def rgb(h): return 'srgb:' + ','.join(f'{int(h[i:i+2], 16) / 255:.5f}' for i in (1, 3, 5)) + ',1.00000'

def build(icon, color):
    top, bottom, ink = COLORS[color]
    path = f'{HERE}/{icon}-{color}.icon'; os.makedirs(path + '/Assets', exist_ok=True); groups = []
    for n, (shape, opacity, glass) in enumerate(ICONS[icon]):
        svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">' + shape.replace('{f}', f'fill="{ink}"') + '</svg>'
        open(f'{path}/Assets/layer{n}.svg', 'w').write(svg)
        layer = {'image-name': f'layer{n}.svg', 'name': f'layer{n}', 'opacity': opacity}
        if (icon, color) != ('pane', 'teal'):  # the app's first icon
            layer['fill-specializations'] = [{'appearance': 'dark', 'value': {'solid': rgb(DARK[color])}}, {'appearance': 'tinted', 'value': {'solid': rgb('#FFFFFF')}}]
        groups.append({'layers': [layer],
                       'shadow': {'kind': 'neutral', 'opacity': .35}, 'translucency': {'enabled': bool(glass), 'value': .5}})
    json.dump({'fill': {'linear-gradient': [rgb(top), rgb(bottom)]}, 'groups': groups, 'supported-platforms': {'squares': ['macOS']}}, open(path + '/icon.json', 'w'), indent=2)
    return path

def render(job):
    icon, color, look = job
    p = subprocess.run([TOOL, f'{HERE}/{icon}-{color}.icon', '--export-image', '--output-file', f'{OUT}/{icon}-{color}-{look}.png', '--platform', 'macOS',
                        '--rendition', LOOKS[look], '--width', SIZE, '--height', SIZE, '--scale', '1'], capture_output=True, text=True, timeout=60)
    return None if p.returncode == 0 else (job, (p.stdout + p.stderr)[:300])

if __name__ == '__main__':
    OUT, SIZE = os.path.abspath(sys.argv[1]), sys.argv[2] if len(sys.argv) > 2 else '512'
    os.makedirs(OUT, exist_ok=True)
    for i in ICONS:
        for c in COLORS: build(i, c)
    print([e for e in ThreadPoolExecutor(4).map(render, [(i, c, l) for i in ICONS for c in COLORS for l in LOOKS]) if e])
