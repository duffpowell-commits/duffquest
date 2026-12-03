extends RefCounted
## WRR-QA-001: real touch input for QA scripts (same events the route tests send). partial QA, not full-day play.
var tree: SceneTree
var s: Node
var origin := Vector2.ZERO
var grid := AStarGrid2D.new()
var offset := Vector2.ZERO
const STEP := .2
var phys_frames := 0
func _init(t: SceneTree, scene: Node) -> void: tree = t; s = scene
func phys(n: int) -> void:
	for i in n: await tree.physics_frame; phys_frames += 1
func frames(n: int) -> void:
	for i in n: await tree.process_frame
func tap(b: Control) -> void:
	var point := tree.root.get_final_transform() * b.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventScreenTouch.new(); e.index = 0; e.pressed = down; e.position = point; Input.parse_input_event(e); Input.flush_buffered_events(); await frames(2)
func grid_point(id: Vector2i) -> Vector3:
	var p := offset + Vector2(id) * STEP; return Vector3(p.x, 0, p.y)
func setup_grid() -> void:
	offset = Vector2(-5.2, -3.2) if s.in_kitchen else Vector2(-3.8, -2.8)
	grid.region = Rect2i(0, 0, 53, 25) if s.in_kitchen else Rect2i(0, 0, 39, 26); grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER; grid.update()
	for x in grid.region.size.x:
		for y in grid.region.size.y:
			var id := Vector2i(x, y); grid.set_point_solid(id, not s.free_position(grid_point(id)))
func closest(p: Vector3) -> Vector2i:
	var best := INF; var found := Vector2i(-1, -1)
	for x in grid.region.size.x:
		for y in grid.region.size.y:
			var id := Vector2i(x, y)
			if grid.is_point_solid(id): continue
			var d := (grid_point(id) - p).length_squared()
			if d < best: best = d; found = id
	return found
func stick(pressed: bool, pos: Vector2, drag := false) -> void:
	var e
	if drag: e = InputEventScreenDrag.new()
	else: e = InputEventScreenTouch.new(); e.pressed = pressed
	e.index = 1; e.position = tree.root.get_final_transform() * pos; Input.parse_input_event(e); Input.flush_buffered_events()
## Walk with joystick drags along a grid path to the spot of `id`. Returns true when the spot is the nearest one.
func navigate(id: String) -> bool:
	await phys(2); setup_grid()
	var path := grid.get_id_path(closest(s.player.position), closest(s.active_spots()[id][1]))
	if path.is_empty(): return false
	origin = Vector2(80, s.hud.size.y - 80); stick(true, origin); await phys(1)
	for waypoint in path:
		var target := grid_point(waypoint)
		for attempt in 17:
			var delta := Vector2(target.x - s.player.position.x, target.z - s.player.position.z)
			if delta.length() < .11: break
			stick(false, origin + delta.normalized() * 58, true); await phys(1)
	stick(false, origin); await phys(2)
	return s.nearest_spot() == id
## Use the spot: tap the prompt, and Confirm when a card asks.
func use(id: String) -> void:
	await tap(s.prompt)
	if not id in s.ONE_TAP and s.card.visible and not s.confirm.disabled: await tap(s.confirm)
	while s.station_shield > 0.0: await phys(1)
## Accessible-button play of a station until `done` returns true (bounded). Early taps are held by the
## station ("queued"), so a held tap is never sent twice: the same rule the station tests use.
func play_until(st: Node, done: Callable, limit_ms := 90000) -> bool:
	var until := Time.get_ticks_msec() + limit_ms; var taps := 0
	while not done.call() and Time.get_ticks_msec() < until:
		var held: bool = "queued" in st and st.queued
		if not held and not st.tap_button.disabled and taps < 40: await tap(st.tap_button); taps += 1
		else: await phys(1)
	return done.call()
