"""The sound of the flat film: one real song, and quiet recorded sounds on top of it.

    python3 sound.py <folder>     writes sound.wav (needs numpy). render.sh says how it becomes sound.m4a.

The film is cut to the song, so every time here is a bar and a sixteenth, as in film.js.
The recordings are in ../sfx/, see CREDIT.txt there.
"""
import subprocess
import sys
import wave
from pathlib import Path
import numpy as np

R, LENGTH, BAR = 48000, 60, 240 / 130
SIX = BAR / 16
N = R * LENGTH
SFX = Path(__file__).parent.parent / 'sfx'
rng = np.random.default_rng(5)
dry, wet, kept = np.zeros((N + R * 6, 2)), np.zeros((N + R * 6, 2)), {}


def on(bar, six=0.):
    return (bar + six / 16) * BAR


def stabs(bar):
    return [on(bar, s) for s in (0, 3, 6, 10)]


def read(name):
    if name not in kept:
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', SFX / f'{name}.mp3', '-ac', '2', '-ar', str(R), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
        kept[name] = np.frombuffer(raw, '<f4').reshape(-1, 2).astype(float)
    return kept[name]


# ---- the song ----
# The film, in bars, and where the song is then: the build-up, the drop, the breath before the
# second drop, and at the end the one long boom with bells.
PARTS = [(0, 22, 6), (22, 30, 44), (30, 32.6, 32)]
# The song stops when the film stops it: the tap that pauses it, and the corner that mutes the Mac.
SILENT = [(on(8, 3), on(8, 6)), (on(11, 9.5), on(12, 0))]


def song():
    whole, out = read('m371'), np.zeros((N + R, 2))
    lap = int(.006 * R)
    for a, b, at in PARTS:
        # Each piece begins a moment before its first beat, so the beat itself is never cut.
        i, n, j = round(a * BAR * R) - lap, round((b - a) * BAR * R) + lap, round(at * BAR * R) - lap
        x = whole[j:j + n + lap].copy()
        x[:lap] *= np.linspace(0, 1, lap)[:, None]
        x[-lap:] *= np.linspace(1, 0, lap)[:, None]
        if i < 0:
            x, i = x[-i:], 0
        x = x[:len(out) - i]
        out[i:i + len(x)] += x
    t = np.arange(len(out)) / R
    gain = np.ones(len(out))
    for a, b in SILENT:
        gain *= 1 - np.clip((t - a) / .012, 0, 1) * np.clip((b - .002 - t) / .004, 0, 1)
    gain *= np.clip((LENGTH - .15 - t) / 2.4, 0, 1) ** 1.6
    return out * gain[:, None]


# ---- the sounds ----
def band(x, low=None, high=None, soft=.6):
    f = np.fft.rfftfreq(len(x), 1 / R) + 1e-9
    g = np.ones_like(f)
    if low:
        g /= 1 + (low / f) ** (2 / soft)
    if high:
        g /= 1 + (f / high) ** (2 / soft)
    return np.fft.irfft(np.fft.rfft(x, axis=0) * g[:, None], len(x), axis=0)


def loud(x, step=480):
    return np.sqrt((x[:len(x) // step * step].reshape(-1, step, x.shape[1]) ** 2).mean((1, 2)))


def clip(name, a=0., b=None, pitch=1., low=None, high=None, back=False, into=.002, out=.03):
    """A piece of a recording, as loud as every other piece."""
    x = read(name)[int(a * R):int(b * R) if b else None]
    if back:
        x = x[::-1]
    if pitch != 1:
        at = np.arange(0, len(x) - 1, pitch)
        x = np.stack([np.interp(at, np.arange(len(x)), x[:, s]) for s in (0, 1)], 1)
    x = np.concatenate([x, np.zeros((480, 2))])
    if low or high:
        x = band(x, low, high)
    n, m = int(into * R), int(out * R)
    x[:n] *= np.linspace(0, 1, n)[:, None]
    x[-m:] *= np.linspace(1, 0, m)[:, None]
    return x / loud(x).max()


def put(at, x, db, pan=0., air=.2):
    i, x = int(at * R), x * 10 ** (db / 20)
    if i < 0:
        x, i = x[-i:], 0
    x = x[:len(dry) - i] * np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * 1.414
    dry[i:i + len(x)] += x
    wet[i:i + len(x)] += x * air


def hit(at, name, db, pan=0., air=.2, **how):
    """The loudest moment of the sound is at that time."""
    x = clip(name, **how)
    put(at - (loud(x).argmax() * 480) / R, x, db, pan, air)


def ease(x):
    x = np.clip(x, 0, 1)
    return x ** 3 * (x * (6 * x - 15) + 10)


WAY = np.linspace(0, 1, 4000)


def when(a, b, part):
    """The time at which something that moves from a to b has done this part of its way."""
    return a + (b - a) * np.interp(part, ease(WAY), WAY)


def tap(at, db=-17, pan=0.):
    hit(at, '1120', db, pan, .12, pitch=rng.uniform(.82, .9), high=3200)


def twice(at, db=-17, pan=0.):
    tap(at - .1, db - 2, pan)
    tap(at, db, pan)


def air(at, name='2605', db=-20, pan=0., high=5200, **how):
    hit(at, name, db, pan, .3, high=high, **how)


# 0 to 2: the words, the trackpad, and one long breath while its four edges open together
for k, at in enumerate((on(0, 6), on(1, 0))):
    air(at, '1464', -24, (-.4, .4)[k], pitch=(1, 1.1)[k])
air(on(1, 7.5), '163', -25, 0, 2600, a=1.1, b=3., into=.3, out=.5)
air(on(2, 0) - .03, '1468', -19)
hit(on(2, 0) + .02, '788', -15, 0, .2, high=420)
# 3 to 8: new places
air(on(3, 0), '2627', -24, .4)
air(on(4, 0), '1461', -21, -.4)
hit(on(5, 1), '2586', -25, -.3, .4, high=5000)
air(on(6, 0), '2607', -21, -.3, pitch=.8)
for k in range(15):
    hit(when(on(6, 2), on(7, 0), (k + .5) / 15), '2541', -25, -.7 + 1.4 * k / 14, .15, pitch=rng.uniform(.95, 1.12))
air(on(7, 14), '1468', -22, 0)
# 8 to 10: the song itself is paused and goes on
tap(on(8, 3), -14)
tap(on(8, 6), -15)
hit(on(8, 11.5), '1091', -25, 0, .2, high=4500, a=0, b=1.1)
for at in (on(9, 0), on(9, 6), on(9, 10)):
    tap(at, -17, .5)
    hit(at + .07, '1530', -23, 0, .2, pitch=rng.uniform(1.1, 1.25))
air(on(10, 0), '2605', -21, .4)
# 10 to 13: corners
for k, at in enumerate(stabs(10)):
    twice(at, -16, (-.6, .6, .6, -.6)[k])
twice(on(11, 1.5), -17, -.6)
air(on(11, 2), '2607', -20, 0)
twice(on(11, 9.5), -15, .6)
twice(on(12, 1.5) - .02, -20, -.6)
hit(on(12, 1.5) + .02, '1433', -9, 0, .25)
twice(on(12, 9.5) - .02, -20, .6)
hit(on(12, 9.5) + .03, '2849', -9, 0, .3)
# 13 to 17: windows
air(on(13, 0), '1461', -22, .3)
for k, at in enumerate((on(13, 3), on(13, 11), on(14, 3), on(14, 11))):
    side = (-.5, .5, .5, .5)[k]
    air(at, ('2605', '1464', '2607', '2605')[k], -20, side, pitch=(1, 1.05, 1.1, .95)[k])
    hit(at + .16, '2582', -21, side, .2, high=3500)
for a, b in ((on(15, 1), on(15, 5)), (on(15, 7), on(15, 12))):
    hit((a + b) / 2, '1908', -25, 0, .2, high=2600, a=.1, b=.1 + (b - a) * 1.5)
air(on(16, 0), '2627', -22, -.3)
for k, at in enumerate(stabs(16)[:3]):
    hit(at, '2542', -10, (-.3, .1, .4)[k], .2, pitch=(1, 1.06, .95)[k])
# 17 to 22: the Dock, a second monitor, haptics
air(on(17, 0), '1468', -22, .3)
air(on(17, 6), '2605', -19, 0)
air(on(18, 3), '1461', -20, -.3, pitch=1.1)
air(on(18, 10), '2607', -20, 0, back=True)
air(on(19, 0), '1464', -21, .3, pitch=.85)
for k, at in enumerate((on(19, 6), on(19, 10), on(20, 0), on(20, 3))):
    hit(at, '2568', -20, .4, .3, pitch=.95 + .1 * k)
air(on(20, 8), '2607', -22, -.4)
for k in range(38):
    hit(when(on(20, 9), on(21, 13), (k + .5) / 38), '1125', -17, -.7 + 1.4 * k / 37, .1, pitch=rng.uniform(.97, 1.05) * (1 + .1 * k / 37))
# 22 to 26: the panel
hit(on(22, 8), '1113', -13, .2, .2)
hit(on(22, 8) + .1, '2605', -24, .2, .3, high=2600)
hit(on(24, 0), '1113', -14, .3, .2)
hit(on(24, 10), '1113', -14, .2, .2)
hit(on(24, 10) + .1, '1530', -23, .2, .2)
# 26 to 28 and three quarters: every action has its own sound
for k, (name, db, how) in enumerate([
        ('2585', -15, {}), ('3096', -16, {}), ('1120', -14, dict(pitch=.85)), ('1464', -18, {}), ('2605', -18, {}), ('1530', -18, {}),
        ('2607', -18, {}), ('2354', -18, {}), ('1433', -13, {}), ('2849', -13, {}), ('1461', -18, dict(pitch=.75))]):
    hit(on(26, 4 * k) + .02, name, db, (-.25, .25)[k % 2], .25, **how)
# to the end: one light runs around the edge, and the trackpad turns into the logo
go, stop = on(28, 13), on(29, 9.5)
x = clip('163', a=1.1, b=1.1 + stop - go + .5, high=3000, into=.3, out=.5)
way = ease((np.arange(len(x)) / R) / (stop - go))
# It is where the light is (right, below, left, above, right), and as loud as the light is fast.
side = np.interp(way, [0, .1, .19, .5, .69, 1], [.6, .6, .6, -.6, -.6, .6])
speed = np.interp(np.arange(len(x)) / R, [0, (stop - go) * .5, stop - go + .25, 9], [.25, 1, .12, 0])[:, None]
put(go, x * speed * np.stack([np.cos((side + 1) * np.pi / 4), np.sin((side + 1) * np.pi / 4)], 1) * 1.414, -20, 0, .3)
air((on(29, 8.5) + on(30, 0)) / 2, '1468', -19, 0)
hit(on(30, 0) + .02, '788', -13, 0, .3, high=500)
hit(on(30, 1), '870', -26, 0, .5)

# A small room, so that the sounds stand in the same place as the song.
n = int(.7 * R)
room = rng.standard_normal((n, 2)) * np.exp(-np.arange(n) / R / .13)[:, None]
room[:int(.004 * R)] = 0
room = band(room, 250, 5200)
room /= np.sqrt((room ** 2).sum(0))
size = 1 << int(np.ceil(np.log2(len(wet) + n)))
back = np.fft.irfft(np.fft.rfft(wet, size, axis=0) * np.fft.rfft(room, size, axis=0), size, axis=0)[:N]
effects = dry[:N] + back
music = song()[:N]
# The song makes a little room for every sound, for as long as the sound lasts.
level = loud(effects)
level = np.max([np.concatenate([np.zeros(k), level])[:len(level)] * .8 ** k for k in range(12)], axis=0)
duck = 1 - .28 * np.clip(level / .16, 0, 1)
duck = np.interp(np.arange(N), np.arange(len(duck)) * 480 + 240, np.convolve(np.pad(duck, 2, mode='edge'), np.ones(5) / 5, 'valid'))
mix = music * duck[:, None] * .8 + effects
out = Path(sys.argv[1])
if len(sys.argv) > 2:
    np.save(out / 'effects.npy', effects.astype('f4')); np.save(out / 'music.npy', music.astype('f4'))
with wave.open(str(out / 'sound.wav'), 'wb') as f:
    f.setnchannels(2), f.setsampwidth(3), f.setframerate(R)
    v = (np.clip(mix * .7, -1, 1) * 8388607).astype('<i4')
    f.writeframes(v.reshape(-1, 1).view('u1').reshape(-1, 4)[:, :3].tobytes())
print('sound.wav: loudest', round(float(np.abs(mix * .7).max()), 2))
