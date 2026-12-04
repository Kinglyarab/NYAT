#!/usr/bin/env python3
"""NYAT placeholder art generator (isometric).

Bakes every placeholder sprite the game uses into assets/art/*.png plus
assets/art/meta.json (sprite anchors and room origins). Real art will replace
these files one by one; the game only cares about file names and anchors.

Run from the repo root:  python3 tools/art/gen_art.py

Projection: 2:1 isometric. One grid tile is a 64x32 diamond.
    screen_x = (gx - gy) * 32
    screen_y = (gx + gy) * 16 - z        (z = height in screen pixels)
Light comes from the left: faces that look toward +gy (down-left on screen)
are lit, faces that look toward +gx (down-right) are in shade.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "art")
META = {"sprites": {}, "rooms": {}}
INK = (30, 21, 32, 255)


# ------------------------------------------------------------------ helpers

def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


def rgba(h, a=255):
    c = hexc(h)
    return (int(c[0]), int(c[1]), int(c[2]), a)


def shade(h, k):
    """k > 0 lightens toward white, k < 0 darkens."""
    c = hexc(h)
    c = c + (255 - c) * k if k > 0 else c * (1 + k)
    return (int(np.clip(c[0], 0, 255)), int(np.clip(c[1], 0, 255)), int(np.clip(c[2], 0, 255)), 255)


def h2(a, b, s=0.0):
    v = np.sin(a * 127.1 + b * 311.7 + s * 74.7) * 43758.5453
    return v - np.floor(v)


def outline(img, color=INK):
    a = np.array(img)
    m = a[:, :, 3] > 128
    d = np.zeros_like(m)
    d[1:, :] |= m[:-1, :]
    d[:-1, :] |= m[1:, :]
    d[:, 1:] |= m[:, :-1]
    d[:, :-1] |= m[:, 1:]
    edge = d & ~m
    a[edge] = color
    return Image.fromarray(a)


def save(img, name, anchor=None, **extra):
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name + ".png"))
    if anchor is not None:
        META["sprites"][name] = {"anchor": [int(anchor[0]), int(anchor[1])], **extra}


class Spr:
    """A sprite canvas whose anchor is the front (bottom) corner of a w x d footprint."""

    def __init__(self, cw, ch, ax, ay, w=1.0, d=1.0):
        self.img = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        self.dr = ImageDraw.Draw(self.img)
        self.ax, self.ay, self.w, self.d = ax, ay, w, d

    def P(self, gx, gy, z=0.0):
        x = self.ax + ((gx - self.w) - (gy - self.d)) * 32
        y = self.ay + ((gx - self.w) + (gy - self.d)) * 16 - z
        return (round(x), round(y))

    def poly(self, pts, fill, edge=None):
        self.dr.polygon(pts, fill=fill)
        if edge:
            self.dr.line(pts + [pts[0]], fill=edge, width=1)

    def box(self, x0, y0, x1, y1, z0, z1, base, top_k=0.18, left_k=0.0, right_k=-0.28, edges=True):
        P = self.P
        lf = [P(x0, y1, z0), P(x1, y1, z0), P(x1, y1, z1), P(x0, y1, z1)]
        rf = [P(x1, y1, z0), P(x1, y0, z0), P(x1, y0, z1), P(x1, y1, z1)]
        tp = [P(x0, y0, z1), P(x1, y0, z1), P(x1, y1, z1), P(x0, y1, z1)]
        self.poly(lf, shade(base, left_k))
        self.poly(rf, shade(base, right_k))
        self.poly(tp, shade(base, top_k))
        if edges:
            self.dr.line([P(x0, y1, z1), P(x1, y1, z1), P(x1, y0, z1)], fill=shade(base, top_k + 0.25), width=1)

    def ellipse(self, cx, cy, rx, ry, fill):
        self.dr.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=fill)

    def rect(self, x, y, w, h, fill):
        self.dr.rectangle([x, y, x + w - 1, y + h - 1], fill=fill)


def blank(w, h):
    return np.zeros((h, w, 4), dtype=float)


def to_img(arr):
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


def paint(arr, mask, col, alpha=255.0):
    col = np.asarray(col, dtype=float)
    if col.ndim == 1:
        arr[mask, :3] = col[:3]
    else:
        arr[mask, :3] = col[mask][:, :3] if col.shape[:2] == arr.shape[:2] else col
    arr[mask, 3] = alpha


def mix(a, b, t):
    t = np.asarray(t, dtype=float)[..., None] if np.ndim(t) else t
    return a * (1 - t) + b * t


# ------------------------------------------------------------------ backgrounds

def bg_space():
    w, h = 512, 512
    y, x = np.mgrid[0:h, 0:w].astype(float)
    a = blank(w, h)
    t = y / h
    col = mix(hexc("140d22"), hexc("241536"), t)
    n = (np.sin(x * 0.021 + y * 0.013) + np.sin(x * 0.007 - y * 0.019 + 2)) * 0.5
    col = col + np.clip(n, 0, 1)[..., None] * (hexc("3a1f55") - hexc("140d22")) * 0.45
    a[:, :, :3] = col
    a[:, :, 3] = 255
    r = np.random.default_rng(3)
    for _ in range(260):
        sx, sy = r.integers(0, w), r.integers(0, h)
        b = r.choice([150, 190, 240])
        a[sy, sx, :3] = [b, b, min(255, b + 15)]
        if r.random() < 0.08:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                a[(sy + dy) % h, (sx + dx) % w, :3] = [b * 0.6, b * 0.6, b * 0.75]
    save(to_img(a), "bg_space")


def bg_dusk():
    w, h = 512, 512
    y, x = np.mgrid[0:h, 0:w].astype(float)
    a = blank(w, h)
    t = y / h
    top, mid, low = hexc("2a2350"), hexc("8a5a8a"), hexc("f2b27a")
    col = np.where((t < 0.55)[..., None], mix(top, mid, t / 0.55), mix(mid, low, (t - 0.55) / 0.45))
    a[:, :, :3] = col
    a[:, :, 3] = 255
    r = np.random.default_rng(5)
    for _ in range(90):
        sx, sy = r.integers(0, w), r.integers(0, int(h * 0.45))
        a[sy, sx, :3] = [235, 230, 255]
    # soft cloud bands
    for cy, amp in ((360, 18), (420, 14), (300, 10)):
        band = np.exp(-((y - cy - np.sin(x * 0.02) * amp) ** 2) / (2 * 9.0 ** 2))
        a[:, :, :3] = mix(a[:, :, :3], hexc("f6d2c0"), band * 0.35)
    save(to_img(a), "bg_dusk")


# ------------------------------------------------------------------ rooms

def room_grid(W, H, wall_h, pad, below):
    cw = (W + H) * 32 + pad * 2
    ch = (W + H) * 16 + wall_h + pad * 2 + below
    ox, oy = H * 32 + pad, wall_h + pad
    y, x = np.mgrid[0:ch, 0:cw].astype(float)
    sx = x + 0.5 - ox
    sy = y + 0.5 - oy
    gx = sx / 64 + sy / 32
    gy = sy / 32 - sx / 64
    return cw, ch, ox, oy, sx, sy, gx, gy


def slab(arr, top_mask, depth, col_fn):
    """Draws the thickness under a floating floor: the top mask pushed down `depth` px."""
    h = arr.shape[0]
    filled = top_mask.copy()
    for k in range(1, depth + 1):
        shifted = np.zeros_like(top_mask)
        shifted[k:, :] = top_mask[:h - k, :]
        new = shifted & ~filled
        if new.any():
            c = col_fn(k)
            arr[new, :3] = c
            arr[new, 3] = 255
        filled |= shifted


def sanctuary_room():
    W, H, WALL, PAD, BELOW = 12, 10, 120, 6, 18
    cw, ch, ox, oy, sx, sy, gx, gy = room_grid(W, H, WALL, PAD, BELOW)
    a = blank(cw, ch)

    # --- floor: dark warm planks running along gx
    floor = (gx >= 0) & (gx < W) & (gy >= 0) & (gy < H)
    pi = np.floor(gy * 4)
    L = 1.6 + h2(pi, 1.0) * 1.6
    off = h2(pi, 2.0) * L
    seg = np.floor((gx + off) / L)
    pal = np.array([hexc(c) for c in ("5c3b26", "65422b", "573722", "6c472c", "60402a")])
    base = pal[(h2(pi, seg, 3.0) * len(pal)).astype(int) % len(pal)]
    grain = (h2(np.floor(gx * 22), pi, 4.0) - 0.5) * 14
    col = base + grain[..., None]
    fy = gy * 4 - pi
    col = np.where((fy < 0.1)[..., None], col * 0.62, col)
    col = np.where(((fy >= 0.1) & (fy < 0.22))[..., None], col * 1.08, col)
    seam = ((gx + off) / L - seg) * L < 0.04
    col = np.where(seam[..., None], col * 0.6, col)
    # rug under the coffee table
    rx0, ry0, rx1, ry1 = 3.6, 4.2, 8.4, 8.0
    rug = floor & (gx >= rx0) & (gx < rx1) & (gy >= ry0) & (gy < ry1)
    ex = np.minimum(gx - rx0, rx1 - gx)
    ey = np.minimum(gy - ry0, ry1 - gy)
    e = np.minimum(ex, ey)
    rcol = np.broadcast_to(hexc("5e2340"), col.shape).copy()
    rcol = np.where(((e > 0.18) & (e < 0.34))[..., None], hexc("d4a24c"), rcol)
    rcol = np.where(((e > 0.42) & (e < 0.48))[..., None], hexc("b07a38"), rcol)
    cx, cy = (rx0 + rx1) / 2, (ry0 + ry1) / 2
    d = np.sqrt(((gx - cx) / 1.5) ** 2 + ((gy - cy) / 1.2) ** 2)
    rcol = np.where(((d < 1.0) & (d > 0.82))[..., None], hexc("d4a24c"), rcol)
    rcol = np.where((d < 0.82)[..., None], hexc("3e2a6a"), rcol)
    rcol = np.where((d < 0.3)[..., None], hexc("e8c070"), rcol)
    dots = ((np.floor(gx * 8) + np.floor(gy * 8)) % 4 == 0) & (e > 0.55) & (d > 1.05)
    rcol = np.where(dots[..., None], rcol * 0.85, rcol)
    rcol = np.where((e < 0.06)[..., None], hexc("e8d4a8"), rcol)
    col = np.where(rug[..., None], rcol, col)
    # soft contact shadow along the walls
    dw = np.minimum(gx, gy)
    col = col * (1 - np.clip(1 - dw / 1.4, 0, 1) * 0.35)[..., None]
    a[floor, :3] = col[floor]
    a[floor, 3] = 255

    # floor thickness under the open front edges
    slab(a, floor, 14, lambda k: hexc("3a2416") * (1 - k / 30) if k > 3 else hexc("7a4e2d"))

    # --- walls
    def wall_tex(along, v, lit):
        u = along * 35.8
        c = np.zeros(v.shape + (3,))
        c[:] = hexc("4a2f1e")
        # wainscot panels
        pw = 27.0
        pu = u - np.floor(u / pw) * pw
        inset = (pu > 3) & (pu < pw - 3) & (v > 11) & (v < 38)
        c = np.where(inset[..., None], hexc("3e2618"), c)
        c = np.where(((pu > 3) & (pu < pw - 3) & (np.abs(v - 38) < 1))[..., None], hexc("5c3a24"), c)
        c = np.where((v < 7)[..., None], hexc("2a1a10"), c)
        c = np.where(((v >= 7) & (v < 8))[..., None], hexc("6b4428"), c)
        # chair rail
        c = np.where(((v >= 44) & (v < 49))[..., None], hexc("7a4e2d"), c)
        c = np.where(((v >= 48) & (v < 49))[..., None], hexc("a8744a"), c)
        # brick
        br = (v >= 49) & (v < WALL - 12)
        row = np.floor((v - 49) / 8)
        bu = u + (row % 2) * 9
        bi = np.floor(bu / 18)
        mort = ((v - 49) - row * 8 < 1) | (bu - bi * 18 < 1)
        bcol = np.array([hexc("7b4a36"), hexc("6e4230"), hexc("85513a"), hexc("734634")])
        bc = bcol[(h2(bi, row, 7.0) * 4).astype(int) % 4]
        bc = bc + ((h2(np.floor(u), np.floor(v), 8.0) - 0.5) * 10)[..., None]
        bc = np.where(mort[..., None], hexc("3a2620"), bc)
        c = np.where(br[..., None], bc, c)
        # crown moulding
        c = np.where(((v >= WALL - 12) & (v < WALL - 4))[..., None], hexc("4a2e1c"), c)
        c = np.where(((v >= WALL - 4) & (v < WALL))[..., None], hexc("6b4428"), c)
        c = c * (1.0 if lit else 0.78)
        return c

    vl = None
    for side in ("L", "R"):
        if side == "L":
            along = -sx / 32
            okx = (sx <= 0.5) & (along <= H)
        else:
            along = sx / 32
            okx = (sx >= -0.5) & (along <= W)
        base_y = np.abs(sx) / 2
        v = base_y - sy
        m = okx & (v >= 0) & (v < WALL)
        c = wall_tex(along, v, side == "R")
        if side == "L":
            # cosmic window
            win = (np.abs(along - 7.3) < 1.0) & (v > 56) & (v < 104)
            wa = np.abs(along - 7.3)
            frame = win & ((wa > 0.86) | (v < 60) | (v > 100) | (np.abs(along - 7.3) < 0.05) | (np.abs(v - 80) < 1.5))
            yy = (v - 56) / 48
            neb = mix(hexc("1a1040"), hexc("2a1a5a"), yy)
            sw = np.sin(along * 9 + v * 0.18) * 0.5 + 0.5
            neb = mix(neb, hexc("b04ad0"), (sw * np.exp(-((v - 82) ** 2) / 300) * 0.55))
            neb = mix(neb, hexc("4fc3e8"), (np.exp(-((along - 7.0) ** 2) / 0.05 - ((v - 74) ** 2) / 40) * 0.7))
            star = h2(np.floor(along * 36), np.floor(v), 9.0) > 0.985
            neb = np.where(star[..., None], hexc("f0f0ff"), neb)
            c = np.where(win[..., None], neb, c)
            c = np.where(frame[..., None], hexc("3a2a20"), c)
            # neon sign N.Y.A.T
            sign = render_text("N.Y.A.T", 2)
            su0, sv0 = 4.7 * 35.8, 98
            uu = (su0 - along * 35.8).astype(int)
            vv = (sv0 - v).astype(int)
            ok = (uu >= 0) & (uu < sign.shape[1]) & (vv >= 0) & (vv < sign.shape[0])
            hit = np.zeros_like(ok)
            hit[ok] = sign[vv[ok], uu[ok]]
            glow = np.zeros(v.shape)
            for dd in (1, 2, 3):
                for du, dv in ((dd, 0), (-dd, 0), (0, dd), (0, -dd)):
                    ok2 = (uu + du >= 0) & (uu + du < sign.shape[1]) & (vv + dv >= 0) & (vv + dv < sign.shape[0])
                    g = np.zeros_like(ok2)
                    g[ok2] = sign[(vv + dv)[ok2], (uu + du)[ok2]]
                    glow = np.maximum(glow, g * (1 - dd / 4))
            c = mix(c, hexc("ff4fb0"), glow * 0.55 * okx)
            c = np.where((hit & (v > 49))[..., None], hexc("ffd0f0"), c)
            # floating shelf with crystals
            sh = (np.abs(along - 5.6) < 0.75) & (v >= 62) & (v < 65)
            c = np.where(sh[..., None], hexc("6b4428"), c)
            for k, (pa, hgt, cc) in enumerate(((5.15, 10, "4fc3e8"), (5.45, 14, "b48cff"), (5.8, 9, "f2a64b"), (6.1, 12, "7fe0c0"))):
                cr = (np.abs(along - pa) * 35.8 < (3 - (v - 65) / hgt * 3)) & (v >= 65) & (v < 65 + hgt)
                c = np.where(cr[..., None], hexc(cc), c)
        else:
            # porthole to the Social Nexus
            pu, pv, R = 6.6 * 35.8, 82, 26
            du = along * 35.8 - pu
            dv = v - pv
            rr = np.sqrt(du ** 2 + dv ** 2)
            inside = rr < R
            yy = (pv + R - v) / (2 * R)
            view = mix(hexc("cfe8ff"), hexc("7fb4e8"), 1 - yy)
            ground = yy < 0.38
            view = np.where(ground[..., None], mix(hexc("e8dcc0"), hexc("c8b896"), yy / 0.38), view)
            for pcx, pc in ((-11, "4fa8f0"), (12, "b04ad0")):
                por = (((du - pcx) / 6) ** 2 + ((dv + 2) / 9) ** 2) < 1
                por_in = (((du - pcx) / 4) ** 2 + ((dv + 2) / 7) ** 2) < 1
                view = np.where(por[..., None], hexc("8a8478"), view)
                view = np.where(por_in[..., None], hexc(pc), view)
            for fx in (-3, 2, 6):
                fig = (np.abs(du - fx) < 1.2) & (dv > 6) & (dv < 12)
                view = np.where(fig[..., None], hexc("3a3048"), view)
            c = np.where(inside[..., None], view, c)
            ring = (rr >= R) & (rr < R + 5)
            c = np.where(ring[..., None], hexc("2a3048"), c)
            c = np.where(((rr >= R + 1) & (rr < R + 2))[..., None], hexc("5a6488"), c)
            riv = ring & (np.abs(rr - R - 2.5) < 1) & (h2(np.floor(np.arctan2(dv, du) * 4), 1.0) > 0.7)
            c = np.where(riv[..., None], hexc("9aa4c8"), c)
            # trophy shelf
            sh = (np.abs(along - 2.4) < 0.8) & (v >= 66) & (v < 69)
            c = np.where(sh[..., None], hexc("6b4428"), c)
            for pa, cc in ((1.95, "e8b84a"), (2.4, "c0c8d8"), (2.85, "e8b84a")):
                cup = (np.abs(along - pa) * 35.8 < 3.5) & (v >= 74) & (v < 80)
                stem = (np.abs(along - pa) * 35.8 < 1) & (v >= 69) & (v < 74)
                c = np.where((cup | stem)[..., None], hexc(cc), c)
            # framed pictures
            for pa, cc in ((9.4, "4f8a5a"), (10.6, "3f6e9a")):
                fr = (np.abs(along - pa) * 35.8 < 13) & (v > 60) & (v < 92)
                inner = (np.abs(along - pa) * 35.8 < 10) & (v > 63) & (v < 89)
                c = np.where(fr[..., None], hexc("d4a24c"), c)
                c = np.where(inner[..., None], hexc(cc), c)
                hill = inner & (v < 63 + 10 + np.sin(along * 20) * 4)
                c = np.where(hill[..., None], hexc(cc) * 0.7, c)
        a[m, :3] = c[m]
        a[m, 3] = 255
    # corner seam and wall top caps
    corner = (np.abs(sx) < 1) & (sy < 0) & (sy > -WALL)
    a[corner, :3] = hexc("24160e")
    for side in ("L", "R"):
        along = (-sx if side == "L" else sx) / 32
        okx = ((sx <= 0) if side == "L" else (sx >= 0)) & (along <= (H if side == "L" else W))
        v = np.abs(sx) / 2 - sy
        cap = okx & (v >= WALL) & (v < WALL + 4)
        a[cap, :3] = hexc("8a6a52") if side == "R" else hexc("745842")
        a[cap, 3] = 255

    save(to_img(a), "room_sanctuary")
    META["rooms"]["sanctuary"] = {"origin": [ox, oy], "size": [W, H]}


def render_text(s, scale):
    font = ImageFont.load_default()
    im = Image.new("L", (len(s) * 8 + 4, 14), 0)
    ImageDraw.Draw(im).text((1, 1), s, fill=255, font=font)
    im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    return np.array(im) > 100


def pond_island():
    W, H, WALL, PAD, BELOW = 22, 18, 10, 6, 90
    cw, ch, ox, oy, sx, sy, gx, gy = room_grid(W, H, WALL, PAD, BELOW)
    a = blank(cw, ch)
    cx, cy = W / 2, H / 2
    n = 4.0
    wob = np.sin(gx * 1.3) * 0.25 + np.sin(gy * 1.7 + 1) * 0.25
    isl = (np.abs((gx - cx) / (W / 2 - 0.4)) ** n + np.abs((gy - cy) / (H / 2 - 0.4)) ** n) ** (1 / n) < 1 - wob * 0.03
    # pond (superellipse)
    pcx, pcy, prx, pry = 11.5, 7.6, 6.2, 4.3
    pr = (np.abs((gx - pcx) / prx) ** 3 + np.abs((gy - pcy) / pry) ** 3) ** (1 / 3)
    pd = (1 - pr) * pry            # tiles from the edge, + inside
    water = pd > 0.3
    sand = (pd > -0.25) & ~water
    # piers: one from the south-west shore, one from the south-east shore
    pier1 = (gx >= 10.9) & (gx < 12.1) & (gy >= 9.0) & (gy < 13.2)
    pier2 = (gy >= 7.0) & (gy < 8.2) & (gx >= 15.3) & (gx < 19.0)
    piers = (pier1 | pier2) & isl
    META["rooms"]["pond"] = {"origin": [ox, oy], "size": [W, H],
                             "pond": [pcx, pcy, prx, pry],
                             "piers": [[10.9, 9.0, 1.2, 4.2], [15.3, 7.0, 3.7, 1.2]]}

    # grass
    g1, g2, g3 = hexc("5f9a48"), hexc("4d833b"), hexc("74b058")
    gn = h2(np.floor(gx * 10), np.floor(gy * 10), 1.0)
    col = np.where((gn < 0.3)[..., None], g2, np.where((gn > 0.85)[..., None], g3, g1))
    blob = np.sin(gx * 0.9) * np.sin(gy * 1.1)
    col = col * (1 + blob[..., None] * 0.06)
    fl = h2(np.floor(gx * 6), np.floor(gy * 6), 2.0) > 0.99
    fcol = np.array([hexc("f4e27a"), hexc("f2f0ea"), hexc("e98bb0"), hexc("b48cff")])
    col = np.where(fl[..., None], fcol[(h2(np.floor(gx * 6), np.floor(gy * 6), 3.0) * 4).astype(int) % 4], col)
    # stone path: portal -> pier 1 and along to pier 2
    def seg_d(px, py, ax_, ay_, bx, by):
        vx, vy = bx - ax_, by - ay_
        t = np.clip(((px - ax_) * vx + (py - ay_) * vy) / (vx * vx + vy * vy), 0, 1)
        return np.sqrt((px - ax_ - t * vx) ** 2 + (py - ay_ - t * vy) ** 2)
    pts = [(4.0, 14.0), (8.0, 14.2), (11.5, 13.6), (14.6, 12.6), (16.8, 10.4), (17.2, 8.6)]
    pdist = np.full(gx.shape, 99.0)
    for (ax_, ay_), (bx, by) in zip(pts[:-1], pts[1:]):
        pdist = np.minimum(pdist, seg_d(gx, gy, ax_, ay_, bx, by))
    path = (pdist < 0.75) & isl & ~water & ~sand
    sxp, syp = gx * 2.2, gy * 2.2
    si = np.floor(sxp + np.floor(syp) * 0.5)
    stone = mix(hexc("b8ab94"), hexc("d4c8ae"), h2(si, np.floor(syp), 4.0))
    grout = ((sxp + np.floor(syp) * 0.5 - si) < 0.1) | ((syp - np.floor(syp)) < 0.12)
    stone = np.where(grout[..., None], hexc("8a7e68"), stone)
    col = np.where(path[..., None], stone, col)
    # sand rim
    scol = mix(hexc("d9c08a"), hexc("b89c66"), np.clip(-pd * 3, 0, 1))
    scol = scol * (1 + (h2(np.floor(gx * 30), np.floor(gy * 30), 5.0) - 0.5)[..., None] * 0.08)
    col = np.where(sand[..., None], scol, col)
    # water
    depth = np.clip((pd - 0.3) / 2.6, 0, 1)
    wcol = mix(hexc("6cc0dc"), hexc("2a6593"), depth)
    wcol = np.where(((pd > 0.3) & (pd < 0.45))[..., None], hexc("a8e0ec"), wcol)
    rip = np.sin(gx * 5 + gy * 3) * np.sin(gx * 2.1 - gy * 4.3)
    wcol = wcol * (1 + np.clip(rip, 0, 1)[..., None] * 0.06)
    for lx, ly in ((8.1, 6.0), (14.8, 9.4), (9.4, 10.0), (15.6, 4.9), (12.6, 5.0)):
        lp = ((gx - lx) / 0.38) ** 2 + ((gy - ly) / 0.38) ** 2 < 1
        notch = (gx > lx) & (np.abs(gy - ly) < 0.06)
        wcol = np.where((lp & ~notch)[..., None], hexc("4f9447"), wcol)
        lp2 = ((gx - lx + 0.08) / 0.22) ** 2 + ((gy - ly + 0.08) / 0.22) ** 2 < 1
        wcol = np.where((lp2 & ~notch)[..., None], hexc("66ad57"), wcol)
        if lx < 12:
            fl2 = ((gx - lx + 0.15) / 0.11) ** 2 + ((gy - ly - 0.1) / 0.11) ** 2 < 1
            wcol = np.where(fl2[..., None], hexc("f2a6c8"), wcol)
    col = np.where(water[..., None], wcol, col)
    # piers (planks along their length, posts at the ends)
    p1 = pier1 & isl
    plank1 = np.floor(gy * 5)
    pc1 = np.where(((gy * 5 - plank1) < 0.15)[..., None], hexc("5c3a22"), mix(hexc("a8743f"), hexc("94653a"), h2(plank1, 1.0)))
    col = np.where(p1[..., None], pc1, col)
    p2 = pier2 & isl
    plank2 = np.floor(gx * 5)
    pc2 = np.where(((gx * 5 - plank2) < 0.15)[..., None], hexc("5c3a22"), mix(hexc("a8743f"), hexc("94653a"), h2(plank2, 2.0)))
    col = np.where(p2[..., None], pc2, col)
    edge_pier = piers & ((np.abs(gx - 10.9) < 0.07) | (np.abs(gx - 12.1) < 0.07)) & pier1
    edge_pier |= pier2 & ((np.abs(gy - 7.0) < 0.07) | (np.abs(gy - 8.2) < 0.07))
    col = np.where(edge_pier[..., None], hexc("4a2e1c"), col)
    # contact darkening at island edge
    a[isl, :3] = col[isl]
    a[isl, 3] = 255

    # cliff under the island
    def cliff(k):
        base = mix(hexc("8a7458"), hexc("3a3048"), min(1.0, k / 80))
        if k < 4:
            base = hexc("6b8a3a") if k < 3 else hexc("4a3a28")
        band = 1 + 0.08 * math.sin(k * 0.6)
        return base * band
    slab(a, isl, 80, cliff)
    # crystals poking out of the cliff
    r = np.random.default_rng(8)
    im = to_img(a)
    im = add_cliff_crystals(im, isl, r)
    save(im, "room_pond")

    # water shimmer frames (transparent overlays)
    for f in range(3):
        o = blank(cw, ch)
        rr_ = np.random.default_rng(100 + f)
        ys, xs = np.nonzero(water & (pd > 0.8))
        idx = rr_.choice(len(xs), size=min(140, len(xs)), replace=False)
        for i in idx:
            x0, y0 = xs[i], ys[i]
            ln = rr_.integers(2, 6)
            o[y0, x0:x0 + ln, :3] = [215, 245, 255]
            o[y0, x0:x0 + ln, 3] = 200
        save(to_img(o), "pond_shimmer_%d" % f)


def add_cliff_crystals(im, isl, r):
    a = np.array(im)
    h, w = isl.shape
    # bottom silhouette row of the island top for each column
    cols = np.where(isl.any(axis=0))[0]
    dr = ImageDraw.Draw(im)
    for _ in range(14):
        x = int(r.choice(cols))
        ys = np.where(isl[:, x])[0]
        yb = ys.max() + int(r.integers(14, 60))
        if yb >= h - 4:
            continue
        hgt = int(r.integers(6, 13))
        cc = [rgba("b48cff"), rgba("7fe0e8"), rgba("e8a0ff")][int(r.integers(0, 3))]
        dr.polygon([(x - 3, yb), (x, yb - hgt), (x + 3, yb)], fill=cc)
        dr.line([(x, yb - hgt + 2), (x, yb - 1)], fill=(255, 255, 255, 180))
    return im


# ------------------------------------------------------------------ props

def prop_chair():
    s = Spr(40, 60, 20, 52, 0.6, 0.6)
    wood = "9a6a3e"
    for (x, y) in ((0.04, 0.04), (0.48, 0.04), (0.04, 0.48), (0.48, 0.48)):
        s.box(x, y, x + 0.08, y + 0.08, 0, 14, "6b4428", edges=False)
    s.box(0.0, 0.0, 0.6, 0.6, 14, 18, wood)
    s.box(0.0, 0.0, 0.09, 0.09, 18, 42, "6b4428", edges=False)
    s.box(0.0, 0.51, 0.09, 0.6, 18, 40, "6b4428", edges=False)
    s.box(0.0, 0.0, 0.07, 0.6, 34, 40, wood)
    s.box(0.0, 0.18, 0.06, 0.24, 18, 34, wood, edges=False)
    s.box(0.0, 0.36, 0.06, 0.42, 18, 33, wood, edges=False)
    save(outline(s.img), "prop_chair", (20, 52), footprint=[0.6, 0.6], seat_z=16)


def prop_sofa():
    w, d = 2.4, 0.95
    s = Spr(140, 90, 66, 82, w, d)
    teal = "2f6f73"
    s.box(0, 0, w, d, 2, 14, teal)
    for (x0, x1) in ((0.08, 0.08), (w - 0.16, w - 0.16)):
        pass
    s.box(0, 0, w, 0.3, 14, 38, teal, top_k=0.25)
    s.box(0.3, 0.3, 1.2, d, 14, 20, "3a8a8e")
    s.box(1.2, 0.3, w - 0.3, d, 14, 20, "3a8a8e")
    s.box(0, 0, 0.3, d, 14, 28, teal)
    s.box(w - 0.3, 0, w, d, 14, 28, teal)
    s.box(0.5, 0.18, 0.9, 0.34, 20, 32, "e0b860")
    for (x, y) in ((0.05, d - 0.12), (w - 0.12, d - 0.12)):
        s.box(x, y, x + 0.07, y + 0.07, 0, 3, "2a1a10", edges=False)
    save(outline(s.img), "prop_sofa", (66, 82), footprint=[w, d])


def prop_bookshelf():
    w, d = 0.45, 1.6
    s = Spr(90, 130, 30, 118, w, d)
    s.box(0, 0, w, d, 0, 84, "5c3a22", top_k=0.25)
    # front face is the +gx face (x = w): carve shelves and books
    r = np.random.default_rng(4)
    cols = ["a8443c", "3f6e9a", "d4a24c", "4f8a5a", "7a4f8a", "c9c0a8", "2f6f73"]
    for sh in range(3):
        z0 = 8 + sh * 25
        s.poly([s.P(w, 0.08, z0), s.P(w, d - 0.08, z0), s.P(w, d - 0.08, z0 + 21), s.P(w, 0.08, z0 + 21)], shade("2e1c12", 0))
        y = 0.1
        while y < d - 0.14:
            bw = float(r.uniform(0.05, 0.1))
            bh = int(r.integers(12, 20))
            c = cols[int(r.integers(0, len(cols)))]
            s.poly([s.P(w, y, z0), s.P(w, y + bw, z0), s.P(w, y + bw, z0 + bh), s.P(w, y, z0 + bh)], shade(c, -0.2))
            s.dr.line([s.P(w, y, z0), s.P(w, y, z0 + bh)], fill=shade(c, 0.15))
            y += bw + 0.01
        s.poly([s.P(w, 0.05, z0 - 2), s.P(w, d - 0.05, z0 - 2), s.P(w, d - 0.05, z0), s.P(w, 0.05, z0)], shade("7a4e2d", 0))
    save(outline(s.img), "prop_bookshelf", (30, 118), footprint=[w, d])


def prop_table():
    w, d = 0.9, 0.7
    s = Spr(70, 50, 34, 42, w, d)
    for (x, y) in ((0.05, 0.05), (w - 0.13, 0.05), (0.05, d - 0.13), (w - 0.13, d - 0.13)):
        s.box(x, y, x + 0.08, y + 0.08, 0, 14, "4a2e1c", edges=False)
    s.box(0, 0, w, d, 14, 18, "7a4e2d")
    mx, my = s.P(0.45, 0.3, 18)
    s.rect(mx - 2, my - 6, 5, 6, rgba("f2f0ea"))
    s.rect(mx + 3, my - 5, 2, 3, rgba("f2f0ea"))
    s.rect(mx - 1, my - 6, 3, 1, rgba("6b4428"))
    bx, by = s.P(0.7, 0.55, 18)
    s.rect(bx - 6, by - 3, 10, 3, rgba("3f6e9a"))
    save(outline(s.img), "prop_table", (34, 42), footprint=[w, d])


def prop_floor_lamp():
    s = Spr(30, 96, 15, 90, 0.35, 0.35)
    s.ellipse(15, 88, 8, 3, rgba("2a1a10"))
    s.rect(14, 26, 2, 62, rgba("6b4428"))
    s.rect(14, 26, 1, 62, rgba("8a5a35"))
    for i in range(18):
        hw = 5 + i * 0.45
        c = shade("f2c46b", -i / 50)
        s.rect(int(15 - hw), 8 + i, int(hw * 2), 1, c)
    s.rect(10, 8, 10, 1, rgba("fff0c0"))
    save(outline(s.img), "prop_floor_lamp", (15, 90), footprint=[0.35, 0.35], light=[15, 18])


def prop_pendant():
    # hangs from the ceiling; anchor is the floor point under it (shade ~105 px up)
    s = Spr(30, 150, 15, 146, 0.1, 0.1)
    s.rect(14, 0, 1, 26, rgba("1e1520"))
    s.ellipse(15, 26, 3, 2, rgba("2a1a10"))
    for i in range(9):
        hw = 3 + i * 0.9
        s.rect(int(15 - hw), 27 + i, int(hw * 2), 1, shade("3a3048", -i / 30))
    s.ellipse(15, 37, 7, 3, rgba("ffe6a0"))
    s.ellipse(15, 37, 4, 2, rgba("fffbe8"))
    save(outline(s.img), "prop_pendant", (15, 146), footprint=[0, 0], light=[15, 40])


def prop_plant():
    s = Spr(40, 64, 20, 58, 0.5, 0.5)
    for i in range(16):
        hw = 9 - i * 0.18
        s.rect(int(20 - hw), 42 + i, int(hw * 2), 1, shade("c0643a", -i / 40))
    s.ellipse(20, 42, 10, 3, rgba("d97a4a"))
    s.ellipse(20, 42, 8, 2, rgba("3a2416"))
    leaves = [(20, 24, 9, 12), (11, 31, 7, 8), (29, 30, 7, 8), (14, 18, 6, 7), (26, 17, 6, 7), (20, 34, 10, 6)]
    cols = ["3f7a3a", "4f9447", "5fab52"]
    for k, (x, y, rx, ry) in enumerate(leaves):
        s.ellipse(x, y, rx, ry, rgba(cols[k % 3]))
    for (x, y, rx, ry) in leaves:
        s.rect(x - 3, y - 4, 2, 2, rgba("8fd07a"))
    save(outline(s.img), "prop_plant", (20, 58), footprint=[0.5, 0.5])


PORTAL_STYLES = {
    # name: (swirl palette, ring stone a, ring stone b)
    "": (["2a1650", "4b2a8a", "7b4fd0", "4fc3e8", "b8f0ff", "7b4fd0"], "8a8478", "a8a294"),          # home (violet)
    "_t1": (["1f4f3a", "2f7a52", "4fb878", "8fe0a0", "e0ffd8", "4fb878"], "9a8c6a", "c0b088"),       # sunlit pond (green)
    "_t2": (["1a2a5a", "2f5fa8", "4fc3e8", "a8f0ff", "ffffff", "8a6ad8"], "7a8ca8", "a8bcd4"),       # crystal (ice blue)
    "_t3": (["2a0a3a", "8a2a8a", "e04ab0", "ffb84a", "fff0c0", "6a3ad0"], "c8a050", "f0d080"),       # cosmic (magenta/gold)
    "_biz": (["3a1a08", "8a3a10", "e07a20", "ffc84a", "fff4c8", "c85a18"], "5a6070", "8a92a8"),       # tycoon floor (amber, steel ring)
}


def prop_portal(style=""):
    """Ring stands in a plane parallel to the right back wall (gy = const), facing +gy."""
    pal_hex, stone_a, stone_b = PORTAL_STYLES[style]
    w, d = 1.3, 0.45
    cw, ch = 110, 130
    ax, ay = 64, 118
    frames = []
    for f in range(6):
        s = Spr(cw, ch, ax, ay, w, d)
        s.box(0, 0, w, d, 0, 10, "7a7468", top_k=0.25)
        s.box(0.1, 0.05, w - 0.1, d - 0.05, 10, 14, "8a8478", top_k=0.25)
        im = s.img
        arr = np.array(im).astype(float)
        y, x = np.mgrid[0:ch, 0:cw].astype(float)
        plane_y = d * 0.5
        # screen -> (gx, z) on the plane gy = plane_y (local footprint coords)
        lx = (x + 0.5 - ax) / 32 + (plane_y - d) + w     # gx
        lz = (ay - (y + 0.5)) + ((lx - w) + (plane_y - d)) * 16
        cxg, cz, ru, rz = w / 2, 60, 0.62, 46
        e = np.sqrt(((lx - cxg) / ru) ** 2 + ((lz - cz) / rz) ** 2)
        ring = (e >= 0.86) & (e < 1.0)
        inner = e < 0.86
        ang = np.arctan2((lz - cz) / rz, (lx - cxg) / ru)
        band = np.mod(ang * 1.6 / math.pi + e * 3.0 - f * 0.5, 3.0)
        pal = np.array([hexc(h) for h in pal_hex])
        c = pal[(band * 2).astype(int) % 6]
        c = mix(c, hexc("1a0e30"), np.clip((e - 0.7) * 5, 0, 1))
        c = np.where((e < 0.16)[..., None], hexc("e8fbff"), c)
        arr[inner, :3] = c[inner]
        arr[inner, 3] = 255
        stone = np.where((np.mod(ang * 6, 2) < 1)[..., None], hexc(stone_a), hexc(stone_b))
        arr[ring, :3] = stone[ring]
        arr[ring, 3] = 255
        im = outline(Image.fromarray(arr.astype(np.uint8)))
        frames.append(im)
        save(im, "prop_portal%s_%d" % (style, f), (ax, ay), footprint=[w, d], light=[ax - 6, ay - 66])
    return frames


def prop_tree(v):
    s = Spr(90, 120, 45, 112, 0.8, 0.8)
    r = np.random.default_rng(40 + v)
    s.ellipse(45, 110, 18, 6, (0, 0, 0, 60))
    s.rect(40, 70, 10, 42, rgba("6b4428"))
    s.rect(40, 70, 3, 42, rgba("8a5a35"))
    s.rect(48, 70, 2, 42, rgba("4a2e1c"))
    greens = ["2f5f2c", "3f7a3a", "4f9447", "66ad57"] if v != 2 else ["8a4a5a", "b0607a", "d88aa0", "f2b6c8"]
    blobs = [(float(r.uniform(20, 70)), float(r.uniform(20, 62)), float(r.uniform(13, 19))) for _ in range(9)]
    for (x, y, rad) in blobs:
        s.ellipse(x, y + 3, rad, rad * 0.9, rgba(greens[0]))
    for (x, y, rad) in blobs:
        s.ellipse(x, y, rad - 2, rad * 0.85 - 2, rgba(greens[1]))
    for (x, y, rad) in blobs:
        s.ellipse(x - 3, y - 4, rad * 0.55, rad * 0.45, rgba(greens[2]))
    for (x, y, rad) in blobs:
        s.ellipse(x - 5, y - 6, rad * 0.22, rad * 0.18, rgba(greens[3]))
    save(outline(s.img), "prop_tree_%d" % v, (45, 112), footprint=[0.8, 0.8])


def prop_bench():
    w, d = 1.6, 0.5
    s = Spr(100, 70, 50, 62, w, d)
    for x in (0.1, w - 0.2):
        s.box(x, 0.05, x + 0.1, d - 0.05, 0, 12, "3a3430", edges=False)
    for i in range(3):
        y0 = 0.05 + i * 0.15
        s.box(0, y0, w, y0 + 0.12, 12, 15, "a8743f")
    s.box(0, 0, w, 0.08, 15, 32, "a8743f")
    s.box(0, 0, 0.08, 0.08, 0, 32, "3a3430", edges=False)
    s.box(w - 0.08, 0, w, 0.08, 0, 32, "3a3430", edges=False)
    save(outline(s.img), "prop_bench", (50, 62), footprint=[w, d])


def prop_lamp_post():
    s = Spr(24, 90, 12, 84, 0.3, 0.3)
    s.ellipse(12, 83, 6, 3, rgba("2a2420"))
    s.rect(10, 20, 3, 63, rgba("3a3430"))
    s.rect(10, 20, 1, 63, rgba("5a524a"))
    s.rect(6, 4, 11, 2, rgba("3a3430"))
    s.rect(7, 6, 9, 11, rgba("f7c860"))
    s.rect(9, 8, 5, 7, rgba("fff0b8"))
    s.rect(11, 6, 1, 11, rgba("3a3430"))
    s.rect(6, 17, 11, 3, rgba("3a3430"))
    save(outline(s.img), "prop_lamp_post", (12, 84), footprint=[0.3, 0.3], light=[12, 12])


def prop_reeds():
    s = Spr(30, 40, 15, 36, 0.4, 0.4)
    r = np.random.default_rng(5)
    for i in range(8):
        x = 4 + i * 3 + int(r.integers(0, 2))
        top = int(r.integers(2, 14))
        s.rect(x, top, 1, 36 - top, rgba("5f8a3a"))
        if i % 2 == 0:
            s.rect(x, top, 2, 6, rgba("7a4e2d"))
    save(outline(s.img, rgba("2a3a1e")), "prop_reeds", (15, 36), footprint=[0, 0])


def prop_rock():
    s = Spr(40, 30, 20, 24, 0.5, 0.5)
    s.ellipse(20, 16, 14, 9, rgba("8a8478"))
    s.ellipse(17, 13, 9, 5, rgba("a8a294"))
    s.ellipse(26, 20, 6, 3, rgba("6a655c"))
    save(outline(s.img), "prop_rock", (20, 24), footprint=[0.5, 0.5])



# ------------------------------------------------------------------ flex chairs
# Sit-anywhere chairs. All face SE (sitter faces down-right); the game mirrors
# them for SW. Anchor = front corner of the footprint, like props.

def chair_throne():
    w = d = 0.85
    s = Spr(90, 130, 45, 118, w, d)
    gold, gold_dk, red, red_dk = "e0b04a", "a8782a", "a3202f", "6e1420"
    # dais
    s.box(0, 0, w, d, 0, 5, "5a4a6a", top_k=0.2)
    s.dr.line([s.P(0, d, 5), s.P(w, d, 5), s.P(w, 0, 5)], fill=rgba(gold), width=1)
    # lion-paw legs
    for (x, y) in ((0.12, 0.12), (w - 0.2, 0.12), (0.12, d - 0.2), (w - 0.2, d - 0.2)):
        s.box(x, y, x + 0.08, y + 0.08, 5, 14, gold, edges=False)
    # seat with skirt
    s.box(0.06, 0.06, w - 0.04, d - 0.04, 14, 22, red)
    s.dr.line([s.P(0.06, d - 0.04, 14), s.P(w - 0.04, d - 0.04, 14)], fill=rgba(gold), width=1)
    s.dr.line([s.P(w - 0.04, d - 0.04, 14), s.P(w - 0.04, 0.06, 14)], fill=rgba(gold_dk), width=1)
    # tall back (against gx = 0), gold frame with a velvet panel on its +gx face
    s.box(0.0, 0.04, 0.16, d - 0.02, 22, 84, gold, right_k=-0.2)
    s.poly([s.P(0.16, 0.14, 28), s.P(0.16, d - 0.12, 28), s.P(0.16, d - 0.12, 78), s.P(0.16, 0.14, 78)], shade(red, -0.05))
    s.poly([s.P(0.16, 0.22, 34), s.P(0.16, d - 0.2, 34), s.P(0.16, d - 0.2, 72), s.P(0.16, 0.22, 72)], shade(red, 0.08))
    # tufted buttons
    for zz in (44, 56, 66):
        for yy in (0.32, 0.5, 0.66):
            x_, y_ = s.P(0.16, yy, zz)
            s.rect(x_, y_, 1, 1, rgba(gold))
    # crown crest on top of the back
    cy0 = 84
    base_l, base_r = 0.06, d - 0.06
    pts = [s.P(0.08, base_l, cy0), s.P(0.08, base_l, cy0 + 14), s.P(0.08, 0.2, cy0 + 8),
           s.P(0.08, 0.3, cy0 + 20), s.P(0.08, 0.4, cy0 + 9), s.P(0.08, d / 2, cy0 + 24),
           s.P(0.08, d - 0.4, cy0 + 9), s.P(0.08, d - 0.3, cy0 + 20), s.P(0.08, d - 0.2, cy0 + 8),
           s.P(0.08, base_r, cy0 + 14), s.P(0.08, base_r, cy0)]
    s.poly(pts, rgba(gold))
    s.dr.line(pts, fill=rgba("fff0a8"), width=1)
    for (yy, zz, c) in ((0.3, 20, "4fa8f0"), (d / 2, 24, "ff3b5c"), (d - 0.3, 20, "4fa8f0")):
        x_, y_ = s.P(0.08, yy, cy0 + zz)
        s.ellipse(x_, y_, 2, 2, rgba(c))
    x_, y_ = s.P(0.08, d / 2, cy0 + 6)
    s.ellipse(x_, y_, 3, 2, rgba("ff3b5c"))
    # armrests
    for (y0, y1) in ((0.04, 0.16), (d - 0.14, d - 0.02)):
        s.box(0.16, y0, w - 0.06, y1, 22, 34, gold)
        s.box(0.16, y0, w - 0.06, y1, 34, 37, red)
        x_, y_ = s.P(w - 0.06, (y0 + y1) / 2, 32)
        s.ellipse(x_, y_, 3, 3, rgba(gold))
    save(outline(s.img), "chair_throne", (45, 118), footprint=[w, d], light=[45, 20])


def chair_crescent():
    """Crescent Dream Swing: a sleepy crescent moon floats overhead, a rope swing hangs
    from its tips, and a nebula cloud drifts underneath. Three layers so the game can
    sway the swing and animate effects."""
    # moon (pivot = point between the tips, where the ropes hang from)
    m = Image.new("RGBA", (70, 64), (0, 0, 0, 0))
    a = np.array(m).astype(float)
    y, x = np.mgrid[0:64, 0:70].astype(float)
    cx, cy, R = 35, 30, 24
    outer = (x - cx) ** 2 + (y - cy) ** 2 < R * R
    inner = (x - cx) ** 2 + (y - cy + 13) ** 2 < (R - 3) ** 2
    moon = outer & ~inner
    col = mix(hexc("fff6c8"), hexc("f2c24a"), np.clip((y - 10) / 44, 0, 1))
    a[moon, :3] = col[moon]
    a[moon, 3] = 255
    rim = moon & ((x - cx) ** 2 + (y - cy) ** 2 > (R - 3) ** 2)
    a[rim, :3] = hexc("e0a030")
    halo = ~moon & ((x - cx) ** 2 + (y - cy) ** 2 < (R + 6) ** 2) & ~inner
    a[halo, :3] = hexc("ffe9a0")
    a[halo, 3] = np.maximum(a[halo, 3], 70)
    im = Image.fromarray(a.astype(np.uint8))
    dr = ImageDraw.Draw(im)
    # sleepy face on the lower curve
    dr.arc([28, 40, 34, 45], 0, 180, fill=rgba("8a5a20"))
    dr.arc([38, 40, 44, 45], 0, 180, fill=rgba("8a5a20"))
    dr.point([(30, 48), (42, 48)], fill=rgba("f2a07a"))
    dr.point([(35, 50), (36, 50)], fill=rgba("8a5a20"))
    # nightcap on one tip
    dr.polygon([(9, 18), (20, 8), (4, 2)], fill=rgba("4a3a9a"))
    dr.ellipse([1, 0, 6, 5], fill=rgba("ffffff"))
    im = outline(im, rgba("3a2a1a"))
    save(im, "chair_crescent_moon", (35, 50))   # anchor = where the ropes hang from
    # swing: ropes from the pivot down to a plank seat (pivot at top centre)
    L = 62
    sw = Image.new("RGBA", (44, L + 14), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(sw)
    d2.line([(8, 0), (6, L)], fill=rgba("d8c49a"), width=1)
    d2.line([(36, 0), (38, L)], fill=rgba("d8c49a"), width=1)
    for yy in range(4, L, 6):
        d2.point([(8 - yy * 2 / L, yy), (36 + yy * 2 / L, yy)], fill=rgba("a8946a"))
    d2.rectangle([2, L, 41, L + 4], fill=rgba("b48cff"))
    d2.rectangle([2, L, 41, L], fill=rgba("e0d0ff"))
    d2.rectangle([2, L + 4, 41, L + 5], fill=rgba("6a4aa8"))
    for i in range(5):
        d2.point([(6 + i * 8, L + 2)], fill=rgba("fff6c8"))
    sw = outline(sw)
    save(sw, "chair_crescent_swing", (22, 0), seat=[22, L])
    # nebula cloud at the floor
    c = Image.new("RGBA", (80, 34), (0, 0, 0, 0))
    d3 = ImageDraw.Draw(c)
    puffs = [(20, 20, 14, 9), (40, 16, 18, 11), (60, 20, 14, 9), (32, 24, 14, 7), (50, 24, 14, 7)]
    for (px, py, rx, ry) in puffs:
        d3.ellipse([px - rx, py - ry, px + rx, py + ry], fill=rgba("7a5ac8"))
    for (px, py, rx, ry) in puffs:
        d3.ellipse([px - rx + 2, py - ry, px + rx - 3, py + ry - 4], fill=rgba("b48cff"))
    for (px, py, rx, ry) in puffs[:3]:
        d3.ellipse([px - rx * 0.5, py - ry + 1, px + rx * 0.2, py - ry * 0.2], fill=rgba("ffd0f6"))
    r = np.random.default_rng(12)
    for _ in range(8):
        px, py = int(r.integers(10, 70)), int(r.integers(8, 28))
        d3.point([(px, py)], fill=rgba("ffffff"))
    c = outline(c, rgba("2a1a4a"))
    save(c, "chair_crescent_cloud", (40, 30), footprint=[0.8, 0.8])



# ------------------------------------------------------------------ Social Nexus

def bg_day():
    w, h = 512, 512
    y, x = np.mgrid[0:h, 0:w].astype(float)
    a = blank(w, h)
    t = y / h
    a[:, :, :3] = mix(hexc("5a9ae0"), hexc("cfe8ff"), t)
    a[:, :, 3] = 255
    r = np.random.default_rng(9)
    for _ in range(14):
        cx, cy = r.uniform(0, w), r.uniform(h * 0.3, h)
        for k in range(5):
            px, py = cx + r.uniform(-30, 30), cy + r.uniform(-6, 6)
            rx, ry = r.uniform(18, 36), r.uniform(8, 14)
            m = (((x - px) / rx) ** 2 + ((y - py) / ry) ** 2) < 1
            a[m, :3] = mix(a[m, :3], hexc("ffffff"), 0.75)
    save(to_img(a), "bg_day")


# Portal footprints (back corner, grid) in the Nexus. nexus.gd reads these from
# meta.json so art and gameplay stay in sync.
NEXUS_PORTALS = {
    "home": [2.4, 9.6],
    "t1": [4.6, 3.2],
    "t2": [8.4, 1.4],
    "t3": [12.4, 2.4],
}
PORTAL_FP = (1.3, 0.45)


def nexus_plaza():
    W, H, WALL, PAD, BELOW = 18, 18, 10, 6, 90
    cw, ch, ox, oy, sx, sy, gx, gy = room_grid(W, H, WALL, PAD, BELOW)
    a = blank(cw, ch)
    cx, cy, R = 9.0, 9.0, 8.6
    dx, dy = gx - cx, gy - cy
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    isl = r < R
    META["rooms"]["nexus"] = {"origin": [ox, oy], "size": [W, H], "center": [cx, cy], "radius": R,
                              "portals": NEXUS_PORTALS, "stall": [12.2, 10.9], "merchant": [13.0, 10.35]}
    # radial stone rings
    ring = np.floor(r / 0.6)
    circ = np.maximum(1, np.floor(2 * math.pi * (ring + 0.5) * 0.6 / 0.7))
    seg = np.floor((ang + math.pi) / (2 * math.pi) * circ + ring * 0.37)
    base = mix(hexc("cfc4ae"), hexc("e6dcc6"), h2(ring, seg, 1.0))
    base = np.where((ring % 4 == 3)[..., None], mix(hexc("b8ac94"), hexc("c8bca4"), h2(ring, seg, 2.0)), base)
    fr = r / 0.6 - ring
    fs = (ang + math.pi) / (2 * math.pi) * circ + ring * 0.37 - seg
    grout = (fr < 0.08) | (fs < 0.06)
    col = np.where(grout[..., None], hexc("968a74"), base)
    # compass inlay around the fountain
    inlay = (r > 1.4) & (r < 2.6)
    star = np.abs(np.cos(ang * 4)) ** 8 > (r - 1.4) / 1.2
    col = np.where((inlay & star)[..., None], hexc("d4a24c"), col)
    col = np.where(((r > 2.55) & (r < 2.7))[..., None], hexc("4f7fc0"), col)
    col = np.where(((r > 1.32) & (r < 1.42))[..., None], hexc("4f7fc0"), col)
    # four spokes of blue tile pointing at the portals and home
    for pg in NEXUS_PORTALS.values():
        px, py = pg[0] + PORTAL_FP[0] / 2, pg[1] + PORTAL_FP[1] + 0.3
        sa = math.atan2(py - cy, px - cx)
        da = np.abs(np.angle(np.exp(1j * (ang - sa))))
        spoke = (da * r < 0.35) & (r > 2.7) & (r < 6.8)
        col = np.where(spoke[..., None], mix(hexc("6f9fd8"), hexc("8fb8e8"), h2(ring, seg, 3.0)), col)
    # grass rim with flowers
    grass = r > 7.3
    gcol = np.where((h2(np.floor(gx * 10), np.floor(gy * 10), 4.0) < 0.3)[..., None], hexc("4d833b"), hexc("5f9a48"))
    fl = h2(np.floor(gx * 6), np.floor(gy * 6), 5.0) > 0.96
    gcol = np.where(fl[..., None], np.array([hexc("f4e27a"), hexc("e98bb0"), hexc("b48cff")])[(h2(np.floor(gx * 6), np.floor(gy * 6), 6.0) * 3).astype(int) % 3], gcol)
    col = np.where(grass[..., None], gcol, col)
    col = np.where(((r > 7.2) & (r < 7.32))[..., None], hexc("8a7e68"), col)
    a[isl, :3] = col[isl]
    a[isl, 3] = 255

    def cliff(k):
        if k < 3:
            return hexc("6b8a3a")
        return mix(hexc("9a8a70"), hexc("4a4060"), min(1.0, k / 80)) * (1 + 0.07 * math.sin(k * 0.5))
    slab(a, isl, 80, cliff)
    save(to_img(a), "room_nexus")


def prop_fountain():
    w = d = 2.2
    frames = []
    for f in range(3):
        s = Spr(150, 130, 75, 112, w, d)
        c0 = s.P(w / 2, d / 2, 0)
        rx, ry = 1.0 * 45.25, 1.0 * 22.6
        # basin wall
        s.ellipse(c0[0], c0[1], rx, ry, rgba("8a8070"))
        s.rect(int(c0[0] - rx), int(c0[1] - 14), int(rx * 2) + 1, 14, rgba("a49a86"))
        s.ellipse(c0[0], c0[1] - 14, rx, ry, rgba("c8bea8"))
        s.ellipse(c0[0], c0[1] - 14, rx - 4, ry - 2, rgba("a49a86"))
        # water
        s.ellipse(c0[0], c0[1] - 12, rx - 6, ry - 4, rgba("4fa0d0"))
        rr = np.random.default_rng(30 + f)
        for _ in range(14):
            ang = rr.uniform(0, 2 * math.pi)
            rad = rr.uniform(0.2, 0.85)
            px, py = c0[0] + math.cos(ang) * (rx - 8) * rad, c0[1] - 12 + math.sin(ang) * (ry - 5) * rad
            s.rect(int(px), int(py), int(rr.integers(2, 5)), 1, rgba("c8f0ff"))
        # pillar and bowl
        s.rect(c0[0] - 4, c0[1] - 46, 8, 34, rgba("b8ae98"))
        s.rect(c0[0] - 4, c0[1] - 46, 2, 34, rgba("d4cab4"))
        s.ellipse(c0[0], c0[1] - 46, 14, 6, rgba("c8bea8"))
        s.ellipse(c0[0], c0[1] - 47, 11, 4, rgba("4fa0d0"))
        s.rect(c0[0] - 1, c0[1] - 62, 3, 15, rgba("e0f6ff"))
        # spray arcs
        for side in (-1, 1):
            for i in range(9):
                t = (i + f * 0.33) / 9
                px = c0[0] + side * (6 + t * 26)
                py = c0[1] - 62 + (t * 2.2 - 0.4) ** 2 * 18 + t * 30
                s.rect(int(px), int(py), 2, 2, rgba("d8f4ff"))
        im = outline(s.img)
        frames.append(im)
        save(im, "prop_fountain_%d" % f, (75, 112), footprint=[w, d])


def prop_stall():
    w, d = 2.2, 0.9
    s = Spr(170, 140, 80, 126, w, d)
    wood, dk = "8a5a35", "5c3a22"
    # back posts
    for x in (0.05, w - 0.12):
        s.box(x, 0.02, x + 0.07, 0.09, 0, 74, dk, edges=False)
    # counter
    s.box(0, 0.35, w, d, 0, 26, wood)
    for i in range(6):
        x0 = 0.1 + i * 0.35
        s.dr.line([s.P(x0, d, 2), s.P(x0, d, 24)], fill=shade(wood, -0.25))
    s.box(0, 0.33, w, d + 0.02, 26, 29, "a8744a")
    # crates of fish on ice
    for (x0, c) in ((0.15, "8fd0e8"), (0.8, "8fd0e8"), (1.45, "c8b088")):
        s.box(x0, 0.45, x0 + 0.55, 0.85, 29, 35, "b07a48")
        s.poly([s.P(x0 + 0.04, 0.49, 35), s.P(x0 + 0.51, 0.49, 35), s.P(x0 + 0.51, 0.81, 35), s.P(x0 + 0.04, 0.81, 35)], rgba(c))
    for (gxp, gyp, cc) in ((0.3, 0.6, "4f7fa8"), (0.45, 0.7, "e0b84a"), (0.95, 0.6, "6f9a5a"), (1.1, 0.7, "a8b5b0"), (1.65, 0.62, "d4a24c")):
        x_, y_ = s.P(gxp, gyp, 36)
        s.ellipse(x_, y_, 5, 2, rgba(cc))
        s.rect(x_ - 7, y_ - 1, 2, 3, rgba(cc))
    # front posts
    for x in (0.02, w - 0.09):
        s.box(x, d - 0.08, x + 0.07, d - 0.01, 0, 62, dk, edges=False)
    # striped awning sloping toward the customer
    n = 8
    for i in range(n):
        x0, x1 = i * w / n, (i + 1) * w / n
        c = "c8463c" if i % 2 == 0 else "f2e6c8"
        s.poly([s.P(x0, -0.08, 76), s.P(x1, -0.08, 76), s.P(x1, d + 0.12, 60), s.P(x0, d + 0.12, 60)], rgba(c))
        mx, my = s.P((x0 + x1) / 2, d + 0.12, 60)
        s.dr.polygon([s.P(x0, d + 0.12, 60), s.P(x1, d + 0.12, 60), (mx, my + 5)], fill=rgba(c))
    # hanging sign
    sx_, sy_ = s.P(w / 2, d + 0.1, 52)
    s.rect(sx_ - 46, sy_ - 2, 92, 13, rgba("3a2416"))
    s.rect(sx_ - 45, sy_ - 1, 90, 11, rgba("e8d4a8"))
    txt = render_text("SELL & SALVAGE", 1)
    for yy in range(txt.shape[0]):
        for xx in range(txt.shape[1]):
            if txt[yy, xx]:
                px, py = sx_ - txt.shape[1] // 2 + xx + 1, sy_ + yy - 2
                if sx_ - 45 <= px < sx_ + 45 and sy_ - 1 <= py < sy_ + 10:
                    s.img.putpixel((px, py), rgba("5c2a1a"))
    save(outline(s.img), "prop_stall", (80, 126), footprint=[w, d])


def npc_merchant():
    global HAIR, HAIR_HI, TOP, TOP_SH, TOP_HI, SKIN, SKIN_SH, PANTS, PANTS_SH
    saved = (HAIR, HAIR_HI, TOP, TOP_SH, TOP_HI, SKIN, SKIN_SH, PANTS, PANTS_SH)
    HAIR, HAIR_HI = rgba("e8e0d0"), rgba("ffffff")
    TOP, TOP_SH, TOP_HI = rgba("6a3a8a"), rgba("4a2a6a"), rgba("8a5aaa")
    SKIN, SKIN_SH = rgba("b07a52"), rgba("8a5a3a")
    PANTS, PANTS_SH = rgba("3a3a4a"), rgba("2a2a3a")
    im = avatar("front", 0)
    d = ImageDraw.Draw(im)
    d.rectangle([15, 29, 26, 42], fill=rgba("e8d4a8"))       # apron
    d.rectangle([15, 29, 26, 29], fill=rgba("c8b088"))
    d.rectangle([19, 21, 28, 25], fill=rgba("e8e0d0"))       # beard
    d.rectangle([20, 26, 26, 27], fill=rgba("e8e0d0"))
    d.rectangle([6, 1, 33, 3], fill=rgba("4a2a6a"))          # wide-brim hat
    d.rectangle([11, -4, 28, 1], fill=rgba("6a3a8a"))
    d.rectangle([11, 0, 28, 0], fill=rgba("d4a24c"))
    im = outline(im)
    HAIR, HAIR_HI, TOP, TOP_SH, TOP_HI, SKIN, SKIN_SH, PANTS, PANTS_SH = saved
    save(im, "npc_merchant", (20, 61), footprint=[0.4, 0.4])


# ------------------------------------------------------------------ stations

def station_quantum():
    w, d = 1.5, 1.0
    for f in range(4):
        s = Spr(130, 140, 62, 126, w, d)
        steel = "5a6478"
        s.box(0, 0, w, d, 0, 6, "2e3040")
        s.box(0.05, 0.08, w - 0.05, d - 0.05, 6, 46, steel)
        # front (lit, +gy) face: screen + dial
        fy = d - 0.05
        s.poly([s.P(0.18, fy, 18), s.P(0.78, fy, 18), s.P(0.78, fy, 38), s.P(0.18, fy, 38)], rgba("0f1a2a"))
        for i in range(4):
            hgt = [8, 12, 6, 15][(i + f) % 4]
            x0 = 0.25 + i * 0.13
            s.poly([s.P(x0, fy, 21), s.P(x0 + 0.08, fy, 21), s.P(x0 + 0.08, fy, 21 + hgt), s.P(x0, fy, 21 + hgt)], rgba("4fe8d8"))
        dx_, dy_ = s.P(1.1, fy, 28)
        s.ellipse(dx_, dy_, 7, 6, rgba("2a2e3a"))
        s.ellipse(dx_, dy_, 5, 4, rgba("e8e0c8"))
        s.dr.line([(dx_, dy_), (dx_ + 3, dy_ - 3)], fill=rgba("c8463c"))
        # coin tray
        s.box(0.95, fy, 1.4, fy + 0.12, 8, 12, "3a3e4e")
        # vents on the shaded (+gx) face
        for z in range(14, 42, 6):
            s.dr.line([s.P(w - 0.05, 0.2, z), s.P(w - 0.05, d - 0.15, z)], fill=shade(steel, -0.5))
        # pipe from tank to the right
        s.box(0.75, 0.4, 1.25, 0.52, 50, 54, "8a92a8")
        s.box(1.15, 0.4, 1.27, 0.52, 46, 64, "8a92a8")
        # antenna with a light
        s.box(1.18, 0.2, 1.24, 0.26, 46, 70, "3a3e4e", edges=False)
        lx, ly = s.P(1.21, 0.23, 72)
        s.ellipse(lx, ly, 3, 3, rgba("ffd84a") if f % 2 == 0 else rgba("c8a030"))
        # glass tank on top
        tc = s.P(0.45, 0.52, 46)
        rx, ry = 15, 7.5
        top = 34
        s.ellipse(tc[0], tc[1], rx, ry, rgba("2e3040"))
        s.rect(tc[0] - rx, tc[1] - top, rx * 2 + 1, top, rgba("3fb8c8"))
        s.rect(tc[0] - rx + 2, tc[1] - top, 5, top, rgba("8ff0f0"))
        s.rect(tc[0] + rx - 4, tc[1] - top, 3, top, rgba("2a8a9a"))
        rr = np.random.default_rng(70)
        for b in range(7):
            bx = tc[0] - rx + 4 + int(rr.integers(0, rx * 2 - 8))
            by = tc[1] - ((int(rr.integers(0, top)) + f * 7) % top)
            s.ellipse(bx, by, 1.5, 1.5, rgba("e0ffff"))
        s.ellipse(tc[0], tc[1] - top, rx, ry, rgba("8ff0f0"))
        s.ellipse(tc[0], tc[1] - top - 3, rx + 1, ry, rgba("8a92a8"))
        s.ellipse(tc[0], tc[1] - top - 4, rx - 3, ry - 2, rgba("aab2c8"))
        im = outline(s.img)
        save(im, "station_quantum_%d" % f, (62, 126), footprint=[w, d], light=[tc[0], tc[1] - 18])



# ------------------------------------------------------------------ Tier 2: Crystal Grotto

def bg_cave():
    w, h = 512, 512
    y, x = np.mgrid[0:h, 0:w].astype(float)
    a = blank(w, h)
    a[:, :, :3] = mix(hexc("0c0a1a"), hexc("1a1230"), y / h)
    n = np.sin(x * 0.03 + np.sin(y * 0.02) * 2) * np.sin(y * 0.025)
    a[:, :, :3] = mix(a[:, :, :3], hexc("1f3048"), np.clip(n, 0, 1) * 0.4)
    a[:, :, 3] = 255
    r = np.random.default_rng(14)
    for _ in range(120):
        sx, sy = r.integers(0, w), r.integers(0, h)
        c = [hexc("4fe8d8"), hexc("b48cff"), hexc("ff6ad5")][int(r.integers(0, 3))]
        a[sy, sx, :3] = c * 0.7
    save(to_img(a), "bg_cave")


GROTTO = {"W": 18, "H": 15, "pond": [9.4, 6.6, 5.4, 3.7], "n": 2.6,
          "piers": [[8.8, 7.9, 1.3, 4.3], [11.9, 5.95, 3.9, 1.3]]}


def grotto_room():
    W, H, WALL, PAD, BELOW = GROTTO["W"], GROTTO["H"], 130, 6, 24
    cw, ch, ox, oy, sx, sy, gx, gy = room_grid(W, H, WALL, PAD, BELOW)
    a = blank(cw, ch)
    pcx, pcy, prx, pry = GROTTO["pond"]
    n = GROTTO["n"]
    pr = (np.abs((gx - pcx) / prx) ** n + np.abs((gy - pcy) / pry) ** n) ** (1 / n)
    pd = (1 - pr) * pry
    floor = (gx >= 0) & (gx < W) & (gy >= 0) & (gy < H)
    water = floor & (pd > 0.3)
    rim = floor & (pd > -0.3) & ~water
    piers = np.zeros_like(floor)
    for (x0, y0, w0, h0) in GROTTO["piers"]:
        piers |= (gx >= x0) & (gx < x0 + w0) & (gy >= y0) & (gy < y0 + h0)
    META["rooms"]["grotto"] = {"origin": [ox, oy], "size": [W, H], "pond": GROTTO["pond"], "n": n, "piers": GROTTO["piers"]}

    # slate flagstones
    fx, fy = gx * 1.6, gy * 1.6
    si = np.floor(fx + (np.floor(fy) % 2) * 0.5)
    sj = np.floor(fy)
    base = mix(hexc("3a3a4e"), hexc("4a4a60"), h2(si, sj, 1.0))
    gr = ((fx + (np.floor(fy) % 2) * 0.5 - si) < 0.06) | ((fy - sj) < 0.07)
    col = np.where(gr[..., None], hexc("22222e"), base)
    col = col + ((h2(np.floor(gx * 20), np.floor(gy * 20), 2.0) - 0.5) * 8)[..., None]
    # glowing moss patches and crystal shards on the floor
    moss = (np.sin(gx * 1.7) * np.sin(gy * 1.3 + 0.7) > 0.78) & (h2(np.floor(gx * 8), np.floor(gy * 8), 3.0) > 0.45)
    col = np.where(moss[..., None], mix(hexc("2f6f6a"), hexc("4fb8a8"), h2(np.floor(gx * 8), np.floor(gy * 8), 4.0)), col)
    shard = h2(np.floor(gx * 7), np.floor(gy * 7), 5.0) > 0.985
    col = np.where(shard[..., None], hexc("8ff0f0"), col)
    # wall contact shadow
    col = col * (1 - np.clip(1 - np.minimum(gx, gy) / 1.6, 0, 1) * 0.4)[..., None]
    # crystal rim around the water
    rcol = mix(hexc("2a2a3a"), hexc("4a4a68"), h2(np.floor(gx * 12), np.floor(gy * 12), 6.0))
    glint = h2(np.floor(gx * 10), np.floor(gy * 10), 7.0) > 0.9
    rcol = np.where(glint[..., None], hexc("b48cff"), rcol)
    col = np.where(rim[..., None], rcol, col)
    # luminous water with caustics
    depth = np.clip((pd - 0.3) / 2.4, 0, 1)
    wcol = mix(hexc("3fd0d8"), hexc("1a3a6a"), depth)
    ca = np.abs(np.sin(gx * 4.1 + np.sin(gy * 3.3) * 1.6) + np.sin(gy * 4.7 + np.sin(gx * 2.9) * 1.4))
    wcol = mix(wcol, hexc("a8fff8"), np.clip(0.25 - ca, 0, 0.25) * 2.4)
    wcol = np.where(((pd > 0.3) & (pd < 0.42))[..., None], hexc("b8fff8"), wcol)
    col = np.where(water[..., None], wcol, col)
    # stone walkways
    pcol = mix(hexc("5a5a72"), hexc("6a6a84"), h2(np.floor(gx * 3), np.floor(gy * 3), 8.0))
    pg = ((gx * 3 - np.floor(gx * 3)) < 0.06) | ((gy * 3 - np.floor(gy * 3)) < 0.06)
    pcol = np.where(pg[..., None], hexc("2e2e40"), pcol)
    col = np.where((piers & floor)[..., None], pcol, col)
    a[floor, :3] = col[floor]
    a[floor, 3] = 255
    slab(a, floor, 18, lambda k: hexc("2a2838") * (1 - k / 40) if k > 2 else hexc("4a4a60"))

    # rock walls with crystal veins
    for side in ("L", "R"):
        if side == "L":
            along = -sx / 32
            okx = (sx <= 0.5) & (along <= H)
        else:
            along = sx / 32
            okx = (sx >= -0.5) & (along <= W)
        v = np.abs(sx) / 2 - sy
        m = okx & (v >= 0) & (v < WALL)
        u = along * 35.8
        strata = np.sin(v * 0.22 + np.sin(u * 0.05) * 2.5)
        c = mix(hexc("2a2838"), hexc("3e3a52"), (strata * 0.5 + 0.5))
        c = c + ((h2(np.floor(u / 3), np.floor(v / 3), 9.0) - 0.5) * 18)[..., None]
        # irregular top edge so the cave doesn't look boxed in
        top = WALL - 10 + np.sin(u * 0.09) * 6 + np.sin(u * 0.23) * 3
        m = m & (v < top)
        vein_line = np.abs(np.sin(u * 0.045 + v * 0.03) * 16 + 58 + np.sin(u * 0.17) * 5 - v) < 1.1
        vein_mask = np.sin(u * 0.031 + 1.3) * np.sin(u * 0.013) > 0.25
        vein = vein_line & vein_mask
        c = np.where(vein[..., None], hexc("4fe8d8"), c)
        # crystal clusters painted on the walls
        for (pa, pv, cc) in ((3.0, 22, "4fe8d8"), (8.0, 40, "b48cff"), (12.8, 20, "ff6ad5"), (16.0, 34, "4fe8d8")):
            if side == "L" and pa > H:
                continue
            for k in range(5):
                cu = pa * 35.8 + (k - 2) * 9
                ch_ = 22 + (k % 2) * 16 - abs(k - 2) * 4
                cr = (np.abs(u - cu) < (6 - (v - pv) / ch_ * 6)) & (v >= pv) & (v < pv + ch_)
                c = np.where(cr[..., None], hexc(cc), c)
                hi = cr & (np.abs(u - cu + 1) < 1)
                c = np.where(hi[..., None], hexc("ffffff"), c)
        c = c * (1.0 if side == "R" else 0.8)
        a[m, :3] = c[m]
        a[m, 3] = 255
    save(to_img(a), "room_grotto")
    for f in range(3):
        o = blank(cw, ch)
        rr = np.random.default_rng(200 + f)
        ys, xs = np.nonzero(water & (pd > 0.6))
        idx = rr.choice(len(xs), size=min(120, len(xs)), replace=False)
        for i in idx:
            x0, y0 = xs[i], ys[i]
            c = [(170, 255, 250), (220, 200, 255), (255, 210, 240)][int(rr.integers(0, 3))]
            o[y0, x0:x0 + int(rr.integers(1, 4)), :3] = c
            o[y0, x0:x0 + int(rr.integers(1, 4)), 3] = 220
        save(to_img(o), "grotto_shimmer_%d" % f)


def prop_crystal(v):
    cols = [("4fe8d8", "2a9a9a", "c8fff8"), ("b48cff", "6a4ab0", "ece0ff"), ("ff6ad5", "a83a90", "ffd8f4")][v]
    s = Spr(60, 80, 30, 72, 0.7, 0.7)
    r = np.random.default_rng(60 + v)
    shards = [(30, 0, 34, 7), (20, -6, 22, 5), (40, 5, 24, 5), (26, 8, 16, 4), (36, -3, 18, 4)]
    s.ellipse(30, 70, 16, 5, rgba("2a2838"))
    for (x, lean, hgt, hw) in shards:
        base_y = 70
        tip = (x + lean * 0.4, base_y - hgt * 1.6)
        s.dr.polygon([(x - hw, base_y), (x + hw, base_y), (tip[0] + 1, tip[1]), (tip[0] - 1, tip[1])], fill=rgba(cols[0]))
        s.dr.polygon([(x, base_y), (x + hw, base_y), (tip[0] + 1, tip[1])], fill=rgba(cols[1]))
        s.dr.line([(x - hw + 2, base_y - 2), (tip[0] - 1, tip[1] + 3)], fill=rgba(cols[2]))
    save(outline(s.img, rgba("1a1428")), "prop_crystal_%d" % v, (30, 72), footprint=[0.7, 0.7], light=[30, 40])


def prop_mushrooms():
    s = Spr(40, 34, 20, 28, 0.4, 0.4)
    for (x, hgt, rr_, c) in ((12, 10, 6, "4fe8d8"), (22, 16, 8, "8ff0f0"), (30, 8, 5, "b48cff")):
        s.rect(x - 1, 28 - hgt, 3, hgt, rgba("d8e0e8"))
        s.ellipse(x, 28 - hgt, rr_, rr_ * 0.55, rgba(c))
        s.ellipse(x - 2, 28 - hgt - 1, rr_ * 0.4, rr_ * 0.25, rgba("ffffff"))
    save(outline(s.img, rgba("1a1428")), "prop_mushrooms", (20, 28), footprint=[0, 0], light=[20, 16])


def prop_stalagmite():
    s = Spr(36, 70, 18, 64, 0.5, 0.5)
    s.dr.polygon([(4, 64), (32, 64), (20, 6), (16, 6)], fill=rgba("4a465e"))
    s.dr.polygon([(18, 64), (32, 64), (20, 6)], fill=rgba("36324a"))
    for y in range(14, 60, 9):
        s.dr.line([(10 + (64 - y) * 0.0, y), (26, y + 2)], fill=rgba("5a5674"))
    save(outline(s.img, rgba("1a1428")), "prop_stalagmite", (18, 64), footprint=[0.5, 0.5])


def prop_crystal_lamp():
    s = Spr(24, 92, 12, 86, 0.3, 0.3)
    s.ellipse(12, 85, 6, 3, rgba("2a2838"))
    s.rect(10, 22, 3, 63, rgba("3a3650"))
    s.rect(10, 22, 1, 63, rgba("5a5674"))
    s.dr.polygon([(12, 2), (18, 12), (12, 24), (6, 12)], fill=rgba("4fe8d8"))
    s.dr.polygon([(12, 2), (18, 12), (12, 24)], fill=rgba("2a9a9a"))
    s.dr.line([(9, 10), (12, 4)], fill=rgba("ffffff"))
    save(outline(s.img, rgba("1a1428")), "prop_crystal_lamp", (12, 86), footprint=[0.3, 0.3], light=[12, 12])



# ------------------------------------------------------------------ Tycoon Floor: Chaos Management Agency

TYCOON_SIZES = [(10, 8), (14, 10), (18, 12)]


def agency_room(idx):
    W, H = TYCOON_SIZES[idx]
    WALL, PAD, BELOW = 120, 6, 18
    cw, ch, ox, oy, sx, sy, gx, gy = room_grid(W, H, WALL, PAD, BELOW)
    a = blank(cw, ch)
    floor = (gx >= 0) & (gx < W) & (gy >= 0) & (gy < H)
    # polished concrete tiles
    ti, tj = np.floor(gx), np.floor(gy)
    base = mix(hexc("5a5e6a"), hexc("666a78"), h2(ti, tj, 1.0))
    base = base + ((h2(np.floor(gx * 16), np.floor(gy * 16), 2.0) - 0.5) * 8)[..., None]
    grout = ((gx - ti) < 0.03) | ((gy - tj) < 0.03)
    col = np.where(grout[..., None], hexc("3e424c"), base)
    # hazard border
    edge = np.minimum(np.minimum(gx, gy), np.minimum(W - gx, H - gy))
    stripe = (np.floor((gx + gy) * 3) % 2 == 0)
    haz = (edge < 0.22) & ~((gx < 1.6) & (gy > H - 2.4))
    col = np.where((haz & stripe)[..., None], hexc("e0b020"), col)
    col = np.where((haz & ~stripe)[..., None], hexc("2a2a30"), col)
    # client walkway from the door, painted lane
    lane = (gy > H - 2.0) & (gy < H - 1.0) & (np.abs((gx * 4) % 1 - 0.5) < 0.18) & (gx > 1.6) & (gx < W - 0.6)
    col = np.where(lane[..., None], hexc("8ab8e8"), col)
    # door mat
    mat = (gx < 1.3) & (gx > 0.1) & (gy > H - 2.2) & (gy < H - 0.6)
    col = np.where(mat[..., None], mix(hexc("2a3a5a"), hexc("344a6e"), (np.floor(gy * 6) % 2)), col)
    col = col * (1 - np.clip(1 - np.minimum(gx, gy) / 1.4, 0, 1) * 0.3)[..., None]
    a[floor, :3] = col[floor]
    a[floor, 3] = 255
    slab(a, floor, 14, lambda k: hexc("2a2c34") * (1 - k / 30) if k > 2 else hexc("8a8e9a"))
    sign = render_text("CHAOS MANAGEMENT AGENCY", 1)
    warn = render_text("! CHAOS !", 1)
    for side in ("L", "R"):
        if side == "L":
            along = -sx / 32
            okx = (sx <= 0.5) & (along <= H)
        else:
            along = sx / 32
            okx = (sx >= -0.5) & (along <= W)
        v = np.abs(sx) / 2 - sy
        m = okx & (v >= 0) & (v < WALL)
        u = along * 35.8
        c = np.zeros(v.shape + (3,))
        c[:] = hexc("3a3e4c")
        pw = 36.0
        pu = u - np.floor(u / pw) * pw
        c = np.where(((pu < 1.2) | (pu > pw - 1.2))[..., None], hexc("2a2e38"), c)
        c = np.where(((v > 40) & (v < 42))[..., None], hexc("5a6070"), c)
        # hazard skirting
        sk = v < 10
        st2 = np.floor((u + v) / 5) % 2 == 0
        c = np.where((sk & st2)[..., None], hexc("e0b020"), c)
        c = np.where((sk & ~st2)[..., None], hexc("2a2a30"), c)
        # top trim with warning lights
        c = np.where((v > WALL - 6)[..., None], hexc("2a2e38"), c)
        lamp = (v > WALL - 5) & (v < WALL - 2) & ((u % 48) < 4)
        c = np.where(lamp[..., None], hexc("ff8a3a"), c)
        if side == "R":
            # containment windows showing swirling chaos
            for wc in [x * 4.2 + 2.6 for x in range(int(W / 4.2))]:
                if wc + 1.4 > W:
                    continue
                win = (np.abs(along - wc) < 1.3) & (v > 44) & (v < 88)
                fr = win & ((np.abs(along - wc) > 1.18) | (v < 47) | (v > 85))
                sw = np.sin(along * 7 + v * 0.2) * np.cos(v * 0.11 - along * 3)
                cc = mix(hexc("1a0e30"), hexc("7b4fd0"), np.clip(sw, 0, 1))
                cc = mix(cc, hexc("e04ab0"), np.clip(-sw - 0.4, 0, 1))
                c = np.where(win[..., None], cc, c)
                c = np.where(fr[..., None], hexc("8a92a8"), c)
            # agency sign
            su0 = 0.9 * 35.8
            uu = (u - su0).astype(int)
            vv = (110 - v).astype(int)
            ok = (uu >= 0) & (uu < sign.shape[1]) & (vv >= 0) & (vv < sign.shape[0])
            hit = np.zeros_like(ok)
            hit[ok] = sign[vv[ok], uu[ok]]
            plate = (u > su0 - 4) & (u < su0 + sign.shape[1] + 4) & (v > 97) & (v < 112)
            c = np.where(plate[..., None], hexc("1e2230"), c)
            c = np.where((hit & plate)[..., None], hexc("ffc84a"), c)
        else:
            # monitors with waveforms
            for mc in (2.0, 4.6):
                if mc + 1.2 > H - 2.6:
                    continue
                mon = (np.abs(along - mc) < 1.0) & (v > 56) & (v < 86)
                fr = mon & ((np.abs(along - mc) > 0.9) | (v < 59) | (v > 83))
                wave = np.abs(v - (71 + np.sin(along * 14 + mc) * 6)) < 1.2
                cc = np.where(wave[..., None], hexc("4fe8d8"), hexc("0f1a2a"))
                c = np.where(mon[..., None], cc, c)
                c = np.where(fr[..., None], hexc("1e2230"), c)
            # warning sign
            su0 = (H - 4.4) * 35.8 if H > 8 else 6.0 * 35.8
            uu = (su0 + warn.shape[1] - u).astype(int)
            vv = (90 - v).astype(int)
            ok = (uu >= 0) & (uu < warn.shape[1]) & (vv >= 0) & (vv < warn.shape[0])
            hit = np.zeros_like(ok)
            hit[ok] = warn[vv[ok], uu[ok]]
            plate = (u > su0 - 3) & (u < su0 + warn.shape[1] + 3) & (v > 78) & (v < 92)
            c = np.where(plate[..., None], hexc("e0b020"), c)
            c = np.where((hit & plate)[..., None], hexc("1e1520"), c)
            # the client door near the front of the left wall
            door = (along > H - 2.3) & (along < H - 0.7) & (v < 70)
            dfr = door & ((along < H - 2.2) | (along > H - 0.8) | (v > 66))
            dc = mix(hexc("5a7aa8"), hexc("8ab8e8"), np.clip((v - 10) / 60, 0, 1))
            c = np.where(door[..., None], dc, c)
            c = np.where((door & (np.abs(along - (H - 1.5)) < 0.03))[..., None], hexc("2a2e38"), c)
            c = np.where(dfr[..., None], hexc("8a92a8"), c)
            exit_sign = (along > H - 1.9) & (along < H - 1.1) & (v > 73) & (v < 79)
            c = np.where(exit_sign[..., None], hexc("4fe86a"), c)
        c = c * (1.0 if side == "R" else 0.82)
        a[m, :3] = c[m]
        a[m, 3] = 255
    corner = (np.abs(sx) < 1) & (sy < 0) & (sy > -WALL)
    a[corner, :3] = hexc("1e2230")
    save(to_img(a), "room_agency_%d" % idx)
    META["rooms"]["agency_%d" % idx] = {"origin": [ox, oy], "size": [W, H], "door": [0.5, H - 1.5]}


def station_reception():
    w, d = 1.6, 0.8
    for f in range(4):
        s = Spr(130, 110, 62, 98, w, d)
        s.box(0, 0.2, w, d, 0, 24, "3e4a5e")
        s.box(0, 0.18, w, d + 0.02, 24, 27, "c8ccd8")
        s.poly([s.P(0.1, d + 0.02, 4), s.P(w - 0.1, d + 0.02, 4), s.P(w - 0.1, d + 0.02, 20), s.P(0.1, d + 0.02, 20)], rgba("2e3848"))
        # INTAKE stripe on the front
        x0, y0 = s.P(0.3, d + 0.02, 15)
        txt = render_text("INTAKE", 1)
        for yy in range(txt.shape[0]):
            for xx in range(txt.shape[1]):
                if txt[yy, xx]:
                    s.img.putpixel((x0 + xx + int(xx * 0.0), y0 + yy - 6 + xx // 2), rgba("ffc84a"))
        # monitor
        s.box(0.55, 0.3, 0.95, 0.38, 27, 46, "1e2230")
        mx, my = s.P(0.75, 0.38, 37)
        s.rect(mx - 9, my - 6, 16, 10, rgba("4fe8d8") if f != 3 else rgba("8ff0f0"))
        for i in range(3):
            s.rect(mx - 7, my - 4 + i * 3, 4 + ((i + f) % 3) * 3, 1, rgba("0f1a2a"))
        # paper stacks
        for (px, h) in ((0.2, 6 + f % 2), (1.25, 9), (1.4, 4)):
            s.box(px, 0.3, px + 0.18, 0.52, 27, 27 + h, "f2f0ea", top_k=0.0)
        # ticket dispenser
        s.box(1.0, 0.25, 1.15, 0.38, 27, 38, "c8463c")
        im = outline(s.img)
        save(im, "station_reception_%d" % f, (62, 98), footprint=[w, d], light=[62 - 12, 98 - 52])


def station_slime():
    w, d = 1.2, 1.2
    for f in range(4):
        s = Spr(110, 150, 54, 138, w, d)
        s.box(0, 0, w, d, 0, 10, "3a3e4e")
        for i in range(0, 12, 2):
            x_, y_ = s.P(w, i / 10.0, 4)
            s.rect(x_ - 1, y_ - 3, 2, 3, rgba("e0b020"))
        c0 = s.P(w / 2, d / 2, 10)
        rx, ry = 34, 17
        top = 70
        level = top - 18 + int(2 * math.sin(f * math.pi / 2))
        s.ellipse(c0[0], c0[1], rx, ry, rgba("2e3040"))
        # slime body
        s.rect(c0[0] - rx + 3, c0[1] - level, (rx - 3) * 2 + 1, level, rgba("4fc84a"))
        s.ellipse(c0[0], c0[1] - level, rx - 3, ry - 2, rgba("8fe878"))
        s.rect(c0[0] - rx + 6, c0[1] - level, 6, level, rgba("7fe06a"))
        rr = np.random.default_rng(80)
        for b in range(9):
            bx = c0[0] - rx + 8 + int(rr.integers(0, rx * 2 - 16))
            by = c0[1] - ((int(rr.integers(4, level)) + f * 6) % level)
            s.ellipse(bx, by, 2, 2, rgba("c8ffb0"))
        # glass highlight and rim
        s.rect(c0[0] + rx - 10, c0[1] - top, 3, top - 4, rgba("e0fff0"))
        s.ellipse(c0[0], c0[1] - top, rx, ry, rgba("8a92a8"))
        s.ellipse(c0[0], c0[1] - top - 2, rx - 4, ry - 3, rgba("aab2c8"))
        # pipe and warning label
        s.box(0.95, 0.1, 1.08, 0.24, 10, 96, "8a92a8", edges=False)
        x_, y_ = s.P(w / 2, d, 30)
        s.rect(x_ - 9, y_ - 5, 18, 8, rgba("e0b020"))
        s.rect(x_ - 2, y_ - 3, 3, 3, rgba("1e1520"))
        im = outline(s.img)
        save(im, "station_slime_%d" % f, (54, 138), footprint=[w, d], light=[54, 138 - 60])


def station_pylon():
    w = d = 0.6
    for f in range(4):
        s = Spr(60, 120, 30, 110, w, d)
        s.box(0, 0, w, d, 0, 8, "3a3e4e")
        s.box(0.2, 0.2, 0.4, 0.4, 8, 80, "5a6478")
        x_, y_ = s.P(0.3, 0.3, 84)
        s.ellipse(x_, y_ - 2, 6, 6, rgba("b48cff"))
        s.ellipse(x_, y_ - 3, 3, 3, rgba("f0e8ff"))
        for k in range(3):
            z = 26 + k * 18 + (f * 4) % 18
            cx_, cy_ = s.P(0.3, 0.3, z)
            s.dr.ellipse([cx_ - 18, cy_ - 7, cx_ + 18, cy_ + 7], outline=rgba("8a6ad8"), width=2)
        im = outline(s.img)
        save(im, "station_pylon_%d" % f, (30, 110), footprint=[w, d], light=[30, 26])


CLIENT_PALETTES = [
    # hair, hair_hi, top, top_sh, top_hi, skin, skin_sh, pants, pants_sh
    ("2a1a10", "4a3020", "c8463c", "9a2a24", "e86a5a", "f0c8a0", "d0a07a", "3a3a4a", "2a2a3a"),
    ("e8c860", "fff0a0", "4f8a5a", "3a6a44", "6fae7a", "e3b08a", "c48c62", "4a3a2a", "3a2a1a"),
    ("8a3a8a", "aa5aaa", "e0b020", "b08818", "f8d860", "8a5a3a", "6a3a22", "2a2e44", "1e2234"),
    ("3a3a3a", "5a5a5a", "f2f0ea", "c8c4b8", "ffffff", "c48c62", "a06a44", "5a3a6a", "4a2a5a"),
]


def clients():
    global HAIR, HAIR_HI, TOP, TOP_SH, TOP_HI, SKIN, SKIN_SH, PANTS, PANTS_SH
    saved = (HAIR, HAIR_HI, TOP, TOP_SH, TOP_HI, SKIN, SKIN_SH, PANTS, PANTS_SH)
    for i, pal in enumerate(CLIENT_PALETTES):
        HAIR, HAIR_HI, TOP, TOP_SH, TOP_HI, SKIN, SKIN_SH, PANTS, PANTS_SH = [rgba(c) for c in pal]
        for view in ("front", "back"):
            for f in range(3):
                save(avatar(view, f), "client_%d_%s_%d" % (i, view, f), (20, 61))
    HAIR, HAIR_HI, TOP, TOP_SH, TOP_HI, SKIN, SKIN_SH, PANTS, PANTS_SH = saved


# ------------------------------------------------------------------ avatar

SKIN, SKIN_SH = rgba("e3b08a"), rgba("c48c62")
HAIR, HAIR_HI = rgba("4a3326"), rgba("6a4a36")
TOP, TOP_SH, TOP_HI = rgba("3e7c8c"), rgba("2e5e6c"), rgba("5fa0b0")
PANTS, PANTS_SH = rgba("3a3550"), rgba("2a2640")
SHOE, SOLE = rgba("2a1f1a"), rgba("e8e0d0")
EYE = rgba("1e1520")


def avatar(view, frame):
    """view: 'front' (3/4 facing down-right) or 'back' (3/4 facing up-right).
    frame: 0 stand, 1 walk A, 2 walk B, 3 sit. Canvas 40x64, feet at (20, 61)."""
    im = Image.new("RGBA", (40, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def R(x, y, w, h, c):
        if w > 0 and h > 0:
            d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)

    sit = frame == 3
    dy = 6 if sit else 0
    bob = 1 if frame in (1, 2) else 0
    by = dy - bob
    # legs
    if sit:
        R(14, 44, 6, 6, PANTS_SH)
        R(21, 44, 7, 6, PANTS)
        R(15, 50, 5, 6, PANTS_SH)
        R(22, 50, 5, 6, PANTS)
        R(14, 56, 7, 3, SHOE); R(21, 56, 8, 3, SHOE)
        R(14, 58, 7, 1, SOLE); R(21, 58, 8, 1, SOLE)
    else:
        la = {0: 0, 1: -2, 2: 2}[frame]
        ra = -la
        far, near = (14, PANTS_SH), (21, PANTS)
        if view == "back":
            far, near = (21, PANTS_SH), (14, PANTS)
        R(far[0], 41 - bob, 6, 15 + min(0, la) , far[1])
        R(near[0], 41 - bob, 6, 15 + min(0, ra), near[1])
        R(far[0] - 1 + (1 if view == "front" else 0), 56 + min(0, la), 8, 4, SHOE)
        R(near[0] - 1 + (1 if view == "front" else 0), 56 + min(0, ra), 8, 4, SHOE)
        R(far[0] - 1 + (1 if view == "front" else 0), 59 + min(0, la), 8, 1, SOLE)
        R(near[0] - 1 + (1 if view == "front" else 0), 59 + min(0, ra), 8, 1, SOLE)
    # torso (hoodie)
    R(12, 24 + by, 17, 18, TOP)
    if view == "front":
        R(12, 24 + by, 4, 18, TOP_SH)
        R(18, 25 + by, 6, 2, SKIN)
        R(17, 24 + by, 1, 3, TOP_HI); R(24, 24 + by, 1, 3, TOP_HI)
        R(20, 30 + by, 1, 8, TOP_SH)
        R(16, 34 + by, 9, 4, TOP_SH)
        R(17, 34 + by, 7, 1, TOP_HI)
    else:
        R(24, 24 + by, 5, 18, TOP_SH)
        R(14, 24 + by, 10, 5, TOP_HI)
    R(12, 40 + by, 17, 2, PANTS_SH)
    # arms
    swing = {0: 0, 1: 2, 2: -2, 3: 0}[frame]
    if view == "front":
        R(9, 25 + by + max(0, -swing), 3, 11, TOP_SH); R(9, 36 + by + max(0, -swing), 3, 3, SKIN_SH)
        R(28, 25 + by + max(0, swing), 4, 11, TOP); R(28, 36 + by + max(0, swing), 4, 3, SKIN)
    else:
        R(9, 25 + by + max(0, swing), 4, 11, TOP); R(9, 36 + by + max(0, swing), 4, 3, SKIN)
        R(28, 25 + by + max(0, -swing), 3, 11, TOP_SH); R(28, 36 + by + max(0, -swing), 3, 3, SKIN_SH)
    # head
    hy = 4 + by
    R(18, hy + 18, 5, 3, SKIN_SH)
    R(11, hy + 4, 19, 16, SKIN)
    R(11, hy + 17, 19, 3, SKIN_SH)
    if view == "front":
        R(10, hy, 20, 7, HAIR)
        R(12, hy - 1, 15, 1, HAIR)
        R(10, hy + 6, 6, 10, HAIR)
        R(16, hy + 6, 3, 2, HAIR); R(21, hy + 6, 4, 1, HAIR); R(26, hy + 6, 3, 2, HAIR)
        R(13, hy + 1, 7, 1, HAIR_HI)
        R(15, hy + 10, 2, 3, SKIN_SH)           # ear
        R(20, hy + 10, 2, 4, EYE); R(26, hy + 10, 2, 4, EYE)
        R(20, hy + 10, 1, 1, (255, 255, 255, 255)); R(26, hy + 10, 1, 1, (255, 255, 255, 255))
        R(19, hy + 15, 2, 1, rgba("e89a88")); R(28, hy + 15, 2, 1, rgba("e89a88"))
        R(24, hy + 16, 2, 1, SKIN_SH)
        R(30, hy + 12, 1, 2, SKIN)
    else:
        R(10, hy, 20, 7, HAIR)
        R(12, hy - 1, 15, 1, HAIR)
        R(10, hy + 6, 18, 12, HAIR)
        R(13, hy + 1, 7, 1, HAIR_HI)
        R(14, hy + 7, 2, 7, HAIR_HI)
        R(27, hy + 9, 2, 4, SKIN_SH)            # ear
    return outline(im)


def avatars():
    for view in ("front", "back"):
        for f in range(4):
            save(avatar(view, f), "avatar_%s_%d" % (view, f), (20, 61))


# ------------------------------------------------------------------ main

def main():
    os.makedirs(OUT, exist_ok=True)
    bg_space()
    bg_dusk()
    sanctuary_room()
    pond_island()
    prop_chair()
    prop_sofa()
    prop_bookshelf()
    prop_table()
    prop_floor_lamp()
    prop_pendant()
    prop_plant()
    for st in PORTAL_STYLES:
        prop_portal(st)
    for v in range(3):
        prop_tree(v)
    prop_bench()
    prop_lamp_post()
    prop_reeds()
    prop_rock()
    bg_day()
    nexus_plaza()
    prop_fountain()
    prop_stall()
    station_quantum()
    for i in range(len(TYCOON_SIZES)):
        agency_room(i)
    station_reception()
    station_slime()
    station_pylon()
    bg_cave()
    grotto_room()
    for v in range(3):
        prop_crystal(v)
    prop_mushrooms()
    prop_stalagmite()
    prop_crystal_lamp()
    chair_throne()
    chair_crescent()
    avatars()
    npc_merchant()
    clients()
    with open(os.path.join(OUT, "meta.json"), "w") as f:
        json.dump(META, f, indent=1, sort_keys=True)
    print("wrote", len(os.listdir(OUT)), "files to", OUT)


if __name__ == "__main__":
    main()
