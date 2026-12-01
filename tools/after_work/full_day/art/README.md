# WRR art lane (WRR-ART-001)

Art only. No logic, scoring, timing, input or save code changes. Geometry and collisions untouched.

## Staging contract
`prepare_full_day.sh` still pulls `spike_full3d/kitchen_preview.gd` from pinned `24499b58`; that pin is not changed.
Art reaches the clean export through a scoped overlay instead:
- `art/food/*.png` is copied to `res://wrr_food/` in the staged project (one added line in `prepare_full_day.sh`).
- `food_art.gd` (in `full_day/`, so the existing `*.gd` copy stages it) loads and draws those sprites.
- Every draw falls back to the old placeholder shape if a sprite is missing. High-contrast mode keeps the old shapes.

## Food sprites (batch 1)
Built by `art/make_food.py` (Pillow, deterministic, free):
- Drawn in the `kf_*` house style (thick ink outline, flat cel shade, one highlight): club, burger, melt, chips, slaw, cheddar.
- Adapted from the repo's own `assets/art/kf_*`: pickle, romaine, spring mix, tomato, ranch, vinaigrette, red onion, jalapeño (onion re-hued).

Used in: pass (6 bins, plate, drag ghost), cold orders/salad (6 pans, bowl greens + topping), cold prep (tub contents).
Grill patty and fryer fries already use the procedural textures in `station_palette.gd`; unchanged in this batch.

## Kitchen surfaces and light (batch 2)
`kitchen_dress.gd` runs once, right after the pinned builder's `lighting()` (one asserted line patched into the
disposable staged copy by `prepare_full_day.sh`). It only retunes existing materials and lamps in place:
- Floor: quarry-tile texture (worn face, bevelled edge, grout shadow, scuffs, chips, grease bloom), world-space
  triplanar at 0.5 m per tile so it lines up with the builder's grid. Cream and red keep their hues.
- Steel deeper and warmer with a bit more sheen (the handoff called it too bright); dark rubber/black a touch deeper.
- Plaster: soft stains. Glazed tile and plates catch the lamps.
- The three heat lamps: a little stronger and longer. No lights, meshes, transforms or colliders added.
Measured in the staged project (`audit_day.gd`, 844x390, llvmpipe): kitchen draws 57 and primitives 64503 before
and after. Mean frame time across three runs: before 35.1-40.1 ms, after 39.7-40.8 ms. That is within software-renderer
noise, but it may be a real 1-3 ms. Not a phone benchmark.

## Evidence
`art_shots.gd` (staged with the other full-day scripts, excluded from both exports) renders the same views in any staged project:
```sh
bash tools/after_work/prepare_full_day.sh /abs/new/dir && godot --headless --path /abs/new/dir --import
xvfb-run -a godot --path /abs/new/dir --rendering-driver opengl3 --audio-driver Dummy --resolution 390x844 --script art_shots.gd -- /out after
```
Before/after sheets (390x844, 844x390, 360x800), `kitchen_before_after.png`, `kitchen_zoom_before_after.png` and the Gemini sheet: `docs/renders/wrr_art/`.
