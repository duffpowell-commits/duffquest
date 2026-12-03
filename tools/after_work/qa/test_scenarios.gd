extends SceneTree
## WRR-QA-001 model-level scenario tests. partial QA, not full-day play.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --script res://tools/after_work/qa/test_scenarios.gd
const Day = preload("res://tools/after_work/day.gd")
const Evening = preload("res://tools/after_work/evening.gd")
const QaDay = preload("res://tools/after_work/qa/qa_day.gd")
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const GRILL := "res://tools/after_work/qa/fixtures/grill_mid.json"
## Fixed input applied after a load: one slip on the last patty, plate it, finish the grill, then the fryer task.
const FIXED := [["marks", "grill", 1, 0], ["result", "grill", 1, 0], ["choose", "grill"], ["result", "fryer", 0, 0], ["choose", "fryer"]]
const REAL := [Day.DAY_SAVE, Day.TEST_DAY_SAVE, Evening.SAVE, Evening.TEST_SAVE, SaveGame.DEFAULT_PATH]
var fails := 0
var sentinels := {}
func check(msg: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok: fails += 1
func apply(day, inputs: Array) -> bool:
	for i in inputs:
		var ok := false
		match i[0]:
			"marks": ok = day.record_station_marks(i[1], i[2], i[3])
			"result": ok = day.record_station_result(i[1], i[2], i[3])
			"choose": ok = day.choose(i[1])
		if not ok: return false
	return true
func plant_sentinels() -> void:
	for p in REAL:
		var body := '{"sentinel":"%s"}' % p
		var f := FileAccess.open(p, FileAccess.WRITE); f.store_string(body); f.close()
		sentinels[p] = body
func sentinels_intact() -> bool:
	for p in REAL:
		if not FileAccess.file_exists(p) or FileAccess.get_file_as_string(p) != sentinels[p]: return false
	return true
func fixture() -> Dictionary: return Scenario.read_fixture(GRILL).fixture
func _initialize() -> void:
	print("WRR-QA-001 scenario tests: partial QA, not full-day play")
	plant_sentinels()
	check("scenarios allowed in the test binary", Scenario.allowed())
	var fx := fixture()
	check("grill_mid fixture is well formed", Scenario.validate(fx) == "")
	# 1. Same load, same hash, every time.
	var hashes := {}
	for i in 5:
		var r := Scenario.load_fixture(fixture())
		check("load %d ok (%s)" % [i + 1, r.error], r.ok)
		if r.ok: hashes[r.hash] = true
	check("5 loads give one state hash == fixture (%s)" % fx.state_hash.left(12), hashes.size() == 1 and hashes.has(fx.state_hash))
	var r := Scenario.load_fixture(fixture()); var d = r.day
	check("mid-grill: phase grill, patty 1 of 2 plated, grill open, prep+wash graded clean",
		d.state.phase == "grill" and d.grill_plated == 1 and d.open_station == "grill" and d.station_results == {"prep": {"misses": 0, "burns": 0}, "wash": {"misses": 0, "burns": 0}} and not d.state.finished)
	check("QA save written only at the QA path", FileAccess.file_exists(QaDay.QA_SAVE) and sentinels_intact())
	# 2. Reload (Day.save -> fresh QaDay.resume) gives the same state.
	check("Day.save to the QA path works", d.save(QaDay.QA_SAVE, Vector3(-4.35, 0, -1.65), 0.0))
	var back = Scenario.reload_qa_save()
	check("reload from the QA save gives the same hash", back != null and Scenario.state_hash(back) == fx.state_hash)
	# 3. Same fixed input -> same outcome: from a fixture load, from a reload, and from normal model play.
	var outcomes := {}
	for i in 3:
		var a = Scenario.load_fixture(fixture()).day
		check("fixed input applies after load %d" % (i + 1), apply(a, FIXED)); outcomes[Scenario.state_hash(a)] = true
		a.save(QaDay.QA_SAVE, null, 0.0)
		var b = Scenario.load_fixture(fixture()).day; b.save(QaDay.QA_SAVE, null, 0.0); b = Scenario.reload_qa_save()
		check("fixed input applies after reload %d" % (i + 1), b != null and apply(b, FIXED)); outcomes[Scenario.state_hash(b)] = true
	var n = QaDay.new()
	for step in ["ready", "travel"]: n.choose(step)
	n.record_station_result("prep", 0, 0); n.choose("prep"); n.record_station_result("wash", 0, 0); n.choose("wash")
	n.open_station = "grill"; n.record_grill_progress(1)
	check("normal model play reaches the exact fixture state", Scenario.state_hash(n) == fx.state_hash)
	check("fixed input applies after normal play", apply(n, FIXED)); outcomes[Scenario.state_hash(n)] = true
	check("7 runs (3 loads, 3 reloads, 1 normal play) -> one outcome hash", outcomes.size() == 1)
	check("outcome: fryer done, now salad, grill graded 1 slip", n.state.phase == "salad" and n.station_results.grill == {"misses": 1, "burns": 0})
	print("OUTCOME_HASH ", outcomes.keys()[0] if outcomes.size() == 1 else "MISMATCH")
	# 4. Invalid fixtures: refused with a message, nothing kept, no real save touched.
	var bad := {
		"schema_version 2": func(f): f.schema_version = 2,
		"schema_version text": func(f): f.schema_version = "1",
		"missing payload": func(f): f.erase("payload"),
		"missing seed": func(f): f.erase("seed"),
		"missing state_hash": func(f): f.erase("state_hash"),
		"missing id": func(f): f.erase("id"),
		"wrong state_hash": func(f): f.state_hash = "f" + f.state_hash.substr(1),
		"state_hash not hex": func(f): f.state_hash = "nothex",
		"unknown field": func(f): f["exec"] = "rm -rf",
		"unknown payload field": func(f): f.payload["money"] = 9999,
		"payload history not a list": func(f): f.payload.history = "ready",
		"missing payload.finished": func(f): f.payload.erase("finished"),
		"illegal history (grill first)": func(f): f.payload.history = ["grill"],
		"history with an unknown action": func(f): f.payload.history = ["ready", "teleport"],
		"payload not an object": func(f): f.payload = [],
		"negative seed": func(f): f.seed = -1,
		"bad id": func(f): f.id = "../../etc",
	}
	for name in bad:
		var f := fixture(); bad[name].call(f)
		var res := Scenario.load_fixture(f)
		check("rejects %s -> \"%s\"" % [name, res.error], not res.ok and res.error != "" and res.day == null and not FileAccess.file_exists(QaDay.QA_SAVE) and sentinels_intact())
	var res := Scenario.load_fixture("not a dict")
	check("rejects a non-object -> \"%s\"" % res.error, not res.ok and res.error != "")
	var junk := "user://qa/junk.json"; var jf := FileAccess.open(junk, FileAccess.WRITE); jf.store_string("{ not json"); jf.close()
	res = Scenario.load_path(junk); DirAccess.remove_absolute(ProjectSettings.globalize_path(junk))
	check("rejects malformed JSON -> \"%s\"" % res.error, not res.ok and res.error.contains("not valid JSON") and sentinels_intact())
	res = Scenario.load_path("res://tools/after_work/qa/fixtures/nope.json")
	check("rejects a missing file -> \"%s\"" % res.error, not res.ok and res.error.contains("not found"))
	# 5. QaDay refuses every real save path (read, write and reset).
	var q = QaDay.new()
	for p in REAL:
		check("QaDay refuses to save to " + p, not q.save(p))
		check("QaDay refuses to load " + p, not q.resume(p))
		q.reset(p)
	check("real saves byte-identical after everything", sentinels_intact())
	SaveGame.erase(QaDay.QA_SAVE)
	print("QA_SCENARIO %s (%d failed) partial QA, not full-day play" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	quit(1 if fails else 0)
