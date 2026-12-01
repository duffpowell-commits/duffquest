extends RefCounted
## WRR art lane: station food sprites, drawn only (no state, no input, no scoring).
## Sprites live in res://wrr_food/ in the staged preview (copied from tools/after_work/full_day/art/food by
## prepare_full_day.sh; built by art/make_food.py from drawn shapes and the repo's own kf_* food art).
## Every call returns false when a sprite is missing, so callers keep their original placeholder shape.
const DIR := "res://wrr_food/"
static var _cache := {}

static func tex(id: String) -> Texture2D:
	if _cache.has(id): return _cache[id]
	var path := DIR + id + ".png"
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[id] = t
	return t

## Fit the sprite inside `rect` (aspect kept, centred).
static func fit(ci: CanvasItem, id: String, rect: Rect2, tint := Color.WHITE) -> bool:
	var t := tex(id)
	if t == null or rect.size.x <= 0.0 or rect.size.y <= 0.0: return false
	var ts := Vector2(t.get_size())
	var k := minf(rect.size.x / ts.x, rect.size.y / ts.y)
	var sz := ts * k
	ci.draw_texture_rect(t, Rect2(rect.get_center() - sz * .5, sz), false, tint)
	return true

## Draw the sprite centred at `at`, longest side `span`, rotated by `angle`.
static func at(ci: CanvasItem, id: String, center: Vector2, span: float, angle := 0.0, tint := Color.WHITE) -> bool:
	var t := tex(id)
	if t == null: return false
	if span <= 0.0: return true # nothing to draw yet (an item mid-drop), but the sprite exists
	var ts := Vector2(t.get_size()); var sz := ts * (span / maxf(ts.x, ts.y))
	ci.draw_set_transform(center, angle, Vector2.ONE)
	ci.draw_texture_rect(t, Rect2(-sz * .5, sz), false, tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true
