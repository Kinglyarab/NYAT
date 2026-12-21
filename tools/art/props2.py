"""Tycoon stations, flex chairs, grotto dressing and the Nexus guild house."""
import math

import numpy as np

from core import (Cv, Iso, Ramp, R, INK, hx, hash2, vnoise, fbm, flat, planks, plaster, cobble, bricks,
                  shingles, Stripes, save, text_mask)
from props import canvas, fin, legs, lantern, WOOD, DWOOD, STONE, pot

BRASS = flat(R["gold"], 3.0)
IRON = flat(R["iron"], 3.0)


# ------------------------------------------------------------------ stations

def station_quantum():
    """Quantum Synthesizer: brass-bound arcane console with a tube of bottled starlight."""
    w, d = 1.5, 1.0
    for f in range(4):
        c, a = canvas(w, d, 96, margin=8)
        c.box(0, 0, w, d, 0, 6, STONE)
        c.box(0.06, 0.06, w - 0.06, d - 0.06, 6, 30, WOOD)
        u, z = c.plane_l(d - 0.06)
        on = (u > 2) & (u < (w - 0.06) * 32) & (z > 6) & (z < 30)
        c.put(on & ((np.abs(z - 8) < 1.2) | (np.abs(z - 28) < 1.2) | (np.abs(u - 3.5) < 1.2) | (np.abs(u - (w - 0.06) * 32 + 2) < 1.2)), R["gold"][4])
        for k, dx in enumerate((10, 20, 30)):          # dials
            dm = on & (np.hypot(u - dx, z - 19) < 3.6)
            c.put(dm, R["cream"][5])
            c.put(dm & (np.hypot(u - dx, z - 19) > 2.6), R["gold"][3])
            aa = f * 0.9 + k * 1.3
            c.put(on & (np.hypot(u - dx - math.cos(aa) * 1.5, z - 19 - math.sin(aa) * 1.5) < 0.9), R["red"][3])
        for k in range(3):                              # rune keys
            c.put(on & (np.abs(u - 38 - k * 3) < 1.0) & (np.abs(z - 14 - ((f + k) % 3) * 3) < 1.0), R["cyan"][5])
        # glass tube of energy
        tx, ty = 0.5, 0.5
        c.cyl(tx, ty, 0.3, 30, 34, BRASS)
        sx, sy = c.P(tx, ty, 34)
        aw, bw = 0.26 * 45.25, 0.26 * 22.63
        tube = (np.abs(c.X - sx) < aw) & (c.Y < sy + np.sqrt(np.clip(1 - ((c.X - sx) / aw) ** 2, 0, 1)) * bw) & (c.Y > sy - 44)
        t = (c.X - sx) / aw
        wob = np.sin((c.Y + f * 6) * 0.35 + t * 3)
        lv = 3.4 + wob * 1.3 - np.abs(t) * 1.6 + (np.abs(t + 0.5) < 0.12) * 2.0
        c.put(tube, R["cyan"].ix(lv))
        bub = tube & (hash2(np.floor(c.X / 2), np.floor((c.Y + f * 5) / 2), 3.0) > 0.93)
        c.put(bub, hx("ffffff"))
        c.put(c.ell(sx, sy - 44, aw, bw), R["cyan"][5])
        c.cyl(tx, ty, 0.3, 78, 82, BRASS)
        tsx, tsy = c.P(tx, ty, 82)
        c.ball(tsx, tsy - 5, 5, 5, R["gold"], 3.4, 2.4)
        # side crystal on an arm
        ax, ay = c.P(1.15, 0.5, 30)
        c.rect(ax - 1, ay - 24, 3, 24, R["gold"][3]); c.rect(ax - 1, ay - 24, 1, 24, R["gold"][5])
        cy0 = ay - 34 + [0, -1, -2, -1][f]
        cm = (np.abs(c.X - ax) / 5.0 + np.abs(c.Y - cy0) / 8.0) < 1
        c.put(cm, R["purple"].ix(np.where(c.X < ax - 1, 5.4, np.where(c.Y < cy0, 4.0, 2.8))))
        fin(c, "station_quantum_%d" % f, a, w, d, light=(sx, sy - 22))


def station_reception():
    """Intake Desk: a cosy front desk with a bell, ledgers and a number lantern."""
    w, d = 1.6, 0.8
    for f in range(4):
        c, a = canvas(w, d, 70, margin=8)
        c.box(0, 0.1, w, d, 0, 26, WOOD)
        c.box(-0.04, 0.06, w + 0.04, d + 0.04, 26, 29, DWOOD)
        u, z = c.plane_l(d)
        on = (u > 1) & (u < w * 32) & (z > 0) & (z < 26)
        pan = on & (u > 4) & (u < w * 32 - 4) & (z > 4) & (z < 22) & (np.mod(u - 4, 15) > 2)
        c.put(pan, R["wood"][2])
        tm = text_mask("TAKE A NUMBER", 7)
        hh, ww = tm.shape
        # sign plate sheared onto the front face
        for j in range(ww):
            for i in range(hh):
                if tm[i, j]:
                    px, py = c.P((6 + j) / 32.0, d, 18 - i)
                    c.px(px, py, R["gold"][5])
        # desk-top things
        bx, by = c.P(0.35, 0.5, 29)
        c.ball(bx, by - 3, 5, 4, R["gold"], 3.6, 2.4); c.rect(bx - 1, by - 9, 2, 2, R["gold"][5]); c.rect(bx - 6, by, 12, 2, R["dwood"][2])
        if f == 1:
            c.px(bx - 8, by - 8, hx("ffffff")); c.px(bx + 8, by - 9, hx("ffffff")); c.px(bx, by - 13, hx("ffffff"))
        lx, ly = c.P(0.85, 0.4, 29)
        c.rect(lx - 7, ly - 5, 14, 5, R["cream"][5]); c.rect(lx - 7, ly - 5, 14, 1, R["cream"][6]); c.rect(lx, ly - 5, 1, 5, R["cream"][3])
        for k in range(3):
            c.rect(lx - 5, ly - 4 + k, 4, 1, R["cream"][2])
        c.rect(lx + 6, ly - 13 - (f % 2), 1, 10, R["cream"][4]); c.rect(lx + 5, ly - 16 - (f % 2), 3, 4, R["pink"][5])   # quill
        px0, py0 = c.P(1.3, 0.35, 29)
        for k in range(4):
            c.rect(px0 - 6 + (k % 2), py0 - 3 - k * 2, 12, 2, R["cream"][5 - (k % 2)])
        # number lantern on a post
        qx, qy = c.P(1.5, 0.75, 29)
        c.rect(qx - 1, qy - 22, 2, 22, R["iron"][3])
        lantern(c, qx, qy - 22, "cyan" if f % 2 == 0 else "teal")
        fin(c, "station_reception_%d" % f, a, w, d, light=(qx, qy - 28))


def station_slime():
    """Slime Vat: a bubbling copper cauldron of friendly green goo."""
    w = d = 1.2
    for f in range(4):
        c, a = canvas(w, d, 96, margin=8)
        c.cyl(w / 2, d / 2, 0.56, 0, 6, STONE)
        cop = Ramp("3a1420", "642028", "923c2c", "c06434", "e09448", "f8c870", "fff0b8")
        side, top = c.cyl(w / 2, d / 2, 0.5, 6, 50, flat(cop, 3.0))
        sx, sy = c.P(w / 2, d / 2, 6)
        A = 0.5 * 45.25
        # belly bulge shading + rivet bands
        zz = sy + np.sqrt(np.clip(1 - ((c.X - sx) / A) ** 2, 0, 1)) * 0.5 * 22.63 - c.Y
        for zb in (6, 38):
            bm = side & (np.abs(zz - zb) < 2.0)
            c.put(bm, R["gold"].ix(np.where(c.X < sx - 6, 5.0, np.where(c.X < sx + 8, 3.6, 2.4))))
            c.put(bm & (np.mod(np.floor(c.X), 6) == 0) & (np.abs(zz - zb) < 1.0), R["gold"][1])
        # glass gauge window
        gm = side & (np.abs(c.X - sx + 8) < 4) & (zz > 14) & (zz < 32)
        c.put(gm, R["lime"].ix(np.where(zz < 20 + f * 2, 4.4, 1.4)))
        c.put(gm & (np.abs(c.X - sx + 10) < 0.7), hx("e8ffd0"))
        tsx, tsy = c.P(w / 2, d / 2, 50)
        sl = c.ell(tsx, tsy, 0.44 * 45.25, 0.44 * 22.63)
        n = fbm(c.X / 7.0 + f * 0.6, c.Y / 4.0, 3.0, 2)
        c.put(sl, R["lime"].ix(3.4 + (n - 0.5) * 4.0))
        for k, (bx, by, br) in enumerate(((-9, -2, 4), (7, 2, 3), (0, -5, 3), (-2, 5, 4))):
            ph = (f + k) % 4
            if ph < 3:
                r = br * (0.5 + ph * 0.3)
                bm = c.ell(tsx + bx, tsy + by - ph, r, r * 0.8)
                c.put(bm, R["lime"][5]); c.px(tsx + bx - 1, tsy + by - ph - 1, hx("ffffff"))
        # drips over the lip and a ladle
        for k, dx in enumerate((-14, 5, 15)):
            ln = 4 + ((f + k * 2) % 4) * 2
            c.rect(tsx + dx, tsy + 8 - abs(dx) * 0.2, 2, ln, R["lime"][4]); c.px(tsx + dx, tsy + 8 - abs(dx) * 0.2 + ln, R["lime"][5])
        c.rect(tsx + 8, tsy - 22, 2, 20, R["dwood"][4]); c.rect(tsx + 8, tsy - 22, 1, 20, R["dwood"][6])
        fin(c, "station_slime_%d" % f, a, w, d, light=(tsx, tsy))


def station_pylon():
    """Containment Pylon: a rune-stone holding a hovering violet crystal."""
    w = d = 0.6
    for f in range(4):
        c, a = canvas(w, d, 98, margin=8, extra_w=6)
        c.box(0, 0, w, d, 0, 6, STONE)
        c.box(0.1, 0.1, w - 0.1, d - 0.1, 6, 46, STONE, edge=False)
        c.box(0.04, 0.04, w - 0.04, d - 0.04, 46, 51, BRASS)
        u, z = c.plane_l(d - 0.1)
        for k in range(4):
            rm = (np.abs(u - w * 16) < 3) & (np.abs(z - 14 - k * 8) < 2.4) & ((np.abs(u - w * 16) < 0.7) | (np.abs(z - 14 - k * 8 - (k % 2) + 0.5) < 0.7))
            c.put(rm & (c.a[:, :, 3] > 0), R["purple"][5 if (k + f) % 4 != 0 else 6])
        sx, sy = c.P(w / 2, d / 2, 51)
        cy0 = sy - 26 + [0, -1, -2, -1][f]
        cm = (np.abs(c.X - sx) / 7.0 + np.abs(c.Y - cy0) / 13.0) < 1
        c.put(cm, R["purple"].ix(np.where(c.X < sx - 2, 5.6, np.where(c.Y < cy0 - 2, 4.4, np.where(c.X < sx + 2, 3.4, 2.4)))))
        c.put(cm & (np.abs(c.X - sx + 3) < 0.7) & (c.Y < cy0), hx("ffffff"))
        for k in range(2):                               # orbiting rings
            ry = cy0 + (k * 2 - 1) * 7
            ph = f * (math.pi / 2) + k * 1.2
            ring = (np.abs(((c.X - sx) / 12.0) ** 2 + ((c.Y - ry) / 3.4) ** 2 - 1) < 0.22)
            front = c.Y > ry
            c.put(ring & (front | ~cm), R["gold"].ix(np.where(np.cos(np.arctan2(c.Y - ry, c.X - sx) - ph) > 0.4, 6.0, 4.0)))
        fin(c, "station_pylon_%d" % f, a, w, d, light=(sx, cy0))


# ------------------------------------------------------------------ flex chairs

def chair_throne():
    w = d = 0.85
    c, a = canvas(w, d, 96, margin=8)
    vel = flat(R["red"], 3.0)
    gold = flat(R["gold"], 3.2)
    c.box(0, 0, w, d, 0, 5, gold)
    c.box(0.06, 0.06, w - 0.06, d - 0.06, 5, 18, vel)
    c.box(0.0, 0.0, 0.2, d, 18, 84, gold, edge=False)          # tall back
    u, z = c.plane_r(0.2)
    pad = (u > 4) & (u < d * 32 - 4) & (z > 22) & (z < 76)
    c.put(pad & (c.a[:, :, 3] > 0), R["red"].ix(2.6 + (np.mod(np.floor(u / 6) + np.floor(z / 6), 2) == 0) * 0.8))
    c.put(pad & (np.mod(u, 6) < 1) & (np.mod(z, 6) < 1) & (c.a[:, :, 3] > 0), R["gold"][5])
    c.box(0.2, 0.0, w, 0.16, 18, 30, gold, edge=False)          # arms
    c.box(0.2, d - 0.16, w, d, 18, 30, gold, edge=False)
    # crown finial
    sx, sy = c.P(0.1, d / 2, 84)
    for k, dx in enumerate((-12, -6, 0, 6, 12)):
        hgt = 8 if k % 2 == 0 else 5
        c.rect(sx + dx - 2, sy - hgt + abs(dx) * 0.25, 4, hgt, R["gold"][4]); c.rect(sx + dx - 2, sy - hgt + abs(dx) * 0.25, 1, hgt, R["gold"][6])
        c.rect(sx + dx - 1, sy - hgt - 2 + abs(dx) * 0.25, 2, 2, R["red" if k % 2 == 0 else "cyan"][5])
    fin(c, "chair_throne", a, w, d, light=(sx, sy - 6))


def chair_crescent():
    # moon (anchor = between the tips, where the ropes hang from)
    c = Cv(70, 64)
    cx, cy, Rm = 35.0, 30.0, 24.0
    outer = (c.X - cx) ** 2 + (c.Y - cy) ** 2 < Rm * Rm
    inner = (c.X - cx) ** 2 + (c.Y - cy + 13) ** 2 < (Rm - 3) ** 2
    moon = outer & ~inner
    halo = ~moon & ((c.X - cx) ** 2 + (c.Y - cy) ** 2 < (Rm + 5) ** 2) & ~inner
    c.a[halo, :3] = hx("ffe9a0"); c.a[halo, 3] = 60
    nx, ny = (c.X - cx) / Rm, (c.Y - cy) / Rm
    lv = 4.0 - nx * 1.6 - ny * 0.4 + (ny > 0.6) * -1.0
    c.put(moon, R["gold"].ix(lv))
    crater = moon & (fbm(c.X / 6.0, c.Y / 6.0, 2.0) > 0.66)
    c.put(crater, R["gold"].ix(lv - 1.2))
    for ex in (28, 38):                                 # sleepy eyes
        for k in range(6):
            c.px(ex + k, 43 + (1 if 0 < k < 5 else 0), R["gold"][0])
    c.px(30, 48, hx("f2a07a")); c.px(42, 48, hx("f2a07a")); c.px(35, 50, R["gold"][0]); c.px(36, 50, R["gold"][0])
    k = (c.Y - 2) / 17.0
    cap = (k > 0) & (k < 1) & (np.abs(c.X - 5 - k * 10) < 1 + k * 6)
    c.put(cap, R["purple"].ix(np.where(c.X - 5 - k * 10 < 0, 4.4, 3.0)))
    c.ball(4.5, 3, 3.4, 3.2, R["cream"], 5.0, 1.6)
    keep = c.a[:, :, 3].copy()
    c.outline(INK, only=(keep < 30))
    save(c, "chair_crescent_moon", (35, 50))
    # swing
    L = 62
    s = Cv(44, L + 14)
    for yy in range(L):
        s.px(8 - yy * 2 / L, yy, R["cream"][4 if yy % 6 else 2]); s.px(36 + yy * 2 / L, yy, R["cream"][4 if yy % 6 else 2])
    s.rect(2, L, 40, 5, R["purple"][4]); s.rect(2, L, 40, 1, R["purple"][6]); s.rect(2, L + 4, 40, 1, R["purple"][2])
    for i in range(5):
        s.px(6 + i * 8, L + 2, hx("fff6c8"))
    s.outline(INK)
    save(s, "chair_crescent_swing", (22, 0), seat=[22, L])
    # nebula cloud
    n = Cv(80, 36)
    for (px, py, rx, ry) in ((20, 21, 14, 9), (60, 21, 14, 9), (40, 17, 18, 11), (32, 25, 14, 7), (50, 25, 14, 7)):
        n.ball(px, py, rx, ry, R["cloud"], 3.0, 2.6)
    st = (hash2(np.floor(n.X), np.floor(n.Y), 3.0) > 0.96) & (n.a[:, :, 3] > 0)
    n.put(st, hx("ffffff"))
    n.outline(R["purple"][0])
    save(n, "chair_crescent_cloud", (40, 30), footprint=[0.8, 0.8])


# ------------------------------------------------------------------ grotto

def crystal(c, sx, sy, hgt, wid, ramp, lean=0.0):
    for j in range(int(hgt)):
        k = j / hgt
        ww = max(1.0, wid * (1 - k ** 1.6))
        x = sx + lean * j
        c.rect(x - ww, sy - j, ww, 1, ramp[5]); c.rect(x, sy - j, ww, 1, ramp[3])
        c.px(x - ww, sy - j, ramp[6]); c.px(x + ww - 1, sy - j, ramp[2])
    c.px(sx + lean * hgt, sy - hgt, hx("ffffff"))


def grotto_props():
    w = d = 0.7
    for v, rp in enumerate(("cyan", "purple", "pink")):
        c, a = canvas(w, d, 66, extra_w=6)
        sx, sy = c.P(w / 2, d / 2, 0)
        c.ball(sx, sy - 1, 17, 8, R["slate"], 2.6, 2.2)
        for (dx, hg, wd, ln) in ((-10, 26, 4, -0.25), (9, 30, 4.5, 0.22), (-3, 22, 3.5, -0.08), (3, 52, 6.5, 0.04), (-7, 14, 3, -0.4)):
            crystal(c, sx + dx, sy - 2, hg, wd, R[rp], ln)
        fin(c, "prop_crystal_%d" % v, a, w, d, light=(sx, sy - 28))
    c = Cv(40, 32)
    for (mx, mh, r) in ((12, 10, 6), (22, 16, 8), (30, 7, 5)):
        c.rect(mx - 1, 28 - mh, 3, mh, R["cream"][4]); c.rect(mx - 1, 28 - mh, 1, mh, R["cream"][6])
        cap = c.ell(mx + 0.5, 28 - mh, r, r * 0.7) & (c.Y < 28 - mh + 1)
        c.put(cap, R["teal"].ix(4.4 - (c.X - mx) / r * 1.4))
        c.px(mx - 2, 28 - mh - 2, hx("ffffff")); c.px(mx + 2, 28 - mh - 3, hx("e0fff0"))
    c.outline(INK)
    save(c, "prop_mushrooms", (20, 28), footprint=[0, 0], light=[21, 14])
    w = d = 0.5
    c, a = canvas(w, d, 60)
    sx, sy = c.P(w / 2, d / 2, 0)
    k = (sy + 4 - c.Y) / 58.0
    m = (k >= 0) & (k <= 1) & (np.abs(c.X - sx - np.sin(k * 5) * 1.5) < 12 * np.clip(1 - k, 0, 1) ** 0.8 + 1)
    t = (c.X - sx) / np.maximum(12 * np.clip(1 - k, 0, 1) ** 0.8 + 1, 1)
    c.put(m, R["slate"].ix(3.0 + np.where(t < -0.3, 1.4, np.where(t < 0.3, 0.2, -1.0)) - (np.mod(np.floor(c.Y / 6), 2) == 0) * 0.6))
    fin(c, "prop_stalagmite", a, w, d)
    w = d = 0.3
    c, a = canvas(w, d, 84, extra_w=8)
    sx, sy = c.P(w / 2, d / 2, 0)
    c.cyl(w / 2, d / 2, 0.13, 0, 5, flat(R["slate"], 3.6))
    c.rect(sx - 1, sy - 62, 3, 60, R["slate"][4]); c.rect(sx - 1, sy - 62, 1, 60, R["slate"][6])
    c.rect(sx - 5, sy - 64, 11, 3, R["slate"][3])
    crystal(c, sx, sy - 65, 15, 5, R["teal"], 0.0)
    fin(c, "prop_crystal_lamp", a, w, d, light=(sx, sy - 72))


# ------------------------------------------------------------------ guild house (Nexus backdrop)

def prop_house():
    """Half-timbered house for the back of the plaza. Front faces +gy, gable roof."""
    for v, (w, d, roofr, sign) in enumerate(((3.4, 2.4, "blue", "TRADE PLAZA"), (2.8, 2.2, "red", "GUILD"))):
        wall_h = 78
        c, a = canvas(w, d, 170, margin=12)
        plas = plaster(R["plaster"], 4.2, 3.0 + v)
        c.box(0, 0, w, d, 0, 12, cobble(R["stone"], 11.0, 3.4, 2.0, light=(-1, 1), grout=1.1), edge=False)
        ml, mr, mt = c.box(0, 0, w, d, 12, wall_h, plas, edge=False, offs=(1.0, 0.0, -1.4))
        beam = R["dwood"]
        lights = []
        for face, (u, z), U in (("l", c.plane_l(d), w * 32), ("r", c.plane_r(w), d * 32)):
            fm = ml if face == "l" else mr
            sh = 0.0 if face == "l" else -1.2
            n = max(2, int(round(U / 44)))
            b = (z > wall_h - 6) | ((z > 12) & (z < 17)) | (np.abs(z - 46) < 2.5)
            for i in range(n + 1):
                b |= np.abs(u - i * U / n) < 3.0
            for i in range(n):
                uc = (i + 0.5) * U / n
                b |= (np.abs(np.abs(u - uc) - (z - 46) * 0.62) < 2.2) & (z > 48) & (z < wall_h - 6) & (i % 2 == 0)
            c.put(fm & b, beam.ix(3.0 + sh + (hash2(np.floor(u / 2), np.floor(z / 4), 4.0) > 0.7) * -0.6))
            for i in range(n):
                uc = (i + 0.5) * U / n
                if face == "l" and i == n // 2:
                    dm = fm & (np.abs(u - uc) < 9) & (z > 12) & (z < 44)
                    c.put(dm, R["wood"].ix(3.2 + (np.mod(np.floor(u), 5) == 0) * -1.6))
                    c.put(dm & (np.abs(u - uc - 5) < 1.2) & (np.abs(z - 28) < 1.2), R["gold"][5])
                    continue
                if i % 2 == 1 or face == "r":
                    for z0 in (22, 54):
                        wm_ = fm & (np.abs(u - uc) < 6.5) & (z > z0) & (z < z0 + 16)
                        c.put(wm_, R["amber"].ix(4.6 - np.abs(u - uc) * 0.25 + (z - z0) * 0.06))
                        c.put(wm_ & ((np.abs(u - uc) < 0.8) | (np.abs(z - z0 - 8) < 0.8) | (np.abs(u - uc) > 5.5) | (z < z0 + 1.2) | (z > z0 + 14.8)), beam[2])
                        box_ = fm & (np.abs(u - uc) < 8) & (z > z0 - 4) & (z <= z0)
                        c.put(box_, R["wood"][3])
                        c.put(fm & (np.abs(u - uc) < 8) & (z > z0) & (z < z0 + 4) & (hash2(np.floor(u), np.floor(z), 1.0 + i) > 0.45), R["leaf"][4])
                        c.put(fm & (np.abs(u - uc) < 8) & (z > z0 + 1) & (z < z0 + 5) & (hash2(np.floor(u / 2), np.floor(z / 2), 3.0 + i) > 0.8), R["pink"][5])
                        pxl = c.P(uc / 32.0, d, z0 + 8) if face == "l" else c.P(w, uc / 32.0, z0 + 8)
                        lights.append(pxl)
        # gable roof: ridge runs along gx at the middle of d
        rf = shingles(R[roofr], 9.0, 6.0, 3.2, 2.0)
        rise = 46
        over = 0.28
        steps = 90
        for k in range(steps):                         # back slope first, then front slope over it
            t = k / (steps - 1.0)
            y = -over + t * (d / 2 + over)
            zz = wall_h - over * rise / (d / 2) + t * (rise + over * rise / (d / 2))
            gx, gy = c.g(zz)
            m = (gx >= -over) & (gx < w + over) & (gy >= y - 0.04) & (gy < y + 0.04)
            c.put(m, rf(gx * 32, t * 60, 1.4))
        # gable end wall (on the +gx side)
        u, z = c.plane_r(w)
        gab = (u >= 0) & (u < d * 32) & (z >= wall_h) & (z < wall_h + rise * (1 - np.abs(u - d * 16) / (d * 16)))
        c.put(gab, R["plaster"].ix(2.6 + (fbm(u / 20.0, z / 16.0, 5.0) > 0.6) * 0.6))
        c.put(gab & ((np.abs(u - d * 16) < 2.2) | (np.abs(z - wall_h - 2) < 2.2)), beam[2])
        rw = gab & (np.hypot(u - d * 16, z - wall_h - 16) < 6)
        c.put(rw, R["amber"][5]); c.put(rw & ((np.abs(u - d * 16) < 0.8) | (np.abs(z - wall_h - 16) < 0.8)), beam[2])
        for k in range(steps):
            t = k / (steps - 1.0)
            y = d / 2 + t * (d / 2 + over)
            zz = wall_h + rise - t * (rise + over * rise / (d / 2))
            gx, gy = c.g(zz)
            m = (gx >= -over) & (gx < w + over) & (gy >= y - 0.04) & (gy < y + 0.04)
            c.put(m, rf(gx * 32, 60 + t * 70, 0.4 if t > 0.05 else 2.0))
            if k == steps - 1:
                c.put(m, R[roofr][1])
        # barge board on the gable edge
        edge = (u >= -over * 32) & (u < d * 32 + over * 32) & (np.abs(z - (wall_h + rise * (1 - np.abs(u - d * 16) / (d * 16)))) < 2.2)
        c.put(edge & (z > wall_h - 10), beam[3])
        # chimney
        chx, chy = 0.6, d / 2 - 0.5
        c.box(chx, chy, chx + 0.4, chy + 0.4, wall_h + rise - 20, wall_h + rise + 12, bricks(R["stone"], 8, 5, 3.2, 3.0), edge=True)
        # hanging sign over the door
        sx, sy = c.P(w / 2, d, 60)
        tm = text_mask(sign, 8)
        hh, ww = tm.shape
        for j in range(ww + 10):
            px, py = c.P(w / 2 + (j - ww / 2 - 5) / 32.0, d + 0.02, 0)
            c.rect(px, sy - 6 + (py - c.P(w / 2, d + 0.02, 0)[1]), 1, hh + 8, R["dwood"][1])
            c.px(px, sy - 6 + (py - c.P(w / 2, d + 0.02, 0)[1]), R["dwood"][5])
        for j in range(ww):
            for i in range(hh):
                if tm[i, j]:
                    px, py = c.P(w / 2 + (j - ww / 2) / 32.0, d + 0.02, 62 - i)
                    c.px(px, py, R["gold"][5])
        # string of lanterns along the eave
        lps = []
        for i in range(int(w * 2)):
            gx0 = 0.25 + i * 0.5
            px, py = c.P(gx0, d + over, wall_h - over * rise / (d / 2) - 4 - 3 * math.sin(i * math.pi))
            col = ["amber", "pink", "cyan", "gold"][i % 4]
            c.rect(px - 1, py, 3, 4, R[col][5]); c.px(px, py + 1, R[col][6]); c.px(px, py - 1, R["iron"][2])
            lps.append([int(px), int(py + 2)])
        c.outline(INK)
        m = (c.gx > -0.1) & (c.gx < w + 0.35) & (c.gy > -0.1) & (c.gy < d + 0.35) & (c.a[:, :, 3] < 10)
        c.a[m, :3] = INK; c.a[m, 3] = 70
        save(c, "prop_house_%d" % v, a, footprint=[w, d],
             lights=[[int(p[0]), int(p[1])] for p in lights], lanterns=lps)


def gen_props2():
    station_quantum(); station_reception(); station_slime(); station_pylon()
    chair_throne(); chair_crescent(); grotto_props(); prop_house()
