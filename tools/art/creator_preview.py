"""Engine-free preview of creator looks. Same layer order as scripts/char_look.gd."""
import json, os, sys
import numpy as np
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/char/")
M = json.load(open(D + "char.json"))
FRONT = ["back.r", "body.l", "bottom.l", "shoes.l", "body.r", "bottom.r", "top.r", "back.o", "body.a", "top.a", "gloves.a", "wrist.a", "face.r", "iris.r", "glasses.r", "hair.r", "hat.r"]
BACK = ["body.l", "bottom.l", "shoes.l", "body.r", "bottom.r", "top.r", "body.a", "top.a", "gloves.a", "wrist.a", "glasses.r", "back.r", "hair.r", "hat.r"]
def lut(hexc, ref=165.):
    c = np.array([int(hexc[i:i+2], 16) for i in (0, 2, 4)], float)
    dark = c * np.array([.20, .16, .30]) + np.array([8, 4, 16]); hi = c + (np.array([255, 246, 226]) - c) * .55
    v = np.arange(256)[:, None]
    return np.where(v < ref, dark + (c - dark) * np.clip(v / ref, 0, 1) ** .95, c + (hi - c) * np.clip((v - ref) / (255 - ref), 0, 1))
def files(look):
    g = look["body"]; f = {"body": "body_" + g, "face": "face_%s_%s" % (g, look.get("expr", "neutral")), "iris": "iris_%s_%s" % (g, look.get("expr", "neutral"))}
    for s in ("hair", "hat", "glasses", "top", "bottom", "shoes", "gloves", "wrist", "back"):
        i = look.get(s, "")
        if i: f[s] = i + ("_" + g if M["items"][i].get("fit") else "")
    return f
def render(look, view, pose):
    out = Image.new("RGBA", tuple(M["canvas"])); f = files(look); leg, arm, dy, face = M["poses"][pose]; vi = 0 if view == "front" else 1
    col = look.get("col", {})
    def part(name, k):
        q = M["parts"].get(name + "_" + k)
        if not q: return None
        x, y, w, h, n = q; fr = {"r": 0, "o": 0, "a": arm, "l": leg, "xr": 0, "xl": leg}[k]
        if name.startswith(("face", "iris")): fr = face
        im = Image.open(D + name + "_" + k + ".png").crop((fr * w, vi * h, fr * w + w, vi * h + h))
        c = Image.new("RGBA", out.size); c.paste(im, (x, y)); return np.array(c)
    for L in FRONT if vi == 0 else BACK:
        s, k = L.split(".")
        if s not in f: continue
        a = part(f[s], k)
        if a is None: continue
        t = (a[..., 0] == a[..., 1]) & (a[..., 1] == a[..., 2]) & (a[..., 3] > 0)
        hexc = {"body": look.get("skin", "e0a274"), "iris": look.get("eyes", "6a4428")}.get(s, col.get(s, "4a78c0"))
        a[t, :3] = lut(hexc, 200. if s == "body" else 165.)[a[t, 0]].astype(np.uint8)
        for es, ek in {"hair.r": [("hat", "xr")], "body.l": [("shoes", "xl"), ("bottom", "xl")]}.get(L, []):
            if es in f:
                e = part(f[es], ek)
                if e is not None: a[e[..., 3] > 0] = 0
        im = Image.fromarray(a); c = Image.new("RGBA", out.size); c.paste(im, (0, 0 if k in ("l",) else dy)); out.alpha_composite(c)
    return out
def sheet(cells, path, z=3, cols=8, box=(22, 4, 106, 142)):
    w, h = box[2] - box[0], box[3] - box[1]
    W = Image.new("RGB", (cols * w * z, ((len(cells) - 1) // cols + 1) * h * z), (86, 78, 96))
    for i, (l, v, p) in enumerate(cells):
        im = render(l, v, p).crop(box).resize((w * z, h * z), 0); W.paste(im, (i % cols * w * z, i // cols * h * z), im)
    W.save(path)
