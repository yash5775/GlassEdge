# Real keys from the MacBook photo: keys.webp (clean keys, clear between them) and letters.webp (only what is printed on them, white).
# python3 -I keys.py ../../photos/macbook/macbook.webp art      (needs numpy and Pillow)
import sys, numpy as np
from PIL import Image, ImageFilter, ImageDraw
src, out = sys.argv[1:3]
im = Image.open(src).convert('RGB'); k = im.width / 1000
im = im.crop((round(40*k), round(40*k), round(960*k), round(405*k))); q = im.width / 2000
im = im.crop((round(8*q), round(104*q), round(1994*q), round(772*q)))
g = im.convert('L'); m = g.point(lambda v: 255 if v > 105 else 0)
# The metal between the keys is one connected thing; letters are bright too, but alone.
W, H = m.size; best = None
for y in range(2, H, 7):
    for x in range(2, W, 41):
        if m.getpixel((x, y)) == 255:
            t = m.copy(); ImageDraw.floodfill(t, (x, y), 128); n = t.histogram()[128]
            if n > W * H * .08: best = t; break
    if best: break
plate = np.asarray(best) == 128; key = ~plate
key = np.asarray(Image.fromarray((key*255).astype('uint8')).filter(ImageFilter.MinFilter(9)).filter(ImageFilter.MaxFilter(9))) > 0
# Rows, then keys in a row.
rows = []; r = key.mean(1) > .45; y = 0
while y < H:
    if r[y]:
        y0 = y
        while y < H and r[y]: y += 1
        if y - y0 > 60: rows.append((y0, y))
    y += 1
keys = []
for y0, y1 in rows:
    c = key[y0+30:y1-8].mean(0) > .5; x = 0
    while x < W:
        if c[x]:
            x0 = x
            while x < W and c[x]: x += 1
            if x - x0 > 60: keys.append([x0, y0, x-x0, y1-y0])
        x += 1
# The arrows are half as high.
keys = keys[:60] + [[2008, 758, 153, 77], [2177, 682, 156, 76], [2177, 760, 156, 75], [2350, 758, 153, 77]]
a = np.asarray(im).astype(float).mean(2); body = np.zeros((H, W)); letters = np.zeros((H, W))
def parts(b):   # connected parts of a small mask
    seen = np.zeros_like(b); res = []
    for y, x in zip(*np.nonzero(b)):
        if seen[y, x]: continue
        st = [(y, x)]; seen[y, x] = True; p = []
        while st:
            v, u = st.pop(); p.append((v, u))
            for dv in (-1, 0, 1):
                for du in (-1, 0, 1):
                    i, j = v+dv, u+du
                    if 0 <= i < b.shape[0] and 0 <= j < b.shape[1] and b[i, j] and not seen[i, j]: seen[i, j] = True; st.append((i, j))
        res.append(np.array(p))
    return res
blur = lambda z, r: np.asarray(Image.fromarray(np.clip(z, 0, 255).astype('uint8')).filter(ImageFilter.GaussianBlur(r))).astype(float)
for n, (x, y, w, h) in enumerate(keys):
    c = a[y:y+h, x:x+w]; arrows = n > 59; ins = np.zeros((h, w), bool); ins[16:-14, 14:-14] = True
    keep = np.zeros((h, w), bool)
    for p in parts((c > 92) & ins):
        cy, cx = p.mean(0)
        if len(p) < 24 or (n in (32, 35) and cy > h * .7) or (n == 28 and cy < h * .4 and cx < 60): continue
        keep[p[:, 0], p[:, 1]] = True
    near = np.asarray(Image.fromarray((keep*255).astype('uint8')).filter(ImageFilter.MaxFilter(7))) > 0
    letters[y:y+h, x:x+w] = np.where(near, np.clip((c - 45) / 165, 0, 1) * 255, 0)
    row = np.median(c[:, 14:-14], axis=1); row = np.convolve(np.pad(row, 9, 'edge'), np.ones(19)/19, 'valid'); smooth = np.repeat(row[:, None], w, 1)
    f = np.zeros((h, w)); f[13:-13, 13:-13] = 255; f = blur(f, 3) / 255
    body[y:y+h, x:x+w] = np.minimum(c, 95) * (1 - f) + smooth * f
big = Image.new('L', (W*4, H*4), 0); d = ImageDraw.Draw(big)
for x, y, w, h in keys: d.rounded_rectangle([x*4+6, y*4+6, (x+w)*4-7, (y+h)*4-7], 19*4, fill=255)
soft = np.asarray(big.resize((W, H), Image.LANCZOS)).astype(float)
# The photo's own edges, but without the metal that shines into them.
for x, y, w, h in keys:
    e = body[y:y+h, x:x+w]; e[:] = np.minimum(e, np.median(e) + 34)
b = 12 + body * .8; rgb = np.stack([b, b * 1.005, b * 1.03], 2)
Image.fromarray(np.dstack([np.clip(rgb, 0, 255), soft]).astype('uint8'), 'RGBA').save(out+'/keys.webp', quality=92, method=6)
Image.fromarray(np.dstack([np.full((H, W, 3), 255), letters]).astype('uint8'), 'RGBA').save(out+'/letters.webp', quality=90, method=6)
