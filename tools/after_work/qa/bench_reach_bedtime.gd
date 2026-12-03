extends SceneTree
## WRR-QA-001 benchmark: time to reach the bedtime state (whole shift + bill, eat, rest, at the bed) from a fresh
## day by NORMAL play (joystick drags + accessible taps at all six stations) vs by FIXTURE load. One cold process per
## run. partial QA, not full-day play. Staged QA project:
##   godot --headless --path <stage> --script res://tools/after_work/qa/bench_reach_bedtime.gd -- normal|fixture
const QaDay = preload("res://tools/after_work/qa/qa_day.gd")
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const Loader = preload("res://tools/after_work/qa/scene_loader.gd")
const Helpers = preload("res://tools/after_work/qa/play_helpers.gd")
const FIXTURE := "res://tools/after_work/qa/fixtures/bedtime.json"
const SaveGameW = preload("res://scripts/save_game.gd")
const STATIONS := {"prep": "prep", "wash": "sink", "grill": "grill", "fryer": "fryer", "salad": "salad", "pass": "pass_ui"}
const OPEN := {"prep": "prep_open", "wash": "sink_open", "grill": "grill_open", "fryer": "fryer_open", "salad": "salad_open", "pass": "pass_open"}
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var mode: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "normal"
	var want: String = Scenario.read_fixture(FIXTURE).fixture.state_hash
	var t0 := Time.get_ticks_usec()
	var s = Loader.boot(); root.add_child(s)
	var h = Helpers.new(self, s)
	while not s.active: await h.phys(1)
	var ok := true
	if mode == "fixture":
		var r := Scenario.load_path(FIXTURE); ok = r.ok
		if ok: await Loader.attach(s, r.day); await h.phys(2)
	else:
		await Loader.attach(s, QaDay.new()); s.reset_preview()
		for id in ["ready", "travel", "prep", "wash", "grill", "fryer", "salad", "pass", "close", "home", "bill", "eat", "rest", "bed"]:
			if not ok: break
			ok = await h.navigate(id)
			if id == "bed": break
			if ok: await h.use(id)
			if ok and STATIONS.has(id):
				ok = await h.play_until(s.get(STATIONS[id]), func(): return s.loop.history.has(id) and not s.get(OPEN[id]))
			if ok and not STATIONS.has(id): ok = s.loop.history.has(id)
			if not ok: print("stuck at ", id)
	var reached: bool = ok and s.nearest_spot() == "bed" and s.loop.state.phase == "evening" and not s.loop.state.finished
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var got: String = Scenario.state_hash(s.loop)
	if OS.get_environment("QA_DUMP") != "": print("CANON ", JSON.stringify(Scenario.canonical(s.loop), "", true))
	# Walking in the evening spends clock minutes (history gets whole-minute entries), so normal play cannot hit the
	# zero-walk fixture hash exactly. "same_actions" = equal with those minutes removed; both are reported.
	var same := sans_walk(Scenario.canonical(s.loop)) == sans_walk(Scenario.canonical(fixture_day()))
	print("BENCH target=bedtime mode=%s reached=%s exact_hash=%s same_actions=%s evening_minutes_left=%d ms=%.1f phys_frames=%d hash=%s (partial QA, not full-day play)" % [mode, reached, got == want, same, s.loop.state.minutes, ms, h.phys_frames, got.left(12)])
	s.queue_free(); await process_frame
	quit(0 if reached and same else 1)
func fixture_day():
	var fx: Dictionary = Scenario.read_fixture(FIXTURE).fixture
	var d = QaDay.new(); SaveGameW.write(fx.payload.duplicate(true), QaDay.QA_SAVE); d.resume(QaDay.QA_SAVE); return d
static func sans_walk(c: Dictionary) -> Dictionary:
	var out: Dictionary = JSON.parse_string(JSON.stringify(c))
	out.history = out.history.filter(func(x): return x is String)
	out.state.erase("minutes")
	return out
