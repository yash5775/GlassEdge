"""Draws every icon option as an Icon Composer file and renders it with Apple's ictool, so the glass is real.
Usage: python3 make.py <folder for the pictures> [pixels]"""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))
XCODE = subprocess.run(['xcode-select', '-p'], capture_output=True, text=True).stdout.strip()
TOOL = XCODE + '/../Applications/Icon Composer.app/Contents/Executables/ictool'

# Each layer: its shape, how see-through it is, and whether it is glass. The first one lies on top.
ICONS = {
    'pane': [('<rect x="530" y="340" width="220" height="520" rx="110" {f}/>', 1, 0),
             ('<path d="M-80 200H450A190 190 0 0 1 640 390V1104H-80Z" {f}/>', .45, 1)],
    'frame': [('<rect x="736" y="306" width="150" height="412" rx="75" {f}/>', 1, 0),
              ('<g {f}><rect x="138" y="306" width="150" height="412" rx="75"/><rect x="306" y="138" width="412" height="150" rx="75"/><rect x="306" y="736" width="412" height="150" rx="75"/></g>', .5, 1)],
    'corner': [('<path d="M300 186H640A198 198 0 0 1 838 384V724A66 66 0 0 1 706 724V384A66 66 0 0 0 640 318H300A66 66 0 0 1 300 186Z" {f}/>', 1, 0),
               ('<path d="M-80 390H494A140 140 0 0 1 634 530V1104H-80Z" {f}/>', .45, 1)],
    'panes': [('<rect x="-120" y="376" width="768" height="768" rx="176" {f}/>', .62, 1),
              ('<rect x="376" y="-120" width="768" height="768" rx="176" {f}/>', .9, 1)],
    'ripple': [('<circle cx="800" cy="224" r="150" {f}/>', 1, 0),
               ('<circle cx="800" cy="224" r="372" {f}/>', .5, 1),
               ('<circle cx="800" cy="224" r="610" {f}/>', .3, 1)],
    'g': [('<rect x="520" y="462" width="306" height="140" rx="70" {f}/>', 1, 0),
          ('<path d="M414 198H610C708 198 790 262 817 352A70 70 0 0 1 683 393C672 359 648 338 610 338H414A76 76 0 0 0 338 414V610A76 76 0 0 0 414 686H610A76 76 0 0 0 686 610V532A70 70 0 0 1 826 532V610A216 216 0 0 1 610 826H414A216 216 0 0 1 198 610V414A216 216 0 0 1 414 198Z" {f}/>', .55, 1)],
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
        if (icon, color) != ('pane', 'teal'):  # that one is the icon the app has now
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
