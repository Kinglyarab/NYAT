"""Outdoor islands, the grotto, the Tycoon Floor shells and sky backdrops."""
import math

import numpy as np

from core import (Cv, Iso, Ramp, R, INK, META, hx, hash2, vnoise, fbm, voronoi, flat, planks, plaster,
                  cobble, bricks, Mat, save, text_mask)
from rooms import (Room, Wall, timber, window, shelf, banner, sconce, frame, vines, hanging_pot, neon,
                   shape_mask, GLOW)

# water palettes per place: (main ramp, accent ramp)
WATER = {
    "pond": (Ramp("0c1a4a", "14308a", "1c54b8", "2a84d8", "48b8e8", "8ce4f4", "e0fcff"), R["purple"]),
    "grotto": (Ramp("06242c", "0a4450", "0e6c74", "18a094", "44d0b0", "90f0cc", "e4fff0"), R["cyan"]),
    "nexus": (R["cosmic"], R["purple"]),
}


def iso_canvas(W, H, wall, pad, below):
    cw = (W + H) * 32 + pad * 2
    ch = (W + H) * 16 + wall + pad * 2 + below
    return Iso(cw, ch, H * 32 + pad, wall + pad)


def grass_cols(c, seed=1.0):
    gx, gy = c.gx, c.gy
    px, py = np.floor(gx * 32), np.floor(gy * 32)
    n = fbm(gx / 2.2, gy / 2.2, seed, 3)
    lv = 3.0 + (n > 0.58) * 0.9 - (n < 0.4) * 0.9
    tuft = hash2(np.floor(px / 2), np.floor(py / 3), seed + 2)
    lv = lv + (tuft > 0.9) * 1.1 - (tuft < 0.1) * 0.9
    col = R["grass"].ix(lv)
    fl = hash2(np.floor(px / 3), np.floor(py / 3), seed + 5)
    fsel = (hash2(np.floor(px / 3), np.floor(py / 3), seed + 6) * 4).astype(int) % 4
    fcol = np.array([hx("fff0a8"), hx("ffffff"), hx("ffa8cc"), hx("c8a8ff")])[fsel]
    cluster = fbm(gx / 1.3 + 9, gy / 1.3, seed + 8, 2) > 0.6
    col = np.where(((fl > 0.93) & cluster & (np.mod(px, 3) == 1) & (np.mod(py, 3) == 1))[..., None], fcol, col)
    return col


def cliff(c, top, depth, seed=1.0, lip=R["grass"]):
    """Tapered rock underside of a floating island."""
    h, w = top.shape
    cols = np.where(top.any(axis=0))[0]
    x0, x1 = cols.min(), cols.max()
    yb = np.where(top.any(axis=0), h - 1 - np.argmax(top[::-1, :], axis=0), -10000)
    t = (np.arange(w) - (x0 + x1) / 2.0) / ((x1 - x0) / 2.0 + 1)
    dep = depth * np.sqrt(np.clip(1 - t * t, 0, 1)) ** 1.3
    dep = dep * (0.72 + 0.28 * vnoise(np.arange(w) / 22.0, np.zeros(w), seed)) + 10
    dep = dep - (hash2(np.floor(np.arange(w) / 5.0), seed) > 0.6) * 5
    K = c.Y - yb[None, :] - 0.5
    m = (K > 0) & (K <= dep[None, :]) & ~top
    strata = vnoise(c.X / 9.0, c.Y / 26.0, seed + 3)
    k01 = K / np.maximum(dep[None, :], 1)
    lv = 3.6 - k01 * 3.2 + (strata > 0.6) * 0.8 - (strata < 0.35) * 0.8
    lv = lv - (np.mod(K + vnoise(c.X / 30.0, 0 * c.X, seed) * 14, 17) < 1.5) * 1.0
    col = R["stone"].ix(lv)
    earth = K < 9 + vnoise(c.X / 7.0, 0 * c.X, seed + 5) * 6
    col = np.where(earth[..., None], R["dwood"].ix(3.6 - K / 5.0 + (strata > 0.5) * 0.7), col)
    col = np.where((K < 3 + (hash2(np.floor(c.X / 2.0), seed + 7) > 0.5) * 2)[..., None], lip.ix(2.0 - (K > 2) * 1.0), col)
    c.put(m, col)
    # crystals hanging in the rock
    rng = np.random.default_rng(int(seed * 11) + 4)
    for _ in range(18):
        x = int(rng.choice(cols))
        if dep[x] < 30:
            continue
        y = int(yb[x] + rng.integers(16, max(17, int(dep[x] * 0.8))))
        hg = int(rng.integers(6, 13))
        cr = R[["purple", "cyan", "pink"][int(rng.integers(0, 3))]]
        for j in range(hg):
            ww = max(1, round((1 - j / hg) * 3))
            c.rect(x - ww, y + j, ww, 1, cr[5]); c.rect(x, y + j, ww, 1, cr[3])
    return m


def water_bake(c, mask, cx, cy, rx, ry, pd, pal, seed=1.0):
    ramp, alt = pal
    dx, dy = (c.gx - cx) / rx, (c.gy - cy) / ry
    r = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    sw = np.sin(ang * 2 + r * 6.0)
    lv = 2.4 + sw * 1.5 + (r < 0.28) * 1.3 + (r < 0.12) * 1.3 - (r > 0.9) * 0.8
    col = np.where((np.sin(ang * 3 - r * 4.0) > 0.62)[..., None], alt.ix(lv + 0.6), ramp.ix(lv))
    col = np.where((hash2(np.floor(c.X), np.floor(c.Y), seed) > 0.985)[..., None], hx("ffffff"), col)
    col = np.where(((pd < 0.42))[..., None], ramp.ix(5.6), col)
    c.put(mask, col)


def save_water_mask(c, mask, pd, name):
    m = Cv(c.w, c.h)
    v = np.clip((pd - 0.3) / 3.0, 0, 1) * 255
    m.a[mask, 0] = v[mask]
    m.a[mask, 1] = 255
    m.a[mask, 2] = 255
    m.a[mask, 3] = 255
    save(m, name)


def pier_deck(c, x0, y0, w0, h0, z=5):
    mat = planks(R["wood"], 7.0, (999, 1000), 3.6, 6.0, axis="v" if h0 > w0 else "u", var=1.5)
    c.left(x0, x0 + w0, y0 + h0, 0, z, flat(R["dwood"], 2.6), 0.0)
    c.right(y0, y0 + h0, x0 + w0, 0, z, flat(R["dwood"], 2.6), -1.0)
    mt = c.top(x0, y0, x0 + w0, y0 + h0, z, mat, 0.6)
    gx, gy = c.g(z)
    edge = mt & ((gx - x0 < 0.08) | (x0 + w0 - gx < 0.08) | (gy - y0 < 0.08) | (y0 + h0 - gy < 0.08))
    c.put(edge, R["dwood"][2])
    # posts
    step = 1.4
    pts = []
    if h0 > w0:
        n = int(h0 / step)
        for i in range(n + 1):
            for xx in (x0, x0 + w0 - 0.16):
                pts.append((xx, y0 + i * (h0 - 0.16) / n))
    else:
        n = int(w0 / step)
        for i in range(n + 1):
            for yy in (y0, y0 + h0 - 0.16):
                pts.append((x0 + i * (w0 - 0.16) / n, yy))
    for (px, py) in sorted(pts, key=lambda p: p[0] + p[1]):
        c.box(px, py, px + 0.16, py + 0.16, 0, z + 9, flat(R["dwood"], 3.2), edge=False)
        sx, sy = c.P(px + 0.08, py + 0.08, z + 9)
        c.rect(sx - 2, sy - 2, 4, 2, R["wood"][5])


# ------------------------------------------------------------------ Sunlit Park Pond

def pond_island():
    W, H = 22, 18
    c = iso_canvas(W, H, 14, 10, 120)
    gx, gy = c.gx, c.gy
    cx, cy = W / 2, H / 2
    n = 4.0
    wob = np.sin(gx * 1.3) * 0.25 + np.sin(gy * 1.7 + 1) * 0.25
    isl = (np.abs((gx - cx) / (W / 2 - 0.4)) ** n + np.abs((gy - cy) / (H / 2 - 0.4)) ** n) ** (1 / n) < 1 - wob * 0.03
    pcx, pcy, prx, pry = 11.5, 7.6, 6.2, 4.3
    pr = (np.abs((gx - pcx) / prx) ** 3 + np.abs((gy - pcy) / pry) ** 3) ** (1 / 3)
    pd = (1 - pr) * pry
    water = pd > 0.3
    rim = (pd > -0.32) & ~water
    piers = [[10.9, 9.0, 1.2, 4.2], [15.3, 7.0, 3.7, 1.2]]

    col = grass_cols(c, 2.0)
    # cobbled path: portal -> piers
    def seg_d(ax_, ay_, bx, by):
        vx, vy = bx - ax_, by - ay_
        t = np.clip(((gx - ax_) * vx + (gy - ay_) * vy) / (vx * vx + vy * vy), 0, 1)
        return np.hypot(gx - ax_ - t * vx, gy - ay_ - t * vy)
    pts = [(3.4, 13.9), (8.0, 14.2), (11.5, 13.6), (14.6, 12.6), (16.8, 10.4), (17.4, 8.6), (19.6, 7.6)]
    pdist = np.full(gx.shape, 99.0)
    for (a0, b0) in zip(pts[:-1], pts[1:]):
        pdist = np.minimum(pdist, seg_d(a0[0], a0[1], b0[0], b0[1]))
    pdist = pdist + (vnoise(gx * 1.5, gy * 1.5, 4.0) - 0.5) * 0.3
    path = cobble(R["stone"], 13.0, 3.6, 3.0, grout=1.3)
    pcol = path(gx * 32, gy * 32)
    col = np.where((pdist < 0.8)[..., None], pcol, col)
    col = np.where(((pdist >= 0.8) & (pdist < 0.9))[..., None], R["grass"][1], col)
    # stone coping round the water
    cop = cobble(R["stone"], 10.0, 4.2, 7.0, grout=1.1, var=1.0)
    col = np.where(rim[..., None], cop(gx * 32, gy * 32), col)
    col = np.where(((pd <= -0.32) & (pd > -0.42))[..., None], R["grass"][1], col)
    c.put(isl, col)
    water &= isl
    water_bake(c, water, pcx, pcy, prx, pry, pd, WATER["pond"])
    # inner wall of the basin (gives the water depth)
    wall = water & (pd < 0.3 + 0.16) & (gx + gy < pcx + pcy)
    c.put(wall, R["stone"][1])
    cliff(c, isl, 96, 2.0)
    for p in piers:
        pier_deck(c, *p)
    wm = water & (c.a[:, :, 3] > 0)
    # water mask excludes anything drawn over the water (piers)
    wcol = np.abs(c.a[:, :, :3] - 0).sum(axis=2)
    base = Cv(c.w, c.h)
    save_water_mask(c, water & ~pier_px(c, piers), pd, "water_pond")
    c.outline(INK)
    save(c, "room_pond")
    META["rooms"]["pond"] = {"origin": [c.ox, c.oy], "size": [W, H], "pond": [pcx, pcy, prx, pry],
                             "piers": piers, "lights": []}


def pier_px(c, piers, z=5):
    m = np.zeros((c.h, c.w), bool)
    for (x0, y0, w0, h0) in piers:
        for zz in (0, z, z + 9):
            gx, gy = c.g(zz)
            m |= (gx >= x0 - 0.02) & (gx < x0 + w0 + 0.02) & (gy >= y0 - 0.02) & (gy < y0 + h0 + 0.02)
    return m


# ------------------------------------------------------------------ Social Nexus

NEXUS_PORTALS = {"home": [2.4, 9.6], "t1": [4.6, 3.2], "t2": [8.4, 1.4], "t3": [12.4, 2.4]}
PORTAL_FP = (1.3, 0.45)


def nexus_plaza():
    W, H = 18, 18
    c = iso_canvas(W, H, 14, 10, 120)
    gx, gy = c.gx, c.gy
    cx, cy, Rr = 9.0, 9.0, 8.6
    dx, dy = gx - cx, gy - cy
    r = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    isl = r < Rr
    col = cobble(R["stone"], 14.0, 3.6, 2.0, grout=1.4, var=1.7)(gx * 32, gy * 32)
    # rings of dressed stone round the well, and an outer kerb
    def ring(r0, r1, ramp, base, n_per=0.55, seed=1.0):
        nonlocal col
        m = (r >= r0) & (r < r1)
        circ = np.maximum(1, np.floor(2 * math.pi * (r0 + r1) / 2 / n_per))
        seg = (ang + math.pi) / (2 * math.pi) * circ
        si = np.floor(seg)
        lv = base + (hash2(si, seed) - 0.5) * 1.3
        lv = np.where((seg - si) * n_per * 32 < 1.2, base - 2.2, lv)
        lv = np.where((r - r0) * 32 < 1.2, base - 2.2, lv)
        lv = np.where(((r - r0) * 32 >= 1.2) & ((r - r0) * 32 < 2.4), lv + 0.8, lv)
        col = np.where(m[..., None], ramp.ix(lv), col)
    ring(1.3, 1.75, R["slate"], 4.0, 0.5, 1.0)
    ring(2.9, 3.25, R["slate"], 3.6, 0.6, 2.0)
    ring(6.95, 7.3, R["stone"], 4.4, 0.7, 3.0)
    # star inlay between the rings
    star = (r > 1.75) & (r < 2.9) & (np.abs(np.cos(ang * 4)) ** 6 > (r - 1.75) / 1.15)
    col = np.where(star[..., None], R["gold"].ix(3.2 + (hash2(np.floor(gx * 16), np.floor(gy * 16), 3.0) - 0.5)), col)
    # coloured guide stones toward each portal
    cols = {"home": R["purple"], "t1": R["lime"], "t2": R["cyan"], "t3": R["pink"]}
    for key, pg in NEXUS_PORTALS.items():
        px, py = pg[0] + PORTAL_FP[0] / 2, pg[1] + PORTAL_FP[1] + 0.3
        sa = math.atan2(py - cy, px - cx)
        da = np.abs(np.angle(np.exp(1j * (ang - sa))))
        dist = math.hypot(px - cx, py - cy)
        dot = (da * r < 0.16) & (r > 3.5) & (r < dist - 0.2) & (np.mod(r, 0.8) < 0.3)
        col = np.where(dot[..., None], cols[key].ix(4.0 + (np.mod(r, 0.8) < 0.1) * 1.0), col)
    g = grass_cols(c, 5.0)
    col = np.where((r >= 7.3)[..., None], g, col)
    c.put(isl, col)
    cliff(c, isl, 100, 5.0)
    c.outline(INK)
    save(c, "room_nexus")
    META["rooms"]["nexus"] = {"origin": [c.ox, c.oy], "size": [W, H], "center": [cx, cy], "radius": Rr,
                              "portals": NEXUS_PORTALS, "stall": [12.2, 10.9], "merchant": [13.0, 10.35],
                              "lights": []}


# ------------------------------------------------------------------ Crystal Grotto

GROTTO = {"W": 18, "H": 15, "pond": [9.4, 6.6, 5.4, 3.7], "n": 2.6,
          "piers": [[8.8, 7.9, 1.3, 4.3], [11.9, 5.95, 3.9, 1.3]]}


def crystal_flat(w, u, v, hgt, ramp, lean=0.0):
    for j in range(int(hgt)):
        k = j / hgt
        ww = max(1.0, (1 - k) * hgt * 0.28 + 1)
        x = u + lean * j
        w.r(x - ww, v + j, ww, 1, ramp[5])
        w.r(x, v + j, ww, 1, ramp[3])
        w.r(x - ww, v + j, 1, 1, ramp[6])
    w.glow.append(w.m(u - hgt * 0.3 - 2, v, hgt * 0.6 + 4 + abs(lean) * hgt, hgt))


def cave_wall(U, V, seed):
    w = Wall(U, V)
    rock = cobble(R["slate"], 22.0, 2.6, seed, light=(-1, -1), grout=1.6, var=1.6, jitter=0.9)
    lv = rock.lv(w.u, w.Y)
    lv = lv - (w.v > V - 40) * 0.8 - (w.v > V - 20) * 0.8 + (w.v < 26) * 0.5
    w.put(np.ones_like(w.u, bool), R["slate"].ix(lv))
    # glowing veins
    vein = np.abs(fbm(w.u / 44.0, w.v / 44.0, seed + 2, 2) - 0.5) < 0.006
    w.put(vein, R["cyan"][4])
    w.glow.append(vein)
    rng = np.random.default_rng(int(seed * 7))
    for i in range(U // 46):
        u0 = 20 + i * 46 + rng.integers(-8, 9)
        rp = R[["cyan", "purple", "pink", "teal"][int(rng.integers(0, 4))]]
        v0 = int(rng.integers(0, 50))
        for k in range(int(rng.integers(2, 5))):
            crystal_flat(w, u0 + k * 5 - 6, v0, rng.integers(9, 24), rp, (k - 1.5) * 0.18)
        if i % 2 == 0:
            w.lights.append((u0, v0 + 10, ["cyan", "violet", "pink", "teal"][i % 4], 0.6, 0.6))
    # glow-cap mushrooms on ledges
    for i in range(U // 70):
        u0 = 34 + i * 70 + rng.integers(-10, 10); v0 = 58 + rng.integers(-6, 20)
        w.r(u0 - 6, v0 - 2, 14, 2, R["slate"][4]); w.r(u0 - 6, v0 - 4, 14, 2, R["slate"][1])
        for (mx, mh) in ((-3, 5), (2, 8), (6, 4)):
            w.r(u0 + mx, v0, 1, mh, R["cream"][4])
            w.r(u0 + mx - 2, v0 + mh, 5, 2, R["teal"][5]); w.r(u0 + mx - 1, v0 + mh + 2, 3, 1, R["teal"][6])
        w.glow.append(w.m(u0 - 6, v0, 14, 12))
    # ragged stalactite top edge
    cut = w.v > V - 4 - vnoise(w.u / 13.0, 0 * w.u, seed + 4) * 16 - (hash2(np.floor(w.u / 6.0), seed) > 0.75) * 8
    w.a[cut, 3] = 0
    return w


def grotto_room():
    W, H = GROTTO["W"], GROTTO["H"]
    rm = Room(W, H, wall=130, pad=10, below=26)
    c = rm.c
    gx, gy = c.gx, c.gy
    pcx, pcy, prx, pry = GROTTO["pond"]
    n = GROTTO["n"]
    pr = (np.abs((gx - pcx) / prx) ** n + np.abs((gy - pcy) / pry) ** n) ** (1 / n)
    pd = (1 - pr) * pry
    water = rm.floor & (pd > 0.3)
    rim = rm.floor & (pd > -0.34) & ~water
    rm.paint_floor(cobble(R["slate"], 20.0, 3.0, 3.0, grout=1.5, var=1.5))
    moss = rm.floor & (fbm(gx / 1.6, gy / 1.6, 4.0, 3) > 0.63)
    c.put(moss, R["teal"].ix(2.6 + (hash2(np.floor(gx * 16), np.floor(gy * 16), 5.0) > 0.6) * 1.2))
    shard = rm.floor & (hash2(np.floor(gx * 10), np.floor(gy * 10), 6.0) > 0.997)
    c.put(shard, R["cyan"][5])
    c.put(rim, cobble(R["slate"], 10.0, 4.4, 8.0, grout=1.1, var=1.0)(gx * 32, gy * 32))
    rm.wall_ao(1.6, 0.45)
    water_bake(c, water, pcx, pcy, prx, pry, pd, WATER["grotto"])
    c.put(water & (pd < 0.46) & (gx + gy < pcx + pcy), R["slate"][0])
    rm.slab(cobble(R["slate"], 12.0, 2.6, 9.0, light=(-1, -1)), depth=18)
    # stone walkways
    for (x0, y0, w0, h0) in GROTTO["piers"]:
        mat = cobble(R["slate"], 12.0, 4.0, 11.0, grout=1.2, var=1.3)
        c.left(x0, x0 + w0, y0 + h0, 0, 4, flat(R["slate"], 1.6), 0.0)
        c.right(y0, y0 + h0, x0 + w0, 0, 4, flat(R["slate"], 1.2), 0.0)
        c.top(x0, y0, x0 + w0, y0 + h0, 4, mat, 0.6)
    save_water_mask(c, water & ~pier_px(c, GROTTO["piers"], 4), pd, "water_grotto")
    rm.stamp_wall(cave_wall(W * 32, 130, 3.0), "r")
    rm.stamp_wall(cave_wall(H * 32, 130, 6.0), "l", 0.8)
    rm.lights.append([float((pcx - pcy) * 32), float((pcx + pcy) * 16), "teal", 0.8, 1.7])
    rm.finish("room_grotto", "grotto", pond=GROTTO["pond"], n=n, piers=GROTTO["piers"])


# ------------------------------------------------------------------ Tycoon Floor (Chaos Management Agency)

TYCOON_SIZES = [(10, 8), (14, 10), (18, 12)]


def door(w, u, ww=46, hh=72):
    d = R["wood"]
    fr = R["dwood"]
    cx = u + ww / 2.0
    top = hh - ww / 2.0
    full = w.m(u - 4, 0, ww + 8, top) | ((((w.u - cx) ** 2 + (w.v - top) ** 2) < (ww / 2.0 + 4) ** 2) & (w.v >= top))
    inner = w.m(u, 0, ww, top) | ((((w.u - cx) ** 2 + (w.v - top) ** 2) < (ww / 2.0) ** 2) & (w.v >= top))
    w.put(full, R["stone"].ix(3.4 + (hash2(np.floor(np.arctan2(w.v - top, w.u - cx) * 4), np.floor(w.v / 9.0) * (w.v < top), 2.0) - 0.5) * 1.6))
    pl = planks(d, 7.0, (300, 400), 3.4, 5.0, axis="v").lv(w.u, w.Y)
    w.put(inner, d.ix(pl))
    w.put(inner & (np.abs(w.u - cx) < 1.0), fr[1])
    for hv in (14, top - 4):
        w.put(inner & (np.abs(w.v - hv) < 2.0), R["iron"].ix(np.where(w.v > hv, 4.0, 2.6)))
    for s in (-1, 1):
        w.put(inner & (np.hypot(w.u - cx - s * 5, w.v - 34) < 2.2), R["gold"][5])
        win = inner & (np.abs(w.u - cx - s * ww * 0.25) < 5) & (np.abs(w.v - top + 6) < 6)
        w.put(win, R["amber"].ix(5.0 + (np.abs(w.u - cx - s * ww * 0.25) < 1) * -2.0))
        w.glow.append(win)
    w.lights.append((cx, top - 6, "amber", 0.5, 0.5))


def notice_board(w, u, v, ww=34, hh=24):
    w.r(u - 2, v - 2, ww + 4, hh + 4, R["dwood"][3]); w.r(u, v, ww, hh, R["wood"][5])
    rng = np.random.default_rng(u)
    for i in range(6):
        px = u + 2 + rng.integers(0, ww - 10); py = v + 2 + rng.integers(0, hh - 11)
        col = R["cream"][int(rng.integers(4, 7))] if i % 3 else R[["pink", "cyan", "gold"][i % 3]][5]
        w.r(px, py, 8, 9, col)
        w.r(px + 1, py + 5, 5, 1, R["cream"][2]); w.r(px + 1, py + 3, 4, 1, R["cream"][2])
        w.r(px + 3, py + 8, 2, 1, R["red"][4])


def hanging_sign(w, u, v, text, size=10):
    tm = text_mask(text, size)
    hh, ww = tm.shape
    w.r(u - 6, v - 5, ww + 12, hh + 10, R["dwood"][2])
    w.r(u - 5, v - 4, ww + 10, hh + 8, R["dwood"][4]); w.r(u - 5, v + hh + 3, ww + 10, 1, R["dwood"][6])
    w.r(u - 3, v - 2, ww + 6, hh + 4, R["dwood"][1])
    y0 = w.V - v - hh
    sub = w.a[y0:y0 + hh, int(u):int(u) + ww]
    sub[tm, :3] = R["gold"][5]
    sh = np.zeros_like(tm); sh[1:, :] = tm[:-1, :]
    sub[sh & ~tm, :3] = R["gold"][2]
    for cxp in (u + 6, u + ww - 6):
        w.r(cxp, v + hh + 5, 1, w.V - 11 - (v + hh + 5), R["iron"][4])


def chaos_window(w, u, v, ww=44, hh=34, seed=1.0):
    fr = R["iron"]
    w.r(u - 3, v - 3, ww + 6, hh + 6, fr[3]); w.r(u - 3, v + hh + 2, ww + 6, 1, fr[5])
    pm = w.m(u, v, ww, hh)
    a = np.arctan2(w.v - v - hh / 2, w.u - u - ww / 2)
    rr = np.hypot(w.u - u - ww / 2, (w.v - v - hh / 2) * 1.3)
    sw = np.sin(a * 3 + rr * 0.35 + seed)
    col = np.where((sw > 0.3)[..., None], R["purple"].ix(3.0 + sw * 2.2), R["pink"].ix(1.4 + (sw + 1) * 1.4))
    w.put(pm, col)
    w.put(pm & (hash2(np.floor(w.u), np.floor(w.v), seed) > 0.97), hx("ffffff"))
    w.put(pm & (np.mod(w.u - u, ww / 3.0) < 1.5), fr[2])
    for bx in (u - 1, u + ww - 1):
        for by in (v - 1, v + hh - 1):
            w.r(bx, by, 2, 2, R["gold"][5])
    w.glow.append(pm)
    w.lights.append((u + ww / 2.0, v + hh / 2.0, "violet", 0.5, 0.7))


def agency_room(idx):
    W, H = TYCOON_SIZES[idx]
    rm = Room(W, H)
    c = rm.c
    gx, gy = c.gx, c.gy
    # warm stone checker tiles
    ti, tj = np.floor(gx), np.floor(gy)
    chk = np.mod(ti + tj, 2) == 0
    fx, fy = (gx - ti) * 32, (gy - tj) * 32
    lv = np.where(chk, 4.2, 3.0) + (hash2(ti, tj, 2.0) - 0.5) * 0.8
    lv = lv - (hash2(np.floor(gx * 16), np.floor(gy * 16), 3.0) > 0.95) * 0.7
    lv = np.where((fx < 1.1) | (fy < 1.1), 1.2, lv)
    lv = np.where(((fx >= 1.1) & (fx < 2.2)) | ((fy >= 1.1) & (fy < 2.2)), lv + 0.7, lv)
    c.put(rm.floor, np.where(chk[..., None], R["stone"].ix(lv), R["slate"].ix(lv + 0.6)))
    # carpet runner from the client door
    rm.rug(0.25, H - 2.15, W - 0.8, H - 0.85, "red", "gold", "red", style="plain", seed=2.0)
    rm.round_rug(W - 2.2, 2.2, 1.5, "purple", "gold", 4.0)
    rm.wall_ao()
    rm.slab(bricks(R["stone"], 16, 7, 3.0, 4.0, light_up=True))

    wr = Wall(W * 32)
    timber(wr, 96 if W % 3 == 0 else W * 32 / round(W / 3.3), 3.0, wains=R["dwood"])
    hanging_sign(wr, 26, 74, "CHAOS MANAGEMENT AGENCY", 10)
    x = 214
    k = 0
    while x + 50 < W * 32 - 8:
        if k % 2 == 0:
            chaos_window(wr, x, 56, 44, 34, 1.0 + k)
            sconce(wr, x + 54, 80)
            x += 74
        else:
            shelf(wr, x, 78, 40, 2.0 + k, "bottles"); shelf(wr, x + 2, 58, 36, 5.0 + k, "mix")
            x += 56
        k += 1
    sconce(wr, 12, 80)
    vines(wr, 200, 30, 4.0)
    rm.stamp_wall(wr, "r")

    wl = Wall(H * 32)
    timber(wl, H * 32 / round(H / 3.3), 5.0, wains=R["dwood"])
    # flat x runs front -> back on screen; the door sits near the front (gy = H - 1.5)
    door(wl, int(1.5 * 32 - 23))
    sconce(wl, 80, 80)
    notice_board(wl, 100, 58)
    banner(wl, 150, 56, "purple", 16, 38, "star")
    if H > 8:
        frame(wl, 182, 62, 22, 16, "fish", 6.0)
        sconce(wl, H * 32 - 60, 80)
    shelf(wl, H * 32 - 48, 70, 36, 9.0, "books")
    hanging_pot(wl, H * 32 - 84, 4.0, 14)
    rm.stamp_wall(wl, "l", 0.84)
    rm.wall_caps(flat(R["dwood"], 3.0))
    rm.finish("room_agency_%d" % idx, "agency_%d" % idx, door=[0.5, H - 1.5])


# ------------------------------------------------------------------ skies

def stars(c, n, seed, ymax=1.0):
    rng = np.random.default_rng(seed)
    for _ in range(n):
        x, y = int(rng.integers(0, c.w)), int(rng.integers(0, int(c.h * ymax)))
        b = rng.random()
        col = [hx("8a84c0"), hx("c8c4f0"), hx("ffffff"), hx("ffe8b0"), hx("a8e8ff")][int(b * 5)]
        c.px(x, y, col)
        if b > 0.93:
            for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                c.px((x + dx) % c.w, (y + dy) % c.h, col * 0.6 + c.a[y, x, :3] * 0.1)


def sky_island(c, x, y, s, seed=1.0, lit=True):
    """Tiny far-away floating island with a tower, as a hazy silhouette."""
    hz = [hx("3a2f6a"), hx("4a3c80"), hx("5a4c94")]
    m = c.ell(x, y, 26 * s, 5 * s) & (c.Y <= y + 1)
    c.put(m, hz[2])
    k = (c.Y - y) / (20 * s)
    under = (k > 0) & (k < 1) & (np.abs(c.X - x) < 24 * s * np.clip(1 - k, 0, 1) ** 1.4)
    c.put(under, hz[0])
    rng = np.random.default_rng(int(seed * 9))
    for i in range(int(3 + s * 2)):
        tx = x + rng.integers(-16, 16) * s
        th = rng.integers(8, 22) * s
        tw = rng.integers(3, 6) * s
        c.rect(tx - tw / 2, y - 3 * s - th, tw, th, hz[1])
        for j in range(int(tw + 2)):
            c.rect(tx - tw / 2 - 1 + j / 2.0, y - 3 * s - th - (tw + 2 - j), tw + 2 - j, 1, hz[0])
        if lit:
            c.px(tx, y - 3 * s - th * 0.6, hx("ffd880"))
            c.px(tx, y - 3 * s - th * 0.3, hx("ffb860"))


def backgrounds():
    W, H = 640, 400
    # deep cosmic space (sanctuary, tycoon floor)
    c = Cv(W, H)
    n = fbm(c.X / 150.0, c.Y / 110.0, 3.0, 4)
    n2 = fbm(c.X / 90.0 + 5, c.Y / 70.0, 8.0, 4)
    base = Ramp("0c0818", "120c24", "181030", "20143e", "2a184e", "361e60", "4a2878")
    lv = 0.6 + c.Y / H * 1.6 + (n - 0.45) * 7.0
    col = base.ix(lv)
    col = np.where(((n2 > 0.62) & (n > 0.5))[..., None], Ramp("2a184e", "3c1e6a", "58288a", "7a36a0", "a04cb0").ix((n2 - 0.62) * 22), col)
    col = np.where(((n2 < 0.34) & (n > 0.52))[..., None], Ramp("16204e", "1c3070", "244894", "2c68b0").ix((0.34 - n2) * 22), col)
    c.put(np.ones((H, W), bool), col)
    stars(c, 420, 3)
    save(c, "bg_space")
    # golden dusk (pond)
    c = Cv(W, H)
    sky = Ramp("2a1c58", "45286e", "6e3a84", "a0508c", "d07088", "f09880", "fcc888", "ffe8a8")
    lv = c.Y / H * 8.6 - 0.6 + (fbm(c.X / 200.0, c.Y / 40.0, 2.0, 2) - 0.5) * 1.2
    c.put(np.ones((H, W), bool), sky.ix(lv))
    stars(c, 110, 5, 0.4)
    cl = fbm(c.X / 120.0, c.Y / 26.0, 6.0, 4)
    band = (cl > 0.56) & (c.Y > H * 0.3)
    c.put(band, sky.ix(lv + 1.6))
    c.put(band & (fbm(c.X / 120.0, (c.Y - 3) / 26.0, 6.0, 4) <= 0.56), hx("fff4d0"))
    sky_island(c, 96, 150, 1.0, 2.0); sky_island(c, 520, 110, 0.7, 4.0); sky_island(c, 330, 70, 0.45, 6.0, False)
    save(c, "bg_dusk")
    # twilight over the Nexus
    c = Cv(W, H)
    sky = Ramp("0e0a26", "16103a", "20184e", "2c2068", "42287e", "5c3490", "7e4a9c", "a868a0", "d08c9c")
    lv = c.Y / H * 8.2 - 0.3 + (fbm(c.X / 220.0, c.Y / 50.0, 4.0, 2) - 0.5) * 1.4
    c.put(np.ones((H, W), bool), sky.ix(lv))
    stars(c, 300, 7, 0.75)
    cl = fbm(c.X / 140.0, c.Y / 30.0, 9.0, 4)
    band = (cl > 0.6) & (c.Y > H * 0.45)
    c.put(band, sky.ix(lv + 1.4))
    mx, my = 500, 70
    c.put(c.ell(mx, my, 20, 20), hx("fff4d8")); c.put(c.ell(mx + 7, my - 4, 17, 17), sky.ix(lv))
    sky_island(c, 80, 120, 1.1, 3.0); sky_island(c, 300, 60, 0.6, 5.0); sky_island(c, 590, 190, 0.8, 7.0)
    save(c, "bg_day")
    # cave dark
    c = Cv(W, H)
    rock = cobble(Ramp("06060e", "0a0a16", "0e0e1e", "121428", "161a32", "1c223e", "222a4a"), 46.0, 3.0, 2.0, grout=2.0, var=2.4)
    c.put(np.ones((H, W), bool), rock(c.X, c.Y, -(c.Y / H) * 1.5))
    rng = np.random.default_rng(4)
    for _ in range(60):
        x, y = int(rng.integers(0, W)), int(rng.integers(0, H))
        cc = [hx("2a6c78"), hx("4a3c8a"), hx("1c8c84")][int(rng.integers(0, 3))]
        c.px(x, y, cc); c.px(x, y - 1, cc * 0.6); c.px(x + 1, y, cc * 0.6)
    save(c, "bg_cave")


def gen_rooms2():
    def hexes(r):
        return ["%02x%02x%02x" % tuple(int(v) for v in col) for col in r.c]
    META["water"] = {k: {"pal": hexes(a), "alt": hexes(b)} for k, (a, b) in WATER.items()}
    pond_island(); nexus_plaza(); grotto_room()
    for i in range(3):
        agency_room(i)
    backgrounds()
