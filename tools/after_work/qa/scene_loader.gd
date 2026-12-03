extends RefCounted
## WRR-QA-001: put a loaded QA scenario into a running day_scene without changing day_scene.gd.
## partial QA, not full-day play. Boot the scene with storage_path = QA_SAVE first: the stock Day refuses that
## path, so the scene starts on a blank day and never reads or writes a real save. Then attach() swaps in the
## QaDay (whose only safe path is the QA save) and repeats the scene's own post-resume steps from _ready().
const QaDay = preload("res://tools/after_work/qa/qa_day.gd")
static func boot(scene_path := "res://day_scene.tscn") -> Node:
	var s: Node = load(scene_path).instantiate()
	s.storage_path = QaDay.QA_SAVE
	return s
static func attach(s: Node, day) -> void:
	DirAccess.make_dir_recursive_absolute(QaDay.QA_SAVE.get_base_dir())
	s.loop = day; s.storage_path = QaDay.QA_SAVE
	s.clock_accum = day.resume_fraction * s.clock_seconds_per_minute
	s.quip_phase = day.state.phase; s.quip_until_ms = 0
	s.player.position = s.WAKE; s.sync_zone()
	await s.get_tree().physics_frame
	if day.has_resume_position and s.free_position(day.resume_position): s.player.position = day.resume_position
	s.update_camera(); s.refresh()
	s.reopen_station()
