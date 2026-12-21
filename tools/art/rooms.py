"""Room shells: floor + walls baked as one image, plus flat-authored wall dressing.

Wall art is painted front-on in (u, v) pixels (u along the wall, v up from the
floor) and sheared onto the wall 2:1, which keeps every pixel crisp.
"""
import math

import numpy as np

from core import (Cv, Iso, Ramp, R, INK, META, hx, hash2, vnoise, fbm, flat, planks, plaster,
                  cobble, bricks, save, text_mask)

GLOW = {"amber": hx("ffb347"), "violet": hx("a070ff"), "cyan": hx("58d8f0"), "pink": hx("ff6cb4"),
        "teal": hx("4ce0c0"), "green": hx("7cf06c"), "gold": hx("ffd870"), "white": hx("e8f0ff")}


class Wall(Cv):
    """Flat wall face. Row 0 is the top; v = H - row."""

    def __init__(self, U, V=120):
        super().__init__(U, V)
        self.V = V
        self.u = self.X
        self.v = V - self.Y
        self.lights = []     # (u, v, colour name, energy, scale)
        self.glow = []       # masks that must not be darkened

    def r(self, u, v, w, h, rgb):
        """Rect with (u, v) = bottom-left corner."""
        self.rect(u, self.V - v - h, w, h, rgb)

    def m(self, u, v, w, h):
        return self.box_mask(u, self.V - v - h, w, h)


def timber(w, posts=96, seed=1.0, brace=True, wains=R["wood"], beam=R["dwood"], fill=R["plaster"], brick=False):
    """Half-timbered wall: wainscot below, plaster panels between dark posts."""
    u, v = w.u, w.v
    V = w.V
    body = plaster(fill, 4.0, seed) if not brick else bricks(fill, 14, 7, 3.0, seed)
    lv = body.lv(u, w.Y)
    lv = lv - (v > V - 26) * 0.6 - (v > V - 18) * 0.6        # ceiling shade
    w.put(np.ones_like(u, bool), fill.ix(lv))
    # wainscot boards
    wm = v < 44
    wl = planks(wains, 9.0, (200, 300), 3.0, seed + 3, axis="v").lv(u, w.Y)
    w.put(wm, wains.ix(wl - (v < 10) * 0.8))
    # chair rail
    w.put((v >= 44) & (v < 50), beam.ix(np.where(v >= 48, 5.0, np.where(v >= 45, 3.6, 2.0))))
    w.put((v >= 50) & (v < 52), fill[2])                      # rail shadow on the plaster
    # baseboard
    w.put(v < 7, beam.ix(np.where(v >= 6, 4.6, 2.6)))
    # top beam
    w.put(v >= V - 11, beam.ix(np.where(v >= V - 2, 5.0, np.where(v >= V - 9, 3.0, 1.6))))
    w.put((v < V - 11) & (v >= V - 13), fill[2])
    # posts + braces
    n = int(round(w.w / posts))
    xs = [round(i * w.w / n) for i in range(n + 1)]
    for i, px in enumerate(xs):
        pm = (np.abs(u - px) < 4.5)
        g = hash2(np.floor(u), np.floor(v / 3.0), seed + 7) > 0.8
        w.put(pm, beam.ix(np.where(u - px < -2.5, 4.2, np.where(u - px < 2.5, 3.0, 1.8)) - g * 0.6))
        w.put((np.abs(u - px - 5.5) < 1.0) & (v >= 50) & (v < V - 11), fill[2])   # post shadow
    if brace:
        for i in range(n):
            for (px, sgn) in ((xs[i], 1), (xs[i + 1], -1)):
                d = (u - px) * sgn
                t = (V - 11 - v)
                bm = (d > 3.5) & (np.abs(d - (26 - t)) < 3.2) & (t >= 0) & (t < 23) & (v >= 50)
                w.put(bm, beam.ix(np.where(d - (26 - t) < -1.2, 4.0, np.where(d - (26 - t) < 1.6, 3.0, 1.8))))
    return xs


# ---- wall dressing (all take u = left px, v = bottom px)

def window(w, u, v, ww=30, hh=40, sky="cosmic", arch=True, seed=1.0):
    fr = R["dwood"]
    m = w.m(u - 3, v - 3, ww + 6, hh + 5)
    cx = u + ww / 2.0
    if arch:
        top = v + hh - ww / 2.0
        m = (w.m(u - 3, v - 3, ww + 6, hh - ww / 2.0 + 3)) | (((w.u - cx) ** 2 + (w.v - top) ** 2) < (ww / 2.0 + 3) ** 2) & (w.v >= top)
        pane = (w.m(u, v, ww, hh - ww / 2.0)) | ((((w.u - cx) ** 2 + (w.v - top) ** 2) < (ww / 2.0) ** 2) & (w.v >= top))
    else:
        pane = w.m(u, v, ww, hh)
    w.put(m, fr.ix(np.where(w.u < cx - ww * 0.3, 4.0, np.where(w.u < cx + ww * 0.3, 3.0, 2.0))))
    k = (w.v - v) / hh
    if sky == "cosmic":
        n = fbm(w.u / 14.0 + seed, w.v / 11.0, seed, 3)
        lv = 0.6 + k * 1.4 + (n - 0.5) * 4.2
        col = R["cosmic"].ix(lv)
        neb = (n > 0.62)
        col = np.where(neb[..., None], R["purple"].ix(2.0 + (n - 0.62) * 14), col)
    else:
        lv = 1.0 + (1 - k) * 2.6
        col = R["blue"].ix(lv)
    w.put(pane, col)
    star = pane & (hash2(np.floor(w.u), np.floor(w.v), seed + 4) > 0.955)
    w.put(star, hx("fff6d8"))
    big = pane & (hash2(np.floor(w.u / 2.0), np.floor(w.v / 2.0), seed + 8) > 0.985)
    w.put(big, hx("c8f0ff"))
    # mullions, sill, pane highlight
    w.put(pane & ((np.abs(w.u - cx) < 1.0) | (np.abs(w.v - (v + hh * 0.45)) < 1.0)), fr[2])
    w.put(pane & (np.abs((w.u - u) - (w.v - v) * 0.5 - 2) < 1.0) & (w.v > v + hh * 0.55), hx("d8ecff"))
    w.r(u - 5, v - 6, ww + 10, 3, fr[5])
    w.r(u - 5, v - 8, ww + 10, 2, fr[2])
    w.lights.append((cx, v + hh * 0.5, "violet" if sky == "cosmic" else "cyan", 0.55, 0.6))


def shelf(w, u, v, ww=40, seed=1.0, items="bottles"):
    wd = R["wood"]
    w.r(u, v, ww, 3, wd[4])
    w.r(u, v + 2, ww, 1, wd[6])
    w.r(u, v - 1, ww, 1, wd[1])
    for bx in (u + 2, u + ww - 5):
        w.r(bx, v - 5, 3, 4, wd[2])
        w.r(bx + 1, v - 7, 1, 2, wd[2])
    x = u + 2
    rng = np.random.default_rng(int(seed * 97) + 3)
    while x < u + ww - 6:
        kind = rng.integers(0, 5) if items == "mix" else (rng.integers(0, 3) if items == "bottles" else 3)
        if kind <= 1:                                  # potion bottle
            col = R[["purple", "teal", "pink", "amber", "cyan", "lime"][rng.integers(0, 6)]]
            bw = int(rng.integers(4, 7)); bh = int(rng.integers(5, 9))
            w.r(x, v + 3, bw, bh, col[3])
            w.r(x, v + 3, 1, bh, col[5])
            w.r(x + bw - 1, v + 3, 1, bh, col[2])
            w.r(x, v + 3 + bh - 2, bw, 2, R["cyan"][6] if bh > 6 else col[5])
            w.r(x + bw // 2 - 1, v + 3 + bh, 2, 3, R["cream"][4])
            w.r(x + bw // 2 - 1, v + 6 + bh, 2, 1, R["wood"][3])
            x += bw + 2
        elif kind == 2:                                # jar
            w.r(x, v + 3, 6, 7, R["cream"][5]); w.r(x + 1, v + 4, 4, 4, R["amber"][2])
            w.r(x, v + 10, 6, 2, R["wood"][3]); w.r(x, v + 3, 1, 7, hx("ffffff"))
            x += 8
        elif kind == 3:                                # books
            for _ in range(int(rng.integers(3, 6))):
                col = R[["red", "blue", "teal", "purple", "gold", "grass", "pink"][rng.integers(0, 7)]]
                bh = int(rng.integers(8, 12))
                w.r(x, v + 3, 3, bh, col[3]); w.r(x, v + 3, 1, bh, col[5]); w.r(x, v + 3 + bh - 3, 3, 1, R["gold"][5])
                x += 3
                if x >= u + ww - 6:
                    break
            x += 2
        else:                                          # little plant
            w.r(x + 1, v + 3, 5, 4, R["red"][3]); w.r(x + 1, v + 6, 5, 1, R["red"][5])
            for (lx, ly) in ((0, 7), (2, 9), (4, 10), (6, 8), (3, 7), (1, 9), (5, 7)):
                w.r(x + lx, v + ly, 2, 2, R["leaf"][3 + (lx % 3)])
            x += 9


def banner(w, u, v, ramp="red", ww=16, hh=36, emblem="star"):
    r = R[ramp]
    g = R["gold"]
    top = v + hh
    w.r(u - 3, top, ww + 6, 2, R["dwood"][3]); w.r(u - 3, top + 1, ww + 6, 1, R["dwood"][5])
    w.r(u - 4, top - 1, 2, 4, g[4]); w.r(u + ww + 2, top - 1, 2, 4, g[4])
    cx = u + ww / 2.0
    tip = np.abs(w.u - cx) * 0.9
    m = w.m(u, v, ww, hh) & (w.v - v > tip - 1)
    fold = np.where(np.mod(np.floor((w.u - u) / (ww / 4.0)), 2) == 0, 3.6, 2.8)
    w.put(m, r.ix(fold - (w.v > top - 3) * 1.0))
    edge = m & ((w.u - u < 2) | (u + ww - w.u < 2) | (w.v - v < tip + 2))
    w.put(edge, g.ix(np.where(w.u < cx, 4.0, 3.0)))
    ey = v + hh * 0.58
    if emblem == "star":
        d = np.abs(w.u - cx) + np.abs(w.v - ey)
        w.put(m & (d < 4.2), g[5]); w.put(m & (d < 1.6), g[6])
    elif emblem == "moon":
        a = ((w.u - cx) ** 2 + (w.v - ey) ** 2 < 20) & ~((w.u - cx - 2.4) ** 2 + (w.v - ey - 1) ** 2 < 14)
        w.put(m & a, g[5])
    else:
        a = (np.abs(w.u - cx) < 1.2) & (np.abs(w.v - ey) < 5) | (np.abs(w.v - ey - 1) < 1.2) & (np.abs(w.u - cx) < 4)
        w.put(m & a, g[5])


def sconce(w, u, v, col="amber"):
    ir = R["iron"]
    w.r(u - 1, v + 12, 3, 3, ir[2]); w.r(u - 1, v + 9, 7, 2, ir[3]); w.r(u + 4, v + 6, 2, 4, ir[3])
    w.r(u + 2, v + 5, 7, 2, ir[4])                      # cap
    w.r(u + 3, v - 5, 5, 10, R["amber"][5])
    w.r(u + 4, v - 3, 3, 6, R["amber"][6])
    w.r(u + 3, v - 5, 1, 10, ir[2]); w.r(u + 7, v - 5, 1, 10, ir[2]); w.r(u + 5, v - 5, 1, 10, R["amber"][3])
    w.r(u + 2, v - 7, 7, 2, ir[3]); w.r(u + 4, v - 9, 3, 2, ir[2])
    w.glow.append(w.m(u + 3, v - 5, 5, 10))
    w.lights.append((u + 5, v, col, 1.0, 0.85))


def frame(w, u, v, ww=18, hh=14, kind="fish", seed=1.0):
    g = R["gold"]
    w.r(u - 2, v - 2, ww + 4, hh + 4, g[3]); w.r(u - 2, v + hh + 1, ww + 4, 1, g[5]); w.r(u - 2, v - 2, ww + 4, 1, g[1])
    pm = w.m(u, v, ww, hh)
    k = (w.v - v) / hh
    w.put(pm, R["cosmic"].ix(1.0 + k * 2.4 + (fbm(w.u / 6.0, w.v / 5.0, seed) - 0.5) * 2))
    w.put(pm & (hash2(np.floor(w.u), np.floor(w.v), seed) > 0.94), hx("ffffff"))
    cx, cy = u + ww / 2.0, v + hh / 2.0
    if kind == "fish":
        body = ((w.u - cx) / 5.5) ** 2 + ((w.v - cy) / 2.6) ** 2 < 1
        tail = (np.abs(w.v - cy) < (w.u - cx - 4) * 0.9) & (w.u > cx + 4) & (w.u < cx + 8)
        w.put(pm & (body | tail), R["cyan"].ix(np.where(w.v > cy, 5.0, 3.0)))
        w.px(int(cx - 3), int(w.V - cy - 1), INK)
    else:
        hill = w.v - v < 4 + 3 * np.sin((w.u - u) * 0.5)
        w.put(pm & hill, R["leaf"][3])


def vines(w, u, length=40, seed=1.0, spread=14):
    rng = np.random.default_rng(int(seed * 131))
    lf = R["leaf"]
    for s in range(3):
        x = u + rng.integers(-spread, spread)
        y = w.V - 6
        ln = int(length * (0.5 + rng.random() * 0.6))
        for i in range(ln):
            x += rng.integers(-1, 2) * (i % 2)
            w.r(x, y - i, 1, 1, lf[2])
            if i % 3 == 1:
                side = 1 if rng.random() > 0.5 else -1
                w.r(x + side, y - i, 2, 2, lf[int(rng.integers(3, 6))])
                w.r(x + side * 2, y - i - 1, 1, 1, lf[5])
        if rng.random() > 0.4:
            w.r(x - 1, y - ln, 2, 2, R["pink"][5])


def hanging_pot(w, u, seed=1.0, drop=22):
    top = w.V - 11
    for dx in (0, 8):
        for i in range(drop):
            w.r(u + dx + (i * (4 - dx) // drop if False else 0) + (round((4 - dx) * i / drop)), top - i, 1, 1, R["cream"][3])
    w.r(u - 1, top - drop - 7, 11, 7, R["red"][3]); w.r(u - 1, top - drop - 1, 11, 1, R["red"][5]); w.r(u + 7, top - drop - 7, 3, 7, R["red"][2])
    rng = np.random.default_rng(int(seed * 57))
    lf = R["leaf"]
    for i in range(16):
        lx = u + rng.integers(-4, 12); ly = top - drop + rng.integers(-12, 6)
        w.r(lx, ly, 2, 2, lf[int(rng.integers(3, 6))])
    for i in range(3):
        lx = u + rng.integers(-3, 11)
        for j in range(int(rng.integers(6, 14))):
            w.r(lx + (j // 4) % 2, top - drop - 8 - j, 1, 1, lf[3])
            if j % 3 == 0:
                w.r(lx + 1, top - drop - 8 - j, 1, 1, lf[5])


def neon(w, u, v, mask, col="pink"):
    """mask: boolean array (rows, cols), bottom-left at (u, v)."""
    hgt, wid = mask.shape
    c = GLOW[col]
    full = np.zeros((w.h, w.w), bool)
    y0 = w.V - v - hgt
    full[y0:y0 + hgt, int(u):int(u) + wid] = mask
    halo = full.copy()
    for _ in range(2):
        g = halo.copy()
        g[1:, :] |= halo[:-1, :]; g[:-1, :] |= halo[1:, :]; g[:, 1:] |= halo[:, :-1]; g[:, :-1] |= halo[:, 1:]
        halo = g
    w.blend(halo & ~full, c, 0.38)
    w.put(full, c * 0.45 + 255 * 0.55)
    w.glow.append(halo)
    w.lights.append((u + wid / 2.0, v + hgt / 2.0, col, 0.32, 0.5))


def shape_mask(kind):
    if kind == "moon":
        y, x = np.mgrid[0:16, 0:14].astype(float)
        o = ((x - 7) ** 2 + (y - 8) ** 2 < 49) & ~((x - 10.5) ** 2 + (y - 7) ** 2 < 36)
        i = ((x - 7) ** 2 + (y - 8) ** 2 < 30) & ~((x - 9.2) ** 2 + (y - 7.4) ** 2 < 26)
        return o & ~i | (o & ((x - 7) ** 2 + (y - 8) ** 2 > 36))
    if kind == "star":
        y, x = np.mgrid[0:15, 0:15].astype(float)
        a = np.arctan2(y - 7, x - 7)
        r = np.hypot(x - 7, y - 7)
        edge = 3.4 + 3.4 * np.abs(np.cos(a * 2.5 + math.pi / 2)) ** 1.6
        return (r < edge) & (r > edge - 1.8)
    if kind == "cup":
        m = np.zeros((16, 18), bool)
        m[7:14, 3:12] = True; m[8:13, 4:11] = False
        m[13, 4:11] = True; m[15, 2:13] = True
        m[8:12, 12:15] = True; m[9:11, 12:14] = False
        for (sx_, sy_) in ((5, 0), (8, 1), (5, 3), (8, 4)):
            m[sy_:sy_ + 2, sx_] = True
        return m
    if kind == "fish":
        y, x = np.mgrid[0:11, 0:20].astype(float)
        b = ((x - 8) / 7) ** 2 + ((y - 5) / 4.4) ** 2
        body = (b < 1) & (b > 0.55)
        tail = (np.abs(np.abs(y - 5) - (x - 13) * 0.9) < 0.8) & (x >= 13) & (x < 19) | (x == 18) & (np.abs(y - 5) < 5)
        return body | tail
    raise KeyError(kind)


class Room:
    def __init__(self, W, H, wall=120, pad=10, below=24):
        self.W, self.H, self.wall = W, H, wall
        cw = (W + H) * 32 + pad * 2
        ch = (W + H) * 16 + wall + pad * 2 + below
        self.c = Iso(cw, ch, H * 32 + pad, wall + pad)
        self.lights = []
        self.floor = (self.c.gx >= 0) & (self.c.gx < W) & (self.c.gy >= 0) & (self.c.gy < H)

    def paint_floor(self, mat, off=0.0):
        c = self.c
        c.put(self.floor, mat(c.gx * 32, c.gy * 32, off))

    def rug(self, x0, y0, x1, y1, ramp="red", trim="gold", inner="purple", style="ornate", seed=1.0):
        c = self.c
        gx, gy = c.gx, c.gy
        r, g, n = R[ramp], R[trim], R[inner]
        m = self.floor & (gx >= x0) & (gx < x1) & (gy >= y0) & (gy < y1)
        e = np.minimum(np.minimum(gx - x0, x1 - gx), np.minimum(gy - y0, y1 - gy)) * 32
        weave = (hash2(np.floor(gx * 32), np.floor(gy * 32), seed) - 0.5) * 0.9
        lv = 3.0 + weave
        col = r.ix(lv)
        col = np.where(((e > 3) & (e < 6))[..., None], g.ix(3.6 + weave), col)
        col = np.where(((e > 8) & (e < 9.5))[..., None], r.ix(1.6 + weave), col)
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        dx, dy = (gx - cx) / ((x1 - x0) / 2), (gy - cy) / ((y1 - y0) / 2)
        dia = np.abs(dx) + np.abs(dy)
        if style == "ornate":
            col = np.where((dia < 0.62)[..., None], n.ix(2.6 + weave), col)
            col = np.where(((dia > 0.62) & (dia < 0.7))[..., None], g.ix(4.0 + weave), col)
            col = np.where((dia < 0.22)[..., None], g.ix(4.4 + weave), col)
            col = np.where((dia < 0.1)[..., None], r.ix(3.6), col)
            motif = (np.mod(np.floor(gx * 8) + np.floor(gy * 8), 4) == 0) & (dia > 0.78) & (e > 11)
            col = np.where(motif[..., None], g.ix(3.0), col)
            zig = (np.abs(np.mod(dia * 14, 2) - 1) < 0.28) & (dia > 0.3) & (dia < 0.56)
            col = np.where(zig[..., None], n.ix(4.2), col)
        c.put(m, col)
        fringe = self.floor & ~m & ((np.abs(gx - x0 + 0.05) < 0.06) | (np.abs(gx - x1 - 0.03) < 0.06)) & (gy >= y0) & (gy < y1) & (np.mod(np.floor(gy * 16), 2) == 0)
        c.put(fringe, R["cream"][4])
        sh = self.floor & ~m & (gx >= x1) & (gx < x1 + 0.08) & (gy >= y0) & (gy < y1 + 0.08) | self.floor & ~m & (gy >= y1) & (gy < y1 + 0.08) & (gx >= x0) & (gx < x1 + 0.08)
        c.shade(sh, 0.72)

    def round_rug(self, cx, cy, r0, ramp="purple", trim="gold", seed=1.0):
        c = self.c
        d = np.hypot(c.gx - cx, c.gy - cy) / r0
        m = self.floor & (d < 1)
        ang = np.arctan2(c.gy - cy, c.gx - cx)
        weave = (hash2(np.floor(c.gx * 32), np.floor(c.gy * 32), seed) - 0.5) * 0.9
        col = R[ramp].ix(3.0 + weave - (np.mod(np.floor(d * 6), 2) == 0) * 0.8)
        col = np.where(((d > 0.8) & (d < 0.9))[..., None], R[trim].ix(3.8 + weave), col)
        col = np.where((d < 0.3)[..., None], R[trim].ix(4.2 + weave), col)
        col = np.where(((d < 0.3) & (np.cos(ang * 8) > 0.3))[..., None], R[ramp].ix(4.0), col)
        c.put(m, col)
        c.shade(self.floor & (d >= 1) & (d < 1.05) & (c.gx + c.gy > cx + cy), 0.72)

    def wall_ao(self, depth=1.3, k=0.34):
        c = self.c
        dw = np.minimum(c.gx, c.gy)
        c.shade(self.floor, 1 - np.clip(1 - dw / depth, 0, 1) ** 1.6 * k)

    def slab(self, mat_l, mat_r=None, depth=14):
        c = self.c
        ml = c.left(0, self.W, self.H, -depth, 0, mat_l, 0.0)
        mr = c.right(0, self.H, self.W, -depth, 0, mat_r or mat_l, -1.2)
        z_l = (c.X - c.ox) / 32 + self.H
        zz = (z_l + self.H) * 16 - (c.Y - c.oy)
        c.shade(ml & (zz < -depth + 4), 0.7)
        gyp = self.W - (c.X - c.ox) / 32
        zz2 = (self.W + gyp) * 16 - (c.Y - c.oy)
        c.shade(mr & (zz2 < -depth + 4), 0.7)
        c.blend(ml & (zz > -2), mat_l.ramp[5], 0.6)
        c.blend(mr & (zz2 > -2), (mat_r or mat_l).ramp[4], 0.5)

    def stamp_wall(self, w, side, shade=1.0):
        """side 'r': plane gy=0 (u along gx). side 'l': plane gx=0 (u along gy)."""
        c = self.c
        src = w.a.copy()
        if shade < 1.0:
            keep = np.zeros((w.h, w.w), bool)
            for g in w.glow:
                keep |= g
            dark = src[:, :, :3] * shade + INK * (1 - shade) * 0.5
            src[:, :, :3] = np.where(keep[..., None], src[:, :, :3], dark)
        V = w.V
        for j in range(w.w):
            u = j if side == "r" else w.w - 1 - j     # left wall reads left-to-right on screen
            x = c.ox + u if side == "r" else c.ox - 1 - u
            y0 = c.oy + int(math.ceil(u / 2.0)) - V
            col = src[:, j]
            ok = col[:, 3] > 0
            ys = np.arange(V) + y0
            ok &= (ys >= 0) & (ys < c.h)
            if 0 <= x < c.w:
                c.a[ys[ok], x] = col[ok]
        for (lu, lvv, name, en, sc) in w.lights:
            ut = lu if side == "r" else w.w - lu
            sx = ut if side == "r" else -ut
            self.lights.append([float(sx), float(ut / 2.0 - lvv), name, en, sc])

    def wall_caps(self, mat, t=0.2):
        c = self.c
        W, H, Z = self.W, self.H, self.wall
        c.top(-t, -t, W, 0, Z, mat, 1.6)
        c.top(-t, -t, 0, H, Z, mat, 1.6)
        c.right(-t, 0, W, 0, Z, mat, -1.4)        # end of the right wall
        c.left(-t, 0, H, 0, Z, mat, 0.2)          # end of the left wall
        # corner post where the walls meet
        px, py = c.P(0, 0, 0)
        cm = (np.abs(c.X - px) < 3.5) & (c.Y < py) & (c.Y > py - Z)
        c.put(cm, mat.ramp.ix(np.where(c.X < px, 2.0, 3.4)))

    def finish(self, name, key, **meta):
        self.c.outline(INK)
        save(self.c, name)
        META["rooms"][key] = {"origin": [self.c.ox, self.c.oy], "size": [self.W, self.H],
                              "lights": self.lights, **meta}


# ------------------------------------------------------------------ sanctuary

def sanctuary_room():
    W, H = 12, 10
    rm = Room(W, H)
    c = rm.c
    rm.paint_floor(planks(R["wood"], 8.0, (50, 110), 3.3, 4.0, axis="u", var=1.5))
    rm.rug(3.4, 4.0, 8.6, 8.2, "red", "gold", "purple")
    rm.round_rug(2.3, 2.6, 1.7, "teal", "cream", 3.0)
    rm.round_rug(9.9, 2.0, 1.25, "purple", "gold", 5.0)
    rm.wall_ao()
    rm.slab(planks(R["dwood"], 7.0, (30, 60), 3.0, 9.0, axis="u"))

    # right wall (along gx)
    wr = Wall(W * 32)
    timber(wr, 96, 1.0)
    window(wr, 34, 56, 28, 40, "cosmic", True, 2.0)
    shelf(wr, 112, 78, 44, 2.0, "bottles")
    shelf(wr, 114, 58, 40, 3.0, "books")
    sconce(wr, 86, 80)
    banner(wr, 204, 56, "red", 16, 38, "star")
    neon(wr, 232, 70, shape_mask("cup"), "cyan")
    neon(wr, 256, 84, shape_mask("moon"), "gold")
    sconce(wr, 280, 80)
    frame(wr, 306, 66, 20, 15, "fish", 3.0)
    banner(wr, 346, 56, "purple", 16, 38, "moon")
    vines(wr, 188, 46, 2.0)
    vines(wr, 330, 34, 5.0)
    hanging_pot(wr, 170, 3.0, 16)
    rm.stamp_wall(wr, "r")

    # left wall (along gy)
    wl = Wall(H * 32)
    timber(wl, 107, 2.0)
    tm = text_mask("N.Y.A.T", 13)
    neon(wl, 118, 72, tm, "pink")
    neon(wl, 98, 74, shape_mask("star"), "gold")
    shelf(wl, 20, 76, 40, 5.0, "mix")
    sconce(wl, 68, 80)
    window(wl, 236, 56, 30, 40, "cosmic", True, 7.0)
    sconce(wl, 200, 80)
    banner(wl, 284, 56, "teal", 16, 38, "cross")
    vines(wl, 222, 40, 8.0)
    hanging_pot(wl, 176, 7.0, 14)
    frame(wl, 24, 54, 18, 13, "hill", 4.0)
    rm.stamp_wall(wl, "l", 0.84)
    rm.wall_caps(flat(R["dwood"], 3.0))
    rm.finish("room_sanctuary", "sanctuary")
