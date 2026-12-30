# PixelLab test, stage 1: look and walk (Dec 30, 2026)

12-frame walk loops of the approved adventurer, 128x128 cells, true pixels. Waiting for Tariq's verdict.

- `walk_front_se.png`: facing down-right. Cleaned: the tool invented a loose cape, removed by `clean2.py`.
- `walk_back_nw.png`: facing up-left. As generated.

How: `animate_image_pixminimax`, first and last frame both set to the same mid-stride pose, 12 frames, 2 generations
per loop. Front start pose is `../avatar/ref_walk.png`; back start pose is frame 3 of an 8-frame try from `ref_back.png`.
Input goes on a 128x128 transparent canvas. Frame 12 is used as frame 0 so every frame has the reduced palette.
For playback, shift each frame so the top of the head stays level (see `film.py`). Preview used 0.8 s per cycle at 60 px/s across.
The game walks faster (about 93 px/s across), so the walk needs a faster cycle, a slower player or a run.

Cost: 8 of 40 trial generations in total. Clothes are still painted on: separate pieces are stage 2 and need the paid plan.
