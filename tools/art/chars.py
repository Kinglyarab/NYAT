"""PLACEHOLDER characters. These came out chibi (~2.3 heads), which the owner has ruled out:
the game uses humanoid proportions (3.5 heads, see data/avatar_spec.json). Replace, do not extend.

Two drawn views, mirrored in game for the other two facings:
    front = facing screen down-right (SE)      back = facing screen up-right (NE)
Frames per view: idle_0..1 (breathing), walk_0..5, sit.
Canvas 48x64, feet anchor (24, 60).
"""
import numpy as np

from core import Cv, Ramp, R, SKIN, INK, hx, save

CW, CH, AX, AY = 48, 64, 24, 60

HAIR = {
    "brown": Ramp("2a1626", "4a2630", "6e3c34", "96583c", "bc7c4c", "dca468"),
    "black": Ramp("14101e", "221a34", "342a50", "4a4070", "6a6498", "9494c0"),
    "blonde": Ramp("6a3a28", "a4662c", "d49a3c", "f2c858", "fce48c", "fff6c8"),
    "silver": Ramp("4a4468", "7a7498", "a8a4c4", "ccc8e0", "e8e6f4", "ffffff"),
    "pink": Ramp("5a1c48", "94306a", "cc508c", "f080ac", "fcb0cc", "ffe0ec"),
    "violet": Ramp("241848", "3c2878", "5c40ac", "8464d8", "b090f4", "dcc8ff"),
    "teal": Ramp("0c2c3c", "14505c", "1e7c80", "3cb0a0", "7cdcc0", "c4f8e0"),
    "red": Ramp("3a1020", "6c1a28", "a42c2c", "d85034", "f48448", "fcc080"),
}
LEATHER = Ramp("1e1220", "3a1f28", "5a3230", "7e4a38", "a06a48", "c49060", "e0b880")
EYE = hx("2a1634")


def band(c, mask, ramp, cx, hw, base=3.0, flip=False):
    """Cylinder-ish cel shading across x: lit on the left, shade on the right."""
    t = (c.X - cx) / hw
    if flip:
        t = -t
    lv = np.where(t < -0.5, 1.0, np.where(t < 0.3, 0.0, -1.0))
    c.put(mask, ramp.ix(base + lv))


def rbox(c, x, y, w, h, r=1):
    """Rounded-corner box mask."""
    m = c.box_mask(x, y, w, h)
    if r > 0:
        for (qx, qy) in ((x, y), (x + w - 1, y), (x, y + h - 1), (x + w - 1, y + h - 1)):
            m &= ~c.box_mask(qx, qy, 1, 1)
    return m


def draw_char(view, spec, pose):
    c = Cv(CW, CH)
    front = view == "front"
    sk = SKIN[spec.get("skin", 0)]
    hair = HAIR[spec.get("hair", "brown")]
    top = R[spec.get("top", "teal")]
    pants = R[spec.get("pants", "iron")]
    boots = spec.get("boots", LEATHER)
    boots = R[boots] if isinstance(boots, str) else boots
    acc = R[spec.get("accent", "gold")]
    style = spec.get("style", "short")
    hat = spec.get("hat", "")
    extra = spec.get("extra", "")

    bob = pose.get("bob", 0)
    sit = pose.get("sit", False)
    by = bob + (6 if sit else 0)          # body offset
    hy = by + pose.get("head", 0)         # head offset
    legs = pose.get("legs", ((0, 0), (0, 0)))   # per leg: (dx, lift)
    arms = pose.get("arms", (0, 0))             # per arm: dy

    # ---- cape / long hair behind the body (front view)
    if front and style == "long":
        m = rbox(c, 13, 24 + hy, 22, 20, 2)
        band(c, m, hair, 24, 11, 2.0)
    if front and extra == "cape":
        m = rbox(c, 14, 35 + by, 20, 16, 1)
        band(c, m, acc, 24, 10, 2.0)

    # ---- legs + boots
    for i, lx in enumerate((18, 25)):
        dx, lift = legs[i]
        if sit:
            x0 = lx + 2
            m = c.box_mask(x0, 52, 5, 4)
            band(c, m, pants, x0 + 2.5, 2.5, 3.0)
            bm = rbox(c, x0 - 0 + (0 if i == 0 else 0), 55, 6, 5, 1)
            band(c, bm, boots, x0 + 3, 3, 3.0)
            c.put(bm & (c.Y >= 59), boots[1])
            continue
        y0 = 47 + bob
        y1 = 55 - lift
        m = c.box_mask(lx + dx, y0, 5, max(1, y1 - y0))
        band(c, m, pants, lx + dx + 2.5, 2.5, 3.0 - (0.8 if lift > 1 else 0))
        bx = lx + dx - (1 if i == 0 else 0)
        bm = rbox(c, bx, y1 - 1, 6, 6, 1)
        band(c, bm, boots, bx + 3, 3, 3.0 - (0.8 if lift > 1 else 0))
        c.put(bm & (c.Y >= y1 + 4), boots[1])            # sole
        c.put(bm & (c.Y < y1) & (c.Y >= y1 - 1), boots[4])   # cuff

    # ---- torso
    ty = 34 + by
    tm = rbox(c, 17, ty, 14, 11, 1) | c.box_mask(16, ty + 9, 16, 5 if not sit else 4)
    band(c, tm, top, 24, 8, 3.0)
    c.put(tm & (c.Y < ty + 2), top[2])                       # shadow under the head
    hem = tm & (c.Y >= ty + 13)
    c.put(hem, top.ix(np.where(c.X < 21, 3.0, 2.0))[hem] if False else top[2])
    c.put(tm & (c.Y >= ty + 9) & (c.Y < ty + 11), acc.ix(np.where(c.X < 22, 4.0, 3.0)))   # belt
    if front:
        c.put(c.box_mask(23, ty + 9, 2, 2), acc[5])          # buckle
        if extra == "apron":
            am = c.box_mask(19, ty + 3, 10, 11)
            band(c, am, R["cream"], 24, 6, 4.0)
        if extra == "vest":
            vm = tm & ((c.X < 21) | (c.X >= 27)) & (c.Y < ty + 9)
            band(c, vm, LEATHER, 24, 8, 3.0)
    else:
        if extra == "cape":
            m = rbox(c, 16, ty, 16, 16, 1)
            band(c, m, acc, 24, 8, 3.0)
            c.put(m & (np.mod(np.floor(c.X), 4) == 1) & (c.Y > ty + 4), acc[2])
        elif extra == "pack" or extra == "vest":
            m = rbox(c, 19, ty + 2, 10, 9, 1)
            band(c, m, LEATHER, 24, 5, 3.0)
            c.put(c.box_mask(19, ty + 5, 10, 1), LEATHER[1])
            c.put(c.box_mask(23, ty + 6, 2, 2), acc[4])

    # ---- arms + hands
    for i, ax0 in enumerate((13, 31)):
        dy = arms[i]
        ay0 = 35 + by + (0 if dy <= 0 else 0)
        am = rbox(c, ax0, ay0, 4, 9 + dy, 1)
        band(c, am, top, ax0 + 2, 2, 3.0 - (0.0 if i == 0 else 0.7))
        c.inline(am, 0.8)
        hm = rbox(c, ax0, ay0 + 9 + dy, 4, 3, 1)
        c.put(hm, sk[3 if i == 0 else 2])

    # ---- scarf
    if extra == "scarf" or spec.get("scarf"):
        sr = R[spec.get("scarf", "cream")]
        sm = rbox(c, 16, 32 + hy, 16, 5, 1)
        band(c, sm, sr, 24, 8, 4.0)
        if front:
            tail = c.box_mask(27, 36 + hy, 4, 6)
            band(c, tail, sr, 29, 2, 3.0)
        else:
            tail = c.box_mask(20, 36 + hy, 4, 7)
            band(c, tail, sr, 22, 2, 3.0)

    # ---- head
    hcx, hcy = 24.0, 22.5 + hy
    head = c.ell(hcx, hcy, 12.2, 11.4)
    # skin first (sphere shaded), hair on top
    c.ball(hcx, hcy, 12.2, 11.4, sk, base=2.6, gain=1.5)
    hair_m = c.ell(hcx, hcy - 1.0, 13.0, 12.0)
    if front:
        fx = c.X - (hcx + 1.0)
        fringe = 20.5 + hy + 1.6 * np.abs(np.mod(fx + 2.5, 7.0) - 3.5) / 3.5
        if style == "spiky":
            fringe = 19.5 + hy + 2.6 * np.abs(np.mod(fx + 1.5, 5.0) - 2.5) / 2.5
        if style == "part":
            fringe = 18.0 + hy + np.abs(fx - 3.0) * 0.55
        face = c.ell(hcx + 0.8, hcy + 3.6, 10.4, 8.2) & (c.Y > fringe)
        side = (np.abs(c.X - hcx) > 10.2) & (c.Y < hcy + 6)      # sideburn locks
        hm = (hair_m & ~face) | (head & side)
        hm &= (c.Y < hcy + 7.5) | (np.abs(c.X - hcx) > 10.2) & (c.Y < hcy + 9)
    else:
        hm = hair_m | head
        if style in ("long",):
            hm |= rbox(c, 13, int(hcy), 22, 20, 2)
        cheek = c.ell(hcx + 10.2, hcy + 4.5, 2.2, 3.4) & head
    nx = (c.X - hcx) / 13.0
    ny = (c.Y - (hcy - 1.0)) / 12.0
    nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
    d = (-0.5 * nx - 0.62 * ny + 0.6 * nz) / 0.997
    lv = 2.4 + d * 2.3
    # strand texture + glossy ring
    strand = (np.mod(np.floor(c.X + (c.Y - hcy) * 0.35), 4) == 0) & (ny > -0.2)
    lv = lv - strand * 0.7
    ring = (np.abs(ny + 0.42 + 0.10 * np.cos(nx * 3.0)) < 0.075) & (nx > -0.72) & (nx < 0.3)
    lv = np.where(ring, lv + 1.6, lv)
    c.put(hm, hair.ix(lv))
    if front:
        fm = face & head
        # shadow cast by the fringe, soft side shadow
        c.put(fm & (c.Y <= fringe + 1.0), sk[2])
        c.put(fm & (c.X > hcx + 8.2), sk[2])
        ey = int(25 + hy)
        for ex in (19, 27):
            c.rect(ex, ey, 3, 4, EYE)
            c.px(ex, ey, hx("ffffff"))
            c.px(ex + 1, ey + 3, spec.get("eye", hx("6a4ad0")))
            c.px(ex + 2, ey + 3, spec.get("eye", hx("6a4ad0")))
        c.px(17, ey + 4, hx("f09090")); c.px(18, ey + 4, hx("f09090"))
        c.px(30, ey + 4, hx("f09090")); c.px(31, ey + 4, hx("f09090"))
        c.px(24, ey + 5, sk[1]); c.px(25, ey + 5, sk[1])
    else:
        c.put(cheek & ~rbox(c, 13, int(hcy), 22, 20, 2) if style == "long" else cheek, sk[2])
    if style == "pony":
        px0 = 9 if front else 33
        pm = c.ell(px0 + 2.5, hcy + 6, 3.4, 7.5)
        c.ball(px0 + 2.5, hcy + 6, 3.4, 7.5, hair, base=2.4, gain=1.8)
    if style == "buns":
        for bx in (13.0, 35.0):
            c.ball(bx, hcy - 9.0, 4.2, 4.0, hair, base=2.6, gain=2.0)

    # ---- hats
    if hat == "wizard":
        hr = R[spec.get("hat_col", "purple")]
        cone_h = 15.0
        ty0 = hcy - 9.0
        k = np.clip((ty0 - c.Y) / cone_h, 0, 1)
        cxk = hcx + 0.5 + k * k * 6.0
        cone = (np.abs(c.X - cxk) < 10.5 * (1 - k) + 0.8) & (c.Y < ty0 + 1) & (c.Y > ty0 - cone_h)
        t = (c.X - cxk) / np.maximum(10.5 * (1 - k) + 0.8, 1)
        c.put(cone, hr.ix(3.0 + np.where(t < -0.4, 1.0, np.where(t < 0.3, 0.0, -1.0))))
        bandm = cone & (c.Y > ty0 - 3.5)
        c.put(bandm, acc.ix(np.where(c.X < hcx, 4.0, 3.0)))
        brim = c.ell(hcx, ty0 + 1.5, 16.0, 4.6)
        c.put(brim & ~cone, hr.ix(np.where(c.Y < ty0 + 1.5, 4.0, np.where(c.X < hcx + 4, 3.0, 2.0))))
        c.put(brim & ~cone & (c.Y > ty0 + 4.2), hr[1])
        if front:
            c.px(hcx - 1, ty0 - 2, acc[6])
    elif hat == "beanie":
        hr = R[spec.get("hat_col", "blue")]
        bm = c.ell(hcx, hcy - 2.5, 13.0, 10.5) & (c.Y < hcy - 3.0)
        c.ball(hcx, hcy - 2.5, 13.0, 10.5, hr, base=3.0, gain=2.0, mask=c.Y < hcy - 3.0)
        cuff = c.ell(hcx, hcy - 2.5, 13.4, 10.5) & (c.Y >= hcy - 6.0) & (c.Y < hcy - 2.0)
        c.put(cuff, hr.ix(np.where(np.mod(np.floor(c.X), 3) == 0, 3.0, 4.6)))
        c.ball(hcx + 1, hcy - 13.5, 3.0, 3.0, R["cream"], base=4.0, gain=2.0)
    elif hat == "hood":
        hr = top
        bm = c.ell(hcx, hcy - 0.5, 13.6, 12.6)
        hole = c.ell(hcx + 0.8, hcy + 2.6, 9.6, 8.6) if front else np.zeros_like(bm)
        nx2 = (c.X - hcx) / 13.6
        ny2 = (c.Y - hcy + 0.5) / 12.6
        dd = -0.5 * nx2 - 0.62 * ny2 + 0.6 * np.sqrt(np.clip(1 - nx2 ** 2 - ny2 ** 2, 0, 1))
        c.put(bm & ~hole, hr.ix(3.0 + dd * 2.2))
        if not front:
            c.put(bm & (np.abs(c.X - hcx) < 0.6) & (c.Y > hcy - 6), hr[2])
    elif hat == "horns":
        for sx_, fl in ((14.0, -1), (34.0, 1)):
            for j in range(6):
                c.rect(sx_ + fl * j * 0.6 - 1, hcy - 9 - j, 3 - (j // 3), 1, R["cream"][5 - (j // 3)])
    elif hat == "crown":
        cm = c.box_mask(17, hcy - 13.5, 14, 4)
        c.put(cm, R["gold"].ix(np.where(c.X < 23, 5.0, 4.0)))
        for tx in (17, 21, 24, 27, 30):
            c.px(tx, hcy - 14.5, R["gold"][5])
        c.px(24, hcy - 12, R["red"][4])

    c.outline(INK)
    return c


def poses():
    walk = []
    bobs = [0, 1, -1, 0, 1, -1]
    legs = [((1, 0), (-1, 2)), ((0, 0), (0, 3)), ((-1, 0), (1, 1)),
            ((-1, 2), (1, 0)), ((0, 3), (0, 0)), ((1, 1), (-1, 0))]
    arms = [(-1, 1), (0, 0), (1, -1), (1, -1), (0, 0), (-1, 1)]
    for i in range(6):
        walk.append({"bob": bobs[i], "legs": legs[i], "arms": arms[i]})
    return {
        "idle_0": {},
        "idle_1": {"head": 1, "arms": (1, 1)},
        **{"walk_%d" % i: walk[i] for i in range(6)},
        "sit": {"sit": True},
    }


PLAYER = {"skin": 0, "hair": "brown", "style": "short", "top": "teal", "pants": "iron",
          "accent": "gold", "extra": "scarf", "scarf": "cream"}

CLIENTS = [
    {"skin": 1, "hair": "black", "style": "part", "top": "red", "pants": "iron", "accent": "gold", "extra": "vest"},
    {"skin": 0, "hair": "blonde", "style": "long", "top": "purple", "pants": "blue", "accent": "pink", "hat": "wizard", "hat_col": "purple"},
    {"skin": 2, "hair": "violet", "style": "buns", "top": "pink", "pants": "purple", "accent": "cyan", "extra": "apron"},
    {"skin": 3, "hair": "silver", "style": "spiky", "top": "blue", "pants": "slate", "accent": "amber", "extra": "cape"},
    {"skin": 0, "hair": "red", "style": "pony", "top": "grass", "pants": "wood", "accent": "gold", "hat": "beanie", "hat_col": "teal"},
    {"skin": 1, "hair": "teal", "style": "short", "top": "cream", "pants": "teal", "accent": "red", "hat": "horns"},
]
MERCHANT = {"skin": 1, "hair": "silver", "style": "part", "top": "gold", "pants": "dwood", "accent": "red",
            "extra": "apron", "hat": "crown"}


HELPER = {"skin": 3, "hair": "red", "style": "spiky", "top": "purple", "pants": "iron", "accent": "gold",
          "extra": "apron", "hat": "horns", "eye": hx("ffd45a")}


def gen_chars():
    names = []
    ps = poses()
    for view in ("front", "back"):
        for pn, pose in ps.items():
            n = "avatar_%s_%s" % (view, pn)
            save(draw_char(view, PLAYER, pose), n, (AX, AY))
            names.append(n)
    for k, spec in enumerate(CLIENTS):
        for view in ("front", "back"):
            for pn, pose in ps.items():
                if pn == "sit":
                    continue
                n = "client_%d_%s_%s" % (k, view, pn)
                save(draw_char(view, spec, pose), n, (AX, AY))
                names.append(n)
    for view in ("front", "back"):
        for pn, pose in ps.items():
            if pn != "sit":
                save(draw_char(view, HELPER, pose), "helper_%s_%s" % (view, pn), (AX, AY))
    for i in range(2):
        save(draw_char("front", MERCHANT, ps["idle_%d" % i]), "npc_merchant_%d" % i, (AX, AY), footprint=[0.4, 0.4])
    return names
