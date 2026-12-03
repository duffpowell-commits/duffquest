extends SceneTree
## WRR-QA-001 in-scene check, staged QA project only. partial QA, not full-day play.
## Fixture load into the real day_scene 3 times, a cold reload from the QA save 3 times; each must reopen the grill
## at patty 2 with the fixture's hash, then the same fixed input (accessible grill taps until the ticket is done)
## must give one outcome hash. Real saves get sentinels first and must be byte-identical at the end.
##   godot --headless --path <stage> --fixed-fps 60 --script res://tools/after_work/qa/test_scenario_scene.gd
const Day = preload("res://tools/after_work/day.gd")
const Evening = preload("res://tools/after_work/evening.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const QaDay = preload("res://tools/after_work/qa/qa_day.gd")
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const Loader = preload("res://tools/after_work/qa/scene_loader.gd")
const Helpers = preload("res://tools/after_work/qa/play_helpers.gd")
const FIXTURE := "res://tools/after_work/qa/fixtures/grill_mid.json"
const BED := "res://tools/after_work/qa/fixtures/bedtime.json"
const MORNING := "res://tools/after_work/qa/fixtures/next_morning.json"
const REAL := [Day.DAY_SAVE, Day.TEST_DAY_SAVE, Evening.SAVE, Evening.TEST_SAVE, SaveGame.DEFAULT_PATH]
var fails := 0
var sentinels := {}
func check(msg: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok: fails += 1
func _initialize() -> void: call_deferred("run")
func intact() -> bool:
	for p in REAL:
		if FileAccess.get_file_as_string(p) != sentinels[p]: return false
	return true
func boot():
	var s = Loader.boot(); root.add_child(s)
	var h = Helpers.new(self, s)
	while not s.active: await h.phys(1)
	return [s, h]
## Fixed input: accessible grill taps until the grill ticket is done (phase moves to fryer).
func fixed_input(s, h) -> bool:
	return await h.play_until(s.grill, func(): return s.loop.state.phase == "fryer", 60000)
func run() -> void:
	print("WRR-QA-001 scene checks: partial QA, not full-day play")
	for p in REAL:
		var f := FileAccess.open(p, FileAccess.WRITE); sentinels[p] = '{"sentinel":"%s"}' % p; f.store_string(sentinels[p]); f.close()
	var want: String = Scenario.read_fixture(FIXTURE).fixture.state_hash
	var outcomes := {}
	for i in 3:
		var sh = await boot(); var s = sh[0]; var h = sh[1]
		var r := Scenario.load_path(FIXTURE); check("scene load %d ok" % (i + 1), r.ok)
		await Loader.attach(s, r.day)
		check("scene load %d: grill reopened at patty 2/2, hash == fixture" % (i + 1), s.grill_open and s.grill.plated == 1 and s.loop.grill_plated == 1 and Scenario.state_hash(s.loop) == want)
		s.checkpoint() # the scene's own save, to the QA path
		check("scene saved to the QA save (%s)" % s.status, s.status == "Saved" and FileAccess.file_exists(QaDay.QA_SAVE))
		s.queue_free(); await process_frame
		sh = await boot(); s = sh[0]; h = sh[1]
		var back = Scenario.reload_qa_save()
		check("cold reload %d gives the same state hash" % (i + 1), back != null and Scenario.state_hash(back) == want)
		await Loader.attach(s, back)
		check("cold reload %d reopens the grill at patty 2/2" % (i + 1), s.grill_open and s.grill.plated == 1)
		check("fixed input finishes the grill ticket after reload %d" % (i + 1), await fixed_input(s, h))
		outcomes[Scenario.state_hash(s.loop)] = s.loop.station_results.get("grill", {})
		s.queue_free(); await process_frame
		sh = await boot(); s = sh[0]; h = sh[1]
		r = Scenario.load_path(FIXTURE); await Loader.attach(s, r.day)
		check("fixed input finishes the grill ticket after fixture load %d" % (i + 1), await fixed_input(s, h))
		outcomes[Scenario.state_hash(s.loop)] = s.loop.station_results.get("grill", {})
		s.queue_free(); await process_frame
	# Bedtime -> tap Use Bed -> Confirm in the real scene == next_morning fixture; next_morning shows the journal.
	var morn: String = Scenario.read_fixture(MORNING).fixture.state_hash
	var slept := {}
	for i in 3:
		var sh = await boot(); var s = sh[0]; var h = sh[1]
		var r := Scenario.load_path(BED); await Loader.attach(s, r.day); await h.phys(4)
		check("bedtime %d in scene: at the bed, prompt offers it (%s)" % [i + 1, s.prompt.text], r.ok and s.nearest_spot() == "bed" and s.prompt.visible)
		await h.tap(s.prompt)
		if s.card.visible and not s.confirm.disabled: await h.tap(s.confirm)
		await h.phys(3)
		check("bedtime %d: sleeping by touch shows the morning journal" % (i + 1), s.loop.state.finished and s.journal.visible)
		slept[Scenario.state_hash(s.loop)] = true
		s.queue_free(); await process_frame
	check("in-scene bedtime + sleep == next_morning fixture, 3 of 3", slept.size() == 1 and slept.has(morn))
	var sm = await boot(); var r2 := Scenario.load_path(MORNING); await Loader.attach(sm[0], r2.day); await sm[1].phys(3)
	check("next_morning in scene: journal up, day 8", r2.ok and sm[0].journal.visible and sm[0].loop.state.day == 8)
	sm[0].queue_free(); await process_frame
	check("6 runs (3 fixture loads, 3 cold reloads) -> one outcome hash %s" % str(outcomes), outcomes.size() == 1)
	check("real saves byte-identical (scene never touched them)", intact())
	SaveGame.erase(QaDay.QA_SAVE)
	print("QA_SCENE %s (%d failed) partial QA, not full-day play" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	quit(1 if fails else 0)
