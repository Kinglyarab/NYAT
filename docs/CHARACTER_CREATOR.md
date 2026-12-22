# Character creator

Every character (player, clients, Intern) is a **look**: plain data naming a body, skin, eyes, expression, one item per slot, and a colour per slot. `scripts/looks.gd` (autoload `Looks`) stacks the layers into one texture, so a character costs one sprite however much it wears.

## What ships (v0.84)

| | |
|---|---|
| Bodies | male, female |
| Haircuts | 8 male + 8 female; all 16 work on either body |
| Hats, tops, bottoms, shoes | 4 each, drawn for both bodies |
| Accessories | gloves 1, wrists 1, glasses 2, back 2 (pack, wings) |
| Expressions | neutral, cheerful, surprised, determined |
| Colours | 10 skin, 10 eye, 15 hair, 16 cloth |

## Files

- `docs/concepts/creator/*.png`: source sheets at true pixel size, green background.
- `tools/art/creator.py`: cuts the sheets into parts, writes `assets/char/*.png` and `char.json`. Rerun after any art change.
- `tools/art/creator_preview.py`: previews looks without the engine.
- `data/creator.json`: slots, layer order, what hides what, palettes, default look.
- `scripts/looks.gd`: colouring, stacking, saved-look repair, NPC cast.
- `scripts/creator_ui.gd`: the screen. It builds its tabs and grids from the data.

## Parts

An item is one or more parts, named `<item>[_m|_f]_<part>`. `_m`/`_f` exist when the item is drawn per body (`fit: true`).

| Part | Moves with | Frames |
|---|---|---|
| `r` | body (bobs with the step) | 1 |
| `o` | body, drawn over the top (pack straps) | 1 |
| `a` | arms | 10 |
| `l` | legs, feet stay planted | 10 |
| `xr`, `xl` | nothing drawn: erases hair under a hat, legs under shoes | 1 / 10 |

Each PNG has 2 rows (front, back) and one column per frame. Its place on the 128x144 canvas is in `char.json`. The `poses` table there picks the leg, arm and face frame and the body height for each pose.

**Colour rule:** a pixel with equal red, green and blue takes the player's colour. Any other pixel keeps its own (buckles, soles, trim). Grey 165 shows the exact colour (200 for skin).

## Add an item to a slot

1. Draw it on the approved body, front and back, on a sheet in `docs/concepts/creator/`. Never change the body's proportions.
2. Add it in `tools/art/creator.py` with `item(id, slot, name, fit=True)` and `emit()` its parts.
3. Run `python3 tools/art/creator.py`, then let Godot import. It appears in the creator by itself.
4. Run the flow test: it checks every item shows on both bodies.

## Add a slot (earrings, capes, held items...)

1. Add it to `slots` in `data/creator.json` (label, optional, palette, thumbnail crop) and give it a default item and colour.
2. Put `<slot>.<part>` in `order_front` and `order_back`.
3. Add items as above. Old saves pick up the default for the new slot.

New files in `assets/char/` need the `Image` importer, not `Texture2D`; `creator.py` writes the `.import` files for you.

## Known rough spots

- A thin dark seam at the knee when long trousers meet low shoes.
- A few stray pixels on the armour breeches from behind.
- Walk, sit and fishing move cut-out parts; they are not hand-drawn frames.
- Hats hide all hair above the brim line, so tall styles flatten under them.
