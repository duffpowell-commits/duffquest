extends SceneTree
## WRR-QA-001: writes a fixture by playing the model through the normal Day API (choose/record_*), saving with
## Day.save to the QA path and hashing the reloaded state. Never hand-edit a state_hash; regenerate and review.
##   godot --headless --path . --script res://tools/after_work/qa/make_fixture.gd -- grill_mid
const QaDay = preload("res://tools/after_work/qa/qa_day.gd")
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const GRILL_SPOT := Vector3(-4.35, 0, -1.65) # day_scene.gd DAY_SPOTS.grill
const BUILDS := {
	"grill_mid": {"seed": 4242, "description": "Mid-grill ticket: prep and dish pit done clean, grill open with patty 1 of 2 plated. partial QA, not full-day play."},
}
func _initialize() -> void:
	var id: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else ""
	if not BUILDS.has(id): printerr("unknown build: ", id); quit(2); return
	DirAccess.make_dir_recursive_absolute(QaDay.QA_SAVE.get_base_dir())
	var d = QaDay.new(); var pos := Vector3.ZERO
	match id:
		"grill_mid":
			for step in ["ready", "travel"]: assert(d.choose(step))
			assert(d.record_station_result("prep", 0, 0)); assert(d.choose("prep"))
			assert(d.record_station_result("wash", 0, 0)); assert(d.choose("wash"))
			d.open_station = "grill"; assert(d.record_grill_progress(1)); pos = GRILL_SPOT
	assert(d.save(QaDay.QA_SAVE, pos, 0.0))
	var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(QaDay.QA_SAVE))
	for k in ["version", "saved_at", "saved_ms"]: payload.erase(k)
	var probe := {"schema_version": Scenario.SCHEMA_VERSION, "id": id, "seed": BUILDS[id].seed, "description": BUILDS[id].description, "state_hash": "0".repeat(64), "payload": payload}
	var again = QaDay.new(); SaveGame.write(payload.duplicate(true), QaDay.QA_SAVE); assert(again.resume(QaDay.QA_SAVE))
	probe.state_hash = Scenario.state_hash(again)
	var check := Scenario.load_fixture(probe)
	if not check.ok: printerr("self-check failed: ", check.error); quit(1); return
	SaveGame.erase(QaDay.QA_SAVE)
	print("FIXTURE_JSON ", JSON.stringify(probe, "  ", false))
	quit(0)
