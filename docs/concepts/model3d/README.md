# 3D model route: test (Dec 22, 2026, 40 Meshy credits)

Owner's idea. `adv3d.png` (approved adventurer, enlarged) -> Meshy image-to-3D in A-pose (30) -> remesh to 40k triangles (5, needed: rigging refuses more than 380k) -> auto-rig (5, walking and running included; other library motions are extra).
`tools/art/model3d/px3d.py` renders the rigged GLB from the game camera and turns it into 104 px pixel sprites with the shared pixel pass. Result: `m3d_sheet.png` (walk and run, 8 frames, front and back), compared in `three_looks.png`.

- **Better than the drawn route:** movement, a run for free, every frame consistent, new motions without drawing.
- **Weaker:** the face (fix by stamping a drawn face on it), slightly wide hands and legs.
- **Unsolved:** separate clothing pieces. The model is one fused mesh. Next free step: split its surface into hair, tunic, trousers and boots and render each alone on the same skeleton. Pieces that hide others (tunic over trousers) will have gaps to fill.
- Render settings that matter: camera 9 degrees above level, light from the front, no deep shadow on skin. At 20 to 26 degrees he looks squat with a dark face.
