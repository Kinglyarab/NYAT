# Mannequin method: separate clothing pieces drawn for every frame

Test run Dec 22, 2026 (54 Meshy credits, 6 images). Result: works. `test_mix.png` shows a tunic, breastplate, trousers, two pairs of boots, hair and a wizard hat worn in four mixed outfits, all 12 frames.

1. `guide.png`: exact poses from a simple 3D body (`tools/art/mannequin/guide.py`). Columns: idle, step A, pass A, step B, pass B, sit. Rows: front (down-right), back (up-right). Orange = right limbs, blue = left.
2. `body3.png`: the body painted over the guide. **Give the image tool the guide and ONE figure for style.** With an old sheet as a reference it copies that sheet and ignores the guide.
3. `pink.png`: the same body recoloured pink by code.
4. `advA.png`, `B.png`, `C.png`: items drawn on the pink mannequin, two per sheet, chosen so they never touch (top + boots, hat + trousers).
   Name what must stay bare pink, and crop the reference to only the wanted item, or extra clothes creep in.
5. `cut.py`, `build.py`: remove pink and green, split items by colour and height, correct drift (0 to 2 px per frame), stack. No recolouring.

To fix before production: the knight's gloves change between frames (draw gloves as their own item), the sitting frame splits armour wrongly, a few stray edge pixels, a sterner face than the approved one, no fishing pose yet. Purple items sit close to the pink key: use another key colour for them.
