#!/usr/bin/env python3
"""NYAT art generator v2. Bakes every sprite into assets/art/*.png plus meta.json
(anchors, footprints, light points, room origins and room light lists).

Run from the repo root:  python3 tools/art/gen_art.py

    core.py    palette ramps, noise, materials, isometric painters
    chars_hd.py  double-density avatar, clients, helper, merchant, from the approved design
    rooms.py   room shell + flat-authored wall dressing, the Sanctuary
    rooms2.py  pond island, Nexus plaza, Crystal Grotto, Tycoon Floor, skies
    props.py   furniture, portals, plants, plaza dressing
    props2.py  stations, flex chairs, grotto props, guild houses

Real art can replace any PNG one by one: keep the file name and its anchor.
"""
import glob
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import core
import chars_hd
import rooms
import rooms2
import props
import props2


def main():
    for f in glob.glob(os.path.join(core.OUT, "*.png")):
        os.remove(f)
    chars_hd.gen_chars()
    rooms.sanctuary_room()
    rooms2.gen_rooms2()
    props.gen_props()
    props2.gen_props2()
    core.write_meta()
    print("wrote %d sprites to %s" % (len(glob.glob(os.path.join(core.OUT, "*.png"))), core.OUT))


if __name__ == "__main__":
    main()
