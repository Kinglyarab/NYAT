# N.Y.A.T Art Bible (v0.70 visual overhaul)

How the game is meant to look and move, the research behind it, and the rules the
art generator (`tools/art/`) and the engine follow. The target is the owner's concept
renders in `docs/references/`: cozy, dreamy-fantasy, ethereal. Lantern-lit timber
rooms and cobbled plazas floating in a starry sky, with glowing cosmic water.

## 1. The look in one paragraph

Warm light against cool shadow. Every scene sits in a violet-blue dusk and is lit by
small warm sources (lanterns, lamps, windows) plus a few magical ones (portals,
crystals, cosmic water). Materials are honest and hand-made: plank floors, half-timbered
plaster walls, cobblestones, striped awnings, brass, clutter. Characters have humanoid
proportions (never chibi), with outfits and gear that read clearly.

> **Status:** everything in the build today is rough-draft placeholder art. The target is
> the concept renders in `docs/references/` and `docs/concepts/`.

## 2. Rules

**Grid and scale**
- 2:1 isometric, 64x32 tiles. `screen = ((gx-gy)*32, (gx+gy)*16 - z)`.
- **New art is double density** (2 art pixels per world unit, 128x64 floor tiles; since v0.83).
  Older rooms and props are single density until replaced, so the two currently mix on
  screen. The logical view is 640x360 and the window scales it by whole numbers only (`stretch/scale_mode="integer"`), camera zoom 1.0. No sprite is
  ever drawn at a fractional scale.
- **No chibi.** Characters are humanoid, locked at 3.5 heads tall on a 104 px master sprite
  (`HANDOFF.md` 4B, `data/avatar_spec.json`). In the game since v0.83.
  Furniture stays sized to a character about one tile wide.

**Colour**
- All colour comes from the ramps in `tools/art/core.py` (`R`, `SKIN`, `HAIR`). Each ramp
  is 7 steps and hue-shifted: shadows drift toward plum/blue and gain saturation,
  highlights drift toward warm yellow. Never darken by adding black.
- Shading is banded (3-5 steps per surface), never a smooth gradient.
- One ink colour for outlines: plum `#241528`, 1 px, outside the silhouette.
  Parts inside a sprite are separated with a darker ramp step, not ink.

**Light direction**
- Key light from the upper-left. Top faces brightest, faces toward +gy (screen
  down-left) mid, faces toward +gx (screen down-right) in shade.
- No pillow shading: round forms are lit as spheres from that direction.

**Lighting in engine** (`scripts/world_base.gd`)
- Art is painted "fully lit". `CanvasModulate` multiplies the scene down to a cool
  dusk (about `0.5, 0.45, 0.68`), then `PointLight2D`s add warm pools back.
- Every light gets a soft additive halo sprite (cheap bloom) and breathes slightly.
- Wall lanterns, windows and neon are baked into room art and listed in
  `meta.json -> rooms.<name>.lights`; scripts call `add_room_lights()`.
- Self-lit things (water, particles, halos) use unshaded materials so they glow
  through the dusk.
- A gentle dusk vignette sits over the world, under the UI.

**Water** (`shaders/water.gdshader`)
- Fishing water is cosmic: a slow spiral in banded palette colours, twinkling stars,
  a lapping shore line. Computed per source pixel so it stays pixel art.
- Each pond has its own palette (`meta.json -> water`).

**Atmosphere**
- Drifting motes everywhere: dust indoors, fireflies and petals outdoors, spores in
  the grotto. Slow, sparse, additive.

**Movement feel** (`scripts/player.gd`, `scripts/dust.gd`)
- Fast to start (~0.12 s), faster to stop. No sliding.
- Walk cycle is 6 frames and advances by distance travelled, so feet never skate.
- Small touches instead of big ones: a 2 px hop when setting off, dust puffs on
  start, stop, sharp turns and footfalls, idle breathing, soft camera follow with a
  little look-ahead. No sprite scaling (it would break the pixel grid).

## 3. Research notes and sources

- **Sprite shading.** Ramps should shift hue as they change value (lighter toward warm, darker
  toward violet) or objects look flat; keep sprites to a small palette.
  [LPC style guide](https://lpc.opengameart.org/static/LPC-Style-Guide/build/styleguide.html),
  [MIT GDG style guide](https://gdg.mit.edu/style-guide),
  [Slynyrd Pixelblog 22](https://www.slynyrd.com/blog/2019/10/21/pixelblog-22-top-down-character-sprites).
- **Isometric pixel art.** The 2:1 line is the foundation; an iso game only needs the
  two diagonal views (front and back) mirrored.
  [Pixel Parmesan: fundamentals of isometric pixel art](https://pixelparmesan.com/fundamentals-of-isometric-pixel-art/).
- **2D lighting.** Godot's 2D lighting is CanvasModulate (ambient) plus PointLight2D
  (additive pools); a neutral radial texture is enough for soft lights.
  [Godot docs: 2D lights and shadows](https://docs.godotengine.org/en/stable/tutorials/2d/2d_lights_and_shadows.html).
  Pair a warm key with a cool complementary ambient for a richer palette, and add rim
  or opposing fill so shadows stay readable.
  [Graveyard Keeper graphics breakdown](https://www.gamedeveloper.com/programming/graveyard-keeper-how-the-graphics-effects-are-made),
  [Dynamic 2D character lighting](https://gamedeveloper.com/programming/dynamic-2d-character-lighting).
- **Game feel.** High acceleration with even higher friction feels responsive without
  feeling stiff; deceleration matters more than acceleration; dust and a soft camera
  catch-up ground a character in the world.
  [Game Feel Tips III](https://gamedeveloper.com/design/game-feel-tips-iii-more-on-smooth-movement),
  [Squeezing more juice out of your game design](https://gamedeveloper.com/design/squeezing-more-juice-out-of-your-game-design-).

## 4. How the art is made

`python3 tools/art/gen_art.py` paints every sprite with code and writes
`assets/art/*.png` + `meta.json`. It is deterministic, so art changes are code changes.

| File | What it paints |
|---|---|
| `core.py` | Palette ramps, noise, materials (planks, plaster, cobble, bricks, shingles), iso box/cylinder/foliage painters, outline |
| `chars_hd.py` | Avatar, 6 clients, Intern, merchant from the approved design: idle, blink, walk x8, sit, fish; expressions, eye colours, recolours |
| `rooms.py` | Room shell, flat-authored wall dressing (windows, shelves, banners, lanterns, neon, vines), the Sanctuary |
| `rooms2.py` | Pond island, Nexus plaza, Crystal Grotto, Tycoon Floor shells, sky backdrops, water masks |
| `props.py` | Furniture, aquarium, portals, trees, benches, lamp posts, well, stall, capsule machines |
| `props2.py` | Four stations, flex chairs, grotto props, guild houses |

Wall art is painted front-on and sheared onto the wall 2:1, which keeps it crisp.
Hand-made art can replace any PNG: keep the file name and its anchor in `meta.json`.

## 5. Honest limits

This is procedural pixel art. It is consistent and matches the references' mood,
materials, proportions and lighting, but it does not have the hand-painted detail of
the concept renders (ornate props, unique character outfits, wings, pets). Reaching
that level needs a pixel artist or an image-generation pass cleaned up by hand, using
this bible as the brief. Biggest gaps: character variety and animation (fishing, emotes),
more furniture, and Tier 3.
