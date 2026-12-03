extends RefCounted
## WRR-QA-001 one-tap LOCAL bug report. Writes user://qa/reports/report_<n>/{screenshot.png, report.json}:
## the exact build SHA (stamped by prepare_qa.sh), the synthetic scenario and its canonical state, and the bounded
## recent-input log. No upload, no network, no device ids, no real saves (the QA Day can only read the QA save),
## no file paths or account names. Keeps the newest KEEP bundles. partial QA, not full-day play.
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const DIR := "user://qa/reports"
const BUILD_INFO := "res://tools/after_work/qa/build_info.json"
const KEEP := 10
const VERSION := 1
static func build_info() -> Dictionary:
	if not FileAccess.file_exists(BUILD_INFO): return {"sha": "unknown (not a staged QA build)", "dirty": null}
	var j = JSON.parse_string(FileAccess.get_file_as_string(BUILD_INFO))
	if not j is Dictionary or not j.get("sha") is String: return {"sha": "unknown (bad build_info)", "dirty": null}
	return {"sha": j.sha, "dirty": j.get("dirty")}
static func _prune() -> void:
	var names := Array(DirAccess.get_directories_at(DIR)).filter(func(n): return n.begins_with("report_"))
	names.sort_custom(func(a, b): return int(a.trim_prefix("report_")) < int(b.trim_prefix("report_")))
	while names.size() > KEEP:
		var old: String = DIR.path_join(names.pop_front())
		for f in DirAccess.get_files_at(old): DirAccess.remove_absolute(old.path_join(f))
		DirAccess.remove_absolute(old)
## s: the running day_scene (its loop must be the QA Day). log: input_log.gd node or null. Returns the bundle dir.
static func make(s: Node, log, scenario_id: String, scenario_hash: String) -> Dictionary:
	if not Scenario.allowed(): return {"ok": false, "error": "QA reports are disabled in this build"}
	if s.loop.get_script() != Scenario.QaDay: return {"ok": false, "error": "refused: the scene is not on the QA Day"}
	DirAccess.make_dir_recursive_absolute(DIR)
	var n := 1
	for d in DirAccess.get_directories_at(DIR):
		if d.begins_with("report_"): n = maxi(n, int(d.trim_prefix("report_")) + 1)
	var dir := DIR.path_join("report_%d" % n)
	DirAccess.make_dir_recursive_absolute(dir)
	var shot := "none (headless renderer)"
	var tex := s.get_viewport().get_texture()
	var img: Image = tex.get_image() if tex else null
	if img and not img.is_empty() and img.save_png(dir.path_join("screenshot.png")) == OK: shot = "screenshot.png"
	var info := build_info()
	var report := {"report_version": VERSION, "label": "partial QA, not full-day play",
		"build_sha": info.sha, "build_dirty": info.dirty, "engine": Engine.get_version_info().string,
		"scenario": {"id": scenario_id, "fixture_hash": scenario_hash}, "state_hash": Scenario.state_hash(s.loop),
		"state": Scenario.canonical(s.loop), "screenshot": shot,
		"viewport": [s.get_viewport().get_visible_rect().size.x, s.get_viewport().get_visible_rect().size.y],
		"settings": {"high_contrast": s.high_contrast, "large_text": s.large_text},
		"inputs": log.entries.duplicate(true) if log else [], "input_limit": log.limit if log else 0}
	var f := FileAccess.open(dir.path_join("report.json"), FileAccess.WRITE)
	if f == null: return {"ok": false, "error": "could not write the report"}
	f.store_string(JSON.stringify(report, "  ", false)); f.close()
	_prune()
	return {"ok": true, "dir": dir, "report": report}
