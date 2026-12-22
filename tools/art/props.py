"""Props: furniture, portals, plants, park and plaza dressing.

Every prop is painted on an Iso canvas whose grid (0,0) is the BACK corner of its
footprint; the saved anchor is the FRONT corner (w, d, 0).
"""
import math

import numpy as np

from core import (Cv, Iso, Ramp, R, INK, hx, hash2, vnoise, fbm, flat, planks, plaster, cobble,
                  bricks, shingles, Stripes, save)
from rooms import GLOW


def canvas(w, d, height, margin=6, extra_w=0):
    cw = int(math.ceil((w + d) * 32)) + margin * 2 + extra_w * 2
    ch = int(math.ceil((w + d) * 16 + height)) + margin * 2
    c = Iso(cw, ch, d * 32 + margin + extra_w, height + margin)
    return c, c.P(w, d, 0)


def fin(c, name, anchor, w, d, light=None, shadow=True, shadow_r=None, **extra):
    c.outline(INK)
    if shadow and w > 0:
        if shadow_r or (w == d and w <= 0.9):
            r = shadow_r or w * 0.78
            m = (((c.gx - w / 2 - 0.06) / r) ** 2 + ((c.gy - d / 2 - 0.06) / r) ** 2 < 1) & (c.a[:, :, 3] < 10)
        else:
            pad = 0.12
            m = (c.gx > -pad) & (c.gx < w + pad * 2.2) & (c.gy > -pad) & (c.gy < d + pad * 2.2) & (c.a[:, :, 3] < 10)
        c.a[m, :3] = INK
        c.a[m, 3] = 70
    meta = {"footprint": [w, d], **extra}
    if light is not None:
        meta["light"] = [int(round(light[0])), int(round(light[1]))]
    save(c, name, anchor, **meta)


WOOD = planks(R["wood"], 6.0, (30, 60), 3.4, 2.0)
DWOOD = planks(R["dwood"], 6.0, (30, 60), 3.2, 3.0)
STONE = cobble(R["stone"], 9.0, 3.4, 4.0, light=(-1, 1), grout=1.0, var=1.2)


def legs(c, w, d, z, mat, t=0.1, inset=0.04):
    for (x, y) in ((inset, inset), (w - inset - t, inset), (inset, d - inset - t), (w - inset - t, d - inset - t)):
        c.box(x, y, x + t, y + t, 0, z, mat, edge=False)


# ------------------------------------------------------------------ indoor

def prop_chair():
    w = d = 0.6
    c, a = canvas(w, d, 44)
    legs(c, w, d, 14, DWOOD, 0.1)
    c.box(0.0, 0.0, 0.1, d, 14, 42, WOOD, edge=False)                 # back rest
    u, z = c.plane_r(0.1)
    slat = (z > 20) & (z < 38) & (np.mod(np.floor(u / 4.0), 2) == 0) & (u > 2) & (u < d * 32 - 2)
    gyp = u / 32
    on = (gyp >= 0) & (gyp < d)
    c.put(slat & on, R["dwood"][1])
    c.box(0, 0, w, d, 14, 17, WOOD)
    fin(c, "prop_chair", a, w, d, seat_z=16)


def prop_sofa():
    w, d = 2.4, 0.95
    c, a = canvas(w, d, 44)
    fab = flat(R["teal"], 3.0)
    wd = DWOOD
    c.box(0, 0, w, d, 0, 5, wd, edge=False)
    c.box(0.0, 0.0, w, 0.3, 5, 38, fab)                               # back
    c.box(0.0, 0.3, 0.28, d, 5, 26, fab)                              # far arm
    c.box(0.28, 0.3, w - 0.28, d, 5, 17, fab)                         # seat
    c.box(w - 0.28, 0.3, w, d, 5, 26, fab)                            # near arm
    # seat cushion seams + tufting
    gx, gy = c.g(17)
    seat = (gx > 0.28) & (gx < w - 0.28) & (gy > 0.3) & (gy < d)
    seam = seat & (np.abs(gx - w / 2) < 0.02)
    c.shade(seam & (c.a[:, :, 3] > 0), 0.7)
    for (px, py, col) in ((0.62, 0.42, "gold"), (1.72, 0.42, "pink"), (1.2, 0.4, "cream")):
        sx, sy = c.P(px, py, 24)
        c.ball(sx, sy, 8, 6.5, R[col], 3.2, 2.2)
        c.px(sx, sy, R[col][1])
    fin(c, "prop_sofa", a, w, d)


def prop_bookshelf():
    w, d = 0.45, 1.6
    c, a = canvas(w, d, 112)
    c.box(0, 0, w, d, 0, 108, DWOOD)
    u, z = c.plane_r(w)
    face = (u >= 2) & (u < d * 32 - 2) & (z > 4) & (z < 104)
    c.put(face, R["dwood"][0])
    rng = np.random.default_rng(5)
    for s in range(5):
        z0 = 6 + s * 20
        sh = (u >= 0) & (u < d * 32) & (z > z0 + 16) & (z <= z0 + 19)
        c.put(sh & (c.a[:, :, 3] > 0), R["dwood"].ix(np.where(z > z0 + 18, 4.0, 2.4)))
        x = 3.0
        while x < d * 32 - 6:
            kind = rng.random()
            if kind < 0.72:
                bw = int(rng.integers(2, 5)); bh = int(rng.integers(10, 16))
                col = R[["red", "blue", "teal", "purple", "gold", "grass", "pink", "cream"][rng.integers(0, 8)]]
                bm = face & (u >= x) & (u < x + bw) & (z > z0) & (z <= z0 + bh)
                c.put(bm, col.ix(np.where(u < x + 1, 4.0, 2.6)))
                c.put(bm & (np.abs(z - z0 - bh + 3) < 0.6), R["gold"][5])
                x += bw
            elif kind < 0.86:
                bm = face & (u >= x) & (u < x + 6) & (z > z0) & (z <= z0 + 8)
                col = R[["purple", "teal", "pink", "cyan"][rng.integers(0, 4)]]
                c.put(bm, col.ix(np.where(u < x + 2, 5.0, 3.0)))
                c.put(face & (u >= x + 2) & (u < x + 4) & (z > z0 + 8) & (z <= z0 + 11), R["cream"][4])
                x += 8
            else:
                x += int(rng.integers(3, 7))
    sx, sy = c.P(0.22, 0.5, 108)
    c.foliage(sx, sy - 6, 9, 7, R["leaf"], 3.0)
    c.rect(sx - 4, sy - 2, 8, 5, R["red"][3])
    fin(c, "prop_bookshelf", a, w, d)


def prop_table():
    w, d = 0.9, 0.7
    c, a = canvas(w, d, 26)
    legs(c, w, d, 13, DWOOD, 0.1, 0.06)
    c.box(0, 0, w, d, 13, 17, WOOD)
    sx, sy = c.P(0.3, 0.3, 17)
    c.rect(sx - 3, sy - 5, 6, 5, R["cream"][5]); c.rect(sx - 3, sy - 5, 6, 1, R["wood"][2]); c.rect(sx + 3, sy - 4, 2, 3, R["cream"][3])
    c.rect(sx - 2, sy - 8, 1, 2, hx("ffffff")); c.rect(sx, sy - 9, 1, 2, hx("ffffff"))
    bx, by = c.P(0.62, 0.42, 17)
    c.rect(bx - 5, by - 3, 9, 3, R["blue"][3]); c.rect(bx - 5, by - 3, 9, 1, R["cream"][5])
    fin(c, "prop_table", a, w, d)


def prop_floor_lamp():
    w = d = 0.35
    c, a = canvas(w, d, 82, extra_w=8)
    c.cyl(w / 2, d / 2, 0.14, 0, 3, flat(R["gold"], 3))
    sx, sy = c.P(w / 2, d / 2, 0)
    c.rect(sx - 1, sy - 62, 2, 60, R["gold"][3]); c.rect(sx - 1, sy - 62, 1, 60, R["gold"][5])
    k = (sy - 58 - c.Y) / 18.0
    m = (k >= 0) & (k <= 1) & (np.abs(c.X - sx) < 12 - k * 6)
    t = (c.X - sx) / np.maximum(12 - k * 6, 1)
    c.put(m, R["amber"].ix(4.6 - np.abs(t) * 1.6 + (k < 0.2) * 1.0))
    c.put(m & (k > 0.9), R["gold"][3])
    c.put(m & (k < 0.08), R["amber"][6])
    fin(c, "prop_floor_lamp", a, w, d, light=(sx, sy - 62))


def prop_pendant():
    c = Cv(30, 150)
    c.rect(15, 0, 1, 34, R["iron"][2])
    c.rect(13, 32, 5, 3, R["gold"][3])
    k = (c.Y - 35) / 12.0
    m = (k >= 0) & (k <= 1) & (np.abs(c.X - 15.5) < 4 + k * 8)
    t = (c.X - 15.5) / (4 + k * 8)
    c.put(m, R["gold"].ix(np.where(t < -0.35, 4.6, np.where(t < 0.35, 3.2, 2.0))))
    c.put(m & (k > 0.86), R["amber"][5])
    b = c.ell(15.5, 48.5, 5, 3.4) & (c.Y > 47)
    c.put(b, R["amber"][6])
    c.outline(INK)
    save(c, "prop_pendant", (15, 146), footprint=[0, 0], light=[15, 50])


def pot(c, sx, sy, r=6, h=8, ramp="red"):
    k = (sy - c.Y) / h
    m = (k >= 0) & (k <= 1) & (np.abs(c.X - sx) < r - (1 - k) * 2)
    t = (c.X - sx) / r
    c.put(m, R[ramp].ix(np.where(t < -0.4, 4.2, np.where(t < 0.3, 3.0, 2.0))))
    c.put(m & (k > 0.78), R[ramp].ix(np.where(t < 0.2, 5.0, 3.4)))
    return m


def prop_plants():
    # bushy fern
    w = d = 0.5
    c, a = canvas(w, d, 50, extra_w=8)
    sx, sy = c.P(w / 2, d / 2, 0)
    pot(c, sx, sy + 3, 7, 11)
    c.foliage(sx, sy - 24, 15, 14, R["leaf"], 2.0)
    c.foliage(sx - 5, sy - 32, 8, 7, R["leaf"], 5.0, 3.6)
    fin(c, "prop_plant", a, w, d)
    # tall broad-leaf
    c, a = canvas(w, d, 74, extra_w=10)
    sx, sy = c.P(w / 2, d / 2, 0)
    pot(c, sx, sy + 3, 7, 12, "cream")
    rng = np.random.default_rng(2)
    c.rect(sx - 1, sy - 44, 2, 36, R["leaf"][1])
    for i in range(9):
        ang = -math.pi / 2 + (i - 4) * 0.42 + rng.random() * 0.2
        ln = 16 + rng.random() * 12
        ex, ey = sx + math.cos(ang) * ln, sy - 34 + math.sin(ang) * ln * 1.25
        lm = c.ell((sx + ex) / 2 + (ex - sx) * 0.25, (sy - 30 + ey) / 2 + (ey - sy + 30) * 0.2, 4.5 + abs(ex - sx) * 0.22, 5.5)
        lvv = 3.0 + (ex < sx) * 1.0 - (ey > sy - 34) * 0.8 + (np.abs(c.Y - (sy - 30 + ey) / 2 - (ey - sy + 30) * 0.2) < 0.7) * 1.0
        c.put(lm, R["leaf"].ix(lvv))
    fin(c, "prop_plant_tall", a, w, d)
    # flowers
    c, a = canvas(w, d, 44, extra_w=8)
    sx, sy = c.P(w / 2, d / 2, 0)
    pot(c, sx, sy + 3, 7, 10, "blue")
    c.foliage(sx, sy - 16, 12, 9, R["leaf"], 9.0)
    for i, (fx, fy) in enumerate(((-8, -22), (0, -28), (7, -21), (-3, -17), (4, -14), (-9, -13))):
        col = R[["pink", "gold", "purple", "pink", "cream", "gold"][i]]
        c.rect(sx + fx - 1, sy + fy - 1, 4, 4, col[4]); c.rect(sx + fx, sy + fy, 2, 2, col[6]); c.px(sx + fx - 1, sy + fy - 1, col[5])
    fin(c, "prop_plant_flower", a, w, d)


def prop_cushions():
    w = d = 0.9
    c, a = canvas(w, d, 14)
    for (px, py, col, r) in ((0.3, 0.3, "gold", 11), (0.68, 0.45, "red", 10), (0.4, 0.72, "purple", 10)):
        sx, sy = c.P(px, py, 4)
        c.ball(sx, sy, r, r * 0.55, R[col], 3.2, 2.2)
        c.px(sx, sy, R[col][1])
        c.rect(sx - r + 1, sy, 2, 1, R["gold"][5])
    fin(c, "prop_cushions", a, 0, 0, shadow=False)


def prop_aquarium():
    w, d = 1.7, 0.6
    for f in range(4):
        c, a = canvas(w, d, 58)
        c.box(0, 0, w, d, 0, 22, DWOOD)
        u, z = c.plane_l(d)
        dr = (u > 4) & (u < w * 32 - 4) & (z > 4) & (z < 18)
        c.put(dr & (np.abs(u - w * 16) > 1), R["dwood"][2])
        c.put(dr & (np.abs(z - 11) < 1.2) & (np.abs(np.abs(u - w * 16) - w * 8) < 2.5), R["gold"][4])
        # tank
        wat = flat(R["cosmic"], 3.0)
        ml, mr, mt = c.box(0.05, 0.05, w - 0.05, d - 0.05, 22, 52, wat, edge=False, offs=(1.4, 0.0, -1.0))
        u, z = c.plane_l(d - 0.05)
        n = fbm(u / 12.0 + f * 0.25, z / 9.0, 3.0)
        c.put(ml, R["cosmic"].ix(2.2 + (z - 22) / 30.0 * 2.4 + (n - 0.5) * 2.6))
        c.put(ml & (z < 27), R["sand"].ix(3.0 + (hash2(np.floor(u / 2), 1.0) > 0.6) * 1.0))
        for (wx, ph) in ((6, 0), (17, 2), (44, 1)):
            weed = ml & (np.abs(u - wx - np.sin(z * 0.4 + f * 1.57 + ph) * 1.5) < 1.2) & (z < 42 - ph * 3) & (z >= 27)
            c.put(weed, R["lime"][3 + (ph % 2)])
        # axolotl + little shark, swimming
        fx = 14 + ((f * 5) % 20)
        body = ml & (((u - fx) / 6.0) ** 2 + ((z - 38) / 3.0) ** 2 < 1)
        c.put(body, R["pink"].ix(np.where(z > 38, 5.4, 4.2)))
        c.put(ml & (np.abs(u - fx + 6) < 1.5) & (np.abs(z - 38) < 4) & (np.mod(np.floor(z), 2) == 0), R["pink"][3])
        c.put(ml & (np.abs(u - fx + 3) < 0.6) & (np.abs(z - 39) < 0.6), INK)
        sxx = 46 - ((f * 4) % 16)
        sb = ml & (((u - sxx) / 6.5) ** 2 + ((z - 33) / 2.6) ** 2 < 1)
        c.put(sb, R["blue"].ix(np.where(z > 33, 5.0, 6.0)))
        c.put(ml & (np.abs(u - sxx) < 2) & (z > 35) & (z < 38.5 - np.abs(u - sxx)), R["blue"][4])
        c.put(ml & (u > sxx + 6) & (u < sxx + 10) & (np.abs(z - 33) < (u - sxx - 6)), R["blue"][4])
        # bubbles, glass glints, frame
        for (bx, bz) in ((30, 30), (31, 40), (8, 44)):
            c.put(ml & (np.abs(u - bx) < 0.7) & (np.abs(z - (bz + f * 2) % 22 - 28) < 0.7), hx("e8ffff"))
        c.blend(ml & (np.abs(u - z * 0.5 - 4) < 1.3) & (z > 30), hx("ffffff"), 0.5)
        c.put(ml & ((z > 50) | (u < 2.5) | (u > w * 32 - 5.5)), R["iron"][4])
        c.put(mr, R["cosmic"].ix(1.6 + fbm(c.X / 7.0, c.Y / 7.0, 2.0) * 2))
        gx, gy = c.g(52)
        c.put(mt & ((gx < 0.12) | (gx > w - 0.13) | (gy < 0.12) | (gy > d - 0.13)), R["iron"][5])
        lx, ly = c.P(w / 2, d, 38)
        fin(c, "prop_aquarium_%d" % f, a, w, d, light=(lx, ly))


def prop_barrel_crate():
    w = d = 0.6
    c, a = canvas(w, d, 34)
    side, top = c.cyl(w / 2, d / 2, 0.26, 0, 26, planks(R["wood"], 5.0, (99, 100), 3.4, 3.0, axis="v", var=0.9))
    sx, sy = c.P(w / 2, d / 2, 0)
    for zb in (5, 20):
        arc = np.sqrt(np.clip(1 - ((c.X - sx) / (0.26 * 45.25)) ** 2, 0, 1)) * 0.26 * 22.63
        bm = side & (np.abs(c.Y - (sy - zb + arc)) < 1.3)
        c.put(bm, R["iron"].ix(np.where(c.X < sx - 4, 5.0, np.where(c.X < sx + 5, 4.0, 2.6))))
    fin(c, "prop_barrel", a, w, d)
    c, a = canvas(w, d, 24)
    c.box(0.04, 0.04, w - 0.04, d - 0.04, 0, 18, WOOD)
    for pl, (u, z) in (("l", c.plane_l(d - 0.04)), ("r", c.plane_r(w - 0.04))):
        on = (u > 1.3) & (u < (w - 0.04) * 32) & (z > 0) & (z < 18)
        fr = on & ((u < 4.2) | (u > (w - 0.04) * 32 - 3.5) | (z < 3) | (z > 15) | (np.abs(u - 1.3 - z * 0.9) < 1.4))
        c.put(fr & (c.a[:, :, 3] > 0), R["dwood"][3 if pl == "l" else 2])
    fin(c, "prop_crate", a, w, d)


# ------------------------------------------------------------------ portals

PORTAL_STYLES = {
    "": ("purple", "cosmic", "violet"),
    "_t1": ("lime", "teal", "green"),
    "_t2": ("cyan", "blue", "cyan"),
    "_t3": ("pink", "purple", "pink"),
    "_biz": ("amber", "red", "amber"),
}
PORTAL_FP = (1.3, 0.45)


def prop_portal(style=""):
    w, d = PORTAL_FP
    ra, rb, gl = PORTAL_STYLES[style]
    A, B = R[ra], R[rb]
    for f in range(6):
        c, a = canvas(w, d, 104, margin=10)
        c.box(-0.06, 0.0, w + 0.06, d, 0, 5, STONE)
        c.box(0.02, 0.06, 0.3, d - 0.05, 5, 70, STONE, edge=False)
        c.box(w - 0.3, 0.06, w - 0.02, d - 0.05, 5, 70, STONE, edge=False)
        u, z = c.plane_l(d - 0.05)
        uc, zc = w * 16, 70.0
        rr = np.hypot(u - uc, z - zc)
        ro, ri = w * 16 - 0.6, w * 16 - 9.6
        arch = (z >= zc) & (rr < ro) & (rr >= ri)
        ang = np.arctan2(z - zc, u - uc)
        vous = np.floor(ang / (math.pi / 9))
        lv = 3.4 + (hash2(vous, 3.0) - 0.5) * 1.4 + (rr > ro - 2) * 1.0 - (rr < ri + 1.5) * 1.2
        lv = np.where(np.abs(ang / (math.pi / 9) - np.rint(ang / (math.pi / 9))) < 0.07, 1.2, lv)
        c.put(arch, R["stone"].ix(lv))
        # arch depth (top of the ring, seen from above-right)
        u2, z2 = c.plane_l(0.06)
        rr2 = np.hypot(u2 - uc, z2 - zc)
        back = (z2 >= zc) & (rr2 < ro) & (rr2 >= ri) & (c.a[:, :, 3] < 10)
        c.put(back, R["stone"][5])
        # the swirl
        hole = ((np.abs(u - uc) < ri) & (z > 5) & (z < zc)) | ((z >= zc) & (rr < ri))
        zm = 47.0
        pr = np.hypot((u - uc), (z - zm) * 0.8)
        pa = np.arctan2((z - zm) * 0.8, u - uc)
        sw = np.sin(pa * 2 + pr * 0.42 - f * (math.pi / 3))
        sw2 = np.sin(pa * 3 - pr * 0.3 + f * (math.pi / 3) + 1.0)
        lvv = 2.6 + sw * 1.7 + (pr < 7) * 1.6 + (pr < 3.5) * 1.4
        col = np.where((sw2 > 0.55)[..., None], B.ix(lvv + 1.0), A.ix(lvv))
        c.put(hole, col)
        st = hole & (hash2(np.floor(u), np.floor(z), f * 3.0 + 1) > 0.972)
        c.put(st, hx("ffffff"))
        c.put(hole & ((np.abs(u - uc) > ri - 1.2) | ((z >= zc) & (rr > ri - 1.2))), A[6])
        # keystone gem + runes on the pillars
        ks = (np.abs(u - uc) < 4) & (z > zc + ri - 1) & (z < zc + ro + 3)
        c.put(ks, R["gold"].ix(np.where(u < uc, 4.6, 3.2)))
        c.put((np.abs(u - uc) + np.abs(z - (zc + (ri + ro) / 2 + 1)) < 2.6), A[5 + (f % 2)])
        for k in range(5):
            zz = 14 + k * 11
            on = ((f + k) % 6) < 4
            for uu in (5.0, w * 32 - 6.0):
                rm = (np.abs(u - uu) < 1.6) & (np.abs(z - zz) < 2.6) & ((np.abs(u - uu) < 0.6) | (np.abs(z - zz - (k % 2) * 2 + 1) < 0.7))
                c.put(rm & (c.a[:, :, 3] > 0), A[5] if on else R["stone"][1])
        lx, ly = c.P(w / 2, d, 47)
        fin(c, "prop_portal%s_%d" % (style, f), a, w, d, light=(lx, ly))


# ------------------------------------------------------------------ outdoor

def prop_trees():
    w = d = 0.8
    specs = [("leaf", "leaf", 30, 26, 0), ("teal", "leaf", 24, 34, 1), ("pink", "pink", 30, 25, 2)]
    for v, (ra, rb, rx, ry, kind) in enumerate(specs):
        c, a = canvas(w, d, 108, extra_w=14)
        sx, sy = c.P(w / 2, d / 2, 0)
        k = (sy + 4 - c.Y) / 50.0
        tr = (k >= 0) & (k <= 1) & (np.abs(c.X - sx - np.sin(k * 3) * 2) < 6.5 - k * 3.2)
        t = (c.X - sx) / 6.0
        bark = (hash2(np.floor(c.X / 2), np.floor(c.Y / 5), 3.0) > 0.7) * 0.8
        c.put(tr, R["dwood"].ix(np.where(t < -0.3, 4.4, np.where(t < 0.35, 3.2, 2.0)) - bark))
        root = c.ell(sx - 6, sy + 3, 4, 2.5) | c.ell(sx + 6, sy + 4, 4, 2.5)
        c.put(root, R["dwood"][3])
        cy = sy - 64
        if kind == 1:
            for i, (dy, sc) in enumerate(((16, 1.0), (-2, 0.84), (-20, 0.62), (-34, 0.36))):
                c.foliage(sx, cy + dy, rx * sc, ry * 0.42, R[ra], 3.0 + i, 2.6 + i * 0.3)
        else:
            c.foliage(sx - 12, cy + 12, rx * 0.62, ry * 0.6, R[ra], 4.0, 2.4)
            c.foliage(sx + 13, cy + 10, rx * 0.6, ry * 0.58, R[ra], 6.0, 2.2)
            c.foliage(sx, cy, rx * 0.85, ry * 0.85, R[ra], 2.0 + v, 3.0)
            c.foliage(sx - 8, cy - 10, rx * 0.5, ry * 0.5, R[ra], 8.0, 3.6)
        if kind == 2:
            bl = (hash2(np.floor(c.X / 2), np.floor(c.Y / 2), 5.0) > 0.9) & (c.a[:, :, 3] > 0) & (c.Y < sy - 30)
            c.put(bl, hx("fff0f4"))
        if kind == 0:
            fr = (hash2(np.floor(c.X / 3), np.floor(c.Y / 3), 8.0) > 0.965) & (c.a[:, :, 3] > 0) & (c.Y < sy - 34)
            c.put(fr, R["amber"][4])
        fin(c, "prop_tree_%d" % v, a, w, d, shadow_r=0.95)


def prop_bench():
    w, d = 1.6, 0.5
    c, a = canvas(w, d, 34)
    for x in (0.08, w - 0.2):
        c.box(x, 0.05, x + 0.12, d - 0.05, 0, 11, flat(R["iron"], 3), edge=False)
    c.box(0, 0, w, 0.1, 11, 30, WOOD, edge=False)
    u, z = c.plane_l(0.1)
    gap = (np.mod(z - 11, 6) < 1.2) & (z > 12) & (z < 30) & (u > 0) & (u < w * 32)
    c.put(gap & (c.a[:, :, 3] > 0), R["dwood"][1])
    c.box(0, 0.08, w, d, 11, 14, WOOD)
    fin(c, "prop_bench", a, w, d)


def lantern(c, sx, sy, col="amber", s=1):
    """Hanging lantern with the bottom centre at (sx, sy). Returns light point."""
    ir = R["iron"]
    G = R[col] if col in R else R["amber"]
    c.rect(sx - 3, sy - 10, 7, 9, G[5]); c.rect(sx - 2, sy - 8, 5, 5, G[6])
    c.rect(sx - 4, sy - 10, 1, 9, ir[2]); c.rect(sx + 3, sy - 10, 1, 9, ir[2]); c.rect(sx, sy - 10, 1, 9, G[3])
    c.rect(sx - 4, sy - 1, 8, 2, ir[3]); c.rect(sx - 4, sy - 12, 8, 2, ir[3]); c.rect(sx - 2, sy - 14, 4, 2, ir[2])
    return (sx, sy - 6)


def prop_lamp_post():
    w = d = 0.3
    c, a = canvas(w, d, 84, extra_w=10)
    ir = flat(R["iron"], 3.0)
    c.cyl(w / 2, d / 2, 0.13, 0, 5, ir)
    sx, sy = c.P(w / 2, d / 2, 0)
    c.rect(sx - 1, sy - 70, 3, 66, R["iron"][3]); c.rect(sx - 1, sy - 70, 1, 66, R["iron"][5])
    c.rect(sx - 2, sy - 30, 5, 2, R["iron"][4]); c.rect(sx - 2, sy - 8, 5, 3, R["iron"][4])
    c.rect(sx - 1, sy - 74, 12, 2, R["iron"][3]); c.rect(sx + 1, sy - 72, 2, 2, R["iron"][2])
    c.rect(sx + 9, sy - 72, 1, 4, R["iron"][2])
    lp = lantern(c, sx + 9, sy - 54)
    fin(c, "prop_lamp_post", a, w, d, light=lp)


def prop_small_nature():
    c = Cv(30, 40)
    rng = np.random.default_rng(4)
    for i in range(9):
        x = 6 + i * 2 + rng.integers(-1, 2)
        h = int(rng.integers(14, 30))
        for j in range(h):
            xx = x + int(math.sin(j * 0.18 + i) * 1.6)
            c.px(xx, 36 - j, R["grass"][3 + (i % 3)])
        if i % 3 == 0:
            c.rect(x - 1 + int(math.sin(h * 0.18 + i) * 1.6), 36 - h - 4, 3, 6, R["wood"][3])
            c.rect(x - 1 + int(math.sin(h * 0.18 + i) * 1.6), 36 - h - 4, 1, 6, R["wood"][5])
    c.outline(R["leaf"][0])
    save(c, "prop_reeds", (15, 36), footprint=[0, 0])
    w = d = 0.5
    c, a = canvas(w, d, 20)
    sx, sy = c.P(w / 2, d / 2, 0)
    c.ball(sx, sy - 6, 13, 10, R["stone"], 3.2, 2.4)
    c.ball(sx + 7, sy - 1, 6, 5, R["stone"], 3.0, 2.2)
    moss = (c.a[:, :, 3] > 0) & (c.Y < sy - 10) & (vnoise(c.X / 3, c.Y / 3, 2.0) > 0.5)
    c.put(moss, R["grass"][4])
    fin(c, "prop_rock", a, w, d)
    # bush with flowers
    w = d = 0.6
    for v, fl in enumerate(("pink", "gold", "purple")):
        c, a = canvas(w, d, 26, extra_w=4)
        sx, sy = c.P(w / 2, d / 2, 0)
        c.foliage(sx, sy - 9, 15, 11, R["leaf"], 3.0 + v)
        for i in range(6):
            fx = sx - 11 + (i * 9 + v * 5) % 23; fy = sy - 16 + (i * 7 + v * 3) % 12
            c.rect(fx, fy, 2, 2, R[fl][5]); c.px(fx + 2, fy + 1, R[fl][4])
        fin(c, "prop_bush_%d" % v, a, w, d)


def cosmic_disc(c, sx, sy, a, b, f, ramp=R["cosmic"], alt=R["purple"], frames=3):
    dx, dy = (c.X - sx) / a, (c.Y - sy) / b
    r = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    m = r < 1.0
    sw = np.sin(ang * 2 + r * 6.0 - f * (2 * math.pi / frames))
    lv = 2.4 + sw * 1.6 + (r < 0.3) * 1.4 + (r < 0.14) * 1.4 - (r > 0.86) * 1.0
    col = np.where((np.sin(ang * 3 - r * 4 + f) > 0.6)[..., None], alt.ix(lv + 0.6), ramp.ix(lv))
    c.put(m, col)
    c.put(m & (hash2(np.floor(c.X), np.floor(c.Y), f * 5.0 + 2) > 0.975), hx("ffffff"))
    return m


def prop_fountain():
    """The Nexus heart: a stone well holding a slow cosmic whirlpool."""
    w = d = 2.2
    for f in range(3):
        c, a = canvas(w, d, 40)
        mat = cobble(R["stone"], 11.0, 3.6, 5.0, light=(-1, 1), grout=1.0, var=1.2)
        c.cyl(w / 2, d / 2, 1.08, 0, 5, mat)
        side, top = c.cyl(w / 2, d / 2, 0.98, 5, 15, mat)
        sx, sy = c.P(w / 2, d / 2, 15)
        cosmic_disc(c, sx, sy + 1, 0.82 * 45.25, 0.82 * 22.63, f)
        ring = c.ell(sx, sy + 1, 0.82 * 45.25 + 1.5, 0.82 * 22.63 + 1.2) & ~c.ell(sx, sy + 1, 0.82 * 45.25 - 0.5, 0.82 * 22.63 - 0.5)
        c.put(ring & (c.Y < sy + 1), R["stone"][1])
        # floating crystal + orbiting motes
        cyy = sy - 22 + [0, -1, 1][f]
        cm = (np.abs(c.X - sx) / 5.0 + np.abs(c.Y - cyy) / 10.0) < 1
        c.put(cm, R["cyan"].ix(np.where(c.X < sx - 1, 5.6, np.where(c.Y < cyy, 4.2, 3.0))))
        c.put(cm & (np.abs(c.X - sx + 2) < 0.7) & (c.Y < cyy + 2), hx("ffffff"))
        for k in range(4):
            aa = k * math.pi / 2 + f * 0.5
            c.px(sx + math.cos(aa) * 14, cyy + 2 + math.sin(aa) * 5, hx("fff6c8"))
        for k in range(8):
            aa = k * math.pi / 4 + 0.3
            px, py = c.P(w / 2 + math.cos(aa) * 0.98, d / 2 + math.sin(aa) * 0.98, 15)
            if math.sin(aa) + math.cos(aa) > -0.2:
                c.rect(px - 1, py - 3, 3, 3, R["purple" if k % 2 else "cyan"][5])
        fin(c, "prop_fountain_%d" % f, a, w, d, light=(sx, sy - 8))


def prop_stall():
    w, d = 2.2, 0.9
    c, a = canvas(w, d, 96, margin=10)
    c.box(0, 0.1, w, d, 0, 24, WOOD)                                   # counter
    u, z = c.plane_l(d)
    pan = (u > 3) & (u < w * 32 - 3) & (z > 3) & (z < 20) & (np.mod(u - 3, 22) > 2)
    c.put(pan & (c.a[:, :, 3] > 0), R["wood"][2])
    for (x, y) in ((0.02, 0.12), (w - 0.14, 0.12), (0.02, d - 0.14), (w - 0.14, d - 0.14)):
        c.box(x, y, x + 0.12, y + 0.12, 24, 70, DWOOD, edge=False)
    # goods on the counter
    for i, (px, col) in enumerate(((0.35, "cyan"), (0.75, "pink"), (1.15, "gold"), (1.55, "purple"), (1.9, "lime"))):
        sx, sy = c.P(px, 0.55, 24)
        if i % 2 == 0:
            c.rect(sx - 5, sy - 6, 11, 6, R["wood"][2]); c.rect(sx - 5, sy - 6, 11, 1, R["wood"][5])
            for j in range(3):
                c.ball(sx - 3 + j * 3.5, sy - 7, 2.4, 2.4, R[col], 4.0, 2.0)
        else:
            c.rect(sx - 3, sy - 9, 6, 9, R[col][3]); c.rect(sx - 3, sy - 9, 2, 9, R[col][5]); c.rect(sx - 1, sy - 12, 2, 3, R["cream"][4])
    # sloped awning: front edge lower than the back
    aw = Stripes(R["red"], R["cream"], 9.0, 3.6)
    for k in range(40):
        t = k / 39.0
        y = -0.05 + t * (d + 0.35)
        zz = 84 - t * 16
        gx, gy = c.g(zz)
        m = (gx >= -0.12) & (gx < w + 0.12) & (gy >= y - 0.03) & (gy < y + 0.04)
        c.put(m, aw(gx * 32, gy, 0.6 - t * 0.6))
    u, z = c.plane_l(d + 0.3)
    val = (u >= -4) & (u < w * 32 + 4) & (z <= 68) & (z > 60 - np.abs(np.mod(u + 4, 9) - 4.5) * 1.2 + 3)
    c.put(val, aw(u + 4, z, -0.9))
    c.put(val & (z > 66.5), R["gold"][4])
    # sign
    sx, sy = c.P(w / 2, d + 0.3, 76)
    c.rect(sx - 21, sy - 7, 42, 12, R["dwood"][3]); c.rect(sx - 20, sy - 6, 40, 10, R["dwood"][1])
    from core import text_mask
    tm = text_mask("SELL", 9)
    hh, ww = tm.shape
    sub = c.a[int(sy - 5):int(sy - 5) + hh, int(sx - ww // 2):int(sx - ww // 2) + ww]
    sub[tm, :3] = R["gold"][5]
    lp = lantern(c, int(c.P(w, 0.1, 0)[0]) - 4, int(c.P(w, 0.1, 62)[1]))
    fin(c, "prop_stall", a, w, d, light=lp)


def prop_gacha():
    w = d = 0.7
    for v, col in enumerate(("pink", "cyan", "gold")):
        c, a = canvas(w, d, 62)
        body = flat(R[col], 3.2)
        c.box(0.05, 0.05, w - 0.05, d - 0.05, 0, 26, body)
        u, z = c.plane_l(d - 0.05)
        on = (u > 1.6) & (u < (w - 0.05) * 32)
        c.put(on & (np.abs(u - 12) < 4.5) & (np.abs(z - 15) < 4.5), R["iron"][2])
        c.put(on & (np.hypot(u - 12, z - 15) < 2.6), R["gold"][5])
        c.put(on & (u > 18) & (u < 21) & (z > 6) & (z < 12), R["iron"][1])
        c.put(on & (z > 2) & (z < 5) & (u > 5) & (u < 16), R["iron"][1])
        sx, sy = c.P(w / 2, d / 2, 26)
        gm = c.ell(sx, sy - 14, 15, 15)
        c.put(gm, hx("d8f0ff"))
        rng = np.random.default_rng(v + 3)
        for i in range(22):
            bx = sx - 11 + rng.random() * 22; by = sy - 8 - rng.random() * 14 * (1 - abs(bx - sx) / 16)
            cc = R[["pink", "cyan", "gold", "purple", "lime", "red"][rng.integers(0, 6)]]
            bm = c.ball(bx, by, 3, 3, cc, 4.0, 2.2, mask=gm)
        c.blend(gm & (c.ell(sx - 5, sy - 20, 5, 6)) & ~c.ell(sx - 4, sy - 19, 5, 6), hx("ffffff"), 0.9)
        c.blend(gm & ~c.ell(sx, sy - 14, 13.5, 13.5), hx("ffffff"), 0.55)
        c.rect(sx - 6, sy - 32, 12, 4, R[col][4]); c.rect(sx - 6, sy - 32, 12, 1, R[col][6])
        fin(c, "prop_gacha_%d" % v, a, w, d)


def prop_signboard():
    w = d = 0.5
    c, a = canvas(w, d, 30)
    sx, sy = c.P(w / 2, d / 2, 0)
    c.rect(sx - 9, sy - 26, 18, 22, R["dwood"][3]); c.rect(sx - 7, sy - 24, 14, 18, R["iron"][1])
    for i in range(4):
        c.rect(sx - 5, sy - 22 + i * 4, 6 + (i * 5) % 5, 1, R["cream"][5 - (i % 2)])
    c.rect(sx - 9, sy - 4, 2, 6, R["dwood"][2]); c.rect(sx + 7, sy - 4, 2, 6, R["dwood"][2])
    fin(c, "prop_signboard", a, w, d)


def gen_props():
    prop_chair(); prop_sofa(); prop_bookshelf(); prop_table(); prop_floor_lamp(); prop_pendant()
    prop_plants(); prop_cushions(); prop_aquarium(); prop_barrel_crate()
    for s in PORTAL_STYLES:
        prop_portal(s)
    prop_trees(); prop_bench(); prop_lamp_post(); prop_small_nature(); prop_fountain(); prop_stall()
    prop_gacha(); prop_signboard()
