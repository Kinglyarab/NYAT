"""Dev preview: composites a room + props + fake lighting, without the engine."""
import os, sys
import numpy as np
from PIL import Image
import core
from rooms import GLOW

def g2s(gx, gy): return ((gx - gy) * 32.0, (gx + gy) * 16.0)

def compose(room_key, room_png, items, ambient=(0.5, 0.43, 0.6), extra_lights=(), scale=2, out="/tmp/prev/scene.png", bg=(20, 14, 30)):
    M = core.META
    rm = M["rooms"][room_key]
    ox, oy = rm["origin"]
    base = Image.open(os.path.join(core.OUT, room_png + ".png")).convert("RGBA")
    W, H = base.size
    canvas = Image.new("RGBA", (W, H), bg + (255,))
    canvas.alpha_composite(base)
    lights = [(ox + l[0], oy + l[1], GLOW[l[2]] / 255.0, l[3], l[4]) for l in rm.get("lights", [])]
    order = []
    for (name, gx, gy) in items:
        sp = M["sprites"][name]
        fp = sp.get("footprint", [0, 0])
        fx, fy = g2s(gx + fp[0], gy + fp[1])
        cy = g2s(gx + fp[0] / 2, gy + fp[1] / 2)[1]
        order.append((cy, name, ox + fx - sp["anchor"][0], oy + fy - sp["anchor"][1], sp))
    for cy, name, x, y, sp in sorted(order, key=lambda t: t[0]):
        im = Image.open(os.path.join(core.OUT, name + ".png")).convert("RGBA")
        canvas.alpha_composite(im, (int(round(x)), int(round(y))))
        if "light" in sp:
            lights.append((x + sp["light"][0], y + sp["light"][1], np.array([1.0, 0.75, 0.45]), 1.0, 0.8))
    for l in extra_lights:
        lights.append(l)
    a = np.array(canvas).astype(float) / 255.0
    Y, X = np.mgrid[0:H, 0:W]
    L = np.zeros((H, W, 3)) + np.array(ambient)
    for (lx, ly, col, en, sc) in lights:
        d = np.hypot(X - lx, (Y - ly)) / (128.0 * sc)
        L += np.clip(1 - d, 0, 1)[..., None] ** 2 * col * en
    a[:, :, :3] = np.clip(a[:, :, :3] * L, 0, 1)
    im = Image.fromarray((a * 255).astype(np.uint8))
    im = im.resize((W * scale, H * scale), Image.NEAREST)
    im.save(out)
