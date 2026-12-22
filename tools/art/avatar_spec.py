#!/usr/bin/env python3
"""Recovers the approved avatar sprites from docs/concepts/characters_v1.png at true pixel
size and draws the proportion sheet. The sheet is a 480 px wide pixel-art image upscaled to
1376, so sampling each art pixel's centre gives the original pixels back.

Run from the repo root: python3 tools/art/avatar_spec.py
Reads data/avatar_spec.json; writes docs/concepts/avatar/*.png
"""
import json
import numpy as np
from collections import deque
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = "docs/concepts/characters_v1.png", "docs/concepts/avatar/"
S = json.load(open("data/avatar_spec.json"))
im = Image.open(SRC).convert("RGB")
k = im.width / 480.0
a = np.array(im)
ys = ((np.arange(round(im.height / k)) + .5) * k).astype(int).clip(0, im.height - 1)
xs = ((np.arange(480) + .5) * k).astype(int)
nat = a[ys][:, xs].astype(int)
bg = np.median(nat.reshape(-1, 3), axis=0)
tot = nat.sum(2)
ratio = np.abs(nat / np.maximum(tot[..., None], 1) - bg / bg.sum()).sum(2)
back = (ratio < .085) & (tot > 88) & (tot < bg.sum() + 40)      # backdrop or its drop shadow

def cut(box):
    x0, y0, x1, y1 = [round(v / k) for v in box]
    b = back[y0:y1, x0:x1]; h, w = b.shape
    out = np.zeros_like(b); q = deque()
    for y in range(h):
        for x in range(w):
            if (y in (0, h-1) or x in (0, w-1)) and b[y, x]: out[y, x] = True; q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1,0),(-1,0),(0,1),(0,-1)):
            Y, X = y+dy, x+dx
            if 0 <= Y < h and 0 <= X < w and b[Y, X] and not out[Y, X]: out[Y, X] = True; q.append((Y, X))
    keep = ~out
    # largest connected blob only
    lab = np.zeros((h, w), int); best = (0, 0); n = 0
    for y in range(h):
        for x in range(w):
            if keep[y, x] and not lab[y, x]:
                n += 1; c = 0; q = deque([(y, x)]); lab[y, x] = n
                while q:
                    Y, X = q.popleft(); c += 1
                    for dy in (-1,0,1):
                        for dx in (-1,0,1):
                            P, Q = Y+dy, X+dx
                            if 0 <= P < h and 0 <= Q < w and keep[P, Q] and not lab[P, Q]: lab[P, Q] = n; q.append((P, Q))
                best = max(best, (c, n))
    m = lab == best[1]
    yy, xx = np.nonzero(m)
    s = np.dstack([nat[y0:y1, x0:x1], m * 255]).astype(np.uint8)
    return Image.fromarray(s[yy.min():yy.max()+1, xx.min():xx.max()+1], "RGBA")

BOX = {"front": (222,415,350,726), "back": (468,415,604,726), "walk": (684,415,832,726),
       "merchant": (1162,70,1304,396), "knight": (522,66,668,396)}
sp = {n: cut(b) for n, b in BOX.items()}
for n, s in sp.items():
    s.save(OUT + "ref_%s.png" % n); print(n, s.size)

# proportion sheet: 6x sprite with landmark lines, then both sizes at one scale
Z = 6; f = sp["front"]; H = S["master"]["height"]
W = Image.new("RGB", (1240, 760), (59, 34, 48)); d = ImageDraw.Draw(W)
F = lambda z: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", z)
x0, y1 = 250, 700; top = y1 - H * Z
big = f.resize((f.width * Z, f.height * Z), 0)
rows = {}
for name, v in S["master"]["landmarks_from_top"].items():
    near = next((r for r in rows if abs(r - v) <= 2), v); rows.setdefault(near, []).append((name, v))
for v, group in rows.items():
    name = " / ".join(n for n, _ in group); vals = " / ".join(str(q) for _, q in group)
    y = top + v * Z; d.line((150, y, 560, y), fill=(232, 191, 106)); d.text((14, y - 8), name.replace("_", " "), font=F(13), fill=(248, 238, 214)); d.text((566, y - 8), vals + " px", font=F(13), fill=(232, 191, 106))
W.paste(big, (x0, y1 - big.height), big)
d.text((14, 14), "N.Y.A.T avatar proportions (locked)", font=F(20), fill=(248, 238, 214))
bk = sp["back"].resize((sp["back"].width * 3, sp["back"].height * 3), 0); W.paste(bk, (690, y1 - bk.height), bk)
g = S["game"]["height"]; sm = f.resize((round(f.width * g / f.height), g), Image.BOX)
al = np.array(sm); al[..., 3] = np.where(al[..., 3] > 127, 255, 0); sm = Image.fromarray(al)
s6 = sm.resize((sm.width * Z, sm.height * Z), 0); W.paste(s6, (930, y1 - s6.height), s6)
d.text((690, 712), "back, master", font=F(13), fill=(200, 172, 156)); d.text((900, 712), "same body at %d px (today's game scale)" % g, font=F(13), fill=(200, 172, 156))
d.text((250, 712), "front, master %d px" % H, font=F(13), fill=(200, 172, 156))
W.save(OUT + "proportions.png")
