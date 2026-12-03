extends RefCounted
## WRR-QA-001: replay recorded NORMAL game inputs into a scene. Data only: each row becomes an InputEventScreenTouch
## or InputEventScreenDrag, nothing else (no method names, no expressions, no scripts). Rows are validated first.
## Playback feeds each row through Input.parse_input_event exactly like a real touch. Playback starts on the first physics frame the scene accepts input (station shield down), as recording does.
## partial QA, not full-day play.
const VERSION := 1
const MAX_ROWS := 2000
const TOP := ["replay_version", "fixture", "fixture_hash", "viewport", "frames", "inputs", "expect_hash", "note"]
static func _num(v) -> bool: return (v is int or v is float) and is_finite(float(v))
static func _int(v) -> bool: return _num(v) and float(v) == floorf(float(v))
static func validate(r) -> String:
	if not r is Dictionary: return "replay is not a JSON object"
	for k in ["replay_version", "fixture", "fixture_hash", "viewport", "frames", "inputs", "expect_hash"]:
		if not r.has(k): return "missing field: %s" % k
	for k in r:
		if not k in TOP: return "unknown field: %s" % k
	if not _int(r.replay_version) or int(r.replay_version) != VERSION: return "unsupported replay_version"
	for k in ["fixture_hash", "expect_hash"]:
		if not r[k] is String or not RegEx.create_from_string("^[0-9a-f]{64}$").search(r[k]): return "%s must be 64 lowercase hex chars" % k
	if not r.fixture is String or not RegEx.create_from_string("^[a-z0-9_]{1,40}$").search(r.fixture): return "fixture must be a fixture id"
	if not r.viewport is Array or r.viewport.size() != 2 or not r.viewport.all(func(v): return _int(v) and int(v) >= 200 and int(v) <= 4096): return "viewport must be [width, height] in pixels"
	if not _int(r.frames) or int(r.frames) < 1 or int(r.frames) > 1000000: return "frames must be the recorded length in physics frames"
	if not r.inputs is Array or r.inputs.is_empty() or r.inputs.size() > MAX_ROWS: return "inputs must be a list of 1..%d rows" % MAX_ROWS
	var last := 0
	for row in r.inputs:
		if not row is Dictionary: return "input row is not an object"
		var allowed := ["f", "t", "i", "p", "x", "y"] if row.get("t") == "touch" else ["f", "t", "i", "x", "y"]
		if not row.get("t") in ["touch", "drag"]: return "input type must be touch or drag"
		for k in row:
			if not k in allowed: return "unknown input field: %s" % k
		for k in allowed:
			if not row.has(k): return "missing input field: %s" % k
		if not _int(row.f) or int(row.f) < last or int(row.f) > 1000000: return "frames must be whole and in order"
		last = int(row.f)
		if not _int(row.i) or int(row.i) < 0 or int(row.i) > 9: return "touch index must be 0..9"
		if not _num(row.x) or not _num(row.y) or float(row.x) < 0 or float(row.y) < 0 or float(row.x) > 4096 or float(row.y) > 4096: return "positions must be inside 0..4096"
		if row.t == "touch" and not row.p is bool: return "touch pressed must be true or false"
	if last > int(r.frames): return "an input comes after the recorded end frame"
	return ""
static func event_of(row: Dictionary) -> InputEvent:
	var e
	if row.t == "touch": e = InputEventScreenTouch.new(); e.pressed = row.p
	else: e = InputEventScreenDrag.new()
	e.index = int(row.i); e.position = Vector2(float(row.x), float(row.y))
	return e
## Touch positions are viewport pixels, so a replay only plays on the viewport size it was recorded on.
static func fits(s: Node, r: Dictionary) -> bool:
	return Vector2(s.get_viewport().get_visible_rect().size) == Vector2(float(r.viewport[0]), float(r.viewport[1]))
## Feed rows at their physics frames, then run on to the recorded end frame (a held tap can act later, e.g. a
## queued plate once the patty cooks). Returns frames played, or -1 (nothing played) on another viewport size.
static func play(tree: SceneTree, s: Node, r: Dictionary, tail_frames := 30) -> int:
	if validate(r) != "" or not fits(s, r): return -1
	var inputs: Array = r.inputs
	while s.station_shield > 0.0: await tree.physics_frame
	var to_window := tree.root.get_final_transform(); var frame := 0; var k := 0
	while k < inputs.size():
		while k < inputs.size() and int(inputs[k].f) == frame:
			# Same path as a finger: the window event goes through Input (touch -> mouse emulation for buttons).
			var e := event_of(inputs[k]); e.position = to_window * e.position
			Input.parse_input_event(e); Input.flush_buffered_events(); k += 1
		await tree.physics_frame; frame += 1
	while frame < int(r.frames) + tail_frames: await tree.physics_frame; frame += 1
	return frame
