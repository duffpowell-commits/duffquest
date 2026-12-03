extends SceneTree
## WRR-QA-001 benchmark: time to reach the grill_mid state from a fresh day by NORMAL play (real joystick drags and
## accessible taps through ready, travel, prep, dish pit, walk to the grill, plate patty 1) vs by FIXTURE load.
## One run per process (cold scene boot each time). partial QA, not full-day play. Run in the staged QA project:
##   godot --headless --path <stage> --script res://tools/after_work/qa/bench_reach_grill.gd -- normal|fixture
const QaDay = preload("res://tools/after_work/qa/qa_day.gd")
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const Loader = preload("res://tools/after_work/qa/scene_loader.gd")
const Helpers = preload("res://tools/after_work/qa/play_helpers.gd")
const FIXTURE := "res://tools/after_work/qa/fixtures/grill_mid.json"
func _initialize() -> void: call_deferred("run")
func at_grill_mid(s) -> bool: return s.grill_open and s.loop.state.phase == "grill" and s.loop.grill_plated == 1
func run() -> void:
	var mode: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "normal"
	var want: String = Scenario.read_fixture(FIXTURE).fixture.state_hash
	var t0 := Time.get_ticks_usec()
	var s = Loader.boot(); root.add_child(s)
	var h = Helpers.new(self, s)
	while not s.active: await h.phys(1)
	var ok := true
	if mode == "fixture":
		var r := Scenario.load_path(FIXTURE)
		ok = r.ok
		if ok: await Loader.attach(s, r.day)
	else:
		await Loader.attach(s, QaDay.new()); s.reset_preview()
		for id in ["ready", "travel", "prep", "wash", "grill"]:
			if not ok: break
			ok = await h.navigate(id)
			if ok: await h.use(id)
			match id:
				"prep": ok = ok and await h.play_until(s.prep, func(): return s.loop.history.has("prep") and not s.prep_open)
				"wash": ok = ok and await h.play_until(s.sink, func(): return s.loop.history.has("wash") and not s.sink_open)
				"grill": ok = ok and await h.play_until(s.grill, func(): return s.loop.grill_plated == 1)
	var reached: bool = ok and at_grill_mid(s)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var got: String = Scenario.state_hash(s.loop)
	print("BENCH mode=%s reached=%s exact_hash=%s ms=%.1f phys_frames=%d hash=%s (partial QA, not full-day play)" % [mode, reached, got == want, ms, h.phys_frames, got.left(12)])
	s.queue_free(); await process_frame
	quit(0 if reached and got == want else 1)
