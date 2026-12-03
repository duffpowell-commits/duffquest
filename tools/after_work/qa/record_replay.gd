extends SceneTree
## WRR-QA-001: record a replay of NORMAL inputs from a fixture (accessible grill taps until the ticket is done),
## print it as JSON for fixtures/replays/. Staged QA project, same command line as test_qa_tools.gd
## (xvfb-run, opengl3, --resolution 390x844, --fixed-fps 60). partial QA, not full-day play.
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const Loader = preload("res://tools/after_work/qa/scene_loader.gd")
const Helpers = preload("res://tools/after_work/qa/play_helpers.gd")
const InputLog = preload("res://tools/after_work/qa/input_log.gd")
const Replay = preload("res://tools/after_work/qa/replay.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var s = Loader.boot(); root.add_child(s); var h = Helpers.new(self, s)
	while not s.active: await h.phys(1)
	var r := Scenario.load_path("res://tools/after_work/qa/fixtures/grill_mid.json"); await Loader.attach(s, r.day)
	while s.station_shield > 0.0: await physics_frame
	var log = InputLog.new(); log.limit = Replay.MAX_ROWS; root.add_child(log); log.start()
	var ok: bool = await h.play_until(s.grill, func(): return s.loop.state.phase == "fryer", 60000)
	log.stop()
	var rep := {"replay_version": Replay.VERSION, "fixture": "grill_mid", "fixture_hash": r.hash,
		"viewport": [int(s.get_viewport().get_visible_rect().size.x), int(s.get_viewport().get_visible_rect().size.y)], "frames": log.frame, "inputs": log.entries,
		"expect_hash": Scenario.state_hash(s.loop), "note": "Accessible grill taps until the ticket is done. partial QA, not full-day play."}
	print("RECORD ok=%s rows=%d valid=\"%s\"" % [ok, log.entries.size(), Replay.validate(rep)])
	print("REPLAY_JSON ", JSON.stringify(rep))
	quit(0 if ok else 1)
