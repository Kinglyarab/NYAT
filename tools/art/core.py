"""NYAT art engine v2 - shared painting core.

Everything is painted per pixel with numpy and coloured from hue-shifted palette
ramps (shadows drift cool/purple, highlights drift warm), then quantised to ramp
steps so shading comes out as clean pixel-art bands instead of gradients.

Projection: 2:1 isometric, one grid tile = 64x32 diamond.
    screen_x = (gx - gy) * 32
    screen_y = (gx + gy) * 16 - z
Key light: upper-left. Top faces are brightest, faces looking toward +gy
(screen down-left) are mid, faces looking toward +gx (screen down-right) are shade.
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "art")
META = {"sprites": {}, "rooms": {}}


def hx(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


INK = hx("241528")


class Ramp:
    """A palette ramp, dark -> light. Index 3 is the 'local colour' of 7-step ramps."""

    def __init__(self, *hexes):
        self.c = np.array([hx(h) for h in hexes])
        self.n = len(hexes)

    def ix(self, lv):
        i = np.clip(np.rint(lv), 0, self.n - 1).astype(int)
        return self.c[i]

    def __getitem__(self, i):
        return self.c[int(np.clip(round(i), 0, self.n - 1))]


R = {
    "wood": Ramp("2a1626", "44222e", "633436", "87503a", "a97242", "c99750", "e6c06e"),
    "dwood": Ramp("1e1220", "321b28", "4a2830", "663a34", "84503a", "a36c44", "c08e58"),
    "plaster": Ramp("5c4860", "8a6c74", "b39480", "d4b890", "ead7a8", "f6e9c4", "fdf7e0"),
    "stone": Ramp("2c2438", "453a4e", "645668", "877a82", "a89c94", "c8bca4", "e2d8bc"),
    "slate": Ramp("161428", "24223e", "343858", "4a5478", "6676a0", "8a9cc0", "b4c6dc"),
    "grass": Ramp("14303a", "1e4a40", "2c6a44", "44884a", "68a650", "98c45e", "c8de84"),
    "leaf": Ramp("0f2a34", "18423c", "245e42", "38804a", "5aa052", "8cc060", "c4e07c"),
    "gold": Ramp("4a2a24", "7a4622", "aa6c22", "d6982e", "f2c24a", "fee07c", "fff6c0"),
    "red": Ramp("30102c", "561634", "842036", "b43638", "d85a44", "f08a5c", "fcc490"),
    "purple": Ramp("1c1438", "2e2058", "483088", "6848b8", "8e6cdc", "b89cf4", "e0d0ff"),
    "teal": Ramp("0c2434", "123c4c", "1a5c66", "2a8480", "4cb098", "88d8b4", "c8f4d8"),
    "blue": Ramp("121a40", "1c2c68", "284898", "3c6cc8", "5c98e8", "90c4f8", "d0ecff"),
    "pink": Ramp("3a1438", "68204c", "9c3060", "cc4c78", "ec7c98", "fcb0bc", "ffe0e0"),
    "cream": Ramp("5a4a60", "8c7880", "b8a498", "d8c8b0", "ece0c8", "f8f0e0", "ffffff"),
    "iron": Ramp("121018", "1e1c28", "2e2c3c", "444458", "626680", "8a90a8", "bcc4d4"),
    "sand": Ramp("4a3440", "74524c", "9c7858", "c0a070", "dcc48c", "f0dea8", "fcf2cc"),
    "amber": Ramp("7a3018", "b85420", "e8842c", "ffb347", "ffd470", "ffeca8", "fffbe0"),
    "cosmic": Ramp("100a2c", "1c1450", "30208a", "4c3cc4", "4a78e4", "58c0f0", "a8f0ff"),
    "cloud": Ramp("5a5088", "8478b0", "aca4d4", "cfc8ec", "e6e0f8", "f6f2ff", "ffffff"),
    "cyan": Ramp("0a2a44", "104a68", "187894", "2aa8bc", "58d4dc", "9cf0ec", "e0fffa"),
    "lime": Ramp("12381c", "1c5c20", "2c8a24", "52b82c", "8ae044", "c4f878", "f0ffc0"),
}
SKIN = [
    Ramp("8a4a50", "c47a68", "eeb090", "fcd4b0", "ffe8d0"),
    Ramp("6a3440", "a05c4c", "cc8c64", "e8b488", "f8d4a8"),
    Ramp("40202e", "6a3834", "94583e", "b87c54", "d4a070"),
    Ramp("2a1424", "48242c", "6a3a34", "8a5440", "a87454"),
]


# ------------------------------------------------------------------ noise

def hash2(a, b, s=0.0):
    v = np.sin(a * 127.1 + b * 311.7 + s * 74.7) * 43758.5453
    return v - np.floor(v)


def vnoise(x, y, s=0.0):
    xi, yi = np.floor(x), np.floor(y)
    xf, yf = x - xi, y - yi
    xf = xf * xf * (3 - 2 * xf)
    yf = yf * yf * (3 - 2 * yf)
    a = hash2(xi, yi, s)
    b = hash2(xi + 1, yi, s)
    c = hash2(xi, yi + 1, s)
    d = hash2(xi + 1, yi + 1, s)
    return (a * (1 - xf) + b * xf) * (1 - yf) + (c * (1 - xf) + d * xf) * yf


def fbm(x, y, s=0.0, octaves=3):
    t, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        t = t + vnoise(x * (2 ** o), y * (2 ** o), s + o * 13.0) * amp
        tot += amp
        amp *= 0.5
    return t / tot


def voronoi(u, v, size, s=0.0, jitter=0.8, stagger=True):
    """Returns (cell hash 0..1, edge distance in px, (du, dv) from the cell centre)."""
    x, y = u / size, v / size
    yi = np.floor(y)
    best = np.full(u.shape, 1e9)
    second = np.full(u.shape, 1e9)
    bid = np.zeros(u.shape)
    bdu = np.zeros(u.shape)
    bdv = np.zeros(u.shape)
    for oy in (-1, 0, 1):
        cy = yi + oy
        off = (np.mod(cy, 2) * 0.5) if stagger else 0.0
        xi = np.floor(x - off)
        for ox in (-1, 0, 1):
            cx = xi + ox
            px = cx + off + 0.5 + (hash2(cx, cy, s) - 0.5) * jitter
            py = cy + 0.5 + (hash2(cx, cy, s + 5.0) - 0.5) * jitter
            dx, dy = x - px, y - py
            d = np.sqrt(dx * dx + dy * dy)
            closer = d < best
            second = np.where(closer, best, np.minimum(second, d))
            bid = np.where(closer, hash2(cx, cy, s + 9.0), bid)
            bdu = np.where(closer, dx, bdu)
            bdv = np.where(closer, dy, bdv)
            best = np.where(closer, d, best)
    return bid, (second - best) * size, (bdu * size, bdv * size)


# ------------------------------------------------------------------ materials
# A material maps face coordinates (u, v in pixels) to RGB. `off` shifts the ramp
# level (face lighting). `light` is the direction toward the light in (u, v).

class Mat:
    def __init__(self, ramp, fn):
        self.ramp, self.fn = ramp, fn

    def lv(self, u, v):
        return self.fn(u, v)

    def __call__(self, u, v, off=0.0):
        return self.ramp.ix(self.fn(u, v) + off)


def flat(ramp, base=3.0):
    return Mat(ramp, lambda u, v: np.full(np.shape(u), float(base)))


def planks(ramp, pw=8.0, length=(44, 90), base=3.0, seed=1.0, axis="u", var=1.3):
    """Boards running along `axis`, staggered end joints, a little grain."""
    def fn(u, v):
        a, b = (u, v) if axis == "u" else (v, u)
        pi = np.floor(b / pw)
        L = length[0] + hash2(pi, seed) * (length[1] - length[0])
        off = hash2(pi, seed + 2.0) * L
        seg = np.floor((a + off) / L)
        lv = base + (hash2(pi, seg, seed + 3.0) - 0.5) * var
        fb = b - pi * pw
        fa = (a + off) - seg * L
        grain = (hash2(np.floor(a / 7.0) + seg * 3.0, np.floor(b), seed + 4.0) > 0.86) & (fb > 1.5)
        lv = lv - grain * 0.6
        knot = hash2(pi, seg, seed + 6.0) > 0.9
        kd = np.abs(fa - L * 0.5) + np.abs(fb - pw * 0.5) * 1.5
        lv = np.where(knot & (kd < 2.2), lv - 1.2, lv)
        lv = np.where(fb < 1.0, base - 2.2, lv)
        lv = np.where((fb >= 1.0) & (fb < 2.0), lv + 0.55, lv)
        lv = np.where(fa < 1.0, base - 1.8, lv)
        return lv
    return Mat(ramp, fn)


def plaster(ramp, base=4.0, seed=1.0):
    def fn(u, v):
        n = fbm(u / 26.0, v / 20.0, seed, 2)
        lv = base + (n > 0.62) * 0.55 - (n < 0.36) * 0.55
        chip = hash2(np.floor(u / 2.0), np.floor(v / 2.0), seed + 3.0) > 0.992
        return lv - chip * 1.0
    return Mat(ramp, fn)


def cobble(ramp, size=13.0, base=3.0, seed=1.0, light=(-1.0, -1.0), grout=1.5, var=1.6, jitter=0.8):
    ln = math.hypot(*light)
    lu, lw = light[0] / ln, light[1] / ln

    def fn(u, v):
        cid, ed, (du, dv) = voronoi(u, v, size, seed, jitter)
        lv = base + (cid - 0.5) * var
        side = (du * lu + dv * lw) / (size * 0.5)
        rim = ed < grout + 1.6
        lv = np.where(rim & (side > 0.25), lv + 1.0, lv)
        lv = np.where(rim & (side < -0.25), lv - 0.8, lv)
        speck = hash2(np.floor(u), np.floor(v), seed + 7.0) > 0.975
        lv = lv - speck * 0.7
        return np.where(ed < grout, base - 2.4, lv)
    return Mat(ramp, fn)


def bricks(ramp, bw=16.0, bh=8.0, base=3.0, seed=1.0, var=1.4, light_up=True):
    def fn(u, v):
        row = np.floor(v / bh)
        uu = u + np.mod(row, 2) * bw * 0.5
        col = np.floor(uu / bw)
        fu, fv = uu - col * bw, v - row * bh
        lv = base + (hash2(col, row, seed) - 0.5) * var
        top = fv >= bh - 2.0 if light_up else fv < 2.0
        bot = (fv < 2.0) & (fv >= 1.0) if light_up else fv >= bh - 1.0
        lv = np.where(top & (fv < bh - 1.0 if light_up else fv >= 1.0), lv + 0.8, lv)
        lv = np.where(bot, lv - 0.6, lv)
        speck = hash2(np.floor(u / 2.0), np.floor(v / 2.0), seed + 7.0) > 0.97
        lv = lv - speck * 0.6
        g = (fu < 1.0) | (fv < 1.0)
        return np.where(g, base - 2.3, lv)
    return Mat(ramp, fn)


def shingles(ramp, sw=10.0, sh=7.0, base=3.0, seed=1.0):
    def fn(u, v):
        row = np.floor(v / sh)
        uu = u + np.mod(row, 2) * sw * 0.5
        col = np.floor(uu / sw)
        fu, fv = uu - col * sw - sw / 2.0, v - row * sh
        lv = base + (hash2(col, row, seed) - 0.5) * 1.5
        curve = fv < (np.abs(fu) / (sw / 2.0)) ** 2.2 * 3.0 + 1.0
        lv = np.where(fv > sh - 2.0, lv + 0.7, lv)
        return np.where(curve, base - 2.0, lv)
    return Mat(ramp, fn)


class Stripes:
    """Two-colour awning / cloth stripes along u."""

    def __init__(self, ra, rb, w=8.0, base=3.5):
        self.ra, self.rb, self.w, self.base = ra, rb, w, base
        self.ramp = ra

    def __call__(self, u, v, off=0.0):
        a = np.mod(np.floor(u / self.w), 2) == 0
        lv = np.full(np.shape(u), self.base) + off
        return np.where(a[..., None], self.ra.ix(lv), self.rb.ix(lv))


# ------------------------------------------------------------------ canvas

class Cv:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), dtype=float)
        self.Y, self.X = np.mgrid[0:h, 0:w].astype(float)
        self.X += 0.5
        self.Y += 0.5

    def put(self, mask, rgb, alpha=255.0):
        rgb = np.asarray(rgb, dtype=float)
        if rgb.ndim == 1:
            self.a[mask, :3] = rgb
        else:
            self.a[mask, :3] = rgb[mask]
        self.a[mask, 3] = alpha

    def blend(self, mask, rgb, t):
        """Mix rgb over what's there (t = 0..1). On empty pixels paints rgb at alpha t."""
        rgb = np.asarray(rgb, dtype=float)
        src = rgb[mask] if rgb.ndim == 3 else rgb
        tt = t[mask][:, None] if np.ndim(t) else t
        dst = self.a[mask]
        has = dst[:, 3:4] > 0
        out = dst.copy()
        out[:, :3] = np.where(has, dst[:, :3] * (1 - tt) + src * tt, src)
        out[:, 3:4] = np.where(has, dst[:, 3:4], 255.0 * tt)
        self.a[mask] = out

    def shade(self, mask, k):
        """Multiply existing colour (k<1 darkens) with a cool shift, for baked AO."""
        c = self.a[mask, :3]
        kk = k[mask][:, None] if np.ndim(k) else k
        self.a[mask, :3] = c * kk + INK * (1 - kk) * 0.55

    def solid(self):
        return self.a[:, :, 3] > 127

    def outline(self, color=INK, sides="all", only=None):
        m = self.solid()
        d = np.zeros_like(m)
        d[1:, :] |= m[:-1, :]
        d[:-1, :] |= m[1:, :]
        d[:, 1:] |= m[:, :-1]
        d[:, :-1] |= m[:, 1:]
        edge = d & ~m & (self.a[:, :, 3] < 30)
        if only is not None:
            edge &= only
        self.a[edge, :3] = color
        self.a[edge, 3] = 255
        return self

    def inline(self, mask, k=0.62):
        """Darken the inner border of a mask (selective outline between parts)."""
        m = mask
        inner = m.copy()
        inner[1:, :] &= m[:-1, :]
        inner[:-1, :] &= m[1:, :]
        inner[:, 1:] &= m[:, :-1]
        inner[:, :-1] &= m[:, 1:]
        edge = m & ~inner
        self.shade(edge, k)

    def line(self, p0, p1, rgb, alpha=255.0):
        x0, y0 = p0
        x1, y1 = p1
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        xs = np.rint(np.linspace(x0, x1, n)).astype(int)
        ys = np.rint(np.linspace(y0, y1, n)).astype(int)
        ok = (xs >= 0) & (xs < self.w) & (ys >= 0) & (ys < self.h)
        self.a[ys[ok], xs[ok], :3] = rgb
        self.a[ys[ok], xs[ok], 3] = alpha

    def px(self, x, y, rgb, alpha=255.0):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.a[y, x, :3] = rgb
            self.a[y, x, 3] = alpha

    def rect(self, x, y, w, h, rgb, alpha=255.0):
        x0, y0 = max(0, int(x)), max(0, int(y))
        x1, y1 = min(self.w, int(x + w)), min(self.h, int(y + h))
        if x1 > x0 and y1 > y0:
            self.a[y0:y1, x0:x1, :3] = rgb
            self.a[y0:y1, x0:x1, 3] = alpha

    def ell(self, cx, cy, rx, ry):
        return ((self.X - cx) / rx) ** 2 + ((self.Y - cy) / ry) ** 2 <= 1.0

    def box_mask(self, x, y, w, h):
        return (self.X >= x) & (self.X < x + w) & (self.Y >= y) & (self.Y < y + h)

    def ball(self, cx, cy, rx, ry, ramp, base=3.0, gain=2.4, mask=None, light=(-0.5, -0.62, 0.6)):
        """Cel-shaded ellipsoid lit from the upper-left."""
        nx = (self.X - cx) / rx
        ny = (self.Y - cy) / ry
        r2 = nx * nx + ny * ny
        m = r2 <= 1.0
        if mask is not None:
            m &= mask
        nz = np.sqrt(np.clip(1 - r2, 0, 1))
        ln = math.sqrt(sum(c * c for c in light))
        d = (nx * light[0] + ny * light[1] + nz * light[2]) / ln
        self.put(m, ramp.ix(base + d * gain))
        return m

    def stamp(self, other, x, y, alpha=1.0):
        """Alpha-composite another canvas / array at integer (x, y)."""
        src = other.a if isinstance(other, Cv) else other
        h, w = src.shape[:2]
        x, y = int(x), int(y)
        sx0, sy0 = max(0, -x), max(0, -y)
        dx0, dy0 = max(0, x), max(0, y)
        ww = min(w - sx0, self.w - dx0)
        hh = min(h - sy0, self.h - dy0)
        if ww <= 0 or hh <= 0:
            return
        s = src[sy0:sy0 + hh, sx0:sx0 + ww]
        d = self.a[dy0:dy0 + hh, dx0:dx0 + ww]
        sa = s[:, :, 3:4] / 255.0 * alpha
        da = d[:, :, 3:4] / 255.0
        oa = sa + da * (1 - sa)
        rgb = np.where(oa > 0, (s[:, :, :3] * sa + d[:, :, :3] * da * (1 - sa)) / np.maximum(oa, 1e-6), 0)
        d[:, :, :3] = rgb
        d[:, :, 3:4] = oa * 255.0

    def img(self):
        return Image.fromarray(np.clip(np.rint(self.a), 0, 255).astype(np.uint8))

    def flipped(self):
        c = Cv(self.w, self.h)
        c.a = self.a[:, ::-1].copy()
        return c


class Iso(Cv):
    """Canvas with an isometric origin: (ox, oy) is where grid (0, 0, 0) lands."""

    def __init__(self, w, h, ox, oy):
        super().__init__(w, h)
        self.ox, self.oy = ox, oy
        self.gx, self.gy = self.g(0.0)

    def g(self, z=0.0):
        sx = self.X - self.ox
        sy = self.Y - self.oy + z
        return sx / 64 + sy / 32, sy / 32 - sx / 64

    def P(self, gx, gy, z=0.0):
        return (self.ox + (gx - gy) * 32, self.oy + (gx + gy) * 16 - z)

    def plane_l(self, y):
        """(u px along gx, z) on the plane gy = y."""
        gxp = (self.X - self.ox) / 32 + y
        return gxp * 32, (gxp + y) * 16 - (self.Y - self.oy)

    def plane_r(self, x):
        """(u px along gy, z) on the plane gx = x."""
        gyp = x - (self.X - self.ox) / 32
        return gyp * 32, (x + gyp) * 16 - (self.Y - self.oy)

    def foliage(self, cx, cy, rx, ry, ramp, seed=1.0, base=3.0, lumpy=0.22):
        """Clumpy leaf mass (screen-space ellipse with a ragged edge)."""
        dx, dy = (self.X - cx) / rx, (self.Y - cy) / ry
        ang = np.arctan2(dy, dx)
        r = np.hypot(dx, dy)
        edge = 1.0 + (vnoise(ang * 2.6 + seed * 3, seed, seed) - 0.5) * lumpy * 2 + (hash2(np.floor(ang * 9), seed) - 0.5) * 0.08
        m = r < edge
        nz = np.sqrt(np.clip(1 - (r / edge) ** 2, 0, 1))
        d = (-0.5 * dx - 0.62 * dy + 0.6 * nz)
        cl = vnoise(self.X / 4.5 + seed * 7, self.Y / 3.8, seed + 2)
        lv = base + d * 2.2 + (cl > 0.6) * 0.9 - (cl < 0.36) * 0.9
        tip = hash2(np.floor(self.X), np.floor(self.Y), seed + 5) > 0.93
        lv = lv + tip * 0.9
        self.put(m, ramp.ix(lv))
        return m

    def top(self, x0, y0, x1, y1, z, mat, off=1.0, mask=None):
        gx, gy = self.g(z)
        m = (gx >= x0) & (gx < x1) & (gy >= y0) & (gy < y1)
        if mask is not None:
            m &= mask
        self.put(m, mat(gx * 32, gy * 32, off))
        return m

    def left(self, x0, x1, y, z0, z1, mat, off=0.0):
        """Vertical face on the plane gy = y, looking toward +gy (lit side)."""
        gxp = (self.X - self.ox) / 32 + y
        z = (gxp + y) * 16 - (self.Y - self.oy)
        m = (gxp >= x0) & (gxp < x1) & (z > z0) & (z <= z1)
        self.put(m, mat(gxp * 32, z, off))
        return m

    def right(self, y0, y1, x, z0, z1, mat, off=-1.0):
        """Vertical face on the plane gx = x, looking toward +gx (shade side)."""
        gyp = x - (self.X - self.ox) / 32
        z = (x + gyp) * 16 - (self.Y - self.oy)
        m = (gyp >= y0) & (gyp < y1) & (z > z0) & (z <= z1)
        self.put(m, mat(gyp * 32, z, off))
        return m

    def box(self, x0, y0, x1, y1, z0, z1, mat, top=None, edge=True, offs=(1.0, 0.0, -1.2)):
        ml = self.left(x0, x1, y1, z0, z1, mat, offs[1])
        mr = self.right(y0, y1, x1, z0, z1, mat, offs[2])
        tm = top or mat
        mt = self.top(x0, y0, x1, y1, z1, tm, offs[0])
        if edge:
            hi = tm.ramp[5] if hasattr(tm, "ramp") else None
            if hi is not None:
                gx, gy = self.g(z1)
                e = mt & ((gy > y1 - 1 / 16) | (gx > x1 - 1 / 16))
                self.blend(e, hi, 0.55)
            # crease between the two side faces
            px, py = self.P(x1, y1, z0)
            crease = (np.abs(self.X - px) < 0.6) & (ml | mr)
            self.shade(crease, 0.8)
        return ml, mr, mt

    def cyl(self, cx, cy, r, z0, z1, mat, top=None):
        """Upright cylinder. Returns (side mask, top mask)."""
        a, b = r * 45.25, r * 22.63
        px, py0 = self.P(cx, cy, z0)
        _, py1 = self.P(cx, cy, z1)
        t = (self.X - px) / a
        inside = np.abs(t) <= 1.0
        arc = np.sqrt(np.clip(1 - t * t, 0, 1)) * b
        side = inside & (self.Y <= py0 + arc) & (self.Y >= py1 + arc - 0.01)
        # across-the-barrel shading: bright band left of centre, dark right edge
        lv = np.where(t < -0.75, -0.4, np.where(t < -0.25, 1.0, np.where(t < 0.3, 0.0, np.where(t < 0.72, -1.0, -1.9))))
        ang = np.arcsin(np.clip(t, -1, 1)) * a
        self.put(side, mat.ramp.ix(mat.lv(ang, py0 + arc - self.Y) + lv))
        tm = top or mat
        topm = ((self.X - px) / a) ** 2 + ((self.Y - py1) / b) ** 2 <= 1.0
        gx, gy = self.g(z1)
        self.put(topm, tm(gx * 32, gy * 32, 1.0))
        rim = topm & (((self.X - px) / a) ** 2 + ((self.Y - py1) / b) ** 2 > 0.72)
        self.blend(rim & (self.Y > py1), tm.ramp[5], 0.5)
        return side, topm

    def cone(self, cx, cy, r, z0, z1, ramp, base=3.0):
        a, b = r * 45.25, r * 22.63
        px, py0 = self.P(cx, cy, z0)
        _, py1 = self.P(cx, cy, z1)
        hgt = py0 - py1
        k = np.clip((py0 + b - self.Y) / (hgt + b), 0, 1)
        half = a * (1 - k)
        t = (self.X - px) / np.maximum(half, 0.5)
        m = (np.abs(t) <= 1.0) & (self.Y <= py0 + np.sqrt(np.clip(1 - ((self.X - px) / a) ** 2, 0, 1)) * b) & (self.Y >= py1)
        lv = np.where(t < -0.6, 0.2, np.where(t < -0.1, 1.2, np.where(t < 0.45, 0.0, -1.3)))
        self.put(m, ramp.ix(base + lv))
        return m

    def shadow(self, gx, gy, rx, ry=None, alpha=0.3):
        ry = ry or rx
        g0x, g0y = self.gx, self.gy
        m = (((g0x - gx) / rx) ** 2 + ((g0y - gy) / ry) ** 2 <= 1.0) & (self.a[:, :, 3] < 10)
        self.a[m, :3] = INK
        self.a[m, 3] = 255 * alpha
        return m


# ------------------------------------------------------------------ output

def save(cv, name, anchor=None, **extra):
    os.makedirs(OUT, exist_ok=True)
    im = cv.img() if isinstance(cv, Cv) else cv
    im.save(os.path.join(OUT, name + ".png"))
    if anchor is not None:
        META["sprites"][name] = {"anchor": [int(round(anchor[0])), int(round(anchor[1]))], **extra}


def write_meta():
    with open(os.path.join(OUT, "meta.json"), "w") as f:
        json.dump(META, f, indent=1, sort_keys=True)


_FONT = None


def text_mask(s, size=11):
    """Bitmap text as a boolean array (rows, cols)."""
    global _FONT
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", size)
    except OSError:
        font = ImageFont.load_default()
    w = int(font.getlength(s)) + 4
    im = Image.new("L", (w, size + 6), 0)
    ImageDraw.Draw(im).text((1, 1), s, fill=255, font=font)
    a = np.array(im) > 110
    ys, xs = np.nonzero(a)
    if len(xs) == 0:
        return a
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def sheet(names, scale=3, cols=8, bg=(52, 40, 66)):
    """Contact sheet of saved sprites, for eyeballing."""
    ims = [Image.open(os.path.join(OUT, n + ".png")).convert("RGBA") for n in names]
    cw = max(i.width for i in ims) + 4
    chh = max(i.height for i in ims) + 4
    rows = (len(ims) + cols - 1) // cols
    out = Image.new("RGBA", (cw * min(cols, len(ims)), chh * rows), bg + (255,))
    for k, im in enumerate(ims):
        out.alpha_composite(im, ((k % cols) * cw + 2, (k // cols) * chh + 2 + chh - 4 - im.height))
    return out.resize((out.width * scale, out.height * scale), Image.NEAREST)
