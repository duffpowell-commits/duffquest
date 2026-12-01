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

## Evidence
`art/art_shots.gd` renders the same views in any staged project:
```sh
bash tools/after_work/prepare_full_day.sh /abs/new/dir && godot --headless --path /abs/new/dir --import
cp tools/after_work/full_day/art/art_shots.gd /abs/new/dir/
xvfb-run -a godot --path /abs/new/dir --rendering-driver opengl3 --audio-driver Dummy --resolution 390x844 --script art_shots.gd -- /out after
```
Before/after sheets (390x844, 844x390, 360x800) and the Gemini sheet: `docs/renders/wrr_art/`.
