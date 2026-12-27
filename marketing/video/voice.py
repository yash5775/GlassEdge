"""Puts a recording of voice.txt in time with the film.

    python3 voice.py <recording> <voice.wav>

Finds the lines by their pauses and lengths, so one recording of the whole text is enough.
"""
import subprocess
import sys
import wave
from pathlib import Path
import numpy as np

R, LENGTH = 48000, 57
AT = [.7, 3.3, 6.9, 11.2, 15.0, 23.2, 30.9, 35.2, 37.9, 41.3, 45.0, 49.0, 53.0]
ROOM = [2.5, 3.0, 2.6, 3.0, 4.6, 5.0, 3.6, 2.3, 3.0, 1.8, 3.0, 3.4, 3.6]
lines = [line for line in (Path(__file__).parent / 'voice.txt').read_text().splitlines() if line]


def read(path, *more):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, *more, '-ac', '1', '-ar', str(R), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, '<f4')


x = read(sys.argv[1], '-af', 'highpass=f=70')
step = R // 100
level = np.sqrt((x[:len(x) // step * step].reshape(-1, step) ** 2).mean(1))
level = np.convolve(level, np.ones(3) / 3, 'same')
loud = level > max(np.percentile(level, 95) * .035, 1e-4)
first, last = np.flatnonzero(loud)[[0, -1]]
pauses, i = [], first
while i < last:
    if not loud[i]:
        j = i
        while not loud[j]:
            j += 1
        if j - i >= 12:
            pauses.append((i, j))
        i = j
    i += 1
# Choose the pauses that split the recording into lines of the right lengths. Long pauses count for more.
size = np.array([len(line) for line in lines], float)
speech = (last - first - sum(sorted((b - a for a, b in pauses), reverse=True)[:len(lines) - 1])) / size.sum()
marks = [(first, first)] + pauses + [(last, last)]
best = {0: (0., [])}
for k in range(len(lines)):
    new = {}
    for m, (cost, way) in best.items():
        for n in (range(m + 1, len(marks) - 1) if k < len(lines) - 1 else [len(marks) - 1]):
            long = marks[n][0] - marks[m][1]
            c = cost + ((long - speech * size[k]) / (speech * size[k])) ** 2 * 4 - (min(marks[n][1] - marks[n][0], 120) / 100 if k < len(lines) - 1 else 0)
            if n not in new or c < new[n][0]:
                new[n] = (c, way + [(marks[m][1], marks[n][0])])
    best = new
parts = best[len(marks) - 1][1]
out = np.zeros(int(R * LENGTH))
for (a, b), at, space, line in zip(parts, AT, ROOM, lines):
    y = x[max(0, a - 6) * step:(b + 14) * step].copy()
    n = R // 100
    y[:n] *= np.linspace(0, 1, n)
    y[-6 * n:] *= np.linspace(1, 0, 6 * n)
    y /= np.sqrt(np.mean(y[np.abs(y) > np.abs(y).max() * .05] ** 2)) / .13
    fast = max(1, len(y) / R / space)
    if fast > 1:
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-f', 'f32le', '-ar', str(R), '-ac', '1', '-i', '-', '-af', f'atempo={fast}', '-f', 'f32le', '-'], input=y.astype('<f4').tobytes(), capture_output=True, check=True).stdout
        y = np.frombuffer(raw, '<f4')
    i = int(at * R)
    y = y[:len(out) - i]
    out[i:i + len(y)] += y
    print(f'{at:5.2f} to {at + len(y) / R:5.2f} s{f", {fast:.2f} times as fast" if fast > 1 else ""}  {line}')
with wave.open(sys.argv[2], 'wb') as w:
    w.setnchannels(1), w.setsampwidth(2), w.setframerate(R)
    w.writeframes((np.tanh(out) * 32000).astype('<i2').tobytes())
