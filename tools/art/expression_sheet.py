#!/usr/bin/env python3
"""Draws docs/concepts/avatar/expressions.png: every expression and eye colour, plus sample
recolours, from the approved avatar. Run from the repo root."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFont
import chars_hd as C
F = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 15)
W = Image.new("RGB", (1240, 900), (59, 34, 48)); d = ImageDraw.Draw(W)
def put(a, box, z, x, y, label):
    im = Image.fromarray(a, "RGBA").crop(box); im = im.resize((im.width * z, im.height * z), 0)
    W.paste(im, (x, y), im); d.text((x + 6, y + im.height + 6), label, font=F, fill=(248, 238, 214))
base = C.load("front"); head = (C.P + 2, 0, C.P + 40, 38)
for i, e in enumerate(C.EXPRESSIONS): put(C.face(base, e), head, 6, 20 + i * 242, 14, e)
for i, e in enumerate(C.EYES): put(C.face(base, "neutral", e), head, 6, 20 + i * 242, 284, e + " eyes")
for i, (look, eye) in enumerate(C.CLIENTS):
    put(C.face(C.recolour(base, look), C.EXPRESSIONS[i % 5], eye), (C.P - 2, 0, C.P + 42, 106), 3, 40 + i * 200, 550, "recolour %d" % (i + 1))
W.save("docs/concepts/avatar/expressions.png")
