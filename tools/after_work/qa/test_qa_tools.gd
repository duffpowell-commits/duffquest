extends SceneTree
## WRR-QA-001 steps 3a/3b: local bug report bundle + replay of recorded normal inputs. Staged QA project.
## Screenshots need a renderer: xvfb-run -a godot --path <stage> --rendering-driver opengl3 --audio-driver Dummy
##   --resolution 390x844 --fixed-fps 60 --script res://tools/after_work/qa/test_qa_tools.gd
## partial QA, not full-day play.
const Day = preload("res://tools/after_work/day.gd")
const Evening = preload("res://tools/after_work/evening.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const Loader = preload("res://tools/after_work/qa/scene_loader.gd")
const Helpers = preload("res://tools/after_work/qa/play_helpers.gd")
const Overlay = preload("res://tools/after_work/qa/qa_overlay.gd")
const Report = preload("res://tools/after_work/qa/bug_report.gd")
const Replay = preload("res://tools/after_work/qa/replay.gd")
const FIXTURE := "res://tools/after_work/qa/fixtures/grill_mid.json"
const REPLAY := "res://tools/after_work/qa/fixtures/replays/grill_mid_finish.json"
const REAL := [Day.DAY_SAVE, Day.TEST_DAY_SAVE, Evening.SAVE, Evening.TEST_SAVE, SaveGame.DEFAULT_PATH]
## Runtime QA sources: none may reach the network, run programs or evaluate code.
const RUNTIME := ["qa_day.gd", "scenario.gd", "scene_loader.gd", "input_log.gd", "replay.gd", "bug_report.gd", "qa_overlay.gd", "scenarios_list.gd", "qa_main.gd"]
const FORBIDDEN := ["HTTPRequest", "HTTPClient", "StreamPeer", "PacketPeer", "WebSocket", "OS.execute", "OS.create_process", "OS.shell_open", "Expression", "JavaScriptBridge", "get_unique_id", "OS.get_environment", "load(\"user://"]
var fails := 0
var sentinels := {}
func check(msg: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok: fails += 1
func _initialize() -> void: call_deferred("run")
func boot():
	var s = Loader.boot(); root.add_child(s); var h = Helpers.new(self, s)
	while not s.active: await h.phys(1)
	return [s, h]
func run() -> void:
	print("WRR-QA-001 bug report + replay: partial QA, not full-day play")
	if DisplayServer.get_name() == "headless" or DisplayServer.window_get_size() != Vector2i(390, 844):
		printerr("QA_TOOLS needs a renderer at 390x844 (screenshots; the replay is recorded there). See the header."); quit(2); return
	for p in REAL:
		var f := FileAccess.open(p, FileAccess.WRITE); sentinels[p] = '{"sentinel":"REAL-SAVE-%s"}' % p.get_file(); f.store_string(sentinels[p]); f.close()
	for name in RUNTIME:
		var src := FileAccess.get_file_as_string("res://tools/after_work/qa/" + name); var hits: Array = []
		for w in FORBIDDEN:
			if src.contains(w): hits.append(w)
		check("%s: no network, process, eval or device-id calls %s" % [name, str(hits)], hits.is_empty())
	# --- 3a: one-tap report, by a real touch on the overlay.
	var sh = await boot(); var s = sh[0]; var h = sh[1]
	var fx := Scenario.load_path(FIXTURE); await Loader.attach(s, fx.day)
	var ov = Overlay.new(s); ov.scenario_id = "grill_mid"; ov.scenario_hash = fx.hash; root.add_child(ov); await h.frames(3)
	for b in [s.pause_button, s.prompt, s.grill.tap_button, s.grill.get("cancel_button")]:
		if b is Control and b.is_visible_in_tree():
			check("QA tab clear of %s by >= 8 px" % b.name, not ov.tab.get_global_rect().grow(8).intersects(b.get_global_rect()))
	check("QA tab >= 44 px", ov.tab.size.x >= 44 and ov.tab.size.y >= 44)
	for i in 300: # 300 drags: the log keeps only the newest `limit`
		var e := InputEventScreenDrag.new(); e.index = 3; e.position = Vector2(5, 5 + i % 7); Input.parse_input_event(e); Input.flush_buffered_events()
	await h.phys(1)
	check("input log bounded to %d" % ov.log.limit, ov.log.entries.size() == ov.log.limit)
	await h.tap(ov.tab); check("one tap opens the QA sheet", ov.sheet.visible)
	await h.tap(ov.report_button)
	var until := Time.get_ticks_msec() + 5000
	while not ov.said.text.begins_with("Saved") and Time.get_ticks_msec() < until: await h.frames(1)
	check("one tap on Report bug saves a bundle (%s)" % ov.said.text, ov.said.text.begins_with("Saved"))
	var dir: String = Report.DIR.path_join(ov.said.text.trim_prefix("Saved "))
	var rep = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("report.json")))
	var info := Report.build_info()
	check("bundle: report.json parses", rep is Dictionary)
	check("bundle: exact build SHA %s" % str(info.sha).left(12), rep.build_sha == info.sha and RegEx.create_from_string("^[0-9a-f]{40}$").search(rep.build_sha) != null)
	check("bundle: scenario + its state (hash == fixture, untouched by the taps)", rep.scenario.id == "grill_mid" and rep.state_hash == fx.hash and rep.state.state.phase == "grill")
	check("bundle: bounded recent inputs (%d <= %d)" % [rep.inputs.size(), rep.input_limit], rep.inputs.size() <= rep.input_limit and rep.inputs.size() > 0)
	if true:
		var img := Image.load_from_file(ProjectSettings.globalize_path(dir.path_join("screenshot.png")))
		check("bundle: screenshot.png %s for viewport %s" % [str(img.get_size() if img else null), str(rep.viewport)], img != null and img.get_width() >= 200 and img.get_height() >= 200 and absf(float(img.get_width()) / img.get_height() - float(rep.viewport[0]) / float(rep.viewport[1])) < .01)
	var raw := FileAccess.get_file_as_string(dir.path_join("report.json"))
	check("bundle: no real-save content, no user:// or absolute paths", not raw.contains("REAL-SAVE") and not raw.contains("user://") and not raw.contains(OS.get_user_data_dir()) and not raw.contains("/home/"))
	check("bundle: only screenshot.png + report.json", Array(DirAccess.get_files_at(dir)).all(func(f): return f in ["screenshot.png", "report.json"]))
	for i in 12: Report.make(s, ov.log, "grill_mid", fx.hash)
	check("reports pruned to the newest %d" % Report.KEEP, DirAccess.get_directories_at(Report.DIR).size() == Report.KEEP)
	var real_loop = s.loop; s.loop = Day.new()
	check("report refused when the scene is not on the QA Day", not Report.make(s, ov.log, "x", "").ok)
	s.loop = real_loop; ov.queue_free(); s.queue_free(); await process_frame
	# --- 3b: replay recorded normal inputs from the fixture, 3 times, outcome must match.
	var rp = JSON.parse_string(FileAccess.get_file_as_string(REPLAY))
	check("replay file valid (%s)" % Replay.validate(rp), Replay.validate(rp) == "")
	check("replay starts from the committed fixture hash", rp.fixture_hash == Scenario.read_fixture(FIXTURE).fixture.state_hash)
	var outs := {}
	for i in 3:
		sh = await boot(); s = sh[0]
		var lr := Scenario.load_path(FIXTURE); await Loader.attach(s, lr.day)
		check("replay %d plays on its recorded viewport %s" % [i + 1, str(rp.viewport)], await Replay.play(self, s, rp) > 0)
		var got: String = Scenario.state_hash(s.loop); outs[got] = true
		check("replay %d: outcome hash == expected (%s)" % [i + 1, got.left(12)], got == rp.expect_hash and s.loop.state.phase == "fryer")
		s.queue_free(); await process_frame
	check("3 replays -> one outcome", outs.size() == 1)
	var bad := {
		"key events": func(r): r.inputs[0].t = "key",
		"extra field (call)": func(r): r.inputs[0]["call"] = "quit",
		"top-level extra (script)": func(r): r["script"] = "OS.execute",
		"frames out of order": func(r): r.inputs[1].f = 0; r.inputs[0].f = 5,
		"position off-screen": func(r): r.inputs[0].x = 99999,
		"touch without pressed": func(r): r.inputs[0].erase("p"),
		"too many rows": func(r): for i in Replay.MAX_ROWS: r.inputs.append(r.inputs[-1].duplicate()),
		"bad expect hash": func(r): r.expect_hash = "x",
		"wrong version": func(r): r.replay_version = 2,
		"missing viewport": func(r): r.erase("viewport"),
		"input after the end frame": func(r): r.frames = 1,
	}
	for name in bad:
		var r = rp.duplicate(true); bad[name].call(r)
		var why := Replay.validate(r)
		check("replay rejects %s -> \"%s\"" % [name, why], why != "")
	sh = await boot(); s = sh[0]; var other = rp.duplicate(true); other.viewport = [844, 390]
	check("replay refuses a different viewport size (plays nothing)", await Replay.play(self, s, other) == -1)
	s.queue_free(); await process_frame
	var intact := true
	for p in REAL: intact = intact and FileAccess.get_file_as_string(p) == sentinels[p]
	check("real saves byte-identical", intact)
	print("QA_TOOLS %s (%d failed) partial QA, not full-day play" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	quit(1 if fails else 0)
