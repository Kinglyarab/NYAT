"""Double-density characters built from the approved avatar (HANDOFF.md 4B).

Source: docs/concepts/avatar/ref_front.png / ref_back.png, 104 px masters. Poses are made by
moving parts of that art by whole pixels (no smoothing), so every frame keeps the approved
design. Drawn in game at half size, one master pixel = one screen pixel at 1280x720.

Recolours are for clients and prove the swap points (hair, eyes, skin, clothes). Faces are a
separate step (`face()`), so expressions and eye colours are data, not new sprites.
"""
import colorsys
import os
import numpy as np
from PIL import Image
from core import META, OUT, ROOT

CW, CH, AX, AY = 128, 144, 64, 136
P, WW = 12, 84                        # working canvas: left margin and width
OX, OY = 44 - P, 34                   # where the working canvas lands on the sprite canvas
SRC = os.path.join(ROOT, "docs/concepts/avatar/ref_%s.png")
HEM = 70                              # first row of the legs
DARK, LASH = (20, 10, 14), (30, 12, 14)
WALK = 8


def load(view):
    a = np.array(Image.open(SRC % view).convert("RGBA"))
    out = np.zeros((112, WW, 4), np.uint8)          # room to move parts about
    out[:a.shape[0], P:P + a.shape[1]] = a
    return out


# ---------------------------------------------------------------- face (front view)
EYES = {"brown": None, "blue": (74, 132, 214), "green": (74, 160, 92), "violet": (148, 96, 214), "amber": (222, 150, 52)}
EXPRESSIONS = ("neutral", "blink", "happy", "surprised", "determined")


def face(a, expr="neutral", eye="brown"):
    a = a.copy()
    def px(pts, c):
        for x, y in pts:
            a[y, x + P] = (*c, 255)
    skin, shade, lip = tuple(a[24, 20 + P, :3]), tuple(a[24, 26 + P, :3]), (120, 62, 52)
    if EYES.get(eye):
        c = np.array(EYES[eye])
        px([(21, 21), (22, 21)], tuple((c * .72).astype(int)))
        px([(21, 22), (22, 22), (21, 23), (22, 23)], tuple(c))
        px([(28, 21), (28, 22)], tuple((c * .8).astype(int)))
    if expr in ("blink", "happy"):
        px([(x, y) for y in range(19, 24) for x in range(19, 23)], skin)
        px([(x, y) for y in range(19, 23) for x in (28, 29)], shade)
        if expr == "blink":
            px([(19, 22), (20, 22), (21, 22), (22, 22), (28, 22), (29, 22)], LASH)
        else:
            px([(19, 22), (20, 21), (21, 21), (22, 22), (28, 21), (29, 22)], LASH)
    if expr in ("happy", "surprised"):
        px([(x, 27) for x in range(22, 28)], skin)
    if expr == "happy":
        px([(22, 26), (27, 26)], lip)
        px([(23, 27), (24, 27), (25, 27), (26, 27)], (110, 34, 40))
    if expr == "surprised":
        px([(24, 26), (25, 26), (24, 27), (25, 27)], (96, 30, 36))
        px([(x, 17) for x in range(18, 23)], skin)
        px([(x, 16) for x in range(18, 22)], LASH)
    if expr == "determined":
        px([(18, 17), (19, 17)], skin)
        px([(18, 16), (19, 16), (20, 17), (21, 18), (22, 18), (23, 18)], LASH)
    return a


# ---------------------------------------------------------------- recolour
def tint(a, mask, hue, sat, gain=1.0):
    """Move masked pixels to a new hue and saturation, keeping their light and dark."""
    rgb = a[..., :3].astype(float) / 255
    for y, x in zip(*np.nonzero(mask)):
        _, _, v = colorsys.rgb_to_hsv(*rgb[y, x])
        r = colorsys.hsv_to_rgb((hue + (0.5 - v) * 0.05) % 1, min(1, sat * (1.15 - v * .4)), min(1, v * gain))
        a[y, x, :3] = [int(c * 255) for c in r]


def recolour(a, look, view="front"):
    a = a.copy()
    h = np.zeros(a.shape[:2]); s = h.copy(); v = h.copy()
    for y, x in zip(*np.nonzero(a[..., 3])):
        h[y, x], s[y, x], v[y, x] = colorsys.rgb_to_hsv(*(a[y, x, :3] / 255.0))
    Y = np.arange(a.shape[0])[:, None] * np.ones(a.shape[1])
    X = np.arange(a.shape[1])[None, :] * np.ones((a.shape[0], 1)) - P
    solid = (a[..., 3] > 0) & (v > .14)
    warm = (h < .12) | (h > .90)
    inface = (Y > 19) & (Y < 33) & (X > 16) & (X < 30) & (view == "front")
    neck = (X > 14) & (Y > 23) & (view == "front")
    skin = solid & warm & (s > .22) & (Y < 70) & (((v >= .60) & (s < .66) & ((Y < 33) | (Y > 53))) | (inface & (v > .34)))
    skin &= ~((Y > 26) & (s < .30) & (v > .75)) | inface
    masks = {
        "top": solid & (h > .40) & (h < .56) & (s > .35) & (Y > 30) & (Y < 72),
        "legs": solid & (h > .48) & (h < .78) & (Y >= 68),
        "hair": solid & (Y < 29) & warm & ~skin & ~inface & ~neck & (s > .24),
        "scarf": solid & ~inface & (Y > 25) & (Y < 42) & (h > .06) & (h < .17) & (s < .50) & (v > .38),
        "skin": skin,
    }
    for part, spec in look.items():
        if part in masks:
            tint(a, masks[part], *spec)
    return a


# ---------------------------------------------------------------- poses
def arm_mask(view, side):
    Y, X = np.mgrid[0:112, 0:WW]; X = X - P
    if side == "near":        # screen left
        edge = np.clip(13 - (Y - 36) * .28, 9, 13) if view == "front" else np.clip(14 - (Y - 38) * .3, 8, 14)
        return (X <= edge) & (Y >= 38) & (Y <= 69)
    return (X >= (32 if view == "front" else 32)) & (Y >= 42) & (Y <= 67)


def shear(part, y0, y1, dx, dy=0):
    """Slide rows sideways, more the further they are from the joint at y0. Reads backwards
    from the result so a stretched limb has no missing rows."""
    out = np.zeros_like(part)
    ty = lambda y: y + dy * min(max((y - y0) / float(y1 - y0), 0), 1)
    src = [ty(y) for y in range(112)]
    for y in range(112):
        q = min(range(112), key=lambda k: (abs(src[k] - y), k))
        if abs(src[q] - y) > 1.01:
            continue
        sx = int(round(dx * min(max((q - y0) / float(y1 - y0), 0), 1)))
        out[y] = np.roll(part[q], sx, axis=0)
    return out


def over(dst, src):
    m = src[..., 3] > 0
    dst[m] = src[m]


def split(a, view):
    up = a.copy(); up[HEM:] = 0
    cut = 20 + P
    legs = []
    for lo, hi in ((0, cut), (cut, WW)):
        L = np.zeros_like(a); L[HEM:, lo:hi] = a[HEM:, lo:hi]
        for y in range(HEM - 9, HEM):               # carry the trousers up under the hem
            L[y, lo:hi] = L[HEM + 2, lo:hi]
        legs.append(L)
    hem = a.copy(); hem[HEM + 2:] = 0; hem[:HEM] = 0
    tunic = (hem[..., 0].astype(int) > hem[..., 2].astype(int) + 14) | (hem[..., :3].sum(2) < 70)
    up[HEM:HEM + 2][tunic[HEM:HEM + 2]] = hem[HEM:HEM + 2][tunic[HEM:HEM + 2]]
    return up, legs


def compose(a, view, pose, i=0):
    up, (left, right) = split(a, view)
    out = np.zeros((112, WW, 4), np.uint8)
    dirv = .5 if view == "front" else -.5           # feet travel along the grid axis
    lift_up = 0
    if pose == "walk":
        ph = i / WALK * 2 * np.pi
        parts = []
        for leg, p, mid, my in ((left, ph, 3, -1), (right, ph + np.pi, -4, 2)):
            fwd = np.cos(p)
            swing = max(0, -np.sin(p))              # foot is in the air on the way forward
            parts.append(shear(leg, HEM, 84, mid + 8 * fwd, my + 8 * fwd * dirv - 5 * swing))
        far, near = (parts[1], parts[0])
        over(out, far); over(out, near)
        lift_up = int(round(1.5 * abs(np.sin(ph))))
        for side, p in (("near", ph + np.pi), ("far", ph)):
            m = arm_mask(view, side)
            arm = np.where(m[..., None], up, 0).astype(np.uint8); up[m] = 0
            sx = 3 * np.cos(p)
            for y in range(44, 68):                 # close the slit an outward swing opens
                xs = np.flatnonzero(m[y] & (arm[y, :, 3] > 0))
                if len(xs):
                    e = xs.max() if side == "near" else xs.min()
                    rng = range(e - 2, e + 1) if side == "near" else range(e, e + 3)
                    for x in rng:
                        if arm[y, x, 3]:
                            up[y, x] = (*DARK, 255)
            arm = shear(arm, 40, 66, sx, -abs(np.cos(p)))
            over(up, arm)
    elif pose == "sit":
        for leg, kx, ky in ((right, 4, 1), (left, 8, -1)):
            if view == "front":                     # knees forward, shins hang from the seat edge
                boot = leg.copy(); boot[:76] = 0
                thigh = np.zeros_like(leg); thigh[HEM + 2:HEM + 12] = leg[HEM + 2:HEM + 12]
                for t in range(kx - 1, kx + 1):
                    over(out, np.roll(thigh, (6 + t // 2, t), axis=(0, 1)))
                over(out, np.roll(boot, (ky, kx), axis=(0, 1)))
            else:
                b = np.zeros_like(leg); b[76:85] = leg[72:81]
                b[85][b[84][:, 3] > 0] = (*DARK, 255); over(out, b)
        lift_up = -9
    else:
        over(out, left); over(out, right)
    if pose == "fish":
        Y, X = np.mgrid[0:112, 0:WW]; X = X - P
        m = (X >= (32 if view == "front" else 31)) & (Y >= (48 if view == "front" else 51)) & (Y <= 66)
        fore = np.where(m[..., None], up, 0).astype(np.uint8); up[m] = 0
        for y in range(48, 68):                     # outline where the arm used to hang
            xs = np.flatnonzero(up[y, :, 3])
            if len(xs) and up[y, xs.max(), :3].sum() > 90:
                up[y, xs.max() + 1] = (*DARK, 255)
        ys, xs = np.nonzero(fore[..., 3])
        r = np.rot90(fore[ys.min():ys.max() + 1, xs.min():xs.max() + 1], 1).copy()
        n = 19                                      # keep the forearm only
        r = r[:, :n]
        y0, x0 = (44, 31 + P) if view == "front" else (46, 31 + P)
        over(up[y0:y0 + r.shape[0], x0:x0 + r.shape[1]], r)
    if pose == "idle" and i == 1:                   # breathe: chest and head sink a pixel
        s = up.copy(); s[1:55] = up[:54]; s[0] = 0; up = s
    moved = np.zeros_like(up)
    if lift_up > 0:
        moved[:-lift_up] = up[lift_up:]
    elif lift_up < 0:
        moved[-lift_up:] = up[:lift_up]
    else:
        moved = up
    over(out, moved)
    return out


def store(a, name, **extra):
    c = np.zeros((CH, CW, 4), np.uint8)
    h = min(112, CH - OY)
    c[OY:OY + h, OX:OX + WW] = a[:h]
    Image.fromarray(c, "RGBA").save(os.path.join(OUT, name + ".png"))
    META["sprites"][name] = {"anchor": [AX, AY], "scale": 0.5, **extra}


def character(prefix, look=None, eye="brown", sit=False, fish=False):
    for view in ("front", "back"):
        a = load(view)
        if look:
            a = recolour(a, look, view)
        f = (lambda e: face(a, e, eye)) if view == "front" else (lambda e: a)
        for i in range(2):
            store(compose(f("neutral"), view, "idle", i), "%s_%s_idle_%d" % (prefix, view, i))
        store(compose(f("blink"), view, "idle"), "%s_%s_blink" % (prefix, view))
        for i in range(WALK):
            store(compose(f("neutral"), view, "walk", i), "%s_%s_walk_%d" % (prefix, view, i))
        if sit:
            store(compose(f("neutral"), view, "sit"), "%s_%s_sit" % (prefix, view))
        if fish:
            store(compose(f("neutral"), view, "fish"), "%s_%s_fish" % (prefix, view))
            store(compose(f("happy"), view, "fish"), "%s_%s_fish_happy" % (prefix, view))


# hue, saturation, brightness gain
CLIENTS = [
    ({"top": (.98, .72, 1.5), "hair": (.70, .30, .75), "legs": (.08, .35, 1.0)}, "blue"),
    ({"top": (.75, .55, 1.5), "hair": (.11, .62, 1.75), "scarf": (.92, .30, 1.0)}, "violet"),
    ({"top": (.10, .75, 1.7), "hair": (.03, .85, 1.6), "legs": (.35, .35, .9)}, "green"),
    ({"top": (.60, .65, 1.6), "hair": (.65, .10, 2.1), "skin": (.05, .55, .72)}, "amber"),
    ({"top": (.33, .55, 1.3), "hair": (.90, .50, 1.7), "scarf": (.13, .60, 1.0)}, "green"),
    ({"top": (.55, .12, 1.8), "hair": (.48, .60, 1.4), "skin": (.04, .60, .55), "legs": (.75, .4, 1.0)}, "brown"),
]
HELPER = {"top": (.80, .60, 1.4), "hair": (.0, .85, 1.7), "skin": (.01, .62, .92), "legs": (.70, .3, .8), "scarf": (.12, .75, 1.0)}


def gen_chars():
    character("avatar", sit=True, fish=True)
    for n, (look, eye) in enumerate(CLIENTS):
        character("client_%d" % n, look, eye)
    character("helper", HELPER, "amber")
    m = load("merchant")
    for i in range(2):
        s = m.copy()
        if i:
            s[1:52] = m[:51]; s[0] = 0
        store(s, "npc_merchant_%d" % i, footprint=[0.4, 0.4])
