extends Control
## Isolated grill minigame for the full-day preview: place -> watch the meter -> flip -> plate, two patties.
## Direct play: drag the raw patty onto the grate, tap it to flip at the gold band, drag it to the plate.
## Forgiving tap-only alternative: the big button places, and a flip/plate tapped early is held and
## fires the moment the gold band opens, so no timing or dragging is needed.
## No rewards live here: the caller completes the existing grill action on `finished`.
## Interim progress is whole plated patties only (see day.gd record_grill_progress).
signal progressed(plated: int)
signal finished
signal cancelled
const UI = preload("res://scripts/ui_style.gd")
const P = preload("res://station_palette.gd")
const PATTIES := 2
const SIDE_SECONDS := [10.0, 8.5] # meter 0 -> 1 (burnt) for side 1, then side 2
const BAND := Vector2(.6, .85) # gold band: flip (side 1) / plate (side 2). Past it chars, at 1.0 burns.
const TAP_SLOP := 26.0 # finger travel that still counts as a tap on the patty
enum Stage {TRAY, SIDE1, SIDE2, DONE}
const STAGE_NAMES := ["PLACE", "SIDE 1", "SIDE 2"]
const HINTS := ["Drag the patty onto the grill", "Tap the patty to flip it in the gold band", "Drag it to the plate in the gold band"]
const TAP_TEXT := ["Tap: place", "Tap: flip", "Tap: plate"]
const QUEUED_TEXT := ["", "Flip held for the band", "Plate held for the band"]
const QUIPS := ["One up. Ticket's not dead yet.", "Order up. The printer goes quiet. Suspicious."]
const EARLY := ["Still raw. Flip at the gold band.", "Pink in the middle. Back on the grate."]
const PLATE_TAGS := ["ON THE PASS", "CHEF NODDED, PROBABLY"]
var plated := 0
var stage := Stage.TRAY
var cook := 0.0 # current side, 0..1
var sear := 0.0 # side 1 doneness at the flip: the seared face's look
var queued := false
var frozen := false
var completed := false
var misses := 0
var burns := 0
var patty_pos := Vector2.ZERO
var patty_goal := Vector2.ZERO
var holding := false
var grab := Vector2.ZERO
var pointer := -99
var press_at := Vector2.ZERO
var band_flash := 0.0
var time := 0.0
var large := false
var contrast := false
# Geometry, rebuilt on resize.
var area := Rect2()
var grate := Rect2()
var tray := Rect2()
var plate := Rect2()
var meter := Rect2()
var radius := 40.0
# Controls.
var title: Label
var hint: Label
var tap_button: Button
var cancel_button: Button
var sizzle: AudioStreamPlayer
var flip_sound: AudioStreamPlayer
var ding: AudioStreamPlayer
var buzz: AudioStreamPlayer
var clink: AudioStreamPlayer
var sizzle_level := 0.0
# Visual-only state (never read by gameplay): smoke, grease spits, flip arc, plate drop, miss shake.
var vfx := RandomNumberGenerator.new()
var smoke: Array = [] # [pos, velocity, life, size]
var spits: Array = [] # [pos, velocity, life]
var flip_anim := 0.0
var plate_anim := 0.0
var shake := 0.0
var toss_anim := 0.0
var tag_text := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	vfx.seed = 31
	title = _label(26, UI.GOLD); add_child(title)
	hint = _label(19, UI.CREAM); hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; add_child(hint)
	cancel_button = _button("Step away", func(): cancel())
	tap_button = _button("Tap: place", func(): tap())
	var rng := RandomNumberGenerator.new(); rng.seed = 47
	sizzle = _player(_sizzle_loop(rng), -60.0); flip_sound = _player(_thwap(rng), -12.0); ding = _player(_bell(), -14.0)
	buzz = _player(_buzz(), -16.0); clink = _player(_clink(), -13.0)
	resized.connect(layout)
	hide()

func _label(font_size: int, color: Color) -> Label:
	var l := Label.new(); l.add_theme_font_override("font", UI.body); l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l

func _button(text: String, callback: Callable) -> Button:
	var b := Button.new(); b.text = text; b.add_theme_font_override("font", UI.display); b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", UI.CREAM)
	for mode in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new(); s.bg_color = Color("#342a22") if mode == "normal" else Color("#493727") if mode != "focus" else Color.TRANSPARENT
		s.border_color = Color("#ca9c52"); s.set_border_width_all(2); s.set_corner_radius_all(9); b.add_theme_stylebox_override(mode, s)
	b.pressed.connect(callback); add_child(b); return b

func _player(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.stream = stream; p.volume_db = db; add_child(p); return p

## Short procedural PCM clips (no paid or downloaded audio). 22.05 kHz mono 16-bit.
func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray(); data.resize(samples.size() * 2)
	for i in samples.size(): data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 22050; w.stereo = false; w.data = data
	if loop: w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = samples.size()
	return w

func _sizzle_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# Subtle sizzle: high-passed hiss with sparse fat crackles, cross-faded so the loop has no click.
	var n := 22050; var raw := PackedFloat32Array(); raw.resize(n); var prev := 0.0; var pop := 0.0
	for i in n:
		var x := rng.randf_range(-1, 1); var hiss := (x - prev) * .3; prev = x
		if rng.randf() < .0009: pop = rng.randf_range(.5, .9)
		pop *= .93; raw[i] = hiss + rng.randf_range(-1, 1) * pop
	var out := PackedFloat32Array(); out.resize(n)
	for i in n:
		var t := float(i) / n; out[i] = raw[i] * (1.0 - t) + raw[(i + n / 2) % n] * t
	return _wav(out, true)

func _thwap(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := 3300; var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / 22050.0; s[i] = (sin(TAU * 110.0 * t) * .6 + rng.randf_range(-1, 1) * .35) * exp(-t * 30.0)
	return _wav(s)

func _bell() -> AudioStreamWAV:
	var n := 6600; var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / 22050.0; s[i] = (sin(TAU * 1318.5 * t) * .45 + sin(TAU * 1975.5 * t) * .2) * exp(-t * 9.0)
	return _wav(s)

func _buzz() -> AudioStreamWAV:
	var n := 4400; var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / 22050.0; s[i] = (1.0 if fmod(t * 140.0, 1.0) < .5 else -1.0) * .22 * minf(1.0, (n - i) / 800.0)
	return _wav(s)

func _clink() -> AudioStreamWAV:
	var n := 4400; var s := PackedFloat32Array(); s.resize(n)
	for i in n:
		var t := float(i) / 22050.0; s[i] = (sin(TAU * 1568.0 * t) * .5 + sin(TAU * 2349.0 * t) * .3) * exp(-t * 26.0)
	return _wav(s)

## Open at the saved number of plated patties (never the full count).
func begin(already_plated: int) -> void:
	var target := clampi(already_plated, 0, PATTIES - 1)
	# Stepping away and back in the same session keeps the patty where it was; a cold start redoes it.
	var keep := not completed and target == plated and stage != Stage.DONE and time > 0.0
	plated = target; completed = false; frozen = false
	show(); layout()
	if not keep: new_patty()
	update_text()

func new_patty() -> void:
	stage = Stage.TRAY; cook = 0.0; sear = 0.0; queued = false; holding = false; pointer = -99
	patty_pos = tray_spot(); patty_goal = patty_pos
	update_text()

func tray_spot() -> Vector2: return tray.get_center()
func grill_spot() -> Vector2: return grate.get_center() + Vector2(0, grate.size.y * .04)
func on_patty(p: Vector2) -> bool: return p.distance_to(patty_pos) <= radius * 1.25
func in_band() -> bool: return cook >= BAND.x
func on_grill() -> bool: return stage in [Stage.SIDE1, Stage.SIDE2]

func layout() -> void:
	if not title: return
	var big := 6 if large else 0
	title.add_theme_font_size_override("font_size", 26 + big); hint.add_theme_font_size_override("font_size", 19 + big)
	# Same frame as the dish pit: Step away top-right, away from the joystick corner; the big tap spans the bottom.
	var narrow := size.x < 700.0
	var head := (128.0 + big * 5.0) if narrow else (80.0 + big * 3.0)
	var foot := 86.0
	cancel_button.size = Vector2(150, 66); cancel_button.position = Vector2(size.x - 164, 8)
	title.position = Vector2(16, 8 if not narrow else 20); title.size = Vector2(size.x - 196, 34 + big)
	hint.position = Vector2(16, 80) if narrow else Vector2(16, 42 + big)
	hint.size = Vector2(size.x - 32 if narrow else size.x - 196, (48 + big * 2) if narrow else 34 + big)
	tap_button.position = Vector2(14, size.y - 80); tap_button.size = Vector2(size.x - 28, 72)
	area = Rect2(14, head + 14, size.x - 28, size.y - head - 14 - foot)
	var meter_h := 48.0 + big * 2.0
	meter = Rect2(area.position + Vector2(area.size.x * .06, 4), Vector2(area.size.x * .88, meter_h))
	var below := Rect2(area.position + Vector2(0, meter_h + 22), Vector2(area.size.x, area.size.y - meter_h - 22))
	if below.size.x >= below.size.y * 1.4:
		tray = Rect2(below.position + Vector2(0, below.size.y * .18), Vector2(below.size.x * .2, below.size.y * .64))
		grate = Rect2(below.position + Vector2(below.size.x * .24, 0), Vector2(below.size.x * .5, below.size.y))
		plate = Rect2(below.position + Vector2(below.size.x * .78, below.size.y * .14), Vector2(below.size.x * .22, below.size.y * .72))
	else:
		grate = Rect2(below.position, Vector2(below.size.x, below.size.y * .6))
		tray = Rect2(below.position + Vector2(below.size.x * .04, below.size.y * .66), Vector2(below.size.x * .4, below.size.y * .34))
		plate = Rect2(below.position + Vector2(below.size.x * .52, below.size.y * .66), Vector2(below.size.x * .44, below.size.y * .34))
	radius = maxf(26.0, minf(minf(grate.size.x, grate.size.y) * .3, tray.size.x * .42))
	# A rotation mid-patty re-seats it from its stage, never from stale pixels.
	release_pointer()
	patty_pos = tray_spot() if stage == Stage.TRAY else grill_spot() if on_grill() else plate.get_center()
	patty_goal = patty_pos
	apply_style(); queue_redraw()

func set_accessibility(large_text: bool, high_contrast: bool) -> void:
	large = large_text; contrast = high_contrast; layout(); update_text()

func apply_style() -> void:
	for l in [title, hint]: l.add_theme_color_override("font_color", Color.WHITE if contrast else UI.GOLD if l == title else UI.CREAM)
	for b in [tap_button, cancel_button]:
		b.add_theme_font_size_override("font_size", 22 + (4 if large else 0))
		var s: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate(); s.bg_color = Color.BLACK if contrast else Color("#342a22"); s.border_color = Color.WHITE if contrast else Color("#ca9c52")
		b.add_theme_stylebox_override("normal", s)

func update_text() -> void:
	if stage == Stage.DONE:
		title.text = "ORDER UP"; hint.text = QUIPS[PATTIES - 1]; tap_button.disabled = true; return
	title.text = "PATTY %d/%d  •  %s" % [plated + 1, PATTIES, STAGE_NAMES[stage]]
	hint.text = HINTS[stage]
	tap_button.text = QUEUED_TEXT[stage] if queued else TAP_TEXT[stage]; tap_button.disabled = false

func say(text: String) -> void: hint.text = text

func freeze(on: bool) -> void:
	frozen = on; release_pointer()
	if on: sizzle.stop()
	elif visible and not completed: sizzle.play()

func release_pointer() -> void:
	pointer = -99
	if holding:
		holding = false; patty_goal = grill_spot() if on_grill() else tray_spot()

func close() -> void:
	release_pointer(); sizzle.stop(); hide()

func cancel() -> void:
	if completed: return
	close(); cancelled.emit()

## Forgiving alternative: one tap per step. Early flip/plate taps are held until the gold band opens.
func tap() -> void:
	if frozen or completed or not visible: return
	match stage:
		Stage.TRAY: place()
		Stage.SIDE1, Stage.SIDE2:
			if in_band(): act()
			elif not queued:
				queued = true; update_text(); say("Got it. Holding until the gold band.")
	queue_redraw()

func place() -> void:
	if stage != Stage.TRAY or completed: return
	stage = Stage.SIDE1; cook = 0.0; queued = false; patty_goal = grill_spot(); holding = false
	flip_sound.pitch_scale = 1.4; flip_sound.play()
	for i in 6: spit()
	update_text()

## Flip (side 1) or plate (side 2), only inside or past the band. Before it is a miss.
func act() -> bool:
	if not on_grill() or completed: return false
	if not in_band():
		misses += 1; shake = 1.0; buzz.play(); say(EARLY[stage - 1])
		patty_goal = grill_spot(); return false
	queued = false
	if stage == Stage.SIDE1:
		sear = cook; stage = Stage.SIDE2; cook = 0.0; flip_anim = 1.0
		flip_sound.pitch_scale = 1.0; flip_sound.play()
		for i in 8: spit()
		update_text()
		if sear > BAND.y: say("Crispy edges. Chef calls that flavor.")
		return true
	plate_patty(); return true

func plate_patty() -> void:
	plated += 1; plate_anim = 1.0; patty_pos = plate.get_center(); patty_goal = patty_pos
	clink.pitch_scale = 1.0 + plated * .06; clink.play(); tag_text = "+1 " + PLATE_TAGS[(plated - 1) % PLATE_TAGS.size()]
	if plated >= PATTIES:
		completed = true; stage = Stage.DONE; update_text(); sizzle.stop(); queue_redraw()
		finished.emit()
		return
	progressed.emit(plated)
	new_patty(); hint.text = QUIPS[plated - 1] + "  " + HINTS[0]

func burn() -> void:
	burns += 1; misses += 1; toss_anim = 1.0; buzz.play()
	new_patty(); say("Charcoal. Toss it, fire another.")

func _gui_input(e: InputEvent) -> void:
	if frozen or completed: accept_event(); return
	var id := -99; var pressed := false; var moved := false; var p := Vector2.ZERO
	if e is InputEventScreenTouch:
		id = e.index; pressed = e.pressed; p = e.position
		# A system-cancelled touch (gesture nav, call) is not a drop: put the patty back, do nothing.
		if e.canceled and id == pointer: accept_event(); release_pointer(); return
	elif e is InputEventScreenDrag: id = e.index; moved = true; p = e.position
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION: id = -2; pressed = e.pressed; p = e.position
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and pointer == -2: id = -2; moved = true; p = e.position
	else: return
	accept_event()
	if moved:
		if id == pointer and holding: patty_pos = (p + grab).clamp(area.position, area.end); patty_goal = patty_pos; queue_redraw()
	elif pressed:
		if pointer == -99 and on_patty(p): pointer = id; press_at = p; holding = true; grab = patty_pos - p
	elif id == pointer:
		finish_drag(p)

func finish_drag(p: Vector2) -> void:
	pointer = -99
	if not holding: return
	holding = false
	var was_tap := p.distance_to(press_at) <= TAP_SLOP
	match stage:
		Stage.TRAY:
			if grate.has_point(patty_pos): place()
			else: patty_goal = tray_spot()
		Stage.SIDE1:
			# Tap the patty to flip; a drag just slides it back onto the grate.
			if was_tap: act()
			patty_goal = grill_spot()
		Stage.SIDE2:
			if plate.grow(radius * .3).has_point(patty_pos): act()
			else: patty_goal = grill_spot()
	queue_redraw()

func spit() -> void:
	if spits.size() < 30:
		var at := grill_spot() + Vector2(vfx.randf_range(-1, 1), vfx.randf_range(-.4, .4)) * radius
		spits.append([at, Vector2(vfx.randf_range(-90, 90), vfx.randf_range(-220, -80)), 1.0])

func _process(delta: float) -> void:
	if not visible: return
	time += delta; band_flash = maxf(0.0, band_flash - delta * 1.5); shake = maxf(0.0, shake - delta * 3.0)
	if not frozen and not completed:
		if not holding: patty_pos = patty_pos.lerp(patty_goal, minf(1.0, delta * 12.0))
		if on_grill():
			var was := cook
			# Capped step: one long frame (rotation hitch, GC) can't skip the gold band and burn the patty.
			cook += minf(delta, .1) / SIDE_SECONDS[stage - 1]
			if was < BAND.x and cook >= BAND.x:
				band_flash = 1.0; ding.play()
				if queued: act()
			if on_grill() and cook >= 1.0: burn()
			if vfx.randf() < .08 + cook * .2: spit()
			if smoke.size() < 24 and vfx.randf() < .15 + cook * .5:
				smoke.append([grill_spot() + Vector2(vfx.randf_range(-.7, .7) * radius, -radius * .7), Vector2(vfx.randf_range(-12, 12), vfx.randf_range(-60, -35)), 1.0, vfx.randf_range(8, 16) * (1.0 + cook)])
		sizzle_level = lerpf(sizzle_level, (.55 + .45 * cook) if on_grill() else .12, minf(1.0, delta * 6.0))
		sizzle.volume_db = linear_to_db(maxf(.001, sizzle_level)) - 16.0
		if not sizzle.playing: sizzle.play()
	for s in smoke:
		s[0] += s[1] * delta; s[2] -= delta * .8; s[3] += delta * 10.0
	smoke = smoke.filter(func(s): return s[2] > 0.0)
	for d in spits:
		d[1].y += 600.0 * delta; d[0] += d[1] * delta; d[2] -= delta * 2.5
	spits = spits.filter(func(d): return d[2] > 0.0)
	flip_anim = maxf(0.0, flip_anim - delta * 3.0); plate_anim = maxf(0.0, plate_anim - delta * 1.2); toss_anim = maxf(0.0, toss_anim - delta * 1.5)
	queue_redraw()

## Batched geometry: many small shapes become one triangle-array draw per layer (phone draw budget).
var _pts := PackedVector2Array()
var _cols := PackedColorArray()
var _idx := PackedInt32Array()
func bdisc(c: Vector2, r: float, inner: Color, outer: Color, seg := 14, squash := Vector2.ONE) -> void:
	var base := _pts.size(); _pts.append(c); _cols.append(inner)
	for i in seg:
		var a := TAU * i / seg; _pts.append(c + Vector2(cos(a) * squash.x, sin(a) * squash.y) * r); _cols.append(outer)
	for i in seg: _idx.append_array([base, base + 1 + i, base + 1 + (i + 1) % seg])
func bcircle(c: Vector2, r: float, col: Color, seg := 10) -> void: bdisc(c, r, col, col, seg)
func bquad(r: Rect2, c0: Color, c1: Color, vertical := true) -> void:
	var base := _pts.size()
	_pts.append_array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	_cols.append_array([c0, c1 if not vertical else c0, c1, c0 if vertical else c1])
	_idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
func bring(c: Vector2, r0: float, r1: float, c0: Color, c1: Color, seg := 20, squash := Vector2.ONE) -> void:
	var base := _pts.size()
	for i in seg + 1:
		var a := TAU * i / seg; var d := Vector2(cos(a) * squash.x, sin(a) * squash.y)
		_pts.append(c + d * r0); _cols.append(c0); _pts.append(c + d * r1); _cols.append(c1)
	for i in seg:
		var k := base + i * 2; _idx.append_array([k, k + 1, k + 3, k, k + 3, k + 2])
func flush() -> void:
	if not _idx.is_empty(): RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _idx, _pts, _cols)
	_pts.clear(); _cols.clear(); _idx.clear()

## Doneness colour of a face: raw pink -> browned patty -> char.
static func doneness(t: float) -> Color:
	if t < BAND.x: return P.RAW_MEAT.lerp(P.PATTY.lightened(.18), t / BAND.x)
	if t < BAND.y: return P.PATTY.lightened(.18).lerp(P.PATTY, (t - BAND.x) / (BAND.y - BAND.x))
	return P.PATTY.lerp(P.CHAR, clampf((t - BAND.y) / (1.0 - BAND.y), 0, 1))

func _draw() -> void:
	var hc := contrast
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK if hc else Color(P.PANEL, .96))
	draw_rect(Rect2(Vector2.ZERO, size), P.hc(P.BORDER, hc), false, 2.0)
	draw_meter(hc)
	draw_tray(hc)
	draw_plate_spot(hc)
	draw_grate(hc)
	if not completed or plate_anim > 0.0: draw_patty(hc)
	for s in smoke: bcircle(s[0], s[3], Color(Color("#d9d2c6") if not hc else Color.WHITE, .09 * s[2] * s[2]), 8)
	for d in spits: bcircle(d[0], 2.4, Color(P.hc(P.AMBER, hc, "accent").lightened(.3), minf(1.0, d[2])), 6)
	flush()
	if plate_anim > 0.0 and tag_text != "":
		var f := UI.display; var fs := 22 + (4 if large else 0)
		var at := plate.get_center() + Vector2(-f.get_string_size(tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * .5, -radius * 1.5 - (1.0 - plate_anim) * 30.0)
		draw_string(f, at, tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P.hc(P.GOLD, hc, "accent"), minf(1.0, plate_anim * 1.6)))

func draw_meter(hc: bool) -> void:
	var m := meter; var raw_end := m.position.x + m.size.x * BAND.x; var band_end := m.position.x + m.size.x * BAND.y
	var gold := P.hc(P.GOLD, hc, "accent")
	bquad(Rect2(m.position, Vector2(raw_end - m.position.x, m.size.y)), Color.BLACK if hc else P.RAW_MEAT.darkened(.35), Color.BLACK if hc else P.RAW_MEAT.darkened(.5))
	bquad(Rect2(Vector2(raw_end, m.position.y), Vector2(band_end - raw_end, m.size.y)), gold.lightened(.15 * band_flash), gold.darkened(.25))
	bquad(Rect2(Vector2(band_end, m.position.y), Vector2(m.end.x - band_end, m.size.y)), Color("#333333") if hc else P.RED, Color("#111111") if hc else P.CHAR, false)
	if on_grill():
		bquad(Rect2(m.position + Vector2(0, m.size.y - 6), Vector2(m.size.x * clampf(cook, 0, 1), 6)), Color(1, 1, 1, .5), Color(1, 1, 1, .5))
	flush()
	draw_rect(m, Color.WHITE if hc else P.BORDER, false, 2.0)
	# Hatch the char zone so it reads without colour.
	var hatch := PackedVector2Array()
	var x := band_end + 8.0
	while x < m.end.x:
		hatch.append_array([Vector2(x, m.end.y - 2), Vector2(minf(x + 10, m.end.x), m.position.y + 2)]); x += 12.0
	draw_multiline(hatch, Color(1, 1, 1, .35 if not hc else .7), 1.5)
	var f := UI.display; var fs := 18 + (4 if large else 0)
	var word := "PLATE" if stage == Stage.SIDE2 else "FLIP"
	var tw := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2((raw_end + band_end - tw) * .5, m.get_center().y + fs * .35), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.BLACK)
	draw_string(UI.body, Vector2(m.position.x + 8, m.get_center().y + fs * .35), "RAW", HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color.WHITE if hc else P.CERAMIC_RIM)
	if on_grill():
		# Pointer: a big triangle above the bar plus a line through it.
		var px := m.position.x + m.size.x * clampf(cook, 0, 1)
		var col := Color.WHITE if hc or not in_band() else gold.lightened(.4)
		draw_colored_polygon(PackedVector2Array([Vector2(px - 11, m.position.y - 16), Vector2(px + 11, m.position.y - 16), Vector2(px, m.position.y - 1)]), col)
		draw_line(Vector2(px, m.position.y), Vector2(px, m.end.y), Color.BLACK, 4.0)
		draw_line(Vector2(px, m.position.y), Vector2(px, m.end.y), col, 2.0)
	if band_flash > 0.0: draw_rect(Rect2(Vector2(raw_end, m.position.y), Vector2(band_end - raw_end, m.size.y)).grow(4 * band_flash), Color(gold, band_flash), false, 3.0)

func draw_grate(hc: bool) -> void:
	var g := grate
	# Worn steel housing with a lit lip, then the fire bed glowing through the bars.
	draw_texture_rect(P.brushed_steel(), g.grow(10), true, P.hc(P.STEEL_WORN, hc, "dark") if hc else P.STEEL_WORN)
	draw_rect(g.grow(10), P.hc(P.STEEL_DARK, hc), false, 2.0)
	var glow := .85 + .15 * sin(time * 3.1) + .05 * sin(time * 11.0)
	var pulse := .25 * cook if on_grill() else 0.0
	bquad(g, Color.BLACK if hc else Color(P.STEEL_DARK), Color.BLACK if hc else P.EMBER.darkened(.55))
	if not hc:
		bdisc(g.get_center() + Vector2(0, g.size.y * .25), g.size.x * .55, Color(P.AMBER, .55 * glow + pulse * .3), Color(P.EMBER, 0), 24, Vector2(1, .45))
		for i in 9:
			var ex := g.position.x + g.size.x * (.08 + i * .105); var ey := g.end.y - 10.0 - 4.0 * sin(time * 2.0 + i)
			bcircle(Vector2(ex, ey), 3.0 + 1.5 * sin(time * 5.0 + i * 1.7), Color(P.AMBER.lightened(.2), .6 + .3 * sin(time * 4.0 + i)), 6)
	var bars := 7
	var bw := clampf(g.size.y / bars * .32, 5.0, 12.0)
	for i in bars:
		var y := g.position.y + g.size.y * (i + .5) / bars
		# Cast-iron bar: lit top edge, dark body, ember-lit underside; worn shiny where food sits.
		bquad(Rect2(g.position.x + 6, y - bw * .5, g.size.x - 12, bw * .35), Color.WHITE if hc else P.STEEL.darkened(.05), Color.WHITE if hc else P.STEEL.darkened(.35))
		bquad(Rect2(g.position.x + 6, y - bw * .15, g.size.x - 12, bw * .45), Color("#999999") if hc else P.STEEL_DARK.lightened(.08), Color("#777777") if hc else P.STEEL_DARK)
		bquad(Rect2(g.position.x + 6, y + bw * .3, g.size.x - 12, bw * .2), Color("#555555") if hc else Color(P.EMBER, .9), Color("#333333") if hc else Color(P.EMBER.darkened(.5), .6))
	flush()
	# Grease stains on the steel lip (visual only, fixed positions).
	if not hc:
		for i in 5:
			bdisc(g.position + Vector2(g.size.x * (.1 + i * .2), -5), 6.0 + i % 3 * 2.0, Color(P.GREASE.darkened(.4), .5), Color(P.GREASE, 0), 10, Vector2(1.6, .6))
		flush()

func draw_tray(hc: bool) -> void:
	var t := tray
	draw_texture_rect(P.brushed_steel(), t, true, Color.BLACK if hc else P.STEEL.darkened(.1))
	draw_rect(t, Color.WHITE if hc else P.STEEL_DARK, false, 3.0)
	# Raw patties still waiting on parchment.
	# Not yet taken: everything but the plated ones and the one in play.
	for i in maxi(0, PATTIES - plated - 1):
		var at := t.get_center() + Vector2(radius * .5 * (i + 1), radius * .45 * (i + 1))
		bdisc(at, radius * .85, P.RAW_MEAT, P.RAW_MEAT.darkened(.2), 16, Vector2(1, .8))
	flush()
	draw_string(UI.body, Vector2(t.position.x + 6, t.end.y - 6), "RAW", HORIZONTAL_ALIGNMENT_LEFT, -1, 15 + (4 if large else 0), Color.WHITE if hc else P.MUTED)

func draw_plate_spot(hc: bool) -> void:
	var c := plate.get_center(); var r := minf(plate.size.x, plate.size.y) * .42
	bdisc(c + Vector2(3, 5), r * 1.02, Color(0, 0, 0, .35), Color(0, 0, 0, 0), 22)
	bdisc(c, r, Color.BLACK if hc else P.CERAMIC_SHADE, Color.BLACK if hc else P.CERAMIC_RIM, 22)
	bring(c, r * .86, r * .9, Color.WHITE if hc else P.RED, Color.WHITE if hc else P.RED, 28)
	# Toasted bun bottom waiting for the patty.
	bdisc(c, r * .62, Color.BLACK if hc else P.TOAST.lightened(.1), Color.BLACK if hc else P.TOAST.darkened(.2), 18, Vector2(1, .9))
	if plated > 0 and plate_anim <= 0.0:
		var done_col := doneness(BAND.x + .1)
		bdisc(c + Vector2(0, -r * .05), r * .5, Color.WHITE if hc else done_col.lightened(.05), Color("#888888") if hc else done_col, 18, Vector2(1, .85))
		for i in 3: bquad(Rect2(c + Vector2((i - 1) * r * .22 - r * .03, -r * .32), Vector2(r * .06, r * .5)), Color.BLACK if hc else P.CHAR, Color.BLACK if hc else P.CHAR)
	flush()
	if hc: draw_arc(c, r, 0, TAU, 32, Color.WHITE, 3.0)
	var ready := stage == Stage.SIDE2 and in_band()
	if ready: draw_arc(c, r + 6, 0, TAU, 32, Color(P.hc(P.GOLD, hc, "accent"), .6 + .4 * sin(time * 8.0)), 4.0)
	if plated > 0 and stage != Stage.DONE:
		draw_string(UI.body, Vector2(plate.position.x + 4, plate.end.y - 4), "%d/%d up" % [plated, PATTIES], HORIZONTAL_ALIGNMENT_LEFT, -1, 15 + (4 if large else 0), Color.WHITE if hc else P.MUTED)

func draw_patty(hc: bool) -> void:
	var c := patty_pos
	if shake > 0.0: c.x += sin(time * 60.0) * 6.0 * shake
	var r := radius
	var flip_scale := absf(cos(flip_anim * PI)) if flip_anim > 0.0 else 1.0
	if plate_anim > 0.0: c.y -= sin(plate_anim * PI) * 10.0
	var squash := Vector2(1, .82 * maxf(.12, flip_scale))
	var top_col: Color; var edge_col: Color
	match stage:
		Stage.TRAY: top_col = P.RAW_MEAT; edge_col = P.RAW_MEAT.darkened(.2)
		Stage.SIDE1: top_col = P.RAW_MEAT.lerp(P.PATTY, cook * .25); edge_col = doneness(cook) # the edge browns from below
		_: top_col = doneness(sear); edge_col = doneness(cook)
	if stage == Stage.DONE: top_col = doneness(sear); edge_col = doneness(BAND.x)
	if hc: top_col = Color(top_col.v, top_col.v, top_col.v); edge_col = Color(edge_col.v, edge_col.v, edge_col.v)
	bdisc(c + Vector2(2, r * .18), r * 1.02, Color(0, 0, 0, .45), Color(0, 0, 0, 0), 18, squash)
	bdisc(c, r, top_col.lightened(.08), top_col, 22, squash)
	bring(c, r * .78, r, Color(edge_col, 0), edge_col, 26, squash) # crust browns in from the edge
	bring(c, r * .95, r * 1.03, edge_col.darkened(.3), edge_col.darkened(.5), 26, squash)
	# Fat speckle on the meat surface (fixed per patty, visual only).
	var sp := RandomNumberGenerator.new(); sp.seed = 70 + plated
	for i in 9:
		var a := sp.randf() * TAU; var d := sp.randf() * .75
		bcircle(c + Vector2(cos(a) * squash.x, sin(a) * squash.y) * r * d, r * .07, Color(top_col.lightened(.25), .6), 5)
	if stage == Stage.SIDE1 and cook >= BAND.x * .85 and not hc:
		# Real cook's cue: juice beads on the raw top just before flip time.
		for i in 6:
			var a := TAU * i / 6.0 + .4; var bead := c + Vector2(cos(a) * squash.x, sin(a) * squash.y) * r * .42
			bcircle(bead, r * .06 * (1.0 + .3 * sin(time * 4.0 + i)), Color(P.KETCHUP.lightened(.35), .8), 6)
	flush()
	# Fat sheen: a soft crescent highlight.
	draw_arc(c + Vector2(-r * .15, -r * .12 * squash.y), r * .55, PI * 1.05, PI * 1.45, 10, Color(1, 1, 1, .22 if not hc else .6), maxf(2.0, r * .06))
	if stage in [Stage.SIDE2, Stage.DONE]:
		# Grill marks seared on side 1, darker the longer it sat.
		var marks := PackedVector2Array(); var mk := Color(P.CHAR, .55 + .4 * clampf(sear, 0, 1))
		for i in 4:
			var o := (i - 1.5) * r * .38
			marks.append_array([c + Vector2(o - r * .35, -r * .5 * squash.y), c + Vector2(o + r * .35, r * .5 * squash.y)])
		draw_multiline(marks, mk if not hc else Color.WHITE, maxf(3.0, r * .1))
	if hc: draw_arc(c, r, 0, TAU, 28, Color(P.hc(P.GOLD, true, "accent") if on_grill() and in_band() else Color.WHITE), 3.0)
	elif on_grill() and in_band(): draw_arc(c, r + 3, 0, TAU, 28, Color(P.GOLD, .5 + .4 * sin(time * 8.0)), 3.0)
	if toss_anim > 0.0:
		# The burnt one flies off to the bin.
		var tc := grill_spot() + Vector2(-(1.0 - toss_anim) * 160.0, -sin(toss_anim * PI) * 60.0)
		bdisc(tc, r * .8, Color(P.CHAR, toss_anim), Color(Color.BLACK, toss_anim), 16, Vector2(1, .8)); flush()
