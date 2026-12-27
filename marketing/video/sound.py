"""Puts the film's sounds in their places. Everything is a recording: the sea, a crowd, a cat,
and three songs that play only while the film shows someone who listens to music.

    python3 sound.py <folder>     writes effects.wav

The times are those in film.html. The recordings are in sfx/, see CREDIT.txt there.
"""
import subprocess
import sys
import wave
from pathlib import Path
import numpy as np

R, LENGTH = 48000, 57
N = int(R * LENGTH)
HERE = Path(__file__).parent
rng = np.random.default_rng(7)
dry, wet = np.zeros((N + R * 6, 2)), np.zeros((N + R * 6, 2))
kept = {}


def read(name):
    if name not in kept:
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', HERE / f'sfx/{name}.mp3', '-ac', '2', '-ar', str(R), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
        kept[name] = np.frombuffer(raw, '<f4').reshape(-1, 2).astype(float)
    return kept[name]


def band(x, low=None, high=None, soft=.6):
    """Keeps what lies between two frequencies, with gentle slopes."""
    f = np.fft.rfftfreq(len(x), 1 / R) + 1e-9
    g = np.ones_like(f)
    if low:
        g /= 1 + (low / f) ** (2 / soft)
    if high:
        g /= 1 + (f / high) ** (2 / soft)
    return np.fft.irfft(np.fft.rfft(x, axis=0) * g[:, None], len(x), axis=0)


def loud(x, step=480):
    """How loud every hundredth of a second is."""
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


def put(at, x, db, pan=0., air=.25):
    """Adds a sound that begins at a time. `air` is how much of it the room gives back."""
    i, x = int(at * R), x * 10 ** (db / 20)
    if i < 0:
        x, i = x[-i:], 0
    x = x[:len(dry) - i] * np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * 1.414
    dry[i:i + len(x)] += x
    wet[i:i + len(x)] += x * air


def hit(at, name, db, pan=0., air=.25, **how):
    """The same, but the loudest moment of the sound is at that time."""
    x = clip(name, **how)
    put(at - (loud(x).argmax() * 480) / R, x, db, pan, air)


def ease(x):
    x = np.clip(x, 0, 1)
    return x ** 3 * (x * (6 * x - 15) + 10)


WAY = np.linspace(0, 1, 4000)


def when(a, b, part):
    """The time at which the finger has done this part of its way."""
    return a + (b - a) * np.interp(part, ease(WAY), WAY)


# ---- a finger on glass ----
def touch(at, db=-25, pan=0.):
    hit(at, '1120', db, pan, .12, pitch=rng.uniform(.80, .88), high=2600)


def rub(a, b, db=-33, pan=0., to=None):
    """Skin on glass: louder the faster it goes."""
    grain = clip('1530', .28, .43, low=350, high=4200, into=.03, out=.03)
    size, n = len(grain) - 1440, int((b - a) * R)
    x = np.zeros((n + 2 * len(grain), 2))
    for i in range(0, n + 1, size):
        g = grain[::-1] if rng.random() < .5 else grain
        x[i:i + len(g)] += g
    x = x[:n]
    t = np.linspace(0, 1, n)
    fast = 30 * t ** 2 * (1 - t) ** 2 / 1.875
    side = pan + ((to if to is not None else pan) - pan) * ease(t)
    x *= (fast ** .8)[:, None] * np.stack([np.cos((side + 1) * np.pi / 4), np.sin((side + 1) * np.pi / 4)], 1) * 1.414
    put(a, x, db, 0, .1)


def ticks(a, b, count, name='2568', db=(-30, -30), pitch=(1., 1.), pan=(0., 0.), **how):
    """The little steps that are felt under a sliding finger."""
    for k in range(1, count + 1):
        z = (k - .5) / count
        hit(when(a, b, z), name, db[0] + (db[1] - db[0]) * z, pan[0] + (pan[1] - pan[0]) * z, .16, pitch=pitch[0] * (pitch[1] / pitch[0]) ** z, **how)


# ---- places ----
def run(name, at, till, start, db, pan=0., into=.02, out=.02, shape=None, air=0., **how):
    """A longer recording from one time to another. `shape` gives its loudness in dB for every moment."""
    x = clip(name, start, start + (till - at) * how.get('pitch', 1.) + .05, into=into, out=.001, **how)[:int((till - at) * R)]
    if shape:
        x = x * 10 ** (np.interp(np.arange(len(x)) / R + at, *zip(*shape)) / 20)[:, None]
    m = int(out * R)
    x[-m:] *= np.linspace(1, 0, m)[:, None]
    put(at, x, db, pan, air)


def along(a, b, low, high, level, n=40):
    """Loudness that follows a finger from a to b."""
    t = np.linspace(a, b, n)
    return [(x, low + (high - low) * level(ease((x - a) / (b - a)))) for x in t]


# ---- things that move ----
def camera(at, name='2605', db=-31, pan=0., high=1500, **how):
    hit(at, name, db - 5, pan, .5, high=high, **how)


def swipe(a, b, pan=0., db=-23, name='2627', **how):
    """Two fingers push something away."""
    for d in (-.17, -.155):
        touch(a + d, -29, pan)
    rub(a, b, -34, pan)
    hit(a + (b - a) * .55, name, db, pan, .3, high=3800, **how)


def land(at, pan=0., db=-19, pitch=.62):
    """A window arrives: a soft, low knock."""
    hit(at, '3005', db, pan, .3, pitch=pitch, high=1500)
    hit(at, '1124', db - 13, pan, .3, pitch=.6, high=4500)


# 0: light runs around a real trackpad, then along its top, and the keys light up
put(.45, clip('2586', .5, 3.1, low=700, into=.5, out=.9), -27, 0, .7)
for k, (p, side) in enumerate(((.94, -.4), (1.12, 0), (1.26, .4), (1.5, 0))):
    hit(.62 + .25 * k, '3005', -21 + k * .7, side, .55, pitch=p)
put(1.5, clip('870', .3, 3.2, low=2500, out=1.6), -37, 0, .8)
touch(3.2, -25, -.4)
rub(3.35, 5.35, -34, -.4, .3)
hit(3.52, '2585', -25, -.3, .3, high=9000)
ticks(3.35, 5.35, 18, db=(-33, -25), pitch=(.84, 1.68), pan=(-.45, .35))
put(3.5, clip('2586', .5, 3.1, low=1200, into=.6, out=1.0), -30, .1, .6)
hit(5.4, '871', -30, .3, .7, low=2000, out=.3)

# 6.6: the sea gets as loud as the bar is high, and the wave breaks at 100
sea = [(6.6, -27), *along(7.55, 9.7, -27, 0, lambda z: z ** .7), (10.8, 0)]
run('1206', 6.6, 10.8, 53.55, -15, into=.12, out=.012, shape=sea, low=40)
run('1194', 6.6, 10.8, 9.6, -21, into=.12, out=.012, shape=sea, low=40)
touch(7.4, -27, .4)
ticks(7.55, 9.7, 9, '3005', (-33, -21), (.86, 1.24), (.4, .4))

# 10.8: a cat sleeps. It is quiet, and every step is darker.
touch(11.9, -27, -.4)
rub(12.05, 13.6, -37, -.4)
for k in range(9):
    z = (k + .5) / 9
    hit(when(12.05, 13.6, z), '3005', -21 - 11 * z, -.35, .2, pitch=1.12 - .5 * z, high=3600 * (.12 ** z))
for at, start, till in ((10.95, .15, 12.95), (12.75, .3, 14.6)):
    run('96', at, till, start, -29, .1, into=.35, out=.3 if till < 14 else .15, pitch=1.3, low=45, high=1800)

# 14.6: someone listens to music. A tap stops it, a slide moves through it, a tap at the end takes the next song.
BEAT = .5354
run('m872', 14.6, 16.61, .498 + 36 * BEAT, -10.5, into=.004, air=.12)
touch(16.52, -22)
hit(16.6, '2582', -19, 0, .3, high=7000)
touch(17.52, -22)
hit(17.6, '2582', -20, 0, .2, pitch=1.12, high=7000)
run('m872', 17.6, 18.78, .498 + 40 * BEAT, -10.5, into=.004, out=.06, air=.06)
touch(18.62, -26, -.3)
a, b = 18.75, 20.05                         # the song itself, faster and slower under the finger
t = np.arange(int((b - a) * R)) / R / (b - a)
song = read('m872')[int(24 * R):int(34 * R)]
at = ease(t) * 8.5 * R
tape = band(np.stack([np.interp(at, np.arange(len(song)), song[:, s]) for s in (0, 1)], 1), 250, 4200)
fast = 16 * t ** 2 * (1 - t) ** 2
put(a, tape / loud(tape).max() * (fast ** .6)[:, None], -18, 0, .15)
ticks(a, b, 14, db=(-31, -29), pitch=(1., 1.33), pan=(-.3, .2))
run('m872', 20.03, 20.755, .498 + 112 * BEAT, -10.5, into=.03, out=.008)
touch(20.68, -22, .5)
hit(20.75, '2582', -21, .4, .1, pitch=1.12, high=7000)
run('m130', 20.75, 21.855, .198 + 32 * .4897, -14, into=.002, out=.008)
touch(21.78, -22, .5)
hit(21.85, '2582', -21, .4, .1, pitch=1.18, high=7000)
run('m738', 21.85, 23.02, .006, -14, into=.002, out=.03)

# 23: Mission Control. The song goes on, far away.
touch(22.72, -20, -.5)
touch(22.92, -18, -.5)
run('m738', 23.0, 24.75, 1.156, -21, into=.03, out=.5, air=.5, high=520)
hit(23.1, '1468', -22, 0, .4, high=3000)
for k, side in enumerate((-.5, .5, -.4, .1, .5)):
    hit(23.12 + .05 * k, '3005', -26, side, .4, pitch=1.05 + .09 * k)
camera(24.72, '2605', -27, 0, 2200)

# 25: a screenshot
touch(25.45, -20, -.5)
touch(25.65, -18, -.5)
hit(25.72, '1433', -14, 0, .3, high=11000)
hit(26.12, '3005', -24, .5, .3, pitch=.8, high=2400)
hit(26.68, '2607', -30, .5, .3, high=2600)

# 26.95: a concert, and then not a sound
run('462', 26.95, 27.99, 1.0, -13, into=.004, out=.03)
run('3022', 26.95, 27.99, 2.4, -19, into=.004, out=.03)
touch(27.75, -15, .5)
touch(27.95, -15, .5)
hit(27.99, '2857', -21, .3, .0, out=.1, high=5000)

# 28.85: a mountain in the evening, and the Mac is locked
camera(28.95, '167', -30, -.2, 900, a=0, b=2.2, out=.7)
touch(29.25, -21, .5)
touch(29.45, -19, .5)
hit(29.54, '2849', -16, .1, .45, a=0, b=.8, high=6000)

# 30.5: windows
camera(30.52, '1461', -32, 0, 1600)
swipe(31.25, 31.6, 0)
land(31.78, 0, -18, .55)
swipe(32.25, 32.6, -.1, name='2607')
land(32.78, -.4, -18, .62)
hit(33.06, '2354', -27, .3, .3, pitch=.8, high=5000)
swipe(33.65, 34.0, .3)
land(34.17, .4, -19, .78)
swipe(34.6, 34.95, .3, name='2607')
land(35.12, .4, -18, .66)
run('1195', 33.0, 37.6, 20.5, -35, .4, into=.8, out=.2, low=120, high=3000)      # the surfer's window

# 35.65: one gets smaller, the other bigger
touch(35.5, -25)
hit(35.6, '2582', -28, 0, .2, pitch=.8, high=4000)
for a, b, p, q in ((35.65, 36.3, 0, -.3), (36.45, 37.2, -.3, .3)):
    rub(a, b, -31, p, q)
    ticks(a, b, 8, '1124', (-28, -28), (.8, .92 if q < p else 1.0), (p, q), high=5000)
    x = clip('1908', .5, .5 + b - a, low=60, high=700, into=.1, out=.1)[:int((b - a) * R)]
    t = np.linspace(0, 1, len(x))
    put(a, x * (16 * t ** 2 * (1 - t) ** 2)[:, None], -28, (p + q) / 2, .2)
land(37.24, .1, -25, .8)

# 37.6: the Dock
camera(37.62, '167', -30, 0, 1500, a=0, b=2.2, out=.7)
hit(37.95, '3005', -26, 0, .3, pitch=.7, high=1200)
swipe(38.25, 38.6, 0, -25)
for k, side in ((0, -.45), (1, 0), (2, .45)):
    hit(38.74 + .06 * k, '3005', -20, side, .35, pitch=(.94, 1.12, 1.26)[k])
swipe(39.3, 39.65, 0, -26, '2607')
hit(39.72, '2568', -25, .1, .3, pitch=1.1)
swipe(40.35, 40.7, 0, -26)
hit(40.86, '3005', -21, 0, .3, pitch=.6, high=1500)

# 41.2: the keys do it too
hit(41.22, '2541', -26, -.1, .2, pitch=.9)
for at, side, p in ((42.0, -.45, 1.0), (42.7, 0, .96), (43.4, .45, 1.04)):
    hit(at, '2542', -14, side * .5, .2, pitch=p)
    hit(at + .13, '2627', -27, side, .3, high=2600)
    land(at + .26, side, -19, .66 + .06 * (side + .45))

# 44.6: a monitor on the desk
camera(44.62, '1461', -32, 0, 1300)
touch(45.45, -26, -.4)
rub(45.6, 47.2, -35, -.4)
for k in range(9):
    z = (k + .5) / 9
    hit(when(45.6, 47.2, z), '3005', -28 + 9 * z, -.25, .3, pitch=.6 + .5 * z, high=500 * (7 ** z))

# 48.3: into the monitor, and up to the menu bar
camera(48.75, '167', -23, 0, 2000, a=0, b=2.4, out=.8)
run('1195', 48.4, 52.62, 8.0, -30, into=1.0, out=.05, low=60, high=420)          # under water
hit(49.35, '1113', -19, .4, .12)
hit(49.45, '2354', -21, .4, .3, pitch=.8)
hit(50.35, '1113', -19, .3, .12)
hit(50.43, '3005', -25, .3, .3, pitch=1.3)
hit(51.2, '1113', -19, .25, .12)
camera(51.32, '2605', -30, .3, 2200)
ticks(51.55, 52.5, 18, '1125', (-34, -34), (1.1, 1.1), (.3, .3), high=5000)

# 52.6: the sea again, and it becomes the icon
run('1206', 52.6, 55.6, 55.35, -17, into=.06, out=.5, low=40, air=.1,
    shape=[(52.6, -5), (53.9, 0), (54.25, -1), (54.7, -12), (55.2, -26), (55.6, -40)])
for k, (p, side) in enumerate(((.94, -.5), (1.12, 0), (1.26, .5), (1.5, 0))):
    hit(53.5 + .12 * k, '3005', -19 + k * .5, side, .5, pitch=p)
hit(54.55, '2605', -26, 0, .4, high=2400)
hit(55.0, '788', -16, 0, .4, a=1.4, b=6.5, low=45, into=.05, out=2.2)
put(54.95, clip('870', .3, 3.8, low=2500, out=1.8), -33, 0, .9)


# ---- the room ----
def room(x, seconds=1.1, high=5600):
    t = np.arange(int(seconds * R)) / R
    size, y = len(x) + len(t), np.zeros_like(x)
    for side in (0, 1):
        tail = band(np.random.default_rng(3 + side).standard_normal((len(t), 1)), 220, high)[:, 0] * np.exp(-t * 6.9 / seconds) * np.clip(t / .010, 0, 1)
        tail /= np.sqrt((tail ** 2).sum())
        y[:, side] = np.fft.irfft(np.fft.rfft(x[:, side], size) * np.fft.rfft(tail, size), size)[:len(x)]
    return y


T = np.arange(len(dry)) / R
# Nothing is ever as quiet as a file with no sound in it, so there is a little air, far away.
air = band(rng.standard_normal((len(dry), 2)), 90, 500) * 10 ** (-58 / 20)
mix = dry + room(wet) + air / loud(air).mean() * 10 ** (-67 / 20)
mix *= (1 - np.clip((T - 28.08) / .06, 0, 1) + np.clip((T - 28.83) / .02, 0, 1))[:, None]      # muted
mix *= (np.clip(T / .05, 0, 1) * np.clip((LENGTH - .05 - T) / 1.2, 0, 1))[:, None] ** 1.3
mix = mix[:N] * .5 / np.abs(mix[:N]).max()      # render.sh makes it as loud as it should be
with wave.open(f'{sys.argv[1]}/effects.wav', 'wb') as w:
    w.setnchannels(2), w.setsampwidth(2), w.setframerate(R)
    w.writeframes((mix * 32767).astype('<i2').tobytes())
