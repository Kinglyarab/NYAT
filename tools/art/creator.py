#!/usr/bin/env python3
"""Character creator parts. Cuts items out of the Meshy sheets in docs/concepts/creator/
(true pixel size, drawn on the same two base bodies) and writes assets/char/.

Run from the repo root:  python3 tools/art/creator.py   (see docs/CHARACTER_CREATOR.md)

Every item becomes up to three parts, which is what makes it follow the animations:
    r  rigid   moves with the body as one piece (hair, hats, torso of a top...)
    a  arms    swings with the arms, 10 frames
    l  legs    steps with the legs, 10 frames
    o  over    rigid, but drawn in front of the top (backpack straps)
plus erase masks (xr, xl): pixels of the layer below that the item hides.
Tintable pixels are stored as pure grey (r = g = b); anything else keeps its own colour.
"""
import colorsys, glob, json, os
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC, OUT = ROOT + "/docs/concepts/creator/", ROOT + "/assets/char/"
W, H, OX, OY = 128, 144, 44, 38       # sprite canvas and where a base body's (0, 0) lands
DARK = (20, 10, 14)
VIEWS = ("front", "back")
HEM = {"front": 62, "back": 64}       # first row that belongs to the legs
CUT = 21                              # column between the two legs
WALK = 8
META = {"items": {}, "parts": {}}
SHEET = {n: np.array(Image.open(SRC + n + ".png").convert("RGB")).astype(int)
         for n in ("base", "hair_m", "hair_f", "fit_m", "fit_f", "acc_m", "acc_f")}
YY, XX = np.mgrid[0:H, 0:W]
by, bx = YY - OY, XX - OX             # body coordinates


def green(a):
    return (a[..., 1] > 118) & (a[..., 1] > a[..., 0] * 1.4) & (a[..., 1] > a[..., 2] * 1.4)


def cell(sheet, x, y):
    """A figure on the sprite canvas. x, y = where the base body was placed on the sheet."""
    s = SHEET[sheet]
    out = np.zeros((H, W, 4), int)
    x0, x1, y0, y1 = x - 11, x + 49, y - 24, y + 104
    if sheet.startswith("fit"):
        x0, x1 = x - 30, x + 70
    if sheet == "base":
        x0, x1 = x - 6, x + 46
    for Y in range(max(0, y0), min(s.shape[0], y1)):
        for X in range(max(0, x0), min(480, x1)):
            p = s[Y, X]
            if not green(p[None])[0]:
                c = p.copy()
                if c[1] > c[0] + 6 and c[1] > c[2] + 6 and c[1] < 190:   # green spill on the outline
                    c = np.array(DARK)
                out[Y - y + OY, X - x + OX] = (*c, 255)
    return out


BODY = {}
for g, xs in (("m", (61, 160)), ("f", (281, 380))):
    for v, x, y in zip(VIEWS, xs, ((99, 100) if g == "m" else (99, 100))):
        BODY[g, v] = cell("base", x, y)


def hsv(a):
    h = np.zeros(a.shape[:2]); s = h.copy(); v = h.copy()
    for y, x in zip(*np.nonzero(a[..., 3])):
        h[y, x], s[y, x], v[y, x] = colorsys.rgb_to_hsv(*(a[y, x, :3] / 255.0))
    return h, s, v


def grow(m, n=1):
    for _ in range(n):
        q = m.copy()
        q[1:] |= m[:-1]; q[:-1] |= m[1:]; q[:, 1:] |= m[:, :-1]; q[:, :-1] |= m[:, 1:]
        m = q
    return m


def changed(fig, g, v):
    b = BODY[g, v]
    d = np.abs(fig[..., :3] - b[..., :3]).sum(2)
    return (fig[..., 3] > 0) & ((b[..., 3] == 0) | (d > 70))


def keys(fig):
    h, s, v = hsv(fig)
    on = (fig[..., 3] > 0) & (v > .16)
    return {"blue": on & (h > .53) & (h < .705) & (s > .28),
            "red": on & ((h > .945) | (h < .025)) & (s > .60),
            "purple": on & (h >= .705) & (h < .90) & (s > .25)}


def near(ch, key, n=3):
    """The key-coloured area plus changed pixels touching it (outline, trim, buckles)."""
    m = key.copy()
    for _ in range(n):
        m |= grow(m) & ch
    return m


def pick(fig, m, tint, mid=165):
    """Cut mask m out of fig; pixels in `tint` go grey, levelled so the main tone = mid."""
    out = np.zeros((H, W, 4), np.uint8)
    out[m] = np.concatenate([fig[m][:, :3], np.full((m.sum(), 1), 255)], 1)
    t = tint & m
    if t.any():
        val = fig[..., :3].max(2).astype(float)
        k = mid / np.percentile(val[t], 60)
        g = np.clip(val * k, 1, 254).astype(np.uint8)
        out[t] = np.stack([g[t]] * 3 + [np.full(t.sum(), 255, np.uint8)], 1)
    un = m & ~t
    same = un & (out[..., 0] == out[..., 1]) & (out[..., 1] == out[..., 2])
    out[same, 2] = np.where(out[same, 2] > 0, out[same, 2] - 1, 1)   # keep true greys untinted
    return out


# ------------------------------------------------------------------ joints
def curve(pts):
    ys, xs = zip(*pts)
    return np.interp(by[:, 0], ys, xs)[:, None]


NEAR = {"front": curve([(30, 11), (37, 12), (45, 9.5), (55, 8.7), (67, 8.6)]),
        "back": curve([(32, 15), (40, 15), (48, 13), (55, 11.4), (62, 9.6), (68, 8.6)])}
FAR = {"front": curve([(36, 29.5), (50, 30.6), (64, 31)]), "back": curve([(34, 31), (50, 31.6), (64, 32)])}


def arms(v):
    n = (bx <= NEAR[v]) & (by >= 29) & (by <= 69)
    f = (bx >= FAR[v]) & (by >= (33 if v == "front" else 34)) & (by <= 66)
    return n, f


def over(dst, src):
    m = src[..., 3] > 0
    dst[m] = src[m]


def shear(p, y0, y1, dx, dy=0):
    out = np.zeros_like(p)
    t = np.clip((np.arange(H) - OY - y0) / float(y1 - y0), 0, 1)
    src = np.arange(H) + dy * t
    for y in range(H):
        q = int(np.argmin(np.abs(src - y)))
        if abs(src[q] - y) <= 1.01:
            out[y] = np.roll(p[q], int(round(dx * t[q])), axis=0)
    return out


def roll(p, dy, dx):
    return np.roll(p, (dy, dx), axis=(0, 1))


def arm_frames(p, v):
    n, f = arms(v)
    A, B = np.where(n[..., None], p, 0).astype(np.uint8), np.where(f[..., None], p, 0).astype(np.uint8)
    out = []
    for i in range(WALK):
        ph = i / WALK * 2 * np.pi
        q = shear(B, 36, 64, 3 * np.cos(ph), -abs(np.cos(ph)))
        over(q, shear(A, 36, 64, 3 * np.cos(ph + np.pi), -abs(np.cos(ph))))
        out.append(q)
    q = B.copy(); over(q, A); out.append(q)                      # standing
    y0 = OY + (43 if v == "front" else 45)                       # fishing: forearm held out
    fore, q = B.copy(), B.copy()
    fore[:y0] = 0; q[y0:] = 0
    x0 = OX + (30 if v == "front" else 31)
    r = np.rot90(fore[y0:y0 + 21, x0:x0 + 11], 1)
    Y, X = OY + (38 if v == "front" else 40), x0 + 1
    over(q[Y:Y + r.shape[0], X:X + r.shape[1]], r)
    over(q, A); out.append(q)
    return out


def leg_frames(p, v):
    hem = OY + HEM[v]
    legs = []
    for side in (bx < CUT, bx >= CUT):
        L = np.where((side & (YY >= hem))[..., None], p, 0).astype(np.uint8)
        for y in range(hem - 7, hem):
            L[y] = L[hem + 1]
        legs.append(L)
    out = []
    d = .5 if v == "front" else -.5
    for i in range(WALK):
        ph = i / WALK * 2 * np.pi
        q = np.zeros((H, W, 4), np.uint8)
        for leg, a, mid, my in ((legs[1], ph + np.pi, -4, 2), (legs[0], ph, 3, -1)):
            fwd, lift = np.cos(a), max(0, -np.sin(a))
            over(q, shear(leg, HEM[v], 78, mid + 8 * fwd, my + 8 * fwd * d - 5 * lift))
        out.append(q)
    q = legs[1].copy(); over(q, legs[0]); out.append(q)          # standing
    q = np.zeros((H, W, 4), np.uint8)                            # sitting
    for leg, kx, ky in ((legs[1], 4, 1), (legs[0], 8, -1)):
        if v == "front":
            boot = leg.copy(); boot[:OY + 69] = 0
            thigh = np.zeros_like(leg); thigh[hem + 1:hem + 9] = leg[hem + 1:hem + 9]
            for t in range(kx - 1, kx + 1):
                over(q, roll(thigh, 6 + t // 2, t))
            over(q, roll(boot, ky, kx))
        else:
            b = np.zeros_like(leg); b[hem + 5:hem + 13] = leg[hem:hem + 8]; over(q, b)
    out.append(q)
    return out


# ------------------------------------------------------------------ output
def emit(name, part, per_view):
    """per_view: [frames for front, frames for back]; trimmed to one shared box."""
    stack = np.stack([np.stack(f) for f in per_view])            # view, frame, H, W, 4
    hit = (stack[..., 3] > 0).any(axis=(0, 1))
    if not hit.any():
        return
    ys, xs = np.nonzero(hit)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    s = stack[:, :, y0:y1, x0:x1]
    sheet = np.concatenate([np.concatenate(list(row), axis=1) for row in s], axis=0)
    fn = "%s_%s" % (name, part)
    Image.fromarray(sheet.astype(np.uint8), "RGBA").save(OUT + fn + ".png")
    META["parts"][fn] = [int(x0), int(y0), int(x1 - x0), int(y1 - y0), int(s.shape[1])]


def item(iid, slot, label, bodies="mf", **kw):
    META["items"][iid] = {"slot": slot, "name": label, "bodies": bodies, **kw}


def widen(p, v):
    """Torso fabric continues a little way under the arms so a swing never opens a hole."""
    n, f = arms(v)
    q = np.where((n | f)[..., None], 0, p).astype(np.uint8)
    for y in range(OY + 38, OY + 70):
        xs = np.flatnonzero(q[y, :, 3])
        if len(xs) < 6:
            continue
        for x, s in ((xs.min(), -1), (xs.max(), 1)):
            under = (n if s < 0 else f)[y]
            if not under[x + s]:
                continue
            for k in range(1, 4):
                if under[x + s * k]:
                    q[y, x + s * k] = q[y, x - s * 2] if k < 3 else (*DARK, 255)
    return q


# ------------------------------------------------------------------ bodies and faces
FACE_EXPR = {"neutral": "Neutral", "happy": "Cheerful", "surprised": "Surprised", "determined": "Determined"}


def paint(a, pts, c):
    for x, y in pts:
        a[y + OY, x + OX] = (*c, 255)


def faces(g):
    """Eyes and mouth as their own layers. The eyes are the approved avatar's, moved to this head."""
    lash, brow, lip = (30, 12, 14), (58, 30, 26), (150, 88, 70)
    white, grey = (240, 236, 222), (188, 192, 194)
    def eyes_open(f, i):
        paint(f, [(x, 16) for x in range(18, 23)], lash)
        paint(f, [(18, 17), (20, 17), (21, 17), (27, 16), (27, 17)], (14, 8, 12))
        paint(f, [(19, 17), (28, 16)], grey)
        paint(f, [(18, 18), (19, 18), (18, 19), (19, 19), (28, 17), (28, 18)], white)
        paint(i, [(20, 18), (21, 18), (27, 18)], (120, 120, 120))
        paint(i, [(20, 19), (21, 19), (20, 20), (21, 20)], (170, 170, 170))
        if g == "f":
            paint(f, [(17, 16), (16, 17), (29, 16)], lash)
    def shut(f, happy):
        pts = [(18, 19), (19, 18), (20, 18), (21, 19), (27, 18), (28, 19)] if happy else \
              [(18, 19), (19, 19), (20, 19), (21, 19), (27, 19), (28, 19)]
        paint(f, pts, lash)
        if g == "f":
            paint(f, [(17, 18)], lash)
    out = {}
    for e in FACE_EXPR:
        row = []
        for state in ("open", "blink", "happy"):
            f = np.zeros((H, W, 4), np.uint8); i = f.copy()
            smile = e == "happy" or state == "happy"
            if state == "open":
                eyes_open(f, i)
            else:
                shut(f, state == "happy")
            bw = range(17, 22) if g == "f" else range(18, 23)
            if e == "surprised":
                paint(f, [(x, 12) for x in bw], brow)
            elif e == "determined":
                paint(f, [(17, 13), (18, 13), (19, 14), (20, 14), (21, 15), (22, 15)], brow)
            else:
                paint(f, [(x, 14 if x != bw[0] or g == "m" else 15) for x in bw], brow)
            if smile:
                paint(f, [(21, 23), (26, 23)], lip); paint(f, [(x, 24) for x in range(22, 26)], (128, 44, 46))
            elif e == "surprised":
                paint(f, [(23, 24), (24, 24), (23, 25), (24, 25)], (112, 38, 42))
            else:
                paint(f, [(x, 24) for x in range(22, 26)], lip)
            row.append((f, i))
        out[e] = row
    return out


def bodies():
    blank = np.zeros((H, W, 4), np.uint8)
    for g in "mf":
        skin = {}
        for v in VIEWS:
            b = BODY[g, v].copy()
            if v == "front":                      # wipe the drawn face; it lives in its own layer
                fill = b[OY + 22, OX + 20].copy()
                for y in range(12, 26):
                    for x in range(16, 29):
                        c = b[y + OY, x + OX]
                        if c[3] and (y < 21 or (y > 22 and x > 20)) and (x < 24 or x > 25 or y > 22):
                            b[y + OY, x + OX] = fill
                b[OY + 15:OY + 20, OX + 29] = (*DARK, 255)
                b[OY + 25, OX + 22:OX + 26] = b[OY + 25, OX + 23]
            h, s, val = hsv(b)
            cloth = (b[..., 3] > 0) & (by > 26) & (by < 80) & (s < .22) & (val > .16)
            cloth |= (b[..., 3] > 0) & (val <= .24) & grow(cloth, 1) & ~grow((s > .3) & (val > .4), 1)
            on = (b[..., 3] > 0) & ~cloth
            skin[v] = pick(b, on, on & (val > .16), 200)
        parts = {"r": [], "a": [], "l": []}
        for v in VIEWS:
            p = skin[v]; n, f = arms(v)
            rigid = p.copy(); rigid[n | f] = 0; rigid[OY + HEM[v]:] = 0
            low = p.copy(); low[n | f] = 0
            parts["r"].append([rigid]); parts["a"].append(arm_frames(p, v)); parts["l"].append(leg_frames(low, v))
        for k, q in parts.items():
            emit("body_" + g, k, q)
        for e, row in faces(g).items():
            emit("face_%s_%s" % (g, e), "r", [[f for f, _ in row], [blank] * 3])
            emit("iris_%s_%s" % (g, e), "r", [[i for _, i in row], [blank] * 3])


# ------------------------------------------------------------------ items
HAIR_M = ["Tousled", "Side part", "Buzz cut", "Undercut", "Spiky", "Curly crop", "Shoulder length", "Man bun"]
HAIR_F = ["Long straight", "Bob", "High ponytail", "Twin braids", "Long waves", "Space buns", "Pixie", "Big curls"]


def hair():
    for g, names in (("m", HAIR_M), ("f", HAIR_F)):
        for c, label in enumerate(names):
            iid, views = "hair_%s%d" % (g, c + 1), []
            for r, v in enumerate(VIEWS):
                sh, col = ("hair_" + g, c)
                if g == "f" and c == 4:
                    sh, col = "acc_f", 0          # the hair sheet's back view came out as braids
                fig = cell(sh, 12 + col * 60, (24, 158)[r])
                k = keys(fig); ch = changed(fig, g, v) & (by < 66)
                m = near(ch, k["blue"], 3) & (by < 66)
                p = pick(fig, m, k["blue"] | (k["purple"] & m), 150)
                hh, s, val = hsv(fig)
                soft = ch & (hh > .50) & (hh < .75) & (s > .05) & (s <= .28) & (by < 30)
                fade = (m & k["blue"] & (s < .50) & (val > .45)) | (soft & grow(m, 5))   # shaved sides
                p[fade] = (95, 95, 95, 130)
                views.append([p])
            emit(iid, "r", views)
            item(iid, "hair", label, home=g)


def hats():
    for iid, label, cols in (("hat_wizard", "Wizard hat", (0, 0)), ("hat_beanie", "Bobble beanie", (1, 1)),
                             ("hat_cap", "Baseball cap", (3, 2)), ("hat_bucket", "Fishing hat", (4, 3))):
        views, er = [], []
        for r, v in enumerate(VIEWS):
            fig = cell("acc_m", 12 + cols[r] * 60, (24, 158)[r])
            k = keys(fig); lim = by < 15
            m = near(changed(fig, "m", v) & lim, k["blue"] & lim, 5)
            views.append([pick(fig, m, k["blue"])])
            cols_on = np.flatnonzero(m.any(0)); low = np.zeros(W, int)
            for x in range(W):
                q = min(max(x, cols_on.min()), cols_on.max())
                while not m[:, q].any():
                    q += 1
                low[x] = np.flatnonzero(m[:, q]).max()
            e = np.zeros((H, W, 4), np.uint8); e[YY <= low[None, :]] = 255
            er.append([e])
        emit(iid, "r", views); emit(iid, "xr", er)
        item(iid, "hat", label)


def limb_item(iid, g, figs, tint, mid=165):
    """An item worn on the arms only (gloves, wristwear)."""
    emit("%s_%s" % (iid, g), "a", [arm_frames(pick(f, m, tint(f)), v) for (f, m), v in zip(figs, VIEWS)])


def accessories():
    at = lambda sh, c, r: cell(sh, 12 + c * 60, (24, 158)[r])
    for g, gl, wr, rnd, star, pack in (("m", 4, 5, (4, 4), (5, 5), 6), ("f", 1, 3, (1, 1), (3, 3), 3)):
        sh = "acc_" + g
        for iid, c in (("gloves_mitts", gl), ("wrist_bangles", wr)):
            figs = []
            for r, v in enumerate(VIEWS):
                f = at(sh, c, r)
                figs.append((f, near(changed(f, g, v) & (by > 44) & (by < 72), keys(f)["red"] & (by > 44), 2)))
            limb_item(iid, g, figs, lambda f: keys(f)["red"])
        for iid, cc in (("glasses_round", rnd), ("glasses_star", star)):
            views = []
            for r, v in enumerate(VIEWS):
                f = at(sh, cc[r], r); h, s, val = hsv(f)
                rows = (by > 13) & (by < 24)
                glass = rows & (h > .5) & (h < .68) & (s < .45) & (s > .08) & (val > .6) & (f[..., 3] > 0)
                frame = keys(f)["blue"] & rows & ~glass
                p = pick(f, near(changed(f, g, v) & rows, frame, 2) | glass, frame)
                p[glass] = (190, 226, 246, 120)
                views.append([p])
            emit("%s_%s" % (iid, g), "r", views)
        behind, straps = [], []
        for r, v in enumerate(VIEWS):
            f = at(sh, pack, r); k = keys(f)["blue"] & (by > 20)
            m = near(changed(f, g, v) & (by > 20), k, 4) & ~(arms(v)[1] & (by > 48))
            m &= ~near(m & (by > 52), keys(f)["red"] & (by > 50), 2)
            p = pick(f, m, k)
            on = m & (BODY[g, v][..., 3] > 0) if v == "front" else np.zeros((H, W), bool)
            a, b = p.copy(), p.copy(); a[on] = 0; b[~on] = 0
            behind.append([a]); straps.append([b])
        emit("back_pack_" + g, "r", behind); emit("back_pack_" + g, "o", straps)
    views = []
    for r, v in enumerate(VIEWS):
        f = at("acc_f", 4, r); k = keys(f)["blue"]
        m = near(changed(f, "f", v), k, 3)
        if v == "front":
            m &= BODY["f", v][..., 3] == 0
        views.append([pick(f, m, k, 190)])
    emit("back_wings", "r", views)
    item("gloves_mitts", "gloves", "Leather gloves", fit=True)
    item("wrist_bangles", "wrist", "Chunky bangles", fit=True)
    item("glasses_round", "glasses", "Round glasses", fit=True)
    item("glasses_star", "glasses", "Star shades", fit=True)
    item("back_pack", "back", "Explorer pack", fit=True)
    item("back_wings", "back", "Fairy wings")


FITS = [("tunic", "Adventurer tunic", "trousers", "Travel trousers", "boots", "Tall boots"),
        ("hoodie", "Cosy hoodie", "cargos", "Baggy cargos", "sneakers", "High-tops"),
        ("vest", "Shirt and waistcoat", "slacks", "Slim slacks", "shoes", "Dress shoes"),
        ("armour", "Light armour", "breeches", "Puffed breeches", "greaves", "Armoured greaves")]


def outfits():
    for c, (t, tl, b, bl, s, sl) in enumerate(FITS):
        for g in "mf":
            P = {k: [] for k in ("tr", "ta", "br", "bl", "sl", "xs", "xb", "xt")}
            skirt = g == "f" and c == 1
            for r, v in enumerate(VIEWS):
                fig = cell("fit_" + g, 40 + c * 115, (18, 150)[r]); K = keys(fig)
                ch = changed(fig, g, v) & (by > 20)
                base = BODY[g, v]; n, f = arms(v)
                shoe_top = 70 if c in (0, 3) else 80
                seeds = np.zeros((H, W), int)
                seeds[(K["blue"] | K["purple"]) & (by < 66)] = 1
                seeds[K["red"] & (by < 60) & (n | f)] = 1                   # armour's undersleeves
                seeds[K["red"] & (seeds == 0) & (by > 48)] = 2
                seeds[(K["purple"] | K["blue"]) & (by >= shoe_top - 4) & (by > 66)] = 3
                lab = seeds.copy()
                for _ in range(9):                                          # hand trim and outline out
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        nb = roll(lab, dy, dx)
                        lab = np.where((lab == 0) & ch & (nb > 0), nb, lab)
                lab[(n | f) & (lab == 2) & (by < 62)] = 1
                T, B, S = lab == 1, lab == 2, lab == 3
                # tops
                top = pick(fig, T, (K["blue"] | K["red"] | K["purple"]) & T)
                P["tr"].append([widen(top, v)]); P["ta"].append(arm_frames(top, v))
                # bottoms: carry the cloth up to the waist under whatever top is worn
                bot = widen(pick(fig, B, K["red"] & B), v)
                body = (base[..., 3] > 0) & ~n & ~f
                rows = [y for y in range(OY + 50, OY + 74) if (bot[y, :, 3] > 0).sum() >= 14]
                y0 = rows[0] + 3
                src = np.flatnonzero(bot[y0, :, 3])
                for y in range(OY + 47, y0):
                    for x in np.flatnonzero(body[y]):
                        if y < rows[0] + 3 or bot[y, x, 3] == 0:
                            bot[y, x] = bot[y0, src[np.argmin(np.abs(src - x))]]
                if c == 0:                                                  # trousers go on inside the boots
                    lum = base[..., :3].max(2)
                    for side, end in ((bx < CUT, 90 if v == "front" else 92), (bx >= CUT, 82 if v == "front" else 87)):
                        ys = np.flatnonzero(((B & K["red"]) & side & (by > 60)).sum(1) >= 5).max() - 4
                        for y in range(ys, OY + end):
                            for x in np.flatnonzero(side[y]):
                                if base[y, x, 3]:
                                    g_ = int(np.clip(lum[y, x] * .74, 1, 254))
                                    bot[y, x] = (g_, g_, g_, 255) if lum[y, x] > 80 else (*DARK, 255)
                                elif y > ys + 1:
                                    bot[y, x] = 0
                if skirt:
                    P["br"].append([bot]); P["bl"].append([np.zeros_like(bot)] * 10)
                else:
                    waist = bot.copy(); waist[OY + HEM[v]:] = 0
                    P["br"].append([waist]); P["bl"].append(leg_frames(bot, v))
                # shoes, and the bare foot they replace
                P["sl"].append(leg_frames(pick(fig, S, (K["purple"] | K["blue"]) & S), v))
                e = np.zeros((H, W, 4), np.uint8)
                for side in (bx < CUT, bx >= CUT):                          # from each shoe's collar down
                    rows_ = np.flatnonzero((S & side).sum(1) >= 5)
                    if len(rows_):
                        e[(base[..., 3] > 0) & side & (YY >= rows_.min() + 2)] = 255
                P["xs"].append(leg_frames(e, v))
                e = np.zeros((H, W, 4), np.uint8)
                e[(base[..., 3] > 0) & (fig[..., 3] == 0) & (by > 52) & (by < 86) & ~n & ~f] = 255
                P["xb"].append(leg_frames(e, v))
            for key, name in (("tr", t), ("ta", t)):
                emit("top_%s_%s" % (name, g), key[1], P[key])
            emit("bottom_%s_%s" % (b, g), "r", P["br"]); emit("bottom_%s_%s" % (b, g), "l", P["bl"])
            emit("bottom_%s_%s" % (b, g), "xl", P["xb"])
            emit("shoes_%s_%s" % (s, g), "l", P["sl"]); emit("shoes_%s_%s" % (s, g), "xl", P["xs"])
        item("top_" + t, "top", tl, fit=True)
        extra = {"name_f": "Pleated skirt"} if c == 1 else {}
        item("bottom_" + b, "bottom", bl, fit=True, **extra)
        item("shoes_" + s, "shoes", sl, fit=True)


IMPORT = """[remap]

importer="image"
type="Image"
"""


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in glob.glob(OUT + "*.png"):
        os.remove(f)
    bodies(); hair(); hats(); accessories(); outfits()
    for f in glob.glob(OUT + "*.import"):
        if not os.path.exists(f[:-7]):
            os.remove(f)
    for f in glob.glob(OUT + "*.png"):
        if not os.path.exists(f + ".import"):
            open(f + ".import", "w").write(IMPORT)
    # pose table: [leg frame, arm frame, body dy, face: 0 open / 1 blink / 2 happy]
    poses = {"idle_0": [8, 8, 0, 0], "idle_1": [8, 8, 1, 0], "blink": [8, 8, 0, 1], "sit": [9, 8, 9, 0],
             "fish": [8, 9, 0, 0], "fish_happy": [8, 9, 0, 2]}
    for i in range(WALK):
        poses["walk_%d" % i] = [i, i, -int(round(1.5 * abs(np.sin(i / WALK * 2 * np.pi)))), 0]
    META.update(canvas=[W, H], anchor=[64, 136], poses=poses, pose_order=sorted(poses),
                expressions=[[k, v] for k, v in FACE_EXPR.items()])
    json.dump(META, open(OUT + "char.json", "w"), indent=1, sort_keys=True)
    print("wrote %d parts for %d items" % (len(META["parts"]), len(META["items"])))


if __name__ == "__main__":
    main()
